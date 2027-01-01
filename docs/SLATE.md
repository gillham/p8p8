# Programs for Slate

`-target slate` builds a program for Slate (Shale, the kernel, and Slate, the
windows): an operating system for the Commander X16 with a 65816 that replaces
the machine's ROM.  The target is p8p8's own; upstream has none.

```
p8c -target slate hello.p8        # hello.app
```

The file is the system's `NAME.APP`: copy it to the card and start it with
`run HELLO.APP` in Slate's shell, or from the filer.  p8c writes the whole
file, header included; no tool of Slate's is needed.

A program without overlays is **one bank**: 8 KB for its code, its data and
its variables, and p8c stops with an error at a larger one.  A program with
overlays has **several banks**; that part is an experiment (see below).

## What a program is

- It is loaded at `$a000` into a RAM bank of its own and runs in the 65816's
  native mode, from start to end.  Memory that the file does not fill is zero.
- It names no hardware address.  Everything goes through system calls: the
  module `slate` has them.
- `main.start` returning, or `sys.exit(code)`, ends it; the system closes its
  files and windows and frees its memory.
- There are no floats.

### The header

A block `slateapp` says what the file's header tells the system (all of it
optional):

```
slateapp {
    %option force_output
    %asm {{
title = "My program"    ; up to 11 characters; default "Prog8"
gui = 1                 ; it opens windows (and has no input and output then)
path = 1                ; its argument is a file: it gets the full path
icon = 7                ; 1 + one of slate.ICON_..., 0 for none
system = 5              ; the system version it needs, default 1
    }}
}
```

### The direct page

A task's direct page is its own, somewhere in low memory, and **not page 0**.
So:

- No variable of the program is put in the zero page (`@zp` and `@requirezp`
  have no place to go).  `cx16.r0`-`r15` are in the direct page, at
  `$28`-`$47`: their address is not one that can be kept in a pointer.
- The library's scratch cells (`P8ZP_SCRATCH_...`) are in the direct page at
  `$20`-`$27`.  In assembly of your own, use them only with the direct page's
  addressing modes (`lda P8ZP_SCRATCH_W1`, `lda (P8ZP_SCRATCH_W1),y`): the
  assembler turns `lda P8ZP_SCRATCH_W1,y` or `jmp (P8ZP_SCRATCH_W1)` into an
  absolute address in page 0, which is the kernel's memory.
  `tools/dpcheck.py` finds such instructions in a listing (`p8c -asmlist`).
- `$00`-`$0f` of the direct page are the arguments of system calls and
  `$10`-`$1f` the system's scratch.  `$48`-`$4f` are the library's, for calls
  between banks.  `$50`-`$7f` are free for a program's own assembly;
  `$80`-`$ff` hold the argument string at the start.
- The stack is the task's too, 768 bytes, and not page 1.

## Text: `textio`

`txt.print` and the others write to the program's output (handle 1), and
`txt.input_chars`, `txt.chrin` and `txt.waitkey` read its input (handle 0):
the terminal when the program is started there, or a file or a pipe
(`run PROG.APP < IN.TXT | wc`).  A program with `gui = 1` has neither.

A system call costs about 100 cycles, so what is printed is collected and
written at the end of each line, when 80 characters wait, before input is
read, in `sys.wait`, and when the program ends.  `txt.flush()` writes it at
any other moment.

The terminal understands an xterm's sequences, which `txt.plot`, `txt.cls`,
`txt.color` and so on send; it has four shades and no colours.  A line ends
with a line feed (`"\n"` is 10).  `txt.eof()` tells that the input has ended.

## System calls: `slate`

`%import slate` has a subroutine for each call of Slate's `include/swi.inc`,
with its constants.  That file describes the calls.

```
%import slate
%import textio

main {
    sub start() {
        bool failed
        ubyte handle
        uword got
        ubyte[64] buffer
        failed, handle = slate.open("sd:NOTES.TXT", slate.O_READ)
        if failed {
            txt.print("no such file\n")
            return
        }
        repeat {
            failed, got = slate.read(handle, &buffer, 64)
            if failed or got == 0
                break
            void slate.write(1, &buffer, got)
        }
        void slate.close(handle)
    }
}
```

- A call that can fail returns two values: whether it failed, and the result
  (the error's number, `slate.E_...`, when it failed).
- What swi.inc has in `r0`-`r7` is in `cx16.r0`-`cx16.r7`, also afterwards
  (`slate.time()`, `slate.next_rect()`); a second result that the system has
  in Y is in `cx16.r8`.
- `slate.swi(number, a)` is any call by its number.
- `slate.arguments()` is the string the program was started with.
- A pointer given to the system means what the program sees at that address:
  anything in the program is fine.

Every call copies `cx16.r0`-`r7` to the system and back, about 250 cycles
beside the system's own 100.

A program with a window waits for events with `slate.poll` and draws only in
answer to them (`tests/slate/window.p8` is a small one).

## The runtime library in ROM: `slate_rt` (a draft of Slate's)

Slate has routines for all programs in a ROM bank that is selected when a
program starts: arithmetic, numbers to text and back, memory, strings, and
text output through a block.  It is a draft: the addresses may change with a
ROM until Slate freezes a group.

`%import slate_rt` has the entries as constants (`rt.MUL16`, `rt.U16_DEC`...)
and `rt.entry(address, a)`, which calls one with 16-bit registers: X is
`cx16.r10`, Y is `cx16.r11`, `r0`-`r7` are `cx16.r0`-`r7`, and all are as the
library left them afterwards.  `rt.ready()` tells whether the ROM's library
is the draft the program was built for; a program that uses it says
`system = 6` in its block `slateapp`.

The module is made from Slate's `include/runtime.inc` by `tools/slatert.py`.
`tools/slatertgen.py` makes the tests `tests/slate/rt_*.p8`, with what each
entry must return worked out from its description and not taken from the
ROM.

**A program through the ROM.**  With `runtime = 1` in its block `slateapp`
(or `p8c -D p8_slate_runtime=1`, to try a program as it is) the library
itself uses the ROM: `textio` writes through the ROM's output block and prints
numbers with it, `conv` converts with it, and the multiplication and division
of words and longs are the ROM's.  Bytes are multiplied and divided in the
program as before: getting to 16-bit registers and back costs more than that
saves.  The program then needs system version 6, and its start code compares
the ROM's library with the draft it was built for: another one ends the
program with "the ROM has another runtime library" and `slate.E_VERSION`.

What it saves, in bytes of the `.app` (draft $8003): a program that prints
numbers or calculates with words gets 15 to 25 % smaller (`tests/conformance/
arith.p8` 3,803 to 3,054, `strlib.p8` 4,050 to 3,361, `tests/programs/
divmix.p8` 1,188 to 891); one that only prints text gets 48 bytes larger
(`hello` 293 to 341: the check and the output block's start).  In a program of
several banks it is the main program, which is in every bank, that shrinks.

Two things are not as without it: `conv.hex2uword` takes capital letters too,
and dividing a signed word or a long by 0 gives -1 (all ones), where the
library's own routines give no fixed value.

## Testing

`make slatecmp` builds the test programs for the host and for Slate, starts
the second from a card in Slate's terminal in x16emu, and compares what they
print.  It needs a checkout of Slate with its ROM built and the emulator with
Slate's test patch: `SLATE_SRC` and `SLATE_EMU` name them.
`tools/slaterun.py program.app ...` runs programs the same way and prints
their output.

## Several banks (experimental)

A block or a subroutine with `%overlay n` (docs/OVERLAYS.md has the language's
side) is in bank `n` of the program, 1 to 15.  The system loads all banks and
shows one at a time at `$a000`.

```
p8c -target slate -out build game.p8      # build/game.app, all banks in it
```

**What is where.**

- Every bank begins with the whole main program: everything that is not in
  an overlay, the library included.  The overlay's own code follows at the
  window, `$b000`.  So the main program and the library are there whichever
  bank is chosen and are called with a plain `jsr`, from anywhere.
- The split is fixed for now: the main program has up to 4 KB and each
  overlay up to 4 KB (`overlay_window_start` in the target file; a target file
  of your own can move it).  p8c says by how much either is too large.
- All variables, and the main program's strings and arrays, are in **low
  memory** that every bank sees.  The program asks the system for it when it
  starts (`SHL_SWI_MEMORY`), so such a program needs system version 5, which
  p8c writes into the header.  There is little of that memory for all
  programs together: `-meminfo` is not there yet for this, the assembler's
  symbols `p8_low_base` and `p8_low_end` in the listing tell how much a
  program takes.
- A string or an array of a block with `%option overlay_data` stays in its
  overlay, as on the other machines.

**How it starts.**  Nobody knows at build time where the low memory will be.
p8c assembles every bank three times, with that memory at three addresses,
and lists the bytes that differ: each is the high byte of an address in it
(the memory is whole pages, so low bytes never change).  The list is behind
each bank's code, one byte for each place.  The start code, in the first page
of every bank, gets the memory, adds the right page to each listed byte in
every bank, copies the initial values, and goes on to `main.start`.  A
program whose memory the system cannot give prints "not enough low memory"
and ends with `slate.E_MEMORY`.

p8c stops at an expression with the address of a variable that is more than
"address plus a constant" (`>variable * 2` in assembly of your own): such a
byte cannot be adjusted.

**What a call costs.**  A call into an overlay, from the main program or from
another overlay, goes through a few instructions in the main program that
put the bank that is there on the stack, choose the overlay's and come back:
about 50 cycles more than a plain call for an ordinary subroutine (80 for an
`asmsub`, whose flags are kept both ways).  Calls out of an overlay into the
main program or the library cost nothing more.

**Limits of the experiment.**

- The main program is in every bank, so the file grows by its size for each
  overlay, and a large main program must still fit its 4 KB; code belongs in
  overlays.
- An overlay number that no block uses still is a bank.
- Assembly of your own that keeps the address of a variable in a table of
  low and high bytes works (the high bytes are listed); arithmetic on high
  bytes does not.
- `-ovsmall`, `-meminfo` and `-map` have not been tried with this.

## Not there yet

- Routines in Slate's ROM for what the library does itself now (numbers to
  text, multiplication and division, strings): Slate is drafting a runtime
  library in a ROM bank that programs call with a plain `jsr`.  It also
  removes most of what is copied into every bank.
- Only what several banks use in low memory, and the main program in one
  bank only.
- `diskio`, floats.
