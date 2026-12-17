# Design: one library for the REU and other extended memory

Status: steps 1 and 2 of "Order of work" are built, and of step 3 the
stream (`xstream`) and the stack of rectangles (`xrects`): the driver (`reu`,
`lib/docs/reu.md`), the catalog and the regions (`xmem`, `lib/docs/xmem.md`),
the compiler's part and `tools/reucat.py`; `make reucheck` runs them.  The
rest is a proposal.  Where what was built differs from the text below, the
library's documents are right: the routine for a kept region's length is
`xmem.set_used`, a failed reservation returns 0, and the overlays' entry in
the catalog (entry 0) is not written yet (step 4).  Also built, after the
first libraries tried it: `xmem` on every other machine as a module that
says no, and `xmem.OVERLAYS`, a constant for "this program needs the REU
anyway" (the compiler's `p8c_build.OVERLAYS`).  And of step 5: `xmem` is
split into the part that every machine shares (`lib/common/shared_xmem.p8`:
catalog, regions) and a device module for each machine (`xmem_device`,
block `xdev`: finding the memory, the copies, where the area starts, what
lies before the scratch regions, the words of `require()`); the REU is one
device and the Commander X16's banked RAM another.  The cache of pages
(`xpages`) is built, after the editor's `pagemem`: slots where memory is
copied, in place where it is mapped.  A device also says how many entries
its catalog has (`xdev.SLOTS`: 126 in `$1000` bytes) and whether overlays
can be in its memory (`xdev.OVERLAYS`), since the Picocomputer 6502's XRAM
is a device too: 64 KB in all, so its catalog is two pages with 13 names,
and its overlays are files in the ROM.  There an `xmem` address is the far
address of the byte (`$10000` up), and the regions are also what the video
and the sound chips are pointed at.  This page is for working on the
compiler and its library and is not installed.

## Why

On a C64 or C128 the RAM Expansion Unit has several users that know nothing
of each other: the compiler's overlays, an editor's text and its recovery
after a reset, a text UI library's saved screens, a network library's
downloads.  Each is fine alone.  In one program, or in two programs run one
after the other, they overwrite each other, because nobody owns the REU's
address space and nobody owns its registers.  A program that is all of them
at once (an editor with overlays, windows and a network connection) needs
one place that does.

## What is settled

- A **header block** with a catalog at the start of the area the library
  uses; overlays come after it, not at address 0.
- The area starts at REU address **0, or at $080000 (512 KB)** so that the
  first 512 KB are left to programs of the time that know no more than that.
  With no catalog found, the start is $080000 on an REU of **2 MB or more**
  and 0 on a smaller one; a target file can fix it.
- Whoever finds a valid catalog at either place uses that one.

## What is proposed and still open

- Scratch regions are reserved when the program runs (a call in each
  library's start-up code), not laid out by the compiler.  See "Regions".
- The order of the work, at the end.

## The memory map

`base` is 0 or $080000.

| From | What |
|---|---|
| `base` + $0000 | the header block, 4 KB: the catalog |
| `base` + $1000 | the program's overlays, $1000 bytes each (overlay n at `base` + n * $1000) |
| behind the last overlay, upwards | scratch regions |
| the REU's end, downwards | persistent regions |

Scratch and persistent regions grow towards each other; a reservation that
would make them meet fails.

## Layers

**1. The driver** (`reu`: C64 and C128).

- Finds the REU and its size without changing its memory: a marker swapped
  into bank 1, 2, 4 ... and swapped back (the method of the editor's
  `reu.detect()`).
- One transfer routine that everything goes through.  It writes every
  register the transfer depends on (both addresses, the length, the address
  control register, the interrupt mask) and the command, with interrupts
  off from the first write to the command.  There is no "set the address
  now, transfer later".
- Stash, fetch, swap and verify, either address fixed for fills and ports.
  A copy is split at the 16-bit length and at the end of a 64 KB REU bank
  (whether a transfer runs on into the next bank differs between the real
  units, VICE and the Ultimate).
- Rectangles: rows of `width` bytes, `stride` apart in main memory, to or
  from consecutive bytes in the REU (a screen's characters, then its
  colours).
- The main memory side is what the processor sees.  I/O is always in (the
  REU's registers are I/O), so $d000-$dfff is the chips and colour RAM; a
  flag banks the ROMs out for a copy from or to the RAM under them.
- An NMI routine that uses the REU saves and restores its registers: NMIs
  cannot be held off.

**2. The catalog and the regions.**  See below.

**3. Containers**, written on the copies only, so that they work on every
backend:

| Container | For |
|---|---|
| stream | bytes appended and read at a position, more than 64 KB: a download, an editor's yank buffer and undo log |
| ring | a stream whose front is dropped as it is read; one reader and one writer, safe against each other |
| stack of rectangles | the screen under menus and dialogs |
| page cache | pages of a fixed size with a few slots in main memory, the least recently used written back: an editor's text, a text view |
| file to region, region to file | through a buffer in main memory, with `diskio` |

## The catalog

In the header block, not at its first bytes (a program that looks for an
REU by writing to the start of each bank would hit them): a signature, a
version, the area's `base`, the lowest address of a persistent region (the
`floor`), the number of entries and a checksum.  Then the entries:

| Field | |
|---|---|
| name | of the region, as its owner gave it |
| owner | the library or the program |
| address, size | in the REU |
| used | how many bytes are in it (a stream's length) |
| kind | scratch, persistent, overlays |
| id | a build or format number, for the owner to tell whether it knows the contents |
| checksum | of a persistent region's contents, when its owner keeps one |

*As built* (`lib/common/shared_xmem.p8`, `tools/reucat.py`): the header is 16
bytes at offset $10 of the area: "P8XM", the version (1), the area's 64 KB
bank, two bytes of 0, the floor (4 bytes), two of 0, and a checksum (2: the
sum of the 14 bytes before it and $a55a).  The entries are 32 bytes each
from offset $40, 126 of them: the name (12, padded with 0), the address
(4), the size (4), the bytes used (4), the id (2), the kind (1: 0 free, 1
scratch, 2 kept, 3 the overlays), three bytes of 0, and a checksum (2, as
the header's, of the 30 bytes before it).  There is no owner and no
checksum of a region's contents.  Addresses and sizes are multiples of 256.

Entry 0 is the program's overlays, at a fixed place so that the compiler's
own code reads it without a search.

The catalog is also the report of who uses what: a script on the host reads
it out of an REU image (VICE's, the Ultimate's) and takes a region out by
name.

## Regions

```prog8
long at = xmem.reserve("uilib_save", 16384)        ; scratch: this run's
long at = xmem.keep("p8vi_text", 65536)            ; persistent: found again, or made
bool there = xmem.find("download")                 ; a persistent region of an earlier program
xmem.release("download")
```

- **Scratch** regions are the program's for this run.  A program's start
  drops the scratch entries it finds and reserves its own, upwards from the
  end of its overlays.  The address is a variable.  It is written to the
  REU's registers at every transfer anyway, so a constant would save next to
  nothing, and nothing in the language has to change: a library reserves
  under its own name and need not know who else does.
- **Persistent** regions stay until they are released: over a reset, and
  over another program's run.  They are found by name, wherever they are.
- Nothing is freed in any other way: a region is released whole.
- `xmem.present()`, `xmem.size_kb()`, and `xmem.require()`, which prints
  the one standard message (`this program needs an REU of at least 128 KB`,
  from what was reserved) for the programs that would stop there.  The
  library itself never stops a program: a reservation that fails returns
  that, and its caller decides (stop, do without, return an error).

### A program's start

1. Find the REU and its size.  Nothing is written.
2. Look for a catalog at $080000 and at 0.  A valid one gives `base`;
   without one `base` is chosen and an empty catalog is written at the
   first reservation, not before.
3. Persistent regions are left where they are.  Scratch entries are
   dropped.
4. The libraries reserve.  Only now is anything overwritten, and never a
   persistent region.

So an editor's text waits for its `:recover` whatever else the program
loads first.

## The compiler's part

`overlay_reu.asm` is in every program with overlays and has to stay small.
What changes:

- Overlays are at `base` + n * $1000.  With the target file's
  `overlay_store` as `auto`, the code looks whether bank 8 is there and
  whether the REU has 2 MB (some 30 bytes); a number there is used as it
  is.
- A symbol for where the overlays end, which the library reads.  It is 0
  in a program without overlays.
- The same rule for the registers as the driver: all of them, interrupts
  off.  (Today: all of them, interrupts on.)
- The loader reads the catalog's start and entry 0.  When the catalog's
  `floor` is below the overlays' end it does not load, and says that the
  REU is full.  When entry 0 has the program's name and build id (a
  checksum of the `.non` file, which the compiler writes into the program),
  the overlays are there already and the file is not read: after the first
  run a program starts at once, and an REU image can come with the overlays
  in it.  After loading, it writes entry 0.

A program with overlays that does not import the library works as before,
and leaves a catalog that the next program can use.

## Other machines

The containers and the regions need copies between main memory and a long
address, and nothing else of the REU.  `xmem` is that interface; the REU is
one thing behind it.

| Machine | Behind `xmem` |
|---|---|
| C64, C128 | the REU |
| Commander X16 | banked RAM; a page can also be used in place |
| MEGA65 | attic RAM, by DMA |
| C128 with 80 columns | for the screen's own data, the VDC's RAM: the REU does not reach it.  A second, small backend for that one use, not part of the catalog |
| a target without any | a module whose `xmem.AVAILABLE` is false, so that code written `if xmem.AVAILABLE and ...` folds away.  *Built:* `lib/common/xmem.p8`, which every target but the C64 and the C128 gets for now |

The 8 KB window at $a000 that imitates the X16's RAM banks on a C64 is a
user like any other: it reserves a region and counts its banks from there.

## What does not go together, and how it is settled

| | |
|---|---|
| REU address 0 was the overlays', an editor's recovery headers' and the imitated bank 0's | the header block; everything else has an entry |
| "nothing writes before the recovery check" against loading overlays and libraries starting | the order under "A program's start" |
| addresses known when compiling against data that a later build must find | scratch and persistent regions |
| stop without an REU, run without one, or return an error | the program decides; the library reports |
| a transfer set up by the main program, another one in between (an overlay's fetch, an interrupt) | every transfer whole, interrupts off |
| programs that know 512 KB | `base` at $080000 on a large REU.  This keeps them from addressing our data; one that looks for the REU by writing into every bank still damages a byte or two in each, which the checksums show.  Which programs do that has to be tried |

## Not part of this

- A record of open network sockets stays in main memory: it has to be gone
  after a reset, and the REU's contents are not.
- Allocation that frees in any order.

## To be tried before anything depends on it

- A transfer from the Ultimate's network data port straight into the REU
  (the main memory address fixed).
- Loading a file into the REU through the Ultimate's own DOS interface,
  which would also make an overlay program's first start fast.
- What the 512 KB programs of interest do to a 16 MB REU that has a known
  pattern in it.

## Order of work

1. The driver, with tests in VICE for every REU size from 128 KB to 16 MB
   and without one.  *Done.*  (That the REU keeps its memory over a reset
   is the machine's doing and is not tested here; the editor's tests have
   it.)
2. The catalog and the regions, the compiler's part, and the host script
   that reads a catalog out of an image.  *Done.*
3. The containers, each as the first library needs it: the stack of
   rectangles and the stream first.  *Those two are done* (`xrects`,
   `xstream`); the ring, the page cache and the copies between a file and
   a region are not.
4. Overlays found in the REU without reading the file.  *Done*, another
   way than "The compiler's part" has it: not by an entry in the catalog
   but by the overlays' bytes.  p8c assembles the overlays first, makes a
   16-bit number of their bytes and assembles the main program with it
   (`p8_overlay_id`); the support code adds up what is at the overlays'
   places before it reads the file.  That also notices an REU that
   something else wrote into, which an entry would not, and needs no
   catalog.  Entry 0 is still not written.
5. The X16 and the MEGA65 behind the same interface; the VDC.  *The X16,
   the MEGA65 (attic RAM) and the C128's RAM bank 1 (when there is no REU)
   are done.*  Still to come, each a device module after what the editor
   (p8vi) does on that machine: the Atari 130XE's banks, the Apple II's
   auxiliary memory, the TRS-80 Model 4's second 64 KB; the MEGA65's chip
   RAM where there is no attic RAM.  `xmem` was made smaller once: it
   counts in pieces of 256 bytes, 16 bits inside, and reads its two buffers
   by constant index; with `xpages` it was 4.6 KB of a C64 program, where it
   had been 5.7.  Then (2026-12-09) the catalog's inside (header, entries,
   checksums, the search by name) and the page cache's slots went into
   6502 assembly: the same program 4,179 -> 3,049 bytes on the C64, 4,361
   -> 3,540 on the C128, 3,566 -> 2,854 on the X16, 5,907 -> 4,736 on the
   MEGA65.  For that a device has a second way in besides `stash` and
   `fetch` with their arguments: `io_main`, `io_at` and `io_count` are
   variables of the device, and `io_stash()` and `io_fetch()` copy what
   they say (the REU's device puts them straight into the REC's
   registers).  The assembly is the only version: every machine with a
   device has a 6502, and a device for one that has not (the Model 4)
   needs these routines in Prog8 again, as they were until
   `lib` commit 3b1970b.  A try in the compiler instead (a variable that
   is only an argument loaded at the call, not before the other
   arguments) saved 16 bytes here and nothing over 96 test programs, and
   was dropped.
