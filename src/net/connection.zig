const std = @import("std");
const net = std.net;
const mem = std.mem;

const log = @import("../logger.zig");

pub fn connect(allocator: mem.Allocator, server: []const u8, port: u16) !net.Stream {
    const address_list = try net.getAddressList(allocator, server, port);
    defer address_list.deinit();

    if (address_list.addrs.len == 0) {
        log.err(.network, "Could not resolve hostname: {s}", .{server});
        return error.CannotResolve;
    }

    const port_str = try std.fmt.allocPrint(allocator, "{}", .{port});
    defer allocator.free(port_str);

    log.info(.network, "Connecting to {s}:{s}...", .{ server, port_str });
    return try net.tcpConnectToAddress(address_list.addrs[0]);
}
