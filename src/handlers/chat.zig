const std = @import("std");
const net = std.net;
const mem = std.mem;

const PacketWriter = @import("../protocol/writer.zig").PacketWriter;
const PacketReader = @import("../protocol/reader.zig").PacketReader;
const packet = @import("../net/packet.zig");
const compression = @import("../net/compression.zig");

pub fn handleChatMessage(
    packet_data: []const u8,
    allocator: mem.Allocator,
) !void {
    var reader = PacketReader.init(packet_data);
    const chat_json = try reader.readString(allocator);
    defer allocator.free(chat_json);
    std.debug.print("Chat: {s}\n", .{chat_json});
}

pub fn sendChatMessage(
    stream: net.Stream,
    writer: *PacketWriter,
    message: []const u8,
    allocator: mem.Allocator,
    comp_ctx: *compression.CompressionContext,
) !void {
    var json_buf: [256]u8 = undefined;
    const json = try std.fmt.bufPrint(&json_buf, "{{\"text\":\"{s}\"}}", .{message});

    try writer.writeString(json);
    try packet.send(stream, writer, 0x06, allocator, comp_ctx);
}
