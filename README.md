# p8p8

A [Prog8](https://prog8.readthedocs.io/) compiler written in Prog8.

p8p8 is an independent project.  It is not the reference compiler: the Prog8
language, its compiler `prog8c` and its standard library are by Irmen de Jong,
at <https://github.com/irmen/prog8>.  p8p8 compiles the same language, builds
programs with that standard library, and follows `prog8c` in its command
line where it can.

The command is `p8c`.

## What it does

- Reads Prog8 source, checks it, and writes the same intermediate
  representation (`.p8ir`) that the reference compiler writes.
- For 6502 and 65C02 machines it has a code generator of its own, which
  writes 64tass assembly and builds the program.  The Commodore 64, the
  Commodore 128, the Commander X16 and the PET come with it; any other 6502
  machine is described by a properties file in the format of the reference
  compiler's custom targets (see [docs/TARGETS.md](docs/TARGETS.md)), and
  the library has such files for a number of them (the MEGA65, the VIC-20,
  the Plus/4, the Foenix F256, the GameTank, the Apple II (DOS 3.3 and
  ProDOS), the Atari 800XL
  and others).
- The same code generator writes for two more CPUs of that family, which
  the reference compiler has no code for: the 65816 (`-cpu 65816`, for a
  Commander X16 that has one or a C64 with a SuperCPU) and the 45GS02 of
  the MEGA65.
- For the 68000 there is a first code generator, for the `qemu68k` target
  (a bare 68020 in QEMU), the Amiga 1200 and the Amiga 500: it writes vasm
  assembly.  `-target atarist` is p8p8's own: the Atari ST, a GEMDOS program
  (`.tos`) with its text on the VT-52 console (40 or 80 columns and 16, 4 or
  2 colours, as the screen's mode has them), files through GEMDOS
  (`diskio`) and the command line.  No GEM yet.  `-target macplus` is
  p8p8's own too: an application for a Macintosh Plus or a later 68000
  Macintosh, with its text in a window of 80 columns and 25 lines and files
  through the File Manager (`diskio`).  New: no menus of the program's own and no drawing yet.  A 68000 cannot have an
  FPU, so on the Atari ST, the Macintosh and the Amiga 500 floats are p8p8's own routines
  (singles, right to six or seven digits); `-floats soft` builds that way
  for the Amiga 1200 and qemu68k too, where the default is the FPU's
  instructions, and `-floats hard` on the Amiga 500 is what upstream
  builds there (a program for a 68020 with an FPU).
- For the Z80 there is a code generator too: `-target cpm`, `-target trs80`
  (the TRS-80 Model I and III) and `-target trs80m4` (the Model 4) build a
  CP/M program and TRS-80 command files with z88dk (its assembler; for a
  program with floats or calls of its C library, its `zcc`).  Files, the
  command line and the I/O ports are there; a clock and `asmsub` are not.
  On a Model 4 with 128 KB `%overlay 1` and `%overlay 2` put code into the
  two extra banks, each a file beside the program (docs/OVERLAYS.md).
  The test programs print what they print on the host, in tnylpo and
  trs80gp, and an editor of 30 KB runs on the Model 4.
  `-target zxspectrum` builds a tape file (`.tap`) for the ZX Spectrum that
  `LOAD ""` loads and starts: text of 32 by 24 in colours, the keys, the
  ROM's clock, pixels, the border and the speaker (module `zx`); no files
  yet.  The test programs print in MAME's Spectrum what they print on the
  host.  `-target zxspectrum128` is for the 128, the +2 and the +3: code
  with `%overlay n` is in the RAM banks beyond 64 KB, loaded from the same
  tape file, and the `zx128` module chooses banks for data.
- For the 6809 there is a first code generator: `-target coco2` and
  `-target coco3` build a Color Computer program (a DECB file for `LOADM`
  and `EXEC`) with lwasm of lwtools, and `-target sim6809` one for a bare
  6809 in usim09batch.  Text goes straight into the screen's memory, the
  keys are the ROM's.  A pass over the assembly takes out what the
  generator's simple way leaves.  `asmsub` and `extsub` name the 6809's
  registers, `diskio` reads and writes Disk BASIC's files, and floats are
  those of the BASIC in the ROM (five bytes, its routines).  A command line
  is not there (the machine has none), and the Color Computer 3's 40 and 80 column screens are there
  (`txt.set_width`).
  The test programs print what they print on the host, in usim09batch and
  in XRoar; nothing was run on a real machine.
- For the 8086 there is a first code generator: `-target dos` builds an
  MS-DOS program, a `.COM` file (one segment of 64 KB for code, data and
  stack), with nasm.  It uses nothing that the 8086 and 8088 do not have.
  `textio` is the BIOS's text screen in its 16 colours (cursor, cells read
  and written, scrolling) and the BIOS's keyboard, arrow and function keys
  included; when the program's output or input is redirected, it goes
  through DOS.  A pass over the assembly takes out what the generator's simple way
  leaves.  `asmsub` and `extsub` name the 8086's registers, the
  command line is there, and `sys.inp` and `sys.outp` are the I/O ports.
  `diskio` is DOS's files and directories.  `-target dosexe` builds an
  `.EXE` file of the same program, with 64 KB for its code and another
  64 KB for its data and stack; no linker is needed.  Floats are IEEE
  doubles, with the 8087 where the machine has one and without it where
  not: the program finds out when it starts (`-floats hard` or `-floats
  soft` asks for one kind alone, as `floats` in a target file does).  The test programs print what they print on the host, in DOSBox-X as an
  8086 with and without an 8087, and the DOS tests print the same under
  MS-DOS 6.22 in QEMU; nothing was run on a real machine.
  The upper 32 KB of a 64 KB machine are memory for data (the `highram`
  module), or, with `-target coco2ram`, the program runs with the ROMs
  switched out and has that memory as its own, its calls into the ROM
  switching them in for the moment.  On the Color Computer 3 `highram` is
  the memory beyond its 64 KB: 384 KB of a 512 KB machine, 48 KB with 128 KB;
  `-target coco3ram` is `coco2ram` for that machine (memory blocks of the
  program's own where BASIC is, 32 KB, with most of its variables there).
  A program that is too long for the memory below has part of its code
  there too, and loads that itself from its file on the disk
  (`LOADM"NAME":EXEC`), so it can be about 56 KB.
  `-varshigh 0` does that with the variables on `coco2ram`.
  `-target dragon32` and `-target dragon64` are the Dragons, with the same
  screen and floats (the ROM's, at the Dragon's addresses) and no `diskio`.
- For the host it writes LLVM IR and builds a native executable with clang.
  That is how p8p8 compiles itself.

It is a cross compiler.  It runs on macOS, Linux and Windows.  A compiler
that runs on the 8-bit machines themselves is the long-term idea, not what
this is today.

## Status

Experimental.  It compiles itself to a fixed point, builds every example
program of the reference compiler for the C64 and the X16, and its output is
compared with the reference compiler's by the test suites below.  Real
programs have been built with it for the C64, C128, X16, PET, VIC-20, Plus/4,
MEGA65, Foenix F256 and GameTank.  It has had far less use than the reference
compiler, so expect to find bugs.

[docs/DIFFERENCES.md](docs/DIFFERENCES.md) lists where p8p8 differs from
`prog8c`.  [docs/DESIGN.md](https://github.com/gillham/p8p8/blob/main/docs/DESIGN.md) says how the compiler is put
together.

## Installing a release

The archives of a release hold `bin/p8c` and the library beside it.  Unpack
one anywhere (`~/.local`, for example) and put its `bin` in your `PATH`.
The tools `p8size`, `p8fmt`, `p8m65assets`, `p8rpassets`, `p8analyze` and `p8f256run`
(a program on a real Foenix F256, see `lib/docs/f256_hardware.md`) are in `bin` too;
they are Python scripts and need a Python 3 (on Windows `p8size.cmd`,
`p8fmt.cmd`, `p8m65assets.cmd` and `p8analyze.cmd` run them with the `python`
of the `PATH`).
What else you need depends on what you build:

| To build | You need |
|---|---|
| programs for 6502 machines | [64tass](https://sourceforge.net/projects/tass64/) |
| programs for 68000 machines | [vasm](http://www.compilers.de/vasm.html) (`vasmm68k_mot`), and [vlink](http://www.compilers.de/vlink.html) for `-target genesis` and `-target qemu68k`: see [Getting vasm and vlink](#getting-vasm-and-vlink) |
| programs for the host (`-target llvm64`) | clang.  On Windows clang links with Microsoft's tools: install LLVM, and the Visual Studio Build Tools with a Windows SDK |
| and to run a 6502 program with `-emu` | [VICE](https://vice-emu.sourceforge.io/) or [x16emu](https://github.com/X16Community/x16-emulator) |

The Linux archive is for x86-64 with glibc 2.39 or newer, the macOS one for
Apple silicon, the Windows one for x86-64.  They have been tried on fresh
installations of Debian 13 and Windows 11.

### Getting vasm and vlink

The two tools come as source from their authors, at
<http://www.compilers.de/vasm.html> and
<http://www.compilers.de/vlink.html> (other addresses for them that a
search finds may refuse the download).  Each is one archive and builds in
seconds with a C compiler and `make`; put the two programs in your `PATH`:

```
tar xzf vasm.tar.gz  && make -C vasm CPU=m68k SYNTAX=mot    # makes vasm/vasmm68k_mot
tar xzf vlink.tar.gz && make -C vlink                       # makes vlink/vlink
```

On Windows build them with a MinGW gcc from Git's bash; vlink 0.18a needs
`make -C vlink CONFIG="-include io.h"` there with a recent gcc.

In a GitHub workflow, the action of
[gillham/vbcc_vasm_vlink](https://github.com/gillham/vbcc_vasm_vlink) does
this on your runner, from copies of the authors' archives, and keeps the
result in your repository's cache:

```yaml
      - uses: gillham/vbcc_vasm_vlink@<commit>
      - run: p8c -target genesis main.p8
```

p8p8 is tested with vasm 2.0d and 2.0f and vlink 0.18a.

**Their licence is not p8p8's.**  vasm and vlink may be used for
non-commercial purposes, and their archives may be passed on unmodified;
commercial use is allowed only for programs for AmigaOS on the 68000
family, and needs the authors' written consent otherwise.  That applies to
a program you build with them for any of p8p8's 68000 targets and then
sell.  The exact terms are in the tools' manuals.

## Building

p8p8 builds itself.  You need:

- clang 15 or newer
- make
- [64tass](https://sourceforge.net/projects/tass64/) to build 6502 programs

```
git clone --recurse-submodules <this repository>
make                 # builds build/llvm64/p8c
```

`seed/p8c.ll.gz` is the compiler's own earlier output, as LLVM IR.  clang
makes a first compiler of it, that one compiles the sources, and clang makes
`p8c` of the result.  `make bootstrap` checks that `p8c` then reproduces
itself.  The seed is the same file for macOS, Linux and Windows.

On Windows there is a script in place of `make`, which needs clang and
nothing else:

```
powershell -ExecutionPolicy Bypass -File tools\build-windows.ps1
```

It builds `build\llvm64\p8c.exe` from the same seed and checks that it
reproduces itself.

The library that programs are built with is a repository of its own, the
submodule at `lib/`: Prog8's standard library as it comes, and beside it the
machines and modules that are added and a few modules with bug fixes that
take the place of upstream's (see its README).  A `p8c` in
`build/` finds it there.

For the tests, and as a second way to build the compiler
(`make BOOT=prog8c`), you also need:

- Python 3, and `python3 setup.py` once: it fetches Prog8's examples,
  compiler tests and documentation into `.prog8-reference`, which the test
  suites use.  They are not part of this repository and are never committed.
- Java 17 or newer and `prog8c-llvm`, the LLVM branch of the Prog8 compiler
  (<https://github.com/gillham/prog8>, branch `llvm`), in your `PATH`: the
  comparison suites build every test program with it too.
- optional, for the suites that run programs:
  [x16emu](https://github.com/X16Community/x16-emulator) and
  [VICE](https://vice-emu.sourceforge.io/)

To install the compiler with the library it builds programs with:

```
make install PREFIX=~/.local
```

That puts `p8c` in `PREFIX/bin` and the library in `PREFIX/lib/p8p8`, where
`p8c` finds it by itself, and the documents for writing programs in
`PREFIX/share/doc/p8p8` (`p8c -version` and `p8c -h` say where that is):
this file, the licence and the list of changes, `docs/` (target
files, the differences from `prog8c`, overlays, and a page for each of the
Atari ST, the Macintosh, the NES, the SNES and the Genesis) and `lib/docs/`
(the library's references for the GameTank, the MEGA65, the NES, the SNES,
the Genesis, the host as a machine for games, and the REU of the C64 and
the C128).  The documents about the
compiler's insides and about working on it are in the repository only, and
links to them lead there.

`make dist` (on Windows `tools\build-windows.ps1 -Dist`) makes an archive
with the same layout in `dist/`, to unpack anywhere: `bin/p8c` finds the
library beside it.

`make cross TRIPLE=<profile> SYSROOT=<dir>` makes such an archive for a
32-bit ARM or RISC-V Linux machine, built here.  The seed is for 64-bit
machines, so on a 32-bit one the first p8c comes from such an archive;
with it in the `PATH`, `make` in this repository builds the next one there
(`BOOT=p8c`, which is also there on a 64-bit machine: `make BOOT=p8c`,
with `P8C=<file>` for another one than the `PATH`'s).  See
[docs/DESIGN.md](https://github.com/gillham/p8p8/blob/main/docs/DESIGN.md), "A 32-bit host".

## Using it

```
p8c -target c64 -out build program.p8
p8c -target cx16 -srcdirs src:src/cx16 -out build src/main.p8
p8c -target plus4 -out build program.p8              # a machine of the library
p8c -target plus4ram -out build program.p8           # the same with its ROMs switched out: programs up to $fd00
p8c -target f256flat -out build program.p8           # the F256K2 and Jr2 with flat memory: a long is an address in the 2 MB
p8c -target config/mine.properties -out build program.p8     # or a file of your own
p8c -target llvm64 -out build -run program.p8
p8c -target cx16 -ir -out build program.p8           # the IR, as build/program.p8ir
p8c -out build build/program.p8ir                    # and the program from that file
```

The directories of `-srcdirs` are separated by `:` or by `;`, on every
system (the reference compiler wants `:` on Unix and `;` on Windows).

`-lib` names the library directory.  Without it `p8c` uses `P8P8_LIB` from
the environment, or the library installed with it (`../lib/p8p8` from the
directory `p8c` is in; `lib/` of the repository for one in `build/`);
`p8c -libpath` prints which, and `p8c -version` the version of the compiler
and of that library.  Run `p8c` without arguments
for the list of options.

`p8c -h` (or `-help`) lists the options.  `-target llvm` is another name
for `-target llvm64`.

For a 6502 machine the program is built with p8p8's own code generator and
64tass.  `-codegen upstream` hands p8p8's IR to `prog8c-llvm` instead (for a
68000 machine too), and `-ir` only writes the IR.

`-target qemu68k` builds a 68000 program with p8p8's 68000 code generator;
that needs `vasmm68k_mot` and `vlink`, and `qemu-system-m68k` for `-run`.
`-target amiga1200` (or `amiga500`) writes an AmigaOS program file (vasm
alone); `-run` starts it in vamos, which only runs programs that use the
console (`P8P8_VAMOS` names it when it is not in the PATH).
`-target atarist` writes a `.tos` file for the Atari ST (vasm alone, its
`-Ftos`); `-run` starts it in Hatari (`P8P8_HATARI` names it, with the
options for the machine and the TOS, when plain `hatari` is not what is
wanted).  [docs/HATARI.md](docs/HATARI.md) has how to run and debug ST
programs in Hatari without a window.
`-target macplus` writes `name.bin`: a Macintosh application in a MacBinary
file, which is what the tools that write Mac disks take (hfsutils'
`hcopy -m`) and what a Macintosh unpacks itself.  It needs `vasmm68k_mot`
alone.  `-run` gives the file to what `P8P8_MACRUN` names (an application
has to be put on a disk that an emulator starts from; `tests/macrun.sh`
does that for MAME).  [docs/MACPLUS.md](docs/MACPLUS.md) has what a Mac
program of p8p8's is and how to run one in MAME without a window.
`-target nes` writes `name.nes`: an iNES file for a cartridge without a
mapper, 32 KB of program and CHR RAM.  It is a beginning: text, a draw
queue for the background that the vertical blank writes, sprites, simple
sound, the controllers and the clock.  `-target nesmmc1` is the same for a cartridge with the MMC1 chip: 8 KB
of RAM for the variables (its last page kept by a battery, for saved games), and fifteen banks of 16 KB for overlays.
[docs/NES.md](docs/NES.md) has what such a
program is, what the machine does not allow, and how to run one in nes_py
without a window.
`-target snes` writes `name.sfc`: a 32 KB cartridge for the SNES (256 KB with overlays), 65816 code
in native mode.  It is a beginning too: text on a layer of its own (kept in
RAM, so it can be read back), two layers of tiles with a draw queue,
sprites, simple sound, the controllers, the clock, and the machine's 128 KB
of RAM as far memory.  [docs/SNES.md](docs/SNES.md)
has what is there, what is missing, and how to run one in MAME without a
window.
`-target slate` writes `name.app`: a program for Slate, an operating system
for the Commander X16 with a 65816 that replaces the machine's ROM and shows
windows.  The program runs in native mode in a RAM bank of its own and
reaches the system by system calls (`%import slate`); `textio` writes to its
output, which is the terminal's, a file or a pipe.  A beginning: programs of
one bank, 8 KB.  [docs/SLATE.md](docs/SLATE.md) has what is there and what is
planned.
`-target genesis` writes `name.gen`: a cartridge for the Sega Genesis / Mega
Drive, with the 68000 code generator, vasm and vlink.  A beginning as
well: text, two layers of tiles, sprites, the controllers, sound from both
chips and saved games.  Variables with values are in RAM (copied from the
ROM at the start), so a program needs no changes for it.
[docs/GENESIS.md](docs/GENESIS.md) has the rest.

Without an option that says what to do, `p8c` compiles, as `prog8c` does:
a program for a 6502 or 68000 machine, the LLVM IR (`.ll`) for an llvm
target, the IR for `-target virtual`.  `-build`, `-run` or `-o <file>` make
an llvm target's executable; `-check` only checks the program.

`-target mega65` writes code for the MEGA65's own CPU, the 45GS02: `long`
values are handled 32 bits at a time, and multiplication and division use
the machine's arithmetic unit, which makes programs smaller and a good deal
faster.  `-cpu 6502` gives plain 6502 code for that machine.  It is a first
version.

On the MEGA65, and on a C64 with a SuperCPU (`-target c64 -cpu 65816`), data
can be at an address of more than 16 bits: `&ubyte ATTIC = $8000000`,
`@($40000)`, `peek` and `poke` with such a number or with a long variable,
and `farmem.copy` and `farmem.fill` from the library.  That is p8p8's own
([docs/DIFFERENCES.md](docs/DIFFERENCES.md), "Far memory").

A program can have parts of its code outside main memory: a block with
`%overlay 1` is in bank 1 of a Commander X16's high memory, in the RAM
Expansion Unit of a C64 or C128, in a MEGA65's memory beyond 64 KB, or (with
the bank's number) in a bank of a GameTank cartridge.  `p8c` writes the
calls and two files that belong together, `name.prg` and `name.non`.  That
is p8p8's own; [docs/OVERLAYS.md](docs/OVERLAYS.md) is the guide.  A program
(or a library) can ask at compile time whether it has overlays: the
constant `p8c_build.OVERLAYS`, which the compiler sets (`%import p8c_build`;
p8p8's own too).

On the C64 and the C128 the overlays are in a RAM Expansion Unit, and so
may be much else: the library's `reu` module copies to and from it, and
`xmem` gives out regions of it by name, so that the overlays, a program's
libraries and what an earlier program left there do not overwrite each
other ([lib/docs/reu.md](lib/docs/reu.md),
[lib/docs/xmem.md](lib/docs/xmem.md)).

`-cpu 65816` writes code for that CPU on any 6502 machine (`-target cx16
-cpu 65816`, for a Commander X16 that has one; `-target c64 -cpu 65816` for
a C64 with a SuperCPU).  This is new: word arithmetic on variables uses
the 16-bit accumulator, everything else is the 65C02's code.

A command line written for `prog8c` mostly works as it is: options may
stand before the source file or after it, and may be
written with two dashes, `-emu` is `-run`, and the options of `prog8c` that
only concern what it prints (`-plaintext`, `-quiet`, `-quietasm`,
`-nosourcelines`, `-timings`, `-warnimplicitcasts`, `-ircomments`) are
accepted and ignored.  `-o file` names the program as it
does there: its directory is where the output goes, and its name is that of
every output file; the program is then built, also for an llvm target.
An option that would change the program and that p8p8
does not have is an error, not ignored.

Warnings about things that are not wrong but may not be meant are asked
for, each kind by its own option:

| Option | Warns about |
|---|---|
| `-warnunused` | a variable, parameter or subroutine that nothing uses |
| `-warnunreachable` | statements after a `return`, `goto`, `break` or `continue` |
| `-warnshadow` | (as `prog8c` has it) the assembler's warnings about symbols that hide others |
| `-warnall` | all of these |

They look at the program's own modules only, and say nothing in a block or
module with `%option ignore_unused`, about a `@shared` variable, or about
the variables of a subroutine or block that has assembly in it.

### For a program that should build with `prog8c` too: `-compat`

`-compat` (an option of p8p8's own) warns about what upstream's compiler
would not take, in the program's own modules:

```
p8c -target c64 -check -compat main.p8
main.p8:2:1: warning: module 'xmem' is p8p8's: upstream's library has none of that name (-compat)
main.p8:6:1: warning: %overlay is p8p8's: upstream's compiler has no such directive (-compat)
main.p8:15:13: warning: upstream's compiler refuses this: left and right operands aren't the same type: word vs uword (-compat)
```

| It warns about | Example |
|---|---|
| a `byte` together with an unsigned word, in a comparison or in arithmetic: p8p8 computes with both as words, upstream stops | `sb > 300`, `sb > uw`, `sb + uw`, `sb += 300` |
| the remainder of a signed value on a 6502 machine | `sw % 7`, `sb %= 3` |
| `%overlay`, `%option overlay_data` and `overlay_safe` | |
| `%zeropage floatsafe` | |
| an import of a module that only p8p8's library has | `%import xmem`, `keyboard`, `reu`, `p8c_build` |
| a machine that upstream's compiler does not have built in | `-target coco2` |

It changes nothing else: the same program is built.  It knows the
differences in this table and no others ([docs/DIFFERENCES.md](docs/DIFFERENCES.md)
has more, most of them rare), so a run without warnings says that none of
these is in the program, not that `prog8c` will build it.  Only `prog8c`
says that.

`-traceimports` prints, as it does for `prog8c`, which file every imported
module comes from and what imported it.  With a library in parts it also says
which file a module takes the place of:

```
[import-trace] Importing module 'syslib' from lib/targets/c128/syslib.p8 (the target's own) - imported by '~implicit~' - in place of lib/prog8lib/c128/syslib.p8
```

p8p8 prints errors and warnings and nothing else.  `-verbose` also prints
the commands it runs and lets the assembler print its summary of the
program's sections and sizes.

Of the reference compiler's options, these take a value: `-address <address>`
(where the program is loaded, in place of `%address`), `-D <name>=<value>`
(a symbol for the assembler), `-breakinstr brk|stp` (that instruction at
every `%breakpoint`), and for programs of the llvm targets `-O <level>`,
`-clang <path>`, `-Xcompile <argument>` and `-Xlink <argument>`.  A
module's `%link "name"` adds a C library to such a program (`-lname`, or a
file when the value is a path; a value that ends in `.c` is a C source that
is compiled with the program, which is p8p8's own); the directories to
search for it are given with `-Xlink -L<directory>`.  With
`-run`, what follows `--` goes to the program that is started.
[docs/DIFFERENCES.md](docs/DIFFERENCES.md) lists the ones that are missing.

Options p8p8 has that the reference compiler does not:

| Option | What it does |
|---|---|
| `-encoding <name>` | the encoding of string and character literals without a prefix, in place of the target's, in the program's own modules (`%encoding` in a module and a prefix still override it; the library's modules stay in the target's encoding, as their strings are commands for the machine) |
| `-codegen own\|upstream` | which back end builds a 6502 program |
| `-cpu 6502\|65c02\|65816\|45gs02` | the CPU a 6502 machine's program is written for, in place of the target's |
| `-triple <name>` | the platform of an llvm32 program: a profile in the library's `triples/` (WebAssembly, 32-bit ARM and RISC-V Linux) |
| `-noopt` | the own code generator without its optimizations |
| `-asm` | write the assembly of p8p8's code generator (`name.asm`) and stop: no assembler or linker is run, and none needs to be installed.  For the 6502 family, the 68000, the Z80 and the 6809 |
| `-verbose` | print the commands that are run and the assembler's summary |
| `-noimage` | on a machine whose program file is the image of a whole cartridge (the GameTank: a 2 MB `.gtr`): write the program alone (a `.bin`) |
| `-nooverlays` | take no notice of `%overlay`: the program is built in one piece, as on a machine without overlays |
| `-depfile FILE` | after a build: write a rule for make to `FILE`, the program and every file it was built from, for a Makefile's `-include` ("Dependencies for make" below).  p8p8's own |
| `-ovname FILE` | the name of the file with a program's overlays, in place of `name.non`: it is written beside the program under that name, and the program asks for it.  p8p8's own |
| `-ovpath DIR` | Commander X16: a directory on the machine where the program's loader looks for the overlay file when it is not in the current one (then the root, then it asks); may be given up to eight times.  p8p8's own |
| `-ovsmall` | smaller ways into the overlays on the C64, the C128, the MEGA65 and the Picocomputer 6502: 9 bytes of main memory for each subroutine called from outside its overlay where there are about 47, through code they share; a call into an overlay takes about 60 cycles longer.  p8p8's own |
| `-ovnofallback` | the overlay file is looked for in the current directory only: the Commander X16's loader does not try the root and does not ask (184 bytes less), a C64 or C128 program does not try the root (20 bytes less).  An error together with `-ovpath`.  p8p8's own |
| `-compat` | warn about what upstream's compiler would not take, of the differences that are known ("For a program that should build with `prog8c` too" above).  p8p8's own |
| `-overlayinfo` | after a 6502 program is built: every block (and the larger subroutines of the ones that stay) with its bytes and whether it could go into an overlay, or why not |
| `-meminfo` | after a 6502 or Z80 program is built: what it takes of main memory and of each overlay, and what is left (`-verbose` prints this too) |
| `-floats auto\|hard\|soft` | on an 8086 machine (`dos`, `dosexe`): the float arithmetic with the 8087's instructions alone (`hard`), without them (`soft`), or both, with the program looking for an 8087 when it starts (`auto`, which the targets have without the option).  On a 68000 machine: `soft` is p8p8's float routines, which need no FPU (what `amiga500` and `atarist` have without the option), `hard` the FPU's instructions (what `amiga1200` and `qemu68k` have; on `amiga500` a program for a 68020 with an FPU, as upstream builds it; an error on `atarist`); no `auto` there yet.  An error on another target.  p8p8's own |
| `-asset X=FILE` | for a Picocomputer 6502 (`-target rp6502`): a file inside the program's ROM file.  `X` is a name, under which the program opens it as `ROM:X`, or an address, where the machine loads it before the program starts (`$10000` to `$1FFFF` is its extended memory, below `$FF00` the program's own).  Can be given up to 64 times |
| `-map` | after a program is built by one of p8p8's code generators (6502 family, Z80, 6809, 68000, 8086): its map, `name.p8map`, with the address and the bytes of every block, subroutine and variable, also of what is in each overlay.  A 6502 program that does not fit gets its map too.  `p8size` reads it (see below) |
| `-libpath` | print the library directory that is used |
| `-target list` | print the targets that the library has, each with its processor, and stop.  p8p8's own |
| `-report <dir>` | write a report of this run into the new directory `<dir>` (see below); `-reportnosource` leaves the program's sources out of it |


## Dependencies for make: `-depfile`

A Makefile has to know which files a program is built from, and a list
kept by hand goes out of date: a module that was added, an included
binary, a library that lives somewhere else.  `-depfile FILE` has the
compiler write the list after a build, as a rule that make reads (what
gcc's `-MD` does for C):

```
build/game.prg: game.p8
	p8c -target c64 -o build/game.prg -depfile build/game.d game.p8

-include build/*.d
```

`build/game.d` then says that `build/game.prg` depends on

- every module that was imported, as the file it was taken from: the
  program's own, the ones from `-srcdirs` (so also libraries that a tool
  such as p8lib keeps elsewhere) and the library's.  A module that is in a
  directory but was not imported is not in it;
- the files of `%asminclude` and `%asmbinary`;
- the target's file, and the files the assembler read by itself (64tass:
  an `.include` or `.binary` inside `%asm`, the library's overlay code).

Every file is also there as a target with nothing behind it, so that make
does not stop when one of them is deleted or renamed; the next build writes
the rule again.  The first build needs the plain rule above (there is no
`.d` yet, and `-include` says nothing about that).

What it does not know:

- a program with overlays has a second file (`game.non`); the rule names
  the program alone, and both are written by the one build;
- files that an assembler other than 64tass reads by itself, from an
  include directive in a program's own assembly (what p8c writes for the
  other processors has none);
- the compiler: add `$(shell command -v p8c)` to the rule to rebuild
  after a new one was installed.

The paths are as the compiler was given them, so make has to run in the
directory the compiler ran in.  The option is an error on a run that
builds no program (`-check`, `-asm`).

## Where a program's bytes go: `p8size`

`p8c -map` writes a map beside the program, and `p8size` (`tools/p8size.py`,
a Python script; `make install` puts it beside `p8c` when there is a
`python3`) reports from it.  The map is the same for every CPU, so the
reports are too.

```
p8c -target cx16 -map main.p8
p8size main.p8map                    # the memory map, the blocks, the 25 largest subroutines
p8size main.p8map --block main       # only the subroutines of one block
p8size main.p8map --vars             # the largest variables
p8size main.p8map --modules          # per source file: what a library costs
p8size old.p8map new.p8map           # what changed between two builds
p8size main.p8map --map --min-free 128   # for a Makefile: exit 1 when less room is left
p8size main.p8map --map --memtop 0xfc00  # the room up to an address of your own, not the target's
p8size main.p8map --json             # everything, for a script
```

A subroutine's bytes are its code and what follows it up to the next one
(tables, strings it alone uses); the block `(runtime)` has what belongs to no
block: the startup code, the code generator's own routines and, for a Z80
program that is linked with z88dk, that library's.  `p8size` also reads a
64tass listing (`-asmlist`, `name.list`), which the reference compiler
writes too; the names in it are less exact.

A program with overlays has them in its map: each overlay with what is in it
and how much of the window it leaves, and what the overlays take of main
memory (the ways in, the ways out and back, the code they share, and the
loader's file where there is one).  `p8size` reports the overlays first and
then main memory; `--check` wants every overlay's entries to fill it.

A 6502 program that does not fit, in main memory or in an overlay, gets its
map all the same: the build fails as before, and `name.p8map` is the map of
the program as it would be, so that what is too large can be found
(`free -3616 bytes (TOO BIG)`).  The assembler is run a second time for it,
without the limits, and what that run writes as the program is removed.  A
program that goes beyond 64 KB, or an overlay beyond the end of memory, has
no map: there the assembler has no addresses to give.

"free" is the room up to where the target says the program must end
(`memory_end` in its file).  A program that uses memory beyond that by
itself, as an editor does for its text, gives the address it really goes up
to with `--memtop` (`0xfc00` or `'$fc00'`), and `--min-free` then counts
from there.

The map is a text file with a line for each thing; its format is in
[docs/DESIGN.md](https://github.com/gillham/p8p8/blob/main/docs/DESIGN.md), "The program's map".

## Which routine goes in which overlay: `p8analyze`

`p8analyze` (`tools/p8analyze.py`, a Python script; `make install` puts it
beside `p8c` when there is a `python3`) reads what a build leaves beside a
6502 program with overlays, its assembly (`name.asm`) and its map (`p8c
-map`, `name.p8map`), to see where the overlays cost time or memory.  It is
meant to grow other analyses; `overlays` is the first.  It is
experimental: its reports and options may still change.

```
p8c -target mega65 -map main.p8          # main.asm and main.p8map, also when it does not fit
p8analyze overlays main.asm              # the calls that cross overlays, and what could move for free
p8analyze overlays main.asm --suggest    # and %overlay lines for a layout that fits
p8analyze overlays main.asm --suggest --margin 1300 --keep uilib.getkey
p8analyze overlays main.asm --free 4000  # a program that fits: the lines for 4000 bytes free
p8analyze overlays main.asm --cold 'uilib.ask_*' --hot main.key_loop
p8analyze overlays main.asm @layout.opts # options from a file, one to a line
p8analyze overlays main.asm -v           # also the subroutines that run the most
p8analyze overlays main.asm --json       # everything, for a script
```

The map is looked for beside the assembly (`--map` names another).  A map
that is older than the assembly, or has subroutines in other places, is
another build's: the report says so first.

**What it reports.**  How full main memory and each overlay are, to the
byte as the map has them, with the ways into the overlays and the loader
they share.  (On the X16 and in a cartridge there are three kinds of way,
each with its bytes from the map: into an overlay from main memory, into
it from another overlay, and out of an overlay into main memory and back.)  The calls from one overlay into another: each brings the
callee's overlay in and the caller's back, every time, so two routines that
call each other are better in the same overlay.  (That is a copy of the
whole overlay where the machine copies them, the C64 with its REU and the
MEGA65; on the X16 and in a cartridge it is a change of bank, which is
quick, and the tool weighs it so.)  A call from main memory counts among
them when an overlay waits above it, however many subroutines of main
memory are in between: `main.price (main, overlay 1 waits) -> ledger.lookup
(overlay 2)`, with the runs that come by way of the waiting overlay (`; of
12789 runs` says how many there are in all).  The calls from main memory
that may bring an overlay in each time, because the caller, or what calls
it, uses another overlay in between: a key loop in main memory that calls
the editing in one overlay and the drawing in another has the two take
turns at every key.  A call back into the overlay that waits brings
nothing in and is in neither list.  The subroutines in main memory that
only one overlay calls: they can go into that overlay without any call
crossing, and the report gives the sizes with them moved.

**How often a call runs** is estimated, for one run of the program's
start.  A loop (the branches back to one label in a subroutine) counts 8
for each call inside it, and a subroutine runs as often as all the calls to
it together: a call in a loop of a subroutine that is itself called in a
loop counts 64.  So what runs for every key comes out far ahead of what
runs once at the start or once for a command.  Subroutines that call each
other in a circle count as one.  Four calls or more in one subroutine of
which only one can run (the arms of a `when`, a chain of `if`-`else`) share
the count: each is `one of 20 ways`.  The tool sees that in the branches
of the assembly; an early way out with a call (an error) looks like an arm
too, until its routine is named with `--cold`.

The estimate cannot know that a path is an error's, or a dialog that waits
for a key, or that something runs for every key.  **`--cold NAME`** says
that a subroutine (a block, a `block.sub`, a pattern as `uilib.ask_*`)
runs seldom: it counts as never run, and so does what only it calls.
**`--hot NAME`** says that one runs all the time (4096 times at least).
Both can be repeated, and a file of options (`@layout.opts`, one to a
line) keeps them.

**Calls through an address** are not seen.  The report names the
subroutines in which they are, and every subroutine whose address is taken
with the subroutines that take it, so that the two can be put together by
hand: a callback in another overlay than the code that calls it is two
overlays brought in for each call.

**`--suggest`** makes up a layout that fits and writes its `%overlay`
lines: first what costs nothing, then what costs least for its bytes.  Each
move shows what it costs (`cost +3200`: 50 for each run of a call that
brings two overlays in, 25 for one from main memory that may bring one in,
1 for a way in alone; 3, 1.5 and 1 where an overlay is a bank) and how
often the subroutine runs: a large number there is code that the program
runs all the time, and a sign that what is left to move costs speed.
`--overlays N` lets it use more overlays than the program has, `--keep`
holds a block or a subroutine in main memory, `--margin` is the room it
leaves free in main memory (256 bytes unless given) and `--overlay-margin`
the room in each overlay (32).  The sizes of a
layout that it makes up are an estimate from the map's; build it to see
the real ones (where the variables behind the program start at a page's
border, the free bytes of a build move a page at a time).

**A program that fits** gets, with `--suggest`, the list of what could
leave main memory next, in the same order, each with the bytes it frees
and the bytes free after it: room for something new.  **`--free N`** writes
the `%overlay` lines for N bytes free.  What a move frees is the
subroutine's bytes less what the ways in and out around it take more, or
plus what they take less: on the X16 a routine that several overlays call
has a way out for each, which go when it moves, so `12 bytes of its own`
can free 30.  A move that would free nothing is not made.  The report also
lists the largest subroutines that have to stay, with the reason: where
one is large (the program's `start`), a part of it as a subroutine of its
own can move.

**What cannot go into an overlay** is the compiler's to say, and the map
has it: the blocks that its own code calls, a subroutine that assembly
somewhere else names (only calls in Prog8 code are led into an overlay), an
interrupt handler, a routine whose assembly installs a handler that is in
its own code (`lda #<_interrupt` and a store into a vector: the library's
keyboard device), assembly that keeps variables in its own code on a
machine where an overlay is copied in afresh, a subroutine that chooses a
bank itself on the X16.  The tool never moves those, and `-v` and `--json`
show the reason of each.  (With the map of an older p8c it has to guess
from the blocks' names, and says so.)

**Strings.**  A string stays in main memory unless the block that uses it
has `%option overlay_data` (see `docs/OVERLAYS.md` for what that asks of
the block).  The report says how many bytes of strings only one overlay's
code names, block by block, and how many of those bytes are **handed on**:
given to a subroutine that may not have that overlay in the window (code in
main memory on the X16, where the bank is switched away for it; on the
other machines another overlay's code, or main memory's that calls into
another overlay), kept in a variable, or returned.  Those need a copy in
main memory first; the rest can move as they are.  The tool follows a
string into the call it is an argument of and no further: a subroutine in
the same overlay that gives its argument on is not seen.  The library and
blocks with `%option overlay_safe` (read from the sources the map names)
are called with the overlay left where it is.

**What it does not see.**  How often a call really runs.  Calls through an
address (callbacks, vectors): a subroutine whose address the program takes
stays in main memory, unless `--callbacks` is given.  Moving one is safe
(its address is then that of its way in, and the ones that are interrupt
handlers or that assembly names stay, by the map); what the tool cannot
know is how often it is called, so it counts one call from each place that
takes the address.  Memory that a routine uses beyond the program, as an
editor's text from `sys.progend()` up: give the room it needs with
`--margin`.  A routine that works on data in the overlays' window: keep it
in main memory with `--keep`.

## One layout for the source: `p8fmt`

`p8fmt` (`tools/p8fmt.py`, a Python script; `make install` puts it beside
`p8c` when there is a `python3`) rewrites Prog8 source in one fixed style,
the way `black` does for Python.  It is p8p8's own: the reference compiler
has no formatter.

**`p8fmt` is experimental.**  It is new in 0.9.0 and its style may still
change, so a file that it leaves alone today may be rewritten by a later
version.  Look at `p8fmt --diff` before letting it rewrite files you care
about, and say what you would have it do differently.

```
p8fmt main.p8 src/          # rewrite the files, and every *.p8 below a directory
p8fmt --check src/          # change nothing; exit 1 when a file would change
p8fmt --diff main.p8        # change nothing; show what would change
p8fmt - < in.p8 > out.p8    # standard input to standard output
```

The style has no options:

- four spaces for each level of braces, no tabs.  A line that continues a
  statement is one level deeper (two when the statement is an `if` or a
  loop, so that it does not look like the body), and so is the statement of
  an `if`, `else` or loop that is written without braces on the next line.
- The opening brace ends the line it belongs to; `} else {` is one line; an
  empty pair is `{}`.
- One space around binary operators, `=` and `->` and after a comma; none
  inside brackets, before the `(` of a call or the `[` of an index, or after
  a prefix operator (`-x`, `&name`, `^^Node`, `@A`).
- No spaces at the end of a line, at most two empty lines in a row (one after
  a `{`, none before a `}`), one line end at the end of the file.  The file
  keeps the kind of line ends it has.

What it never touches: the text of comments, strings, and assembly
(`%asm {{ ... }}`, which also keeps its own indentation, since a label's
column means something to some assemblers).  A comment behind code keeps its
column when that leaves two spaces, so comments in a column stay in one.  It
does not join or split statements, and it does not wrap long lines.

Code that was commented out by a `;` in the first column, with the text
still at its indentation (or one further, where the `;` was inserted), is not
pushed to the right: only the `;` moves to the indentation, and the text
stays in its column where there is room.

Runs of spaces inside a statement become one, so a table that is laid out by
hand loses its columns.  Put such lines between two comment lines:

```
; fmt: off
ubyte[] wave = [   0,  49,  97, 141,
                 180, 212, 235, 250 ]
; fmt: on
```

Before a file is written, `p8fmt` reads its result back: it must have the
same tokens and comments in the same order as the original, and formatting
it again must change nothing.  If either fails the file is left as it was
and the exit code is 123.  A file that it cannot read as Prog8 is left
alone too (exit code 2).

## Pictures and sounds for the Picocomputer 6502: `p8rpassets`

`p8rpassets` (`tools/p8rpassets.py`, a Python script; `make install` puts
it beside `p8c` when there is a `python3`) makes the data that the
`rp6502_vga` and `rp6502_sound` modules take, from PNG and WAV files:

```
p8rpassets bitmap title.png  -o title --bpp 4     # title.bin, title.pal
p8rpassets tiles  arena.png  -o arena --bpp 4     # arena.tiles, arena.map, arena.pal
p8rpassets sprite ship.png   -o ship  --size 16   # ship.spr, ship.pal
p8rpassets sample shot.wav   -o shot.raw          # 8 bits, one channel

p8c -target rp6502 -asset '$10000=arena.map' -asset '$10100=arena.tiles' \
    -asset '$10400=arena.pal' game.p8
```

With `-asset` at an address the machine puts the data into its extended
memory before the program starts; under a name the program loads it
(`rp6502_xram.load("ROM:title", $0000)`).  `p8rpassets --help` has the
formats and the options; `lib/docs/rp6502_sdk.md` the modules.

## Pictures and sounds for the MEGA65: `p8m65assets`

`p8m65assets` (`tools/p8m65assets.py`, a Python script; `make install` puts
it beside `p8c`) makes what the MEGA65's library modules take out of PNG and
WAV files: tiles with their map and colours, sheets for the picture of
pixels, the machine's 16 colour sprites, and 8 bit samples.

```
p8m65assets tiles  arena.png  -o arena      # arena.tiles, arena.map, arena.pal
p8m65assets sheet  ships.png  -o ships      # ships.sheet, ships.pal
p8m65assets sprite player.png -o player --height 21
p8m65assets sample shot.wav   -o shot.raw --rate 8000
```

`p8m65assets --help` describes the formats and how the colours are numbered;
[lib/docs/mega65_sdk.md](lib/docs/mega65_sdk.md) (section 5.14) shows the
files in a program.

## When something goes wrong

If p8c rejects a program it should accept, builds one that misbehaves, or
stops with "internal error", please report it:
<https://github.com/gillham/p8p8/issues> (the form there asks for what is
needed).  The smallest program that shows the problem is the best report.  When that is hard to make, run the same
command once more with `-report` and a directory that does not exist yet:

```
p8c -target cx16 game.p8 -report problem
```

The compiler runs as it would without the option, and writes into
`problem/` everything needed to repeat the run somewhere else:

| File | What |
|---|---|
| `report.txt` | the versions of p8c and of the library, the kind of machine, the command, how the run ended, and every file that was loaded |
| `output.txt` | what the run printed, with the commands it ran and where each module came from |
| `out/` | the files the run wrote: assembly, IR, the program |
| `src/` | the program's own source files |
| `tools.txt` | the versions of 64tass and clang |

**The directory contains your source code.**  Look through it before you
attach it; `-reportnosource` writes the same report without `src/` (the
assembly in `out/` is still made from your program).  Files a program pulls
in with `%asminclude` or `%asmbinary` are not copied.

When the compiler itself crashes, it says in which stage and at which file or
subroutine, and exits with status 70.

## Working on the compiler

The tests, which suite to run after which change, and the layout of the
repository are in the repository's
[docs/DEVELOPMENT.md](https://github.com/gillham/p8p8/blob/main/docs/DEVELOPMENT.md).  Nothing there is needed to
compile programs with p8c.

## Licence and credits

Prog8 is the work of Irmen de Jong and is licensed under the GPLv3.  p8p8
builds programs with Prog8's standard library and was written with its
documentation and sources as the reference.  The startup code in
the library's `target.properties` files for the C64, C128, X16 and PET is
taken from the Prog8 compiler's sources.

The LLVM support files in `runtime/` (`mos-c64-support.c`,
`windows-console.c`, `hosted-keys.c` and the helper functions in the `.ll` files) come from
the LLVM branch of Prog8 that p8p8 is built with, which is by the author of
p8p8 and not part of Prog8 itself.

p8p8 is licensed under the GPLv3 too; see [LICENSE](LICENSE).  As with Prog8
itself, the files the compiler generates (intermediate files and the programs
it builds) are excluded: you can do with those whatever you want.
