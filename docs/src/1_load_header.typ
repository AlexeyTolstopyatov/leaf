// SPDX-License-Identifier: Apache-2.0
// SPDX-FileCopyrightText: 2026 Alexey Tolstopyatov (CoffeeLake)
= Нагрузочный Заголовок

Стурктура `FILE_HEADER` (см. @file_header, @zig-file_header) представляет
все ещё недостаточно данных для загрузки модуля в память операционной системы.
Тем более, учитывая то, что `LEAF` программа может работать на разных архитектурах.
С данной целью был отделён "Нагрузочный заголовок", или `LOAD_HEADER`, (или дескриптор полезной нагрузки), который является крайне необходимым для любого загрузчика в ОС. 

#figure(
  [
```
┌─────┬─────┬─────┬─────┬─────┬─────┐
│  cpu_tag  │  abi_tag  │   os_tag  │
├─────┼─────┼─────┼─────┼─────┬─────┼─────┬─────┐
│  os_major │  os_minor │   os_rev  │  os_build │
├─────┼─────┼─────┼─────┼─────┼─────┼─────┼─────┼─────┐
│ min_major │ min_minor │  min_rev  │ min_build │     │
├─────┼─────┼─────┼─────┼─────┴─────┴─────┴─────┴─────┘
│     image_base_ptr    │
├─────┼─────┼─────┼─────┤
│    entry_point_ptr    │
├─────┼─────┼─────┼─────┤ 
│      reloc_offset     │
├─────┼─────┼─────┼─────┤ 
│       reloc_size      │
└─────┴─────┴─────┴─────┘
```
  ],
  caption: [Представление `LOAD_HEADER` в памяти]
) <load_header>

Нагрузочный заголовок тоже является платформо-независимой частью, 
как бы странно это не казалось и читается с порядком заполнения слова от младшего к старшему.

Количество нагрузочных заголовков определяется полем `loads_count` в `FILE_HEADER` (см. @zig-file_header). Именно таким образом и осуществляется поддержка
универсальности. Информация о модуле считающего устройства, ОС, и виртуальные указатели 
доопределяют складывающуюся картину о загружаемой программе. 
Загрузчик полностью в праве найти свои значения `cpu_tag` и `abi_tag` и оставить в памяти
образа только эту секцию полезной нагрузки. Остальные будут заполнены нулями, так как
расположение таблицы релокаций (т.е. `reloc_offset`) является смещением
от начала файла.

Данное решение снижает нагрузку на память, так как таблица релокаций используется
только один раз. Другими словами, она нерезидентна.

Для удобства, так же @zig-load_header представляет структуру заголовка `LOAD_HEADER`.

#figure(
  [
    ```zig
/// LOAD_HEADER is a continue of FILE_HEADER 
/// which defines a general about loading specific. 
/// Based on fat architecture contains pure 32-bit base pointer
/// which starts a count for all virtual platform-dependent pointers
pub const Load = extern struct {
    cpu: Architecture,
    abi: Abi,
    platform: Platform,
    platform_version: Version,
    minimal_version: Version,
    _reserved: u8 = 0,
    base_ptr: u32, // 0 if ROM
    entry_ptr: u32, // 0 if ROM
    relocs_offset: u32, // 0 if ROM
    relocs_size: u32, // 0 if ROM
};

    ```
  ]
) <zig-load_header>

Массив `LOAD_HEADER` структур следует строго за заголовком `FILE_HEADER`
без всякого выравнивания. 