# The LEAF Object Format Experiment

The `LEAF` is a shorten form of "Little-Enchanted" Application Format, the experimental
object module format designed for [Тоска](https://github.com/AlexeyTolstopyatov/tosk) operating system. 

LEAF represents a fat binary concept - the program which could be run with various
CPU ISA or OS.
The main idea of given project - to recompile all knowledge base about Windows NT 
runtime mechanics and _produce_ platform-independent container, which not includes 
rich operating system features if it doesn't need at all.

## Contents
 - [LEAF File Layout](#leaf-file-layout)
 - [Why Not PE?](#why-not-portable-executable)
 - [Why Not ELF?](#why-not-executablelinkable-format)

## LEAF File Layout

The LEAF OMF presents two main structures for various user targets.
The `FILE+LOAD[]` and `LINK` header sections. So, the all necessary image information
which needs to be resolved at the load-time/run-time presented in the `LOAD` structure
And all user data needed for reverse engineering or deep analytics presented in the `LINK`
section.

```
┌───────────────────────┐ ┬── 0x0000 (file begins)
│  FILE section header  │ │ 
├──────┬──────┬──────┬──┤ ├ Resident header
│ LOAD | LOAD | LOAD |  │ │ 
├──────┴──────┴──────┴──┤ ┘┐
│  LINK header section  │  │ Non-resident header
│  metadata table       │  │ (will ignored by loader)
├─────────┬─────────┬───┤  │ 
│ TOOLKIT │ STRINGS │ 0 │  │ And File metadata (LINK_HEADER pointers)
├─────────┴─────────┴───┤ ─┘
│    SECTION TABLE      │ 
├─────┬─────┬─────┬─────┤
│ RLC │ RLC │ RLC │ RLC │
├─────┴─────┴─────┴─────┤
│  ENTRY TABLE SECTION  │ .export.x86
├───────────────────────┤ 
│  ENTRY TABLE SECTION  │ .export.aarch32
├───────────────────────┤
│  ENTRY TABLE SECTION  │ .export.aarch64 
├───────────────────────┤
│ EA 00 00 03 00 00 00  │ 
│ 00 FC CD 20 D6 90 20  │ File Section bytes
│ 56 53 54 F0 0B CC C3  │ Program text for IA32 ISA
├───────────────────────┤  
│ 33 00 00 03 00 04 FF  │ 
│ 00 01 FF 4D D6 90 20  │ File Section bytes
│ 56 09 DA F0 0B CC 3C  │ Program text for AArch32 
├───────────────────────┤  
│ 03 00 05 DD 0A 5F 4D  │ File section bytes program text for AArch64
└───────────────────────┘
```

Unlike the LEAF file the image in memory copies specially without any metadata
that's why after loading it you get next file layout

```
┌───────────────────────┐ ┬── 0x1000 (image base_ptr
│  FILE section header  │ │           if fixed_base flag is set)
├──────┬──────┬──────┬──┤ ├ Resident header
│ LOAD | LOAD | LOAD |  │ │ 
├──────┴──────┴──────┴──┤ ┘
│    SECTION TABLE      │ 
├───────────────────────┤
│  ENTRY TABLE SECTION  │ .export.aarch32
├───────────────────────┤
│ 33 00 00 03 00 04 FF  │ 
│ 00 01 FF 4D D6 90 20  │ File Section bytes for AArch32
│ 56 09 DA F0 0B CC 3C  │
└───────────────────────┘

```

## What does the loader need?

At the moment of 2.0 revision the solution about loader was the next.
The loader must know 
 - The program image location;
 - Target ABI flag
 - Target Platform flag
 - Addresses what loader is need to fix-up (or relocate);
 - Maximum machine word size;
 - Address of the entry point;
 - Section table offset

To know more see [leaf.zig](src/leaf.zig).

## What does linker tell?

Linker section tells more details about executable image, for example
 - File version
 - OFMT version
 - OEM masked or unmasked information (optional)
 - Module description
 - Toolchain count (optional)
 - Toolchain array (optional)
 - String table

Fields without `(optional)` are mandatory and fills by the lead linker 
(in this repository). Using a special `link.zig.zon` instead of command line infernal interface
you can describe it all for a successful module linkage.

## Why not Portable Executable?

I know about Microsoft/IBM little more than about Unix world.
That is why I have far more arguments against this format, and they are significantly more weighty.

Portable Executable object module format was designed as an opposite of
IBM/Microsoft OS/2 executable files (i.e. Linear Executables).
Since Windows NT 3x and Windows 95, the per-segment relocations and segmented executable
model was marked as deprecated. So Windows NT 3x, Windows 9x are use linear addressing space
in the 32-bit mode and applications no more uses the callgate mechanics to provide IO privileges.

PE (or MSCOFF) format was a continuous development of Unix COFF and unfortunately
was increased and maximum Windows NT adopted. Those solutions you can see if you look little deeper
into abandoned Microsoft frameworks and technologies 
(e.g. Windows CE PE ROMs, Microsoft Multimedia Operating System Architecture, and more)

Wrong information deeply embedded into every object/module is a first argument to make an experiment

For example, the subsystem flags was permanently declared by many toolkits, and misinformation was populated.
Because of `Subsystem` flag number 8 is not a `Windows Native` marker. This is a Win32e subsystem
flag which was a part of MMOSA. The undocumented `IMAGE_OPTIONAL_ROM_HEADER` still stays
in Microsoft Rust crates! The `LoaderFlags` and `Win32Value` fields are empty and deprecated.
The false target of `Win32Value` is still around us in the official docs.
The unused COFF `FILE_HEADER` linenumbers and debug values uses only for object files, not
dynamically linked modules.

Second argument to make an experiment is a strange fields location which Microsoft was made.
Many fields of `IMAGE_OPTIONAL_HEADER` are unused since Windows NT 4.x but not replaced!
Memory allocator takes whole 224 bytes instead of necessary 32 bytes and 
relocates huge process structures. This is not optimal solution for a poor student. 

## Why not Executable/Linkable Format?

Is it possible to embed various binaries into one?
Fat ELF is just a container which has various executable images.
I accept to take an alternative point of view about it.

Instead of Fat ELF format the LEAF format tries to combine all program sections
and metadata as it possible to trim the image size on the disk and in OS memory.
This is a second goal of my research. Diagrams of results will be published here but
significantly later.

So, the ELF object/image format was developed by many years and become
an icon for embedded systems. Many of Unix-like operating systems already use it.
But many legacy code and unused features are stays in the ELF. 

Example of it are the physical addresses. 
The `e_physaddr` value of every segment are unused in the modern OSes
So extremely needed details might be skipped during the linking stage 
(unknown ABI flag or always-togged-SystemV-ABI flag).

Being honest, the ELF is so good that this format which inspire me to make an experiment
because of lightweight loader modules (for a freestanding ELF64 bin-s.) and 
`.comment`, `.ctor/dtor` sections instead of Visual Studio embeddings.

## Licensing

LEAF object module format uses a split license model:

- Code (`src/`, `tests/`) - GNU GPL v3.0 only. See `LICENSE`.
- Specification (`spec/`, `docs/`) - Apache License 2.0. See `LICENSE-APACHE`.
- Examples (`*.leaf`, `link.zon`) - Apache License 2.0.

This means: anyone may implement the Leaf format, including in proprietary
software. But improvements to *this* linker and toolchain must be shared back.

See `COPYING` for the full map and `NOTICE` for attribution.