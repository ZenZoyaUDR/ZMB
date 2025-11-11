const std = @import("std");
const mem = std.mem;
const net = std.net;

const BotContext = @import("../context.zig").BotContext;

const keepalive = @import("../handlers/keepalive.zig");
const disconnect = @import("../handlers/disconnect.zig");

pub fn handlePacket(
    ctx: *BotContext,
    packet_id: i32,
    packet_data: []const u8,
) !void {
    switch (packet_id) {
        0x02, 0x1C => try disconnect.handleDisconnect(packet_data, ctx.allocator),
        0x26 => try keepalive.handleKeepAlive(ctx, packet_data, 0x18),
        else => {
            // std.debug.print("?? Unknown play packet: 0x{X:0>2}\n", .{packet_id});
        },
    }
}
