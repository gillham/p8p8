# Target machines

A 6502 machine is described to p8p8 by a text file, in the format of the
upstream compiler's custom targets (a Java properties file).  Nothing about
the Commodore 64, the Commander X16 or any other machine is built into the
compiler: its memory map, zero page and startup code come from such a file,
and changing them is editing it.

```
p8c -target c64 ...                             a name
p8c -target config/mega65.properties ...        a file
```

A name is looked for as

1. `<lib>/<name>/target.properties`
2. `<lib>/targets/<name>/target.properties`
3. `<lib>/targets/<name>.properties`

where `<lib>` is the library directory (see "Where the library is").  The
machines that the upstream compiler has built in (c64, c128, cx16 and pet32)
are files of the library too, with the values of its built-in targets; a
library without them, such as a plain copy of upstream's `prog8lib`, has no
6502 machine for p8p8.

The llvm targets and `virtual` are not machines of this kind and have no
file.

## The 68000 machines

A 68000 machine has a file too, and it is short, because the processor and
the kinds of program file are what the compiler knows:

```
cpu = 68000                 # or 68020
encoding = iso
output_format = macapp      # amigahunk, tos, macapp, genesis, elf
load_address = 0
memtop = $fffffffe
fpu = none                  # none, optional, yes
```

| Key | What |
|---|---|
| `cpu` | `68000` or `68020`: which instructions the code generator may use |
| `output_format` | the program file, and with it the system the program is for: `amigahunk` (AmigaOS), `tos` (a GEMDOS program), `macapp` (a Macintosh application), `genesis` (a cartridge, laid out by the `link.ld` beside the file), `elf` (QEMU's virt machine) |
| `fpu` | `none`: the machine cannot have one, floats are p8p8's own routines and `-floats hard` is an error; `optional`: none unless `-floats hard` is given; `yes`.  Not given: a 68000 has none, a 68020 has one |
| `load_address`, `memtop` | what the IR file says of the program (`-ir`, and for `-codegen upstream`) |

The files are in the library's `targets/<name>/`, beside the modules that
p8p8 adds or changes for the machine; a module that is not there comes from
upstream's `prog8lib/<name>/`, as for any machine.  Three of the six are
p8p8's own and not upstream's: `atarist`, the Atari ST, `macplus`, the
Macintosh Plus and the 68000 Macintoshes after it, and `genesis`, the Sega
Genesis / Mega Drive.

The other three (`amiga500`, `amiga1200`, `qemu68k`) are built into
upstream's compiler.  p8p8 knows what their files say, and uses that when a
library has no file for them, so that a plain copy of upstream's library
still builds for them.  With p8p8's own library the files are what is read.

A file of your own can make another machine of one of these kinds
(`tests/m68k/ownmac.properties` is the Macintosh Plus under another name:
`base` names the file it is made from, `library` where its modules are).
A new kind of program file, or another system, is a change to the compiler.

## A machine that is the host

A target file with `cpu = llvm64` is not a machine with a processor of its
own but the computer p8c runs on, with modules of its own: the library's
`host` (a window, tiles, pads and sound for games, see the library's
`docs/host_sdk.md`).  `-target host` then builds a program as `-target llvm64`
does, with the file's directory searched for modules after the `-srcdirs`
directories and before the host's own.  One more key is read:

| Key | What |
|---|---|
| `link_args` | added to the end of the command that links, as it is: the shell reads it, so `$(...)` can ask a tool where a library is.  Not used on Windows |
| `link_args_windows` | the same for Windows, whose command line has `%NAME%` for a variable of the environment and no `$(...)` |

## A library in parts

When the `-lib` directory has a `prog8lib` directory in it, it is a library
laid out in parts: `prog8lib/` with upstream's standard library as it comes,
`common/` with shared modules that are added or changed, and
`targets/<name>/` with each machine's `target.properties` and the modules
that are its own (also for a target without a configuration file, such as
llvm64).  A module is then looked for in the `-srcdirs` directories, in
`targets/<name>/`, in `prog8lib/<name>/`, in `common/` and in `prog8lib/`,
in that order, so what is added lies over the standard library without
changing it.  `library:` files of `%asminclude` and `%asmbinary` are found
the same way.

A `library` value that starts with `../` is beside the configuration file's
directory (`library = ../vic20` for a variant that shares another machine's
modules); any other path is from where the compiler runs, as upstream has
it.  The assembler is given the configuration file's directory as an include
directory, for the files its startup code includes.  The target's own
directory is searched before the one it names: `prodos` takes the Apple II's
library from `../appleii` and has a `diskio.p8` of its own.

## Where the library is

1. the directory `-lib` names
2. `P8P8_LIB` in the environment
3. `../lib/p8p8` from the directory the compiler is in (an installed compiler:
   `bin/p8c` and `lib/p8p8`; `make install` puts them there)
4. `../../lib` from there (a compiler in its repository: `build/<host>/p8c`)
5. `.prog8-reference/compiler/res/prog8lib` in the current directory

The compiler's own place is found in `PATH` when it was started by name, and
symbolic links to it are followed.  `p8c -libpath` prints the library
directory that is used.
`p8c -target list` prints the targets in it: every directory of
`targets/` with a `target.properties`, and the targets that have none
(the llvm targets and `virtual`), each with its processor.  A file of your own that is given as
`-target path/name.properties` is not in the list.

## The file

`key = value` lines; `#` and `;` start a comment line; a value goes on in
the next line after a backslash at the end; `\n` in a value is a new line.
Numbers are decimal, `$hex`, `0xhex` or `%binary`.  A list of addresses is
`$02-$06,$0a,$9b` (ranges include both ends).

### Keys of the upstream format

| Key | Meaning |
|-----|---------|
| `cpu` | `6502`, `65c02`, `65816` or `45gs02` (the MEGA65; `-cpu` on the command line chooses another) |
| `native65816` | `rest`: with a 65816 the program runs in native mode from start to end, because the machine's ROM allows it (the Commander X16) or the machine has none (the SNES).  Without the key it stays in emulation mode, and the 16-bit runs of the code switch to native mode and back.  With `rest` the compiler also calls the library's routines for 16-bit registers (`math816.asm`: word division, long multiplication and division) in place of `math.asm`'s, unless the target has a `call_alias` of its own.  `never`: no native mode at all and so no 16-bit runs, for a machine whose interrupt handler a program in native mode does not survive (the Foenix F256's kernel, where `f256flat` does not have the library's way around it) |
| `encoding` | the default text encoding: `petscii`, `iso`, `atascii`, ... |
| `output_type` | `PRG`, `RAW`, `XEX` or `LIBRARY`: the default of `%output`, and what the assembler is asked to write |
| `output_extension` | (optional) of a `RAW` program's file instead of `.bin` (the `nes` target: `.nes`; `snes`: `.sfc`; `f256`: `.pgz`) |
| `launcher` | `BASIC` or `NONE`: the default of `%launcher` |
| `load_address` | the default of `%address` |
| `memtop` | the default of `%memtop`: the program must end below it |
| `zp_scratch_b1`, `zp_scratch_reg`, `zp_scratch_w1`, `zp_scratch_w2`, `zp_scratch_ptr` | the zero page cells the library's assembly code uses (`P8ZP_SCRATCH_...`); `zp_scratch_reg` is `zp_scratch_b1` + 1 |
| `zp_fullsafe`, `zp_kernalsafe`, `zp_basicsafe` | the free zero page locations for `%zeropage full`, `kernalsafe` and `basicsafe` |
| `virtual_registers` | where the library has the 32 bytes of R0-R15; when that is in the zero page they are not given to variables |
| `overlay_window_start`, `overlay_window_end` | (optional) where an overlay's code is while it runs (the end is the first address after it); with `overlay_thunk` this gives the machine overlays (`%overlay n`) |
| `overlay_thunk` | the code a call into an overlay goes through, in main memory: `%t` is the subroutine, `%n` the overlay's number; it has to keep A, X, Y and the flags both ways |
| `overlay_in`, `overlay_in_full` | (optional) routines written once for each overlay (`p8_overlay_in_N`, `p8_overlay_inp_N`), for thunks that call them first and so stay short |
| `overlay_thunk_fast` | (optional) the thunk for an ordinary subroutine, which only has to keep A, X and Y |
| `overlay_thunk_small`, `overlay_enter` | (optional, both) with `-ovsmall`: a smaller thunk for an ordinary subroutine, and what it calls, written once for each overlay as `p8_overlay_enter_N` (`%n`: the overlay) |
| `overlay_max` | (optional) the highest overlay number the machine has room for |
| `overlay_thunk_cross`, `overlay_thunk_cross_fast` | (optional) the thunks for a call from one overlay into another, where that differs from a call out of the main program |
| `overlay_return`, `overlay_return_fast` | (optional) for a machine where the window is also the program's for its data: the whole stub, in main memory, that a call out of overlay `%n` to `%t` goes through |
| `overlay_back`, `overlay_back_full` | (optional) routines written once for each overlay (`p8_overlay_back_N`, `p8_overlay_backp_N`), for the stubs to end in |
| `overlay_select` | the address where one byte chooses the overlay that the next record of the program's file is loaded into |
| `overlay_loader` | (optional) an assembly file beside the target file: the loader of a program with overlays, assembled as `name.prg` with `p8_entry` and the macro `p8_file` defined; `name.non` then has the main program in it too.  Without it `name.prg` is the main program and `name.non` has the overlays only |
| `image_size`, `image_ext` | (optional) for a machine whose program file is the image of a whole cartridge: p8c writes one file of that size, filled with `$ff`, with the program at its end (the extension, `.bin` unless given).  A program with overlays has its banks in the same file.  `-noimage` gives the program alone.  (`overlay_image_size` and `overlay_image_ext` are read as well: the keys' earlier names.) |
| `fixed_blocks_apart` | (optional) `true`: a block at an address (`name $fdfe { ... }`) is placed there out of line, and what comes after it in the program goes on where the program was (without it, as with `prog8c`, the rest of the program follows the block).  The assembler refuses a block that lies where the program is.  `sys.progend()` is then the end of the program without such blocks, so this is for a machine whose program is ROM. |
| `image_header` | (optional) bytes that the image's file begins with, as pairs of hex digits (an iNES header: the `nesmmc1` target); they do not count in `image_size` |
| `image_bank_size`, `image_bank_tail` | (optional) for a cartridge that may start with any bank where the fixed one belongs: that many bytes of the image's end (the vectors, and code the reset goes through) are also put at the end of every bank of that size; a bank that has no room for them is an error |
| `overlay_image_first` | (optional) for overlays that are banks of a cartridge: the number of the bank at the start of the image |
| `overlay_store` | (optional) where the overlays are kept, for a support file that wants to know (the MEGA65: an address beyond 64 KB; the C64 and the C128: where in the REU the area of p8p8's programs starts, `auto`, `0` or `$080000`, see docs/OVERLAYS.md, "Sharing the REU").  The generator defines `p8_overlay_store` (the number) and `p8_overlay_auto` (1 for `auto`) before the support file, and `p8_overlay_count`, the highest overlay's number, in every program of a target with `overlay_support` (0 without overlays), for library code that asks |
| `overlay_calls` | (optional) `far`: the overlays are banks of the program that are all in memory at once, and a `jsr` does not leave its bank (the 65816: the `snes` target).  Every `jsr`, `jmp` and `bra` in an overlay's code is written as the macro `p8far_jsr`, `p8far_jmp` or `p8far_bra`, which the target defines (`asm_symbols`) and which writes a plain instruction within a bank and a long call out of it.  A call through a pointer goes to `prog8_far_through` in the main program.  Data is never in such an overlay |
| `overlay_head` | (optional) lines that every overlay begins with (`%n` is its number): the SNES's `rtl` and `rts` that a call from another bank returns through |
| `snes_checksum_at` | (optional) where in the file the four bytes of a SNES header's checksum are (`$7fdc`): p8c puts the 16-bit sum of the file's bytes there, and its complement before it, in a program's file with or without overlays |
| `image_main` | (optional) `first`: the main program is the image's first bank and the overlays follow (`overlay_image_first = 0` puts overlay 1 right behind it); without it the main program is at the image's end |
| `image_plain` | (optional) `false`: a program without overlays is not made an image of `image_size` bytes; the assembler's file is the program |
| `overlay_support` | (optional) an assembly file that is included in a program with overlays (what the thunk calls), after `p8_overlay_window`, `p8_overlay_size`, `p8_overlay_select`, `p8_overlay_store`, the table `p8_overlay_sizes` (a word for each overlay: the bytes of its code) and the macro `p8_overlay_file` |
| `far_address_bits` | (optional) how many bits an address of data can have on a machine with memory beyond 64 KB (24, 28); a long is such an address when the program's CPU is the 65816 or the 45GS02 |
| `virtual_registers_zp` | (optional) the zero page address R0-R15 are moved to when the program has the zero page to itself (`%zeropage kernalsafe` or `full`) |
| `bss_goldenram_start`, `bss_goldenram_end` | the memory `-varsgolden` puts the variables without an initial value in |
| `bss_highram_start`, `bss_highram_end` | the same for `-varshigh N` (N: the RAM bank, for the library's startup code) |
| `romable` | (optional) `true`: for a machine whose programs are always ROM (the NES, the SNES, the GameTank).  Every program is built as if it said `%option romable`: the assembler stops at an instruction that writes into the program.  p8p8's own |
| `vars_golden` | (optional) `true`: for a machine whose program is ROM.  The variables go to the golden ram (`bss_goldenram_start`, `bss_goldenram_end`) when no option (`-varsgolden`, `-varshigh`, `-varsaddress`) and no `%varsaddress` says where, and a variable with an initial value is with them wherever they go and gets its value from code at the start (an array or string with values stays in the program).  A program with `%option romable` then needs no option either. |
| `vars_address` | where those variables go when no option says so (`-varsaddress` on the command line) |
| `library` | the directory of the machine's own library modules (syslib and so on).  Without it: `<lib>/<name>`.  The modules all machines share come from `-lib` |
| `custom_launcher_code` | when not empty: the whole launcher and startup code, written after the `* = address` line as it is, instead of what p8p8 writes.  The text is the same for every program, so p8p8 defines the assembler symbol `prog8_zeropage_safe` before it (an extension): 1 when the program leaves the zero page as BASIC needs it (`%zeropage basicsafe` or `dontuse`), 0 when the machine has to be reset at the end, as the compiler's own startup code does it |
| `assembler_options` | more options for 64tass, before `--output` |

Read by the upstream compiler and not used by p8p8 yet: `io_regions`,
`supports_banked_calls`, `pointer_size`.

### Keys of p8p8's own

These express what the upstream compiler has in its code for its built-in
targets.  The upstream compiler ignores keys it does not know, so one file
serves both.

| Key | Meaning |
|-----|---------|
| `zp_floatsafe` | the free zero page locations for `%zeropage floatsafe` (without it: the basicsafe list) |
| `zp_restore` | zero page locations that the machine's ROM may keep something in between two programs (JiffyDOS's, on the C64 and the VIC-20).  A `%zeropage basicsafe` program that gets one of them for a variable saves it at its start and puts it back at its end.  The compiler writes the saving into its own startup code (a `custom_launcher_code` has `#p8_zp_save` at its start, a macro the compiler defines, empty when there is nothing to save) and the code that puts them back as `p8_zp_restore`; the library's `cleanup_at_exit` calls that when `p8_zp_kept`, which the compiler defines, is not 0 |
| `asm_symbols` | lines for the assembler before the program: symbols the library expects |
| `asm_symbols_floats` | used in place of `asm_symbols` in a program that uses floats |
| `startup_code` | the first instructions of the program, before the stack pointer is saved.  Symbols that the machine's library is assembled with can be set here too, a line each (`name = value`): the `plus4` library takes `p8_roms_out`, `p8_cinv`, `p8_irq_dfrt` and `p8_irq_dfend` from it, and a target file based on `plus4` must have them (`plus4ram` gives them its own values and, the ROMs being out, the routines `p8_rom_return`, `p8_rom_peek` and `p8_rom_clock`; its file says what each is) |
| `startup_code_floats` | instructions before the call of `main.start`, in a program that uses floats |
| `exit_code` | lines after the startup code: routines the library jumps to at the end |
| `reset_address` | what is pushed as the return address of the program when the zero page is not kept (default `sys.reset_system`) |
| `startup_first` | `true`: in a program that BASIC starts, the block `p8_sys_startup` is written right after the first instructions, before the program's blocks, and not where it comes among them.  For a machine with a ROM over memory that a long program reaches (`c64`: BASIC at `$a000`): the routines that switch the ROM out at the start and in at the end are then below it, whatever the program's length.  What the program returns to at its end must be there as well (`c64`: its `exit_code` and `reset_address`) |
| `memtop_floats` | where a program that uses floats must end, when that is lower than `memtop` (`c64`: `$a000`, the BASIC ROM with the float routines stays in) |
| `jsrfar_routine` | the routine for a call into another bank (default `<name>.x16jsrfar`) |
| `far_portal` | far memory behind a register of the machine: its address (`rp6502`: `$ffe4`, the RIA's RW0).  A load or a store at that register is the byte at the address held in the two registers two bytes above it; the register between is a step that is added to the address after each access.  With `far_address_bits` it gives the program far memory on any CPU (`&ubyte X = $10200`, `@($10200)`): only the low 16 bits of a far address count |
| `newline` | `lf`: `"\n"` in a string is a line feed (10); without the key it is a carriage return (13), as the Commodores have it.  (`rp6502`, whose console and files end a line with a line feed) |
| `output_format` (a 6502 machine) | `rp6502`: the ROM file of a Picocomputer 6502, `name.rp6502`, which p8c makes of the assembler's plain image: the program's bytes in chunks of up to 1 KB, each with its CRC-32, and the reset vector, which is the load address.  The machine and its emulator load that file; no tool of the machine's SDK is needed.  Beside it `name.sym`: the program's names and addresses as the machine's emulator reads them |
| `output_format` (Slate) | `slate`: the program's file begins with the header of Slate's `NAME.APP`, which the library's startup file writes; p8c puts the file's size and the checksum into it, and stops at a program without overlays of more than the 8 KB of one bank; one with overlays becomes a file of several banks |
| `call_alias` | `name=other,name=other`: an operand the generator writes that is one of the names, or goes on from it with `.` or `+`, gets the other in its place.  For a target with its own version of a routine that the compiler calls, and of the cells it takes its arguments in (`slate`: `prog8_math.multiply_words` and the other word and long arithmetic, which its `prog8_math.p8` has once for the system's ROM and once as the library's own) |
| `vars_relocated` | the name of an assembler symbol, for a program with overlays on a machine that has no fixed memory all of its banks see (`slate`): the start of memory the program asks the system for when it starts.  All variables, and the main program's strings and arrays (their bytes stay in the program and are copied there), get addresses from that symbol on.  With `output_format = slate`, p8c assembles each bank with the symbol at three addresses and lists the bytes that differ, for the library's start code to adjust (docs/SLATE.md) |
| `indirect_jump` | `routine`: a jump or call through a pointer is written as a jump to the library's `prog8_far_through`, not as `jmp (P8ZP_SCRATCH_W1)`.  For a machine where the direct page is not page 0 (`slate`: every task has its own): the 65816 has no jump through a cell of the direct page, and the assembler would write one through page 0 of memory |
| `exit_mode` | `native`: with `native65816 = rest`, `sys.exit()` does not take the CPU back to emulation mode first (`slate`: the system the program returns to is a 65816's own) |
| `asm_end` | lines for the assembler after the whole program (`atari`: one more part of the `.xex`, which puts the program's start in `RUNAD`, where DOS starts what it has loaded) |
| `run_command` | what `-run` runs, with `{file}` for the program (`appleii`: bobbin; `atari`: atari800).  Without it `-run` knows the C64 (`x64sc`) and the Commander X16 (`x16emu`) |

### A target file made from another

`base = file` (beside this one, or a whole path) names a target file whose
keys this one has as well: what a file says itself comes first.  A path in
a key of the base is still read from where the file that names it is, so a
file elsewhere states `library` (and `float_source`) itself.  The tests'
trs80gp variants are made this way.

### A Z80 machine

`cpu = z80` makes the target a Z80 machine: p8p8's Z80 code generator
writes the program (assembly for z88dk's z80asm), and none of the 6502 keys
above apply.  `cpm`, `trs80`, `trs80m4`, `zxspectrum` and `zxspectrum128` are such targets.  The routines are lines of
assembly that end by returning; a line that ends with a colon is a label.
`tests/z80/trs80gp.properties` is a target file of one's own made from
`trs80`: its console also prints, and its end stops the emulator, which is
how the tests see what a program does in trs80gp.  The keys it reads:

| Key | Meaning |
|-----|---------|
| `load_address` | where the program begins (`$0100` for CP/M) |
| `output_extension` | of the program file (`.com`, `.cmd`, `.tap`) |
| `overlay_block_first` | (optional, with `output_format = pgz`) the number of the RAM block of overlay 1, in blocks of the window's size (8 without it) |
| `overlay_block_size` | (optional, with `output_format = pgz`) the size of such a block where it is more than the window, which then begins inside its block (`f256flat`: banks of `$10000`, the window from `$010200`) |
| `output_format` | `pgz`: the assembler writes a Foenix `.pgz` (the target's `assembler_options` say so), and a program's overlays become segments of that file, overlay n at the address of block `overlay_block_first` + n - 1; `cmd`: a TRS-80 command file (load records and a start address), which p8c makes of the assembler's plain image; `tap`: a ZX Spectrum tape file, the plain image behind a BASIC program of one line that makes room for it (`CLEAR` to the load address less one), loads it and calls it, and after it the overlays as blocks without headers; without it the plain image |
| `startup_code` | the first instructions, when the machine needs any: where the stack is (`\n` between lines) |
| `stack_size` | the program gets a stack of its own of this many bytes (the TRS-80, whose DOS calls a program on a small stack) |
| `exit_code` | how the program ends; `sys.exit` comes here too |
| `exit_hook` | lines before the end, whichever it is (the tests' trs80gp variant stops the emulator there) |
| `console_out` | a routine: the character in A to the console |
| `key_poll` | a routine: A = a key, or 0 when none is waiting |
| `char_in` | a routine: A = a character that is waited for and shown |
| `console_tap` | lines that see every character first, with it in A (the tests' trs80gp variants send it to the printer) |
| `machine_cells` | lines that are always part of the program: places that the machine's routines and its library share (and routines: the ZX Spectrum's screen routines are here) |
| `wait_jiffy` | a routine that takes a 60th of a second, for `sys.wait` (without it there is no wait) |
| `ticks` | a routine: HL = the clock in 60ths of a second (without it `sys.ticks()` is 0) |
| `command_line` | a routine: HL = the command line, a text that ends with 0 (without it there are no arguments).  With it the program has a word `p8_entry_hl`, for what the first instructions are given, and 82 bytes at `p8_line` to copy a line to |
| `overlay_window_start`, `overlay_window_end` | (optional) where an overlay's code is while it runs; with `overlay_call` this gives the machine overlays (`%overlay n`).  Each overlay is a section of the assembly at that address, which the assembler writes as a file of its own |
| `overlay_call` | lines that are part of a program with overlays: the routine `p8ov_call`, which every call into an overlay from outside it goes through.  It is called from a stub of six bytes (`call p8ov_call`, a byte with the overlay's bank, the subroutine's address) and has to keep A, HL and DE both ways |
| `overlay_load` | (optional) lines after the first instructions of a program with overlays: what brings the overlays into their memory.  The table `p8ov_table` has a byte with the bank and a word with the length for each, and a 0 at its end |
| `overlay_banks` | (optional) the bank of each overlay, the first for overlay 1 (`1, 3, 4, 6, 7`): the number in the stubs and the table, and as many overlays as the machine has.  Without it overlay n is bank n |
| `overlay_files` | (optional) the overlays are files of their own beside the program, with this extension and the overlay's number (`ov`: `name.ov1`), each in a command file's load records at the window's address; the program then has its name in capitals at `p8ov_name`, ended by 0, for the lines that load them.  Without it the overlays are part of the program's file (a tape) |
| `overlay_exit` | (optional) lines at the end of a program with overlays, before `exit_hook` and `exit_code` |
| `overlay_zcc_platform`, `overlay_zcc_init` | (optional) what `zcc_platform` and `zcc_init` are for a program with overlays, when it must be linked another way (the stack and the heap below the window) |
| `run_command` | what `-run` runs, with `{file}` for the program (p8p8) |
| `zcc_platform` | z88dk's platform for a program with floats, which `zcc` links (`+cpm`) |
| `library` | for a Z80 machine the target's own directory is searched before it: `trs80` has its own `textio.p8` and takes the rest from `../z80` |
| `zcc_init` | lines for the start of zcc's own first instructions (the TRS-80: an empty command line, since zcc's code writes into the one it is given) |
| `float_source` | a C file that is linked with such a program, from the target's directory (`../z80/z80-float.c`: the one the Z80 machines share) |
| `library` | the directory with the target's modules, as for any target |
| `library_platform` | a subdirectory of `library` that is searched before it (p8p8) |

### An 8086 machine

`cpu = 8086` makes the target an 8086 machine: p8p8's 8086 code generator
writes the program (assembly for nasm, which makes a flat file of it).
`dos` (an MS-DOS `.COM` program) and `dosexe` (an `.EXE` program) are such targets.  The routines are lines of
assembly that end by returning; a line that ends with a colon is a label.
A routine may change every register but the segment registers and SP.  The
keys it reads:

| Key | Meaning |
|-----|---------|
| `load_address` | where the program begins (`$0100` for a `.COM` file) |
| `output_extension` | of the program file (`.com`, `.exe`) |
| `output_format` | `exe`: an `.EXE` file, with the code in a segment of its own and the data and the stack in another; without it the program is one piece from the load address on |
| `startup_code` | the first instructions, when the machine needs any |
| `memory_end` | the first address that is not the program's: the assembler stops with an error when the program and its variables do not end before it (the stack is above) |
| `exit_code` | how the program ends; `sys.exit` comes here too, with the status in AL |
| `exit_hook` | lines before the end |
| `console_out` | a routine: the character in AL to the console |
| `key_poll` | a routine: AL = a key, or 0 when none is waiting |
| `char_in` | a routine: AL = a character that is waited for |
| `machine_cells` | lines that are always part of the program's data |
| `end_code` | lines after the variables with values |
| `wait_jiffy` | a routine that takes a 60th of a second, for `sys.wait` (without it there is no wait) |
| `ticks` | a routine: AX = the clock in 60ths of a second (without it `sys.ticks()` is 0) |
| `arguments` | the routines `p8rt_argc` (AX = the number of arguments) and `p8rt_argv` (AX = the argument whose number is in AX); without it there is one argument, which is empty |
| `arguments_data` | the data of those routines |
| `floats` | how the float routines are written: `8087` or `hard` (with its instructions alone), `software` or `soft` (without them), or `auto`, the default: both, and the program uses the 8087 when it finds one at its start.  `-floats` on the command line comes before it |
| `run_command` | what `-run` runs, with `{file}` for the program |
| `library` | the directory with the target's modules, as for any target |

### A 6809 machine

`cpu = 6809` makes the target a 6809 machine: p8p8's 6809 code generator
writes the program (assembly for lwasm of lwtools).  `coco2`, `coco3`,
`coco2ram`, `coco3ram`, `dragon32`, `dragon64` and `sim6809` are such targets.  The routines are lines of assembly that end by
returning, as for a Z80 machine; a line that ends with a colon is a label.
`tests/m6809/xroar-coco2.properties` is a target file made from `coco2`
(`base`): its program ends at a fixed address, where XRoar is told to stop,
and keeps what it prints in memory, which is how the tests see what a
program does in XRoar.  The keys it reads:

| Key | Meaning |
|-----|---------|
| `load_address` | where the program begins (`$0e00` for the Color Computer) |
| `output_extension` | of the program file (`.bin`, `.hex`) |
| `output_format` | lwasm's format: `decb` (a file for `LOADM`, the default), `dragon` (a DragonDOS binary), `ihex`, `srec`, `raw` |
| `startup_code` | the first instructions, when the machine needs any |
| `stack_size` | the program gets a stack of its own of this many bytes; without it the stack is the one it was called on |
| `memory_end` | the first address that is not the program's: the assembler stops with an error when the program and its variables (and that stack) do not end before it. A program that `%address` or `-address` put above it is not checked |
| `exit_code` | how the program ends; `sys.exit` comes here too, with the status in B.  The stack pointer is what it was at the start, so `rts` goes back to who called the program |
| `exit_hook` | lines before the end |
| `console_out` | a routine: the character in A to the console |
| `key_poll` | a routine: A = a key, or 0 when none is waiting |
| `char_in` | a routine: A = a character that is waited for (not shown) |
| `console_tap` | lines that see every character first, with it in A |
| `machine_cells` | lines that are always part of the program |
| `wait_jiffy` | a routine that takes a 60th of a second, for `sys.wait` (without it there is no wait) |
| `ticks` | a routine: D = the clock in 60ths of a second (without it `sys.ticks()` is 0) |
| `tail_code` | lines after everything else (the simulator's reset vector) |
| `rom_out`, `rom_in`, `rom_start` | a machine whose program runs with the ROMs switched out (`coco2ram`): the lines that switch them out and in, and the address from which a call is one into the ROM (default `$8000`).  The generator switches them out after `startup_code`, in before `exit_code`, and around every call into the ROM.  The lines must keep the registers (`coco3ram`, where they change the memory blocks, saves A) |
| `upper_variables`, `upper_variables_end`, `lower_blocks` | on such a machine: variables in the memory that the program has in place of the ROMs, from the first address up to (not including) the second.  The variables without values go there, and the generator's own places for values, but no floats, structs or slabs, and not the variables of the blocks that `lower_blocks` names (with commas): what a routine of the ROM is given the address of must stay below.  `sys.upperstart()` is the first address after them (`coco3ram`) |
| `high_code_end`, `high_loader` | on such a machine: code in that memory too, for a program that is too long for the memory below (`coco3ram`).  p8c assembles the program once to measure it, and when it does not end before `memory_end`, the code of some of its blocks (not those of `lower_blocks`) is put after the variables there, up to (not including) `high_code_end`.  The records of the program's file for that memory are moved behind the record that ends the file (a length, an address and the bytes of each, and a length of 0 last), and `high_loader`, lines of assembly, is put before `startup_code` (or where `startup_code` has the line `;high_loader`) to read them into the memory.  Only for a DECB file |
| `bss_highram_start`, `bss_highram_end` | on such a machine: the same memory for the same variables, from the first address to the last, when the program is built with `-varshigh N` and only then (`coco2ram`; N means nothing here) |
| `float_accumulator`, `float_load`, `float_store`, `float_add`, `float_sub`, `float_mul`, `float_div`, `float_compare`, `float_from_word`, `float_normalize`, `float_to_long`, `float_floor`, `float_half`, `float_unpack`, `float_power`, `float_sqrt`, `float_sin`, `float_cos`, `float_tan`, `float_atan`, `float_ln` | floats are those of a Microsoft BASIC in the machine's ROM: where its accumulator is, and its routines (the comments in `coco2/target.properties` say which each is).  Without them the machine has no floats |
| `run_command` | what `-run` runs, with `{file}` for the program |
| `library` | the directory with the modules; the target's own directory is searched before it |

## What the zero page lists do

Scalar variables go to the free zero page locations: those with `@zp` or
`@requirezp` first, then the others, the most used first; what is left
goes to the temporary cells of the generated code.  The scratch cells and
`%zpreserved` ranges are taken out, `%zpallowed` restricts the rest.  With
`%zeropage dontuse` nothing is placed there.

What the lists must leave out depends on the mode.  With `full` the
machine's interrupt still runs, so everything its handler reads or writes
stays out, the vector it is entered through included when that is in the
zero page.  With `kernalsafe` the ROM routines that the library calls must
work as well, and with `basicsafe` the BASIC the program returns to.

`tools/zptrace.py` helps to check a list against a ROM: it follows the code
from the entries it is given and prints the zero page locations it reads
and writes.

```
python3 tools/zptrace.py e000=kernal.bin -- ea31            # a C64's interrupt handler
python3 tools/zptrace.py e000=edit.bin f000=kernal.bin -- e455 ffd2 ffe4
```

A ROM that is left out (BASIC's, say) ends the trace where the code goes
there, with a note; so do jumps through a vector, whose usual target is
then given as another entry.  The trace follows every branch, also those
for devices a program never uses (the cassette), so it names more than a
run would touch.

`make zpcheck` does both for the Commodore targets that VICE has a machine
for (C64, C128, the VIC-20s, Plus/4, PET with 40 and 80 columns).  For each
mode a program fills every location of the list with 0, then with `$ff`,
lets the machine run for five seconds and compares; with `kernalsafe` and
`basicsafe` it also prints, moves the cursor and reads the keyboard through
the ROM.  Then the interrupt handler in the ROM is followed, and nothing it
uses may be in the `full` list: that also finds locations that change only
at a key press.  It does not show that BASIC works after a `basicsafe`
program, and it knows nothing of disks and cassettes.  A new 6502 target
with an emulator is added to the table at the top of `tests/zpcheck.py`.

The `full` lists of c64, c128, the vic20s and pet32, and pet32's
`kernalsafe` list, are p8p8's and not upstream's for what this found; each
file says what was taken out and why.

The rule behind that: a list holds only what is free without the program
doing anything for it.  A location the machine uses now and then is not
given to a variable by the compiler, even when a program could make it
safe, since which variable lands there changes with every build.  A program
that knows better takes such a location itself, by its address:

```
&ubyte fast_counter = $cc       ; a C64 with the interrupt off, or its own handler
&uword fast_pointer = $d1
```

The upstream list a file replaced is in a comment beside the new one.

`tools/romzpdiff.py` asks the other question, for a ROM that replaces a
stock one: which locations of a list does its changed code use?  The
`zp_restore` lines of the C64 and the VIC-20, what JiffyDOS keeps between
its commands, came of it (`lib/docs/jiffydos.md`).

```
python3 tools/romzpdiff.py e000 jiffydos.bin '$02-$06,$b0-$b1,$be-$bf' kernal.bin
```

## Platforms of llvm32: triple profiles

`-target llvm32` is for 32-bit platforms through LLVM, and which one is a
*triple profile*: a properties file in the format of the LLVM branch of Prog8
(its `llvm-triples` directory), in the library's `triples/` directory.

```
p8c -target llvm32 program.p8                                    # wasm32-wasip1 (on a 32-bit machine: that machine)
p8c -target llvm32 -triple armv7-unknown-linux-gnueabihf program.p8
p8c -target llvm32 -triple config/mine.properties program.p8     # a file of your own
```

| Profile | Platform |
|---|---|
| `wasm32-wasip1` | WebAssembly with WASI, run by wasmtime; the default |
| `armv7-unknown-linux-gnueabihf` | 32-bit ARM Linux |
| `riscv32-unknown-linux-gnu` | 32-bit RISC-V Linux |

The keys p8p8 reads:

| Key | Meaning |
|---|---|
| `triple`, `datalayout` | what the LLVM IR says it is for |
| `c_long_size` | has to be 4 |
| `dirent_name_offset`, `readdir_symbol` | where `readdir()` has a file's name, and its C name |
| `clang_args` | arguments for clang; `${VAR:-default}` is the shell's |
| `link_args` | arguments after the files (`-lm`) |
| `getkey_source` | the console runtime to build along when the program reads keys or asks for the terminal's size |
| `output_extension` | of the program file |
| `run_command` | what `-run` runs, with `{file}` for the program; without it the program itself |
| `strict_indirect_signatures` | calls through a pointer name the exact type (WebAssembly) |
| `c_main_symbol` | the name the C library calls `main` by |

A profile with any other key is refused, so that nothing it asks for is
left out silently: the bare-metal, Z80 and 6809 profiles of the LLVM branch
are not usable yet.  `-Xcompile <argument>` gives clang one more argument
(a sysroot), and can be repeated.  clang is `clang` in the `PATH`, or `P8P8_CLANG`; for
WebAssembly it is Homebrew's (`P8P8_WASM_CLANG`), because Apple's clang has
none.  Building for another machine than the one p8c runs on needs that
platform's sysroot in `clang_args`; `-llvm` writes the LLVM IR to build
there instead.

llvm64 and llvm16 do not read profiles yet: `-triple` takes one of the names
built into p8p8 for them.
