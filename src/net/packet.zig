const std = @import("std");
const net = std.net;
const mem = std.mem;

const PacketWriter = @import("../protocol/writer.zig").PacketWriter;
const PacketReader = @import("../protocol/reader.zig").PacketReader;
const types = @import("../protocol/types.zig");
const compression = @import("compression.zig");
const stream_reader = @import("stream_reader.zig");

pub fn send(
    stream: net.Stream,
    writer: *PacketWriter,
    packet_id: i32,
    allocator: mem.Allocator,
    comp_ctx: *compression.CompressionContext,
) !void {
    var packet_data = PacketWriter.init(allocator);
    defer packet_data.deinit();
    try packet_data.writeVarInt(packet_id);
    try packet_data.buffer.appendSlice(allocator, writer.buffer.items);

    var final = PacketWriter.init(allocator);
    defer final.deinit();

    if (comp_ctx.enabled) {
        const uncompressed_len = packet_data.buffer.items.len;

        if (comp_ctx.shouldCompress(uncompressed_len)) {
            // Compress the data
            const compressed = try compression.compress(allocator, packet_data.buffer.items);
            defer allocator.free(compressed);

            var size_calc = PacketWriter.init(allocator);
            defer size_calc.deinit();
            try size_calc.writeVarInt(@intCast(uncompressed_len));
            const header_size = size_calc.buffer.items.len;

            // Write: packet length | data length (varint) | compressed data
            try final.writeVarInt(@intCast(header_size + compressed.len));
            try final.writeVarInt(@intCast(uncompressed_len));
            try final.buffer.appendSlice(allocator, compressed);
        } else {
            // Don't compress, but still write the compression header
            try final.writeVarInt(@intCast(1 + packet_data.buffer.items.len));
            try final.writeVarInt(0); // Data length = 0 means uncompressed
            try final.buffer.appendSlice(allocator, packet_data.buffer.items);
        }
    } else {
        // No compression
        try final.writeVarInt(@intCast(packet_data.buffer.items.len));
        try final.buffer.appendSlice(allocator, packet_data.buffer.items);
    }

    _ = try stream.write(final.buffer.items);
    writer.clear();
}

pub fn read(
    stream: net.Stream,
    allocator: mem.Allocator,
    comp_ctx: *compression.CompressionContext,
) !types.Packet {
    const length = stream_reader.readVarInt(stream) catch |err| {
        if (err == error.ConnectionClosed or err == error.EndOfStream) {
            std.debug.print("!! Warn: Connection closed while reading packet length\n", .{});
            return error.ConnectionClosed;
        }
        return err;
    };

    if (length <= 0 or length > types.MAX_PACKET_SIZE) {
        std.debug.print("!! Warn: Invalid packet length: {}\n", .{length});
        return error.InvalidPacketLength;
    }

    // Read packet data
    const packet_data = try allocator.alloc(u8, @intCast(length));
    defer allocator.free(packet_data);

    try stream_reader.readExactly(stream, packet_data);

    var reader = PacketReader.init(packet_data);

    if (comp_ctx.enabled) {
        const data_length = try reader.readVarInt();

        if (data_length == 0) {
            // Uncompressed packet
            const packet_id = try reader.readVarInt();
            const remaining = packet_data[reader.pos..];
            const data = try allocator.dupe(u8, remaining);
            return .{ .id = packet_id, .data = data };
        } else {
            // Compressed packet
            const compressed_data = packet_data[reader.pos..];
            const decompressed = try compression.decompress(allocator, compressed_data, @intCast(data_length));
            defer allocator.free(decompressed);

            var decompressed_reader = PacketReader.init(decompressed);
            const packet_id = try decompressed_reader.readVarInt();
            const remaining = decompressed[decompressed_reader.pos..];
            const data = try allocator.dupe(u8, remaining);
            return .{ .id = packet_id, .data = data };
        }
    } else {
        // No compression
        const packet_id = try reader.readVarInt();
        const remaining = packet_data[reader.pos..];
        const data = try allocator.dupe(u8, remaining);
        return .{ .id = packet_id, .data = data };
    }
}
