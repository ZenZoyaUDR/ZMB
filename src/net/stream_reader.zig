const std = @import("std");
const builtin = @import("builtin");
const net = std.net;

const log = @import("../logger.zig");

pub fn readExactly(stream: net.Stream, buffer: []u8) !void {
    var index: usize = 0;
    while (index < buffer.len) {
        const amt = if (builtin.os.tag == .windows) blk: {
            const rc = std.os.windows.ws2_32.recv(
                stream.handle,
                buffer[index..].ptr,
                @intCast(buffer[index..].len),
                0,
            );
            if (rc == std.os.windows.ws2_32.SOCKET_ERROR) {
                return error.SocketError;
            }
            break :blk @as(usize, @intCast(rc));
        } else try stream.read(buffer[index..]);

        if (amt == 0) return error.EndOfStream;
        index += amt;
    }
}

pub fn readVarInt(stream: net.Stream) !i32 {
    var result: u32 = 0;
    var shift: u5 = 0;
    var bytes_read: usize = 0;

    while (true) {
        var byte_buf: [1]u8 = undefined;
        readExactly(stream, &byte_buf) catch |err| {
            if (err == error.EndOfStream and bytes_read > 0) {
                log.err(null, "Connection closed while reading VarInt (read {} bytes)", .{bytes_read});
                return error.ConnectionClosed;
            }
            return err;
        };

        const byte = byte_buf[0];
        bytes_read += 1;

        result |= @as(u32, byte & 0x7F) << shift;
        if ((byte & 0x80) == 0) break;
        shift += 7;
        if (shift >= 35) return error.VarIntTooLong;
    }

    return @bitCast(result);
}
