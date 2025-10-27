const std = @import("std");

pub const ConnectionState = enum {
    login,
    configuration,
    play,

    pub fn name(self: ConnectionState) []const u8 {
        return switch (self) {
            .login => "Login",
            .configuration => "Configuration",
            .play => "Play",
        };
    }
};
