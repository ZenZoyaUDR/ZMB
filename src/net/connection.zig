const std = @import("std");
const net = std.net;
const mem = std.mem;

pub fn connect(allocator: mem.Allocator, server: []const u8, port: u16) !net.Stream {
    const address_list = try net.getAddressList(allocator, server, port);
    defer address_list.deinit();

    if (address_list.addrs.len == 0) {
        std.debug.print("Error: Could not resolve hostname\n", .{});
        return error.CannotResolve;
    }

    std.debug.print("Connecting to {s}:{d}...\n", .{ server, port });
    return try net.tcpConnectToAddress(address_list.addrs[0]);
}
