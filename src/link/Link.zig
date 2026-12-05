//!
//! Link.zig is a deserialized model of `link.zig.zon` which applies
//! to link application module from sources/objects.
//! 
const this = @This();
const exec = @import("../leaf.zig");
const Link = exec.Link;

///
/// link.zon section definition
/// 
const Section = struct {
    name: ?[]const u8,
    discarded: ?bool,
    alignment_shift: ?u16,
};

name: []const u8,
description: ?[]const u8,
sections: ?[]Section,

