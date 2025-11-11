/// This code is written by A.I btw
const std = @import("std");
const net = std.net;
const mem = std.mem;

const PacketWriter = @import("protocol/writer.zig").PacketWriter;
const compression = @import("net/compression.zig");

/// Central context that holds all the commonly-passed dependencies
/// This eliminates the need to pass stream, writer, allocator, and compression context separately
pub const BotContext = struct {
    stream: net.Stream,
    writer: PacketWriter,
    allocator: mem.Allocator,
    comp_ctx: compression.CompressionContext,

    pub fn init(allocator: mem.Allocator, stream: net.Stream) BotContext {
        return .{
            .stream = stream,
            .writer = PacketWriter.init(allocator),
            .allocator = allocator,
            .comp_ctx = compression.CompressionContext.init(),
        };
    }

    pub fn deinit(self: *BotContext) void {
        self.writer.deinit();
        self.stream.close();
    }

    pub inline fn getWriter(self: *BotContext) *PacketWriter {
        return &self.writer;
    }

    pub inline fn getCompression(self: *BotContext) *compression.CompressionContext {
        return &self.comp_ctx;
    }
};
