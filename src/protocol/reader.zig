const std = @import("std");
const mem = std.mem;

const types = @import("types.zig");

pub const PacketReader = struct {
    data: []const u8,
    pos: usize,

    pub fn init(data: []const u8) PacketReader {
        return .{ .data = data, .pos = 0 };
    }

    pub fn remaining(self: *const PacketReader) usize {
        if (self.pos >= self.data.len) return 0;
        return self.data.len - self.pos;
    }

    pub fn readVarInt(self: *PacketReader) !i32 {
        var result: u32 = 0;
        var shift: u5 = 0;
        while (true) {
            if (self.pos >= self.data.len) return error.EndOfStream;
            const byte = self.data[self.pos];
            self.pos += 1;
            result |= @as(u32, byte & 0x7F) << shift;
            if ((byte & 0x80) == 0) break;
            shift += 7;
            if (shift >= 35) return error.VarIntTooLong;
        }
        return @bitCast(result);
    }

    pub fn readString(self: *PacketReader, allocator: mem.Allocator) ![]u8 {
        const len = try self.readVarInt();
        if (len < 0 or len > types.MAX_STRING_LENGTH) return error.InvalidStringLength;
        const ulen: usize = @intCast(len);
        if (self.pos + ulen > self.data.len) return error.EndOfStream;
        const str = try allocator.dupe(u8, self.data[self.pos .. self.pos + ulen]);
        self.pos += ulen;
        return str;
    }

    pub fn readLong(self: *PacketReader) !i64 {
        if (self.pos + 8 > self.data.len) return error.EndOfStream;
        var result: u64 = 0;
        for (0..8) |i| {
            result = (result << 8) | self.data[self.pos + i];
        }
        self.pos += 8;
        return @bitCast(result);
    }

    pub fn readInt(self: *PacketReader) !i32 {
        if (self.pos + 4 > self.data.len) return error.EndOfStream;
        var result: u32 = 0;
        for (0..4) |i| {
            result = (result << 8) | self.data[self.pos + i];
        }
        self.pos += 4;
        return @bitCast(result);
    }

    pub fn readByte(self: *PacketReader) !u8 {
        if (self.pos >= self.data.len) return error.EndOfStream;
        const byte = self.data[self.pos];
        self.pos += 1;
        return byte;
    }

    pub fn readBoolean(self: *PacketReader) !bool {
        const byte = try self.readByte();
        return byte != 0;
    }

    pub fn readBytes(self: *PacketReader, len: usize) ![]const u8 {
        if (self.pos + len > self.data.len) return error.EndOfStream;
        const bytes = self.data[self.pos .. self.pos + len];
        self.pos += len;
        return bytes;
    }

    pub fn skip(self: *PacketReader, len: usize) !void {
        if (self.pos + len > self.data.len) return error.EndOfStream;
        self.pos += len;
    }
};
