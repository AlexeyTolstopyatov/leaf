// SPDX-License-Identifier: GPL-3.0-only
// SPDX-FileCopyrightText: 2026 Alexey Tolstopyatov (CoffeeLake)
//
// LEAF Format rev 2.0
// 
// @machine: atvlg
// @creator: atolstopyatov20178@vk.com
//
//! LEAF format revision 2,0
//! The `_offset` postfix fields are file offset values
//! The `_ptr` postfix fields are virtual offsets what depend on the `LOAD::base`

/// Platform-independent part of the LEAF header is a FILE_HEADER.
/// Lives at the beginning of file. Fills strictly in Little Endian ordering.
/// Because of LEAF is a fat object format, the platform-independent part 
/// contains minimal set of characteristics which is necessary for loading process.  
/// 
/// The Little endianness has chosen specially because of time check of it.
/// 
/// I suppose that it would be better if I spent little more processor time
/// for reading some not-native integers than have a large container like FAT ELF
/// or forgotten W3 (see WIN386.EXE) of two independent programs. 
/// The program image must be a just program image and the metadata of it declared single time. 
pub const File = extern struct {
    magic: u32,
    module: ModuleType,
    flags: ModuleFlags, 
    loads_count: u16,
    sections_offset: u32,
    link_offset: u32,
    
    pub const MAGIC: u32 = 0x4C454146;
    pub const LEAF_VERSION: Version = .{
        .major = 2, 
        .minor = 0, 
        .revision = 0, 
        .build = 0,
    };

    pub fn testMagic(m: u32) bool {
        return m == MAGIC;
    }
    pub fn testVersion(m: Version) bool {
        return Version.eql(m, LEAF_VERSION);
    }
};

/// Image behaviour flags. Orthogonal to Module kind.
pub const ModuleFlags = packed struct(u8) {
    /// Code is position-independent Relocation table is missing.
    /// Loader may place image at any base without touching it
    no_relocs: bool = false,
    /// Image has a valid relocation table and can be rebased
    pie_capable: bool = false,
    /// Image must be loaded at image base. Overrides address randomizing
    fixed_base: bool = false,
    /// Image carries a valid signature section (required by HVCI-style checks)
    signed: bool = false,
    /// Image carries debug info in a section marked `Kind.Debug`
    debug_info: bool = false,
    
    _reserved: u3 = 0,
};

/// `LOAD_HEADER` is a continue of FILE_HEADER which defines a general
/// about loading specific. Based on fat architecture contains pure 32-bit base pointer
/// which starts a count for all virtual platform-dependent pointers 
/// The `FILE_HEADER->loads_count` defines the count of `LOAD_HEADER` structures count which
/// will be followed directly by the file header.
pub const Load = extern struct {
    /// Required CPU instruction set architecture
    cpu: Architecture,
    /// Application binary interface enum flag
    abi: Abi, 
    /// Target Platform  
    platform: Platform,
    /// Minimal version of Platform
    platform_version: Version,
    /// Count of file sections
    sections_count: u16,
    /// If image is fixed-base marked, that field defines a 
    /// virtual address which will be a start of program image location
    /// in operating virtual system memory
    base_ptr: u32,
    /// Virtual address of base relocations table
    relocs_ptr: u32,
    reloc_count: u32,
    /// Virtual address of `_start` procedure. In another words
    /// this is a location of program entry point or library initialization procedure in memory
    entry_ptr: u32
};

pub const Architecture = enum(u16) {
    /// None flag tells that image contains untyped/undefined machine code
    /// or might contain pseudocode.
    None = 0,
    /// Specific quantum gate set which will be read and execute by
    /// Tsu Quantum Simulator backends
    TsuQuantumSimulator = 1,
    IA32 = 2,
    IA32e = 3,
    AArch32 = 4,
    AArch64 = 5,
};

/// Module type enum must be defined at the linkage time
/// All zero-filled modules are defines as ImageError modules which will be 
/// discarded immediately. 
pub const ModuleType = enum(u8) {
    /// Module doesn't load in memory,
    /// loader returns success state but does nothing after module type checking 
    Discarded = 0,
    /// Module `entry_ptr` is a necessary field in the LOAD header,
    /// must be declared and not null.
    Executable = 1,
    /// Module `entry_ptr` is an initialization procedure pointer
    /// which may be missed or ignored by developers, (can be null)
    Library = 2,
    /// If module type checking resolves a driver module, the
    /// `ModuleFlags` must contain a `SIGNED`-bit and a special 
    /// signature must be embedded  
    Driver = 3,
};
/// (Unused in the metadata directly) enum which defines a 
/// unique operating system flag  
pub const Platform = enum(u16) {
    /// Operating system specific free program image.
    Freestanding = 0,
    /// Tosk OS program image
    Tosk = 1,
    /// Quantum Circuit(s) image which executes by TSU Quantum Simulator backend
    TsuQSimRuntime = 2
};
/// Based on Microsoft versioning the Version template struct
pub const Version = extern struct {
    major: u16,
    minor: u16,
    revision: u16,
    build: u16,

    pub fn eql(a: Version, b: Version) bool {
        return @as(u64, @bitCast(a)) == @as(u64, @bitCast(b));
    }
};
/// Application binary interface unique numbers
pub const Abi = enum(u16) {
    None = 0,
    C = 1,
    StandardCall = 2,
    FastCall = 3,
    MicrosoftX64 = 4,
    SystemV = 5,
};

pub const Tool  = extern struct {
    name_offset: u32,
    version: Version,
};
/// LINK_HEADER defines a non-resident part of LEAF header and uses
/// to store program image metadata "how application was made?"
pub const Link = extern struct {
    /// Target version (no resource blocks like Windows)
    file_version: Version,
    /// LEAF Format version
    fmt_version: Version,
    /// Description string offset. String is ASCII zero terminated
    desc_offset: u32,
    /// Count of `Tool` structures
    tools_count: u32,
    /// Offset to the `Tool` structures array from the beginning of file
    tools_offset: u32,
    /// Offset to the string pool (or a string table)
    strings_offset: u32,
    /// Any Manufacturer last words.
    oem_info: [16]u8
};

pub const Section = extern struct {
    load_index: u16,
    access: Access,
    chars: Characteristics,
    kind: Kind,
    file_shift: u8,    // lb(8) = 3 -> (1 << 3) = 8
    virtual_shift: u8,
    file_size: u32,
    virtual_size: u32,
    file_offset: u32, 
    virtual_ptr: u32,
    name_offset: u32,

    padding: u32, // see padding.c
    pub const Access = packed struct(u8) {
        read: bool = false,
        write: bool = false,
        execute: bool = false,
        _padding: u5 = 0,

        pub fn full(s: Access) bool {
            return s.read and s.write and s.execute;
        }
    };

    pub const Characteristics = packed struct(u8) {
        /// Loader skips this section entirely. (exists only in file)
        discarded: bool = false,
        shared: bool = false,
        paged: bool = false,
        cached: bool = false, 
        resource: bool = false,
        _padding: u3 = 0,

        pub fn isDangerous(c: Characteristics, a: Access) bool {
            // resource sections must never be writable or executable
            return c.resource and (a.write or a.execute);
        }
    };
    /// Optional operating system hint what the goal of given section  
    pub const Kind = enum(u8) {
        Pure = 0,
        Init = 1,     // constructor code/data
        Runtime = 2,  // loaded first, before entry
        Deinit = 3,   // destructor code/data
        Debug = 4,    // not mapped at runtime
        Signature = 5,// Must be present in Drivers 
    };
};

pub const ExportType = enum(u8) {
    Code = 0,
    Data = 1,
};

pub const RelocationBundle = packed struct {
    arch: Architecture,
    rec_count: u16,
    virtual_ptr: u32,
};
/// Relocation record repeats the PE base relocation record
/// This layout is very compact and universal (what I found ever) and
/// might be adopted for various architectures
pub const Relocation = packed struct(u16) {
    offset: u12,
    kind: Kind,
    
    pub const Kind = enum(u4) {
        /// Block 32/64 bit alignment
        Alignment = 0,
        /// Data/Absolute pointer
        /// Total rebase of absolute value
        /// ```
        /// *(u32*)ptr += delta
        /// ```
        Direct32 = 1,
        /// Data/Absolute pointer
        /// Total rebase of absolute value
        /// ```
        /// *(u64*)ptr += delta
        /// ```
        Direct64 = 2,
        /// Relative 32-bit address uses for x86 jumps or procedure calls
        /// ```
        /// *(i32*)ptr += delta // applies when pages loads with different offsets
        /// ```
        Relative32 = 3,
        /// AArch64 ADRP
        /// 21-bit offset of the 4K page: [30:29]/[23:5] 
        Page21 = 4,
        /// AArch64 ADD / LDR imm12
        /// The 12-bit internal offset [21:10] including page shift  
        PageOff12 = 5,
        /// AArch32/+Thumb2 pair uses in `MOVW`
        Low16 = 6,
        /// AArch32/+Thumb2 pair uses in `MOVT`
        High16 = 7,
    };
};
const testing = @import("std").testing;
const debug = @import("std").debug;

/// Test functional which tells explicit memory layout
/// (To see correct result, type must be packed!).
/// 
/// All passed types then mark as extern to escape unexpected zig pointer alignments
fn is_linear(t: type) bool {
    debug.print("\r\n{s}: 0x{X}/{} bytes\r\n", .{@typeName(t), @sizeOf(t), @sizeOf(t)});
    return (@sizeOf(t) % 0x10) == 0;
}

test "FILE_HEADER" {
    // 1/1 leaf.test.FILE_HEADER...
    // leaf.File: 0x10/16 bytes
    // OK
    // All 1 tests passed.
    try testing.expect(is_linear(File));
}

test "LOAD_HEADER" {
    //[2026-12-05T16:52:10.380Z] Running test: leaf.zig - LOAD_HEADER
    //1/1 leaf.test.LOAD_HEADER...
    //leaf.Load: 0x20/32 bytes
    //OK
    //All 1 tests passed.
    try testing.expect(is_linear(Load));
}

test "SECTION_RECORD" {
    // 1/1 leaf.test.SECTION_RECORD...
    // leaf.Section: 0x20/32 bytes
    // OK
    // All 1 tests passed.
    try testing.expect(is_linear(Section));
}

test "LINK_HEADER" {    
    // [2026-12-05T16:42:27.601Z] Running test: leaf.zig - LINK_HEADER
    // 1/1 leaf.test.LINK_HEADER...
    // leaf.Link: 0x30/48 bytes
    // OK
    // All 1 tests passed.
    try testing.expect(is_linear(Link));
}
