# Working on the compiler

The tests and the layout of the repository.  Nothing here is needed to
compile programs with p8c, and this page is not installed with it.

## Tests

`make test` and `make bootstrap` need only this repository and its library,
and are what CI runs.  The suites that compare with the reference compiler
need `prog8c-llvm` (from its commit 486bd411 on: two programs of
`tests/conformance` fail on the 6502 with an older one), and the emulator
suites need 64tass, x16emu and VICE as well.

| Target | What it checks |
|---|---|
| `make test` | unit tests and the dumps of the sample files in `tests/` |
| `make bootstrap` | p8p8 compiled by itself compiles itself to identical output |
| `make seedcheck` | the compiler built from the seed and the one built by `prog8c-llvm` write identical output |
| `make conformance` | the programs of `tests/conformance`, one for each area of the language, built by both compilers: same output in the VM and natively |
| `make vmcmp` | test programs run in the reference compiler's VM from p8p8's IR and from the reference compiler's: same output |
| `make nativecmp` | the same for native executables |
| `make wasihost` | p8c built as WebAssembly (llvm32) and run with wasmtime writes what the native p8c writes: its own source, and the 6502 assembly of the test programs |
| `make buildall` | every C64 and X16 example builds |
| `make emucmp`, `make emucmp64` | programs built by both compilers print the same in x16emu and in VICE |
| `make emucmp816`, `make emucmp64816` | the same with p8p8's 65816 code, in `x16emu -c816` and VICE's `xscpu64` |
| `make emucmp65` | programs for the MEGA65 print the same as 6502 code and as 45GS02 code, in xmega65 |
| `make m65lib` | the MEGA65's own library modules (`tests/m65lib/`): interrupts, `textio` in each of the KERNAL's screens, the frame, DMA jobs, tiles and scrolling, colours, sprites, input, the picture of pixels with its text and clipping, the song player, the game loop's wait, files, collisions, fades, saved data, which machine |
| `make hostsdk` | the host library (the library's `targets/host`: a window with a text screen, pads): programs draw without a display and the pictures they save are compared; needs SDL2.  On Windows: `tests\hostsdk-windows.cmd`, with `SDL2_DIR` set |
| `make m65assets` | `p8m65assets` (python3): pictures and a sound converted for the MEGA65, and what it refuses |
| `make farcheck` | memory beyond 64 KB on the X16's 65816, the SuperCPU and the MEGA65: the addressing modes by hand, the compiler's code and the library's |
| `make c64libcheck` | what p8p8's library changed in upstream's modules for the C64 and the C128 (`tests/c64lib/`), in VICE |
| `make keycheck` | the keyboard scanner (`keyboard`): the events it makes of scans that the test makes up (modifiers, several keys, a ghost, a joystick, repeat), on the host and on a C64 in VICE; the C64's own keyboard turned on and off |
| `make reucheck` | the REU's driver (`reu`): the size found for every REU of VICE's from 128 KB to 16 MB and for none, that finding it changes nothing, and the copies; C64 and C128.  Then the regions by name (`xmem`), programs with overlays and regions together, and `tools/reucat.py` on the REU image that VICE writes |
| `make overlaycheck` | programs with overlays (`%overlay n`), with their loader, in x16emu |
| `make z80cmp`, `make z80ref` | programs built for CP/M print in tnylpo what they print on the host, and what `prog8c-llvm`'s CP/M build prints |
| `make ataricmp` | the Atari target: the programs built for it by the reference compiler and by `p8c`, both run in atari800 without a window, the text screens they leave compared; the text screen's routines; and the file routines on the emulator's `H:` device |
| `make a2dos A2DOS33=image` | the Apple II's file routines, run in bobbin from a copy of a disk image that starts DOS 3.3 (Apple's: it does not come with p8p8) |
| `make a2prodos A2PRODOS=image` | the `prodos` target's file routines, run in bobbin with ProDOS started from a copy of the image |
| `make a2cmp` | the Apple II target: the programs built for it by the reference compiler and by `p8c`, both run in bobbin, what they print compared; and the text screen's routines |
| `make trs80cmp`, `make trs80cmp3`, `make trs80cmp4` | the same programs on a TRS-80 Model I, III and 4 in trs80gp (`TRS80GP` names the emulator), against the host |
| `make zxcmp`, `make zxscreen` | the same programs on a ZX Spectrum in MAME (without a window; `ZX_ROMS` names the directory in which MAME finds `spectrum/spectrum.rom`, which does not come with p8p8), loaded from their tape files with `LOAD ""`, against the host; and the screen, colours, pixels and clock of the target |
| `make m4overlay` | programs with overlays on a TRS-80 Model 4 with 128 KB, run from a disk in trs80gp with their overlay files, and what they say without the banks or the files |
| `make zx128cmp`, `make zxoverlay` | the same programs built for `zxspectrum128` on MAME's +2 (`specpls2`, whose ROMs `ZX_ROMS` must have too), and programs with overlays in its RAM banks |
| `make z80sys`, `make trs80sys`, `make trs80dos`, `make trs80screen` | on the Z80 machines: the command line and files, the DOS still working after a program has ended, and the screen routines |
| `make doscmp`, `make dosexecmp` | programs built for MS-DOS as `.COM` and as `.EXE` files print in DOSBox-X (an emulated 8086, without a window) what they print on the host |
| `make dossoftcmp`, `make dosnofpucmp` | the same with the float routines that use no 8087, and the programs with floats on a machine without one |
| `make rpassets` | `p8rpassets` (pictures and a sound for the Picocomputer 6502) against what it must say and write |
| `make rp6502cmp` | programs built for the Picocomputer 6502 print in `rp6502-emu --headless`, and end with the exit code, what they do on the host (`RP6502_EMU` names the emulator) |
| `make f256flathw` | the `f256flat` target (the F256K2 and Jr2 with flat memory) on a real machine over its debug port, since no emulator has it: `tests/f256flat` and the far memory tests, what each leaves on the screen against its expected file; `p8f256run`'s settings apply |
| `make f256flatcmp` | the test programs built for `f256flat` print on a real machine what they print on the host (half an hour; the screen is what is compared, see `tests/f256flatcmp.sh`).  `localzero.p8` and the last number of `variables.p8`'s sixth line differ on a real machine for every F256 target: each prints a `@dirty` variable, which is whatever the RAM held |
| `make f256cmp` | programs built for the Foenix F256 print in MAME's F256K what they print on the host, and `tests/f256` tries the library on the MicroKernel (keys, clock, events, files on the SD card); `F256_MAME`, `F256_ROMS` and `F256_SDCARD` name the emulator, its ROMs and a card image (`tests/f256run.sh`); with `F256_KERNEL=2026`, for a ROM set that has a MicroKernel of 2026, `tests/f256new` too (the current directory, the kinds of directory entries) |
| `make plus4ramcmp` | the same for `-target plus4ram` (the ROMs switched out), with `tests/plus4/ramhigh.p8`, whose library is above `$8000`: interrupts, the raster interrupt, the keyboard scanner's tables |
| `make plus4cmp` | programs built for the Plus/4 leave the text screen in `xplus4` that they leave on the C64 in `x64sc`; one that is not built for the Plus/4 (floats) is counted |
| `make m6809cmp`, `make cococmp` | programs built for a bare 6809 print in usim09batch, and built for the Color Computer print in XRoar (without a window; `COCO_MACHINE=coco3` for its Color Computer 3), what they print on the host |
| `make coco3cmp`, `make coco3screen` | the `coco3` target on XRoar's Color Computer 3: the test programs on its 32 and its 80 column screen, and what a program leaves in the 80 column screen's memory |
| `make cocoramcmp` | the same programs for `coco2ram`: the program with the ROMs switched out |
| `make coco3ramcmp` | the same programs for `coco3ram`, on the 80 column screen |
| `make dragoncmp` | the same programs for the `dragon32` target on XRoar's Dragon 32 and Dragon 64 |
| `make cocosys` | files on the Color Computer, in XRoar with a disk image that toolshed's `decb` makes and reads back |
| `make cbench` | speed: six benchmarks of C-Bench-64 for the C64, built by p8c, by the reference compiler and (with `OSCAR64` and `CBENCH_SRC` set) by the C compiler Oscar64, timed to the cycle in VICE; it prints a table |
| `make c64zp` | a C64 program with floating point keeps its zero page variables (`tests/programs/floatzp.p8` in VICE) |
| `make zpcheck` | the zero page lists of the Commodore targets (C64, C128, VIC-20, Plus/4, PET): each list is filled and compared after five seconds in VICE, for every `%zeropage` mode, and the interrupt handler in the ROM is followed for what it uses |
| `make zpkeep` | the target's `zp_restore` locations (JiffyDOS's): a `basicsafe` program that has its variables there is run in x64sc and xvic with known bytes in them, which must be there again when BASIC is back, after the program's end and after `sys.exit()` |
| `make unstable` | 64tass's "can't calculate stable value": with a stand-in assembler that says it once for a branch, p8c must write that branch out long and build the program |
| `make fmtcheck` | `p8fmt` against its samples (`tests/p8fmt`) and on every Prog8 source here: `p8c` must parse what it writes to the same tree as the original |
| `make depcheck` | `-depfile`: a program built by a Makefile that includes the rule, and what make does after each kind of file was touched |
| `make analyzecheck` | `p8analyze` on `tests/analyze/shop.p8`, built for the C64 and the X16: the calls that cross, the overlay that waits, the ways in and out against the map's, the strings that are handed on, `--free`, `--cold` and `--hot` |
| `make mapcheck` | the maps of `-map` for every CPU: `p8size --check` says of each whether its entries fill the program to the byte.  Programs with overlays (C64, X16, MEGA65, GameTank): every overlay's entries fill it.  Programs that do not fit (too long for a VIC-20, an overlay too large for the C64's window): the build fails and the map is there |
| `make z80bench` | the time and size of a benchmark for CP/M, against `prog8c-llvm`'s build |
| `make irroundtrip` | a program built from the IR file that `p8c -ir` wrote is the same bytes as from its source |
| `tools/benchmega65.sh` | loops of long, word and byte arithmetic on the MEGA65 as 6502 code and as 45GS02 code |
| `make qemucmpir` | the same programs built from p8p8's IR by `prog8c-llvm`'s 68000 back end (`-codegen upstream`) |
| `make qemucmp`, `make amigacmp`, `make amigacmp500` | programs built for qemu68k, the Amiga 1200 and the Amiga 500 by both compilers print the same in QEMU and in vamos |
| `make stfloat`, `make amigafloat500` | the 68000 machines' float routines: some 17000 operations with random operands against Python's arithmetic, bit for bit, in Hatari; and the programs with floats built for the Amiga 500 print in vamos what they print on the host, to six digits |
| `make stcmp`, `make stscreen`, `make stargs` | the Atari ST: programs built for `atarist` print in Hatari what they print on the host (`ST_TOS` names a TOS image, without it Hatari's EmuTOS runs; a program that Hatari's 68000 stops for a word at an odd address is counted apart), and the text screen in the three resolutions, read back from the screen's memory; `diskio` (a test of its own among the programs) and the command line |
| `make genesiscmp`, `make genesissound` | the Sega Genesis: programs built for `genesis` print in MAME what they print on the host (no ROM file needed), and the sound test's tones are in MAME's recording |
| `make maccmp` | the Macintosh Plus: programs built for `macplus` print in MAME what they print on the host (`MAC_ROMS` names MAME's ROM directory, `MAC_SYSTEM` a system disk of 800 KB; `tests/macrun.sh` says how it is done) |
| `tools/bench68k.sh` | how long small benchmarks take on an Amiga 500 in Copperline, from both compilers |
| `tools/bench65.sh` | the same benchmarks on a Commander X16 (`x16emu -c816`), from the reference compiler and from p8p8 for the 65C02 and the 65816 |
| `tools/benchx16.sh` | upstream's benchmark program (ten workloads) on a Commander X16, built by the reference compiler and by p8p8 for the 65C02 and the 65816 |
| `tools/kttests.py` | the Prog8 programs inside upstream's Kotlin unit tests (`PROG8_SRC` names the checkout), compiled by the reference compiler and by p8p8: where one accepts what the other rejects |
| `tools/benchp8vi.sh` | the same for one command of a real program, the editor [p8vi](https://github.com/retrodores/p8vi), which it clones; needs a Kickstart 1.3 ROM (`COPPERCMP_ROM`) |
| `make coppercmp`, `make amigacmpfloat` | upstream's Amiga examples show the same screen from both compilers in the Copperline emulator; the float program prints the same on an Amiga 1200 with an FPU |
| `make gfxcmp` | programs built by both compilers draw the same in x16emu |
| `make programs`, `make roundtrip`, `make corpus` | the front end over the whole reference material |
| `make upstreamcheck` | not a test: what changed in Prog8 since the commit p8p8 follows, sorted by what it means here ([docs/UPSTREAM.md](UPSTREAM.md)) |

Set `EMUCMP_CODEGEN=own`, `GFXCMP_CODEGEN=own` or `BUILDALL_CODEGEN=own` to
run those suites with p8p8's own 6502 code generator.

## Layout

| Path | What is there |
|---|---|
| `src/` | the compiler |
| `lib/` | the library programs are built with (a submodule) |
| `seed/` | the compiler's own earlier output, which it is built from |
| `runtime/` | support code that some programs are built with |
| `tests/` | test programs, scripts and expected output |
| `docs/` | the differences from `prog8c`, the guide to overlays, the design, a tour of the internals, the description of target files and the library, and this page.  `make install` installs the ones for writing programs (`USERDOCS` in the Makefile) |
| `tools/` | helper scripts for the tests |
