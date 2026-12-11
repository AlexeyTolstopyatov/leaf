// SPDX-License-Identifier: Apache-2.0
// SPDX-FileCopyrightText: 2026 Alexey Tolstopyatov (CoffeeLake)
= Таблица секций

Файл программы LEAF разделен самым простым образом на разделы в области
линейной адресации и не предполагает каких-то классификаций поверх этого.
Поэтому физические разделы -- это секции файла. Начиная с этой структуры, 
детали записываются в платформо-зависимом формате, по этой причине так же
ранее было принято решение отделять детали заголовками нагрузки (т.е. `LOAD_HEADER`).

Записи о секции представляет собой структуру размером 32-байт, как показывает @section-header

#figure(
  [
    ```
┌─────┬─────┬─────┬─────┬─────┬─────┬─────┬─────┐
│ load_indx │ acs │ flg │ knd │ psh │ psh │ vsh │
├─────┼─────┼─────┼─────┼─────┼─────┼─────┼─────┤
│       file_size       │    virtual_size       │   
├─────┼─────┼─────┼─────┼─────┼─────┼─────┼─────┤
│         offset        │          ptr          │ 
├─────┼─────┼─────┼─────┼─────┼─────┼─────┼─────┤
│       name_offset     │                       │
└─────┴─────┴─────┴─────┴─────┴─────┴─────┴─────┘
  ```
  ],
  caption: [Заголовок секции `SECTION_HEADER`]
) <section-header>

Поле `load_indx` является ссылкой на структуру `LOAD_HEADER` в массисе.
Индексация начинается с нуля. Для секций, которые не имеют отношения к `LOAD_HEADER`
ставится пометка верхней границы 16-разрядного числа.

Поле `acs` (сокр. "Access") -- является битовой маской прав области памяти, в которой будет
располагаться секция.

#figure(
  [
```zig
pub const Access = packed struct(u8) {
    read: bool = false,
    write: bool = false,
    execute: bool = false,
    _padding: u5 = 0
};
```
  ],
  caption: [Битовая маска `Access`]
) <zig-section-access>

Поле `flg` (сокр. "Flag") -- является битовой маской характеристик той или иной секции.
Учитывается загрузчиком для принятия оптимального решения о расположени.


#figure(
  [
```zig
pub const Characteristics = packed struct(u8) {
    /// Loader skips this section entirely. (exists only in file)
    discarded: bool = false,
    shared: bool = false,
    paged: bool = false,
    cached: bool = false,
    resource: bool = false,
    _padding: u3 =    
};
```
  ],
  caption: [Битовая маска `Flags`]
) <zig-section-flags>

Поле `knd` (сокр "Kind") -- характеристика присущая больше другой специфике операционной системы и изменяется в зависимости от ОС.


#figure(
  [
```zig
/// Optional operating system hint what the goal of given section
pub const Kind = enum(u8) {
    Pure = 0,
    Init = 1, // constructor code/data
    Runtime = 2, // loaded first, before entry
    Deinit = 3, // destructor code/data
    Debug = 4, // not mapped at runtime
    Signature = 5, // Must be present in Drivers
    Export = 9,
    Import = 7,
    Exception = 6,
};
```
  ],
  caption: [Всевозможные виды секции `Kind`]
)

Поле `psh` и `vsh` расшифровываются как "Physical Shift" и "Virtual Shift" и нацелены
показать значение выравнивания секции в файле и в памяти ОС.
Целое число -- показатель степени двойки.

Поле `name_offset` -- абсолютное смещение до ASCIIz строки с названием секции.
Является обязательным.

В качестве альтернативы представлению записи в таблице секций далее представлен
@zig-section-header


#figure(
  [
```zig
pub const Section = extern struct {
    load_index: u16,
    access: Access,
    chars: Characteristics,
    kind: Kind,
    file_shift: u8, // lb(section_alignment) = shift
    virtual_shift: u8, // 1 << shift = section_alignment
    file_size: u32,
    virtual_size: u32,
    file_offset: u32,
    virtual_ptr: u32,
    name_offset: u32,
};
```
  ],
  caption: [Описание заголовка секции в Zig]
) <zig-section-header>
