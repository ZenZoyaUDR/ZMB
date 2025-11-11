const std = @import("std");
const mem = std.mem;
const net = std.net;

const PacketWriter = @import("../protocol/writer.zig").PacketWriter;
const PacketReader = @import("../protocol/reader.zig").PacketReader;
const types = @import("../protocol/types.zig");
const packets = @import("../protocol/packets.zig");
const compression = @import("../net/compression.zig");
const disconnect = @import("../handlers/disconnect.zig");
const ConnectionState = @import("state.zig").ConnectionState;
const log = @import("../logger.zig");

pub fn sendHandshake(
    stream: net.Stream,
    writer: *PacketWriter,
    server: []const u8,
    port: u16,
    allocator: mem.Allocator,
    comp_ctx: *compression.CompressionContext,
) !void {
    const handshake = packets.Handshake{
        .protocol_version = types.PROTOCOL_VERSION,
        .server_address = server,
        .server_port = port,
        .next_state = @intFromEnum(types.NextState.login),
    };
    try handshake.send(stream, writer, allocator, comp_ctx);

    log.packetSent("Handshake", 0x00, "login");
}

pub fn sendLoginStart(
    stream: net.Stream,
    writer: *PacketWriter,
    username: []const u8,
    allocator: mem.Allocator,
    comp_ctx: *compression.CompressionContext,
) !void {
    const login = packets.LoginStart{
        .username = username,
        .uuid = 0,
    };
    try login.send(stream, writer, allocator, comp_ctx);

    log.packetSent("Login Start", 0x00, "login");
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
        0x00 => try disconnect.handleDisconnect(packet_data, allocator),
        0x01 => try handleEncryptionRequest(packet_data),
        0x02 => return try handleLoginSuccess(stream, writer, allocator, comp_ctx),
        0x03 => try handleSetCompression(packet_data, comp_ctx),
        else => log.packetUnknown(packet_id, "login"),
    }
    return null;
}

fn handleEncryptionRequest(packet_data: []const u8) !void {
    log.packetReceived("Encryption Request", 0x01, "login");

    var reader = PacketReader.init(packet_data);
    const pubkey_len = reader.readVarInt() catch 0;

    if (pubkey_len > 0 and reader.pos + @as(usize, @intCast(pubkey_len)) <= packet_data.len) {
        try reader.skip(@intCast(pubkey_len));
    }

    log.info(null, "Encryption handling is not implemented. Disconnecting.", .{});
    return error.EncryptionRequired;
}

fn handleSetCompression(packet_data: []const u8, comp_ctx: *compression.CompressionContext) !void {
    var reader = PacketReader.init(packet_data);
    const threshold = try reader.readVarInt();

    comp_ctx.setThreshold(threshold);
    log.debug(.protocol, "Set Compression threshold to {d}", .{threshold});
}

fn handleLoginSuccess(
    stream: net.Stream,
    writer: *PacketWriter,
    allocator: mem.Allocator,
    comp_ctx: *compression.CompressionContext,
) !ConnectionState {
    log.packetReceived("Login Success", 0x02, "login");

    try packets.LoginSuccessAck.send(stream, writer, allocator, comp_ctx);
    log.packetSent("Login Success Ack", 0x03, "login");

    log.stateTransition("LOGIN", "CONFIGURATION");
    return ConnectionState.configuration;
}
