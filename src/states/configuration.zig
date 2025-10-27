const std = @import("std");
const mem = std.mem;
const net = std.net;

const PacketWriter = @import("../protocol/writer.zig").PacketWriter;
const PacketReader = @import("../protocol/reader.zig").PacketReader;
const packet = @import("../net/packet.zig");
const compression = @import("../net/compression.zig");
const keepalive = @import("../handlers/keepalive.zig");
const disconnect = @import("../handlers/disconnect.zig");
const ConnectionState = @import("state.zig").ConnectionState;

pub fn handlePacket(
    packet_id: i32,
    packet_data: []const u8,
    stream: net.Stream,
    writer: *PacketWriter,
    allocator: mem.Allocator,
    comp_ctx: *compression.CompressionContext,
) !?ConnectionState {
    switch (packet_id) {
        0x00 => try handleCookieRequest(packet_data, stream, writer, allocator, comp_ctx),
        0x01 => try handlePluginMessage(packet_data, allocator),
        0x02 => try disconnect.handleDisconnect(packet_data, allocator),
        0x03 => {
            try handleFinishConfiguration(stream, writer, allocator, comp_ctx);
            return ConnectionState.play;
        },
        0x04 => {
            std.debug.print("Received: Keep-alive (configuration)\n", .{});
            try keepalive.handleKeepAlive(packet_data, stream, writer, 0x04, allocator, comp_ctx);
        },
        0x05 => try handlePing(packet_data, stream, writer, allocator, comp_ctx),
        // 0x06: Reset Chat
        0x07 => try handleRegistryData(packet_data, allocator),
        0x0D => handleUpdateTags(packet_data),
        0x0E => try handleKnownPacks(packet_data, stream, writer, allocator, comp_ctx),
        else => std.debug.print("?? Unknown configuration packet: 0x{X:0>2}\n", .{packet_id}),
    }

    return null;
}

fn handleCookieRequest(
    packet_data: []const u8,
    stream: net.Stream,
    writer: *PacketWriter,
    allocator: mem.Allocator,
    comp_ctx: *compression.CompressionContext,
) !void {
    std.debug.print("Received: Cookie Request (configuration)\n", .{});
    var reader = PacketReader.init(packet_data);
    const key = reader.readString(allocator) catch "";
    defer if (key.len > 0) allocator.free(key);

    std.debug.print("Sent: Cookie Response (configuration)\n", .{});
    try writer.writeString(key);
    try writer.writeBoolean(false);
    try packet.send(stream, writer, 0x01, allocator, comp_ctx);
}

fn handlePluginMessage(
    packet_data: []const u8,
    allocator: mem.Allocator,
) !void {
    std.debug.print("Received: Plugin message (configuration)\n", .{});
    var reader = PacketReader.init(packet_data);
    const channel = reader.readString(allocator) catch "";
    defer if (channel.len > 0) allocator.free(channel);
}

fn handleFinishConfiguration(
    stream: net.Stream,
    writer: *PacketWriter,
    allocator: mem.Allocator,
    comp_ctx: *compression.CompressionContext,
) !void {
    std.debug.print("Received: Finish Configuration\n", .{});

    std.debug.print("Sent: Client information (configuration)\n", .{});
    try writer.writeString("en_US"); // Locale
    try writer.writeByte(8); // View distance
    try writer.writeVarInt(0); // Chat mode
    try writer.writeBoolean(true); // Chat colors
    try writer.writeByte(0x7F); // Displayed skin parts
    try writer.writeVarInt(1); // Main hand (right)
    try writer.writeBoolean(false); // Enable text filtering
    try writer.writeBoolean(true); // Allow server listings
    try packet.send(stream, writer, 0x00, allocator, comp_ctx);

    try writer.writeString("minecraft:brand");
    const brand = "zen-bot";
    try writer.writeVarInt(@intCast(brand.len));
    try writer.writeBytes(brand);
    try packet.send(stream, writer, 0x02, allocator, comp_ctx);

    std.debug.print("Sent: Acknowledging Configuration Finish\n", .{});
    try packet.send(stream, writer, 0x03, allocator, comp_ctx);
    std.debug.print("\n!! Entering play state\n\n", .{});
}

fn handlePing(
    packet_data: []const u8,
    stream: net.Stream,
    writer: *PacketWriter,
    allocator: mem.Allocator,
    comp_ctx: *compression.CompressionContext,
) !void {
    std.debug.print("Received: Ping (configuration)\n", .{});
    var reader = PacketReader.init(packet_data);
    const ping_id = reader.readInt() catch 0;

    std.debug.print("Sent: Pong response (configuration)\n", .{});
    try writer.writeInt(ping_id);
    try packet.send(stream, writer, 0x05, allocator, comp_ctx);
}

fn handleRegistryData(packet_data: []const u8, allocator: mem.Allocator) !void {
    var reader = PacketReader.init(packet_data);
    const registry_id = reader.readString(allocator) catch "";
    defer if (registry_id.len > 0) allocator.free(registry_id);
}

fn handleUpdateTags(packet_data: []const u8) void {
    std.debug.print("Received: Update tags ({} bytes)\n", .{packet_data.len});
}

fn handleKnownPacks(
    packet_data: []const u8,
    stream: net.Stream,
    writer: *PacketWriter,
    allocator: mem.Allocator,
    comp_ctx: *compression.CompressionContext,
) !void {
    std.debug.print("Received: Known packs request (configuration)\n", .{});
    var reader = PacketReader.init(packet_data);
    const pack_count = reader.readVarInt() catch 0;
    std.debug.print("   Server has {} packs\n", .{pack_count});

    var i: i32 = 0;
    while (i < pack_count) : (i += 1) {
        const namespace = reader.readString(allocator) catch break;
        defer allocator.free(namespace);
        const id = reader.readString(allocator) catch break;
        defer allocator.free(id);
        const version = reader.readString(allocator) catch break;
        defer allocator.free(version);
        std.debug.print("   > Pack: {s}:{s} v{s}\n", .{ namespace, id, version });
    }

    std.debug.print("Sent: Known packs response (acknowledging minecraft:core)\n", .{});
    try writer.writeVarInt(1);
    try writer.writeString("minecraft");
    try writer.writeString("core");
    try writer.writeString("1.21");
    try packet.send(stream, writer, 0x07, allocator, comp_ctx);
}
