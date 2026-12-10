// SPDX-License-Identifier: Apache-2.0
// SPDX-FileCopyrightText: 2026 Alexey Tolstopyatov (CoffeeLake)

= Файловый заголовок

Файловый заголовок или `FILE_HEADER` расплолагается в самом начале файла и содержит 
ASCII подпись размером в 4-байта, по которой можно определить данный формат.
На самом деле, не так-то и много данных нужно загрузчику, чтобы расположить образ программы в памяти операционной системы.

#figure(
  [
    ```
    ┌─────┬─────┬─────┬─────┐
    │      magic_ascii      │
    ├─────┼─────┼─────┼─────┤ 
    │  fmt_maj  │  fmt_min  │
    ├─────┼─────┼─────┼─────┤ 
    │  fmt_rev  │  fmt_bld  │
    ├─────┼─────┼─────┼─────┤ 
    │ typ │ flg │  load_cnt │
    ├─────┼─────┼─────┼─────┤ 
    │  sect_cnt │           │
    ├─────┼─────┼─────┼─────┤ 
    │       sect_offset     │
    ├─────┼─────┼─────┼─────┤ 
    │       link_offset     │
    ├─────┼─────┼─────┼─────┤ 
    │                       │ 
    └─────┴─────┴─────┴─────┘
    ```
  ],
  caption: [Представление `LOAD_HEADER` в памяти]
) <file_header>

Размер файлового заголовка составляет ровно 32 байта, с целью выравнивания вверх по 16 байт.
Это платформо-независмая часть программы и читается она всегда в порядке заполнения байт 
от младшего к старшему, (англ. "Little Endian"). 
Такой выбор был сделан не случайно, а с упором на статистику, так как подовляющее 
большинство сегодня используемых процессоров работают именно в таком режиме.
А процессоры с порядком заполнения слова от старшего к младшему используют 
дву-направленный режим. Для большей наглядности, ниже на @zig-file_header представлена
та же самая структура файлового заголовка, но в языке программирования Zig.

#figure(
  [
    ```zig
pub const File = extern struct {
    magic: u32,
    version: Version,
    module: ModuleType,
    flags: ModuleFlags,
    loads_count: u16,
    sections_count: u16,
    _reserved: u16 = 0, // header_flags?
    sections_offset: u32,
    link_offset: u32,
    _pad: u32 = 0,

};
    ```
  ],
  caption: "Представление структуры в Zig"
) <zig-file_header>

== Тип Модуля

Поле `module` представляет из себя число, которое определяет тип загружаемого
модуля. Полагается, что существует пять основных типов программного образа. Это
запускной (или исполняемый) файл, динамически скомпанованная библиотека, драйвер любого
уровня выполнения, образ ROM (полн. "Read-only Memory"). 
То есть образ, который не загружается в память, а просто считывается с диска,
при этом не изменяется.  

Тип модуля `Discarded` предполагает модуль содержащий ошибки 
при компановке, за счёт чего должен быть не загружаемым, во избежание неопределенных
последствий. 

#figure(
  [
    ```zig
/// Module type enum must be defined at the linkage time
/// All zero-filled modules are defines as ImageError 
/// modules which will be discarded immediately.
pub const ModuleType = enum(u8) {
    /// Module doesn't load in memory,
    /// loader returns success state but 
    /// does nothing after module type checking
    Discarded = 0,
    /// Module `entry_ptr` is a necessary field 
    /// in the LOAD header, must be declared and not null.
    /// 
    /// Must be present
    Executable = 1,
    /// Module `entry_ptr` is an initialization procedure 
    /// pointer which may be missed or ignored by developers
    /// 
    /// Can be zeroed
    Library = 2,
    /// If module type checking resolves a driver module, the
    /// `ModuleFlags` must contain a `SIGNED`-bit and a special
    /// signature must be embedded
    Driver = 3,
    /// Current image doesn't contain entry_ptr and 
    /// relocation blocks at all LOAD header necessary fields 
    /// 
    /// Can be zeroed.
    Rom = 4,
};
    ```
  ],
  caption: "Представление структуры в Zig"
) <zig-module-type>


== Характеристики Модуля

Характеристики модуля или флаги модуля, как написано в @zig-module-type,
это небольшая битовая маска, которая помогает загрузчику предсказать 
поведение загружаемого образа. 
Например, образ который не содержит таблицу релокаций отмечается специальным флагом
и поиска блоков релокаций пропускается.
Далее, @zig-module-flags доказывает наглядное представление данной битовой маски.

#figure(
  [
    ```zig
pub const ModuleFlags = packed struct(u8) {
    /// Code is position-dependent Relocation table is presented.
    has_relocs: bool = false,
    /// Image has a valid relocation table and can be rebased
    can_rebase: bool = false,
    /// Image must be loaded at image base. Overrides address randomizing
    fixed_base: bool = false,
    /// Image carries a valid signature section 
    /// (required by HVCI-style checks)
    has_sign: bool = false,
    /// Image carries debug info in a section marked `Kind.Debug`
    has_debug: bool = false,
    _reserved: u3 = 0,
};
    ```
  ],
  caption: [Представление поля флагов модуля в Zig]
) <zig-module-flags>

Такие поля как `has_sign` или `can_rebase` оставляют достаточно вопросов, которые может
разрешить только спецификация загрузчика ОС, поэтому в формат `LEAF` объяснение не входит.

Так как структуры, которые представляют @zig-module-type и @zig-module-flags входят в
состав `FILE_HEADER` (см. @file_header), они все ещё являются платформо-независимой
частью и должны быть прочитаны определенным образом, во избежание потери или 
некорректной интерпретации данных.
