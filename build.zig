const std = @import("std");

pub fn build(b: *std.Build) void {
    const exe = b.addExecutable(.{
        .name = "image_filter",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/image_filter.zig"),
            .target = b.graph.host,
            .link_libc = true,
        }),
    });
    exe.root_module.linkSystemLibrary("spng", .{});
    b.installArtifact(exe);
}
