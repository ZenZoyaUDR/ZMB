const std = @import("std");
const mem = std.mem;

pub const PacketWriter = struct {
    buffer: std.ArrayList(u8),
    allocator: mem.Allocator,

    pub fn init(allocator: mem.Allocator) PacketWriter {
        return .{
            .buffer = std.ArrayList(u8){},
            .allocator = allocator,
        };
    }

    pub fn deinit(self: *PacketWriter) void {
        self.buffer.deinit(self.allocator);
    }

    pub fn clear(self: *PacketWriter) void {
        self.buffer.clearRetainingCapacity();
    }

    pub fn writeVarInt(self: *PacketWriter, value: i32) !void {
        var val = @as(u32, @bitCast(value));
        while (true) {
            if ((val & ~@as(u32, 0x7F)) == 0) {
                try self.buffer.append(self.allocator, @intCast(val));
                return;
            }
            try self.buffer.append(self.allocator, @intCast((val & 0x7F) | 0x80));
            val >>= 7;
        }
    }

    pub fn writeString(self: *PacketWriter, str: []const u8) !void {
        try self.writeVarInt(@intCast(str.len));
        try self.buffer.appendSlice(self.allocator, str);
    }

    pub fn writeUShort(self: *PacketWriter, value: u16) !void {
        try self.buffer.append(self.allocator, @intCast(value >> 8));
        try self.buffer.append(self.allocator, @intCast(value & 0xFF));
    }

    pub fn writeLong(self: *PacketWriter, value: i64) !void {
        const val = @as(u64, @bitCast(value));
        var i: usize = 8;
        while (i > 0) {
            i -= 1;
            try self.buffer.append(self.allocator, @intCast((val >> @intCast(i * 8)) & 0xFF));
        }
    }

    pub fn writeInt(self: *PacketWriter, value: i32) !void {
        const val = @as(u32, @bitCast(value));
        try self.buffer.append(self.allocator, @intCast((val >> 24) & 0xFF));
        try self.buffer.append(self.allocator, @intCast((val >> 16) & 0xFF));
        try self.buffer.append(self.allocator, @intCast((val >> 8) & 0xFF));
        try self.buffer.append(self.allocator, @intCast(val & 0xFF));
    }

    pub fn writeUUID(self: *PacketWriter, uuid: u128) !void {
        const val = @as(u128, uuid);
        var i: usize = 16;
        while (i > 0) {
            i -= 1;
            try self.buffer.append(self.allocator, @intCast((val >> @intCast(i * 8)) & 0xFF));
        }
    }

    pub fn writeBoolean(self: *PacketWriter, value: bool) !void {
        try self.buffer.append(self.allocator, if (value) 1 else 0);
    }

    pub fn writeByte(self: *PacketWriter, value: u8) !void {
        try self.buffer.append(self.allocator, value);
    }

    pub fn writeBytes(self: *PacketWriter, bytes: []const u8) !void {
        try self.buffer.appendSlice(self.allocator, bytes);
    }
};

// ====================================
// Tests
// ====================================
const testing = std.testing;

test "PacketWriter: writeVarInt single byte" {
    var writer = PacketWriter.init(testing.allocator);
    defer writer.deinit();

    try writer.writeVarInt(0);
    try testing.expectEqualSlices(u8, &[_]u8{0x00}, writer.buffer.items);

    writer.clear();
    try writer.writeVarInt(127);
    try testing.expectEqualSlices(u8, &[_]u8{0x7F}, writer.buffer.items);
}

test "PacketWriter: writeVarInt multi byte" {
    var writer = PacketWriter.init(testing.allocator);
    defer writer.deinit();

    try writer.writeVarInt(128);
    try testing.expectEqualSlices(u8, &[_]u8{ 0x80, 0x01 }, writer.buffer.items);

    writer.clear();
    try writer.writeVarInt(255);
    try testing.expectEqualSlices(u8, &[_]u8{ 0xFF, 0x01 }, writer.buffer.items);
}

test "PacketWriter: writeVarInt negative" {
    var writer = PacketWriter.init(testing.allocator);
    defer writer.deinit();

    try writer.writeVarInt(-1);
    try testing.expectEqualSlices(u8, &[_]u8{ 0xFF, 0xFF, 0xFF, 0xFF, 0x0F }, writer.buffer.items);
}

test "PacketWriter: writeString" {
    var writer = PacketWriter.init(testing.allocator);
    defer writer.deinit();

    try writer.writeString("hello");
    try testing.expectEqualSlices(u8, &[_]u8{ 0x05, 'h', 'e', 'l', 'l', 'o' }, writer.buffer.items);
}

test "PacketWriter: writeString empty" {
    var writer = PacketWriter.init(testing.allocator);
    defer writer.deinit();

    try writer.writeString("");
    try testing.expectEqualSlices(u8, &[_]u8{0x00}, writer.buffer.items);
}

test "PacketWriter: writeUShort" {
    var writer = PacketWriter.init(testing.allocator);
    defer writer.deinit();

    try writer.writeUShort(25565);
    try testing.expectEqualSlices(u8, &[_]u8{ 0x63, 0xDD }, writer.buffer.items);
}

test "PacketWriter: writeInt" {
    var writer = PacketWriter.init(testing.allocator);
    defer writer.deinit();

    try writer.writeInt(0x12345678);
    try testing.expectEqualSlices(u8, &[_]u8{ 0x12, 0x34, 0x56, 0x78 }, writer.buffer.items);
}

test "PacketWriter: writeLong" {
    var writer = PacketWriter.init(testing.allocator);
    defer writer.deinit();

    try writer.writeLong(0x0123456789ABCDEF);
    try testing.expectEqualSlices(u8, &[_]u8{ 0x01, 0x23, 0x45, 0x67, 0x89, 0xAB, 0xCD, 0xEF }, writer.buffer.items);
}

test "PacketWriter: writeBoolean" {
    var writer = PacketWriter.init(testing.allocator);
    defer writer.deinit();

    try writer.writeBoolean(true);
    try testing.expectEqualSlices(u8, &[_]u8{0x01}, writer.buffer.items);

    writer.clear();
    try writer.writeBoolean(false);
    try testing.expectEqualSlices(u8, &[_]u8{0x00}, writer.buffer.items);
}

test "PacketWriter: writeByte" {
    var writer = PacketWriter.init(testing.allocator);
    defer writer.deinit();

    try writer.writeByte(0xAB);
    try testing.expectEqualSlices(u8, &[_]u8{0xAB}, writer.buffer.items);
}

test "PacketWriter: writeBytes" {
    var writer = PacketWriter.init(testing.allocator);
    defer writer.deinit();

    try writer.writeBytes(&[_]u8{ 0xDE, 0xAD, 0xBE, 0xEF });
    try testing.expectEqualSlices(u8, &[_]u8{ 0xDE, 0xAD, 0xBE, 0xEF }, writer.buffer.items);
}

test "PacketWriter: writeUUID" {
    var writer = PacketWriter.init(testing.allocator);
    defer writer.deinit();

    try writer.writeUUID(0x0123456789ABCDEF0123456789ABCDEF);
    try testing.expectEqualSlices(u8, &[_]u8{
        0x01, 0x23, 0x45, 0x67, 0x89, 0xAB, 0xCD, 0xEF,
        0x01, 0x23, 0x45, 0x67, 0x89, 0xAB, 0xCD, 0xEF,
    }, writer.buffer.items);
}

test "PacketWriter: clear" {
    var writer = PacketWriter.init(testing.allocator);
    defer writer.deinit();

    try writer.writeInt(12345);
    try testing.expect(writer.buffer.items.len > 0);

    writer.clear();
    try testing.expectEqual(@as(usize, 0), writer.buffer.items.len);
}
