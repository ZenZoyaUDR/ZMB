const std = @import("std");
const builtin = @import("builtin");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    ////////////////////////////////////////////
    // Build step - Compile                   //
    ////////////////////////////////////////////

    const exe = b.addExecutable(.{
        .name = "zmb",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });

    exe.root_module.link_libc = true;

    // We use miniz for compression
    exe.root_module.addIncludePath(b.path("libs/miniz"));
    exe.root_module.addCSourceFile(.{
        .file = b.path("libs/miniz/miniz.c"),
        .flags = &.{"-std=c99"},
    });

    b.installArtifact(exe);

    ////////////////////////////////////////////
    // Run step - Build and Run               //
    ////////////////////////////////////////////

    const run_cmd = b.addRunArtifact(exe);
    run_cmd.step.dependOn(b.getInstallStep());

    if (b.args) |args| {
        run_cmd.addArgs(args);
    }

    const run_step = b.step("run", "Run the app");
    run_step.dependOn(&run_cmd.step);

    ////////////////////////////////////////////
    // Test step - Unit testing               //
    ////////////////////////////////////////////

    const test_step = b.step("test", "Run all unit tests");

    const test_writer_step = b.step("test-writer", "Run PacketWriter tests");
    const writer_tests = b.addTest(.{
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/protocol/writer.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    const run_writer_tests = b.addRunArtifact(writer_tests);
    test_writer_step.dependOn(&run_writer_tests.step);
    test_step.dependOn(&run_writer_tests.step);

    const test_reader_step = b.step("test-reader", "Run PacketReader tests");
    const reader_tests = b.addTest(.{
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/protocol/reader.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    const run_reader_tests = b.addRunArtifact(reader_tests);
    test_reader_step.dependOn(&run_reader_tests.step);
    test_step.dependOn(&run_reader_tests.step);
}
