// SPDX-License-Identifier: GPL-3.0-only
// SPDX-FileCopyrightText: 2026 Alexey Tolstopyatov (CoffeeLake)
//! Linkage module is a main module/structure which transforms various container types
//! into LEAF format using `link.zig.zon` files and input files.
const std = @import("std");
const testing = std.testing;
const Allocator = std.mem.Allocator;
const leaf = @import("leaf.zig");
const link = @import("link.zig");

const str = []const u8;

const provider = @This();

/// Holds the parsed linker script with os heap allocator which is uses to
/// allocate it. Caller must deconstruct and free all script resources after usage
pub const LinkProvider = struct {
    allocator: Allocator,
    script: link.LinkScript,

    pub fn deinit(self: *LinkProvider) void {
        std.zon.parse.free(self.allocator, self.script);
    }
};

pub fn deinit(allocator: Allocator, value: link.LinkScript) void {
    std.zon.parse.free(allocator, value);
}

pub fn provideFromBytesAlloc(
    allocator: Allocator,
    source: [:0]const u8,
) !LinkProvider {
    var diag: std.zon.parse.Diagnostics = .{};
    defer diag.deinit(allocator);

    const parsed = std.zon.parse.fromSliceAlloc(
        link.LinkScript,
        allocator,
        source,
        &diag,
        .{},
    ) catch |err| {
        std.log.debug("{f}\r\n", .{diag});
        return err;
    };

    return .{ .allocator = allocator, .script = parsed };
}

pub fn provideFromFileAlloc(
    allocator: Allocator,
    io: std.Io,
    path: []const u8,
) !LinkProvider {
    const cwd = std.Io.Dir.cwd();
    
    const buffer = try std.Io.Dir.readFileAlloc(
        cwd,
        io,
        path,
        allocator,
        .limited(1024 * 1024), // <-- change to actual file size
    );
    defer allocator.free(buffer);

    const z_source = try allocator.dupeZ(u8, buffer);
    defer allocator.free(z_source);

    return provideFromBytesAlloc(allocator, z_source);
}

pub const VersionParseError = error{
    EmptyVersion,
    TooManyComponents,
    InvalidCharacter,
    Overflow,
};

pub fn parseVersion(ver_str: []const u8) VersionParseError!leaf.Version {
    if (ver_str.len == 0) return VersionParseError.EmptyVersion;

    const clean = if (std.mem.indexOfAny(u8, ver_str, "-+")) |idx|
        ver_str[0..idx]
    else
        ver_str;

    if (clean.len == 0) return VersionParseError.EmptyVersion;

    var parts: [4]u16 = .{ 0, 0, 0, 0 };
    var count: usize = 0;

    var it = std.mem.splitScalar(u8, clean, '.');
    while (it.next()) |token| {
        if (count >= 4) return VersionParseError.TooManyComponents;
        if (token.len == 0) return VersionParseError.InvalidCharacter;

        parts[count] = std.fmt.parseInt(u16, token, 10)
            catch |err| switch (err) {
                error.Overflow => return VersionParseError.Overflow,
                error.InvalidCharacter => return VersionParseError.InvalidCharacter,
            };
        count += 1;
    }

    return .{
        .major = parts[0],
        .minor = parts[1],
        .revision = parts[2],
        .build = parts[3],
    };
}

test "parseVersion: valid formats" {
    try testing.expect(
        leaf.Version.eql(
            try parseVersion("1.0"),
            .{ .major = 1, .minor = 0, .revision = 0, .build = 0 },
        ),
    );

    try testing.expect(
        leaf.Version.eql(
            try parseVersion("0.16.0"),
            .{ .major = 0, .minor = 16, .revision = 0, .build = 0 },
        ),
    );

    try testing.expect(
        leaf.Version.eql(
            try parseVersion("2.1.3.45"),
            .{ .major = 2, .minor = 1, .revision = 3, .build = 45 },
        ),
    );

    try testing.expect(
        leaf.Version.eql(
            try parseVersion("0.16.0-dev.42"),
            .{ .major = 0, .minor = 16, .revision = 0, .build = 0 },
        ),
    );
}
// PASSED
test "Read version from string" {
    try testing.expectError(
        VersionParseError.EmptyVersion,
        parseVersion(""),
    );
    try testing.expectError(
        VersionParseError.TooManyComponents,
        parseVersion("1.2.3.4.5"),
    );
    try testing.expectError(
        VersionParseError.InvalidCharacter,
        parseVersion("1..0"),
    );
    try testing.expectError(
        VersionParseError.InvalidCharacter,
        parseVersion("1.a"),
    );
    try testing.expectError(
        VersionParseError.Overflow,
        parseVersion("70000.0"),
    );
}
// PASSED
test "Deserialize Linker Script" {
    const allocator = testing.allocator;

    const script_str: [:0]const u8 =
    \\.{
    \\    .name = "init.leaf",
    \\    .description = "Tosk OS Init Module",
    \\    .type = .Executable,
    \\    .flags = .{
    \\        .has_relocs = true,
    \\        .can_rebase = false,
    \\        .fixed_base = true,
    \\        .has_sign = false,
    \\        .has_debug = false
    \\    },
    \\    .objects = "./out/*uni*.obj",
    \\    .resources = .{
    \\        .{ .name = ".font", .path = "./ibmvga_8x8.bin" },
    \\    },
    \\    .loads = .{
    \\        .{
    \\            .arch = .IA32e,
    \\            .abi = .C,
    \\            .entry = .{ .name = "main", .ptr = 0x1000 },
    \\            .base = 0,
    \\            .objects = "./out/*x86-64.obj",
    \\        },
    \\    },
    \\    .file = "1.0",
    \\    .tools = .{
    \\        .{ .name = "zig", .version = "0.16.0" },
    \\    },
    \\}
    ;

    var lds = try provider.provideFromBytesAlloc(allocator, script_str);
    defer lds.deinit();

    const ir = lds.script;
    try testing.expectEqualStrings("init.leaf", ir.name);
    try testing.expectEqual(leaf.ModuleType.Executable, ir.type);

    try testing.expectEqual(@as(usize, 1), ir.loads.len);
    try testing.expectEqual(leaf.Architecture.IA32e, ir.loads[0].arch);
    try testing.expectEqual(@as(u32, 0x1000), ir.loads[0].entry.?.ptr.?);
}

