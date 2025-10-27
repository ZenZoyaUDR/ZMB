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
