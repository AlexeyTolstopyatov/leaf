// SPDX-License-Identifier: GPL-3.0-only
// SPDX-FileCopyrightText: 2026 Alexey Tolstopyatov (CoffeeLake)
//! Linker Script IR — the deserialized form of `link.zig.zon`.
//!
//! This module defines the high-level linking instructions:
//!   - how to locate the image in memory
//!   - explicit image base address
//!   - object files for each architecture/abi payload
//!   - resources embedded into read-only sections
//!
//! It intentionally does *not* import `linkprovider.zig` to avoid a
//! dependency cycle. Parsing of `link.zig.zon` is done by `LinkProvider`.
const std = @import("std");
const testing = std.testing;

const leaf = @import("leaf.zig");

const str = []const u8;

/// Image behaviour flags. Orthogonal to Module kind.
pub const Flags = struct {
    can_rebase: ?bool = true,
    has_relocs: ?bool = true,
    has_sign: ?bool = false,
    has_debug: ?bool = true,
    fixed_base: ?bool = false,
};

/// Entry point descriptor used by a payload.
pub const EntryPoint = struct { name: str, ptr: ?u32 = null };

/// One payload = one LOAD header + set of object files for a given arch/abi.
pub const Payload = struct {
    arch: leaf.Architecture,
    abi: leaf.Abi,
    base: ?u32 = null,
    objects: str,
    entry: ?EntryPoint = null,
};

/// Toolchain metadata recorded in the LINK section.
pub const ToolPair = struct { name: str, version: str };

/// A binary resource embedded into a read-only LEAF section.
pub const FileSysPair = struct {
    /// Section name where the resource bytes will be placed (e.g. ".font")
    name: str,
    /// File system path to read resource bytes and place into the object
    path: str,
};

/// Linker script IR — the deserialized form of `link.zig.zon`.
pub const LinkScript = struct {
    /// File system output object name. Program/rom image will be generated
    /// in the current working directory.
    name: str,
    /// Shorten module description, same with segmented DOS/Windows formats
    description: ?str = null,
    /// Module type flag. Flag is mandatory
    type: leaf.ModuleType,
    /// Target operating system for which this binary was linked
    platform: ?leaf.Platform = .Freestanding,
    /// Recommended (or maximum possible) operating system version
    platform_version: ?str = null,
    /// Minimal recommended operating system version
    minimal_version: ?str = null,
    /// File image version field. Flag is mandatory
    file: str,
    /// Program Image flags which loader needs to know for locating it in OS memory layout
    flags: Flags,
    /// Input objects which leaflink will try to link together independent
    /// of a target architecture. Usually those objects contain data bound
    /// with program text.
    ///
    /// This field is mandatory. Anyway you can return an empty set.
    /// If type == .ROM, the LEAFLINK passes this case next.
    objects: str,
    /// Input binaries which leaflink will embed without any binding with
    /// program text objects. Linker marks those sections as .Resource and
    /// read-only access.
    resources: ?[]const FileSysPair = null,
    /// Payloads are the same with LOAD_HEADER but contains strings instead of
    /// string pool offsets. All payloads are transformed into images of
    /// the program text for various architectures.
    ///
    /// This field is mandatory.
    loads: []const Payload,
    /// Toolkit array (fills by LEAFLINK automatically).
    tools: ?[]const ToolPair = null,
    /// Undocumented variant special artifact marks which manufacturer will
    /// place for authentication.
    info: ?[16]u8 = null,

    pub fn getPlatformVersion(self: LinkScript) str {
        return self.platform_version orelse "0.1";
    }

    pub fn getMinimalVersion(self: LinkScript) str {
        return self.minimal_version orelse "0.0";
    }
    pub fn getFileVersion(self: LinkScript) str {
        return self.file;
    }
};
