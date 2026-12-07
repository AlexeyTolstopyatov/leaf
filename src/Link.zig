// SPDX-License-Identifier: GPL-3.0-only
// SPDX-FileCopyrightText: 2026 Alexey Tolstopyatov (CoffeeLake)
//! Linkage module is a main module/structure which transforms various container types
//! into LEAF format using `link_<arch>.zig.zon` files and input files
//!
//! Expecting usage
//! ```
//! ~$ leaflink
//! ```
//! 
//! but link.zig.zon is a huge layout of linking instructions:
//!     - how to locate image
//!     - explicit image base address
//!     - objects for each architecture
//!     and more 
//!
const LinkIR = @This();
const std = @import("std");
const testing = std.testing;
const debug = std.debug;

const leaf = @import("leaf.zig");
const FileHeader = leaf.File;
const LoadHeader = leaf.Load;
const LinkHeader = leaf.Link;
const SectionHeader = leaf.Section;
const RelocationBundleHeader = leaf.RelocationBundle;
const RelocationHeader = leaf.Relocation;

const mutstr = []u8;
const str = []const u8;

const Payload = struct {
    arch: leaf.Architecture,
    abi: leaf.Abi,
    base: ?u32 = null,
    objects: str,
    entry: ?EntryPoint = null,
};

const EntryPoint = struct {
    name: str,
    ptr: ?u32 = null
};

const ToolPair = struct {
    name: str,
    version: str
};

const FileSysPair = struct {
    /// Section name where the resource bytes will be placed
    name: str,
    /// File system path to read resource bytes and place it in object
    path: str
};
/// File system output object name. Program/rom image will be generated
/// in the current working directory.
name: str,
/// Shorten module description, same with segmented DOS/Windows formats
description: ?str = null,
/// Module type flag. Flag is mandatory
type: leaf.ModuleType,
/// File image version field. Flag is mandatory
file: str,
/// Input objects which leaflink will try to link together 
/// independent of a target architecture. Usually those objects contains
/// data which bound with program text.
///
/// This field is mandatory. Anyway you can return an empty set
/// If type == .ROM, the LEAFLINK passes this case next.  
objects: str,
/// Input binaries which leaflink will embed without any binding with 
/// program text objects. 
/// 
/// Example: NULL pages, compressed logo of product and any easter egg.
/// Linker marks those sections as .Resource and read-only access. 
/// Despite the fact that section access might be changed (to read-execute),
/// loader couldn't map virtual protections for this case.
resources: ?[]const FileSysPair = null,
/// Payloads are the same with LOAD_HEADER but contains strings instead of
/// string pool offsets. All payloads are transforms into images of 
/// the program text for various architectures 
/// 
/// This field is mandatory
loads: []const Payload,
/// Toolkit array (fills by LEAFLINK automatically). 
tools: ?[]const ToolPair = null,
/// Undocumented variant special artifact marks
/// which manufacturer will place for authentication.
info: ?[16]u8 = null,

/// Creates a Linker script IR instance from file by given path
pub fn init(link_path: []const u8) !LinkIR {
    _ = link_path;
    
    return std.Io.UnexpectedError;
}