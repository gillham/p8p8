# Building for the SNES and testing in MAME

What a program built with `p8c -target snes` is, what the library has so
far, and how p8p8's tests run such programs without a window.

**This target is a beginning.**  Text on a layer of its own, the
controllers, the clock and the RAM beyond the first 8 KB are there.  There
are no routines yet for the other layers, the sprites or the palettes
(their registers are named, and a program can write to them), no sound at
all, and a program has 32 KB.

Tried with MAME 0.289's `snes` machine.

## Building

```
p8c -target snes prog.p8              # writes prog.sfc
p8c -target snes -out build prog.p8   # into a directory
p8c -target snes -asm prog.p8         # only the assembly, prog.asm
```

It needs `64tass` in the PATH.  `prog.sfc` is the ROM as it is, 32768
bytes: a "LoROM" cartridge without a header in front, with nothing but the
ROM in it.  The header inside the ROM (`$ffc0`) says so; its checksum is
not computed, which neither an emulator nor the machine minds.

## What the program is

- **65816 code in native mode.**  The code generator's 65816 mode (see
  `DESIGN.md`): 6502 code with 8-bit registers, and arithmetic on words
  with the 16-bit accumulator.  The program is in native mode from the
  reset on.  The stack is page 1 and the direct page is the zero page, as
  6502 code expects, and the data bank is 0.
- **ROM from `$8000`.**  The program cannot change itself, and neither an
  array, a string nor a struct that has values in the source: those are in
  the ROM.  What a program wants to change, it declares without values
  (`ubyte[10] table`) and fills when it runs.  A plain variable with a
  value (`ubyte lives = 3`) is in RAM and gets its value when the program
  starts.  Every program for this machine is built as with
  `%option romable`: the build stops, with the instruction, where the
  program writes to such data by its name or changes its own code.
- **The variables are in `$0300-$1fff`**: 7424 bytes.  The zero page is
  the program's (`$22-$f5` for its variables), `$0200-$02ff` is the
  library's.
- **The rest of the 128 KB is far memory.**  A `long` is an address of 24
  bits on this target (p8p8's far memory, see `DIFFERENCES.md`), so
  `&ubyte[2000] map = $7e3000`, `@(address)`, `peek` and `poke` reach all
  of it, and `farmem.copy` and `farmem.fill` move blocks there.  RAM is
  `$7e0000-$7fffff`; its first 8 KB are the variables' memory again, the
  library has `$7e2000-$7e27ff` (the text screen) and the last two bytes
  (`$7ffffe`, `$7fffff`: the tests' runner watches them).  **Not** the
  addresses below `$7e0000` that the far tests of other machines use:
  bank 4's `$0400` is the first 8 KB of RAM once more.
- No floats, no keyboard, no files.

## The screen

The library sets the picture chip to mode 1: layers 1 and 2 with 16 colours
a tile, which are the program's, and layer 3 with 4, which is the text,
in front of the others.  Of the chip's memory the library uses the last
4096 words (`snes.VRAM_FONT` at `$7000`: the font, `snes.VRAM_TEXT` at
`$7800`: the text's map); the 28672 words before them are free.

`textio` prints in the OSCII font (the C64's lowercase set with the rest of
ASCII, as on the NES): 28 columns and 26 rows, two tiles in from the left
and the right of the picture and one from the top and the bottom, since a
television of the time does not show the edges.  The screen is kept in RAM
(`snes.TEXT_SHADOW`, 32 rows of 32 cells of two bytes) and the routine of
the vertical blank sends all of it to the chip, by DMA, in the blank after
a change.  So a program prints whenever it wants, as much as it wants,
and can read the screen back: `txt.getchr`, `txt.getclr`, with `txt.setchr`
and `txt.setclr`.  At the last row the text moves up in the copy.

`txt.color(n)` chooses one of eight colours for what is printed next: white,
red, green, blue, yellow, cyan, magenta, grey.  They are the second colour
of layer 3's eight palettes (colours 1, 5, 9 ... 29 of the chip's 256),
which a program can change.  `txt.rvs_on()` and `txt.rvs_off()` print
reversed (the font's tiles 128 to 255).

`snes.screen_off()` and `snes.screen_on()` blank the picture and show it
again; while it is blank a program may write to the chip's memory at any
time, otherwise only in the vertical blank.

## The controllers and the clock

The machine reads the controllers itself, once a frame.  `snes.pad(0)` and
`snes.pad(1)` give what is held as a word of the `snes.PAD_` bits (`PAD_B`,
`PAD_Y`, `PAD_SELECT`, `PAD_START`, `PAD_UP`, `PAD_DOWN`, `PAD_LEFT`,
`PAD_RIGHT`, `PAD_A`, `PAD_X`, `PAD_L`, `PAD_R`).  `snes.update_inputs()`,
called once a frame, fills `snes.player1_buttons` and
`snes.player2_buttons` and says in `snes.player1_new_buttons` and
`snes.player2_new_buttons` which buttons went down since the call before.

The clock is the count of vertical blanks (`cbm.RDTIM16()`,
`snes.frames_lo`, `frames_mid`, `frames_hi`); `sys.wait(n)` waits that
many, `sys.waitvsync()` one.

## Assembly in a program

`%asm` in a program for this machine starts with 8-bit registers and must
end with them.  The routine of the vertical blank saves the registers at
their full width, the data bank and the direct page, so assembly may
change the widths and use `mvn` and `mvp`.

## What is missing

- **Sound.**  The sound chip is a processor of its own (an SPC700) that
  needs a program before it makes a noise, and 64tass does not write code
  for it.  A driver would be a binary that the library carries.
- **More than 32 KB.**  The cartridge's other banks are not written yet:
  neither as far data nor as overlays (code in another bank is called with
  `jsl`, which the overlays' thunks do not do yet).
- Routines for the other layers, the sprites and the palettes; a save RAM
  in the cartridge; the header's checksum; a 50 Hz machine's header.

## Running unattended

```
SNES_ROMS=/path/to/roms tests/snesrun.sh prog.sfc
SNES_ROMS=/path/to/roms make snescmp
```

`tests/snesrun.sh` runs a program in MAME without a window and prints what
it printed.  `SNES_ROMS` names a directory that has MAME's ROM for its
`snes` machine in it (`snes/spc700.rom`, the 64 bytes of the sound chip's
boot program).  The library writes every character that is printed to the
last byte of RAM as well, and the exit code to the one before it when the
program has ended; the Lua script that MAME runs watches those two
addresses.  `SNES_PAD` holds buttons of the first controller from a frame
on (`30:a,40:b+left,50:`), `SNES_SCREEN` names a file for a picture of the
screen at the end, `SNES_TIME` is the limit in seconds of the machine's
time.  A run takes a little over a second.

`make snescmp` builds the test programs for the host and for the SNES and
compares what they print (46 the same; the programs that write to data
with values differ or are refused, as on the NES: `tests/snes/romdata.txt`),
and then runs the machine's own (`tests/snes/*.p8`: the screen, the
controllers, far memory) against the output kept beside them.
