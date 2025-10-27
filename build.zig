const std = @import("std");
const builtin = @import("builtin");

pub fn build(bt: *std.Build) void {
    const target = bt.standardTargetOptions(.{});
    const optimize = bt.standardOptimizeOption(.{});

    ////////////////////////////////////////////
    // Build step - Compile                   //
    ////////////////////////////////////////////

    const exe = bt.addExecutable(.{
        .name = "zmb",
        .root_module = bt.createModule(.{
            .root_source_file = bt.path("src/main.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });

    exe.root_module.link_libc = true;

    // We use miniz for compression
    exe.root_module.addIncludePath(bt.path("libs/miniz"));
    exe.root_module.addCSourceFile(.{
        .file = bt.path("libs/miniz/miniz.c"),
        .flags = &.{"-std=c99"},
    });

    bt.installArtifact(exe);

    ////////////////////////////////////////////
    // Run step - Build and Run               //
    ////////////////////////////////////////////

    const run_cmd = bt.addRunArtifact(exe);
    run_cmd.step.dependOn(bt.getInstallStep());

    if (bt.args) |args| {
        run_cmd.addArgs(args);
    }

    const run_step = bt.step("run", "Run the app");
    run_step.dependOn(&run_cmd.step);
}
