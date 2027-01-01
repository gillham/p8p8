# Changes

## Since 0.15.0

Level with upstream's master at ee87dea64 and the LLVM branch at 27c122221.

### Added
- **`-target slate`: programs for Slate,** the operating system for the
  Commander X16 with a 65816 that replaces its ROM.  `p8c` writes the
  system's `NAME.APP` itself, header and checksum included.  The program
  runs in native mode in one RAM bank (8 KB); `%import slate` has the
  system's calls (files, tasks, windows, the toolkit, low memory), and
  `textio` writes to the program's output and reads its input.  A task's
  direct page is not page 0 there: no variables go to the zero page, and
  `tools/dpcheck.py` finds assembly that reaches page 0 by mistake.
  `make slatecmp` runs the test programs under Slate in x16emu.
  docs/SLATE.md.
- **Slate: programs of several banks (experimental).**  A block with
  `%overlay n` is in bank n of the program's file.  Every bank has the main
  program and the library in front of the overlay, so only a call into an
  overlay changes the bank (about 50 cycles).  The variables are in low
  memory that the program asks the system for when it starts; p8c lists the
  places that depend on where that is, and the start code adjusts them.  The
  main program and each overlay have 4 KB for now.
- **Slate: the system's runtime library in ROM** (a draft of Slate's).
  `%import slate_rt` has its entries; with `runtime = 1` in the block
  `slateapp` the library prints, converts and does word and long arithmetic
  through it, which makes such programs 15 to 25 % smaller.
- **The endian helpers on every target**: `sys.bswap16`, `sys.bswap32`,
  `sys.read_le_uword`, `sys.read_be_uword`, `sys.read_le_long`,
  `sys.read_be_long`, `sys.bswap16_array` and `sys.bswap32_array`, as in
  upstream's library, also on the targets that are p8p8's own.
- Upstream's `sysargs` module (C64, Commander X16) and its other library
  changes: `strings.split` takes a pointer to the parts, the division
  routines for constants in `math.asm`.

### Changed
- **The 65816 in native mode: division and long arithmetic for 16-bit
  registers.**  A program that stays in native mode (the Commander X16 with
  `-cpu 65816`, the SNES, `f256flat`, Slate) gets its word division, long
  multiplication, long division and `conv.str_l` from routines that use the
  CPU's 16-bit registers (the library's `math816.asm`), with the arguments
  and results of the 6502's.  Measured with `tests/slatebench` on the X16 in
  x16emu: word division 46 % less time, signed 43 %, a loop with one long
  multiplication 52 %, with a long division 62 %, a long to decimal text
  82 %; the program is 172 bytes smaller.  An emulator is kinder to 16-bit
  code than the machine: expect somewhat less there.
- **Checks that upstream has gained**: `swap()` wants two values of the same
  type, and not strings; a pointer is not compared with a `uword` where
  pointers are wider than a word, without a cast; at most 16 return values,
  and on a 6502 no more than fit in the registers; a `for` loop's variable
  is not a struct field.  "repeat count cannot be negative" is worded as
  upstream's.
- **IR files are written as format 9**, upstream's current one; files of
  format 8 and 9 are read.  p8p8 does not write the new indexed memory
  reference.

### Fixed
- **F256: a program starts in 80 by 60 and leaves 80 by 60.**  Nothing set
  the screen mode at a program's start, although the library's variables
  (`txt.width()`) and its document said 80 by 60: after a program that was
  in 40 columns the next one was drawn for 80 columns on a screen of 40,
  and SuperBASIC's prompt too.  The start and the end of a program now
  clear the two doubling bits of `$d001`, for `f256` and `f256flat`.

## 0.15.0

Level with upstream's master at 660915201 and the LLVM branch at 14c683091,
as 0.14.0 is.

### Added
- **`-target f256flat`: the Foenix F256K2 and Jr2 with flat memory.**  The
  machines with a 65816 and a 2x core have their 2 MB of RAM at 24-bit
  addresses; with this target a long is such an address (`@(address)`,
  memory mapped variables and arrays, `peek` and `poke`), and `farmem` and
  `xmem` (1936 KB) use the CPU's block moves: no window at `$a000`, no DMA
  controller, a program as long as the memory below `$c000`. The library
  and the program file are `f256`'s. The program runs in the 65816's
  native mode with the compiler's 16-bit code: the kernel has no interrupt
  handler for that mode, so the library keeps the 65816's vectors in RAM
  and makes the kernel's calls in emulation mode, on the kernel as it is.
  **Overlays are banks of code**: `%overlay n` puts a block's code into
  bank n of the RAM (1 to 7, 64 KB each), a segment of the program's
  `.pgz`; nothing is switched, a call across banks is a long jump, and
  variables stay in the main program. There is no emulator of it; its tests ran on an F256K2
  with the core 02020113 (`make f256flathw`, and `make f256flatcmp`: 70
  test programs print what they print on the host). `native65816 = never`
  is new in a target's file, for a machine where native mode cannot be
  used.

- **65816 in native mode: `sys.memcopy` and `sys.memset` use the CPU's block
  move** (the Commander X16 with `-cpu 65816`, the SNES, `f256flat`). On an
  F256K2, 200 copies of 8000 bytes take 54 frames where they took 127, and
  400 fills 107 for 168. p8c tells the library's assembly which mode the
  program is in (`p8_native65816`, 1 or 0).
- **`f256flat`: `txt.print` writes a run of characters straight into the
  screen's two matrices**, at their long addresses, and the screen scrolls
  with a block move: 500 strings of 75 characters 10 frames for 28, 300
  scrolled lines 97 for 128, and the library is 850 bytes shorter.

- **Foenix F256: bitmap graphics.** `%import graphics` is the library's
  graphics module on a picture of 320 by 240 pixels in 256 colours
  (`plot`, `line`, `rect`, `fillrect`, `circle`, `disc`,
  `horizontal_line`, `vertical_line`, `clear_screen`, `pget`), with the
  text screen shown over it. `f256_video` is the video chip beyond the
  text screen: what is shown, the three layers, the bitmaps, the four
  palettes, the border. On `f256` and `f256flat` alike; the same test
  gives the same picture in MAME's F256K and on an F256K2.
- **Foenix F256: tile maps and sprites.** `f256_tiles`: the 8 tile sets
  and 3 tile maps (cells of 8 by 8 or 16 by 16, a cell at a time, a row,
  the whole map, scrolling by pixels); `f256_sprites`: the 64 sprites
  (pixels, size, layer, palette, position, shown or hidden). Their pixels
  and cells are in the RAM beyond 64 KB, by long address. With a 2x core
  the second 64 sprites are sprites 64 to 127.
- **Foenix F256: binary data in an overlay, by its address in the RAM.**
  A file included with `%asmbinary` in a block that has `%overlay n` is in
  that overlay's memory, and `xdev.overlay_address(n, &label)` gives the
  long that the video chip, `farmem` and `xmem` take: pictures, tile sets
  and maps of a program are part of its file and used where they are,
  without a copy. On `f256` (blocks of 8 KB) and `f256flat` (banks of
  64 KB) alike.
- **Foenix F256: sound.** `f256_sound`: the PSGs' tones by pitch, their
  noise and volume; the SIDs' and the OPL3's registers; and on an F256K2
  or Jr2 sampled sound through the codec (`pcm_start`, `pcm_room`,
  `pcm_put`, `pcm_stop`). `make f256sound` says what MAME's recording of
  the PSG test has in it.

### Changed
- **65816: a word index is in an index register.** In a program that is in
  native mode all along (the Commander X16 with `-cpu 65816`, `f256flat`,
  the SNES), `p[n]` with a `uword` variable `n` and a pointer in the zero
  page, and `@(address + n)`, are `rep #$10` / `ldy n` / `lda (p),y` /
  `sep #$10` and no longer a 16-bit addition first. An address that a
  16-bit run worked out (`p[n * 2]`) goes to the scratch pointer in one
  instruction, and the peephole passes know what the 16-bit code reads, so
  what was left around it for nothing is gone. On an X16 with a 65816: a
  sieve through a pointer 140 jiffies for 204 (168 as 65C02 code), a copy
  from pointer to pointer 107 for 170 (134). One difference to know:
  `p[n]` with `p + n` beyond `$ffff` is the next bank on this CPU, where
  the 6502's addition starts again at 0; an index that may be negative (a
  `word`) and `p[n-1]` are still an addition.

### Fixed

- **Picocomputer 6502: `textio`'s screen routines.**  The module still had the
  C64's code for the screen and the cursor, which named things this machine's
  library does not have: 18 of its subroutines did not assemble (`width`,
  `height`, `plot`, `column`, `setchr` among them), and `clear_screen` and
  `home` wrote PETSCII's codes.  What a terminal can do is there now, as ANSI
  sequences (`clear_screen`, `home`, `plot`, `column`, `color`, `rvs_on`,
  `rvs_off`, `setchr`, `setcc`; `width` and `height` give 80 and 30); what
  needs screen memory or the cursor's place is gone, so the compiler says so
  at the program's line (`lib/docs/rp6502_sdk.md`).

- **C64: a program that reaches beyond `$a000` did not start.**  The library's
  startup block came after the program's blocks, so in a program of more than
  about 38 KB it was under the BASIC ROM, which is in when the program starts,
  comes back in the middle of the startup (the Kernal's `IOINIT`) and is put
  back at the end: the program hung at its start, or did not get back to BASIC.
  The block is now written before the program's blocks, and so is the reset of
  a program that used the zero page (`startup_first` in the target's file;
  `make c64high`).  The reference compiler has the block at the end as well.
- **C64: a program with floats that reaches beyond `$a000` is an error.**  The
  BASIC ROM stays in for the float routines, so what is beyond that address
  cannot run; such a program was built without a word (`memtop_floats`).
- **Foenix F256: inverse text had the wrong colours.** `f256.inverse_mode`
  (`txt.rvs_on`) is the colour's two halves changed over; the library
  rotated them through the carry, so light blue on blue came out as `$2e`
  and not `$6e`.
- **`f256flat`: an interrupt during the kernel's own work in an
  interrupt** could stop the program: the kernel lets interrupts in again
  there, and the library had entered its handler in native mode. It enters
  in emulation mode now.

## 0.14.0

Level with upstream's master at 660915201 and the LLVM branch at 14c683091,
as 0.13.1 is.

### Added
- **`-ovsmall`: smaller ways into the overlays.** On the C64, the C128,
  the MEGA65 and the Picocomputer 6502 a subroutine called from outside its
  overlay had about 47 bytes of main memory for its way in; with the
  option it has 9, through code that all of them share (8 bytes for each
  overlay). A call into an overlay takes about 60 cycles longer (C64,
  measured). Without the option nothing changes.
- **Foenix F256: the library on the MicroKernel's events.** The kernel
  answers with events; `f256.poll()` takes them in one place and files
  them (a key buffer, the joysticks and the mouse in variables, the answer
  to a file request with the request), and everything that waits calls
  it, so nothing is lost while a program waits for a key or a file. A
  program can have every event too (`f256.on_event`). On top of it:
  `txt.waitkey`, `cbm.GETIN` (which no longer waits), `txt.input_chars`
  with what is typed shown; a complete `diskio` for the SD card (load and
  save, lines, seek, rename, delete, the directory, directories), which
  did not compile before; `sys.wait` and `sys.waitvsync` by the kernel's
  frame counter (they were a counting loop and nothing), `cbm.RDTIM`;
  `sys.entropy` from the random number register and the time of day. The
  kernel's whole argument block and its calls are there by the names of
  `api.asm`. The screen is cleared at the start. `lib/docs/f256_sdk.md`
  describes it. Run in MAME's F256K only. `f256.on_net` is the same
  hook for network packets alone, for a socket library.
- **Foenix F256: overlays.** `%overlay n` puts code into RAM block 7+n,
  8 KB that runs at `$a000`; the overlays are segments of the program's
  own `.pgz`, which the kernel's loader puts into their blocks, so there
  is no second file and no loader. Up to 56. `xmem` begins after them.
- **Foenix F256: `xmem` in all 2 MB.** On an F256K2 or a Jr.Jr. whose
  core reaches the RAM above 512 KB through the MMU (Wildbits 2x cores
  from 02020109 on), `xmem` has 1936 KB; it finds out by trying. Run on an
  F256K2 with the core 02020113.
- **Foenix F256: `xmem` and `farmem`.** `%import xmem` gives out the
  448 KB of RAM beyond the program's 64 KB by name (regions, `xstream`,
  `xrects`, `xpages`), through the MMU's slot at `$a000`; an address is
  the address in the RAM, which VICKY and the DMA controller take too.
  `farmem.copy` and `farmem.fill` use the DMA controller; a copy between
  an even and an odd address is the CPU's, since a 2 MB machine's
  controller gets that wrong. Run in MAME's F256K and on an F256K2.
- **Foenix F256: the C64's colours.** A program's start loads the C64's
  sixteen colours into the text palette, so a colour number no longer
  depends on what was loaded before (SuperBASIC's palette, or none), and
  the screen is light blue on blue (`f256.screen_color` was `$f2`). The
  screen is cleared in that colour: it was cleared in whatever the
  variable held before it had its value.
- **Foenix F256: the modifier keys and raw key codes.** `f256.poll()`
  follows Shift, Ctrl, Alt and the Foenix key (`f256.mod_keys`), and
  `f256.key_raw` and `f256.key_mods` belong to the key `key_get()` gave
  last. `diskio.f_eof()` and `diskio.list_is_dir` as the Picocomputer's
  library has them; a listing's pattern `""` is none.
- **Foenix F256: which machine.** `f256.machine()` tells the Jr., the
  Jr.Jr., the K and the K2 apart by the machine ID register,
  `f256.is_2x()` a core at twice the speed, and `f256.has_wifi()` and
  `f256.has_ethernet()` say what network hardware the machine has.
- **Foenix F256: the current directory and directories in listings**, for
  the MicroKernels of 2026 (`f256.has_chdir()` says whether the kernel is
  one): `diskio.chdir`, `diskio.curdir`, `list_filetype` is `"dir"` for a
  directory, `lf_start_list_dirs`, `lf_start_list_files` and
  `directory_dirs`/`directory_files` tell them apart, `f256.Chdir()` is
  the kernel's call. With an older kernel all of it says so and does
  nothing. Run in MAME's F256K with a kernel built from the source of
  August 2026 (`F256_KERNEL=2026 make f256cmp`). The registers of the
  F256K2's WizFi360 have names (`f256.WIFI_CTRL`, `f256.WIFI_DATA`); not
  tried.
- **`p8f256run`** (`tools/f256hw.py`): loads a program into a real Foenix
  F256 over its USB debug port with FoenixMgr (the Go tool or the Python
  one), and prints the text screen the program leaves when it ends.
  `lib/docs/f256_hardware.md` says how the machine is set up for it.
- **Foenix F256: `diskio.list_size`**, an entry's size in bytes; exact
  where the kernel gives it (`list_size_exact`, kernels from October
  2026), else the blocks times 256. Tried on an F256K2.
- **`make f256cmp`**: the test programs built for the F256 print in MAME's
  F256K what they print on the host (78 programs), with tests of the
  keys, the clock, events and the files on the SD card.
- **Plus/4: the keyboard scanner** (`%import keyboard`): keys as events
  with the modifiers of the moment, as on the C64. A joystick is not in
  its way. Tried by hand in VICE, not on a real machine.
- **Plus/4: `txt.size`, a `txt.bell` that sounds, `sys.die`,
  `cbm.IRQDFEND`** and the vectors `cbm.IESCLK`, `IESCPR`, `IESCEX`.
- **`-target plus4ram`: the Plus/4 with its ROMs switched out**, for a
  program that is too long for `plus4`: it has the memory up to `$fd00`
  (about 59 KB for 28). The library is the same: a call of the kernal goes
  through an entry in the RAM that selects the ROM for it, about 70 cycles
  more a call, and interrupts, the raster interrupt, the keyboard scanner
  and the disk work with the library above `$8000`. Not there: `PRIMM`, a
  BRK into the monitor, a handler put in `CINV` without the library. A
  machine without 64 KB says so. `make plus4ramcmp` is its run in VICE.
- **`make plus4cmp`**: the test programs built for the Plus/4 and run in
  VICE leave the text screen that they leave on the C64 (82 programs).

- `p8analyze overlays`: for a program that fits, `--suggest` lists what
  could leave main memory next, and `--free N` writes the `%overlay` lines
  for N bytes free.  `--cold NAME` and `--hot NAME` say what runs seldom
  (an error, a dialog) and what runs all the time; `@file` reads options
  from a file.  The report names the subroutines whose address is taken
  and where, the largest subroutines that have to stay, and of the strings
  that `%option overlay_data` would move, those that the code hands on.

- `p8analyze overlays`: four calls or more in a subroutine of which only
  one can run (a `when`'s arms) share its runs.  A call from main memory
  with an overlay waiting counts the runs that come by way of that overlay.
  The calls from main memory that may bring an overlay in each time, where
  another is used in between, are a list of their own and a cost of a move.
  `--overlay-margin N` (32) leaves room in the overlays.  A map of another
  build than the assembly is said.
- `-map` and `-overlayinfo`: a subroutine whose assembly installs a handler
  that is in its own code (the library's keyboard device on the C64, the
  VIC-20 and the X16) stays in main memory; it was said to be free to go.

### Fixed
- **The address of an array element in initial values.** `&array[3]` or
  `&&array[3]` in the initial values of a struct or of an array gave the
  address of the array's first element; it is the element's address now.
  An index that is not a constant, or an element of a split word array,
  is an error there.
- **6502: `pointer[constant]` with a constant of 256 or more** took the
  low byte of the constant (`buf[299]` was `buf[43]`), read and written,
  on every 6502 machine. So did a word that begins within 255 bytes of
  the pointer and ends beyond.
- **Foenix F256: an overlay called while one of `xmem`'s upper blocks was
  in the window** (a machine with 2 MB) ran whatever RAM has the
  overlay's number with that block's upper bits: a program hung there.
  The upper bits are kept and cleared with the block now.
- **Foenix F256: `sys.exit()`** returned to an address that was not on the
  stack any more; a program's end, by `sys.exit` too, now puts its own
  block back at `$a000` and starts the machine again itself.
- **Foenix F256: `txt.width()` and `txt.height()`** read two bytes of the
  zero page (an `lda` without `#`); they give the screen's size now, as
  `f256.set_screen_mode()` left it.
- `tests/f256run.sh` found a program's labels only when its name was an
  absolute path.
- `tests/f256run.lua` wrote a character three times when an interrupt came
  at the first instruction of `f256.chrout`: the screen was right, the
  test's record of it was not.
- Foenix F256: the numbers of the events `directory.DELETED`, `net.TCP`
  and `net.UDP` were wrong against the kernel's; the zero page given to
  programs reached into the scratch variables (`$e0-$e7`).
- **More than 16 source directories.** `-srcdirs` kept the first 16 and
  dropped the rest without a word, so a module in a later directory was
  "not found". The list has no limit now.
- **Plus/4: a program that reaches past `$8000` is refused.** It runs with
  the ROMs there, so what it wrote above `$8000` it did not read back;
  `memtop` was `$fc00` and such a program was built without a word.
- **Plus/4: `sys.set_rasterirq`, `sys.set_rasterline` and
  `sys.waitrasterline` did not assemble** (they named the C64's
  registers); they use the TED's now.
- **Plus/4: a handler of `sys.set_irq` ran twice a frame, and a raster
  line of `sys.set_rasterirq` lasted one interrupt** when the handler
  handed on to the kernal, whose own interrupt sets its two lines in turn
  (and the clock stood still, the interrupt being acknowledged first).
  The handler runs once a frame now, the line stays, the clock and the
  keyboard go on. The handlers end through the kernal's exit
  (`cbm.IRQDFEND`), which puts the selected ROM back.
- **Plus/4: colours are the C64's sixteen.** `plus4.color_table` has for
  each the TED's nearest colour (measured on VICE's palettes); ten to
  fifteen were other colours altogether, and `txt.color` took the
  machine's own. `txt.getclr` gives the number back that `txt.setclr`
  was given. The colours a program starts with are a little darker for it.
- **Plus/4: `plus4.banks()` wrote to `$01`**, which is the serial bus and
  the cassette there. It switches between the ROMs and the RAM below them
  now (1 and 0, what `plus4.getbanks()` gives), and a call into a bank
  uses that.
- **Plus/4: `txt.clear_screencolors` and `txt.setclr` with a colour above
  15** read past the colour table.
- **Plus/4: `cbm.SFDX`** was the quote flag's address, it is `$c6`;
  `cbm.NMINV` is gone (the machine has no NMI, the address was `IOPEN`);
  a program's end no longer sets the top of memory to `$fd00`, which was
  wrong on a C16.
- **Picocomputer 6502: `name.sym` left out the variables in the zero
  page**, which are most of a small program's: they are in it now.
- `p8analyze overlays --suggest` named strings and arrays in its
  `%overlay` lines for a block with `%option overlay_data`, which p8c
  refuses: the lines name subroutines and blocks only.
- `p8analyze overlays --suggest` left an overlay that was too big as it
  was built too big, also with empty overlays to use: its subroutines go
  to the others that have the room, the least cost for the bytes first
  (`relieved` in the JSON, with `suggested.overlays` for the sizes then).
- `p8analyze overlays` on the X16 and for a cartridge saw no call from one
  overlay into another and none out of an overlay, so its lists were
  short there and a way in counted 36 bytes where it has 9: it counts the
  three kinds of way now, with their bytes from the map.
- `p8analyze overlays` gave a call from main memory a row for each overlay
  that waits; it is one row now, and marked in the list of calls from main
  memory too.

### Changed
- **Foenix F256: a key that stays down repeats.** The kernel reports a
  key once; `f256.poll()` now gives it again after half a second and then
  every three frames, SuperBASIC's times, so `txt.waitkey`, `cbm.GETIN`
  and `txt.input_chars` have key repeat. `f256.key_repeat = false` turns
  it off; the function keys and the modifiers do not repeat.
- **Foenix F256: the program file is named `.pgz`.** `p8c -target f256
  prog.p8` wrote `prog.bin` (a `.pgz` by its contents), which the kernel's
  `pexec` does not take under that name. `-o` gives another name as before.

## 0.13.1

Level with upstream's master at 660915201 and the LLVM branch at 14c683091.

### Changed

- The library's copy of upstream's is that of 2026-12-16.  With it come
  `floats.parse` in plain Prog8 for the Commodore machines and the X16 (no
  ROM routine: it works on an X16 with a ROM before R47 too), the Amigas'
  `izx` module, and on the 68000 machines `strings.find`,
  `strings.startswith`, `strings.endswith` and `math.atan2`, which 0.13.0
  did not have.
- `xmem`: a device file of a program's own (`xmem_device.p8`) needs two
  more lines, `const bool OVERLAYS` and `const ubyte SLOTS` (true and 126
  as the library's devices for the Commodore machines have them).

### Added

- 6502: the signed `divmod()` (`q, r = divmod(-7, 3)` gives -2 and -1) and
  the remainder of two `long` values, as upstream has them since 14.1.  The
  quotient is cut off towards zero and the remainder has the sign of the
  first number, on every target.  (The remainder of a `byte` and a `word`
  with a sign was there already.)

- Picocomputer 6502: `xmem`, the extended memory by name, on XRAM.  A
  program and its libraries ask for their parts of XRAM (a screen's cells,
  a config, a palette, a buffer) instead of agreeing on numbers, and a kept
  region is found by the next program.  The catalog is 512 bytes there;
  `xdev.start` leaves the XRAM below an address alone.  `xstream`, `xrects`
  and `xpages` work on it.
- Picocomputer 6502: `rp6502_vga.font_glyph` puts a glyph into a font in
  XRAM, and `rp6502_sound.psg_volume` changes how loud a held note is.
- Picocomputer 6502: `p8c` writes `name.sym` beside the ROM file, the
  program's names with their addresses as the machine's emulator reads
  them: a script says `peek main.score 10`.

### Documented

- Picocomputer 6502: how a font is laid out in XRAM (by rows, not by
  glyphs), which half of a cell's colour byte is the foreground, and which
  black covers the plane below.
- `xmem`: the layout of its catalog (`lib/docs/xmem.md`), for a tool that
  reads it from outside.  It is version 1 and stays; a name is kept to 12
  characters.

### Fixed

- A signed `divmod()` divided without the signs on the 68000 and the
  LLVM targets and on the Z80, the 6809 and the 8086.

## 0.13.0

Level with upstream's master at ebb3cf8c5 and the LLVM branch at 4ec9240e1,
as 0.12.0 was.  The Picocomputer 6502 is a whole target now, tried on the
machine itself.

Known: upstream's library for the 68000 machines has since gained
`strings.find`, `strings.startswith`, `strings.endswith` and `math.atan2`;
this release's copy does not have them yet.

### Changed

- What follows a statement that always leaves is not written: the rest of
  a subroutine behind `if SWITCH return other(...)` with a constant that
  is true, what is behind a `break` or a `continue`.  A subroutine of 64
  bytes that is only such a switch in a build is 6.  What a label, assembly
  or an included file in that rest makes reachable stays.

- Smaller 6502 code in two places.  An element of a split word array as an
  argument (`conv.str2ubyte(words[1])`) loads its two halves straight into
  A and Y: 6 bytes for 14.  A call through a pointer variable
  (`call(comparefunc)`) on a 65C02 jumps through the variable and no
  longer copies it to the scratch pointer first: 8 bytes less.  A game for
  the X16 that parses text with such calls is 27,401 bytes for 27,719.

- MEGA65: `xmem` takes less of main memory.  Its copying to and from the
  attic RAM is one routine in assembly that gives the DMA controller its
  orders (it was Prog8 on top of `farmem`, with long arithmetic for every
  piece): 587 bytes where it was 2,286.  A program that reserves a region
  and copies to and from it is 2,862 bytes for 4,651; the same program for
  the C64 with an REU is 2,884.  `xdev.bytes` (a long) is `xdev.banks` (the
  size in 64 KB).
- 45GS02: smaller code around the 32-bit instructions.  A call with a long
  expression among its arguments (`xmem.fetch(&offset, region + index * 2,
  2)`) put every argument in a temporary first and copied it to the
  parameter afterwards; the long variable was copied before it was added
  to, and the sum stored and fetched again.  Now the arguments go to the
  parameters, the variable is read where it is and the sum is stored in the
  parameter: a subroutine with two such calls is 163 bytes for 255 (157 as
  6502 code).
- 45GS02: a byte or a word out of a long variable (`msw(size)`,
  `lsb(lsw(size))`) is read where the variable is; the whole long was
  copied to a temporary first.

- MEGA65: `mega65_fb` keeps its cells at `$1a000` and `$1a800` in bank 1
  (they were at `$12000` and `$12800`), which leaves `$12000-$19fff` in one
  piece: room for a network stack mapped in at `$12000`.  A program that
  kept data of its own at `$1a000-$1afff` beside the frame buffer has to
  move it.

### Added

- Picocomputer 6502 (`-target rp6502`): a plain program builds and runs.
  p8c writes the machine's ROM file itself (`name.rp6502`: the program in
  chunks with their CRC-32, and the reset vector), where a raw image had
  to be packed with the SDK's Python tool; the program starts without
  `%launcher none`; it ends through the system's EXIT call, with what
  `sys.exit()` was given as its exit code (it ran on into nothing); a
  newline is the console's; `sys.wait()` and `sys.waitvsync()` count the
  RIA's frames (they did nothing); `-run` starts `rp6502-emu`.
  `make rp6502cmp` runs the test programs in the emulator without a window
  and compares what they print and how they end with the host's: 71 the
  same.
- Picocomputer 6502: the system's calls.  `diskio` (files and directories
  under the names it has on other machines, and by descriptor),
  `rp6502_xram` (the extended memory through its portal, files straight
  into it, the devices' extended registers), `rp6502_process` (arguments,
  starting another ROM), `rp6502_time` (the clock); `rp6502.api()` with the
  RIA's stack for any call, the machine's attributes, and `sys.entropy()`
  from its true random numbers.  A target file can say `newline = lf`:
  `"\n"` is then a line feed, as this machine's console and files have it.
- Picocomputer 6502: its extended memory is far memory.  `&ubyte X =
  $10200`, `@($10200) = 5`, `peekw`, arrays and longs there: the generated
  code goes through the RIA's portal (`far_portal` in the target file, far
  memory for a CPU that has no instructions for it).
- `-asset X=FILE` (Picocomputer 6502): a file inside the ROM file, under a
  name (the program opens it as `ROM:X`) or at an address (the machine
  loads it there, also into its extended memory).
- Picocomputer 6502: video.  `rp6502_vga`: the canvas, the terminal on a
  range of scanlines, characters, tiles, bitmaps, sprites of 1 to 8 bits
  and of 16 bits a pixel, custom sprites, the pointer, palettes: what the
  machine's manual has as macros and structures.  A line that is printed
  ends with a carriage return and a line feed, as the terminal needs it.
- Picocomputer 6502: overlays.  Each overlay is a file inside the
  program's ROM file, read into a window of 8 KB at the top of memory by
  the system's calls: the program stays one file, and nothing of the
  extended memory is used.  About 5 ms for an overlay of 2.8 KB at 8 MHz.
- Picocomputer 6502: `rp6502_net`, TCP connections on a machine with
  Wi-Fi (the RIA W): `connect(host, port)`, `send`, `recv`, `connected`,
  `listen` and `accept`, `close`, up to four at a time.  It works the
  machine's modem emulation, set to plain TCP.  Tried on a machine (the
  emulator has no network).
- Picocomputer 6502: the library's `graphics` module (points, lines,
  rectangles, circles and discs in a bitmap of 320 by 240 in 16 colours),
  and sprites that turn and change size (`rp6502_vga.asprite`,
  `asprite_turn`).
- Picocomputer 6502: `rp6502_music`, a song of up to six tracks and
  effects from tables, on the sound generator; and `p8rpassets`
  (`tools/p8rpassets.py`, installed beside `p8c`), which makes bitmaps,
  tiles with their map, sprite frames and palettes from PNG files and
  8-bit samples from WAV files, to go into the ROM with `-asset`.
- Picocomputer 6502: input and sound.  `rp6502_input`: the keyboard by
  key, four gamepads, the mouse, the tablet's pointer.  `rp6502_sound`:
  the eight channels of the sound generator, the OPL2, sampled sound.
  `lib/docs/rp6502_sdk.md` has every module.

- `-map` for a program with overlays (it wrote none): every overlay with
  what is in it, the window, and what the overlays take of main memory;
  `p8size` reports and checks them.
- `-map` for a 6502 program that does not fit, in main memory or in an
  overlay: the build fails as before, and the map of the program as it
  would be is written, with how much it is too large.
- `-map` for a machine with overlays says what cannot go into one, with the
  reason (what `-overlayinfo` prints): `stays` and `apart` lines, and
  `placing` for how an overlay comes into the window.  `p8analyze` takes
  what stays from there and no longer guesses it: it had suggested moving
  assembly that keeps its variables in its own code, which does not work
  in an overlay that is copied in afresh.  It also finds the ways into
  routines of the library (it counted 1 of 3 in a test), weighs a call
  across overlays by whether the machine copies or changes a bank, names a
  whole block in its `%overlay` lines only where the block is there
  already, and reports the strings that `%option overlay_data` would move.
  `--callbacks` lets subroutines whose address is taken move too (interrupt
  handlers and what assembly names stay, by the map).
- `p8analyze` (`tools/p8analyze.py`; `make install` puts it beside `p8c`),
  experimental: `p8analyze overlays name.asm` reads the assembly and the map
  of a 6502 program with overlays and reports the calls from one overlay
  into another and from main memory into an overlay in a loop, and the
  subroutines that only one overlay calls; with `--suggest`, `%overlay`
  lines for a layout that fits, moving what runs least for its bytes first.
  How often a call runs is estimated from the loops around it, in its own
  subroutine and in its callers' back to the start.  README, "Which
  routine goes in which overlay".

- `-compat`: warnings for what upstream's compiler would not take, in the
  program's own modules: a `byte` together with an unsigned word (`sb >
  300`, `sb > uw`, which p8p8 computes and upstream refuses), the remainder
  of a signed value on a 6502 machine, `%overlay`
  and the overlay options, `%zeropage floatsafe`, an import of a module
  that only p8p8's library has, a machine that upstream does not have
  built in.  For a program that should build with `prog8c` as well.  It
  knows these differences and no others.  README, "For a program that
  should build with `prog8c` too".

### Fixed

- Picocomputer 6502, `rp6502_net`: `listen()` failed on the machine (the
  firmware takes the port as `AT\L6502`, not the manual's `AT\L=6502`);
  a caller that sent at once could lose its first bytes, so a listening
  connection now has the modem answer by itself; and the other side's
  closing is a read of exactly the modem's 14 bytes, no longer any data
  that ends with them.

- The compiler crashed ("while generating the IR") on a block variable
  whose first value needs a decision when the program starts: an `if`
  expression that is not a constant as a whole (`if SWITCH memory(...)
  else $0400` among them), `or` and `and` that stop early.

- X16: a call through a pointer (`call(routine)`) from code in an overlay
  jumped to a wrong address.  The pointer is handed to the way out of the
  overlay in the scratch pointer, and the peephole pass dropped the two
  stores to it as unused.  Found by building a layout that `p8analyze`
  suggested, which had moved such a subroutine into an overlay.

- `%overlay` lists: a subroutine of a block that stays in main memory,
  when it is assembly that names the block's other routines or variables
  without the block's name (`conv.str_uw`, `conv.str_ubhex`), did not
  assemble: "not defined symbol".  It is written inside the block's names
  now, as where the block itself is.
- `%overlay` lists: a name was looked up from wherever the compiler had
  last been, so a private subroutine was refused or not depending on the
  order of the modules, and the error named another file than the list's.
  A list can name a private subroutine: it says where the code goes and
  calls nothing.

- Building a very large program for the host (the LLVM targets) never
  ended once the program had more than 16,384 variables: the size of a
  table in the LLVM back end was a 16-bit number, and doubling it past
  32,768 made it 0.  The compiler's own source reached that number.  The
  seed is new with this fix, since the seed of 0.12.1 cannot build the
  sources any more.

- A 6502 program could fail to build with `error: can't calculate stable
  value` and `64tass: fatal error: too many passes` at a branch.  It is
  the assembler's: with `--long-branch` it sends a branch that does not
  reach its label to a `jmp` to the same label nearby, and with many
  branches to one label at the wrong distance each pass undoes the one
  before.  p8c now writes the branch that 64tass names out as the long
  form itself (`bne x` as `beq *+5` / `jmp x`, three bytes) and runs the
  assembler again.  Seen in a program with 22 branches to the end of one
  subroutine.
- A subroutine defined in the body of a `while`, a `do`-`until` or a
  `repeat` without a count was refused ("subroutines can only be defined in
  the scope of a block or within another subroutine").  Upstream takes it
  there, because it makes labels and jumps of these loops before it checks,
  and programs have it: a parser with its helpers inside its `repeat {`.
  Such a subroutine is the enclosing subroutine's own now, as upstream's.
  In a `for`, a counted `repeat`, an `if` or a `when` it is an error in
  both compilers, as before.
- A signed value with a number that only the unsigned type of its size
  holds is an error now, with upstream's message (`no implicit cast
  available from UBYTE to BYTE for value 200.0`): `if sb > 200`, `sw ==
  $ffff`, `sb + 200`, `sb += 200`.  It was built with the number taken as
  the value's type, 200 as -56, so that -3 > 200 was true and a byte equal
  to 253 was possible.  The same for an unsigned word compared with a
  negative number (`uw == -1`: `left and right operands aren't the same
  type: uword vs word`).  Bitwise operators take such numbers as before.
  A program that has such a line says which it means with a cast:
  `(sb as ubyte) > 200` or `sb > (200 as byte)`.
- C64 and VIC-20 with JiffyDOS: after a `%zeropage basicsafe` program with
  many zero page variables the function keys printed garbage (F1 a stray
  character for the directory).  The list gives out the tape's locations
  that JiffyDOS uses between its commands: `$b0-$b1`, the address of its
  function keys' texts, `$be`, its default drive, `$bf` on the C64 and
  `$9b` on the VIC-20.  A program that gets one of them for a variable now
  saves it at its start and puts it back at its end, at `sys.exit()` too:
  10 bytes for each location and 4 once (44 for all four of a C64),
  nothing in a program that gets none.  The lists are upstream's as
  before.  The locations are a line of the target file, `zp_restore`
  (`docs/TARGETS.md`).  Found by reading JiffyDOS 6.01's ROMs against the
  stock ones (`tools/romzpdiff.py`); the C128's needs nothing.
  `lib/docs/jiffydos.md`.

## 0.12.1

Level with upstream's master at ebb3cf8c5 and the LLVM branch at 4ec9240e1,
as 0.12.0 was.

### Added

- Commander X16: the loader of a program with overlays looks for the
  program's file in more than one place: the current directory, the
  directories the build names with the new option `-ovpath DIR`, the root
  of the disk, and when it is in none of them it asks for the name.  So a
  program can be started from another directory than its own.  The file
  has a stamp that the loader has too: a file of the right name but of
  another build is passed over (it was loaded, and ran or crashed).  A
  loader of this version does not take a `.non` file of an earlier one;
  the two are written together.  The loader is some 700 bytes for 311; the
  part that stays in memory while the program is read is smaller than it
  was.
- `-depfile FILE`: after a build, a rule for make with the program and
  every file it was built from: the modules that were imported (the copy
  that was taken, wherever it is), `%asminclude` and `%asmbinary` files,
  the target's file, and what 64tass read by itself.  A Makefile includes
  it (`-include build/*.d`) in place of a list kept by hand.  README,
  "Dependencies for make".
- C64 and C128: a program with overlays that does not find its file in the
  current directory looks in the root of the disk (`//:name.non`, on a
  drive with directories).  Tried on a C64 Ultimate.
- `-ovnofallback`: the overlay file is looked for in the current directory
  only.  The X16's loader is 518 bytes for 702 then and does not ask; a C64
  or C128 program is 20 bytes shorter.  An error together with `-ovpath`.
- `-ovname FILE`: the overlay file under a name of its own, where `-o
  game-x16.prg` alone gives `game-x16.non`.  For the X16, the C64, the C128
  and the MEGA65.

### Fixed

- A byte compared with a number that does not fit a byte gave the wrong
  answer: `if b > 345` (or `b > MAXIMUM - HEADER` with constants) compared
  the byte with the number cut to eight bits, 89, so that 183 > 345 was
  true.  For every machine and the host.  The comparison is one of words
  now, as upstream's; the same for a word against a number beyond 65535.
- A call of a subroutine with several values inside an expression (`if
  strings.find(s, c) != 255`, `if pair(x) == 3`) is an error now, with
  upstream's message.  It was built: for a 6502 with a value that was
  never set in place of the result, for the host as LLVM IR that clang
  refused.  Upstream refuses it for an `asmsub`; p8p8 for an ordinary
  subroutine too (`docs/DIFFERENCES.md`).
- C64 and C128: an overlay file that is not the program's no longer runs
  or crashes.  The program wrote every record of the file to the address
  the file gave, so a text file under the name wrote anywhere, and the
  file of another build ended at READY without a word.  Records are
  checked before they are written and the overlays' sum after reading;
  such a file gives `?mismatch` and the message, a file that ends too
  early the message.  Some 110 bytes with the root's name (2,792 for 2,682
  in the suite's program).
- C64, C128 and MEGA65: `RUN` again after the overlays could not be loaded
  hung the machine.  The program had noted the overlays as loaded before it
  tried, and the second run called into an empty window.  It tries again
  now, and gives its message again.
- C64, C128 and MEGA65: a program without `%zeropage basicsafe` that could
  not load its overlays went back to BASIC, which then hung at the first
  line typed: the program had used BASIC's zero page, and such a program
  ends with a reset.  It now gives its message, waits for a key (`press a
  key`) and resets.  41 bytes in such a program, none in a `basicsafe` one.
- The Windows archive of a release has its name again
  (`p8p8-<version>-windows-x86_64.zip`): the script that makes it named it
  after the last document it copied, `SNES.zip`.  (0.12.0's was renamed on
  the release page; what is in it was right.)

## 0.12.0

Level with upstream's master at ebb3cf8c5 and the LLVM branch at 4ec9240e1,
as 0.11.1 was.

### Changed

- The 68000 machines are described by a `target.properties` in the library
  like every other machine (`targets/amiga500/`, `amiga1200`, `qemu68k`,
  `atarist`, `macplus`, `genesis`): the processor, the kind of program
  file, whether there can be an FPU.  The compiler no longer knows them by
  name, so a file of your own can make a variant of one
  (`docs/TARGETS.md`, "The 68000 machines").  The programs built are the
  same, byte for byte.  The three that upstream's compiler has built in
  still work with a library that has no file for them.
- Overlays on the C64 and the C128 are read from the disk once, not at
  every start: the REU keeps them while the machine is on, and a program
  first looks whether its overlays are there (it compares a sum of their
  bytes with the one the compiler made).  Then the file is not read and
  need not be on the disk, also when the REU was started from an image
  that has them.  A byte changed by something else is noticed and the file
  read again.
- `reu.stash_rect` and `reu.fetch_rect` copy a rectangle as one piece, with
  only the main memory address and the length set for each row: 200
  rectangles of 20 by 8 took 39 jiffies and take 16.  (A rectangle across
  the end of a bank of the REU goes a row at a time, as before.)  The
  module leaves no variables in a program that does not call it.

- Overlays on the C64 and the C128 are at another place in the REU: behind
  a catalog of $1000 bytes, overlay n at n * $1000 (it was (n - 1) *
  $1000), and on an REU of 2 MB or more the whole area starts at $080000,
  leaving the first 512 KB to programs that know no more.  A program that
  kept data of its own in the REU "behind the last overlay" asks `xmem` for
  a region now.  The target file's `overlay_store` (`auto`, `0`,
  `$080000`) says where the area is.  The transfers of the overlays' code
  are made with interrupts off and set every register of the REU.  A
  program stops with `?reu full: kept data where overlays go` instead of
  overwriting what another program asked to be kept.

### Fixed

- A large program for a 6502 machine could crash the compiler ("internal
  error: the compiler crashed while generating 6502 code"): with 8,190
  or more registers in its intermediate code, two tables of the
  zero-page allocation were made far too small.  Whether it then crashed
  depended on the exact program, so a statement more or fewer made it go
  away.
- A block in an overlay, with a constant, of which no subroutine is used
  (so that the overlay has nothing in it): the program did not assemble,
  "not defined symbol", because the block's name was nowhere.
- `-encoding` no longer changes the strings of the library's modules, only
  those of the program's own (as a `%encoding` in the main module does
  with upstream's compiler).  With `-encoding iso` on the Commander X16,
  `diskio`'s `",s,?"`, `'w'` and `'s'` became lowercase ISO, which the DOS
  does not know: every `f_open_w` and `delete` failed.
- A subroutine with a `defer` that nothing called was kept in the program,
  with everything it calls, as soon as a subroutine that is called had a
  `defer` too: the routine that runs all pending defers at `sys.exit` calls
  the handler of each such subroutine, and that counted as a use.  It no
  longer does, and the calls for the subroutines that are left out are
  taken out of that routine.  A test case of 420 bytes is 341; a text UI's
  editor demo lost 3.5 KB of menu code that it never called.
- A long multiplied by a long gave 0 on every 6502 machine when the
  multiplier's bits were all in the high bytes of its two words after one
  shift: `x * 1024`, `x * 512`, `x * $20000`, `x * -1024` with variables
  (a constant power of two is a shift and was right).  The library's
  routine ended its loop on two of the multiplier's four bytes.  It is
  upstream's routine (`math.asm`): p8p8's library has a copy with the test
  on all four.  Found by the p8vi editor, whose region for its text came
  out with a size of 0.  `make c64libcheck`.
- `xmem`'s catalog was in the wrong place: its entries were $800 from the
  area's start and ran on to $17bf, into the first overlay's place at
  $1000 (a cast without parentheses in the address).  A program with
  overlays whose catalog was made after the overlays were loaded had the
  start of overlay 1 zeroed in the REU, and stopped when that overlay was
  brought back.  The entries are at $40 to $fff, as the documents and
  `tools/reucat.py` have it.  A catalog that an earlier build left is not
  found once, and what was kept in it is lost.  Found by the p8vi editor.
- `xmem.keep` and `xmem.reserve` refuse a size of 0 (they return 0 and set
  `failed`): they gave out an address at the very end of the memory, where
  nothing is, and what was written there came round to the catalog.
- C64 and C128: `txt.setcc` put the colour into other memory when the
  program had moved its screen (and written the new rows into the
  library's table of screen rows, as a text UI with a font of its own
  does): it made the colour's address of the screen row's, by adding $d4
  to its high byte, which is right at $0400 only.  It takes it from the
  table of colour rows now.  With the screen at $0400 nothing changes; a
  program that calls `setcc` and not `setclr` is some 70 bytes larger (that
  table).  This is upstream's routine: the two targets have copies of
  `textio` of their own now.  `make c64libcheck`.
- Overlays on the C64, the C128 and the MEGA65: after a call from the main
  program into an overlay, the overlay that had been in the window before
  was copied back, though nobody waited for it; a loop in the main program
  that called one overlay after another one had been used paid two copies a
  call.  Now only an overlay whose code waits on the stack comes back (also
  when it called the main program and that called another overlay).  On a
  C64 in VICE, 4,000 such calls: 25 jiffies, 116 before; two overlays in
  turn 68 as before; from one overlay into another 142 (139).  A thunk is
  6 bytes longer.  `tests/overlay/waiting.p8` in `make overlaycheck`.
- Overlays with `-o`: a program built with `-o build/other.prg` wrote
  `other.non` but asked its machine for the source's name (`game.non`), and
  stopped with "?cannot load the program's overlays" (C64, C128, MEGA65;
  on the Model 4 the same with `/OV1` and `/OV2`).  It now asks for the
  file that was written.
- `defer` in a subroutine of an overlay did not build ("not defined
  symbol p8ovt_..._prog8_invoke_defers"): the routine that runs a
  subroutine's defers at `sys.exit` is called from the main program and had
  no way into the overlay.  `tests/overlay/defers.p8` runs in
  `make overlaycheck` on the X16, the C64, the C128 and the MEGA65, built
  under another name with `-o`.
- MEGA65: a program started from BASIC with `LOAD` and `RUN` gave its files
  names of question marks, and could not rename or find them.  The KERNAL
  reads a file's name from the bank in `$bd`, which its SETNAM does not set
  and BASIC 65's `LOAD` leaves at 1; a program's names are in bank 0.  (Not
  seen before: xmega65's `-prg` and `RUN"*"` leave 0 there.)  The start-up
  code now calls SETBNK(0, 0), and `cbm.SETNAM` sets the names' bank to 0 at
  every call, so that a program which chooses another bank for its data
  still names its files.  `cbm.SETBNK` is new in the MEGA65's `syslib`.
  `make m65lib` has a program started by `LOAD` on a disk image, with the
  disk's directory after it.
- MEGA65: a program's overlays are read from the device that was used last
  (`$ba`), not from 8 in every case, and with the name's bank set.
- Commander X16: the loader of a program with overlays read `name.non` from
  device 8 whatever it was loaded from itself.  It now reads it from the
  ROM's current device (`$0292`, which LOAD has just set), and from 8 only
  when that is not a disk device (8 to 30).  Tried in x16emu: loads as
  before from 8, fails with its message when the current device is set to
  an empty 9, falls back to 8 for 200.
- PET (`-target pet32`): `%zeropage kernalsafe` and `%zeropage full` gave
  variables the locations of the interrupt's own vector (`$90-$95`) and,
  with `kernalsafe`, of the screen editor (the cursor's line pointer and
  column, the line table) and the open files.  A program with enough zero
  page variables stopped at its next interrupt or printed into memory.
  These were upstream's lists.  The new ones are made from the ROMs
  (BASIC 4, the 40 and the 80 column editors): `full` is everything the
  interrupt handler does not read or write, `kernalsafe` is BASIC's part,
  `$00-$8c` without `$10` and `$77-$78`.  Tried in VICE as a 4032 and an
  8032 with a program that fills every free location, prints, reads the
  keyboard, waits and compares: nothing changed, where the old lists never
  reached the end.  `%zeropage basicsafe` is as it was.
- `%zeropage full` on the C64, the C128 and the VIC-20: the lists (upstream's)
  had locations of the interrupt handler in them.  `$c6`, the number of keys
  in the buffer, changes at every key press.  On the C64 `$cc` switches the
  cursor's blinking: a variable there that is 0 made the interrupt count in
  `$cd-$cf` and write through `($d1)` and `($f3)`, more variables of the
  program (seen in VICE: 237 locations set to 0, 4 not 0 five seconds
  later).  On the C128 the editor's part of the interrupt reads `$d7-$d9`,
  `$e0-$e3`, `$ec` and `$f1` (from the ROM; not seen to fail).  All of these
  are out of the lists now, so a `%zeropage full` program has some variables
  in other places than before.

### Added

- C128 and Commander X16: the `keyboard` scanner (below) for them too.
  The C128's reads all eleven lines (number pad, ESC, TAB, ALT, the top
  row's cursor keys) from thirteen bytes in low memory, because its
  interrupt arrives with the BASIC ROM over the program.  The X16's takes
  the KERNAL's word of each key (`cx16.KEYHDL`) and the KERNAL's tables of
  the layout that is set; any number of keys at once.  A key that is let
  go is passed on to the KERNAL, so that its own modifiers and joystick
  keys do not stay held, and Pause, which a PC keyboard sends without a
  release, is one STOP for every press (RUN with shift).  The X16's was
  tried on a real machine with the US layout, the C128's in x128 only:
  see "Tested" in `lib/docs/keyboard.md`.
- C64 and VIC-20: `keyboard`, a scanner of the keyboard's matrix that a program turns
  on (`%import keyboard`; `lib/docs/keyboard.md`).  A key is an event of
  three things: what it types, which key it is (C= with X is `'x'`, CTRL
  with S is `'s'`), and the modifiers that were held when it went down,
  the two shift keys apart.  Several keys at once, `down()` for each, the
  matrix as bytes, repeat with its delay and rate.  A scan with a ghost in
  it, or with port 1's joystick on the lines, counts for nothing.  On
  every other machine the module builds and says that there is no scanner
  (`keyboard.AVAILABLE`).  `make keycheck`.  First part of
  `docs/KEYBOARD-DESIGN.md`; what a pressed key gives on the real matrix
  is tried by hand (`tests/keyboard/show.p8`), not by a suite.  What a
  scan makes of the keyboard is in 6502 assembly on these machines and in
  Prog8 elsewhere (the tests run both): about 580 bytes, 0.3 ms a scan
  with no key down and 1.5 ms when one goes down, and nothing of the
  program's is saved for it (`on()` no longer goes through `sys.set_irq`).
  The VIC-20's had no key pressed on it yet, real or emulated.

- C64 and C128: `reu`, a driver for the RAM Expansion Unit
  (`%import reu`; `lib/docs/reu.md`).  `reu.detect()` finds the size, 128 KB
  to 16 MB, without changing the REU's memory; `stash`, `fetch`, `exchange`,
  `verify`, `fill` and copies of rectangles take a long address and are
  split at the end of a 64 KB bank.  Every copy sets all of the REU's
  registers with interrupts off, so several users of the REU (and the
  compiler's overlays) do not disturb each other.  `make reucheck` runs it
  in VICE with every size.  It is the first part of
  `docs/XMEM-DESIGN.md`.
- C64 and C128: `xmem`, regions of the REU by name (`%import xmem`;
  `lib/docs/xmem.md`), so that a program, its libraries and the compiler's
  overlays share one REU.  `xmem.reserve(name, size)` gives a region for
  this run, `xmem.keep(name, size)` one that stays over a reset and other
  programs' runs and is found again by its name; a catalog in the REU says
  who has what.  `tools/reucat.py` lists the catalog of an REU image on the
  host and takes a region out of it.
- C64 and C128: two containers on a region of the REU.  `xstream`: bytes
  appended and read at a position, longer than 64 KB (a download), also in
  a kept region that the next program finds.  `xrects`: a stack of
  rectangles of main memory (the screen under a menu), saved and put back
  where they came from.
- Commander X16: `xmem` on the banked RAM, with the same regions, catalog
  and containers as on the REU; the area starts behind the program's
  overlay banks.  `xmem.ALWAYS` (the machine always has the memory) and
  `xmem.MAPPED` with `xmem.map()` (it can be used in place) say what is
  different.
- MEGA65: `xmem` on the attic RAM (from $8020000, behind the overlays'
  place; 8,064 KB in xmega65), copied by DMA.
- C128: `xmem` uses RAM bank 1 (62 KB) when there is no REU, so every C128
  has extended memory; with an REU nothing changes.
- `xmem` is smaller: with `xpages` it adds 3.0 KB to a C64 program (the
  catalog and the page cache are in assembly), where the first version
  added 5.7 and the second 4.6.  It counts in pieces of 256 bytes inside, so
  a region starts at a multiple of 256 and its size is rounded up to one.
  `xpages.slot()` puts a slot of the page cache at an address of its own.
- `xpages`: a cache of pages in a region, after the page store of the p8vi
  editor: `map(page)` gives a page's bytes, `changed()` and `sync()` write
  back.  Up to four slots in main memory where the memory is copied (the
  REU), none and no copying where it is mapped (the X16).
- `%import xmem` (and `xstream`, `xrects`, `xpages`) on every other machine: the same
  routines with nothing behind them, `xmem.AVAILABLE` false, so that code
  shared between machines is written once and the part for extended memory
  is left out where there is none.
- `p8c_build.OVERLAYS` (`%import p8c_build`): a constant that the compiler
  sets, `true` in a program with code in overlays.  `xmem.OVERLAYS` is the
  same where the overlays are in the REU.  A library can make it its
  default for keeping its own data there (`const bool USE_XMEM =
  xmem.OVERLAYS`): a program that needs the REU anyway gets that, and a
  program without overlays has nothing of `xmem` in it (the test program:
  4,196 bytes with overlays, 399 with `-nooverlays`).  p8p8's own.

- `make install` and the release archives put the documents for writing
  programs in `share/doc/p8p8`: the README, this list, the pages on target
  files, differences, overlays and the machines, and the library's SDK
  references (`lib/docs/`).  In the archives they were in `docs/` before,
  without the library's; the pages about the compiler's insides (design,
  internals, following upstream) are now in the repository only, and the
  links to them lead there.  The licence is there too.
- `p8c -version` and `p8c -h` say where the documents are (found from where
  the compiler is, like the library).
- `docs/DEVELOPMENT.md` has the README's "Working on the compiler" (the
  tests, the layout of the repository): the installed README is for using
  the compiler.
- `tools/zptrace.py`: follows 6502 ROM code from given entries and lists
  the zero page locations it reads and writes, to check a target's zero
  page lists against the machine (`docs/TARGETS.md`).
- `make zpcheck` (`tests/zpcheck.py`): for the C64, the C128, four VIC-20s,
  the Plus/4 and the PET with 40 and 80 columns, every `%zeropage` mode's
  list is filled and compared after five seconds in VICE, and the interrupt
  handler in the ROM is followed for what it uses: 54 runs.

## 0.11.1

Level with upstream's master at ebb3cf8c5 and the LLVM branch at 4ec9240e1,
as 0.11.0 was.  **GameTank programs that save:** `gametank.BANK_SAVE` is
gone and seven banks are no longer for the program; see below.

### Fixed

- GameTank, `gametank_persist`: the two save sectors are in two banks now,
  `SAVE_SECTOR1` in bank 191 and `SAVE_SECTOR2` in bank 254, chosen by the
  address.  Both were in bank 254.  A "v2" cartridge gives the flash the
  bits of the bank number in reverse order, so there bank 254 is in a
  sector of 64 KB with banks 158, 190 and 222, and `clear_save_sector()`,
  `clear_save_sector2()` and `save_erase()` cleared both saves and those
  three banks (found on a console; no emulator shows it).  A "v2 MSB"
  cartridge is as the emulators are, and a program cannot tell the two
  apart.  With a sector in each bank an erase clears 8 KB on one kind and
  64 KB on the other, and never the other save, in the emulators as well.
  Banks 158, 188, 189, 190 and 222 must stay empty for that.
  `BANK_SAVE` is gone: `BANK_SAVE1`, `BANK_SAVE2` and `save_bank(address)`
  are in its place.  A first sector that an older build saved in bank 254
  is not read.  The guide has the sectors by bank for both cartridges
  (`lib/docs/gametank_sdk.md`, sections 5.3 and 6).
- GameTank, `gametank_input`: the first `update_inputs()` (and
  `update_paddle_inputs()`) of a program reports no button as newly
  pressed.  Before, everything held at that moment was "new", and so was
  every button of an empty port on a console.

## 0.11.0

Level with upstream's master at ebb3cf8c5 (2026-12-06, after its 14.0
release; the library is that commit's) and the LLVM branch at 4ec9240e1
(2026-12-06).

### Added

- The host as a machine for games: the library's `targets/host`, with
  SDL2 underneath and nothing of it in what a program calls.
  - `host`: a window with a picture of palette colours (256, changed at any
    time: what is drawn in a colour changes with it), `wait_frame()` and a
    frame counter at 60 a second, typed keys, `quit_requested()`,
    `save_bmp()`.
  - `textio`: `txt` as a text screen in that window, 80 by 25 character
    cells (up to 80 by 50) with sixteen colours, the frame characters,
    shades and symbols of CP437 or the letters of ISO 8859-15,
    `setchr`/`getchr`/`setclr` and the rest.  A program that keeps to `txt`
    needs no change.
  - `host_tiles`: the picture as two layers of 8 by 8 tiles over a backdrop
    colour: `init`, `load` (a byte a pixel), `load_1bpp`, `font`, `put`,
    `get`, `fill`, `text`, `visible`, `backdrop`.  A pixel of 255 takes the
    cell's colour, 0 lets the layer behind show.
  - `host_input`: game controllers (SDL's game controller interface) and
    the keyboard as pads: `update()` once a frame, then `pads[n]` and
    `pressed[n]` with the bits `UP DOWN LEFT RIGHT A B X Y START SELECT L R`,
    `connected`, `count`, `name`, `axis` and `key`.  Controllers may come
    and go while the program runs.
  - `host_audio`: sixteen voices set like a sound chip's registers:
    `voice(v, wave, hz, volume)` with pulse, saw, triangle and noise,
    `width`, `release`, `master`.  The samples are made on SDL's sound
    thread by `host_audio.c`, which is compiled with the program; a voice
    that is let go fades, so nothing clicks.  When the program is held up
    (the window changes to the whole screen, a long load) the sound fades
    until it is back, instead of holding its last notes: `stall(frames)`.
  - `host_save`: numbered slots of bytes, `read(slot, buffer, size)` and
    `write`, kept in the directory the system has for the program's data,
    written to another file first and then put in place.
    `wait_frame()` paces by a deadline that advances a 60th of a second a
    frame (SDL's fine clock), so sixty frames are a second whatever a turn
    took and however long a sleep overshoots.
    The whole screen: Alt (or Command) and Enter, F11,
    `P8P8_HOST_FULLSCREEN=1`, or `host.fullscreen(true)`; the picture is
    enlarged by a whole number and keeps its shape.
  - A run by a script, for tests: with `P8P8_HOST_SCRIPT` in the
    environment a program runs by a file of pad bits and pokes by frame
    number, without waiting, and logs the bytes of watched variables after
    every frame and a CRC of the picture at the end (`P8P8_HOST_LOG`);
    `P8P8_HOST_SAVE` names the directory of the saved data.
  A program is built with `-target host`: a target file with
  `cpu = llvm64` is the machine p8c runs on with the file's directory
  searched for modules after `-srcdirs`, and its `link_args` on the link
  command (the host's asks `pkg-config` or `sdl2-config` where SDL2 is).
  The 8x8 font is p8p8's own, a text file of glyphs by Unicode code point
  (`font8x8.txt`); `tools/hostfont.py` makes the library's module from it
  and draws the frame lines, blocks and accented letters itself.  A first
  version: run on macOS, Linux and Windows with a window and the sound
  tried by hand (`make hostsdk` and `tests\hostsdk-windows.cmd` give the
  same pictures and logs on all three); 34 glyphs of the two pages not drawn.  On Windows `SDL2_DIR`
  names SDL2's folder (`link_args_windows` in the target file).  See the library's `docs/host_sdk.md`.

- `%link "file.c"`: a C source beside a module, which clang compiles with a
  program for the llvm targets.  It is looked for as a library file is (the
  current directory, then the module's).  An extension of p8p8's: upstream's
  LLVM branch takes such a value for a library's name.

- The Amigas' network modules of upstream's library, `sockets`
  (bsdsocket.library) and `usergroup` (usergroup.library): the library is
  upstream's of ebb3cf8c5 (2026-12-06, after its 14.0 release), and the
  68000 code generator knows the libraries' numbers (102 to 106, with the
  AmiSSL ones that upstream's target names).  Upstream's
  `examples/amiga/nettest.p8` builds; it was not run, that needs a network
  on the Amiga's side.
- The llvm targets' library is the LLVM branch's of 4ec9240e1 (2026-12-06):
  its `compression.encode_rle` is upstream's in plain Prog8 now
  (`shared_prog8_compression`), also on the Z80, 6809 and 8086 targets,
  which use the same module.  `tests/programs/rle.p8` is a round trip.

### Fixed

- `sys.ticks()` was always 0 in a program for the host (llvm64).  It is the
  clock in 60ths of a second now, from C11's `timespec_get`, as upstream's
  LLVM branch has it (on Windows `_timespec64_get`; not run there).  The
  llvm32 target still gives 0.
- `%link` did nothing: the directive was accepted and the library was not
  linked.  Now a module's `%link "SDL2"` puts `-lSDL2` on the link command
  of a program for the llvm targets, and a value that is a path (a slash in
  it, or ending in `.a`, `.o`, `.so` or `.dylib`) is linked as a file,
  looked for from the current directory and else beside the module.  Each
  library is linked once, after those of the modules that import its
  module.  A directive without a value, an empty name, a name with a space
  or a leading `-`, and a file that is not there are errors, as in
  upstream's LLVM branch.

### Changed

- Where a pointer is wider than a word (the host, llvm32 and the 68000
  targets), an address that would be cut to fit is refused.  p8c took these
  without a word, and the program went wrong when it used the address:
  - a string or a typed pointer assigned to a `uword`, `word` or `ubyte`
    (on the host to a `long` too), returned as one or stored in an element
    of such an array: "an address doesn't fit in a uword, pointers have 8
    bytes here: use uquad, or an explicit cast to truncate it";
  - a string or an array as the argument for a `uword` parameter;
  - a `uword` assigned to a typed pointer: "explicit typecast is needed to
    convert a non-long value to a pointer";
  - a string or pointer among the values of a `uword` or `long` array
    (`uword[] names = ["a", "b"]`): declare the array `pointer[...]`.
  On the host the first three are the errors of upstream's LLVM branch, word
  for word.  Two are stricter than upstream: it takes a string into a
  `uword` on its 68000 targets, and on the host it stores a word array of
  addresses with whole pointers, which p8c does not do.  A program for a
  6502, where an address is a word, is as it was.
- The 68000 targets refuse a `defer` that names a variable or a parameter
  of its subroutine, or has assembly in it, when the subroutine can be
  entered a second time (it calls itself, straight or by way of others, its
  address is taken, or it is only named in an `on .. call`): "defer in a
  recursive subroutine is not yet supported (deferred code references
  subroutine-local state)".  That is upstream's rule for these targets;
  such a program was accepted before, and the two runs shared what the
  defer named.  Other targets are as they were.

## 0.10.0

Level with upstream's master at 3ed627e5c (2026-12-04; the library is that
of e42f04c72, which upstream has not changed since) and the LLVM branch at
61da17e5b (2026-11-29).

### Added

- MEGA65, what most games would otherwise write themselves:
  - `p8m65assets` (`tools/p8m65assets.py`, installed beside `p8c`): PNG files
    to tiles with a map and colours, to sheets for `mega65_fb`, and to the
    machine's 16 colour sprites; WAV files to 8 bit samples.  Python 3 and
    nothing else.  `mega65_tiles.cells` puts such a map on the screen.
  - `mega65_sprites`: collisions.  `check()` once a frame, then `hit(n)`,
    `hit_background(n)`, `touching(a, b)`; `overlap(a, b)` compares the
    sprites' rectangles without the chip.
  - `mega65_palette`: `fade_in`, `fade_out` and `fade_step` for a fade over
    a number of frames, from the game's loop or the frame interrupt, and
    `cycle` to move a run of colours one place.
  - `mega65_save`: `read`, `write` and `erase` for a small file on the disk
    with a mark and a checksum; `read` says true only for a file that is
    whole and of the size asked for.
  - `mega65_machine`: `mega65.model()`, `has_attic()`, `attic_megabytes()`
    and `rom_version()`.
  All of it was run in Xemu only (`make m65lib`, `make m65assets`).
- Overlays on the TRS-80 Model 4 with 128 KB (`-target trs80m4`):
  `%overlay 1` and `%overlay 2` are the two banks of the second 64 KB,
  29 KB each at $8000, brought there by the DOS's `@BANK`; the main program
  stays below $8000.  Each overlay is a file beside the program
  (`name.ov1`, `name.ov2`, for the disk as `NAME/OV1`, `NAME/OV2`) that the
  program loads at its start.  `%option overlay_data` and floats work.  On
  a 64 KB machine, with a bank in use, or without the files the program
  says so and ends.  `sys.ticks()` works from an overlay.  `make m4overlay`
  runs it in trs80gp from a disk.
- `-target zxspectrum128`: the ZX Spectrum 128, +2 and +3, and overlays on
  a Z80 machine.  `%overlay 1` to `%overlay 5` put code into the RAM banks
  beyond 64 KB (banks 1, 3, 4, 6 and 7, 16 KB each), which are at $c000
  while their code runs; the program itself is at $6000 with a stack of its
  own.  The tape file has the overlays after the program, and the program
  loads them into their banks when it starts (on a 48K machine it says that
  it needs a 128).  Floats work with overlays.  `%option overlay_data`
  puts a block's strings and arrays into its overlay beside the code; the
  library and the main program can be handed them, and what is written to
  them stays.  `zx128` chooses a bank for a program's data.  `-meminfo` reports a Z80 program too, and
  `-nooverlays` builds it in one piece.  On MAME's +2: `make zxoverlay`
  (the X16's overlay test programs and three more), `make zx128cmp`.
- `-target zxspectrum`: the Sinclair ZX Spectrum (48K).  The program is a
  tape file (`.tap`) with a BASIC line in front that loads and starts it:
  `LOAD ""`.  Text of 32 by 24 characters drawn into the picture with a
  colour for every cell, the screen moving up at its end, `txt.getchr`
  reading a character back from its picture; the ROM's keys and clock
  (`sys.wait`, `sys.ticks`); a `zx` module with the border, ink, paper,
  bright and flash, pixels, the speaker, the keyboard's rows and a Kempston
  joystick; floats by z88dk.  The program returns to BASIC.  No files yet.
  The test programs print on a Spectrum in MAME what they print on the
  host (`make zxcmp`: 78 the same, none different; `make zxscreen`).
  `output_format = tap` in a Z80 target file.
- MEGA65: the first modules for games.  `mega65_dma` (copies and fills by
  the DMA controller with a transparent value, steps on either side and
  lists of jobs), `mega65_palette` (colours, tables of them, dimmed for
  fades, the four palettes), `mega65_tiles` (a screen of 40 or 80 columns
  of full colour tiles and text, with flips), `mega65_sprites` (the eight
  sprites in 16 colours, any height, pictures anywhere in chip RAM),
  `mega65_input` (joysticks and keys as two pads, with the GameTank
  library's names), `mega65_fb` (a picture of pixels with two pages, boxes
  and sprites from a sheet with a transparent colour, drawn by DMA jobs),
  `mega65_audio` (the four SIDs' twelve voices as `tone` and `noise`, the
  sample channels), `mega65_files` (a file of the SD card to any address,
  by the hypervisor), `mega65_music` (a song and effects from tables, at
  one speed on PAL and NTSC), `mega65_random`.  `mega65_tiles` scrolls
  over a map larger than the picture and shows up to 30 rows; it and `mega65_fb` write strings
  and numbers.  `mega65.await_frame` and `await_ticks` are a game loop's
  wait.  In `syslib`:
  `mega65.on_vblank`, `mega65.frames`, `wait_frame`, `wait_frames`,
  `is_ntsc`, `screen_off`, `screen_on`, and the names of the DMA
  controller's, the arithmetic unit's and the hypervisor's registers.
  `lib/docs/mega65_sdk.md` describes them.

### Changed

- MEGA65: overlays are kept in the attic RAM (from `$8000000`), not in
  banks 4 and 5, which are the picture's now.  A machine without attic RAM
  needs `overlay_store = $40000` in the target file.
- MEGA65: a program runs at 40 MHz whatever BASIC's `SPEED` was, and the
  speed, the interrupt vector and Z are put back at its end.

- 6502: `p[i]` in a `for` loop over a word `i` no longer adds `i` to `p`
  every time: the loop keeps the element's address in a hidden zero page
  pointer that steps with `i`, where the body cannot change `p` or `i` (no
  assignment to them, no call, their addresses taken nowhere).  C-Bench-64's
  sieve on the C64: 21.26 s before, 18.87 s now.
- GameTank: a switch of the cartridge's bank takes about 170 cycles (it was
  480), and 12 when the bank is there already.  The routine goes by its
  copy of the bank number at `$01`; `cartbank.always` is the entry that
  does not.  The far call no longer saves X around it, and `xcartbank`,
  the first version of the routine in Prog8, is gone from `syslib.p8`.

### Fixed

- MEGA65: `txt.setchr`, `setclr`, `setcc`, `getchr`, `getclr`, the four
  scrolls and the fills are right in every screen of the KERNAL's (40 by
  25, 80 by 25, 80 by 50): they take the screen's place and width from the
  picture chip.  `txt.width()` and `txt.height()` were one too small.
- MEGA65: `sys.set_irq` and `sys.set_rasterirq` left the interrupt with
  three pulls where this KERNAL pushes five, went on to an address of one
  ROM version, and `sys.restore_irq` turned off the raster interrupt that
  this KERNAL's clock and keyboard hang on.  A handler that returns false
  now tells the picture chip that its interrupt was seen to.
- MEGA65: `cbm.COLOR` is `$f1`.

## 0.9.1

Level with upstream's master at 18f5e1875 (2026-12-02; the library is that
of e42f04c72, which upstream has not changed since) and the LLVM branch at
61da17e5b (2026-11-29).

### Fixed

- Genesis: programs showed nothing on a real machine, on an FPGA one
  (MiSTer) and in BlastEm, though they ran in MAME and RetroArch.  The
  library's start and its text routines cleared the picture chip's memory
  with `clr` on the data port; the 68000 reads before it clears, and the
  chip never answers a read while it is set up for writing.  The library
  writes the zeros from a register now, and the 68000 code generator (every
  68000 machine) uses `clr` only on the program's own variables: a zero
  to an address or through a pointer is `move #0,`.  A program built with
  0.9.0 has to be built again.  `make genesisports` looks for such a `clr`
  in built ROMs.  The start also clears all of the RAM.

- C64: a program with floating point could have a variable in a zero page
  cell that the BASIC ROM's float routines write to, and then never end or
  compute nonsense (a loop counter at `$0d` is cleared whenever an integer
  becomes a float).  The list of cells that are free with floats
  (`%zeropage floatsafe`, the default when `floats` is imported) no longer
  has `$07`, `$0d`, `$14`-`$15`, `$47`, `$4e`-`$52` and `$73`-`$8a`.

### Changed

- Faster 6502 code, measured with `make cbench` on the C64 (seconds before
  and after): crc32 14.46 to 4.24, crc8 2.44 to 1.95, crc16 2.62 to 2.38.
  A long variable is changed where it is (`l <<= 1`, `l ^= value`,
  `l += value`), a long is shifted by whole bytes with byte moves, loads
  and stores that only a loop's first, pessimistic reading needed are
  dropped in nested loops too, a word counts down to zero with one `dec`
  most rounds, a test of the top bit is `bit`.  The end of a `for` loop
  over a word is five cycles shorter each round (sieve 21.97 to 21.26).
- README: where vasm and vlink come from, how they are built, an action
  that builds them in a GitHub workflow, and what their licence means for
  a program that is sold.

### Added

- `make cbench`: the benchmarks of C-Bench-64 that upstream has in Prog8,
  for the C64, built by p8c, by the reference compiler and by Oscar64 where
  it is installed, and timed to the cycle in VICE.

## 0.9.0

Level with upstream's master at e901a5a35 (2026-11-30; the library is that
of e42f04c72, which the two commits since did not change) and the LLVM
branch at 61da17e5b (2026-11-29; in its library only a comment changed
since 3ddf18aec).

### Added

- `p8fmt` (`tools/p8fmt.py`, installed beside `p8c` where there is a
  `python3`), experimental: a formatter for Prog8 source with one fixed style, as `black`
  is for Python: four spaces for each level, the brace at the end of the
  line, `} else {`, one space around operators.  Comments, strings and
  assembly are not touched, `; fmt: off` and `; fmt: on` keep a hand-made
  table as it is, and no file is written unless the result has the same
  tokens and comments as the original.  `--check` and `--diff` for a
  Makefile or a commit hook.  `make fmtcheck` runs it over every source
  here and has `p8c` compare the parse trees.
- The Windows archive has `p8size` and `p8fmt` too (`bin\p8size.cmd`,
  `bin\p8fmt.cmd`, which run the scripts with the `python` of the `PATH`),
  as the archives for macOS and Linux have.
- A target for the Sega Genesis / Mega Drive, a beginning: `-target genesis`
  builds a cartridge (`name.gen`) with the 68000 code generator, vasm and
  vlink.  The code is in the ROM; variables are in the machine's 64 KB of
  RAM, those with values too (the startup code copies them from the ROM),
  so nothing about a program has to change.  `textio` writes 40 by 28
  characters on the picture chip's layer A, in the OSCII font and four
  colours.  The picture chip is written at any time, so there is no draw
  queue: `genesis.tiles`, `palette`, `cell`, `cells`, `map_clear`,
  `scroll`, 80 sprites (`genesis.sprite`, `sprite_size`), the controllers
  of three or six buttons (`genesis.update_inputs`), a routine in the
  vertical blank (`genesis.on_vblank`), sound from the sound generator and
  the FM chip (`genesis.tone`, `noise`, `fm_tone`), 8 KB of battery RAM in
  a program that imports `genesissave`, and the game's name in the header
  (a macro `p8_genesis_title`).  `make genesiscmp` runs the test programs
  in MAME (`tests/genesisrun.sh`, no ROM file needed) and compares with
  the host; `make genesissound` checks the tones in MAME's recording.
  `docs/GENESIS.md` has the rest, and `lib/docs/genesis_sdk.md` is the
  guide for writing a game.
- The 68000 code generator straightens a branch to a label where only a
  jump is (the end of every loop that is left with `break` or by a
  condition), on all 68000 machines.  On the Genesis the variables are
  where an address of 16 bits reaches them.
- The 68000 code generator and loops over arrays: the address of an array
  that a loop indexes is loaded into an address register once in the
  subroutine, a variable or argument that a loop uses gets a data register
  before one that is only used outside, and a byte variable in a register
  is an index as it is.  A loop over game objects in byte arrays that took
  236 frames on the Genesis takes 150 with all of the above.
- The 68000 code generator gives a subroutine a stack frame only when it
  can run again before it has returned (it calls itself, directly or
  through others).  The others keep their variables in memory under their
  names: no `link` and `unlk`, and the third and later arguments are used
  where the caller put them.  20000 calls each of a subroutine with four
  byte arguments and of one with one: 105 frames before, 86 after.
- The 68000 code generator: a subroutine that calls nothing uses three
  data registers without saving them, so a short one saves and restores
  none; an argument that arrives in a register stays in one there.  The
  same 20000 calls: 72 frames.
- The 68000 code generator: a value that is loaded and then made wider
  (a byte used in word arithmetic, a word added to an address) is widened
  in the register it is in, without a second register and without a cell
  in memory when the registers have run out.  The same 20000 calls: 68
  frames.

### Fixed

- `%assert` outside a block: a builtin function (`len("abc")`) or a name of
  the program (`main.COUNT`) in it was "not a compile-time constant".
  (Upstream fixed a crash of its own for the same lines in e901a5a35.)

### Known problems

- `p8fmt` is experimental: its style may still change, so what it leaves
  alone today a later version may rewrite.
- The Genesis target is new: the library's routines and memory layout may
  still change.
- Building p8p8 from its sources with `prog8c-llvm` needs one whose
  virtual registers do not stop at 99000 (the LLVM branch after
  2026-11-29): the sources need more than the 98999 that the compiler had
  for a whole program before ("register pool depleted").  Building from
  the seed is not affected.

## 0.8.0

Level with upstream's master at e42f04c72 (2026-11-29) and the LLVM branch
at 3ddf18aec (2026-11-28).

### Added

- `swap()` of struct variables and of elements of struct arrays, as
  upstream has it now: three copies through a struct instance of its own.
  (Before, p8c accepted it and exchanged the wrong bytes.)
- `p8c -target list` prints the targets that the library has, each with
  its processor.  The message for an unknown target points to it.  p8p8's
  own.
- A target for the NES, a beginning: `-target nes` builds an iNES file
  (`name.nes`) for a cartridge without a mapper, 32 KB of program and CHR
  RAM.  `textio` writes through the PPU in the vertical blank and scrolls
  with its scroll register: 28 by 26 characters, inside what a television
  shows, in the OSCII font (the C64's lowercase set with the rest of
  ASCII; reversed text too).  A draw queue takes what is to change on the
  screen and the vertical blank writes it, as much as it has the time for:
  `nes.queue_tile`, `queue_fill`, `queue_tiles`, `queue_text`,
  `queue_attribute`, `queue_palette`, `queue_patterns` and
  `await_draw_queue`.  Sprites (`nes.sprite_tile`, `sprite_position`),
  `nes.scroll`, `nes.tone`, `noise` and `sound_off`;
  `nes.update_inputs()` reads the controllers (the buttons that are down
  and the ones that went down since the last call), `nes.pad()` one of them; the clock is the count of vertical blanks.  No floats, no keyboard, and what has
  values in the source (arrays, strings, structs) is in the ROM.
  `make nescmp` runs the test programs in nes_py (`tests/nesrun.py`) and
  compares with the host: 50 print the same, 17 write to such data.
  `docs/NES.md` has the rest.
- `-target nesmmc1`: the NES with a cartridge that has the MMC1 chip.  The
  variables are in the cartridge's 8 KB of RAM, the main program is the
  last bank of 16 KB, and blocks with `%overlay 1` to `15` are the other
  banks (256 KB in all), switched by the thunks as on the GameTank.
  `nes.prg_bank(n)` brings a bank in as data.  `make nescmpmmc1` runs the
  test programs and five of the overlays' in nes_py.
- A target for the SNES, a beginning: `-target snes` builds a 32 KB
  cartridge (`name.sfc`) of 65816 code that runs in native mode, in the
  ROM's fast copy (bank `$80`).  `textio`
  prints on the picture chip's layer 3, in front of the two layers that are
  the program's: 28 by 26 characters in the OSCII font, in eight colours,
  reversed too.  The screen is kept in RAM and sent to the chip by DMA in
  the vertical blank after a change, so it can be read back (`txt.getchr`,
  `txt.getclr`).  Two layers of tiles with a draw queue that the vertical
  blank sends by DMA (`snes.queue_tiles`, `queue_tiles_down`, `queue_fill`,
  `queue_fill_down`, `queue_tile`, `queue_palette`, `await_draw_queue`),
  or a copy of a layer's map in RAM that is sent whole after a change
  (`snes.cell`, `cell_get`, `map_clear`),
  `snes.vram_copy`, `vram_fill`, `vram_read` and `palette` for when
  nothing is shown, scrolling (`snes.scroll1_x` ...), and 128 sprites
  (`snes.sprite_tile`, `sprite_position`, `sprite_large`, `sprite_hide`).
  Sound: a driver of 29 bytes for the sound processor and four waves
  (`snes.tone`, `wave`, `noise`, `sound_off`, `dsp`).
  The header's title is the program's where it has a block `snesheader`
  with `title = "..."`.
  2 KB of battery RAM for saved games in a program that imports
  `snessave` (`snessave.ram`), and the header's
  checksum is filled in.
  `snes.pad()` and `snes.update_inputs()` for the
  controllers; the clock is the count of vertical blanks.  The 128 KB of
  RAM beyond the variables' 8 KB are far memory (`@($7f0000)`, `farmem`).
  `%overlay 1` to `7` put code into the cartridge's other banks (256 KB):
  all banks are in memory at once there, and the assembler writes a long
  call wherever one leaves its bank (the target's `overlay_calls = far`).
  Bytes behind a label in such a block are data in that bank
  (`snes.source_bank`, far addresses).  `make snescmp` runs
  the test programs in MAME (`tests/snesrun.sh`) and compares with the
  host: 66 print the same.  `docs/SNES.md` has the rest, and
  `lib/docs/snes_sdk.md` is the guide for writing a game.
- `nes.on_vblank(&routine)` and `snes.on_vblank(&routine)`: a routine of
  the program's that the vertical blank calls, for a game that writes to
  the picture chip itself.  A frame that takes too long then costs its
  own time, not a whole frame more.  On the NES the library sets the
  scroll position and the PPU's registers after it.
- `snes.map_hold(layer)` and `snes.map_changed(layer)`: a layer's copy in
  RAM is kept back until the picture in it is whole, and a program that
  writes into the copy itself has a way to say so.  `snes.font()` and
  `nes.font()` give the address of the library's font.
- `nesmmc1`: the last page of the cartridge's RAM is `nes.save`, for saved
  games; the header says "battery" and the variables have 7936 bytes.
- The library has guides for writing a game: `lib/docs/nes_sdk.md` and
  `lib/docs/gametank_sdk.md` (the second from the game Rail Gunner).
- Programs for the NES and the GameTank are built as with
  `%option romable` without saying so: the target file's `romable = true`.
  The build stops where a program writes into itself (an array or string
  with values, `math.rnd()`), where it built before and the write did
  nothing.  A program that has the option is built as before.
- GameTank: the target file's `memtop` is `$fd00`, where the startup code
  is, so a program need not say `%memtop $fd00`.  One that did not and was
  longer was built over the startup code without a message; it is refused
  now ("Program too long").
- Target files: `image_header` (bytes before a cartridge's image: an iNES
  header), and `image_bank_size` with `image_bank_tail` (the image's last
  bytes at the end of every bank).
- A 6502 target file's `output_extension` names a `RAW` program's file
  (`.nes`).

### Changed

- A field of a struct variable (`p.x`) is read and written at its address,
  not through a pointer, as upstream does it now.  On a 6502 that is
  absolute addressing: a small test program went from 593 to 559 bytes on
  the X16 (upstream's compiler: 597).
- The library is upstream's of 2026-11-28.  `arena` on the 68000 machines
  (and the virtual machine) takes the arena it works on as its first
  argument, an `arena.Arena` of the caller's: `arena.init(&&a, base,
  size)`, `arena.alloc(&&a, size)`, `arena.reset(&&a)`.  The llvm32 and
  llvm64 one too.  The 6502 arena is as it was.
- `qemu68k`: a program ends through the library's new
  `p8_sys_startup.terminate`, as upstream's do.

### Fixed

- NES: `txt.rvs_on()` and `txt.rvs_off()` did nothing (they print the
  codes 18 and 146, which `txt.chrout` did not know).
- A ROM program (`%option romable`, or a target that is always ROM) that
  writes to far memory on the 65816 did not assemble: the check for writes
  into the program took `[pointer]` and `@l address` for addresses.
- The address of a variable in far memory (`&map`, with
  `&ubyte[2000] map = $7f0000`) lost its bank where it was an argument of
  a call or part of an expression: it was taken as a pointer of 16 bits and
  widened.  It is a long constant now, as in an assignment.

### Known problems

- The `c64os` target builds no program: its modules are older than the
  standard library they sit on (`cx16.r0r1sl` and others are not there).
- The NES and SNES targets are new: the library's routines and memory
  layout may still change.

## 0.7.0

### Added

- GameTank: more of the GameTank SDK as Prog8 modules, with the SDK's
  names: `gametank_input` (gamepads and paddles), `gametank_banking`,
  `gametank_draw` (the blitter, directly), `gametank_sprites` (sprite
  sheets in sprite ram, frame tables), `gametank_drawqueue` (blits that
  the blitter's interrupt starts one after another), `gametank_text` (the
  SDK's 8 by 8 font), `gametank_random` (the SDK's numbers, for programs
  converted from C), `gametank_persist` (saves in the cartridge's flash),
  `gametank_midi_fm` (the SDK's older music player) and `gametank_util`;
  and `zlib`, an inflate for the 6502 (zlib6502, see the target's
  `NOTICE.md`).
- The signed remainder (`%` of `byte` and `word` values) on the 6502,
  65C02, 65816 and 45GS02 machines.  It stopped the code generator
  ("instruction not supported yet: mods"); upstream does not have it on a
  6502 either.  The result is as on the other CPUs: the remainder of the
  two without their signs, with the sign of the first.
- `sys.entropy()` on every target but the two Amigas: a `uword` to seed
  the random generator with (`math.rndseed(sys.entropy(), sys.entropy())`),
  another one at every call.  It is mixed from what the machine has: the
  raster line, timers and the jiffy clock on the Commodores, POKEY's
  random register on the Atari, the KERNAL's `entropy_get` on the X16,
  the clock, the mouse and the VIA on the Macintosh, the 200 Hz clock on
  the ST, `sys.ticks()` on the Z80, 6809 and 8086 machines and the host,
  the monitor's key-wait count on the Apple II.  Where a machine has
  nothing of the kind (`f256`, `rp6502`, `w65c816sxb`, `qemu68k`,
  `virtual`) the numbers are the same at every start.  p8p8's own: not in
  upstream's library.
- `-map` for the 8086 machines: the map of a `.COM` program has its
  addresses; that of an `.EXE`, whose code and data are a segment each, is
  one of sections, as on the 68000.
- `diskio` for the Atari 8-bit computers, through the OS's CIO calls: it
  works with whatever DOS is loaded (and with other devices that have
  files, as `H:`).  Files read and written, lines, whole files, the
  directory's list, delete, rename, exists.  No position in a file: the
  DOSes count in sectors.
- `diskio` for the Apple II with DOS 3.3, through DOS's file manager (and
  RWTS for the catalog's list).  DOS 3.3 keeps no length of a file, so
  `diskio.file_type` says what `f_open_w` makes: `BINARY` (a B file with
  the address and length that BSAVE writes; every byte comes back as
  written) or `TEXT` (a T file as Applesoft writes them: bit 7 set, ended
  by a 0 byte).
- The Apple II with ProDOS as a target (`-target prodos`): the machine and
  its library are the `appleii` target's; the program is a system program
  (a SYS file for `$2000`, memory up to `$bf00`) that ends with ProDOS's
  QUIT, and `diskio` is ProDOS's MLI: files of any type (`file_type`,
  `aux_type`), exact lengths, `f_seek` and `f_tell`, directories (`chdir`,
  `mkdir`, `rmdir`, `curdir`) and their list.
- A 6502 machine's target file that names another machine's library
  (`library = ../appleii`) has its own directory searched first, as the
  other CPUs' have: `prodos` has only its `diskio` there.

- A target for the Atari ST: `-target atarist` builds a GEMDOS program
  (`.tos`) for a 68000 with p8p8's 68000 code generator and vasm
  (`-Ftos`).  `textio` is on the VT-52 console and follows the screen's
  mode: 40 columns and 16 colours, 80 and 4, or 80 in black and white
  (`txt.width`, `txt.colors`; `txt.color` makes of a colour what the mode
  has).  `-run` starts Hatari.  `make stcmp` and `make stscreen` test it in
  Hatari, under a TOS image or its EmuTOS.  `diskio` is on GEMDOS's file
  handles, with longs for sizes and addresses (more than 64 KB in a file
  or in one read), and `sys.argc()`/`sys.argv()` have the command line.
  No GEM yet.
- A target for the classic Macintosh: `-target macplus` builds an
  application for a Macintosh Plus or a later 68000 Macintosh (System 4.1
  or later), as a MacBinary file (`name.bin`), with p8p8's 68000 code
  generator and vasm.  The program relocates itself when it starts.
  `textio` is a window of 80 columns and 25 lines in Monaco 9, black on
  white, with inverse text; the window can be moved, there is a menu
  bar with the desk accessories and Quit, command-Q or command-period
  ends the program, and at the program's end the window
  stays until a key is pressed.  Floats are the 68000 routines.
  `diskio` is on the File Manager: a file's data fork, longs for sizes
  and addresses, folders (`chdir`, `mkdir`, `rmdir`, `curdir`) and their
  lists with `*` and `?` patterns; a new file gets the type and creator in
  `diskio.file_type` and `diskio.file_creator` (a TeachText text file).
  No menus or drawing yet.  `math`'s five `_rom` names (`rndseed_rom`,
  `rnd_rom` and the others), `txt.setclr`, `txt.getclr` and `txt.setcc` are there for programs that
  are written for other machines too; `atarist` has the five `_rom`
  names as well.  `make maccmp` tests it on a Macintosh
  Plus in MAME (docs/MACPLUS.md).
- Floats for the 68000 machines that have no FPU: the Amiga 500 and the
  Atari ST build programs with floats now, with routines of p8p8's own
  (IEEE singles; add, subtract, multiply and divide rounded as an FPU
  rounds a single; the functions of `floats` right to six or seven
  digits).  `-floats soft` builds that way for `amiga1200` and `qemu68k`
  too; `-floats hard` on `amiga500` is the program for a 68020 with an FPU
  that it was before, and that upstream builds.

### Fixed

- 65816: a run of 16-bit code that named no register made the code
  generator write into memory that was not its own; in one of upstream's
  test programs (`testforloops.p8`) a variable's name in the assembly was
  damaged by it and the program did not assemble.
- GameTank: the startup code makes the three pins that switch the
  cartridge's bank outputs (the VIA's data direction register).  Without
  it banking did not work on the machine itself; the emulators did not
  show it.
- `macplus`: when the window was drawn again (after a desk accessory or
  another window had covered it), a character that the font has no picture
  of (those below 32, put there with `txt.setchr`) moved the rest of its
  line to the left.  Such a character is now drawn alone at its place, and
  putting one over another character clears the cell.
- 68000 code generator: a byte or word argument for an address register
  went through d0 after d0 had its own argument (seen with an `asmsub`
  that takes a `uword` in `A0` and something else in `D0`).
- 68000 machines: `sqrt()` of a uword could give 255, depending on what the
  code before it had left in a register (a fixed copy of upstream's
  routine is in the library's `common/`).
- Apple II, DOS 3.3: writing a file with `diskio` left the rest of a track
  (15 sectors) marked as used each time, so a disk filled up from writing
  one small file again and again.  A new file was opened twice, and the
  second time DOS forgot the track it had set aside.
- Apple II, DOS 3.3: a program that printed something and was started with
  `BRUN` did not get back to BASIC when it ended.  DOS's note of the stack
  pointer is now put back as the program found it.
- Atari: `diskio.rename` with a device before the new name
  (`"D2:OLD.TMP"` to `"D2:NEW.TXT"`) made a file named after the device
  (`D2`): the DOS takes the new name without one, and read it up to the
  colon.  The library leaves the device off the new name now.

### Known problems

- The `c64os` target builds no program: its modules are older than the
  standard library they sit on (`cx16.r0r1sl` and others are not there).

## 0.6.0

### Added

- A code generator for the 8086 (`src/gen8086.p8`, with a pass over its
  assembly in `src/peep8086.p8`): it writes assembly for nasm, with nothing
  that the 8086 and 8088 lack.  The library's number and string routines
  that most programs carry are 8086 assembly, and a routine in assembly
  that nothing uses is left out.  `-target dos` builds an
  MS-DOS `.COM` program: one segment of 64 KB.  `textio` is the BIOS's text
  screen (16 colours, the cursor, cells read and written, scrolling) and
  keyboard (a key without a character is 128 plus its scan code); redirected
  output and input go through DOS.  `asmsub` and `extsub` name the 8086's
  registers (`AL` to `DH`, `AX`, `BX`, `CX`, `DX`, `SI`, `DI`, `BP`, and
  `Pc` for the carry).  `sys.argc` and `sys.argv` are the command line,
  `sys.inp` and `sys.outp` the I/O ports, `sys.wait` times itself by the
  machine's timer chip and `sys.ticks` comes from the BIOS's timer.  `diskio`
  is DOS's file handles: files read and written (by lines too), `f_seek`
  and `f_tell`, `save` and `load`, delete, rename, directories made, removed
  and entered, and their lists (`directory`, `list_filenames`, `lf_...`).
  `-target dosexe` builds an `.EXE` file: the code in a segment of its own,
  data and stack in another, with the header written by the code generator
  (no linker).  Floats are IEEE doubles: the arithmetic is there with the
  8087's instructions and without them, and a program uses the 8087 when
  it finds one (`-floats hard` or `-floats soft`, or `floats` in a target
  file, leaves the other kind out).  `floats` prints 15 digits, and its `sin`,
  `cos`, `tan`, `atan`, `ln`, `log2`, `exp` and `pow` are series in Prog8.  `-run`
  starts the program in DOSBox-X, and `make doscmp`, `make dosexecmp`,
  `make dossoftcmp` and `make dosnofpucmp` compare what the test programs
  print there (on an emulated 8086) with the host.  `targets/i8086` is the library of
  the 8086 machines.
- The Apple II as a target (`-target appleii`): the II Plus with `-cpu 6502`,
  the IIe, IIc and IIgs.  `textio` on the 40 column screen through the
  monitor's routines (line input with its editing, the cursor, inverse
  text, the screen's memory read and written by row), keys without
  waiting, `sys.wait`.  The program is a binary file for `$2000` with
  DOS 3.3's four bytes before it.  No floats, `diskio` or graphics yet.
  `-run` starts it in bobbin, and `make a2cmp` compares the test programs
  there with the reference compiler's builds.
- The Atari 8-bit computers as a target that is finished enough to use
  (`-target atari`, the 800XL and the others with 48 KB or more): `textio`
  through the OS's screen editor and keyboard (line input with its editing,
  the cursor, inverse text, the screen's memory read and written as
  characters), keys without waiting, the BREAK key, the OS's clock
  (`cbm.TIME_LO`, `cbm.RDTIM`, `sys.wait`, `sys.waitvsync`).  The `.xex`
  has its run address, so DOS starts it.  No floats, `diskio` or graphics
  yet.  `-run` starts it in atari800, and `make ataricmp` compares the test
  programs there with the reference compiler's builds.
- A target file can give lines for the assembler after the whole program
  (`asm_end`; the Atari's run address is written with it).
- A 6502 machine's target file can say what `-run` runs (`run_command`,
  with `{file}` for the program), as the Z80 and 6809 machines' files do.
- `-map` writes the program's map, `name.p8map`: the address and the bytes
  of every block, subroutine and variable, in one text format for the 6502
  family, the Z80, the 6809 and the 68000.  `p8size` (`tools/p8size.py`,
  installed beside `p8c` when there is a `python3`) reports from it: the
  memory map, the largest blocks, subroutines and variables, the cost of
  each source file, what changed between two builds, and an exit status
  for a Makefile when less than a given number of bytes is left.
- The 6809 machines' target files say where the program's memory ends
  (`memory_end`: `$7e00` on the Color Computers and the Dragons, below
  BASIC's stack), and a program that with its variables does not end before
  it is an error of the assembler, where it was a program that overwrote
  the stack or, with the ROMs out, the upper memory.
- `diskio` on the Color Computers: `f_seek`, and the files of a drive
  listed (`lf_start_list`, `lf_next_entry`, `lf_end_list`, `list_filenames`)
  with `list_filename`, `list_filetype` and `list_blocks`, all of them or
  those that match a pattern with `*` and `?`, on any drive (`"*.BAS:1"`).
- `strings.pattern_match` and `pattern_match_nocase` on the 6809 machines.
- A `highram` module for `coco3`: the Color Computer 3's memory beyond its
  64 KB as data, with long addresses and the routines of the other
  machines' module (`get`, `put`, `getbyte`, `setbyte`, `fill`, `move`,
  and `size()`): 384 KB of a 512 KB machine, 48 KB of one with 128 KB
  (there it is BASIC's high resolution graphics memory).
- `-target coco3ram`: the Color Computer 3 for a program that has memory
  blocks of its own where BASIC is ($8000-$fdff), as `coco2ram` is for the
  Color Computer 2; calls of BASIC's routines put its blocks back for the
  moment.  On this target the code generator puts the variables that BASIC
  never has to see into that memory (target keys `upper_variables`,
  `upper_variables_end`, `lower_blocks`), which leaves about 2 KB more for
  the program in the user's editor; `sys.upperstart()` is where the memory
  after them begins.

- Programs of up to about 56 KB on `-target coco3ram`: when a program is
  too long for the memory below $8000, p8c puts the code of some of its
  blocks in the program's memory above (the library's modules that change
  the memory blocks, the variables with values and the code generator's own
  routines stay below).  LOADM cannot load that part, so it is at the end
  of the program's file and the program's first instructions read it with
  Disk BASIC's sector routine: such a program is started from a disk
  (`LOADM"NAME":EXEC`), not loaded into an emulator's memory directly.  A
  program that fits is built as before.  Target keys `high_code_end` and
  `high_loader`.

- `sys.ticks()` on `-target trs80m4`: a count of 60ths of a second, kept by
  an interrupt task of the DOS in a small resident module (P8TICKS), the
  same one that the LLVM branch of Prog8 installs.  It was always 0, so a
  program that waited for the clock to move never went on (the user's
  editor never saved its text for recovery).

- `-varshigh 0` with `-target coco2ram`: the same for the Color Computer 2,
  where it is the program's choice (without it the memory from $8000 on is
  the program's as before).

### Changed

- The Color Computer 3's `textio` and `highram` are in the shared
  directory (`shared_coco3_textio`, `shared_coco3_highram`) and put back
  the memory blocks they found, not BASIC's by number.

### Fixed

- `diskio.rename` on `-target trs80m4` uses the DOS's own call (@RENAM).
  It copied the file to the new name and deleted the old one, which fails
  when the disk has no room for the copy: on LS-DOS's system disk, where
  one small new file takes the last free space, a file could be written
  but not renamed.  The Model I and III DOSes have no such call in common
  and still copy.

## 0.5.0

### Added

- A code generator for the 6809 (`src/gen6809.p8`, with a pass over its
  assembly in `src/peep6809.p8`): it writes assembly for lwasm of lwtools.
  The machines:
  - `coco2`: the Tandy Color Computer 1 and 2.  The program is a DECB file
    for `LOADM` and `EXEC`, loaded at $0e00; text goes straight into the
    screen's memory, the keys are the ROM's.
  - `coco3`: the Color Computer 3, on whichever of its screens is on: the
    40 and 80 column ones too, and `txt.set_width` switches (BASIC's
    WIDTH).
  - `coco2ram`: the Color Computer 2 with 64 KB for a program that runs
    with the ROMs switched out: $8000-$feff is its memory, and its calls
    into the ROM (keys, floats, the disk) switch the ROMs in around them.
  - `dragon32` and `dragon64`: the Dragons (a DragonDOS binary; the same
    screen, keys and floats through the Dragon's ROM).
  - `sim6809`: a bare 6809 in usim09batch, the machine of the tests.
- On those machines: `asmsub` and `extsub` name the 6809's registers (`A`,
  `B`, `D`, `X`, `Y`, `U`, and `Pc`); floats are those of the BASIC in the
  ROM (five bytes, its arithmetic and functions; a float prints as BASIC
  prints it; none on `sim6809`); `diskio` on the Color Computers reads and
  writes Disk BASIC's files, through its sector routine alone (none on the
  Dragons); the `highram` module of `coco2`, `dragon32` and `dragon64` uses
  the upper 32 KB of a 64 KB machine as memory for data; `sys.progend()`,
  `sys.progstart()` and `sys.stack()`.
- `-target llvm16 -triple mc6809-coco` and `mc6809-sim`, as `prog8c-llvm`
  spells its 6809 profiles, name `coco2` and `sim6809`; `%address` and
  `-address` say where the program loads.
- A target file's `base` may have a `base` of its own.
- `make m6809cmp`, `cococmp`, `cocoramcmp`, `coco3cmp` and `dragoncmp`
  compare the test programs with the host, in usim09batch and in XRoar;
  `make cocosys` and `make coco3screen` test files, the upper memory and
  the 80 column screen there.

Nothing of this was run on a real machine: the Color Computers and the
Dragons are XRoar's.

### Library

- `targets/m6809`, the library of the 6809 machines (llvm16's modules, with
  the most carried routines of `conv` and `strings` in 6809 assembly, and
  the Color Computers' and Dragons' `textio`, `diskio`, `floats` and
  `highram`), and the targets `coco2`, `coco2ram`, `coco3`, `dragon32`,
  `dragon64` and `sim6809`.

## 0.4.0

### Added

- A target file can have `fixed_blocks_apart = true`: a block at an address
  is then placed there out of line, and the rest of the program (variables
  with values, strings) does not follow it.  The GameTank's has it, so a
  binary can be put at an exact place of the cartridge with a block and
  `%asmbinary`.

### Changed

- GameTank: the variables are in the golden ram ($600) by default, as
  `-varsgolden` puts them; the program is ROM, and they could not be
  written to where they were.  `-varshigh`, `-varsaddress` and
  `%varsaddress` still choose another place.  That goes for the variables
  with an initial value as well (an array or string with values stays in
  the program): they get their value from code at the start, which before
  only `%option romable` did, so that text output without that option
  printed every character in the first column.  A target file asks for
  this with `vars_golden = true`.
- GameTank: the program file is always the image of a 2 MB flash cartridge
  (`name.gtr`), with the program at its end, as it was for a program with
  overlays only.  `-noimage` writes the program alone (`name.bin`), as
  before.  A target file asks for this with `image_size` and `image_ext`
  (the names `overlay_image_size` and `overlay_image_ext` are still read).

### Fixed

- An `asmsub` or `extsub` with the name of a builtin function (`poke`,
  `msb`) was accepted; it is an error, as it is for a `sub` and in
  `prog8c`.

### Library

- GameTank: `gametank_audio` and `gametank_music`, Prog8 versions of the
  GameTank SDK's audio and music sources, and the SDK's boot jingle, which
  `gametank.sdk_init()` plays now.
- GameTank: one mirror each of the banking register (`banksMirror`, at $00)
  and of the blitter flags (`flagsMirror`), used throughout; `cartbank`
  keeps the ROM bank's number at $01 itself.

## 0.3.1

One fix for the 6502 code generator.

### Fixed

- A variable named `a` in a block with `%option no_symbol_prefixing` made
  the 6502 code generator's programs compute wrong values: 64tass took the
  operand of `inc a`, `asl a` and the like for the variable.  The
  accumulator's instructions are written without an operand now (`asl`,
  `ina`).
  Assembly written by hand, a library's too, is not changed by this, so a
  symbol named `a` in such a block gets a warning.

## 0.3.0

A Z80 code generator, for CP/M and the TRS-80 Models I, III and 4;
overlays, for programs larger than a machine's memory; and struct
variables, which Prog8 has now.  The language follows Prog8 master at
32f82e9e1 and the LLVM branch at 62101daa8.
[docs/DIFFERENCES.md](docs/DIFFERENCES.md) lists where p8p8 still does not
behave as `prog8c` does, and what it has of its own.

### A Z80 code generator: CP/M and the TRS-80

- `-target cpm` builds a CP/M program with z88dk's z80asm, and `-run`
  starts it in tnylpo.  (A Z80 machine is a target of its own, with
  `cpu = z80` in its target file; prog8c-llvm's spelling,
  `-target llvm16 -triple z80-cpm`, means the same.)  Bytes, words and
  longs, calls, loops, structs, text, keys, memory and floats work.  A
  program with floats is linked by z88dk's `zcc` with its 32-bit maths
  library (`Z88DK` names z88dk's directory); one without needs only its
  assembler.  `make z80cmp` compares with the host (68 test programs print
  the same, none different; the others do not run on the host), and
  `make z80ref` with prog8c-llvm's build for CP/M, which is the reference
  for floats (73 the same, none different).
- `-target trs80`: the TRS-80 Model I and III with a DOS.  The program is
  a command file (`.cmd`), which p8c writes itself.  Text goes straight
  into the screen's memory, letters are shown as they are, and letters
  typed come small unshifted on both models.  The test programs print on a
  Model I in trs80gp what they print on the host (`make trs80cmp`), and on
  a Model III with TRSDOS 1.3 and with LDOS (`make trs80cmp3`).
- `-target trs80m4`: the TRS-80 Model 4 in its own mode (TRSDOS 6, LS-DOS
  6), with an 80 by 24 screen through the DOS's supervisor calls
  (`make trs80cmp4`).
- Both TRS-80 targets have a `trs80` module (`model`, `dos`,
  `has_lowercase`, `caps_lock`, `capitals`), as prog8c-llvm's TRS-80
  profiles do.  What is a machine's own is in its target file: the console
  and key routines, for CP/M as well.
- More of the system on the Z80 machines: `sys.wait` and `sys.waitvsync`
  (by counting; `sys.ticks` is 0 where there is no clock), `sys.inp` and
  `sys.outp` for the Z80's I/O ports, and on CP/M the command line
  (`sys.argc`, `sys.argv`) and files: a `diskio` module through the BDOS
  with reading and writing by pieces and by lines, load and save, delete,
  rename, exists and the directory.  The TRS-80 targets have the same:
  files through the DOS's own calls (TRSDOS 2.3 and 1.3, LDOS 5, TRSDOS 6),
  with names as other machines write them (`data.txt` is `DATA/TXT`), and
  the command line that the DOS hands a program.
- The Z80 machines have a library of their own (`lib/targets/z80`), and
  its most used routines are Z80 assembly: the digits of numbers, reading
  numbers, and the length, copying and comparing of strings.
- A subroutine's variables are in fixed places, as on the 6502, and a
  subroutine may still call itself, directly or by way of others: a call
  that can come back into the calling subroutine keeps that subroutine's
  variables on the stack over it.  Nothing changes for a subroutine that
  does not do this.
- A Z80 program can call routines of z88dk's C library: an `extsub` without
  an address is one, by its own name (`extsub malloc(uword size) -> uword`).
  Such a program is linked by `zcc`, and `-Xlink` passes it more options.
- `%asm` on a Z80 machine: Z80 assembly as it stands, for z88dk's z80asm.
  A name of the program has two underscores for each dot (`txt.plot.col`
  is `_txt__plot__col`).  Subroutines written wholly in assembly
  (`asmsub`) are not there yet.
- A pass over each subroutine's assembly takes out loads, stores and moves
  that are not needed; the generator moves words as words, uses constants
  directly, and passes up to three arguments of a call in A, HL and DE.
  Variables without values are not bytes in the program's file.
  Multiplications by constants are additions, long multiplication and
  division work in registers, and a long sum is two word additions.
  `-noopt` gives the plain code.  `make z80bench`, whose loops no compiler
  can work out beforehand: 2.6 seconds in 1,838 bytes, where prog8c-llvm's
  build takes 2.8 seconds in 16,479.  An editor for the TRS-80 Model 4 is
  29,347 bytes (prog8c-llvm's: 29,921), and its 128K version 38,161
  (39,889).

### Overlays (an extension)

- Overlays, an extension, on the Commander X16: a block with `%overlay n`
  has its code in RAM bank n.  The compiler writes the calls into an
  overlay, between overlays and back; the block's variables and strings
  stay in main memory.  `p8c` writes a loader as `name.prg` and the main
  program with all overlays as `name.non`.  On other machines the
  directive is ignored.  `make overlaycheck` runs the tests in x16emu, as
  65C02 code and as 65816 code.
- Overlays on the C64 and the C128, in a RAM Expansion Unit: an overlay is
  fetched into a window of main memory (4 KB) when its code is called.
  `name.prg` is the program, and it reads its overlays from `name.non` into
  the REU at the first such call.
- Overlays on the MEGA65: kept in bank 4 and 5 of its memory, and copied
  into a window of 8 KB at $a000 by the DMA controller.
- A call into an overlay is about twice a plain call: on the X16 without
  the ROM's far call (20,000 calls: 15 jiffies, from 37; 8 for plain
  calls), on the C64 150 jiffies from 398 (76 plain).  An overlay that is
  brought in is copied by its size, not the window's (4,000 calls into two
  overlays in turn on a C64: 72 jiffies, from 1,162).
- X16: the RAM bank a program's main part chooses stays its own.  Code in
  an overlay may call a subroutine there that chooses a bank for the
  program's data and leaves it chosen; the overlay comes back for its own
  code, and the main program finds its bank as it left it.
- Overlays on the GameTank: `%overlay n` is bank n of the cartridge (128
  to 254), with what the block includes as assembly or binary beside its
  code, and `p8c` writes the whole 2 MB cartridge as `name.gtr`.
- `-overlayinfo` lists every block of a program, the library's too, with
  its bytes and whether it could go into an overlay or why not (the
  compiler's own runtime, a name that assembly uses, an interrupt handler,
  a subroutine that chooses a bank, variables kept in assembly code).
  Blocks of the library can be named in an `%overlay` list.
- `-meminfo` lists the blocks and subroutines in each overlay with their
  bytes, and what the overlays cost in main memory (the ways in, the ways
  out and back, the code they share).
- An interrupt handler in an overlay is an error where the compiler can see
  it being installed; assembly that calls a subroutine in another overlay
  by its full name gets a warning.
- `%option overlay_data` in a block of an overlay: its strings, its arrays
  with values and the string literals only its code uses are in the overlay
  beside the code (on the GameTank: out of the fixed bank), and routines of
  the library are called with the overlay still in the window, so that
  they can print, copy or unpack what is there.
- The number of an `%overlay` can be the name of a constant
  (`%overlay banks.TITLE, title`).
- X16 and GameTank: the way into an overlay is nine bytes of main memory
  for each subroutine (24 and 33 before), with what they share written
  once for each overlay.
- `%option overlay_safe` in a block of the program: it is called like the
  library from an `overlay_data` block, for a decompressor or a copy
  routine of your own that is handed data in an overlay.
- An overlay that the program names but whose subroutines nothing calls is
  reported, and the program is still built as one with overlays (it was
  built in one piece without a word).
- `%overlay n, name, name...` at the top of a module lists the blocks and
  subroutines of an overlay in one place, with nothing in the blocks
  themselves.
- `-nooverlays` builds a program in one piece whatever its `%overlay`
  directives say.
- `%overlay n` in a subroutine puts that one subroutine into the overlay:
  the way to move code out of `main`.
- [docs/OVERLAYS.md](docs/OVERLAYS.md): a guide to overlays.
- A program with overlays whose variables are put into the overlay window
  (`-varshigh` on the C64, for one) is refused; it was built and went wrong
  when an overlay was brought in.

### Closer to the reference compiler

- Follows Prog8 master at 32f82e9e1 and the LLVM branch at 62101daa8 (the
  library and the reference material; the Amiga has a new `hwinfo` module).
- Struct variables, as upstream has them now: `Point p`,
  `Point p = [1, 2]`, `Point p = Point:[x=1, y=2]`, with `p.x`, a copy of
  the whole struct (`q = p`), `&p` and `&&p` (in the data of arrays and
  other instances too), a struct type declared inside a subroutine, and one
  at a fixed address (`&Point regs = $d000`).  They are fixed storage, also
  inside a subroutine, where field values are data that is there when the
  program is loaded.  On every code generator.  What upstream refuses is
  refused in its words (a struct compared, given a number, a wrong value
  for a field).
- The end of a `for` loop's range is checked as upstream checks it: a value
  that is not a number must have the loop variable's own type
  (`for long k in 0 to wordvalue` is "range end value is incompatible with
  loop variable type"), unless the start is a variable or expression of
  that type, which widens the end.  Programs that upstream rejects were
  accepted before.  Write `0 to wordvalue as long`: the cast now belongs
  to the end value, as in upstream's grammar, where p8c took it for a cast
  of the whole range and refused it.
- `value in a to b` is checked as upstream checks it: an end of the range
  that is not a number must fit the type of the value ("incompatible range
  value type").
- A call of a label with arguments is "cannot use arguments when calling a
  label", as upstream has it.
- Three programs that were compiled into something else than was written
  are errors, as on the LLVM branch: the remainder of a float (`f % 2.0`
  divided; use `floats.mod()`), `repeat` with a constant count below zero
  (it ran 256 minus that many times), and an array filled from a range
  whose ends are not constants (it was filled with zeros).
- On the 6502 a struct instance without values is in the BSS section
  (`prog8_struct_instances_bss`), as upstream has it: cleared at startup,
  not part of the program file, and in RAM when the program is in a ROM.
  It was zeros in the program file.

### The compiler itself

- `-asm` (an option of p8p8's own) writes the assembly of p8p8's code
  generator and stops: for whoever assembles and links it their own way.
  No assembler has to be installed for it.
- `-meminfo` (and `-verbose`) prints after a 6502 program is built where
  the main program is, how many bytes it takes and how many are free below
  the machine's top of memory, and the same for each overlay with the
  sizes of the loader and of the program's file.
- A target file can be made from another: `base = file`.
- `tools/checkprobe.py` counts upstream's errors of every form (its
  constant folding's "Error:", "Syntax error:", an internal error); it
  took those programs for accepted.

### Faster and smaller programs for the 65816 and the 45GS02

- 65816: far memory at a known address is read and written with the CPU's
  24-bit addresses (`lda $040000`, `sta $040010,x`), not through a pointer,
  and plain loads and stores go straight between the register and far
  memory.  A loop that fills and sums a far array of 200 bytes 300 times
  takes 11 jiffies on a C64 with a SuperCPU where it took 24, and the test
  of far data is 1,789 bytes where it was 2,989.
- 45GS02: a long in far memory is fetched and put back with one 32-bit
  instruction each (the test of far data: 3,199 bytes, from 3,345).

### Fixed

- The launchers of the VIC-20 with 8 KB or more (`vic20plus8`,
  `vic20plus24`) reset the machine at the end of a program that used zero
  page BASIC needs, as the unexpanded VIC-20's and the other machines' do;
  a program with `%zeropage basicsafe` returns to BASIC as before.

## 0.2.0

Three new code generators (65816, 45GS02, 68000), some hundred and fifty more of
the reference compiler's checks, and the compiler on more hosts.  The
language follows Prog8 master at df16719e7 and the LLVM branch at
e261d6c6d.  [docs/DIFFERENCES.md](docs/DIFFERENCES.md) lists where p8p8
still does not behave as `prog8c` does, and what it has of its own.

### New code generators

- `-cpu 6502|65c02|65816` chooses the CPU of a 6502 machine's program.  For
  the 65816, runs of word arithmetic on variables are done in the 16-bit
  accumulator, comparisons and rotations among them, and a loop of
  such runs stays 16 bits wide from its start to its end: a loop of word
  arithmetic takes 26 jiffies on a Commander X16 where the reference
  compiler's 65C02 code takes 106.  The programs run on
  `x16emu -c816` and VICE's `xscpu64` (`make emucmp816`, `emucmp64816`).
- A code generator for the 45GS02, the MEGA65's CPU, which
  `-target mega65` now writes code for (`-cpu 6502` for plain 6502 code).
  Longs are loaded, combined, compared and stored with the 32-bit
  instructions (`c = a + b` is four instructions), which makes a test of
  long arithmetic 876 bytes where the 6502 code is 1,501.  Long results
  and returns go through the 32-bit register, and multiplication and
  division use the MEGA65's arithmetic unit, for bytes and words too.
  `make emucmp65` compares the two kinds of code for every test program in
  xmega65, and `tools/benchmega65.sh` times loops (frames, 45GS02 code
  against 6502 code): long additions 48 against 65, long comparisons 63
  against 71, long multiplications 1 against 18, word multiplications 9
  against 40, word divisions 13 against 72.
- 45GS02: a word variable in the zero page is counted with `inw` and `dew`.
- A first 68000 code generator: `-target qemu68k -build` (or `-o`, `-run`)
  writes assembly for vasm, links with vlink and runs in QEMU;
  `-target amiga1200` and `amiga500` write an AmigaOS program, with
  `%option amiga_chipram` blocks in chip memory.  Variables and
  temporaries live in CPU registers where they can; on six small
  benchmarks (`tools/bench68k.sh`, an Amiga 500 in Copperline) the programs
  take between 0.68 and 0.80 times as long as the reference compiler's
  (0.57 to 0.87 on an Amiga 1200) and are about 10% smaller.
- `-codegen upstream` for the 68000 machines: `prog8c-llvm`'s back end
  builds the program from p8p8's IR (`make qemucmpir`: 37 programs, all the
  same as from the source).  For that the IR has the target's options,
  register slots for D0-D7, A0-A6 and FP0-FP7, library offsets in decimal,
  the equates of extsubs, and the registers that several return values
  come back in.

### Far memory (an extension)

- On the MEGA65 and on a C64 with a SuperCPU (`-cpu 65816`) a long is an
  address of data.  Memory mapped variables and arrays
  (`&ubyte ATTIC = $8000000`, `ATTIC[i]`), `@(...)`, `peek` and `poke` and
  their relatives, with a constant or with a long that the program works
  out (`@(base + i)`, `base[i]`); `&` of a far variable is a long.  The
  target's file says how many bits (`far_address_bits`).  Pointers stay
  words, and a block that is copied stays inside one 64 KB bank; each
  access goes through a zero page pointer, which is not fast yet.
- The library module `farmem` for those two machines: `copy` and `fill`
  with long addresses (the MEGA65's DMA, the 65816's block moves).
- `make farcheck` runs the tests of far memory on three emulators: the
  65816's four long addressing modes and the 45GS02's `[zp],z` written by
  hand, then the compiler's own code and the library's on the MEGA65 and
  the SuperCPU.

### Closer to the reference compiler

- Follows Prog8 master at df16719e7 and the LLVM branch at e261d6c6d: `petgfx`
  with drawing modes, `clear_screen` and `line`, on the X16 as well; the Amiga
  `sprites` module; the Amiga `text` module is `gfxtext` now.
- Follows Prog8 master at 8f50c2ed1 and the LLVM branch at a7076bf71 (the
  library and the reference material).  A struct field that is a struct is
  refused with upstream's new message.
- About seventy checks that upstream makes and p8p8 did not, with
  upstream's messages (`tests/bad_upstream.p8` has a sample): a long used
  as an address or a pointer used as a long where addresses are words, the
  name of a subroutine used as a value, a cast that would cut a constant
  down (`300 as ubyte`), pointers to different things assigned to each
  other, struct and union initializers, enum values, `private public`,
  `[rows,cols]`, a BASIC program that does not load at BASIC's address,
  and more.  Of the 1,143 programs taken out of upstream's unit tests
  (`tools/kttests.py`), 8 that it refuses still build and 3 that it builds
  do not.
- Another seventy of upstream's checks, found by running every example of
  its documentation through both compilers again: variable tags that do
  not exist or do not apply, numbers where booleans belong and the other
  way round, a subroutine with several values used as one, the rules for
  register parameters and bank subroutines, struct field kinds, `sizeof`
  of things without a size.  `tests/bad_upstream2.p8` has a sample.
- Found by reading upstream's documentation against p8p8, and put right:
  `ubyte a, b, c = 42` gave the value to `a` only; `pointer^^.field`
  followed the pointer twice; the difference of two pointers was in bytes,
  not elements; an array of two-byte structs was split like a word array;
  `for x in array step -1` ran forwards; a subroutine with several values
  that ended without a `return` gave the last call's; enum members above 255
  were cut to a byte; `value as bool` looked at the low byte only;
  `sizeof()` of a string variable was a pointer's; a constant without a
  type is a long.
- From upstream's unit tests (`tools/kttests.py`): `offsetof(Struct.field)`;
  struct types are defined for the assembler (`#size(p8t_Node)`,
  `#p8t_Node.p8v_value`); `Name::MEMBER` through an alias of an enum; the
  address of an element of a constant address, of a word that holds one and
  of a memory mapped array (the last gave the array's address, without the
  index); constants that are a block of `memory()` or a string;
  `return other()` between subroutines that return nothing; a constant
  float cast to an integer is worked out by the compiler.
- More from upstream's documentation.  New: `setlsb`, `setmsb`, `rsave`,
  `rrestore`, `memory("name")` alone, `for ... via .field until node` and
  such a loop without a declared variable, `%asminclude` and `%asmbinary`
  inside a subroutine or as all of an asmsub, an enum's members for
  assembly (`p8c_Enum_MEMBER`), `[6] * 10` for an array of words, floats in
  `%assert`, `repeat 2.5`, `clamp` of a long and `in` with an array of
  longs or floats for the 6502, `-h`, `-help`, `-target llvm`.
- New: a loop's own variable can be used before the loop; a label can be
  called; `math.sin8u()` and its relatives, `math.log2()`, `math.diff()`
  and `strings.isdigit()` of constants are worked out when compiling; the
  `.bankedcalls` file; `-run program.p8 -- arguments`; the options
  `-address`, `-D`, `-O`, `-Xlink`, `-clang`, `-breakinstr`, and upstream's
  names `-noasm`, `-dumpsymbols`, `-ignorefootguns`.
- A constant declared without a type counts as the number it is inside an
  expression (`v + A` with `const A = 200` is byte arithmetic), as
  upstream has it.
- Constants as upstream works them out: `&`, `|` and `^` of signed byte
  or word constants give the unsigned pattern (`-1 & -15` is 241), a long
  written past its range wraps (`-2147483649` is 2147483647),
  `math.atan2()` of constants is a constant, and `1.0 to 3.0` fills an
  array of floats.  A number of more than 32 bits is refused on the 6502
  machines also where it is folded away (`lsb($1_0000_0012)`).
- Refused now, as upstream does: a statement in a block outside any
  subroutine, and the assignment of one array to another.
- The names of structs, blocks, aliases, enums and fields cannot be keywords;
  an enum needs a member; `%option amiga_chipram` is for the Amigas.
- A variable may be declared in an `unroll` loop, as upstream allows.
- `@alignword`, `@align64` and `@alignpage` were checked and then ignored.
- `@zp` and `@requirezp` are told apart, as upstream does: what `@requirezp`
  names is placed first and is an error when it does not fit ("no more
  free space in ZP"), what `@zp` names is placed when there is room.  Both
  work for longs, floats and arrays without values, and on parameters.
- Directives that p8p8's 6502 code generator took no notice of now work as
  upstream's: `%zpallowed`, `%zpreserved`, `%varsaddress`, `%jmptable` and
  `%breakpoint` (the breakpoints are listed for VICE's monitor).  `%assert`
  took any expression with a name in it for not constant.
- A library (`%output library`) begins with a jump to `main.start`, with
  `main` and its jump table right after it; it had a program's startup code
  there.
- The blocks of a program come right after its startup code, `main` first,
  as upstream lays a program out; the code for the variables' initial
  values was in between, where a cartridge's header lines wrote over it.
- A block's assembly, labels, included files and subroutines are written in
  the order of the source (the block's own chunks used to come first).
- Programs for ROM (`%option romable`): the variables have to be moved to
  RAM and floats are not available, as upstream requires, and the assembler
  now stops when anything in the program, the library's assembly included,
  writes to an address inside the program.
- `%asmbinary` and `%asminclude` find a file by its path as it is written,
  from where the compiler runs, as well as beside the source.
- Struct fields may share a line.  The 6502 code generator converts longs
  to floats and back, and returns a float next to other values.
- On the C64, C128 and PET the virtual registers R0-R15 are in the zero
  page with `%zeropage kernalsafe` and `full`, as upstream has them, so
  assembly can use `(cx16.r0),y`.
- An in-place operation on `@(address)` works the address out once, as
  upstream does: a call in it was made twice.
- Without `-check`, `-ir` or another option that says what to do, a program
  for an llvm target is compiled to its `.ll` file, as `prog8c` does it;
  0.1.0 only checked it.  Programs for 68000 machines are built.

### The compiler itself

- An IR file as input: `p8c program.p8ir` builds the program from the IR
  that `p8c -ir` wrote, to the same bytes as from the source
  (`make irroundtrip`).  IR written by upstream mostly does not build: it
  uses instructions p8p8's back ends do not have.
- The compiler itself builds for llvm32 (WebAssembly with WASI) and runs
  under wasmtime, where it checks programs and writes assembly, IR and
  LLVM IR; `make wasihost` compares its output with the native compiler's.
- The compiler runs on 32-bit ARM and RISC-V Linux as well (cross-built, or
  built there from its LLVM IR); on a 32-bit machine programs are for that
  machine by default.  `-Xcompile` passes an argument to clang.
- `make cross` builds and packs the compiler for a 32-bit machine, and
  `make BOOT=p8c` builds it with a p8c that is already installed, which is
  what `make` does on a 32-bit machine.
- `-target llvm32` takes its platform from a triple profile in the library
  (`-triple`): WebAssembly as before, and 32-bit ARM and RISC-V Linux.
- A target's custom launcher is told whether the program leaves the zero
  page as BASIC needs it (the assembler symbol `prog8_zeropage_safe`), and
  the MEGA65's resets the machine at the end when it does not, as on the
  other machines; before, such a program fell back into a BASIC that could
  not go on (`?SYNTAX ERROR`).

### Faster and smaller programs for the 6502

- On upstream's benchmark program p8p8's 65C02 code now scores 5242 where
  the reference compiler's scores 5203 (it was 4516); for the 65816, 5288.
- 6502: a multiplication by a constant with few bits set is shifts and
  additions in line, not a call of the general routine.  A loop over a word
  array that multiplies by 37 went from 168 to 63 jiffies on an X16 (the
  reference compiler's code takes 64); `tools/bench65.sh` measures this.
- Faster 6502 code for bytes through a pointer with a byte index, sums of
  such bytes, words that bytes are added to, and a constant times a variable.
- Float expressions on the 6502 keep their result in the ROM's FAC1 from
  one operation to the next and take variables and constants from where
  they are; a word times itself uses the library's square routine.
- Programs with floats need 250 bytes less memory: the float registers of
  library routines that the program does not call no longer get a place.

### Fixed

- Fixed, on every target: an element of an array that is a field of a
  struct (`p.values[i]`) was read through the field's first bytes as if they
  were a pointer; `^^Thing t = []` at block level made an empty array where
  an instance belongs; and a `str` parameter compared with a string compared
  the two addresses, not the text.  On the 6502 a struct instance without
  values was not defined at all.
- Several return values are all computed before any is put in its place.
  On the 68000 a division in a later value overwrote an earlier one.
  Floats among several return values have slots of their own (s25 on), as
  upstream numbers them.
- Fixed: `pokel(address, -5)` stored 251: a value narrower than what is
  stored lost its sign.
- Fixed: an address of more than 16 bits in `@(...)`, in `peek` and `poke`
  and their relatives, or as an indexed constant was accepted on the 6502
  machines and cut to 16 bits without a word.  It is refused, as upstream
  refuses it ("invalid address type for memory access").
- Fixed: a program for the 65C02 or the 65816 with assembly text that ends
  in `.cpu "default"` was plain 6502 from there on and did not assemble;
  64tass gets the program's CPU on its command line now.
- Fixed: a program with more than 65,535 IR registers was compiled wrongly
  without a word (the numbers began again at zero).  p8p8's own source had
  reached that size.  For the llvm targets subroutines now share register
  numbers, so the size of a program does not matter; for the others it is an
  error.  The seed is new: the one before cannot compile this source.
- Fixed: a block with an address of its own (`data $9000 { ... }`) that
  was not the last block of the program took everything after it along
  to that address.  Such blocks now come after all the others, lowest
  address first, as upstream orders them.
- Fixed: the parser of `%ir` blocks wrote outside its operand table.
- Put right: `pokemon()` was compiled as `pop()`; `msb()` and `msw()` of a
  64-bit value took the top of the low half; `float in [1.0, 3.5]` compared
  whole numbers; `@align64` and the other alignment tags were not applied
  to every array on the hosted targets; `monogfx` did not build (a
  subroutine's `@shared` array that only a nested subroutine's assembly
  names was dropped).
- Fixed for the 6502: a subroutine declared in a subroutine that is itself
  declared in one was put in the wrong scope and could not be called
  (upstream's `lineclip` has one now).
- Fixed for the 68000: a float cast to an integer was rounded, not cut off.
- Fixed in the LLVM back end: the complement (`~`) of a byte or word right
  after arithmetic on a wider type was written as invalid LLVM IR.

### Measuring and comparing

- `tools/benchx16.sh` runs upstream's benchmark program on a Commander X16
  built by the reference compiler and by p8p8.
- `tools/benchp8vi.sh` times a command of the editor p8vi on an Amiga 500,
  built by both compilers: `:%s/5//g` on its sample text takes 2.97 s from
  p8p8 and 3.56 s from the reference compiler.
- `make coppercmp` compares the screens of upstream's Amiga examples in the
  Copperline emulator, `make amigacmpfloat` the float program on an Amiga
  1200 with an FPU.

## 0.1.0

The first release.  p8p8 is new: it has been run on few programs, and
[docs/DIFFERENCES.md](docs/DIFFERENCES.md) lists where it does not behave
as the reference compiler `prog8c` does.

What is in it:

- **The language** of Prog8 as upstream has it at commit e13ac65c7 (after
  14.0-BETA3): its whole grammar, and the checks of the reference compiler
  that have been ported, with its wording.
- **6502 and 65C02 machines**, with a code generator of p8p8's own that
  writes 64tass assembly: `c64`, `c128`, `cx16`, `pet32`, and the machines
  the library adds (`plus4`, `vic20` and its variants, `mega65`, `f256`,
  `gametank`, and others).  The library's README says how far each has
  been tried.  Any other machine is a properties file.
- **The host**, through LLVM and clang (`llvm64`), which is how p8p8
  compiles itself; also WebAssembly (`llvm32`) and the 6502 through
  llvm-mos (`llvm16`).  Host programs can read keys in raw mode and follow
  the terminal's size.
- **The virtual machine's IR** (`-target virtual -ir`), in upstream's
  `.p8ir` format; upstream's virtual machine runs it.
- **The command line** of `prog8c` where both have the option, and
  `-report <dir>`, which collects everything about one run for a report of
  a problem.
- **Archives** for macOS (arm64), Linux (x86-64, glibc 2.39 or newer) and
  Windows (x86-64).  clang is needed for host programs, 64tass for 6502
  programs.  p8p8 can also be built from this repository with clang alone.

What it was checked with: programs built by p8p8 and by the reference
compiler print the same in the virtual machine, as native executables, and
in emulators of the Commander X16 and the Commodore 64; all of upstream's
C64 and X16 examples build; p8p8 compiled by itself reproduces itself.

Not in it: an optimizer in the front end, the 68000 targets, the 65816 and
the 45GS02, a virtual machine, a language server.
