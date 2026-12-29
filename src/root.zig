//! Version-aware lookup for the built-in module table in is-core-module.
//! The caller supplies the target Node version, independent of the build host.
const std = @import("std");
const entries = @import("table.zig").entries;

/// Match the exact, case-sensitive specifier without allocating or accessing
/// the filesystem. As in npm, prerelease and build suffixes are ignored.
pub fn isCore(name: []const u8, node: std.SemanticVersion) bool {
    var low: usize = 0;
    var high: usize = entries.len;
    while (low < high) {
        const mid = low + (high - low) / 2;
        const entry = entries[mid];
        switch (std.mem.order(u8, name, entry.name)) {
            .lt => high = mid,
            .gt => low = mid + 1,
            .eq => {
                const version: std.SemanticVersion = .{
                    .major = node.major,
                    .minor = node.minor,
                    .patch = node.patch,
                };
                for (entry.ranges) |range| {
                    if (version.order(range.since) == .lt) continue;
                    if (range.before) |end| {
                        if (version.order(end) != .lt) continue;
                    }
                    return true;
                }
                return false;
            },
        }
    }
    return false;
}

test {
    _ = @import("tests.zig");
}
