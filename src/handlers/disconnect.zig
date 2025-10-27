const std = @import("std");
const mem = std.mem;

const PacketReader = @import("../protocol/reader.zig").PacketReader;

pub fn handleDisconnect(packet_data: []const u8, allocator: mem.Allocator) !void {
    std.debug.print("Received: Disconnect\n", .{});
    var reader = PacketReader.init(packet_data);
    const reason = reader.readString(allocator) catch |err| {
        std.debug.print("   Error reading disconnect reason: {}\n", .{err});
        return error.Disconnected;
    };
    defer allocator.free(reason);
    std.debug.print("Disconnected: {s}\n", .{reason});
    return error.Disconnected;
}
