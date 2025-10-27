const std = @import("std");
const net = std.net;
const mem = std.mem;

const PacketWriter = @import("protocol/writer.zig").PacketWriter;
const connection = @import("net/connection.zig");
const packet = @import("net/packet.zig");
const compression = @import("net/compression.zig");
const ConnectionState = @import("states/state.zig").ConnectionState;
const login_state = @import("states/login.zig");
const configuration_state = @import("states/configuration.zig");
const play_state = @import("states/play.zig");

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    const args = try std.process.argsAlloc(allocator);
    defer std.process.argsFree(allocator, args);

    if (args.len < 4) {
        std.debug.print("Usage: {s} <server> <port> <username>\n", .{args[0]});
        return;
    }

    const server = args[1];
    const port = try std.fmt.parseInt(u16, args[2], 10);
    const username = args[3];

    const stream = try connection.connect(allocator, server, port);
    defer stream.close();

    var writer = PacketWriter.init(allocator);
    defer writer.deinit();

    var comp_ctx = compression.CompressionContext.init();

    // Initialize connection
    try login_state.sendHandshake(stream, &writer, server, port, allocator, &comp_ctx);
    try login_state.sendLoginStart(stream, &writer, username, allocator, &comp_ctx);

    try handleConnection(stream, &writer, allocator, &comp_ctx);

    std.debug.print("\nBot Stopped\n", .{});
}

fn handleConnection(
    stream: net.Stream,
    writer: *PacketWriter,
    allocator: mem.Allocator,
    comp_ctx: *compression.CompressionContext,
) !void {
    var state: ConnectionState = .login;

    while (true) {
        const pkt = packet.read(stream, allocator, comp_ctx) catch |err| {
            std.debug.print("\n!! Packet read error: {}\n", .{err});
            if (err == error.ConnectionClosed and state == .configuration) {
                std.debug.print("!! Server closed connection during configuration!\n", .{});
                std.debug.print("!! This usually means we didn't respond properly to a packet.\n", .{});
            }
            break;
        };
        defer allocator.free(pkt.data);

        const new_state = try handlePacket(state, pkt.id, pkt.data, stream, writer, allocator, comp_ctx);
        if (new_state) |s| {
            state = s;
        }
    }
}

fn handlePacket(
    state: ConnectionState,
    packet_id: i32,
    packet_data: []const u8,
    stream: net.Stream,
    writer: *PacketWriter,
    allocator: mem.Allocator,
    comp_ctx: *compression.CompressionContext,
) !?ConnectionState {
    return switch (state) {
        .login => try login_state.handlePacket(packet_id, packet_data, stream, writer, allocator, comp_ctx),
        .configuration => try configuration_state.handlePacket(packet_id, packet_data, stream, writer, allocator, comp_ctx),
        .play => blk: {
            try play_state.handlePacket(packet_id, packet_data, stream, writer, allocator, comp_ctx);
            break :blk null;
        },
    };
}
