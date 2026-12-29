const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const lib = b.addModule("is_core_module", .{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
    });

    const tests = b.addTest(.{ .root_module = lib });
    b.step("test", "Test versioned Node module names").dependOn(&b.addRunArtifact(tests).step);

    const exe = b.addExecutable(.{
        .name = "is-core-module",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{.{ .name = "is_core_module", .module = lib }},
        }),
    });
    b.installArtifact(exe);

    const parity = b.addSystemCommand(&.{ "node", "tests/parity.mjs" });
    parity.addArtifactArg(exe);
    b.step("parity", "Compare with both pinned versions of is-core-module").dependOn(&parity.step);
}
