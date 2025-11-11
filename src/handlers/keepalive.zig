const std = @import("std");
const net = std.net;
const mem = std.mem;

const PacketWriter = @import("../protocol/writer.zig").PacketWriter;
const PacketReader = @import("../protocol/reader.zig").PacketReader;
const packets = @import("../protocol/packets.zig");
const compression = @import("../net/compression.zig");
const log = @import("../logger.zig");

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
        log.err(null, "Failed to read keep-alive ID: {}", .{err});
        return;
    };

    const response = packets.KeepAliveResponse{
        .keep_alive_id = keep_alive_id,
        .packet_id = response_packet_id,
    };
    try response.send(stream, writer, allocator, comp_ctx);
}
