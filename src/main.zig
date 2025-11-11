const std = @import("std");
const net = std.net;
const mem = std.mem;

const BotContext = @import("context.zig").BotContext;

const connection = @import("net/connection.zig");
const packet = @import("net/packet.zig");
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
    const log_level = parseLogLevel(args);

    var logger = try log.Logger.initWithFile(allocator, log_level, true, "app.log");
    defer logger.deinit();
    log.setGlobalLogger(&logger);

    // Initialize connection and context
    const stream = try connection.connect(allocator, server, port);
    var ctx = BotContext.init(allocator, stream);
    defer ctx.deinit();

    try login_state.sendHandshake(&ctx, server, port);
    try login_state.sendLoginStart(&ctx, username);

    handleConnection(&ctx);

    log.info(.system, "Bot stopped", .{});
}

fn parseLogLevel(args: []const []const u8) log.LogLevel {
    if (args.len <= 4) return .info;

    if (mem.eql(u8, args[4], "debug")) return .debug;
    if (mem.eql(u8, args[4], "warn")) return .warn;
    if (mem.eql(u8, args[4], "error")) return .err;
    return .info;
}

fn handleConnection(ctx: *BotContext) !void {
    var state: ConnectionState = .login;

    while (true) {
        const pkt = packet.read(ctx.stream, ctx.allocator, ctx.getCompression()) catch |err| {
            log.err(.network, "Packet read error: {}", .{err});

            if (err == error.ConnectionClosed and state == .configuration) {
                log.err(null, "Server closed connection during configuration", .{});
                log.err(null, "This usually means we didn't respond properly to a packet", .{});
            }
            return err;
        };
        defer ctx.allocator.free(pkt.data);

        const new_state = handlePacket(ctx, state, pkt.id, pkt.data) catch |err| {
            if (err == error.Disconnected) return err;
            log.err(.network, "Packet handling error: {}", .{err});
            return err;
        };

        if (new_state) |s| {
            state = s;
        }
    }
}

fn handlePacket(
    ctx: *BotContext,
    state: ConnectionState,
    packet_id: i32,
    packet_data: []const u8,
) !?ConnectionState {
    return switch (state) {
        .login => try login_state.handlePacket(ctx, packet_id, packet_data),
        .configuration => try configuration_state.handlePacket(ctx, packet_id, packet_data),
        .play => blk: {
            try play_state.handlePacket(ctx, packet_id, packet_data);
            break :blk null;
        },
    };
}
