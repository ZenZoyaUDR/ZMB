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

// ====================================
// Tests
// ====================================
const testing = std.testing;

test "PacketReader: readVarInt single byte" {
    var reader = PacketReader.init(&[_]u8{0x00});
    try testing.expectEqual(@as(i32, 0), try reader.readVarInt());

    reader = PacketReader.init(&[_]u8{0x7F});
    try testing.expectEqual(@as(i32, 127), try reader.readVarInt());
}

test "PacketReader: readVarInt multi byte" {
    var reader = PacketReader.init(&[_]u8{ 0x80, 0x01 });
    try testing.expectEqual(@as(i32, 128), try reader.readVarInt());
}

test "PacketReader: readVarInt negative" {
    var reader = PacketReader.init(&[_]u8{ 0xFF, 0xFF, 0xFF, 0xFF, 0x0F });
    try testing.expectEqual(@as(i32, -1), try reader.readVarInt());
}

test "PacketReader: readString" {
    const data = [_]u8{ 0x05, 'h', 'e', 'l', 'l', 'o' };
    var reader = PacketReader.init(&data);
    const str = try reader.readString(testing.allocator);
    defer testing.allocator.free(str);
    try testing.expectEqualStrings("hello", str);
}

test "PacketReader: readInt" {
    const data = [_]u8{ 0x12, 0x34, 0x56, 0x78 };
    var reader = PacketReader.init(&data);
    try testing.expectEqual(@as(i32, 0x12345678), try reader.readInt());
}

test "PacketReader: readLong" {
    const data = [_]u8{ 0x01, 0x23, 0x45, 0x67, 0x89, 0xAB, 0xCD, 0xEF };
    var reader = PacketReader.init(&data);
    try testing.expectEqual(@as(i64, 0x0123456789ABCDEF), try reader.readLong());
}

test "PacketReader: readBoolean" {
    var reader = PacketReader.init(&[_]u8{0x01});
    try testing.expectEqual(true, try reader.readBoolean());

    reader = PacketReader.init(&[_]u8{0x00});
    try testing.expectEqual(false, try reader.readBoolean());
}

test "PacketReader: remaining" {
    const data = [_]u8{ 0x01, 0x02, 0x03 };
    var reader = PacketReader.init(&data);
    try testing.expectEqual(@as(usize, 3), reader.remaining());

    _ = try reader.readByte();
    try testing.expectEqual(@as(usize, 2), reader.remaining());
}

test "Roundtrip: PacketWriter and PacketReader" {
    const original_data = [_]u8{ 0x0A, 0x14, 0x1E, 0x28, 0x32 };
    var writer = @import("writer.zig").PacketWriter.init(testing.allocator);
    defer writer.deinit();

    // Write data using PacketWriter
    for (original_data) |byte| {
        try writer.writeByte(byte);
    }

    // Read data back using PacketReader
    var reader = PacketReader.init(writer.buffer.items);
    for (original_data) |expected_byte| {
        const read_byte = try reader.readByte();
        try testing.expectEqual(expected_byte, read_byte);
    }
}
