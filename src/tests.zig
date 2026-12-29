const std = @import("std");
const expect = std.testing.expect;
const isCore = @import("root.zig").isCore;
const entries = @import("table.zig").entries;

fn check(name: []const u8, version: []const u8, want: bool) !void {
    const node = try std.SemanticVersion.parse(version);
    try std.testing.expectEqual(want, isCore(name, node));
}

test "binary search table is strictly ordered with no duplicate keys" {
    try std.testing.expectEqual(164, entries.len);
    for (entries, 0..) |entry, i| {
        if (i != 0) try expect(std.mem.order(u8, entries[i - 1].name, entry.name) == .lt);
        try expect(entry.ranges.len != 0);
        for (entry.ranges) |range| {
            try expect(isCore(entry.name, range.since));
            if (range.before) |end| try expect(range.since.order(end) == .lt);
        }
    }
}

test "first and last keys and misses on either side" {
    try check("_debug_agent", "4.0.0", true);
    try check("zlib", "24.22.2", true);
    try check("", "24.22.2", false);
    try check("zz", "24.22.2", false);
}

test "specifier bytes are neither coerced nor normalized" {
    const node = try std.SemanticVersion.parse("24.22.2");
    for ([_][]const u8{
        "__proto__", "toString", "constructor", "hasOwnProperty", "node:node:fs",
        "FS",        "fs/",      "fs\x00",      " fs",            "fs ",
        "./fs",      "node:",    "node:\xff",
    }) |name| try expect(!isCore(name, node));
}

test "node prefix was backported and is version dependent" {
    try check("assert", "0.0.0", true);
    try check("node:assert", "14.17.99", false);
    try check("node:assert", "14.18.0", true);
    try check("node:assert", "15.0.0", false);
    try check("node:assert", "16.0.0", true);
}

test "subpath availability changes within a major release" {
    try check("fs/promises", "10.0.0", true);
    try check("fs/promises", "10.1.0", false);
    try check("fs/promises", "13.99.0", false);
    try check("fs/promises", "14.0.0", true);
}

test "prefix-only names and backports" {
    try check("test", "24.22.2", false);
    try check("node:test", "16.17.0", true);
    try check("node:test", "17.9.1", false);
    try check("node:test", "18.0.0", true);
    try check("node:sqlite", "23.3.0", false);
    try check("node:sqlite", "23.4.0", true);
}

test "three disjoint ranges" {
    try check("wasi", "13.4.0", true);
    try check("wasi", "13.5.0", false);
    try check("wasi", "18.17.0", true);
    try check("wasi", "19.0.0", false);
    try check("wasi", "20.0.0", true);
}

test "the Node 26 target excludes removed internal modules" {
    try check("_stream_wrap", "1.4.0", false);
    try check("_stream_wrap", "1.4.1", true);
    try check("_stream_wrap", "24.22.2", true);
    try check("_stream_wrap", "26.15.1", false);
}

test "only the numeric parts of a semantic version affect lookup" {
    try check("node:vfs", "26.99.99+next", false);
    try check("node:vfs", "27.0.0-alpha.0", true);
    try check("net/promises", "27.0.0-rc.1+local", true);
    try check("node:net/promises", "27.0.0", true);
    try check("vfs", "27.0.0", false);
}
