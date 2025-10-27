const std = @import("std");

// Protocol
pub const PROTOCOL_VERSION: i32 = 767; // Minecraft 1.21
pub const MAX_PACKET_SIZE: i32 = 2097151;
pub const MAX_STRING_LENGTH: i32 = 32767;

// Packet structure
pub const Packet = struct {
    id: i32,
    data: []u8,
};

// Next state values for handshake
pub const NextState = enum(i32) {
    status = 1,
    login = 2,
};
