const std = @import("std");
const Allocator = std.mem.Allocator;
const Buffer = std.ArrayList(u8);

pub fn cleanPipeline(allocator: Allocator, input: []const u8, output: *Buffer) !void {
    var pipeline: Pipeline = .{
        .allocator = allocator,
        .scanner = .initCompleteInput(allocator, input),
        .output = output,
    };
    defer pipeline.scanner.deinit();

    pipeline.scan() catch |err| switch (err) {
        // Keep incomplete edits and merge conflicts visible to Git, in full.
        error.SyntaxError, error.UnexpectedEndOfInput, error.InvalidPipeline => {
            output.clearRetainingCapacity();
            try output.appendSlice(allocator, input);
        },
        else => return err,
    };
}

const Pipeline = struct {
    allocator: Allocator,
    scanner: std.json.Scanner,
    output: *Buffer,
    copied: usize = 0,

    const path = [_][]const u8{ "Profiles", "Groups", "Patchers", "LastSuccessfulRun" };

    fn scan(self: *Pipeline) !void {
        if (try self.scanner.next() != .object_begin) return error.InvalidPipeline;
        try self.object(0);
        if (try self.scanner.next() != .end_of_document) return error.SyntaxError;
        try self.output.appendSlice(self.allocator, self.scanner.input[self.copied..]);
    }

    // Only descend into the three arrays on the way to a patcher.
    fn object(self: *Pipeline, comptime depth: usize) !void {
        const scanner = &self.scanner;
        while (true) {
            const token = try scanner.nextAlloc(self.allocator, .alloc_if_needed);
            const key = switch (token) {
                .object_end => return,
                .string, .allocated_string => |s| s,
                else => unreachable,
            };
            defer if (token == .allocated_string) self.allocator.free(key);

            if (!std.mem.eql(u8, key, path[depth])) {
                try scanner.skipValue();
                continue;
            }

            // Peeking consumes the colon and whitespace, but not the value.
            const kind = try scanner.peekNextTokenType();
            if (depth == path.len - 1) {
                const start = scanner.cursor;
                try scanner.skipValue();
                try self.output.appendSlice(self.allocator, scanner.input[self.copied..start]);
                try self.output.appendSlice(self.allocator, "null");
                self.copied = scanner.cursor;
            } else if (kind == .array_begin) {
                _ = try scanner.next();
                while (true) switch (try scanner.next()) {
                    .object_begin => try self.object(depth + 1),
                    .array_end => break,
                    else => return error.InvalidPipeline,
                };
            } else {
                try scanner.skipValue();
            }
        }
    }
};

fn expectClean(input: []const u8, expected: []const u8) !void {
    var output: Buffer = .empty;
    defer output.deinit(std.testing.allocator);
    try cleanPipeline(std.testing.allocator, input, &output);
    try std.testing.expectEqualStrings(expected, output.items);
}

test "only patcher run snapshots change, preserving all surrounding bytes" {
    const prefix =
        \\{"LastSuccessfulRun":1,"Profiles":[{"Groups":[{"Patchers":[
        \\  {"TargetCommit":"abc","LastSuccessfulRun" :
    ++ "\t";
    const snapshot = "{\r\n  \"ProjectSubpath\":\"p\\\\p.csproj\", \"nested\":[\"}\\\"\",{}]\r\n}";
    const middle =
        \\, "Other":{"LastSuccessfulRun":true}},
        \\  {"LastSuccessfulRun":null},{"On":false}
        \\]}]},{"Groups":[{},{"Patchers":[{"Last\u0053uccessfulRun":
    ;
    const suffix = "}]}]}],\"Other\":1.00e-2}\r\n";
    const expected = prefix ++ "null" ++ middle ++ "null" ++ suffix;
    try expectClean(prefix ++ snapshot ++ middle ++ snapshot ++ suffix, expected);
    try expectClean(expected, expected);
}

test "an incomplete or conflicted file passes through without partial edits" {
    const pipeline =
        \\{"Profiles":[{"Groups":[{"Patchers":[{"LastSuccessfulRun":{}}]}]}]}
    ;
    for ([_][]const u8{ "", pipeline[0 .. pipeline.len - 1], pipeline ++ "\n<<<<<<< HEAD" }) |input|
        try expectClean(input, input);
}
