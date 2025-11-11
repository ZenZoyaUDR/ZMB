const std = @import("std");
const mem = std.mem;

const PacketReader = @import("../protocol/reader.zig").PacketReader;
const log = @import("../logger.zig");

pub fn handleDisconnect(packet_data: []const u8, allocator: mem.Allocator) !void {
    log.packetReceived("Disconnect", 0x00, "");

    var reader = PacketReader.init(packet_data);
    const reason = reader.readString(allocator) catch |err| {
        log.err(null, "Error reading disconnect reason: {}", .{err});
        return error.Disconnected;
    };
    defer allocator.free(reason);

    log.info(null, "Disconnected: {s}", .{reason});
    return error.Disconnected;
}
