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
const log = @import("logger.zig");

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer {
        const leaked = gpa.deinit();
        if (leaked == .leak) {
            std.debug.print("Memory leak detected!\n", .{});
        }
    }
    const allocator = gpa.allocator();

    const args = try std.process.argsAlloc(allocator);
    defer std.process.argsFree(allocator, args);

    if (args.len < 4) {
        std.debug.print("Usage: {s} <server> <port> <username> [log_level]\n", .{args[0]});
        std.debug.print("  log_level: debug, info, warn, error (default: info)\n", .{});
        return;
    }

    const server = args[1];
    const port = try std.fmt.parseInt(u16, args[2], 10);
    const username = args[3];
    const log_level = if (args.len > 4) blk: {
        if (mem.eql(u8, args[4], "debug")) break :blk log.LogLevel.debug;
        if (mem.eql(u8, args[4], "warn")) break :blk log.LogLevel.warn;
        if (mem.eql(u8, args[4], "error")) break :blk log.LogLevel.err;
        break :blk log.LogLevel.info;
    } else log.LogLevel.info;

    var logger = try log.Logger.initWithFile(allocator, log_level, true, "app.log");
    defer logger.deinit();
    log.setGlobalLogger(&logger);

    // Initialize connection
    const stream = try connection.connect(allocator, server, port);
    defer stream.close();

    var writer = PacketWriter.init(allocator);
    defer writer.deinit();

    var comp_ctx = compression.CompressionContext.init();

    try login_state.sendHandshake(stream, &writer, server, port, allocator, &comp_ctx);
    try login_state.sendLoginStart(stream, &writer, username, allocator, &comp_ctx);

    handleConnection(stream, &writer, allocator, &comp_ctx) catch |err| {
        if (err != error.Disconnected) {
            log.err(.network, "Connection error: {}", .{err});
        }
    };

    log.info(.system, "Bot stopped", .{});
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
            log.err(.network, "Packet read error: {}", .{err});

            if (err == error.ConnectionClosed and state == .configuration) {
                log.err(null, "Server closed connection during configuration", .{});
                log.err(null, "This usually means we didn't respond properly to a packet", .{});
            }
            return err;
        };
        defer allocator.free(pkt.data);

        const new_state = handlePacket(state, pkt.id, pkt.data, stream, writer, allocator, comp_ctx) catch |err| {
            // Make sure we still free packet data even on error
            if (err == error.Disconnected) {
                return err;
            }
            log.err(.network, "Packet handling error: {}", .{err});
            return err;
        };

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
