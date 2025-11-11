const std = @import("std");
const mem = std.mem;
const net = std.net;

const PacketWriter = @import("../protocol/writer.zig").PacketWriter;
const packet = @import("../net/packet.zig");
const compression = @import("../net/compression.zig");

/// Client Information packet (Configuration state, 0x00)
pub const ClientInformation = struct {
    locale: []const u8 = "en_US",
    view_distance: u8 = 8,
    chat_mode: i32 = 0,
    chat_colors: bool = true,
    skin_parts: u8 = 0x7F,
    main_hand: i32 = 1,
    enable_text_filtering: bool = false,
    enable_server_listing: bool = true,

    pub fn send(
        self: ClientInformation,
        stream: net.Stream,
        writer: *PacketWriter,
        allocator: mem.Allocator,
        comp_ctx: *compression.CompressionContext,
    ) !void {
        try writer.writeString(self.locale);
        try writer.writeByte(self.view_distance);
        try writer.writeVarInt(self.chat_mode);
        try writer.writeBoolean(self.chat_colors);
        try writer.writeByte(self.skin_parts);
        try writer.writeVarInt(self.main_hand);
        try writer.writeBoolean(self.enable_text_filtering);
        try writer.writeBoolean(self.enable_server_listing);
        try packet.send(stream, writer, 0x00, allocator, comp_ctx);
    }

    pub fn sendDefault(
        stream: net.Stream,
        writer: *PacketWriter,
        allocator: mem.Allocator,
        comp_ctx: *compression.CompressionContext,
    ) !void {
        const pkt = ClientInformation{};
        try pkt.send(stream, writer, allocator, comp_ctx);
    }
};

/// Finish Configuration Acknowledgement (Configuration state, 0x03)
pub const FinishConfigurationAck = struct {
    pub fn send(
        stream: net.Stream,
        writer: *PacketWriter,
        allocator: mem.Allocator,
        comp_ctx: *compression.CompressionContext,
    ) !void {
        try packet.send(stream, writer, 0x03, allocator, comp_ctx);
    }
};

/// Cookie Response packet (Configuration state, 0x01)
pub const CookieResponse = struct {
    key: []const u8,
    has_payload: bool = false,
    payload: []const u8 = &[_]u8{},

    pub fn send(
        self: CookieResponse,
        stream: net.Stream,
        writer: *PacketWriter,
        allocator: mem.Allocator,
        comp_ctx: *compression.CompressionContext,
    ) !void {
        try writer.writeString(self.key);
        try writer.writeBoolean(self.has_payload);
        if (self.has_payload) {
            try writer.writeBytes(self.payload);
        }
        try packet.send(stream, writer, 0x01, allocator, comp_ctx);
    }
};

/// Pong Response packet (Configuration state, 0x05)
pub const PongResponse = struct {
    ping_id: i32,

    pub fn send(
        self: PongResponse,
        stream: net.Stream,
        writer: *PacketWriter,
        allocator: mem.Allocator,
        comp_ctx: *compression.CompressionContext,
    ) !void {
        try writer.writeInt(self.ping_id);
        try packet.send(stream, writer, 0x05, allocator, comp_ctx);
    }
};

/// Known Packs Response packet (Configuration state, 0x07)
pub const KnownPacksResponse = struct {
    pub const Pack = struct {
        namespace: []const u8,
        id: []const u8,
        version: []const u8,
    };

    packs: []const Pack = &[_]Pack{
        .{
            .namespace = "minecraft",
            .id = "core",
            .version = "1.21",
        },
    },

    pub fn send(
        self: KnownPacksResponse,
        stream: net.Stream,
        writer: *PacketWriter,
        allocator: mem.Allocator,
        comp_ctx: *compression.CompressionContext,
    ) !void {
        try writer.writeVarInt(@intCast(self.packs.len));
        for (self.packs) |pack| {
            try writer.writeString(pack.namespace);
            try writer.writeString(pack.id);
            try writer.writeString(pack.version);
        }
        try packet.send(stream, writer, 0x07, allocator, comp_ctx);
    }
};

/// Handshake packet (Login state, 0x00)
pub const Handshake = struct {
    protocol_version: i32,
    server_address: []const u8,
    server_port: u16,
    next_state: i32,

    pub fn send(
        self: Handshake,
        stream: net.Stream,
        writer: *PacketWriter,
        allocator: mem.Allocator,
        comp_ctx: *compression.CompressionContext,
    ) !void {
        try writer.writeVarInt(self.protocol_version);
        try writer.writeString(self.server_address);
        try writer.writeUShort(self.server_port);
        try writer.writeVarInt(self.next_state);
        try packet.send(stream, writer, 0x00, allocator, comp_ctx);
    }
};

/// Login Start packet (Login state, 0x00)
pub const LoginStart = struct {
    username: []const u8,
    uuid: u128 = 0,

    pub fn send(
        self: LoginStart,
        stream: net.Stream,
        writer: *PacketWriter,
        allocator: mem.Allocator,
        comp_ctx: *compression.CompressionContext,
    ) !void {
        try writer.writeString(self.username);
        try writer.writeUUID(self.uuid);
        try packet.send(stream, writer, 0x00, allocator, comp_ctx);
    }
};

/// Login Success Acknowledgement (Login state, 0x03)
pub const LoginSuccessAck = struct {
    pub fn send(
        stream: net.Stream,
        writer: *PacketWriter,
        allocator: mem.Allocator,
        comp_ctx: *compression.CompressionContext,
    ) !void {
        try packet.send(stream, writer, 0x03, allocator, comp_ctx);
    }
};

/// Keep-alive Response packet (varies by state)
pub const KeepAliveResponse = struct {
    keep_alive_id: i64,
    packet_id: i32,

    pub fn send(
        self: KeepAliveResponse,
        stream: net.Stream,
        writer: *PacketWriter,
        allocator: mem.Allocator,
        comp_ctx: *compression.CompressionContext,
    ) !void {
        try writer.writeLong(self.keep_alive_id);
        try packet.send(stream, writer, self.packet_id, allocator, comp_ctx);
    }
};

/// Chat Message packet (Play state, 0x06)
pub const ChatMessage = struct {
    message: []const u8,

    pub fn send(
        self: ChatMessage,
        stream: net.Stream,
        writer: *PacketWriter,
        allocator: mem.Allocator,
        comp_ctx: *compression.CompressionContext,
    ) !void {
        var json_buf: [256]u8 = undefined;
        const json = try std.fmt.bufPrint(&json_buf, "{{\"text\":\"{s}\"}}", .{self.message});
        try writer.writeString(json);
        try packet.send(stream, writer, 0x06, allocator, comp_ctx);
    }
};

pub const packets = @This();
