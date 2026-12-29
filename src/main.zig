const std = @import("std");
const core = @import("is_core_module");

fn parseVersion(text: []const u8) !std.SemanticVersion {
    // Zig integer parsing permits digit separators. Node versions do not.
    if (std.mem.findScalar(u8, text, '_') != null) return error.InvalidVersion;
    return std.SemanticVersion.parse(text);
}

pub fn main(init: std.process.Init) !u8 {
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len < 3) {
        std.debug.print("usage: is-core-module NODE_VERSION NAME [NAME ...]\n", .{});
        return 2;
    }
    const version = parseVersion(args[1]) catch {
        std.debug.print("is-core-module: expected a Node version such as 24.22.2\n", .{});
        return 2;
    };
    var buffer: [4096]u8 = undefined;
    var out = std.Io.File.stdout().writerStreaming(init.io, &buffer);
    for (args[2..]) |name| {
        try out.interface.writeAll(if (core.isCore(name, version)) "true\n" else "false\n");
    }
    try out.interface.flush();
    return 0;
}
