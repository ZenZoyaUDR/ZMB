const std = @import("std");
const mem = std.mem;
const fs = std.fs;

pub const LogLevel = enum(u8) {
    debug = 0,
    info = 1,
    warn = 2,
    err = 3,
    none = 4,

    pub fn prefix(self: LogLevel) []const u8 {
        return switch (self) {
            .debug => " DEBUG ",
            .info => " INFO  ",
            .warn => " WARN  ",
            .err => " ERROR ",
            .none => "",
        };
    }

    pub fn color(self: LogLevel) []const u8 {
        return switch (self) {
            .debug => "\x1b[48;5;38m\x1b[38;5;232m\x1b[1m", // blue
            .info => "\x1b[48;5;48m\x1b[38;5;232m\x1b[1m", // green
            .warn => "\x1b[48;5;227m\x1b[38;5;232m\x1b[1m", // yellow
            .err => "\x1b[48;5;198m\x1b[38;5;232m\x1b[1m", // red
            .none => "",
        };
    }
};

pub const LogCategory = enum {
    network,
    protocol,
    packet,
    state,
    game,
    system,

    pub fn prefix(self: LogCategory) []const u8 {
        return switch (self) {
            .network => " NET   ",
            .protocol => " PROTO ",
            .packet => " PKT   ",
            .state => " STATE ",
            .game => " GAME  ",
            .system => " SYS   ",
        };
    }

    pub fn color(self: LogCategory) []const u8 {
        return switch (self) {
            .network => "\x1b[48;5;27m\x1b[38;5;232m\x1b[1m",
            .protocol => "\x1b[48;5;63m\x1b[38;5;232m\x1b[1m",
            .packet => "\x1b[48;5;99m\x1b[38;5;232m\x1b[1m",
            .state => "\x1b[48;5;135m\x1b[38;5;232m\x1b[1m",
            .game => "\x1b[48;5;171m\x1b[38;5;232m\x1b[1m",
            .system => "\x1b[48;5;207m\x1b[38;5;232m\x1b[1m",
        };
    }
};

pub const Logger = struct {
    level: LogLevel,
    use_colors: bool,
    log_file: ?fs.File,
    mutex: std.Thread.Mutex,
    allocator: mem.Allocator,

    pub fn init(allocator: mem.Allocator, level: LogLevel, use_colors: bool) Logger {
        return .{
            .level = level,
            .use_colors = use_colors,
            .log_file = null,
            .mutex = std.Thread.Mutex{},
            .allocator = allocator,
        };
    }

    pub fn initWithFile(allocator: mem.Allocator, level: LogLevel, use_colors: bool, file_path: []const u8) !Logger {
        const file = try fs.cwd().createFile(file_path, .{ .truncate = false });
        try file.seekFromEnd(0);

        return .{
            .level = level,
            .use_colors = use_colors,
            .log_file = file,
            .mutex = std.Thread.Mutex{},
            .allocator = allocator,
        };
    }

    pub fn deinit(self: *Logger) void {
        if (self.log_file) |file| {
            file.close();
        }
    }

    pub fn setLevel(self: *Logger, level: LogLevel) void {
        self.mutex.lock();
        defer self.mutex.unlock();
        self.level = level;
    }

    fn shouldLog(self: *const Logger, level: LogLevel) bool {
        return @intFromEnum(level) >= @intFromEnum(self.level);
    }

    fn formatTimestamp(buffer: []u8) ![]const u8 {
        const timestamp = std.time.timestamp();
        const seconds_since_epoch: u64 = @intCast(timestamp);

        const seconds_per_minute = 60;
        const seconds_per_hour = 3600;
        const seconds_per_day = 86400;

        const seconds_today = seconds_since_epoch % seconds_per_day;

        const hours = seconds_today / seconds_per_hour;
        const minutes = (seconds_today % seconds_per_hour) / seconds_per_minute;
        const seconds = seconds_today % seconds_per_minute;

        return try std.fmt.bufPrint(buffer, "{d:0>2}:{d:0>2}:{d:0>2}", .{ hours, minutes, seconds });
    }

    pub fn log(
        self: *Logger,
        level: LogLevel,
        category: ?LogCategory,
        comptime fmt: []const u8,
        args: anytype,
    ) void {
        if (!self.shouldLog(level)) return;

        self.mutex.lock();
        defer self.mutex.unlock();

        var timestamp_buf: [32]u8 = undefined;
        const timestamp = formatTimestamp(&timestamp_buf) catch "??:??:??";

        const reset = if (self.use_colors) "\x1b[0m" else "";
        const level_color = if (self.use_colors) level.color() else "";
        const gray = if (self.use_colors) "\x1b[90m" else "";

        // Print to stderr
        const stderr = std.debug;

        if (category) |cat| {
            const category_color = if (self.use_colors) cat.color() else "";

            stderr.print("{s}[{s}]{s} {s}{s}{s} {s}{s}{s} ", .{
                gray,           timestamp,      reset,
                level_color,    level.prefix(), reset,
                category_color, cat.prefix(),   reset,
            });
        } else {
            stderr.print("{s}[{s}]{s} {s}{s}{s} ", .{
                gray,        timestamp,      reset,
                level_color, level.prefix(), reset,
            });
        }

        stderr.print(fmt ++ "\n", args);

        // Log to file if enabled
        if (self.log_file) |file| {
            var buf: [4096]u8 = undefined;
            var fbs = std.io.fixedBufferStream(&buf);
            const writer = fbs.writer();

            if (category) |cat| {
                writer.print("[{s}] {s} {s} ", .{
                    timestamp,
                    level.prefix(),
                    cat.prefix(),
                }) catch return;
            } else {
                writer.print("[{s}] {s} ", .{
                    timestamp,
                    level.prefix(),
                }) catch return;
            }
            writer.print(fmt ++ "\n", args) catch return;

            _ = file.write(fbs.getWritten()) catch return;
        }
    }

    // Wrapper functions for log levels
    pub fn debug(self: *Logger, category: ?LogCategory, comptime fmt: []const u8, args: anytype) void {
        self.log(.debug, category, fmt, args);
    }

    pub fn info(self: *Logger, category: ?LogCategory, comptime fmt: []const u8, args: anytype) void {
        self.log(.info, category, fmt, args);
    }

    pub fn warn(self: *Logger, category: ?LogCategory, comptime fmt: []const u8, args: anytype) void {
        self.log(.warn, category, fmt, args);
    }

    pub fn err(self: *Logger, category: ?LogCategory, comptime fmt: []const u8, args: anytype) void {
        self.log(.err, category, fmt, args);
    }

    // Wrapper functions for common events
    pub fn packetSent(self: *Logger, name: []const u8, packet_id: i32, state: []const u8) void {
        self.debug(.packet, "[TX] Sent {s} (0x{X:0>2}) [{s}]", .{ name, packet_id, state });
    }

    pub fn packetReceived(self: *Logger, name: []const u8, packet_id: i32, state: []const u8) void {
        self.debug(.packet, "[RX] Received {s} (0x{X:0>2}) [{s}]", .{ name, packet_id, state });
    }

    pub fn packetUnknown(self: *Logger, packet_id: i32, state: []const u8) void {
        self.warn(.packet, "[RX] Unknown packet: 0x{X:0>2} [{s}]", .{ packet_id, state });
    }

    pub fn stateTransition(self: *Logger, from: []const u8, to: []const u8) void {
        self.debug(.state, "State transition: {s} to {s}", .{ from, to });
    }
};

// Global logger instance
var global_logger: ?*Logger = null;

pub fn setGlobalLogger(logger: *Logger) void {
    global_logger = logger;
}

pub fn debug(category: ?LogCategory, comptime fmt: []const u8, args: anytype) void {
    if (global_logger) |logger| logger.debug(category, fmt, args);
}

pub fn info(category: ?LogCategory, comptime fmt: []const u8, args: anytype) void {
    if (global_logger) |logger| logger.info(category, fmt, args);
}

pub fn warn(category: ?LogCategory, comptime fmt: []const u8, args: anytype) void {
    if (global_logger) |logger| logger.warn(category, fmt, args);
}

pub fn err(category: ?LogCategory, comptime fmt: []const u8, args: anytype) void {
    if (global_logger) |logger| logger.err(category, fmt, args);
}

pub fn packetSent(name: []const u8, packet_id: i32, state: []const u8) void {
    if (global_logger) |logger| logger.packetSent(name, packet_id, state);
}

pub fn packetReceived(name: []const u8, packet_id: i32, state: []const u8) void {
    if (global_logger) |logger| logger.packetReceived(name, packet_id, state);
}

pub fn packetUnknown(packet_id: i32, state: []const u8) void {
    if (global_logger) |logger| logger.packetUnknown(packet_id, state);
}

pub fn stateTransition(from: []const u8, to: []const u8) void {
    if (global_logger) |logger| logger.stateTransition(from, to);
}
