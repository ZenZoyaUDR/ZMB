const std = @import("std");
const mem = std.mem;
const net = std.net;

const PacketWriter = @import("../protocol/writer.zig").PacketWriter;
const PacketReader = @import("../protocol/reader.zig").PacketReader;
const types = @import("../protocol/types.zig");
const packet = @import("../net/packet.zig");
const compression = @import("../net/compression.zig");
const disconnect = @import("../handlers/disconnect.zig");
const ConnectionState = @import("state.zig").ConnectionState;

pub fn sendHandshake(
    stream: net.Stream,
    writer: *PacketWriter,
    server: []const u8,
    port: u16,
    allocator: mem.Allocator,
    comp_ctx: *compression.CompressionContext,
) !void {
    std.debug.print("\nSent: Handshake\n", .{});
    try writer.writeVarInt(types.PROTOCOL_VERSION);
    try writer.writeString(server);
    try writer.writeUShort(port);
    try writer.writeVarInt(@intFromEnum(types.NextState.login));
    try packet.send(stream, writer, 0x00, allocator, comp_ctx);
}

pub fn sendLoginStart(
    stream: net.Stream,
    writer: *PacketWriter,
    username: []const u8,
    allocator: mem.Allocator,
    comp_ctx: *compression.CompressionContext,
) !void {
    std.debug.print("Sent: Login start\n", .{});
    try writer.writeString(username);
    try writer.writeUUID(0); // UUID (all zeros for offline mode)
    try packet.send(stream, writer, 0x00, allocator, comp_ctx);
}

pub fn handlePacket(
    packet_id: i32,
    packet_data: []const u8,
    stream: net.Stream,
    writer: *PacketWriter,
    allocator: mem.Allocator,
    comp_ctx: *compression.CompressionContext,
) !?ConnectionState {
    switch (packet_id) {
        0x00 => {
            // Disconnect
            try disconnect.handleDisconnect(packet_data, allocator);
        },
        0x01 => {
            // Encryption Request
            try handleEncryptionRequest(packet_data);
        },
        0x02 => {
            // Login Success
            return try handleLoginSuccess(stream, writer, allocator, comp_ctx);
        },
        0x03 => {
            // Set Compression
            try handleSetCompression(packet_data, comp_ctx);
        },
        else => {
            std.debug.print("?? Unknown login packet: 0x{X:0>2}\n", .{packet_id});
        },
    }
    return null;
}

fn handleEncryptionRequest(
    packet_data: []const u8,
) !void {
    std.debug.print("Received: Encryption Request\n", .{});
    var reader = PacketReader.init(packet_data);

    const pubkey_len = reader.readVarInt() catch 0;
    if (pubkey_len > 0 and reader.pos + @as(usize, @intCast(pubkey_len)) <= packet_data.len) {
        try reader.skip(@intCast(pubkey_len));
    }

    std.debug.print("!! Server requires encryption\n", .{});
    std.debug.print("!! Full encryption not implemented yet\n", .{});
    std.debug.print("!! This server needs online-mode authentication\n", .{});
    return error.EncryptionRequired;
}

fn handleLoginSuccess(
    stream: net.Stream,
    writer: *PacketWriter,
    allocator: mem.Allocator,
    comp_ctx: *compression.CompressionContext,
) !ConnectionState {
    std.debug.print("Received: Login successful\n", .{});
    std.debug.print("Sent: Login acknowledged\n", .{});

    try packet.send(stream, writer, 0x03, allocator, comp_ctx);
    std.debug.print("\n!! Transitioned to configuration state\n\n", .{});
    return ConnectionState.configuration;
}

fn handleSetCompression(packet_data: []const u8, comp_ctx: *compression.CompressionContext) !void {
    var reader = PacketReader.init(packet_data);
    const threshold = try reader.readVarInt();
    std.debug.print("!! Compression enabled (threshold={})\n", .{threshold});
    comp_ctx.setThreshold(threshold);
}
