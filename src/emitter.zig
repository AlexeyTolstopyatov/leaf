// SPDX-License-Identifier: GPL-3.0-only
// SPDX-FileCopyrightText: 2026 Alexey Tolstopyatov (CoffeeLake)
//! LEAF Program Image Emitter transforms `LinkScript` IR and resolved sections
//! into a flat binary LEAF image.

const std = @import("std");
const testing = std.testing;
const Allocator = std.mem.Allocator;

const leaf = @import("leaf.zig");
const link = @import("link.zig");
const provider = @import("provider.zig");

pub const RESOURCE_LOAD_INDEX: u16 = 0xFFFF;
pub const MAX_RESOURCE_SIZE: usize = 64 * 1024 * 1024; // 64 MiB

pub const SectionSpec = struct {
    name: []const u8,
    load_index: u16 = RESOURCE_LOAD_INDEX,
    access: leaf.Section.Access = .{ .read = true },
    chars: leaf.Section.Characteristics = .{},
    kind: leaf.Section.Kind = .Pure,
    file_shift: u8 = 4, // 16 bytes
    virtual_shift: u8 = 12, // 4096 bytes
    data: []const u8,
};

const SectionIR = struct {
    name_str_offset: u32,
    load_index: u16,
    access: leaf.Section.Access,
    chars: leaf.Section.Characteristics,
    kind: leaf.Section.Kind,
    file_shift: u8,
    virtual_shift: u8,
    data: []u8, // owned by Emitter
};

const StringSet = struct {
    buf: std.ArrayList(u8),
    map: std.StringHashMap(u32),

    pub fn init(allocator: Allocator) StringSet {
        return .{
            .buf = .empty,
            .map = std.StringHashMap(u32).init(allocator),
        };
    }

    pub fn deinit(self: *StringSet, allocator: Allocator) void {
        self.buf.deinit(allocator);
        self.map.deinit();
    }

    pub fn add(
        self: *StringSet,
        allocator: Allocator,
        str: []const u8,
    ) !u32 {
        if (self.buf.items.len == 0) {
            try self.buf.append(allocator, 0);
        }
        if (str.len == 0) return 0;

        if (self.map.get(str)) |existing_offset| {
            return existing_offset;
        }

        const offset: u32 = @intCast(self.buf.items.len);
        try self.buf.appendSlice(allocator, str);
        try self.buf.append(allocator, 0);
        try self.map.put(str, offset);
        return offset;
    }
};

fn alignUp32(val: u32, alignment: u32) u32 {
    if (alignment <= 1) return val;
    const mask = alignment - 1;
    return (val + mask) & ~mask;
}

pub const Emitter = struct {
    allocator: Allocator,
    io: std.Io,
    strings: StringSet,
    sections: std.ArrayList(SectionIR),

    pub fn init(allocator: Allocator, io: std.Io) Emitter {
        return .{
            .allocator = allocator,
            .io = io,
            .strings = StringSet.init(allocator),
            .sections = .empty,
        };
    }

    pub fn deinit(self: *Emitter) void {
        for (self.sections.items) |sec| {
            if (sec.data.len > 0) self.allocator.free(sec.data);
        }
        self.sections.deinit(self.allocator);
        self.strings.deinit(self.allocator);
    }

    pub fn addSection(self: *Emitter, spec: SectionSpec) !void {
        const owned_data = try self.allocator.dupe(u8, spec.data);
        errdefer self.allocator.free(owned_data);

        const name_rel = try self.strings.add(self.allocator, spec.name);
        try self.sections.append(
            self.allocator,
            .{
                .name_str_offset = name_rel,
                .load_index = spec.load_index,
                .access = spec.access,
                .chars = spec.chars,
                .kind = spec.kind,
                .file_shift = spec.file_shift,
                .virtual_shift = spec.virtual_shift,
                .data = owned_data,
            },
        );
    }

    pub fn addResourceFile(
        self: *Emitter,
        section_name: []const u8,
        file_path: []const u8,
    ) !void {
        const cwd = std.Io.Dir.cwd();
        const file_bytes = try std.Io.Dir.readFileAlloc(
            cwd,
            self.io,
            file_path,
            self.allocator,
            .limited(MAX_RESOURCE_SIZE),
        );
        errdefer self.allocator.free(file_bytes);

        const name_rel = try self.strings.add(
            self.allocator,
            section_name,
        );
        try self.sections.append(
            self.allocator,
            .{
                .name_str_offset = name_rel,
                .load_index = RESOURCE_LOAD_INDEX,
                .access = .{ .read = true },
                .chars = .{ .resource = true, .cached = true },
                .kind = .Pure,
                .file_shift = 4,
                .virtual_shift = 12,
                .data = file_bytes,
            },
        );
    }

    /// Загружает все ресурсы и (в будущем) объектные файлы из `LinkScript`.
    pub fn addFromScript(self: *Emitter, script: link.LinkScript) !void {
        if (script.resources) |resources| {
            for (resources) |res| {
                try self.addResourceFile(res.name, res.path);
            }
        }
    }

    /// Собирает плоский бинарный образ LEAF в выделенный буфер.
    pub fn buildBytes(self: *Emitter, script: link.LinkScript) ![]u8 {
        const desc_rel_offset = if (script.description) |desc|
            try self.strings.add(self.allocator, desc)
        else
            0;

        const user_tools = script.tools orelse &.{};
        const total_tools_count: u32 = @intCast(1 + user_tools.len);

        var tool_records = try self.allocator.alloc(
            leaf.Tool,
            total_tools_count,
        );
        defer self.allocator.free(tool_records);

        tool_records[0] = .{
            .name_offset = try self.strings.add(
                self.allocator,
                "LEAFLINK",
            ),
            .version = leaf.File.LEAF_VERSION,
        };

        for (user_tools, 0..) |t, idx| {
            tool_records[idx + 1] = .{
                .name_offset = try self.strings.add(
                    self.allocator,
                    t.name,
                ),
                .version = try provider.parseVersion(t.version),
            };
        }

        if (self.strings.buf.items.len == 0) {
            try self.strings.buf.append(self.allocator, 0);
        }

        // Расчет смещений
        const file_hdr_size: u32 = @sizeOf(leaf.File);
        const loads_count: u16 = @intCast(script.loads.len);
        const loads_array_size: u32 = @as(u32, loads_count)
            * @sizeOf(leaf.Load);

        const link_offset: u32 = file_hdr_size + loads_array_size;
        const link_hdr_size: u32 = @sizeOf(leaf.Link);

        const tools_offset: u32 = link_offset + link_hdr_size;
        const tools_array_size: u32 = total_tools_count
            * @sizeOf(leaf.Tool);

        const strings_base_offset: u32 = tools_offset + tools_array_size;
        const strings_size: u32 = @intCast(self.strings.buf.items.len);

        const sections_count: u16 = @intCast(self.sections.items.len);
        const sections_offset: u32 = alignUp32(
            strings_base_offset + strings_size,
            0x10,
        );
        const sections_array_size: u32 = @as(u32, sections_count)
            * @sizeOf(leaf.Section);

        for (tool_records) |*tr| {
            if (tr.name_offset != 0) tr.name_offset += strings_base_offset;
        }

        var section_records = try self.allocator.alloc(
            leaf.Section,
            sections_count,
        );
        defer self.allocator.free(section_records);

        var cur_file_offset: u32 = sections_offset + sections_array_size;
        var cur_virtual_ptr: u32 = 0x1000;

        for (self.sections.items, 0..) |psec, i| {
            const file_align: u32 = @as(u32, 1)
                << @intCast(psec.file_shift);
            const virt_align: u32 = @as(u32, 1)
                << @intCast(psec.virtual_shift);

            cur_file_offset = alignUp32(cur_file_offset, file_align);
            cur_virtual_ptr = alignUp32(cur_virtual_ptr, virt_align);

            const data_len: u32 = @intCast(psec.data.len);
            const abs_name_offset: u32 = if (psec.name_str_offset != 0)
                strings_base_offset + psec.name_str_offset
            else
                0;

            section_records[i] = .{
                .load_index = psec.load_index,
                .access = psec.access,
                .chars = psec.chars,
                .kind = psec.kind,
                .file_shift = psec.file_shift,
                .virtual_shift = psec.virtual_shift,
                .file_size = data_len,
                .virtual_size = data_len,
                .file_offset = cur_file_offset,
                .virtual_ptr = cur_virtual_ptr,
                .name_offset = abs_name_offset,
                .padding = 0,
            };

            cur_file_offset += data_len;
            cur_virtual_ptr += data_len;
        }

        const total_file_size: u32 = alignUp32(cur_file_offset, 0x10);

        const file_header = leaf.File{
            .magic = leaf.File.MAGIC,
            .version = leaf.File.LEAF_VERSION,
            .module = script.type,
            .flags = .{
                .has_relocs = script.flags.has_relocs orelse false,
                .can_rebase = script.flags.can_rebase orelse true,
                .fixed_base = script.flags.fixed_base orelse false,
                .has_sign = script.flags.has_sign orelse false,
                .has_debug = script.flags.has_debug orelse false,
            },
            .loads_count = loads_count,
            .sections_count = sections_count,
            .sections_offset = sections_offset,
            .link_offset = link_offset,
        };

        var load_records = try self.allocator.alloc(
            leaf.Load,
            loads_count,
        );
        defer self.allocator.free(load_records);

        const platform = script.platform orelse .Freestanding;
        const plat_ver = try provider.parseVersion(
            script.getPlatformVersion(),
        );
        const minimal_ver = try provider.parseVersion(
            script.getMinimalVersion(),
        );

        for (script.loads, 0..) |ld, i| {
            load_records[i] = .{
                .cpu = ld.arch,
                .abi = ld.abi,
                .platform = platform,
                .platform_version = plat_ver,
                .minimal_version = minimal_ver,
                .base_ptr = ld.base orelse 0,
                .entry_ptr = if (ld.entry) |e| (e.ptr orelse 0) else 0,
                .relocs_offset = 0,
                .relocs_size = 0,
                ._reserved = 0,
            };
        }
        const zeros: [16]u8 = .{0} ** 16;

        const link_header = leaf.Link{
            .file_version = try provider.parseVersion(
                script.getFileVersion(),
            ),
            .fmt_version = leaf.File.LEAF_VERSION,
            .desc_offset = if (desc_rel_offset != 0)
                strings_base_offset + desc_rel_offset
            else
                0,
            .tools_count = total_tools_count,
            .tools_offset = tools_offset,
            ._reserved = 0,
            .oem_info = script.info orelse zeros,
        };
        var out = try self.allocator.alloc(u8, total_file_size);
        @memset(out, 0);
        @memcpy(out[0..file_hdr_size], std.mem.asBytes(&file_header));
        if (loads_count > 0) {
            @memcpy(
                out[file_hdr_size..file_hdr_size + loads_array_size],
                std.mem.sliceAsBytes(load_records),
            );
        }
        @memcpy(
            out[link_offset..link_offset + link_hdr_size],
            std.mem.asBytes(&link_header),
        );
        if (total_tools_count > 0) {
            @memcpy(
                out[tools_offset..tools_offset + tools_array_size],
                std.mem.sliceAsBytes(tool_records),
            );
        }
        @memcpy(
            out[strings_base_offset..strings_base_offset + strings_size],
            self.strings.buf.items,
        );
        if (sections_count > 0) {
            @memcpy(
                out[
                    sections_offset..sections_offset + sections_array_size
                ],
                std.mem.sliceAsBytes(section_records),
            );
        }
        for (self.sections.items, section_records) |psec, srec| {
            if (psec.data.len > 0) {
                @memcpy(
                    out[
                        srec.file_offset..srec.file_offset + srec.file_size
                    ],
                    psec.data,
                );
            }
        }
        return out;
    }
    /// Собирает образ и записывает его на диск по пути script.name.
    pub fn buildFile(self: *Emitter, script: link.LinkScript) !void {
        const image_bytes = try self.buildBytes(script);
        defer self.allocator.free(image_bytes);
        const cwd = std.Io.Dir.cwd();
        const out_file = try cwd.createFile(
            self.io,
            script.name,
            .{ .truncate = true },
        );
        defer out_file.close(self.io);
        try out_file.writeStreamingAll(self.io, image_bytes);
    }
};
test "Emit minimal .leaf image with resources" {
    const allocator = testing.allocator;
    const io = testing.io;
    var tmp = testing.tmpDir(.{});
    defer tmp.cleanup();
    const dummy_font = [_]u8{
        0xAA,
        0xBB,
        0xCC,
        0xDD,
        0x11,
        0x22,
        0x33,
        0x44,
    };
    try tmp.dir.writeFile(
        io,
        .{ .sub_path = "test_font.bin", .data = &dummy_font },
    );
    var path_buf: [std.fs.max_path_bytes]u8 = undefined;
    // Ignore stack garbage
    const path_len = try tmp.dir.realPathFile(
        io,
        "test_font.bin",
        &path_buf,
    );
    const font_path = path_buf[0..path_len];
    const script = link.LinkScript{
        .name = "test_out.leaf",
        .description = "Unit Test Image",
        .type = .Executable,
        .platform = .Tosk,
        .platform_version = "0.1",
        .file = "1.0",
        .flags = .{ .fixed_base = true },
        .objects = "",
        .resources = &.{.{ .name = ".font", .path = font_path }},
        .loads = &.{
            .{
                .arch = .IA32e,
                .abi = .C,
                .base = 0,
                .objects = "",
                .entry = .{ .name = "main", .ptr = 0x1000 },
            },
        },
        .tools = &.{.{ .name = "zig", .version = "0.16.0" }},
    };
    var em = Emitter.init(allocator, io);
    defer em.deinit();

    try em.addFromScript(script);
    
    const image = try em.buildBytes(script);
    defer allocator.free(image);
    
    const fhdr = std.mem.bytesAsValue(
        leaf.File,
        image[0..@sizeOf(leaf.File)],
    );
    
    try testing.expect(leaf.File.testMagic(fhdr.magic));
    try testing.expect(leaf.File.testVersion(fhdr.version));
    try testing.expectEqual(@as(u16, 1), fhdr.loads_count);
    try testing.expectEqual(@as(u16, 1), fhdr.sections_count);
    
    const sec_slice = image[
        fhdr.sections_offset..fhdr.sections_offset + @sizeOf(leaf.Section)
    ];
    const shdr = std.mem.bytesAsValue(leaf.Section, sec_slice);
    
    try testing.expectEqual(RESOURCE_LOAD_INDEX, shdr.load_index);
    try testing.expectEqual(@as(u32, dummy_font.len), shdr.file_size);
    try testing.expect(shdr.chars.resource);
    const name: [*:0]const u8 = @ptrCast(image.ptr + shdr.name_offset);
    
    try testing.expectEqualStrings(".font", std.mem.span(name));
    const embedded_bytes = image[
        shdr.file_offset..shdr.file_offset + shdr.file_size
    ];
    try testing.expectEqualSlices(u8, &dummy_font, embedded_bytes);

    const cwd = std.Io.Dir.cwd();
    const image_file = try cwd.createFile(testing.io, "font.leaf", .{});

    try image_file.writeStreamingAll(testing.io, image);
}
