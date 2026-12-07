// SPDX-License-Identifier: GPL-3.0-only
// SPDX-FileCopyrightText: 2026 Alexey Tolstopyatov (CoffeeLake)
//! Export section (.export.<arch>) layout is not necessary detail of LEAF format that's
//! it has own file scope. 

pub const ExportType = enum(u8) {
    Code = 0,
    Data = 1,
    /// Forwarder entry point. (Under construction!)
    Redirect = 2
};

pub const ExportBundle = extern struct {
    load_index: u16,
    type: ExportType,
    count: u8,
};

pub const Export = extern struct {
    entry_ptr: u32,
    name_offset: u32,
};
