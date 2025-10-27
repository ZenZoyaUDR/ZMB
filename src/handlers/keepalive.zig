const std = @import("std");
const net = std.net;
const mem = std.mem;

const PacketWriter = @import("../protocol/writer.zig").PacketWriter;
const PacketReader = @import("../protocol/reader.zig").PacketReader;
const packet = @import("../net/packet.zig");
const compression = @import("../net/compression.zig");

pub fn handleKeepAlive(
    packet_data: []const u8,
    stream: net.Stream,
    writer: *PacketWriter,
    response_packet_id: i32,
    allocator: mem.Allocator,
    comp_ctx: *compression.CompressionContext,
) !void {
    var reader = PacketReader.init(packet_data);
    const keep_alive_id = reader.readLong() catch |err| {
        std.debug.print("!! Error: Reading keep-alive ID: {}\n", .{err});
        return;
    };

    try writer.writeLong(keep_alive_id);
    try packet.send(stream, writer, response_packet_id, allocator, comp_ctx);
}
