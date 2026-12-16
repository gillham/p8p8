%import textio
%import diskio
%import conv
%import rp6502_xram
%import rp6502_vga
%import rp6502_process
%import rp6502_input
%import rp6502_sound
%import rp6502_music
%zeropage basicsafe

; The library on a real Picocomputer 6502, second part (the first is hwtest.p8): not
; part of a suite, to be run by hand on the machine, with a USB mouse and a gamepad
; plugged in.  Built with three files in the ROM:
;
;   p8c -target rp6502 -asset greeting=tests/rp6502/assets/greeting.txt
;       -asset $10100=tests/rp6502/assets/xram.bin -asset $c000=tests/rp6502/assets/main.bin
;       tests/rp6502/hw/hwtest2.p8
;
; What it tries: the program starting itself again with arguments (EXEC), the files in
; the ROM, overlays (the two pictures' code is in two of them), the music player, a
; scene of tiles, text and sprites, sprites that are turned, the mouse and the pointer,
; a gamepad.  After what needs eyes and ears it asks, and y, n or s (skipped) is the
; answer.  Every line is on the screen and in the file hwtest2.txt, which is written
; again after each part.

%overlay 1, scene
%overlay 2, turning

main {
    uword report = memory("report", 4000, 1)
    uword used = 0
    ubyte failed = 0
    ubyte passed = 0
    ubyte[80] line

    ubyte[] song = [
        2, 96,
        rp6502_sound.WAVE_SQUARE, 12, 6,        60, 2,  64, 2,  67, 2,  72, 4,  67, 2,  64, 2,  60, 4,  0, 2,   255,
        rp6502_sound.WAVE_TRIANGLE, 15, 0,      36, 8,  43, 8,  36, 4,                                          255
    ]
    ubyte[] zap = [ $00,$30,15,  $00,$2c,14,  $00,$28,13,  $00,$24,12,  $00,$20,11,  $00,$1c,10,  $00,$18,$89,  0,0,255 ]

    sub start() {
        if rp6502_process.args() == 3 {
            ; the second run: the report so far is in the file
            uword end = diskio.load_raw("hwtest2.txt", report)
            if end != 0
                used = end - report
            ; (the counts are not in the file: this run's are added to the two before)
            passed = 0
            say("arguments of the second run: ")
            say(rp6502_process.arg(1))
            say(" ")
            say(rp6502_process.arg(2))
            say("\n")
            check("started again with its arguments", rp6502_process.arg(1)[0] == 's' and rp6502_process.arg(2)[0] == 'r' and rp6502_process.arg(2)[2] == 'n')
        }
        else {
            say("p8p8 hardware test 2, Picocomputer 6502\n")
            say("-- starting again (EXEC)\n")
            save()
            void rp6502_process.exec_with(rp6502_process.arg(0), "second", "run", 0)
            say("errno ")
            num(rp6502.ria_errno_lo)
            say("\n")
            check("started again with its arguments", false)
        }
        save()
        assets()
        save()
        overlays()
        save()
        music()
        save()
        pictures()
        save()
        mouse()
        save()
        gamepad()
        say("passed ")
        num(passed)
        say(", failed ")
        num(failed)
        say("\n")
        save()
        txt.print("the report is in hwtest2.txt\n")
    }

    ; ---- files in the ROM ----
    sub assets() {
        say("-- files in the ROM\n")
        bool named = false
        if diskio.f_open("ROM:greeting") {
            ubyte n = diskio.f_readline(&line)
            say("ROM:greeting says: ")
            say(&line)
            say("\n")
            named = n != 0
            diskio.f_close()
        }
        check("a file under a name (ROM:greeting)", named)
        ubyte k
        for k in 0 to 7
            line[k] = rp6502_xram.peek8($0100 + k)
        line[8] = 0
        say("in XRAM at $0100: ")
        say(&line)
        say("\n")
        check("a file loaded into XRAM", line[0] == 88 and line[7] == 65)
        for k in 0 to 7
            line[k] = @($c000 + k)
        say("in memory at $c000: ")
        say(&line)
        say("\n")
        check("a file loaded into memory", line[0] == 77 and line[7] == 65)
        check("a name that is not there", not diskio.f_open("ROM:nothing"))
    }

    ; ---- overlays ----
    sub overlays() {
        say("-- overlays\n")
        uword sum = 0
        ubyte k
        for k in 1 to 20 {
            sum += scene.mark(k)
            sum += turning.mark(k)
        }
        ; scene.mark(k) is k + 100, turning.mark(k) is k * 3
        say("sum over 40 calls: ")
        num(sum)
        say("\n")
        check("two overlays called in turn 20 times", sum == 20 * 100 + 210 + 630)
    }

    ; ---- the music player ----
    sub music() {
        say("-- music\n")
        txt.print("a short tune of two voices, with a falling effect in its middle\n")
        rp6502_music.init($fe00)
        rp6502_music.play(&song, false)
        uword frames = 0
        bool effect_ok = true
        while rp6502_music.playing and frames < 600 {
            if frames == 60
                effect_ok = rp6502_music.effect(1, &zap, 5)
            rp6502_music.tick()
            sys.waitvsync()
            frames++
        }
        rp6502_music.stop()
        rp6502_sound.psg_off()
        say("frames the tune took: ")
        num(frames)
        say("\n")
        ; 20 steps of a tenth of a second
        check("the tune ended by itself in about 2 seconds", frames >= 100 and frames <= 150)
        check("the effect was taken", effect_ok)
        ask("heard the tune and the effect, and then silence")
    }

    ; ---- video: tiles, text, sprites ----
    sub pictures() {
        say("-- video\n")
        txt.print("a picture for 8 seconds: a pattern of small tiles in blue, green,\nyellow and white all over; three red diamonds with white middles\n")
        txt.print("(the third cut by the left edge); a large diamond top right and a\nflat half one below it; a small coloured square; at the bottom a\nbar of text: score 0042   prog8 on the rp6502\n")
        sys.wait(300)
        scene.show()
        sys.wait(480)
        void rp6502_vga.canvas(rp6502_vga.CANVAS_CONSOLE)
        ask("the scene was as described")
        txt.print("a picture for 8 seconds, on grey: a yellow and orange arrow five\ntimes: pointing right, turned an eighth, turned a quarter, twice\nthe size, and (top right) half the size pointing left\n")
        sys.wait(240)
        turning.show()
        sys.wait(480)
        void rp6502_vga.canvas(rp6502_vga.CANVAS_CONSOLE)
        ask("the arrows were as described")
        ask("the text screen is back and readable")
    }

    ; ---- the mouse, and the pointer ----
    sub mouse() {
        say("-- mouse\n")
        check("mouse switched on", rp6502_input.mouse_on($ff48))
        txt.print("move the mouse to the right (15 seconds to do it)\n")
        word moved = 0
        word other = 0
        uword frames = 0
        while frames < 900 and moved < 100 and moved > -100 {
            rp6502_input.mouse()
            moved += rp6502_input.mouse_dx
            other += rp6502_input.mouse_dy
            sys.waitvsync()
            frames++
        }
        say("moved across ")
        say(conv.str_w(moved))
        say(", down ")
        say(conv.str_w(other))
        say("\n")
        check("the mouse moved, and to the right", moved >= 100)
        txt.print("press the left button\n")
        frames = 0
        bool pressed = false
        while frames < 900 and not pressed {
            rp6502_input.mouse()
            pressed = rp6502_input.mouse_buttons & rp6502_input.MOUSE_LEFT != 0
            sys.waitvsync()
            frames++
        }
        check("the left button", pressed)
        txt.print("turn the wheel away from you (or s at the question if it has none)\n")
        frames = 0
        word wheel = 0
        while frames < 600 and wheel == 0 {
            rp6502_input.mouse()
            wheel += rp6502_input.mouse_dwheel
            sys.waitvsync()
            frames++
        }
        say("wheel ")
        say(conv.str_w(wheel))
        say("\n")
        if wheel == 0
            say("SKIP the wheel was not turned\n")
        else
            check("the wheel turned away is up", wheel > 0)

        ; the machine's own pointer, which the mouse moves
        check("pointer switched on", rp6502_input.tablet_on($ff50))
        rp6502_input.tablet_cursor(rp6502_input.CURSOR_ARROW)
        txt.print("move the mouse about for 6 seconds: is there an arrow that follows it?\n")
        frames = 0
        uword low_x = 65535
        uword high_x = 0
        while frames < 360 {
            rp6502_input.tablet()
            if rp6502_input.tablet_x < low_x
                low_x = rp6502_input.tablet_x
            if rp6502_input.tablet_x > high_x
                high_x = rp6502_input.tablet_x
            sys.waitvsync()
            frames++
        }
        say("pointer from x ")
        num(low_x)
        say(" to ")
        num(high_x)
        say(", now at ")
        num(rp6502_input.tablet_x)
        say(",")
        num(rp6502_input.tablet_y)
        say(" flags ")
        num(rp6502_input.tablet_flags)
        say("\n")
        check("the pointer's place changed", high_x > low_x)
        rp6502_input.tablet_cursor(rp6502_input.CURSOR_HAND)
        ask("an arrow followed the mouse, and is now a hand")
        rp6502_input.tablet_cursor(rp6502_input.CURSOR_OFF)
    }

    ; ---- a gamepad ----
    sub gamepad() {
        say("-- gamepad\n")
        check("gamepads switched on", rp6502_input.gamepads_on($ff20))
        txt.print("looking for a gamepad (press a button on it if nothing happens)\n")
        ubyte which = 255
        uword frames = 0
        while frames < 900 and which == 255 {
            ubyte n
            for n in 0 to 3 {
                if which == 255 and rp6502_input.gamepad(n)
                    which = n
            }
            sys.waitvsync()
            frames++
        }
        if which == 255 {
            check("a gamepad is connected", false)
            return
        }
        check("a gamepad is connected", true)
        void rp6502_input.gamepad(which)
        say("gamepad ")
        num(which)
        say(" kind and pad $")
        say(conv.str_ubhex(rp6502_input.pad_dpad))
        say("\n")
        txt.print("press the lower one of its four buttons (A on an Xbox pad, B on a SNES one)\n")
        frames = 0
        ubyte b0 = 0
        ubyte b1 = 0
        while frames < 900 and b0 == 0 and b1 == 0 {
            void rp6502_input.gamepad(which)
            b0 = rp6502_input.pad_btn0
            b1 = rp6502_input.pad_btn1
            sys.waitvsync()
            frames++
        }
        say("buttons $")
        say(conv.str_ubhex(b0))
        say(" $")
        say(conv.str_ubhex(b1))
        say("\n")
        check("a button was seen", b0 != 0 or b1 != 0)
        check("and it was the lower one (BTN0_A)", b0 == rp6502_input.BTN0_A)
        txt.print("let go, then push the direction pad or the left stick to the left\n")
        frames = 0
        bool left = false
        ubyte pad = 0
        ubyte sticks = 0
        byte lx = 0
        while frames < 900 and not left {
            void rp6502_input.gamepad(which)
            pad = rp6502_input.pad_dpad
            sticks = rp6502_input.pad_sticks
            lx = rp6502_input.pad_lx
            left = pad & rp6502_input.DPAD_LEFT != 0 or sticks & rp6502_input.LSTICK_LEFT != 0
            sys.waitvsync()
            frames++
        }
        say("pad $")
        say(conv.str_ubhex(pad))
        say(" sticks $")
        say(conv.str_ubhex(sticks))
        say(" left stick x ")
        say(conv.str_b(lx))
        say("\n")
        check("left was seen", left)
    }

    ; ---- the report ----
    sub say(str text) {
        txt.print(text)
        ubyte k = 0
        while text[k] != 0 and used < 3990 {
            report[used] = text[k]
            used++
            k++
        }
    }

    sub num(uword value) {
        say(conv.str_uw(value))
    }

    sub check(str what, bool good) {
        if good {
            say("PASS ")
            passed++
        }
        else {
            say("FAIL ")
            failed++
        }
        say(what)
        say("\n")
    }

    ; a question for the person at the machine: y, n, or s for "could not tell"
    sub ask(str what) {
        txt.print(what)
        txt.print("? (y/n/s) ")
        repeat {
            ubyte key = txt.waitkey()
            when key {
                'y', 'Y' -> {
                    txt.nl()
                    check(what, true)
                    return
                }
                'n', 'N' -> {
                    txt.nl()
                    check(what, false)
                    return
                }
                's', 'S' -> {
                    txt.nl()
                    say("SKIP ")
                    say(what)
                    say("\n")
                    return
                }
            }
        }
    }

    sub save() {
        diskio.delete("hwtest2.txt")
        void diskio.save_raw("hwtest2.txt", report, used)
    }
}

; (tests/rp6502/gfx/scene.p8's picture)
scene {
    sub mark(ubyte k) -> uword {
        return k + $0064
    }

    const uword MAP = $0000
    const uword TILES = $0600
    const uword TILEPAL = $0700
    const uword CELLS = $0800
    const uword IMAGES = $1000
    const uword SPRITEPAL = $1400
    const uword IMAGE16 = $2000
    const uword MAP_CONFIG = $fe00
    const uword TEXT_CONFIG = $fe10
    const uword SPRITE_ARRAY = $fe20
    const uword CUSTOM_ARRAY = $fe40
    const uword ARRAY16 = $fe60

    sub show() {
        bool ok = rp6502_vga.canvas(rp6502_vga.CANVAS_320X240)

        ; four tiles: empty, full, a checker, a frame
        ubyte t
        ubyte row
        for row in 0 to 7 {
            ubyte k
            for k in 0 to 3 {
                rp6502_xram.poke8(TILES + row * 4 + k, 0)
                rp6502_xram.poke8(TILES + 32 + row * 4 + k, $11)
                rp6502_xram.poke8(TILES + 64 + row * 4 + k, if row & 1 == 0 $23 else $32)
                ubyte edge = $03
                if row == 0 or row == 7
                    edge = $33
                else if k == 0
                    edge = $30
                else if k == 3
                    edge = $03
                else
                    edge = $00
                rp6502_xram.poke8(TILES + 96 + row * 4 + k, edge)
            }
        }
        rp6502_vga.palette_set(TILEPAL, 0, rp6502_vga.color(0, 0, 64))
        rp6502_vga.palette_set(TILEPAL, 1, rp6502_vga.color(0, 160, 0))
        rp6502_vga.palette_set(TILEPAL, 2, rp6502_vga.color(200, 200, 0))
        rp6502_vga.palette_set(TILEPAL, 3, rp6502_vga.color(255, 255, 255))
        uword cell
        for cell in 0 to 40 * 30 - 1
            rp6502_xram.poke8(MAP + cell, (lsb(cell) + lsb(cell / 40)) & 3)
        rp6502_vga.tiles_config(MAP_CONFIG, 40, 30, MAP, TILEPAL, TILES)
        rp6502_vga.position(MAP_CONFIG, -4, 0)
        rp6502_vga.wrap(MAP_CONFIG, true, false)
        ok = ok and rp6502_vga.tiles(rp6502_vga.BPP4, MAP_CONFIG, 0, 0, 0)

        ; a status bar of text on plane 1, in the built-in font and palette
        str words = "score 0042   prog8 on the rp6502"
        for cell in 0 to 40 * 4 - 1 {
            ubyte glyph = ' '
            if cell >= 44 and cell < 44 + len(words)
                glyph = words[lsb(cell - 44)]
            rp6502_xram.poke8(CELLS + cell * 3, glyph)
            rp6502_xram.poke8(CELLS + cell * 3 + 1, 15)
            rp6502_xram.poke8(CELLS + cell * 3 + 2, if cell < 80 4 else 1)
        }
        rp6502_vga.chars_config(TEXT_CONFIG, 40, 4, CELLS, rp6502_vga.BUILTIN, rp6502_vga.BUILTIN)
        rp6502_vga.position(TEXT_CONFIG, 0, 208)
        ok = ok and rp6502_vga.chars(rp6502_vga.BPP8, TEXT_CONFIG, 1, 208, 240)

        ; three plain sprites of 16 by 16, 4 bits: a diamond in a palette of their own
        for row in 0 to 15 {
            ubyte col
            for col in 0 to 7 {
                ubyte left = pixel(col * 2, row)
                ubyte right = pixel(col * 2 + 1, row)
                rp6502_xram.poke8(IMAGES + row * 8 + col, (left << 4) | right)
            }
        }
        rp6502_vga.palette_set(SPRITEPAL, 0, 0)                 ; (transparent)
        rp6502_vga.palette_set(SPRITEPAL, 1, rp6502_vga.color(255, 0, 0))
        rp6502_vga.palette_set(SPRITEPAL, 2, rp6502_vga.color(255, 255, 255))
        for t in 0 to 2
            rp6502_vga.sprite(SPRITE_ARRAY, t, 40 + t * 60 as word, 60 + t * 12 as word, IMAGES, SPRITEPAL)
        rp6502_vga.sprite_move(SPRITE_ARRAY, 2, rp6502_vga.SPRITE_SIZE, -6, 100)
        ok = ok and rp6502_vga.sprites(rp6502_vga.BPP4 | rp6502_vga.SPRITES_16X16, SPRITE_ARRAY, 3, 0, 0, 0)

        ; two custom sprites of the same picture on plane 1: doubled, and flipped
        rp6502_vga.csprite(CUSTOM_ARRAY, 0, 200, 40, IMAGES, SPRITEPAL, 16, 16, rp6502_vga.BPP4 | rp6502_vga.SPRITE_HDOUBLE | rp6502_vga.SPRITE_VDOUBLE)
        rp6502_vga.csprite(CUSTOM_ARRAY, 1, 250, 120, IMAGES, SPRITEPAL, 16, 8, rp6502_vga.BPP4 | rp6502_vga.SPRITE_VFLIP)
        ok = ok and rp6502_vga.sprites(rp6502_vga.SPRITES_CUSTOM, CUSTOM_ARRAY, 2, 1, 0, 0)

        ; one sprite of 16 bits a pixel, 8 by 8, on plane 2: a gradient
        for row in 0 to 7 {
            ubyte col2
            for col2 in 0 to 7
                rp6502_xram.poke16(IMAGE16 + (row * 8 + col2) * $0002, rp6502_vga.color(row * 36, col2 * 36, 128))
        }
        rp6502_vga.sprite16(ARRAY16, 0, 150, 150, IMAGE16, 3)
        ok = ok and rp6502_vga.sprites16(0, ARRAY16, 1, 2, 0, 0)

        if not ok
            rp6502_vga.position(MAP_CONFIG, 100, 100)       ; (a picture that is plainly wrong)
    }

    ; a diamond with a white middle
    sub pixel(ubyte x, ubyte y) -> ubyte {
        byte dx = (x as byte) - 8
        byte dy = (y as byte) - 8
        ubyte far = abs(dx) + abs(dy)
        if far < 3
            return 2
        if far < 8
            return 1
        return 0
    }
}

; (tests/rp6502/gfx/turning.p8's picture)
turning {
    sub mark(ubyte k) -> uword {
        return k * $0003
    }

    const uword IMAGE = $0000           ; 32 * 32 * 2 bytes
    const uword ARRAY = $1000

    sub show() {
        void rp6502_vga.canvas(rp6502_vga.CANVAS_320X240)
        ; a grey background of 1 bit a pixel, so that the sprites' squares show
        rp6502_xram.fill($2000, $ff, 40 * 240)
        rp6502_vga.palette_set($5000, 0, rp6502_vga.color(0, 0, 0))
        rp6502_vga.palette_set($5000, 1, rp6502_vga.color(60, 60, 60))
        rp6502_vga.bitmap_config($5010, 320, 240, $2000, $5000)
        void rp6502_vga.bitmap(rp6502_vga.BPP1, $5010, 0, 0, 0)

        ; the arrow: a shaft and a head pointing right, inside a margin of 8
        ubyte y
        for y in 0 to 31 {
            ubyte x
            for x in 0 to 31 {
                uword colour = 0
                if y >= 14 and y <= 17 and x >= 8 and x <= 18
                    colour = rp6502_vga.color(255, 255, 0)
                else if x >= 18 and x <= 24 {
                    ubyte spread = 24 - x
                    if y + spread >= 16 and y <= 16 + spread
                        colour = rp6502_vga.color(255, 80, 0)
                }
                if x == 8 and y == 8
                    colour = rp6502_vga.color(255, 255, 255)     ; (a mark in one corner)
                rp6502_xram.poke16(IMAGE + (y as uword * 32 + x) * $0002, colour)
            }
        }
        ubyte k
        for k in 0 to 4
            rp6502_vga.asprite(ARRAY, k, 20 + k * 58 as word, 100, IMAGE, 5)
        rp6502_vga.asprite_turn(ARRAY, 1, 5, 32, 256)       ; an eighth of a turn
        rp6502_vga.asprite_turn(ARRAY, 2, 5, 64, 256)       ; a quarter
        rp6502_vga.asprite_turn(ARRAY, 3, 5, 0, 128)        ; twice the size
        rp6502_vga.asprite_turn(ARRAY, 4, 5, 128, 512)      ; half the size, turned round
        rp6502_vga.asprite_move(ARRAY, 4, 252, 40)
        void rp6502_vga.sprites16(rp6502_vga.SPRITES16_AFFINE, ARRAY, 5, 0, 0, 0)
    }
}
