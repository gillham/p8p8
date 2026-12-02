# Building for the Sega Genesis / Mega Drive and testing in MAME

What a program built with `p8c -target genesis` is, what the library has so
far, and how p8p8's tests run such programs without a window.

**This target is a beginning.**  Text, two layers of tiles, sprites,
palettes, the controllers, the clock, simple sound from both sound chips
and saved games are there; the library's routines may still change.

For writing a game, the library's `docs/genesis_sdk.md`
(`lib/docs/genesis_sdk.md` here) is the reference: every routine, with
examples.  This file is about what is underneath.

Tried with MAME 0.289's `genesis` machine, which needs no ROM file.

## Building

```
p8c -target genesis prog.p8              # writes prog.gen
p8c -target genesis -out build prog.p8   # into a directory
p8c -target genesis -asm prog.p8         # only the assembly, prog.asm
```

It needs `vasmm68k_mot` and `vlink` in the PATH.  The code is the 68000
code generator's, as for the Atari ST and the Amiga 500.  vasm writes an
object file, vlink lays it out as the library's `targets/genesis/link.ld`
says and writes the cartridge's bytes, and p8c finishes the file: it is
filled up with `$ff` to a power of two (128 KB at least), and the header
gets the ROM's last address and its checksum.  `-run` gives the file to
what `P8P8_GENESISRUN` names (an emulator, or `tests/genesisrun.sh`).

## What the program is

- The ROM starts at address 0 with the 68000's vectors and, at `$100`, the
  header.  The code and everything in the assembly's code section follow.
- **Variables are in the machine's 64 KB of RAM** (`$ff0000`), those with
  values too: the linker puts their values into the ROM and the startup
  code copies them.  So an array or a string with values can be changed, as
  on a computer, and nothing about a program has to be different here.  (An
  array of constants costs RAM for that; data that is only read can be
  labelled bytes in an `%asm` block instead, which stay in the ROM.)
- The variables are in the RAM's upper half (`$ff8000`), where the 68000
  reaches them with an address of 16 bits, which is shorter and faster:
  28 KB, the last 4 KB being the stack's.  The lower half (`$ff0000` to
  `$ff7fff`) is then the program's to use by address.  A program with more
  than about 20 KB of variables is laid out from `$ff0000` instead
  (`link_far.ld`: 60 KB) and uses long addresses; the compiler decides.
- The last two bytes
  of the RAM are the library's: every printed character is also written to
  `$ffffff` and the program's exit code to `$fffffe`, which is how a test
  reads a program's output.
- The startup code (`p8_sys_startup.init_system` in the target's
  `prog8_lib.p8`) answers the machine's TMSS check, stops the Z80 and keeps
  its bus (so the 68000 has the FM chip), silences the sound generator,
  clears the RAM, copies the variables' values, sets up the picture chip
  (320 by 224, layers of 64 by 32 cells), loads the font and four text
  colours, and switches the vertical blank's interrupt on.  The program
  runs in supervisor mode.
- The vertical blank counts frames (`genesis.frames`), reads both
  controllers, sends the list of sprites when it has changed and calls the
  program's routine (`genesis.on_vblank`).
- **An exception ends the program**: the background turns red and the exit
  code is 253 for a word or a long at an odd address (the 68000 does not
  allow it; a struct's fields are packed, and keeping them even is the
  program's business), 252 for memory that is not there, 255 for the others.
- Floats are p8p8's own routines (`-floats soft` is what there is): the
  machine has no FPU.
- When the program ends the machine stands still with what is on the screen.

## The picture chip

Its memory can be written at any time, not only in the vertical blank, so
the library has no draw queue here: a routine writes when it is called.
The chip takes an address and then data, and nothing else may write to it
in between; while `genesis.vdp_busy` is not 0 the vertical blank leaves the
chip alone (the sprites and the program's routine wait a frame).  The
library's routines count it up and down, and a program that uses the
chip's ports itself does the same.

| What | Where in the chip's memory |
|---|---|
| tiles 0 to 1279, the program's | `$0000` |
| tiles 1280 to 1535: the font, and the font reversed | `$a000` |
| layer A's map (the text is here) | `$c000` |
| the list of sprites | `$d800` |
| the horizontal scroll positions | `$dc00` |
| layer B's map | `$e000` |

The text is cells of layer A with the "in front" bit, so it is before the
sprites and layer B.  Its four colours are the last colour of each of the
four palettes.  At the last line the text scrolls by moving layer A up a
row (the map goes round after 32 rows) and emptying the row that comes
into view; a program that scrolls layer A itself moves the text with it.

## The header's name and saved games

The vectors and the header are a macro of the library's
(`p8_genesis_header`) that the code generator calls at the end of the
program's assembly, so that it sees what the program defined before:

- a macro `p8_genesis_title` that writes the game's name with `dc.b` (48
  characters at most) replaces "P8P8 PROGRAM" in the header's two names;
- the symbol `p8_genesis_save`, which the module `genesissave` defines,
  makes the header say that the cartridge has 8 KB of RAM with a battery
  at the odd addresses from `$200001` (the usual kind).  `genesissave.read`
  and `genesissave.write` reach it.

## Sound

`genesis.tone` and `genesis.noise` use the sound generator (three square
waves and noise).  `genesis.fm_tone` plays one of the FM chip's six voices
with a plain instrument that the library sets up at the first call;
`genesis.fm` writes any register of the chip.  The Z80 is not used.

## Speed

A 68000 instruction takes 8 to 20 of the processor's cycles, so code that
works on bytes in arrays is not faster here than on the SNES.  A loop over
game objects in byte arrays (the benchmark of `docs/SNES.md`) takes 150
frames here, 288 on the NES and 152 on the SNES.  A game's stand-in with
its busiest routines in 68000 assembly, as its 6502 versions have them in
6502 assembly, needs about as much of a frame as on the SNES; with those
routines in Prog8 about half as much again.  What helps: assembly for the
few routines that scan the object tables, `uword` and `long` arithmetic
where the 6502 machines would avoid it (it costs nothing extra here), and
a cell routine of the program's own when every cell goes to the same
layer.

## What is missing

- A program for the Z80, a music player, samples.
- More than the plain cartridge: no mapper, so 4 MB of ROM at most (which
  no program is likely to reach).
- The window layer, the per-line scroll modes, shadow and highlight, the
  320 by 448 mode; a PAL header.
- A controller of six buttons is read, but not tried in the tests.
- A run on the machine itself.  (BlastEm, which is strict where MAME is
  not, runs the programs; see below.)

## What an emulator does not show

MAME runs the tests, and it forgives what the machine does not.  The one
that has bitten: the 68000's `clr` reads its operand before it writes it,
and the picture chip never answers a read of its data port while it is set
up for writing, so `clr.w $c00000` stops a real machine, an FPGA one and
BlastEm, and nothing else.  The library's start cleared the chip's memory
that way in 0.9.0.  Now:

- the library writes zeros to the chip from a register;
- the code generator uses `clr` only on the program's own variables: a zero
  that goes to an address or through a pointer is `move #0,` (as fast on a
  68000, two bytes longer), on every 68000 machine;
- `make genesisports` builds programs that write zeros to the chips in
  every way the language has and looks for a `clr` with a chip's address in
  the ROMs.  A `clr` through an address register it cannot judge.

BlastEm (`blastem -d prog.gen`, then `c`) is the emulator to try a program
in before it goes to a machine: it reports such a read instead of going on.

The start clears all of the RAM now (but its last four bytes, where a
program's exit code goes), not only the part the variables are in: an FPGA
machine starts with whatever was in its memory.

## Running unattended

```
tests/genesisrun.sh prog.gen
```

runs the cartridge in MAME without a window and prints what the program
printed; its exit status is the program's exit code (124 when the time is
up).  `GENESIS_PAD` holds buttons of the first controller from given
frames on (`"30:a,40:b+left,50:"`), `GENESIS_SCREEN` names a file for a
picture of the screen at the end, `GENESIS_TIME` is the limit in seconds.

`make genesiscmp` builds the test programs for the host and for the
Genesis and compares what they print, with the script that does it for the
Atari ST and the Macintosh (`tests/stcmp.sh`): 64 the same, 9 that a
68000 stops for an odd address.  The machine's own programs are in
`tests/genesis` with what they must print.  `make genesissound` has MAME
record `tests/genesis/sound.p8` and checks the tones in the recording.
