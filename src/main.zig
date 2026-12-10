// SPDX-License-Identifier: GPL-3.0-only
// SPDX-FileCopyrightText: 2026 Alexey Tolstopyatov (CoffeeLake)
//
// @machine: atvlg
// @creator: atolstopyatov20178@vk.com
//
const std = @import("std");
const Io = std.Io;
const LinkProvider = @import("provider.zig");
const link = @import("link.zig");
const Emitter = @import("emitter.zig").Emitter;

pub const Context = struct {
    io: *const std.Io,
    alloc: *const std.mem.Allocator,
    stdout: *std.Io.File.Writer,
};

pub var ctx: Context = undefined;

pub fn main(init: std.process.Init) !void {
    // Prints to stderr, unbuffered, ignoring potential errors.
    // This is appropriate for anything that lives as long as the process.
    const arena: std.mem.Allocator = init.arena.allocator();

    // Accessing command line arguments:
    //      0 -> .\leaf.exe
    //const args = try init.minimal.args.toSlice(arena);

    // In order to do I/O operations need an `Io` instance.
    const io = init.io;
    // Stdout is for the actual output of your application, for example if you
    // are implementing gzip, then only the compressed bytes should be sent to
    // stdout, not any debugging messages.
    var stdout_buffer: [0x1000]u8 = undefined;
    var stdout_file_writer: Io.File.Writer = .init(
        .stdout(),
        io,
        &stdout_buffer,
    );
    var stdout_writer = &stdout_file_writer.interface;

    ctx = Context{
        .alloc = &arena,
        .io = &io,
        .stdout = &stdout_file_writer,
    };

    const args = try init.minimal.args.toSlice(arena);
    if (args.len == 2) {
        if (std.mem.eql(u8, args[1], "help")) {
            try ctx.stdout.interface.print(
                \\ 
                \\Usage:
                \\Calling leaflink by itself name without any arguments is supposing
                \\to have "link[.zig].zon" file in current working directory.
                \\  
                \\  ~$ leaflink # <-- link.zig.zon or link.zon must be located near
                \\ 
                \\First argument after linker name is c-like shortened embeded command name
                \\  help - output this text
                \\  version - version of linker
                \\  ofver - object format version
                \\  with - set explicit path to the link[.zig].zon manifest (not just directory!)
                \\  
                \\  ~$ leaflink with ./scripts/link-release.zig.zon
                \\ 
                ,
                .{},
            );
        }
        else if (std.mem.eql(u8, "zig", args[1])) {
            try ctx.stdout.interface.print(
                "All your {s} are belong to us\r\n",
                .{"codebase"},
            );
        } else {
            try ctx.stdout.interface.print(
                "What does the \"{s}\" mean? Anyway, print help\r\n",
                .{args[1]},
            );
        }
    } else if (std.mem.eql(u8, args[1], "with")) {
        try buildManifest(arena, io, stdout_writer, args[2]);
    } else {
        try ctx.stdout.interface.print("Too long. Didn't read.\r\n", .{});
    }

    if (args.len == 1) {
        try buildManifest(arena, io, stdout_writer, "link.zig.zon");
    }

    try stdout_writer.flush(); // Don't forget to flush!
}

fn buildManifest(allocator: std.mem.Allocator, io: std.Io, stdout: *Io.Writer, manifest_path: []const u8) !void {
    var lp = try LinkProvider.provideFromFileAlloc(allocator, io, manifest_path);
    defer lp.deinit();

    var em = Emitter.init(allocator, io);
    defer em.deinit();

    try em.addFromScript(lp.script);
    try em.buildFile(lp.script);

    try stdout.print("Linked '{s}' successfully.\n", .{lp.script.name});
}