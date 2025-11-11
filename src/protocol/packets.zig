const std = @import("std");
const mem = std.mem;
const net = std.net;

const BotContext = @import("../context.zig").BotContext;

const packet = @import("../net/packet.zig");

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

    pub fn send(self: ClientInformation, ctx: *BotContext) !void {
        const writer = ctx.getWriter();
        try writer.writeString(self.locale);
        try writer.writeByte(self.view_distance);
        try writer.writeVarInt(self.chat_mode);
        try writer.writeBoolean(self.chat_colors);
        try writer.writeByte(self.skin_parts);
        try writer.writeVarInt(self.main_hand);
        try writer.writeBoolean(self.enable_text_filtering);
        try writer.writeBoolean(self.enable_server_listing);
        try packet.send(ctx.stream, writer, 0x00, ctx.allocator, ctx.getCompression());
    }
};

/// Finish Configuration Acknowledgement (Configuration state, 0x03)
pub const FinishConfigurationAck = struct {
    pub fn send(ctx: *BotContext) !void {
        const writer = ctx.getWriter();
        try packet.send(ctx.stream, writer, 0x03, ctx.allocator, ctx.getCompression());
    }
};

/// Cookie Response packet (Configuration state, 0x01)
pub const CookieResponse = struct {
    key: []const u8,
    has_payload: bool = false,
    payload: []const u8 = &[_]u8{},

    pub fn send(self: CookieResponse, ctx: *BotContext) !void {
        const writer = ctx.getWriter();
        try writer.writeString(self.key);
        try writer.writeBoolean(self.has_payload);
        if (self.has_payload) {
            try writer.writeBytes(self.payload);
        }
        try packet.send(ctx.stream, writer, 0x01, ctx.allocator, ctx.getCompression());
    }
};

/// Pong Response packet (Configuration state, 0x05)
pub const PongResponse = struct {
    ping_id: i32,

    pub fn send(self: PongResponse, ctx: *BotContext) !void {
        const writer = ctx.getWriter();
        try writer.writeInt(self.ping_id);
        try packet.send(ctx.stream, writer, 0x05, ctx.allocator, ctx.getCompression());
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

    pub fn send(self: KnownPacksResponse, ctx: *BotContext) !void {
        const writer = ctx.getWriter();
        try writer.writeVarInt(@intCast(self.packs.len));
        for (self.packs) |pack| {
            try writer.writeString(pack.namespace);
            try writer.writeString(pack.id);
            try writer.writeString(pack.version);
        }
        try packet.send(ctx.stream, writer, 0x07, ctx.allocator, ctx.getCompression());
    }
};

/// Handshake packet (Login state, 0x00)
pub const Handshake = struct {
    protocol_version: i32,
    server_address: []const u8,
    server_port: u16,
    next_state: i32,

    pub fn send(self: Handshake, ctx: *BotContext) !void {
        const writer = ctx.getWriter();
        try writer.writeVarInt(self.protocol_version);
        try writer.writeString(self.server_address);
        try writer.writeUShort(self.server_port);
        try writer.writeVarInt(self.next_state);
        try packet.send(ctx.stream, writer, 0x00, ctx.allocator, ctx.getCompression());
    }
};

/// Login Start packet (Login state, 0x00)
pub const LoginStart = struct {
    username: []const u8,
    uuid: u128 = 0,

    pub fn send(self: LoginStart, ctx: *BotContext) !void {
        const writer = ctx.getWriter();
        try writer.writeString(self.username);
        try writer.writeUUID(self.uuid);
        try packet.send(ctx.stream, writer, 0x00, ctx.allocator, ctx.getCompression());
    }
};

/// Login Success Acknowledgement (Login state, 0x03)
pub const LoginSuccessAck = struct {
    pub fn send(ctx: *BotContext) !void {
        const writer = ctx.getWriter();
        try packet.send(ctx.stream, writer, 0x03, ctx.allocator, ctx.getCompression());
    }
};

/// Keep-alive Response packet (varies by state)
pub const KeepAliveResponse = struct {
    keep_alive_id: i64,
    packet_id: i32,

    pub fn send(self: KeepAliveResponse, ctx: *BotContext) !void {
        const writer = ctx.getWriter();
        try writer.writeLong(self.keep_alive_id);
        try packet.send(ctx.stream, writer, self.packet_id, ctx.allocator, ctx.getCompression());
    }
};

pub const packets = @This();
