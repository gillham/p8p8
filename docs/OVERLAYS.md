# Overlays

An overlay is a part of a program's code that is kept outside main memory and
is only there while it runs.  With overlays a program can be larger than the
memory its machine gives it at once.

Overlays are p8p8's own: Prog8's reference compiler has no such thing.  This
page is for writing programs with them.  How the compiler does it is in
[DESIGN.md](https://github.com/gillham/p8p8/blob/main/docs/DESIGN.md), "Overlays".

## A program with overlays

```prog8
%import textio
%zeropage basicsafe

main {
    sub start() {
        txt.print_uw(report.total(3, 4))
        txt.nl()
        editor.run()
    }
}

report {
    %overlay 1

    uword calls                 ; in main memory, like every variable

    sub total(uword a, uword b) -> uword {
        calls++
        return a + b
    }
}

editor {
    %overlay 2

    sub run() {
        txt.print("editing, after ")
        txt.print_uw(report.calls)
        txt.print(" call")
        txt.nl()
    }
}
```

`%overlay n` in a block puts the code of that block into overlay n.  Nothing
else changes: the block's subroutines are called as before, from the main
program, from other overlays and from the overlay itself, and they call
whatever they like.  The compiler writes what a call needs to get there and
back.

Several blocks may share a number; they are then in the same overlay and
call each other at no extra cost.  The `main` block cannot be in an overlay.

### One subroutine

`%overlay n` can also stand in a subroutine, and then only that subroutine
goes into the overlay:

```prog8
main {
    sub start() {
        ...
    }

    sub substitute() {
        %overlay 3
        ...
    }
}
```

That is the way to move code out of `main`, or to take one large
subroutine out of a block (which may itself be in another overlay).
Subroutines declared inside it go with it.  `main.start` stays in main
memory.  Blocks are the tidier unit: what belongs together is together, and
calls between its subroutines cost nothing extra.

### All in one place

The same can be said at the top of a module, outside every block, as a list:
the overlay's number, then the blocks and the subroutines (`block.name`)
that are in it.

```prog8
%import editor

%overlay 1, view, main.execute, main.substitute
%overlay 2, report
```

The number can be the name of a constant, here and inside a block or a
subroutine, so that an overlay is moved by changing one number:

```prog8
%overlay banks.CODE, view, main.execute
%overlay banks.TITLE, title

banks {
    const ubyte CODE = 128
    const ubyte TITLE = CODE + 2
}
```

Write the constant with its block's name; it has to come out at 1 to 255.

Then nothing in the blocks themselves says anything about overlays.  That
suits a program whose sources are shared between machines or between
compilers: the list is in the one file that is for the machine with
overlays, and it shows at a glance what is where.  A program that uses the
list and also has `%overlay` inside a block or a subroutine gets a warning;
where both name the same thing, the list counts.

A list can name any subroutine, also one that the program's own code could
not: a `private` one of another block, and a routine of the library
(`%overlay 1, conv.str_uw`).  The list says where the code goes; it calls
nothing.  A routine in assembly keeps the names of its block: what it
writes without the block's name (`string_out` in `conv`) is found as
before.

## Building and running

```
p8c -target cx16 -out build game.p8
```

writes two files that belong together: `game.prg` and `game.non`.  Put both
on the same disk or in the same directory and run `game.prg`.  (A cartridge
is one file, and so is a ZX Spectrum's tape: see "The machines".)

The program asks for `game.non` by that name, on the device it was loaded
from.  The name is the one the files were written with: the source's, or
with `-o build/other.prg` the files are `other.prg` and `other.non` and the
program asks for `other.non`.  So `game.prg` may be renamed on the disk, but
`game.non` may not: to have another name, build with `-o`, or name the
overlay file alone with `-ovname`:

```
p8c -target cx16 -o build/game-x16.prg -ovname game.non game.p8
```

writes `game-x16.prg` and `game.non`, and the program asks for `game.non`.
(The name is the file's whole name, with no directory; on the C64, the C128
and the MEGA65 it has 16 characters at most.)

**Where the file is looked for (Commander X16).**  On the X16 `game.prg` is
a loader, which looks for the file in more than one place:

1. the current directory;
2. each directory that the build named with `-ovpath`, in the order given
   (`-ovpath //apps/game`, as the machine's DOS writes a directory; up to
   eight);
3. the root of the disk;
4. and when it is in none of them, it asks for the file's name: type it as
   the DOS takes it (`//else/:game.non`), or nothing to give up.

So a program that is installed in a directory of its own can be started
from any other with `LOAD"//apps/game/:game.prg"`, when it was built with
`-ovpath //apps/game` or its `.non` is in the root; anyone can build it for
another place without touching the source.  The file has a stamp, a sum of
its bytes that the loader has too: a file of that name which is of another
build is passed over, and the next place tried.  When that is why no file
was taken, the loader says so before it asks.

**On the C64 and the C128** the program reads the file itself, at the first
call into an overlay: from the current directory, and when it is not there
or is not this program's, from the root of the disk (`//:game.non`, on a
drive that has directories: an SD2IEC, a C64 Ultimate, a CMD drive; a 1541
has only the one).  The file has no stamp there.  What is read is checked
instead: every overlay in it must be as long as this program's and go where
this program's go, or reading stops and nothing is written anywhere else;
and when all are read, their sum must be the one the program was built
with.  A file that fails either is `?mismatch` before the message that
ends the program.  The sum is only known when the whole file was read, so
a file of another build whose overlays happen to have the same lengths
takes as long to refuse as the right one takes to load.  `-ovpath` is an
error on these machines, and the MEGA65 reads from the current directory
only.

**Only beside the program.**  `-ovnofallback` builds a program that looks
in the current directory and nowhere else: the X16's loader then neither
tries the root nor asks (518 bytes for 702), and a C64 or C128 program is
20 bytes shorter.  It is meant for builds whose place is known, such as
the ones of an automated test, and it is an error together with `-ovpath`.

**Smaller ways in.**  On the C64, the C128, the MEGA65 and the
Picocomputer 6502 every subroutine that is called from outside its overlay
has a way in of about 47 bytes in main memory, which looks itself whether
the overlay is in the window.  `-ovsmall` gives it three instructions (9
bytes) that go through code all of them share, and 8 bytes for each
overlay: a program with 258 such subroutines has about 9.8 KB of main
memory more.  A call into an overlay then takes about 60 cycles longer
(measured on a C64: 124 cycles more than a call in the main program, where
the larger way in takes 64).  The option changes nothing on the machines
whose ways in are that small already (the X16, the F256).

`-map` writes all of this for tools, down to every subroutine and string of
each overlay (`name.p8map`, which `p8size` reads; see the README), and also
for a program that does not fit: the build fails, and the map says what is
where and how large, which is what is needed to make it fit.

`-meminfo` prints what the main program and each overlay take and what is
left, what is in an overlay that has more than one thing in it, and what
the overlays cost in main memory:

```
memory of p8vi_cx16ovl (cx16):
  main program  $0801-$8a99  33433 bytes, 5222 free below $9f00
  overlay   1   $a000-$b48b   5260 bytes, 2932 free of 8192
      main.execute                       554
      main.subst_cmd                     757
      main.save_file                     271
      view                              2290
      ...
  for them in main memory 813 bytes: the ways in 210, the ways out and back 564, the code they share 39
  files: p8vi_cx16ovl.prg (the loader) 306 bytes, p8vi_cx16ovl.non 36651 bytes
```

So moving those 5,260 bytes out of main memory cost 813 there.

### What can go into an overlay?

`-overlayinfo` answers that for a program as it is: every block with its
bytes in main memory, and for a block that stays (`main` above all) its
subroutines of 100 bytes and more.

```
what could go into an overlay, of p8vi_cx16ovl (cx16):
  main                             13691   no: main stays; its subroutines can go one by one
      main.key_mode_nav                 1425   yes
      main.execute                             in overlay 1
      ...
  buffer                           12038   yes
  xmem                                24   no: its subroutine select chooses a bank itself
  prog8_math                         279   no: the compiler's own code calls it
  conv                               323   no: assembly in txt.print_uw names conv.internal_uword2decimal
  diskio                            1054   yes
```

It says no when

- the compiler's own code calls the block by name (the runtime: `prog8_lib`,
  `prog8_math`, `sys`, `floats`...);
- the block has a place of its own (an address, a jump table);
- assembly somewhere else names one of its subroutines, since only calls in
  Prog8 code are led into an overlay (assembly inside the block itself is no
  obstacle to moving the whole block);
- a subroutine is installed as an interrupt handler;
- a subroutine's assembly takes the address of a label of instructions in
  its own text (`lda #<_interrupt`): a handler that it installs, which
  would only be there while the overlay is;
- on the X16 and the GameTank, a subroutine chooses a bank itself;
- on the machines that copy an overlay in, and where it is ROM, the block's
  assembly keeps variables in its own code (it writes to a place that the
  same assembly defines).

Blocks of the library are judged like any other, and one that gets a yes
can be named in an `%overlay` list (`%overlay 2, diskio`).  The gain is
smaller than the block: every one of its subroutines that is called from
outside needs its way in.

**A yes is not a promise.**  It means nothing in how the program is put
together stands against the move.  What the compiler cannot see is what a
subroutine does with addresses: one that reads or writes through an address
in the overlay's window (p8vi's `load_file`, which reads a file straight
into a page of banked text) has to stay in main memory, and so on the X16
does code that is called with such an address.  `buffer` gets a yes above
and must not go: it is the code that maps the banked text.

An overlay that does not fit is an error from the assembler that names it:
"overlay 2 is too large by 131 bytes".  Move a subroutine to another block.

### Which subroutine in which overlay: `p8analyze`

`p8analyze` (installed beside `p8c`; a Python script) reads the assembly and
the map of a build and works on the question that `-overlayinfo` leaves
open: of all that can go, what should, and where.

```
p8c -target c64 -map main.p8             # main.asm and main.p8map, also when it does not fit
p8analyze overlays main.asm              # the calls that cross overlays, what could move for free
p8analyze overlays main.asm --suggest    # and %overlay lines for a layout that fits
p8analyze overlays main.asm --suggest --keep buffer --margin 2400
p8analyze overlays main.asm --suggest --callbacks
p8analyze overlays main.asm --free 4000 --cold 'uilib.ask_*'
```

It reports how full main memory and each overlay are, the calls from one
overlay into another (each brings two overlays in: the ones to get rid of
first), the calls from main memory into an overlay that run in a loop, and
the subroutines in main memory that only one overlay calls, which can go
there at no cost.  `--suggest` makes up a layout that fits: first what
costs nothing, then what runs least for its bytes.  An overlay that is too
big as it was built gives subroutines to the others that have the room
before that (`--overlays N` when the room is in overlays the program does
not use yet).  How often something
runs is an estimate from the loops around its calls; `--cold` and `--hot`
name what the estimate cannot know (an error's path, a dialog, the key
loop).

For a program that fits, `--suggest` lists what could leave main memory
next, with the bytes each move frees, and `--free N` writes the lines for
N bytes free.  The strings that `%option overlay_data` would move are
counted block by block, apart from those that the code hands on to
something outside its overlay, which need a copy first.

What it takes from the compiler, through the map: the sizes to the byte,
where everything is now, and the list above of what cannot go, with the
reasons.  So it does not suggest moving an interrupt handler or a routine
that assembly names.

What it cannot know is what the paragraph above says the compiler cannot
see either: code that works on memory in the overlays' window, or on memory
that the program uses beyond its own end.  **Hold such code with `--keep`**
(`--keep buffer` for p8vi's block that maps the banked text), and leave
room with `--margin` for what the program needs free in main memory.  A
layout that it suggests is one to build and run, not one to trust unseen.

`--callbacks` lets subroutines whose address is taken move as well.  That
is safe as far as the program's shape goes (see "The address of a
subroutine in an overlay" below); how often they are called is not known,
so each place that takes the address counts as one call.

The README has the rest of its options, and `p8analyze overlays --help`.

## The machines

| Machine | Where the overlays are | Where one runs | An overlay holds |
|---|---|---|---|
| Commander X16 (`-target cx16`, also `-cpu 65816`) | RAM bank n of high memory | $a000-$bfff, by choosing the bank | 8 KB |
| C64 (`-target c64`) | a RAM Expansion Unit | $c000-$cfdf, copied in | 4 KB |
| C128 (`-target c128`) | a RAM Expansion Unit | $b000-$bfff, copied in | 4 KB |
| MEGA65 (`-target mega65`) | the attic RAM, from $8000000 on | $a000-$bfff, copied in by DMA | 8 KB |
| Picocomputer 6502 (`-target rp6502`) | files inside the program's ROM file | $df00-$feff, read in by the system's calls | 8 KB |
| GameTank (`-target gametank`) | bank n of the cartridge, 128 to 254 | $8000-$bfff, by choosing the bank | 16 KB |
| NES with the MMC1 (`-target nesmmc1`) | bank n-1 of the cartridge, n from 1 to 15 | $8000-$bfff, by choosing the bank | 16 KB less 16 bytes |
| SNES (`-target snes`) | bank n of the cartridge, 1 to 7 | where it is: all banks are there at once, and a call is a long jump | 32 KB less 2 bytes |
| ZX Spectrum 128, +2, +3 (`-target zxspectrum128`) | RAM banks 1, 3, 4, 6 and 7, for overlays 1 to 5 | $c000-$ffff, by choosing the bank | 16 KB |
| Foenix F256 (`-target f256`) | RAM block 7+n, a segment of the program's own `.pgz` | $a000-$bfff, by choosing the block | 8 KB |
| Foenix F256K2 and Jr2 with flat memory (`-target f256flat`) | bank n of the RAM, 1 to 7, a segment of the program's own `.pgz` | where it is: all banks are there at once, and a call is a long jump | 64 KB less 516 bytes |
| TRS-80 Model 4 with 128 KB (`-target trs80m4`) | the two banks of the second 64 KB, for overlays 1 and 2 | $8000-$f3ff, by the DOS's `@BANK` | 29 KB |

On every other machine `%overlay` is ignored and the program is built in one
piece, if it fits.  That is also a way to try a program on the host
(`-target llvm64`) or to compare.  `-nooverlays` does the same on a machine
that has overlays: one source, built with them and without.

**SNES.**  Nothing is switched or copied: the 65816 sees every bank of the
cartridge all the time, the main program in bank 0 and overlay n in bank n,
each at `$8000-$ffff` of its bank.  A `jsr` stays inside its bank, so a call
into another bank is a long jump with two return addresses (about 35 cycles
more than a plain call, and 12 bytes where it is written); the assembler
writes a plain `jsr` wherever caller and callee are in the same bank.  Three
things are different from the other machines:

- An overlay is code only.  The processor's data bank stays the main
  program's, so the strings and arrays of an overlay's block are in the main
  bank with all the others, and `%option overlay_data` says nothing.  That
  also means none of the rules about data in a bank: any code can hand any
  address to any other.
- Assembly in an overlay must not read data that it defines itself (a table
  after an `rts`): put the table in the main program.  The assembler
  refuses most such lines ("not a data bank address").
- A program with overlays is a file of 256 KB, the main bank first; one
  without is 32 KB.
- Bytes in assembly (`%asm`, `%asmbinary`) behind a label of an overlay's
  block are in that bank, for pictures and the like: `docs/SNES.md` says how
  a program gets at them.

**ZX Spectrum 128.**  The first Z80 machine with overlays.  `p8c` writes one
file, `game.tap`: the BASIC line, the main program, and then each overlay as
a block without a header.  `LOAD ""` (or the tape loader of the machine's
menu) loads the program, and its first instructions load the overlays into
their banks with the ROM's own tape routine, so the tape runs on to its end
and is not needed after that.  A loading error is the ROM's report.  On a
48K machine, and on a 128 in its 48K mode, the program says "This needs a
Spectrum 128" and returns to BASIC.

The machine has eight banks of 16 KB.  Banks 5 and 2 are the memory at $4000
and $8000 and are always there; the one at $c000 is chosen.  Overlays 1 to 5
are banks 1, 3, 4, 6 and 7 in that order.  Bank 0 is at $c000 whenever no
overlay's code runs, and is the program's own, as is every bank that it has
no overlay in: the `zx128` module brings one to $c000 (`zx128.bank(6)`).
The main program, its variables and its stack (1 KB) are at $6000 to $bfff,
24 KB; the build ends with an error when they reach $c000.

What is different from the machines above:

- `%option overlay_data` puts a block's strings and arrays into its
  overlay, as described below, with these differences.  Every call out of
  the overlay leaves it at $c000, so its data can be handed to the library
  and to any subroutine of the main program, and `%option overlay_safe` is
  not needed (it says nothing here).  The banks are RAM that is loaded
  once, so what is written to such data stays.  What does not see it: code
  of another overlay, and code that chose another bank with `zx128.bank()`.
  An overlay's 16 KB are then for its code and its data together.
- A call out of an overlay into the main program is a plain call, and the
  overlay stays at $c000.  So a subroutine of the main program that chooses
  a bank for data has to put back the bank that was there before it returns
  (`zx128.current_bank()` says which), when an overlay may call it.  A call
  into an overlay puts back afterwards what was there before, so a bank
  that the main program chose is still chosen after it.
- Assembly needs no care: wherever a subroutine of an overlay is named, in
  generated code or in `%asm`, as a call, a jump or an address, the name
  becomes that of its way in, unless the code is in the same overlay.
- Nothing checks for an interrupt handler in an overlay, and there is no
  `-overlayinfo`.
- Bank 7 is also the machine's second screen, and the 128's own editor
  keeps its things there.  A program with code in overlay 5 returned to
  BASIC's report on a +2 in MAME; what the editor does after that was not
  tried, so a program that means to return had better use overlay 5 last.
- The picture chip slows down some banks a little, as it does the memory
  from $4000 to $7fff: banks 1, 3 and 7 on the 128 and the +2 (overlays 1,
  2 and 5), banks 4, 6 and 7 on the +2A and the +3 (overlays 3, 4 and 5).
  Code whose timing matters belongs in the main program above $8000.

**TRS-80 Model 4.**  A Model 4 with 128 KB has two more banks of 32 KB, and
TRSDOS 6 and LS-DOS 6 put either at $8000 in place of the ordinary memory
there.  `%overlay 1` and `%overlay 2` are those two banks.  `p8c` writes the
program and a file for each overlay:

```
p8c -target trs80m4 game.p8         # game.cmd, game.ov1, game.ov2
```

They go on a disk as `GAME/CMD`, `GAME/OV1` and `GAME/OV2` (any drive: the
DOS looks on all of them), and the program loads its overlays when it
starts.  Its name must be one the DOS takes: a letter, then letters and
digits, 8 at most.  The emulator's way of starting a `.cmd` file by itself
(`trs80gp -m4 game.cmd`, which is what `-run` does) puts nothing on a disk,
so there the program says that its overlay files are missing; in trs80gp,
`IMPORT2` of its utilities disk brings the three files onto a disk
(`tests/m4disk.sh` does that).

The main program, its variables and its stack are at $3000 to $7fff, 20 KB;
the build ends with an error when they reach $8000.  An overlay has 29 KB,
$8000 to $f3ff (above that the DOS pages the keyboard and the screen in).

What is different from the Spectrum 128:

- A call out of an overlay is a plain call here too, and the DOS goes on
  working with an overlay's bank at $8000: for the screen, the keyboard,
  the disk and its interrupt tasks it brings the ordinary bank back by
  itself and returns to the overlay's (**run**: text printed and
  `sys.ticks()` asked from an overlay).
- So `%option overlay_data` works as there, with one more limit: the DOS
  does not see an overlay's data while it works.  A string that is printed
  goes a character at a time and is fine; a file name or a buffer handed to
  `diskio` has to be in main memory.
- The ordinary upper memory ($8000 up, bank 0) is not the program's while an
  overlay runs, and the main program does not reach up there: what a program
  keeps there itself it reaches only from the main program.
- The program asks the DOS for its banks at the start and gives them back
  at the end.  On a machine of 64 KB, or when something else has a bank (a
  memory disk), it says so and ends.
- A program with floats is linked with its stack and the C library's heap
  below $8000.

Not tried: a real machine, LS-DOS 6.3 (trs80gp's TRSDOS 6 only), a hard
disk or other drivers in high memory.

**Commander X16.**  Overlay n is RAM bank n, so the numbers choose the
banks: `%overlay 10` and `%overlay 11` leave banks 1 to 9 alone.  A program
that keeps data in banks has to keep it out of the overlays' banks: nothing
stops it from writing over its own code there.  `game.prg` is a small loader:
it reads `game.non`, which has the main program and all overlays in it, and
starts the program, from the device the loader itself was loaded from (where
on it: "Where the file is looked for" above).  The
banks above the last overlay are the program's.

**C64 and C128.**  `game.prg` is the program itself.  The first time it
calls into an overlay it reads `game.non` from the disk it was loaded from
and puts the overlays into the REU; after that the disk is not needed.  The
overlays are in the REU $1000 bytes each, behind a catalog of $1000 bytes
(see "Sharing the REU" below).  The REU keeps its memory while the machine
is on, so before the file is read the program looks whether its overlays
are there already, from an earlier run or because the REU was started with
them in it (an REU image): it adds up the bytes at their places and
compares the sum with the one the compiler made of the same bytes.  When
they are there the file is not read and need not be on the disk; that
takes some 70 ms for each overlay of 4 KB.  Otherwise that first call
takes as long as the drive needs for the file, read a byte at a time by the
KERNAL (a 1541 without a fast loader manages 300 to 400 bytes a second: 320
were measured on a C64 Ultimate's emulated drive.  So count on some forty
seconds for 12 KB of overlays; the screen shows nothing
meanwhile).  A program that would not have that pause in the middle of
something calls any subroutine of an overlay first thing, after saying
that it is loading.  The device is the one the program was loaded from
(`$ba` as it is at that first call: a program that opens files on another
device before it has called into an overlay had better make that call
first).  The main program ends
below the window: it has up to $c000 on the C64 and up to $b000 on the
C128.

**Sharing the REU.**  A program's overlays are not the only thing in an REU:
its libraries keep things there, and so did the program that ran before.
So the REU has one layout for all of them.  The area that p8p8's programs
use starts with a catalog of $1000 bytes, which says who has what; overlay
n is $1000 bytes at n * $1000 from the area's start (a gap in the numbers
is a gap there); behind the last overlay come the regions that the
program and its libraries ask for by name, with the library's `xmem`
module (`lib/docs/xmem.md`).  What a program keeps in the REU itself it
asks for there too: nothing is at a fixed address any more.

The area starts at address 0 of the REU.  On an REU of 2 MB or more it
starts at $080000 instead, so that the first 512 KB are left alone: many
programs of the time know no more than that, and what is kept in the REU
then survives running one of them.  Where a catalog is found, at either
place, that is the area.  The target file's `overlay_store` says `auto`
for this; `0` or `$080000` there fixes the place (and saves the code that
looks, some 150 bytes).

A library can know when it is compiled that the program has overlays, and
so needs the REU anyway: `xmem.OVERLAYS` is a constant that is `true` then
(and `p8c_build.OVERLAYS` on any machine).  That is the moment for it to
keep its own things in the REU too, without making a program need one that
did not before; `lib/docs/xmem.md` shows how.

When data that some program asked to be kept reach down to where the
overlays would go, the program stops at its first call into an overlay
and says so; nothing is overwritten.

**Foenix F256.**  The program is one file, `game.pgz`, and there is no
loader: a `.pgz` is made of segments that each have an address of 24 bits,
and overlay n is a segment at the address of RAM block 7+n (`$010000` for
overlay 1, 8 KB apart).  The kernel's `pexec` puts it there as it loads the
program, and so does a load over the debug port.  A call into an overlay
puts its block into the MMU's slot at `$a000`-`$bfff` (one byte, `$000d`)
and the block that was there back afterwards, as on the X16; so the main
program ends below `$a000`.  Overlays 1 to 56 fit into the 512 KB every
F256 has.  `xmem` shares that memory and begins after the highest
overlay's block (`xmem.md`, "The Foenix F256"); on a machine with 2 MB
the two upper bits of the slot's block number are kept and cleared with
it, since `xmem`'s blocks have them and an overlay's has none.  `-ovname` and `-ovpath`
have no meaning here.  Run in MAME's F256K, where `pexec` loaded the
file, and on an F256K2 loaded over the debug port; `pexec` loading such a
file from an SD card on a real machine was not tried.

**Foenix F256 with flat memory** (`f256flat`: an F256K2 or a Jr2).  The
65816 has all of the RAM in its addresses, so an overlay is a bank of
64 KB that is simply there: overlay n is bank n, `$010200` to `$01ffff`
for the first, and a segment of the program's `.pgz` at that address.
Overlays 1 to 7 (the kernel's `pexec` loads segments up to `$07ffff`),
448 KB of code beside the main program's 48 KB.  Nothing is switched and
nothing is saved: a call into an overlay, out of one, or from one to
another is a long jump with two return addresses on the stack, as on the
SNES, eleven bytes and about thirty cycles, and a call inside a bank is a
plain `jsr`.  Variables, strings and arrays stay in the main program,
which is the data bank; `%option overlay_data` has no meaning here.
`xmem` begins after the highest overlay's bank.  Run on an F256K2 loaded
over the debug port (`make f256flathw`), with two banks of 24 KB of code
each among the programs, and started from the SD card with `pexec`
(`tests/f256flat/banks.p8`, code in banks 1 and 3).

One thing seen on an F256K2 (core 02020113): code that runs in a bank
other than 0 and reads the Ethernet chip's data register (`$d8c8`, which
hands out the next byte of a buffer at every read) with the address in
the instruction (`lda $d8c8`, or the long form) gets the byte before, so
the first one comes twice.  The same instruction in bank 0 reads it
right, and so does a read through a pointer in the zero page from bank 1
(`lda (pointer)`).  What the two that work have in common is that the
bus cycle before the read is in bank 0; with the address in the
instruction it is in the code's bank.  So it looks like the machine's
timing when the bank changes on the very cycle of the read, and nothing
in the code.  Writes, and registers that hold a value, were right from
any bank; no other register that moves on at a read was found to try
(the random number generator gave the same numbers from both banks).
`tests/f256hw/bankread.p8` in p8p8 shows it.  A loop that reads a
register of that kind belongs in a block without `%overlay`, or reads it
through a pointer; the library's own code is all in bank 0.

**Picocomputer 6502.**  The program is one file, `game.rp6502`, and each
overlay is a file inside it (`ROM:p8ov01`, `ROM:p8ov02` ...: p8c puts them
there, the number in two hex digits), so there is nothing beside the
program to copy or to lose, and up to 255 overlays.  A call into an overlay
that is not in the window opens its file and reads it into the window
through the RIA's stack: about 5 ms for an overlay of 2.8 KB at 8 MHz
(measured in the emulator: 100 changes between two such overlays in 31
frames).  The window is the top 8 KB of memory, $df00 to $feff, and the
main program has up to $df00; a program without overlays has all of it.
Nothing of XRAM is used.  The machine's own code for overlays is 524
bytes in main memory.  One rule that the other machines do not have: the
read uses the RIA's stack and its registers for a call, so a call into
another overlay must not come between the arguments of a system call and
the call itself (the library's own modules do not do that).  A file that is
missing from the ROM (it cannot be, in a ROM that p8c wrote) ends the
program with "?cannot load the program's overlays".

**MEGA65.**  As on the C64, with the machine's own memory in place of an
REU: `game.prg` is the program, and the first call into an overlay reads
`game.non` from the device that was used last (the one the program came
from, unless it has used another since).  Nothing is banked or mapped, so the ROM is where
it always is.  The main program has up to $a000.  The sixteen overlays
are kept in the first 128 KB of the attic RAM ($8000000 to $801ffff); a
program that keeps data of its own in the attic RAM starts above them.  A
machine without attic RAM (a core on a Nexys board) cannot run a program
with overlays built for this target; the target file's `overlay_store` is
the one line that says where they are kept ($40000, banks 4 and 5, is the
other place that works).

**GameTank.**  Overlay n is bank n of the cartridge, so the numbers are 128
to 254; the main program is in the fixed bank (255) at $c000.  `p8c` writes
one file, `game.gtr`: the whole 2 MB cartridge, with the main program, the
overlays in their banks, and $ff everywhere else.  The banks that are not
overlays are the program's, for assets it chooses with `cartbank`; as on the
X16 the bank the main program chose is still chosen after a call into an
overlay, and when an overlay calls into the main program.

What a block includes with `%asmbinary`, or defines in an `%asm` block, is in
the block's bank with its code.  That is the place for an asset and the
subroutine that uses it: whoever calls the subroutine need not know which
bank the asset is in.

```prog8
%overlay 130, title

title {
    %option overlay_data
picture:
    %asmbinary "title.rle"

    ; unpacks the picture into the sprite memory
    sub show() -> uword {
        return compression.decode_rle(picture, gametank.SCREENRAM, 128*128)
    }
}
```

`%option overlay_data` is what lets `show` hand the picture's address to a
routine of the library: from such a block the library is called with the
block's bank still in the window.  Without it every call out of an overlay
finds the main program's bank there, which is right for code but would
have `decode_rle` read something else at that address.  The program's own
subroutines in the main program always get the main program's bank.

A test picture of 10 KB, moved this way out of the fixed bank, leaves 11,397
bytes free there where 1,190 were.

## What is where

**Code is in the overlay; data is not, unless you say so.**  The variables
of an overlay block, its strings and its arrays are in main memory with all
the others (on the GameTank: the variables in RAM, the strings and arrays
with values in the fixed bank).  So

- a variable keeps its value whichever overlay is running, and any code may
  use it;
- a string or an array of an overlay block can be passed to any subroutine;
- an overlay does not make a program's data smaller, only its code.

**`%option overlay_data` puts a block's strings and arrays into its overlay.**
With it the block's strings, its arrays that have values, and the string
literals that only its code uses are in the overlay beside the code:

```prog8
%overlay 129, credits

credits {
    %option overlay_data
    str title = "Space Man GT"
    ubyte[] colours = [3, 14, 15, 92]

    sub show() {
        txt.print(title)
        txt.print(" by many hands")
    }
}
```

That is where they belong on the GameTank, whose fixed bank is 16 KB for
everything else.  What it asks of the block:

- only its own code uses them, or routines of the library that it hands
  them to (those are called with the overlay left in the window).  The
  library is what comes from the library directory (`txt`, `strings`,
  `compression`...), not a module of your own, whatever it is for.  A
  subroutine of the main program, or of another overlay, that is given such
  a string finds something else at that address;
- a block of your own that such data may be handed to says so with
  `%option overlay_safe` (in the block, or once for its module): it is then
  called like the library.  That is a promise that it never chooses a bank
  itself and needs nothing from the bank the main program had chosen: a
  decompressor, a copy routine, a text routine;
- they are not written to.  In a cartridge they cannot be; on the C64, the
  C128 and the MEGA65 what is written is gone when the overlay is brought
  in again.

Variables without values (and single variables with one) stay in main
memory as before, so the block can still keep state.

**The library is in main memory.**  `textio`, `diskio` and the rest are
there for every overlay, and are not counted against one.

**The address of a subroutine in an overlay** can be taken, kept and called
(`call(pointer)`) like any other.

## What to keep out of an overlay

- **Interrupt handlers.**  An interrupt comes whatever is in the window.
  The compiler refuses a subroutine in an overlay whose address is given to
  a routine or stored in a vector with `irq` or `nmi` in its name
  (`sys.set_irq`, `cbm.CINV`...); a handler installed another way it cannot
  see.  A handler in the main program must not call into an overlay
  either.
- **Code that works on banked data, on the X16.**  An overlay runs in the
  window at $a000, so it cannot look at another bank there.  The
  subroutines that read and write a program's own banks (the text of an
  editor, say) belong in the main program; overlays call them, and get what
  they need in variables or in a buffer in main memory, not as an address
  in the window.  The bank register stays the main program's own: the
  overlay's bank is in the window only while the overlay's code runs, and
  whatever the main program chose is chosen again whenever its code runs,
  also when an overlay calls it, and stays chosen from one such call to
  the next.  So a subroutine that maps a page of data and leaves it mapped
  works as it does without overlays.
- **An address in the window, on the X16 and the GameTank.**  What the
  main program hands out as an address in the window (a pointer into a
  mapped page) is of no use to code in an overlay: there it points into the
  overlay itself.  A subroutine that reads a file straight into such a
  page, or walks through one, stays in the main program.  (Handing such an
  address on to a subroutine outside the overlay works: that one runs with
  the main program's bank.)
- **Inner loops across two overlays.**  A call into another overlay costs
  more than a plain call (see below).  Put what calls each other often into
  the same overlay, or into the main program.
- **Assembly that jumps into another overlay by its label.**  The compiler
  writes the way into an overlay for calls in Prog8 code; a `jsr` in an
  `%asm` block goes where it says, and what is at that address depends on
  the overlay that is in.  There is a warning for a `jsr` or `jmp` to a
  subroutine in another overlay when its name is written in full
  (`p8b_block.p8s_name`).

### Variables in the window

`-varshigh`, `-varsgolden` and `-varsaddress` must not put the variables
where the overlays are brought in: the compiler refuses that.  On the C64
this means no `-varshigh` in a program with overlays, since its high memory
($c000-$cfdf) is the window.  The virtual registers at $cfe0 are above the
window and are left alone: an overlay that would reach them is an error of
the assembler ("overlay n is too large").

## What a call costs

In short, for the C64, the C128 and the MEGA65, where an overlay is copied
into the window:

- One overlay is in the window at a time, and it stays there until a call
  needs another.  A call from the main program into the overlay that is
  there costs about a plain call more; a call into another one copies that
  one in (4 KB by the REU, a few thousand cycles).  Nothing is copied back
  after a call from the main program: 4,000 calls from the main program
  into one overlay take 25 jiffies on a C64 whatever was in the window
  before the first.  (Up to 0.11.1 the overlay that had been there was
  copied back after every such call, 116 jiffies for the same.)
- After a call from one overlay into another, the caller's overlay is
  copied back, since the caller goes on running: two copies for the call.
  The same when an overlay calls a subroutine of the main program and that
  one calls into another overlay: the overlay that waits comes back.
- So the grouping that matters: what calls each other often goes into one
  overlay or into the main program, and a loop in the main program that
  calls two overlays in turn copies one in at every call (the last column
  of the table below).  Things that follow each other in time (the title,
  the editor, the report) are what separate overlays are good for.
- On the stack a call into an overlay takes three bytes more than a plain
  call's two (the way in is itself called, and it keeps the number of the
  overlay that was there); on the X16 two more, three from another overlay,
  and a call out of an overlay into the main program two more there.  Code
  in an overlay that calls itself is a plain call and costs nothing extra;
  recursion that goes through another overlay at every level pays those
  bytes and the copies each time.

The details:

Within an overlay: nothing more than any call.  From an overlay into the
main program or the library: the same on the C64, the C128 and the MEGA65;
on the X16 the bank changes hands on the way out and back, through a stub
in main memory of nine bytes for each subroutine that an overlay calls
(routines of the ROM are called as they are).

Into an overlay from outside it:

- on the X16, a dozen instructions that choose the bank, call, and put back
  the bank that was there: about twice a plain call.  In main memory each
  subroutine that is called from outside its overlay takes nine bytes, and
  each overlay 18 more once;
- on the GameTank the same (nine bytes in the fixed bank for each such
  subroutine, 18 for each bank that has any), but choosing a bank there is
  a subroutine of some fifty instructions (the bank's number goes out a bit
  at a time), and it runs twice for a call;
- on the C64, the C128 and the MEGA65, about twice a plain call when the
  overlay is in the window already, and a copy of the overlay's code (as
  many bytes as it has) when another one is.  After the call the overlay
  whose code waits for it is brought back; when the caller is the main
  program and no overlay waits further up, nothing is.  With a C64
  Ultimate or an Ultimate 64 in turbo the copies weigh more: the REU's
  transfer does not get faster with the processor (measured there at 64
  MHz: about 1 ms for 3.8 KB, against 4.8 ms at 1 MHz), so a call that
  copies costs many times one that does not.

Measured, 20,000 calls of a subroutine that adds one to a byte, in jiffies:

| | plain call | into an overlay that is there | 4,000 calls, two overlays in turn |
|---|---|---|---|
| X16 | 8 | 17 | 4 |
| C64 with an REU | 76 | 150 | 72 |
| C128 with an REU | 77 | 156 | 74 |

On the Spectrum 128 a call into an overlay goes through one routine in main
memory that chooses the bank, calls and chooses the old bank again: some
600 clock cycles more than a plain call.  Each subroutine that is called
from outside its overlay takes six bytes in main memory (six more when it
is also called with arguments in registers, which most are), and the
routine 61 once, with a table of three bytes for each overlay.  The same 20,000 calls on a +2 in MAME, in 50ths of a
second: 39 plain, 211 into an overlay; 4,000 calls of two overlays in turn
take 40, the same for each call, because the main program's bank comes
back in between anyway.

On the Model 4 the same routine asks the DOS for the bank each way (two
supervisor calls a call into an overlay), which is slower still; it was not
timed.  A stub is six bytes, the routine 52.

## When it does not work

| What you see | What it means |
|---|---|
| "This needs a Spectrum 128" (ZX Spectrum) | a 48K machine, or a 128 in its 48K mode: there are no banks |
| "This program needs the memory banks of a 128K machine, free" (Model 4) | a machine of 64 KB, or a bank is in use (a memory disk) |
| "This program's overlay files (/OV1, /OV2) are not on the disks" (Model 4) | `NAME/OV1` and `NAME/OV2` are not on a disk beside `NAME/CMD`, or the program was started by the emulator from a file of the host |
| "the main program and its variables reach the overlays' memory by ... bytes" when building (ZX Spectrum) | they have to end below $c000: move code into an overlay |
| "this machine has no overlay 6" when building (ZX Spectrum) | its overlays are 1 to 5 |
| `?cannot load the program's file` (X16), and a question for its name | the loader did not find `name.non` in the current directory, the `-ovpath` directories or the root of the device it was loaded from: type where it is, or nothing to give up.  With `(one that was found is of another build)`: a file of that name was there, but it belongs to another build of the program; copy the `.non` that was written with this `.prg` |
| `?cannot load the program's overlays` (C64, C128, MEGA65) | the same, at the first call into an overlay: the file is not in the current directory (nor, on the C64 and the C128, in the root of the disk), or it ends too early.  The name is the one the build wrote (`-o other.prg` gives `other.non`): a `.non` file that was renamed afterwards is not found |
| `press a key` after one of these messages (C64, C128, MEGA65) | the program is one without `%zeropage basicsafe`, which cannot go back to BASIC: after the key the machine is reset.  (A `basicsafe` program goes back to BASIC, and can be `RUN` again when the file is there) |
| `?mismatch` before that message (C64, C128) | a file of that name was read, but it is not this program's: of another build, or not an overlay file at all.  Copy the `.non` that was written with this `.prg` |
| `?overlays need a ram expansion unit` (C64, C128) | no REU answers |
| `?reu full: kept data where overlays go` (C64, C128) | the REU's catalog has data that a program asked to be kept (`xmem.keep`) where this program's overlays belong.  Release them with the program that keeps them, or start with an empty REU |
| "overlay n is too large by ... bytes" when building | more code than the window holds |
| "a subroutine in an overlay cannot be an interrupt handler" when building | its address is given to something with `irq` or `nmi` in its name |
| "warning: assembly in ... names ..., which is in overlay n" when building | a `jsr` or `jmp` in assembly to a subroutine that is in another overlay |
| "warning: overlay n has nothing in it" when building | nothing in the program calls a subroutine of that overlay, so it has no code (the program is still built as one with overlays) |
| "Program too long" when building | the main program reaches the window; on the C64, C128 and MEGA65 it ends below it |

## Trying it in an emulator

The emulator has to find `name.non` as a file on the drive the program is
loaded from.

```
cd build
x16emu -prg game.prg -run

x64sc -reu -reusize 512 -devicebackend8 1 -fs8 . +drive8truedrive -trapdevice8 game.prg

c1541 -format "game,p8" d81 game.d81 -write game.non game.non
xmega65 -8 game.d81 -prg game.prg
```

(`x128` takes the same options as `x64sc`.)

On a real C64 with an REU, or a C64 Ultimate / Ultimate 64 with its REU
switched on: both files on one disk (or disk image, mounted as a drive),
and the program loaded from it.  A program that is put into memory another
way (the Ultimate's `run_prg` over its network interface) reads `name.non`
from the device in `$ba`, which that way of starting sets to 8: mount the
image with the file as drive 8.

A Spectrum's tape file needs an emulator that is set to a 128, a +2 or a +3
and loads the tape as the machine would (not one that puts the first block
into memory itself): the program reads the rest of the tape.  In MAME:

```
mame specpls2 -cassette game.tap
```

and ENTER at the menu (the tape loader), then start the tape.

## What is not there yet

- An overlay larger than its window, and a window of another size than the
  target file gives.
- The compiler's own runtime in an overlay (`prog8_lib`, `prog8_math`,
  `sys`, `floats`: its code calls them by name).  Other library blocks can
  go where `-overlayinfo` says yes, and so can a library of your own.
- An entry for the overlays in the REU's catalog (they are found by their
  bytes, not by an entry).
- A check that the REU is large enough for the number of overlays (the
  MEGA65 has room for sixteen, and a higher number is an error).
- Overlays in an IR file (`-ir` does not write the directive).
- On the Z80, any machine but the Spectrum 128 and the Model 4;
  `-overlayinfo`.
