# Building for the NES and testing in nes_py

What a program built with `p8c -target nes` is, what the machine does not
let a Prog8 program do, and how p8p8's tests run such programs without a
window.

**This target is a beginning.**  Text, the controllers and the clock work;
what the library should offer for sprites, colours and sound is not decided
yet, and what is here may change.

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
  starts.
- **2 KB of RAM.**  The zero page is the program's (R0-R15 are at `$02`).  `$0100`-`$01ff` is the stack,
  `$0200`-`$02ff` the list of the sprites, `$0300`-`$033f` the library's,
  and `$0340`-`$07ff` (1216 bytes) is for the variables.  The assembler
  stops with "too many variables/data for BSS section" when they do not fit.
- **Text** (`textio`): 32 columns and 30 rows, white on black, in the
  library's small font (capitals only).  A television of the time does not
  show the outermost rows and columns.  `'\n'` starts a new line, the
  screen scrolls (by the PPU's scroll register: nothing is copied),
  `txt.cls()` empties it, `txt.plot(column, row)` places the cursor.
- **Nothing is written to the PPU by the program itself.**  The PPU takes
  data only while it draws nothing, in the vertical blank.  What changes on
  the screen goes into a list (`nes.put(high, low, value)`) that the
  library's routine of the vertical blank writes, 16 entries a frame at
  most: printing waits for the next frame when the list is full, so text
  appears at up to 960 characters a second.
- **No keyboard.**  `txt.input_chars` gives an empty line.
  `nes.pad(0)` and `nes.pad(1)` are the controllers' buttons (`nes.PAD_A`,
  `PAD_B`, `PAD_SELECT`, `PAD_START`, `PAD_UP`, `PAD_DOWN`, `PAD_LEFT`,
  `PAD_RIGHT`); `txt.waitkey()` waits for one of the first controller.
- **The clock** is the count of vertical blanks (60 a second): `sys.wait`,
  `sys.waitvsync`, `cbm.RDTIM16()`.  `sys.entropy()` is made from it: call
  it after the player has pressed something.
- **No floats**, no files, no sound routines yet.  The registers have their
  names in the block `nes` (`nes.SQ1_VOL` and so on).
- **At the program's end** the screen stays as it is: a cartridge has
  nothing to return to.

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
`--screen` writes a picture of the screen at the end, `--frames` is the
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
`tests/nes/romdata.txt` lists those, and they are counted apart.  Of the 63
programs that are built and compared today, 46 print the same and 17 are in
the list (each has such data; that it is what makes the difference was not
looked at one by one).
