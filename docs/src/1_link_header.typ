// SPDX-License-Identifier: Apache-2.0
// SPDX-FileCopyrightText: 2026 Alexey Tolstopyatov (CoffeeLake)
= Заголовок Компоновщика

Самое последнее поле в файловом заголовке -- `link_offset` определяет
абсолютное файловое смещение до структуры `LINK_HEADER`. 
Структура компоновщика так же является платформо-независимой частью заголовка и 
содержит данные о компиляции, сборке, компоновке и упаковке программы.

@file-layout и @mem-layout показывают, что этот заголовок со всеми вытекающими никаким образом не занимает место. 

Далее @link_header показывает расположение структуры в памяти

#figure(
  [
    ```
┌─────┬─────┬─────┬─────┬─────┬─────┬─────┬─────┐
│file_major │ file_minor│ file_rev  │ file_build│ 
├─────┼─────┼─────┼─────┼─────┼─────┼─────┼─────┤
│  lnk_maj  │  lnk_min  │  lnk_rev  │  lnk_bld  │ 
├─────┼─────┼─────┼─────┼─────┼─────┼─────┼─────┤ 
│   description_offset  │      tools_count      │
├─────┼─────┼─────┼─────┼─────┼─────┼─────┼─────┤ 
│      tools_offset     │                       │
├─────┼─────┼─────┼─────┼─────┼─────┼─────┼─────┤ 
│                                               │
├                 oem_info_bytes               ─┤ 
│                                               │
└─────┴─────┴─────┴─────┴─────┴─────┴─────┴─────┘
    ```
  ],
  caption: [Расположение `LINK_HEADER`]
) <link_header>

Смещения `description_offset` и `tools_offset` показывают файловые
смещения до ASCIIz строки короткого описания модуля и массива отношений 
типа `([]u8: Version{})` где массив байт так же является ASCIIz строкой, а 
структура версии держит четыре 16-разрядных числа. 

@zig-link_header так же показывает описание структуры `LINK_HEADER`

#figure(
  [
```zig
/// LINK_HEADER defines a non-resident part of LEAF header and uses
/// to store program image metadata "how application was made?"
pub const Link = extern struct {
    /// Target version (no resource blocks like Windows)
    file_version: Version,
    /// LEAF Linker version
    linker_version: Version,
    /// Description string offset. String is ASCII zero terminated
    desc_offset: u32,
    /// Count of `Tool` structures
    tools_count: u32,
    /// Offset to the `Tool` structures array from the beginning of file
    tools_offset: u32,
    _reserved: u32,
    /// Any Manufacturer last words.
    oem_info: [16]u8,
};
```
  ],
  caption: [Описание структуры `LINK_HEADER`]
) <zig-link_header>

В версии формата $1.0$ массив отношений `[]Tool` располагался прямо
после заголовка компоновщика, поэтому @file-layout показывает эти структуры
рядом друг с другом. Но с текущей версии, структура располагается в любом месте
файла и все так же игнорируется загрузчиком ОС.

