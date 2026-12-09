# Design: a keyboard scanner in the library

Status: the shared part, the C64's device and the tests of both are built
(`keyboard`, `lib/docs/keyboard.md`, `make keycheck`), and the C64's was
tried by hand on a C64 Ultimate.  The other machines are to come.  This page is for working on the library and is not installed.

## Why

A program that reads keys through the KERNAL gets one key at a time, with
the modifiers read when the key is taken from the buffer and not when it
was pressed, the two shift keys as one, some keys never (CTRL-S on the C128
and the MEGA65), and others as codes that say nothing of the key (C= with a
letter is a graphics character, CTRL with one an editing code).  A text UI
needs more, and so does a game.  One scanner in the library, which a
program turns on, gives every program the same.

## What is settled

- **Two parts.**  A small device module for each machine (`keyboard_device`,
  block `kdev`) reads the hardware into a few bytes, one bit a key, and has
  the machine's tables.  A shared module (`shared_keyboard.p8`, block
  `keyboard`) makes events of what changed between two scans.  The shared
  part touches no hardware, so it is tested with a device that is given its
  matrix by the test: on the host and in an emulator, with modifiers,
  several keys, ghosting and repeat, none of which an emulator's "type this
  text" can do.
- **An event is three things**: what the key types (the KERNAL's code, in
  the program's encoding), which key it is (the same key without
  modifiers: C= with X is `x`), and the modifiers that were held when it
  went down.  The key's place in the matrix is a fourth, for games and
  layouts.
- **The modifiers** are C64 OS's bits: left shift 1, C= 2, CTRL 4, right
  shift 8; then ALT 16 where there is one.
- **While it is on it replaces the KERNAL's scan**: the interrupt still
  counts the clock and reads STOP, but the keyboard is read once.  Off, the
  KERNAL's keyboard is as it was.
- **A key that a scan cannot be sure of gives no event.**  Three keys at the
  corners of a rectangle of the matrix make the fourth look pressed; a scan
  that has such a rectangle is left out (`keyboard.ghosted` says so), and
  so is one during which a joystick in port 1 pulls the same lines.
- **Order**: the C64; then the VIC-20 and the C128, which are of the same
  family; then the Commander X16 and the MEGA65, where the machine does
  most of it; the Plus/4, the PET and the F256 later.

## The device module

```prog8
kdev {
    const ubyte ROWS            ; bytes of matrix: 8 on the C64
    const ubyte MODS            ; how many modifier keys
    ubyte[] mod_code            ; where each is in the matrix (row * 8 + bit)
    ubyte[] mod_bit             ; and its bit in the modifiers
    sub read(uword matrix) -> bool      ; fills ROWS bytes, a bit set for a key that is down;
                                        ; false when the scan cannot be trusted (a joystick)
    sub key_of(ubyte code) -> ubyte             ; which key
    sub typed_of(ubyte code, ubyte mods) -> ubyte   ; what it types (0: nothing)
    sub hook()                  ; the interrupt calls keyboard.step() from now on
    sub unhook()
}
```

On the C64, the VIC-20 and the C128 the tables are the KERNAL's own, in the
ROM: the scanner counts the keys as the KERNAL does, so the ROM's four
tables (plain, shift, C=, CTRL) answer `typed_of`, and the plain one
`key_of`.  That is what keeps the module small.

## The shared module

`step()`, once a scan (from the interrupt):

1. `kdev.read()`.  Not trusted: nothing happens.
2. The same as the last scan: only the repeat counts.
3. A rectangle in it: `ghosted`, and nothing else happens.
4. The modifiers of this scan; then every key that is down and was not
   becomes an event with them, in a queue of 16.  The key pressed last is
   the one that repeats.

Repeat: the key pressed last, while it is held, after `repeat_delay` scans
and then every `repeat_rate`; which keys repeat is `repeat_keys` (none, the
KERNAL's own few, all).  A repeated key is an event like the first, with
the modifiers of that moment.

`get()` takes an event out of the queue and only then asks the device what
the key is and what it types: the interrupt does no table work.

## What the sources at hand do, and what is taken from them

Two published C64 scanners were read (a three-key rollover patch of the
KERNAL from a magazine of 1993, and a polled routine for games).  Nothing of
their code is used.  The techniques are common ones:

- all rows selected first: nothing down, nothing to scan;
- the joystick looked for before and after the scan (no row selected: what
  is low then is not a key);
- a row read until two reads agree;
- the modifiers taken out of the matrix before the keys are looked at.

What neither has: events with their modifiers, the key apart from what it
types, the two shifts apart (one merges them), a test for a rectangle (one
counts keys, which refuses four that are fine), turning off.

## Not decided or not there yet

- The C128's three more rows (`$d02f`) and CAPS LOCK; the VIC-20's VIA.
- The X16 (the KERNAL's key handler vector gives key down and key up) and
  the MEGA65 (its matrix at `$d613`/`$d614`, as the user's own routine
  reads it, or the typed-key queue at `$d610`).
- A program with an interrupt handler of its own calls `keyboard.step()`
  from it; `on()` is for the others.
- Layouts other than the machine's.
