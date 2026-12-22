const std = @import("std");
const git = @import("git.zig");
const mo2 = @import("mo2.zig");
const synthesis = @import("synthesis.zig");

fn selectFilter(args: []const [:0]const u8) !git.Clean {
    if (args.len != 2) return error.InvalidMode;
    if (std.mem.eql(u8, args[1], "config")) return mo2.cleanConfig;
    if (std.mem.eql(u8, args[1], "meta")) return mo2.cleanMeta;
    if (std.mem.eql(u8, args[1], "synthesis")) return synthesis.cleanPipeline;
    return error.InvalidMode;
}

pub fn main(init: std.process.Init) !void {
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    try git.run(init, try selectFilter(args));
}

test "startup requires exactly one valid mode" {
    _ = try selectFilter(&.{ "filter", "config" });
    _ = try selectFilter(&.{ "filter", "meta" });
    _ = try selectFilter(&.{ "filter", "synthesis" });
    for ([_][]const [:0]const u8{ &.{"filter"}, &.{ "filter", "unknown" }, &.{ "filter", "meta", "extra" } }) |args|
        try std.testing.expectError(error.InvalidMode, selectFilter(args));
}
