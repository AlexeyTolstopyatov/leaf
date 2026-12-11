// SPDX-License-Identifier: Apache-2.0
// SPDX-FileCopyrightText: 2026 Alexey Tolstopyatov (CoffeeLake)
= Таблица релокаций

Таблица релокаций разбита на массив блоков релокаций, 
каждый из которых отвечает за одну страницу виртуальной памяти размером 4 КБ и
выровнен по 32-битной границе. @relocation-bundle показывает заголовок
блока о поправках адресов.

#figure(
  [
```zig
pub const RelocationBundle = packed struct {
    load_index: u16,
    rec_count: u16,
    virtual_ptr: u32,
};
```
  ],
  caption: [Пакет с записями о релокациях]
) <relocation-bundle>

Сразу после структуры пакета следует массив 16-разрядных чисел, количество которых определяется полем `rec_count`. Этот механизм крайне похож на 
таблицу базовых перемещений из спецификации формата Portable Executable 
от Microsoft. 12-ти бит более чем достаточно определить поправки в области страницы памяти (область от 0..0x1000). А вид релокации,
который показывает объясняет как нужно эту операцию совершить.  

#figure(
  [
```zig
pub const Relocation = packed struct(u16) {
    offset: u12,
    kind: Kind,
    pub const Kind = enum(u4) {
        Alignment = 0,
        Direct32 = 1,
        Direct64 = 2,
        /// Relative 32-bit address uses for x86 jumps or procedure calls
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
```
  ],
  caption: [Запись о релокации]
) <relocation-record>
