const std = @import("std");
const mem = std.mem;
const net = std.net;

const BotContext = @import("../context.zig").BotContext;

const PacketReader = @import("../protocol/reader.zig").PacketReader;
const packets = @import("../protocol/packets.zig");
const keepalive = @import("../handlers/keepalive.zig");
const disconnect = @import("../handlers/disconnect.zig");
const ConnectionState = @import("state.zig").ConnectionState;
const log = @import("../logger.zig");

pub fn handlePacket(
    ctx: *BotContext,
    packet_id: i32,
    packet_data: []const u8,
) !?ConnectionState {
    switch (packet_id) {
        0x00 => try handleCookieRequest(ctx, packet_data),
        0x01 => try handlePluginMessage(ctx.allocator, packet_data),
        0x02 => try disconnect.handleDisconnect(packet_data, ctx.allocator),
        0x03 => {
            try handleFinishConfiguration(ctx);
            return ConnectionState.play;
        },
        0x04 => {
            log.packetReceived("Keep-alive", packet_id, "configuration");
            try keepalive.handleKeepAlive(ctx, packet_data, packet_id);
        },
        0x05 => try handlePing(ctx, packet_data),
        0x07 => try handleRegistryData(),
        0x0E => try handleKnownPacks(ctx, packet_data),
        else => log.packetUnknown(packet_id, "configuration"),
    }

    return null;
}

fn handleCookieRequest(ctx: *BotContext, packet_data: []const u8) !void {
    log.packetReceived("Cookie Request", 0x00, "configuration");

    var reader = PacketReader.init(packet_data);
    const key = reader.readString(ctx.allocator) catch "";
    defer if (key.len > 0) ctx.allocator.free(key);

    log.debug(.protocol, "Cookie key: {s}", .{key});

    const cookie = packets.CookieResponse{
        .key = key,
        .has_payload = false,
    };
    try cookie.send(ctx);

    log.packetSent("Cookie Response", 0x01, "configuration");
}

fn handlePluginMessage(allocator: mem.Allocator, packet_data: []const u8) !void {
    log.packetReceived("Plugin message", 0x01, "configuration");

    var reader = PacketReader.init(packet_data);
    const channel = reader.readString(allocator) catch "";
    defer if (channel.len > 0) allocator.free(channel);

    log.debug(.protocol, "Plugin channel: {s}", .{channel});
}

fn handleFinishConfiguration(ctx: *BotContext) !void {
    log.packetReceived("Finish Configuration", 0x03, "configuration");

    // Send client information
    const client_info = packets.ClientInformation{
        .locale = "en_US",
        .view_distance = 5,
        .chat_mode = 0,
        .chat_colors = true,
        .skin_parts = 0x7F,
        .main_hand = 1,
        .enable_text_filtering = false,
        .enable_server_listing = false,
    };
    try client_info.send(ctx);
    log.packetSent("Client information", 0x00, "configuration");

    // Acknowledge configuration finish
    try packets.FinishConfigurationAck.send(ctx);
    log.packetSent("Finish Configuration", 0x03, "configuration");

    log.stateTransition("CONFIGURATION", "PLAY");
    log.info(.network, "Connected!", .{});
}

fn handlePing(ctx: *BotContext, packet_data: []const u8) !void {
    log.packetReceived("Ping", 0x05, "configuration");

    var reader = PacketReader.init(packet_data);
    const ping_id = reader.readInt() catch 0;

    log.debug(.protocol, "Ping ID: {}", .{ping_id});

    const pong = packets.PongResponse{
        .ping_id = ping_id,
    };
    try pong.send(ctx);

    log.packetSent("Pong response", 0x05, "configuration");
}

fn handleRegistryData() !void {
    log.packetReceived("Registry Data", 0x07, "configuration");

    // var reader = PacketReader.init(packet_data);
    // const registry_id = reader.readString(allocator) catch "";
    // defer if (registry_id.len > 0) allocator.free(registry_id);

    // log.debug(.protocol, "Registry: {s}", .{registry_id});
}

fn handleKnownPacks(ctx: *BotContext, packet_data: []const u8) !void {
    log.packetReceived("Known packs request", 0x0E, "configuration");

    var reader = PacketReader.init(packet_data);
    const pack_count = reader.readVarInt() catch 0;

    log.debug(.protocol, "Server has {} pack(s)", .{pack_count});

    const known_packs = packets.KnownPacksResponse{};
    try known_packs.send(ctx);
    log.packetSent("Known packs response", 0x07, "configuration");
}
