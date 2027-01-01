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

This is the first stage: **a program of one bank**, 8 KB for its code, its
data and its variables.  p8c stops with an error at a larger one.  Programs of
several banks are planned (see the end).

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
  have no place to go), and `cx16.r0`-`r15` are in the program's bank.
- The library's scratch cells (`P8ZP_SCRATCH_...`) are in the direct page at
  `$20`-`$27`.  In assembly of your own, use them only with the direct page's
  addressing modes (`lda P8ZP_SCRATCH_W1`, `lda (P8ZP_SCRATCH_W1),y`): the
  assembler turns `lda P8ZP_SCRATCH_W1,y` or `jmp (P8ZP_SCRATCH_W1)` into an
  absolute address in page 0, which is the kernel's memory.
  `tools/dpcheck.py` finds such instructions in a listing (`p8c -asmlist`).
- `$00`-`$0f` of the direct page are the arguments of system calls and
  `$10`-`$1f` the system's scratch.  `$28`-`$7f` are free for a program's own
  assembly; `$80`-`$ff` hold the argument string at the start.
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

## Testing

`make slatecmp` builds the test programs for the host and for Slate, starts
the second from a card in Slate's terminal in x16emu, and compares what they
print.  It needs a checkout of Slate with its ROM built and the emulator with
Slate's test patch: `SLATE_SRC` and `SLATE_EMU` name them.
`tools/slaterun.py program.app ...` runs programs the same way and prints
their output.

## Not there yet

- **Programs of several banks.**  The plan, agreed with Slate: overlays are
  more banks at `$a000`; what more than one bank needs (variables, strings
  that cross banks) is in low memory that the program asks the system for at
  its start (`slate.memory_get`) and then adjusts its own code to, from a list
  of the places that p8c writes; the routines that several banks call are in
  each of them at the same address.
- Routines in Slate's ROM for what the library does itself now (printing
  numbers, for one), as system calls.
- `diskio`, floats.
