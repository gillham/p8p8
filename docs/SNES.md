# Building for the SNES and testing in MAME

What a program built with `p8c -target snes` is, what the library has so
far, and how p8p8's tests run such programs without a window.

**This target is a beginning.**  Text on a layer of its own, two layers
of tiles with a draw queue, sprites, palettes, simple sound, the
controllers, the clock and the RAM beyond the first 8 KB are there; the
library's routines may still change.  A program has 32 KB, or eight banks of that with overlays.

For writing a game, the library's `docs/snes_sdk.md` (`lib/docs/snes_sdk.md`
here) is the reference: every routine, with examples.  This file is about
what is underneath.

Tried with MAME 0.289's `snes` machine.

## Building

```
p8c -target snes prog.p8              # writes prog.sfc
p8c -target snes -out build prog.p8   # into a directory
p8c -target snes -asm prog.p8         # only the assembly, prog.asm
```

It needs `64tass` in the PATH.  `prog.sfc` is the ROM as it is, 32768
bytes: a "LoROM" cartridge without a header in front, a ROM and nothing
else (with 2 KB of RAM that a battery keeps where the program imports
`snessave`).  The header inside the ROM (`$ffc0`) says so; p8c fills in its
checksum after the assembler has run (the target's `snes_checksum_at`).
The header's title is "P8P8 PROGRAM", or what a block of the program named
`snesheader` says with `title = "..."` in an `%asm` (21 characters at
most; `lib/docs/snes_sdk.md` has the example).
A program with overlays is 262144 bytes: eight banks.

## What the program is

- **65816 code in native mode.**  The code generator's 65816 mode (see
  `DESIGN.md`): 6502 code with 8-bit registers, and arithmetic on words
  with the 16-bit accumulator.  The program is in native mode from the
  reset on.  The stack is page 1 and the direct page is the zero page, as
  6502 code expects.
- **In the fast copy of the ROM.**  The cartridge is in the machine's
  memory twice: from bank `$00` on, where the processor reads it at the
  speed of the first cartridges, and from bank `$80` on, where it reads a
  third faster after `$420d` is set.  The reset's code jumps there at once,
  and the program bank and the data bank are `$80` from then on (the same
  RAM and registers are in both).  The header says "fast ROM".  A loop of
  a game's kind (objects in byte arrays that are moved, looked up and
  counted) takes 152 frames so, 184 in the slow copy, and 288 on the NES.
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
  library has `$7e2000-$7e3fff` (the text screen, the sprites' list, the
  draw queue, the copies of the two layers' maps) and the last two bytes
  (`$7ffffe`, `$7fffff`: the tests' runner watches them).  **Not** the
  addresses below `$7e0000` that the far tests of other machines use:
  bank 4's `$0400` is the first 8 KB of RAM once more.
- No floats, no keyboard, no files.

## The screen

The library sets the picture chip to mode 1: layers 1 and 2 with 16 colours
a tile, which are the program's, and layer 3 with 4, which is the text,
in front of the others.  The chip's 32768 words of memory are emptied at
the start and laid out so:

| Words | Name | What |
|---|---|---|
| `$0000-$3fff` | `snes.VRAM_TILES` | the tiles of layers 1 and 2: 1024 of 16 words |
| `$4000-$5fff` | `snes.VRAM_SPRITES` | the sprites' tiles: 512 |
| `$6000-$63ff` | `snes.VRAM_MAP1` | layer 1's map, 32 by 32 words |
| `$6400-$67ff` | `snes.VRAM_MAP2` | layer 2's map |
| `$6800-$6fff` | | free |
| `$7000-$77ff` | `snes.VRAM_FONT` | the font: 256 tiles of 8 words |
| `$7800-$7bff` | `snes.VRAM_TEXT` | the text's map |

The registers that say so are named in the `snes` block, for a program
that wants another layout.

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

## Tiles and the draw queue

While the picture is shown, the chip's memory can only be written in the
vertical blank.  The `snes.queue_` routines note what is to be written in
a queue of 32 entries (in RAM at `$7e2c00`), and the routine of the
vertical blank sends each by DMA: `queue_tiles` (words from the program
to a row of a map, or tiles to the tiles' memory), `queue_tiles_down` (to
a column), `queue_fill` and `queue_fill_down` (one word many times),
`queue_tile` (one word), `queue_palette` (colours).  A blank has the time
for some 6000 bytes; the sprites' list takes 544 in every blank and the
text screen 2048 when it changed, so the queue sends at most 2400
(`snes.QUEUE_BYTES`).  When the entries or the bytes are used up, a
`queue_` routine waits for the next blank before it goes on, so a program
can queue more than one blank's worth and it arrives in parts.  The data
an entry points to is read in the blank, not at the call:
`snes.await_draw_queue()` waits until all is sent.

Data that goes to the chip as words (a row of a map, colours) must be an
array whose words are whole: `uword[] @nosplit`.  Prog8 keeps a word
array as two byte arrays otherwise.

**A map kept in RAM** is the other way to draw, for a game that changes
many cells in a frame (the draw queue has 32 entries): `snes.cell(layer,
column, row, word)` writes into a copy of the layer's map in RAM
(`snes.MAP1_COPY`, `MAP2_COPY`: 2 KB each), at any time and at the cost of
a few instructions, `snes.cell_get` reads it back, `snes.map_clear` fills
it.  The vertical blank sends a copy that changed to the chip as a whole.
A blank has the time for two such blocks, the text screen being the third
of them, and for one when the draw queue holds 512 bytes or more; they
take turns, so with all three changing in every frame each arrives two
frames out of three.  A layer is written one way or the other: its copy
overwrites what the queue put into its map.  `snes.map_hold(layer)` keeps a
copy from being sent while a picture is made over several frames, and
`snes.map_changed(layer)` sends it (also what a program calls that wrote
into a copy itself).

`snes.vram_copy`, `vram_fill`, `vram_read` and `snes.palette` write and
read at once, for when nothing is shown (`snes.screen_off()`).
`snes.source_bank` is the bank that the data of a copy is in (0: the
program and the variables).

`snes.scroll1_x`, `scroll1_y`, `scroll2_x` and `scroll2_y` say where the
two layers' pictures begin in their maps; the blank's routine gives them
to the chip in every frame.  `snes.layers()` chooses what is shown.

The colours: 0 to 127 are the layers', in eight palettes of 16
(`snes.TILE_PALETTE * n` in a map's word), and 128 to 255 the sprites'.
The text's eight colours are colours 1, 5, 9 ... 29, inside the layers'
palettes 0 and 1: a program that keeps the text uses palettes 2 to 7.

## Sprites

128 sprites, kept as a list in RAM (`snes.OAM`, 544 bytes at `$7e2800`)
that goes to the chip in every vertical blank.  `snes.sprite_tile(n, tile,
attributes)`, `snes.sprite_position(n, x, y)` (x is a word: -255 to -1
for a sprite that comes in from the left), `snes.sprite_large(n, true)`
for 16 by 16 pixels instead of 8 by 8, `snes.sprite_hide(n)` and
`snes.hide_sprites()`.

## More than 32 KB: overlays

A block with `%overlay 1` to `%overlay 7` has its code in that bank of the
cartridge ([OVERLAYS.md](OVERLAYS.md) is the guide).  All banks are in the
processor's memory at once, so nothing is switched: a call into another
bank is a long jump, written by the assembler where it is needed.  The
program is then a file of 256 KB.  What is in an overlay is code only; its
strings, arrays and variables are where all the others are, and can be
handed to anything.  The main bank still holds the main program, the
library and all data with values.

The routine that `snes.on_vblank` names has to be in the main program (the
vertical blank's routine is, and calls it with a `jsr`).

**Data in another bank** is a label in such a block with the bytes behind
it, in assembly or from a file:

```prog8
pictures {
    %overlay 3
    %option force_output
    tiles:
    %asmbinary "tiles.bin"
}
```

`&pictures.tiles` is its address inside its bank.  The picture chip takes
it from there by DMA when `snes.source_bank` says which bank
(`snes.source_bank = 3`, then `snes.vram_copy`, `snes.palette` or a `queue_`
routine, then 0 again); `mklong2(3, &pictures.tiles)` is its far address for `@()`,
`peek` and `farmem.copy`.  It cannot be read as a Prog8 array.
`tests/snes/bankdata.p8` does all three.

## A routine of the program's in the vertical blank

`snes.on_vblank(&routine)` has the blank's routine call one of the
program's in every blank, after the sprites' list has gone to the chip
and before the draw queue, the scroll positions and the text;
`snes.on_vblank(0)` ends that.  It is for a program that sends something
of its own in every blank, wherever its frame's work is at that moment.
The routine may write to the chip's memory and use DMA; it returns with
8-bit registers, and leaves the zero page's scratch cells and
`cx16.r0`-`r15` as they are (assembly with A, X, Y and its own
variables).  What it sends counts against the blank's 6000 bytes or so,
of which the library uses up to 5000.

## Saved games

A program that imports `snessave` is a cartridge with 2 KB of RAM at
`$700000` that is kept when the machine is off (an emulator keeps it in a
file beside the ROM): `snessave.ram` is its first 256 bytes as an array,
`snessave.ADDRESS` its address for the rest.  The module sets the header's
cartridge type and RAM size (its block takes the place of a weak block of
that name in the startup code, with `p8_snes_cart_type` and
`p8_snes_ram_size`); without it the header says "ROM only".
Nothing clears it, not the first start either, so a program keeps a mark
and a checksum with what it saves.

## Sound

The sound chip is a processor of its own (an SPC700 with 64 KB and a DSP
of eight voices that play samples) which runs nothing until it is sent a
program.  64tass has no SPC700, so the library carries one as a file:
`apu.bin`, 93 bytes, made by the library's `tools/snesapu.py`, where the
driver's 29 bytes are written out as numbers.  `snes.sound_start`, which
the library calls at the start, sends it with the loader that is in the
chip's ROM, and it has:

- four waves of 16 steps, looped: square, a pulse of a quarter, triangle,
  sawtooth;
- the driver, a loop: when port 0 (`$2140`) changes, the value of port 2
  goes to the DSP register whose number is in port 1, and port 0 is
  answered.  `snes.dsp(register, value)` is the other end.

All eight voices are started then, with the square wave and volume 0, and
play for ever: `snes.tone(voice, pitch, volume)` only sets a voice's
volume and pitch, so nothing clicks.  The pitch is 2.048 times the
frequency in Hz (the DSP plays 32000 steps a second at pitch `$1000`, and
a wave is 16).  `snes.wave(voice, n)` chooses a voice's wave,
`snes.noise(voice, rate, volume)` gives it the DSP's noise, and
`snes.sound_off()` silences all.  When the chip does not answer at the
start, `snes.sound_ready` stays 0 and the routines do nothing.

`make snessound` builds `tests/snes/sound.p8`, has MAME record what it
plays, and compares what `tests/snessound.py` hears in the recording
(a tone of 440 Hz, one of 880 Hz, noise, silence).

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

- **Music.**  There is no player: a program plays notes by calling
  `snes.tone` from its frame loop.  Samples of a program's own, the
  chip's envelopes and its echo have no routines (`snes.dsp` writes any
  register).
- **Prog8 arrays and strings in the other banks.**  Those all have to fit
  the main bank, with the main program and the library; what another bank
  can hold is code and bytes in assembly (below).
- Maps of more than 32 by 32, sprites of other sizes than 8 and 16 (the
  registers are there for a program to set), the chip's windows, colour
  arithmetic and its mode 7; a 50 Hz machine's header.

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
compares what they print (66 the same; the programs that write to data
with values differ or are refused, as on the NES: `tests/snes/romdata.txt`),
and then runs the machine's own (`tests/snes/*.p8`: the screen, the
controllers, far memory, and tiles and sprites, which reads the chip's
memory back) against the output kept beside them.
