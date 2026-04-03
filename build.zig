const std = @import("std");

pub fn build(b: *std.Build) void {
    // Build options
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // Modules
    const main_module = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
    });

    const exe = b.addExecutable(.{
        .name = "datamine_NES",
        .root_module = main_module,
    });

    const compute_resolution_module = b.createModule(.{
        .root_source_file = b.path("src/compute_resolution.zig"),
        .target = target,
        .optimize = optimize,
    });

    // Dependencies
    const zigimg_dependency = b.dependency("zigimg", .{
        .target = target,
        .optimize = optimize,
    });
    exe.root_module.addImport("zigimg", zigimg_dependency.module("zigimg"));

    const flags_dep = b.dependency("flags", .{
        .target = target,
        .optimize = optimize,
    });
    exe.root_module.addImport("flags", flags_dep.module("flags"));

    // Finish configuring compilation
    b.installArtifact(exe);

    // Make executable
    const run_exe = b.addRunArtifact(exe);
    const run_step = b.step("run", "Run the application");
    run_step.dependOn(&run_exe.step);

    // Make tests
    const test_module = b.createModule(.{
        .root_source_file = b.path("tests/test_compute_resolution.zig"),
        .target = target,
        .optimize = optimize,
    });
    test_module.addImport("compute_resolution", compute_resolution_module);

    const unit_tests = b.addTest(.{
        .root_module = test_module,
    });
    const run_unit_tests = b.addRunArtifact(unit_tests);
    const test_step = b.step("test", "Run unit tests");
    test_step.dependOn(&run_unit_tests.step);
}
