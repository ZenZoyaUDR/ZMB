const std = @import("std");
const mem = std.mem;

const c = @cImport({
    @cInclude("miniz.h");
});

pub const CompressionContext = struct {
    threshold: i32,
    enabled: bool,

    pub fn init() CompressionContext {
        return .{
            .threshold = -1,
            .enabled = false,
        };
    }

    pub fn setThreshold(self: *CompressionContext, threshold: i32) void {
        self.threshold = threshold;
        self.enabled = threshold >= 0;
    }

    pub fn shouldCompress(self: *const CompressionContext, data_len: usize) bool {
        if (!self.enabled) return false;
        return data_len >= @as(usize, @intCast(self.threshold));
    }
};

pub fn compress(allocator: mem.Allocator, data: []const u8) ![]u8 {
    const max_compressed_size = data.len + (data.len / 1000) + 128;
    const compressed = try allocator.alloc(u8, max_compressed_size);
    errdefer allocator.free(compressed);

    const compressed_len: c.mz_ulong = @intCast(max_compressed_size);

    const result = c.tdefl_compress_mem_to_mem(
        compressed.ptr,
        compressed_len,
        data.ptr,
        data.len,
        c.MZ_DEFAULT_LEVEL,
    );

    if (result == 0) {
        return error.CompressionFailed;
    }

    const actual_size: usize = @intCast(result);
    return allocator.realloc(compressed, actual_size);
}

pub fn decompress(allocator: mem.Allocator, compressed: []const u8, uncompressed_size: usize) ![]u8 {
    const decompressed = try allocator.alloc(u8, uncompressed_size);
    errdefer allocator.free(decompressed);

    const decompressed_len: c.mz_ulong = @intCast(uncompressed_size);

    const result = c.tinfl_decompress_mem_to_mem(
        decompressed.ptr,
        decompressed_len,
        compressed.ptr,
        compressed.len,
        c.TINFL_FLAG_PARSE_ZLIB_HEADER,
    );

    if (result == c.TINFL_STATUS_FAILED) {
        return error.DecompressionFailed;
    }

    const actual_size: usize = @intCast(result);
    if (actual_size != uncompressed_size) {
        return error.DecompressionSizeMismatch;
    }

    return decompressed;
}
