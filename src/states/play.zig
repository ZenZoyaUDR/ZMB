const std = @import("std");
const mem = std.mem;
const net = std.net;

const PacketWriter = @import("../protocol/writer.zig").PacketWriter;
const compression = @import("../net/compression.zig");
const keepalive = @import("../handlers/keepalive.zig");
const disconnect = @import("../handlers/disconnect.zig");
const chat = @import("../handlers/chat.zig");

pub fn handlePacket(
    packet_id: i32,
    packet_data: []const u8,
    stream: net.Stream,
    writer: *PacketWriter,
    allocator: mem.Allocator,
    comp_ctx: *compression.CompressionContext,
) !void {
    switch (packet_id) {
        0x02, 0x1C => try disconnect.handleDisconnect(packet_data, allocator),
        0x26 => try keepalive.handleKeepAlive(packet_data, stream, writer, 0x18, allocator, comp_ctx),
        // 0x3A => try chat.handleChatMessage(packet_data, allocator),
        else => {
            // std.debug.print("?? Unknown play packet: 0x{X:0>2}\n", .{packet_id});
        },
    }
}
