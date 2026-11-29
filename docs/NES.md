# Building for the NES and testing in nes_py

What a program built with `p8c -target nes` is, what the machine does not
let a Prog8 program do, and how p8p8's tests run such programs without a
window.

For writing a game, the library's `docs/nes_sdk.md` (`lib/docs/nes_sdk.md`
here) is the reference: every routine, with examples.  This file is about
what is underneath.

**This target is a beginning.**  Text, a draw queue for the background, the
sprites, simple sound, the controllers and the clock are there; the
library's routines may still change.  A program has 32 KB: there is no
banking yet.

Tried with nes_py 9.0.1 and with FCEUmm.

## Building

```
p8c -target nes prog.p8              # writes prog.nes
p8c -target nes -out build prog.p8   # into a directory
p8c -target nes -asm prog.p8         # only the assembly, prog.asm
```

It needs `64tass` in the PATH.  `prog.nes` is an iNES file of 32784 bytes:
the 16 bytes of the header and 32 KB of program.  The cartridge it
describes has no mapper (NROM), CHR RAM instead of CHR ROM, and its name
tables mirrored vertically.

## What the program is

- **ROM from `$8000`.**  The program cannot change itself, and neither an
  array, a string nor a struct that has values in the source: those are in
  the ROM.  What a program wants to change, it declares without values
  (`ubyte[10] table`) and fills when it runs.  A plain variable with a
  value (`ubyte lives = 3`) is in RAM and gets its value when the program
  starts.  Every program for this machine is built as with
  `%option romable`: the build stops, with the instruction, where the
  program writes to such data by its name or changes its own code
  (`math.rnd()` does: the `_rom` routines are the ones for here).  A write
  through a pointer is not seen, and does nothing.
- **2 KB of RAM.**  The zero page is the program's (R0-R15 are at `$02`).  `$0100`-`$01ff` is the stack,
  `$0200`-`$02ff` the list of the sprites, `$0300`-`$033f` the library's,
  and `$0340`-`$07ff` (1216 bytes) is for the variables.  The assembler
  stops with "too many variables/data for BSS section" when they do not fit.
- **Text** (`textio`): 28 columns and 26 rows, white on black, in the
  OSCII font (the C64's lowercase set with the rest of ASCII).  The PPU's
  screen is 32 by 30 tiles, but a television of the time does not show its
  edges: the text keeps two tiles away from each.  `'\n'` starts a new
  line, the screen scrolls (by the PPU's scroll register: nothing is
  copied), `txt.cls()` empties it, `txt.plot(column, row)` places the
  cursor, `txt.setchr(column, row, character)` puts one character, and
  `txt.rvs_on()` and `txt.rvs_off()` switch reversed text.
- **Nothing is written to the PPU by the program itself.**  The PPU takes
  data only while it draws nothing, in the vertical blank.  What changes on
  the screen goes into the draw queue (below), which the library's routine
  of the vertical blank writes.  Printing waits for the next frame when
  the queue is full, so text appears at up to 960 characters a second.
- **No keyboard.**  `txt.input_chars` gives an empty line.
  `nes.update_inputs()`, called once a frame, reads both controllers:
  `nes.player1_buttons` and `nes.player2_buttons` are the buttons that are
  down, `nes.player1_new_buttons` and `nes.player2_new_buttons` the ones
  that went down since the call before.  They are tested with `nes.PAD_A`,
  `PAD_B`, `PAD_SELECT`, `PAD_START`, `PAD_UP`, `PAD_DOWN`, `PAD_LEFT` and
  `PAD_RIGHT`.  `nes.pad(0)` and `nes.pad(1)` read one controller now.
  The reading takes a Famicom's controllers at the expansion port too, and
  is repeated until two are the same (the sample channel can spoil one).
  `txt.waitkey()` waits for a button of the first controller.
- **The clock** is the count of vertical blanks (60 a second): `sys.wait`,
  `sys.waitvsync`, `cbm.RDTIM16()`.  `sys.entropy()` is made from it: call
  it after the player has pressed something.
- **No floats**, no files.
- **At the program's end** the screen stays as it is: a cartridge has
  nothing to return to.

## A larger cartridge: `-target nesmmc1`

```
p8c -target nesmmc1 prog.p8          # writes prog.nes, 262160 bytes
```

The same library and the same program, for a cartridge with the MMC1 chip
(256 KB of program in 16 banks of 16 KB, 8 KB of RAM, CHR RAM).  What is
different:

- **The variables are in the cartridge's RAM**, `$6000`-`$7eff`: 7936
  bytes instead of 1216.  The machine's own `$0340`-`$07ff` is free then
  (`-varshigh` puts the variables there instead).
- **The RAM's last page is for saved games**: `nes.save`, 256 bytes at
  `$7f00`.  The header says that the cartridge has a battery, so an
  emulator keeps the RAM in a file and a cartridge keeps it when the
  machine is off.  Nothing clears that page, not the first start either:
  a program checks what it finds there (a mark and a checksum).
- **The main program is the last bank**, at `$c000`-`$ffff`: 16 KB, where
  the other target has 32.  The library is part of it.
- **The other fifteen banks are overlays**: a block with `%overlay 1` to
  `%overlay 15` has its code, strings and arrays in that bank, which is at
  `$8000`-`$bfff` while its code runs.  Calls into an overlay, between
  overlays and back go through a few bytes in the main program that switch
  the bank; nothing in the program's text is different.
  [OVERLAYS.md](OVERLAYS.md) is the guide; what it says of the GameTank
  holds here, with other numbers.  `%option overlay_data` (a block's
  arrays and strings in its bank) and `%option overlay_safe` (a block of
  the main program that is called from a bank without a change of banks,
  because it touches no bank's data) work here as there, and matter more:
  a call out of a bank and back changes banks twice, about 160 cycles.
- **Data in a bank**: `nes.prg_bank(n)` brings overlay n's bank into the
  window for the main program to read (a block of pictures or music
  that has `%overlay n`).  It stays there while the main program
  runs, also across calls into overlays.
- **The draw queue reads its data in the vertical blank.**  What
  `queue_tiles`, `queue_text`, `queue_palettes` and `queue_patterns` are
  given from an overlay's strings and arrays is only in memory while that
  bank is in the window: call `nes.await_draw_queue()` before the
  subroutine returns, or keep such data in the main program.
- A MMC1 need not have the last bank at `$c000` when the machine is
  switched on.  The last 16 bytes of every bank are the vectors and a few
  instructions that make it so, and each overlay has 16 bytes less.

`make nescmpmmc1` is `make nescmp` for this target, with the overlays'
test programs.

## The draw queue

The routines of the block `nes` whose names begin with `queue_` put an
entry into a list of 48 bytes; the vertical blank writes what is there and
empties it.  A blank has the time for some 1300 processor cycles of this
(about 16 single tiles, or 130 tiles of one kind, or 64 bytes from
memory), and the queue counts it: a routine waits for the next frame when
the bytes or the time are used up.  So a program just queues, and
`nes.await_draw_queue()` waits until all of it is on the screen.

Columns and rows are those of the PPU's table, 0 to 31 and 0 to 29, not
the text's: the text's first character is at column 2 of row 2 (until the
text has scrolled).  Columns 32 to 63 are the second table, to the right
of the first.

| Routine | What |
|---|---|
| `queue_tile(column, row, tile)` | one tile of the background |
| `queue_fill(column, row, tile, count)`, `queue_fill_down(...)` | the same tile 1 to 127 times, to the right or downwards |
| `queue_tiles(column, row, data, count)`, `queue_tiles_down(...)` | up to 64 tiles from memory |
| `queue_text(column, row, text)` | a string's characters (the font's tiles are the character codes) |
| `queue_attribute(column, row, value)` | the colour sets of a square of 4 by 4 tiles (column and row 0 to 7), two bits for each quarter |
| `queue_palette(index, colour)` | one of the 32 colours: 0 to 15 are the background's four sets, 16 to 31 the sprites' |
| `queue_palettes(data)` | all 32 from memory |
| `queue_patterns(tile, table, data, count)` | the pictures of tiles, 16 bytes each (table 0: the background's, with the font; 1: the sprites'); four tiles a frame |
| `await_draw_queue()` | waits until the queue is empty |

What comes from memory (`data`, `text`) is read when it is drawn, not when
it is queued: it must still be there then.  A string or an array in the
ROM always is.

The routines are assembly and take their arguments in registers, so they
cost no RAM beyond the library's 64 bytes and six bytes of variables.
`nes.queue_add` is what they all end in, for an entry of any address of
the PPU (see `syslib.p8`).

**Much at once**: `nes.screen_off()` switches the picture off and makes the
vertical blank leave the PPU alone; then `nes.vram_address(address)` and
`nes.vram_copy(data, count)` write as much as wanted (a whole table of
pictures is 4096 bytes), and `nes.screen_on()` brings the picture back.

**Scrolling**: `nes.scroll(x, y)` sets the place of the two tables (512 by
240 pixels) that is the screen's upper left corner.  The text screen sets
y itself when it scrolls: a program does one or the other.

## A routine of the program's in the vertical blank

`nes.on_vblank(&routine)` has the blank's routine call one of the
program's in every blank, after the sprites' list has gone to the PPU and
before the draw queue; `nes.on_vblank(0)` ends that.  It is for a program
that writes to the PPU for itself, a list that it made during the frame.
A program that waits for the blank with `sys.waitvsync()` and then writes
loses a whole frame when its work takes one cycle longer than a frame; a
routine that the blank calls does not, since the blank comes when it
comes.

- The routine may write to `$2006` and `$2007` as it likes.  The library
  sets the scroll position, PPUCTRL and PPUMASK afterwards, from
  `nes.scroll_x`, `scroll_y`, `ctrl` and `mask`.
- It has about 1600 cycles, less what the draw queue holds in that blank.
- It interrupts the program anywhere, so it must leave the zero page's
  scratch cells and `cx16.r0`-`r15` as they are: write it in assembly
  with A, X, Y and variables of its own.
- On `nesmmc1` it must be in the main program and call nothing in a bank.
- It is not called in a blank in which the draw queue is being added to
  or `txt.clear()` runs (`nes.queue_busy`).

## Sprites

The 64 sprites are a list in memory (`nes.oam`, the page at `$0200`: y,
tile, attributes and x for each) that goes to the PPU in every vertical
blank, so nothing is queued.

| Routine | What |
|---|---|
| `sprite_tile(number, tile, attributes)` | its picture (a tile of table 1) and its colour set (0 to 3), with `nes.SPRITE_FLIP_H`, `SPRITE_FLIP_V` and `SPRITE_BEHIND` added |
| `sprite_position(number, x, y)` | where it is; it is drawn one line below y, and from y 239 on it is not on the screen |
| `sprite_hide(number)`, `hide_sprites()` | off the screen |

The PPU shows eight sprites on a line at most.  The sprites' table of
pictures is empty when a program starts: `queue_patterns` (or `vram_copy`)
fills it.

## Sound

`nes.tone(channel, period, volume)` starts a tone that stays until it is
changed: channels 0 and 1 are the square waves (volume 0 to 15), 2 is the
triangle (on or off).  The frequency is 111860.8 / (period + 1) Hz for the
square waves and half of that for the triangle; 253 is the A of 440 Hz.
`nes.noise(period, volume)` is the noise channel (period 0 to 15), and
`nes.sound_off()` makes all of them silent.  The APU's registers have
their names for everything else (`nes.SQ1_VOL` and so on).

## Running unattended

nes_py is an emulator with a Python interface: it runs without a window
(a short program in a tenth of a second) and gives the 2 KB of RAM and
the screen's pixels.  It does not give the PPU's memory, so the text on the
screen cannot be read from it.  The library has a way of its own for the
tests:

1. Before the program's first instruction the runner writes `P8P8` to
   `$0122`.  The library's startup code looks for it (before it clears the
   RAM) and remembers.
2. Then every character that is printed is also put into a ring of 32
   bytes at `$0102`.  `$0100` counts what the program has put, and the
   runner writes to `$0101` how far it has read; the program waits when the
   ring is full.  Without the runner nothing of this happens.
3. At its end the program writes `$a5` to `$0123` and its exit code to
   `$0124`.

`tests/nesrun.py` does it and prints the text:

```
$NES_PYTHON tests/nesrun.py build/prog.nes
$NES_PYTHON tests/nesrun.py build/prog.nes --screen shot.ppm --frames 600
```

`NES_PYTHON` is a Python that has the package (`pip install nes-py`).
`--screen` writes a picture of the screen at the end,
`--pad 30:a,40:a+left,50:` holds buttons of the first controller from those
frames on, `--frames` is the
limit (3600, a minute of the machine's time; the exit status is 124 when it
is reached, the program's exit code otherwise).

Things to know:

- **nes_py draws only every other line of the background when the sprites
  are switched off.**  The library has both switched on (and sends the list
  of the sprites, which are all off the screen, in every vertical blank);
  FCEUmm draws the picture right either way.
- nes_py takes NTSC cartridges without a trainer, with mappers 0, 1, 2, 3,
  4, 5, 7, 9 and 69.

## The test suite

`make nescmp` builds each test program for the host and for `nes`, runs the
second with `tests/nesrun.py` and compares what they print.  It needs
`NES_PYTHON`.  A program that changes an array, a string or a struct that
has values in the source prints something else on the NES (see above):
`tests/nes/romdata.txt` lists those, and they are counted apart: the build
refuses 7 of them (they write to the data by its name), and 10 are built
and print something else (they write through a pointer, or print addresses
or the screen's width).  46 of the general test programs print the same.  The programs of `tests/nes` are the machine's own
(the draw queue, the sprites, a tone; scrolling text; the controllers, with buttons that the runner holds): what they print is
compared with a file beside them, what they draw is not checked by the
suite.
