; To look at and listen to on an F256: sprites half off each edge of the screen and in
; a corner, then a tone from each SID and from the OPL3, named on the screen as it
; plays.  It goes round until a key is pressed.  For f256 and f256flat.
%import textio
%import xmem
%import f256_sprites
%import f256_sound

main {
    ubyte[256] ball

    sub start() {
        void xmem.init()
        ubyte i
        ubyte r
        for r in 0 to 15 {
            for i in 0 to 15 {
                word ddx = (i as word) - 8
                word ddy = (r as word) - 8
                ubyte c = 0
                if ddx * ddx + ddy * ddy < 60
                    c = if i < 8 7 else 2           ; the left half yellow, the right half red
                ball[r * 16 + i] = c
            }
        }
        long shape = xmem.reserve("ball", 256)
        f256_pixels.start()
        f256_video.default_colors(0)
        f256_sprites.pixels(shape, &ball, 256)
        for i in 0 to 5
            f256_sprites.define(i, shape, f256_sprites.SIZE16, 0, 0)
        f256_sprites.move(0, -8, 112)           ; left edge: the red half is seen
        f256_sprites.move(1, 312, 112)          ; right edge: the yellow half
        f256_sprites.move(2, 152, -8)           ; top: the lower half, both colours
        f256_sprites.move(3, 152, 232)          ; bottom: the upper half
        f256_sprites.move(4, -8, -8)            ; top left corner: a red quarter
        f256_sprites.move(5, 152, 112)          ; the middle: all of it
        for i in 0 to 5
            f256_sprites.show(i)
        f256_video.show(f256_video.TEXT | f256_video.OVERLAY | f256_video.GRAPHICS | f256_video.SPRITES)
        txt.color(1)
        txt.clear_screen()
        txt.plot(0, 5)
        txt.print("balls: left half yellow, right half red\n")
        txt.print("half a ball at each edge, a quarter top left\n")
        txt.print("any key ends it\n\n")

        bool going = true
        while going {
            say("SID left   ")
            sid_tone(f256_sound.SID_LEFT, $1d45)
            going = hold()
            f256_sound.sid(f256_sound.SID_LEFT, 4, 0)
            f256_sound.sid(f256_sound.SID_LEFT, 24, 0)
            if going {
                say("SID right  ")
                sid_tone(f256_sound.SID_RIGHT, $3a8a)
                going = hold()
                f256_sound.sid(f256_sound.SID_RIGHT, 4, 0)
                f256_sound.sid(f256_sound.SID_RIGHT, 24, 0)
            }
            if going {
                say("OPL3       ")
                opl_tone()
                going = hold()
                f256_sound.opl(0, $b0, $11)     ; key off
            }
            if going {
                say("silence    ")
                going = hold()
            }
        }
        f256_sprites.hide_all()
        f256_video.show(f256_video.TEXT)
        f256_pixels.done()
        txt.clear_screen()
        txt.print("done\n")
    }

    sub say(str what) {
        txt.plot(0, 9)
        txt.print("playing: ")
        txt.print(what)
    }

    ; two seconds, or less when a key comes: false then
    sub hold() -> bool {
        repeat 120 {
            sys.waitvsync()
            if cbm.GETIN2() != 0
                return false
        }
        return true
    }

    ; voice 1: a sawtooth, held
    sub sid_tone(uword chip, uword pitch) {
        f256_sound.sid(chip, 24, 15)            ; volume
        f256_sound.sid(chip, 0, lsb(pitch))
        f256_sound.sid(chip, 1, msb(pitch))
        f256_sound.sid(chip, 5, $00)            ; attack, decay
        f256_sound.sid(chip, 6, $f0)            ; sustain, release
        f256_sound.sid(chip, 4, $21)            ; sawtooth, gate
    }

    ; channel 0: two operators, the plain test tone of an AdLib card
    sub opl_tone() {
        f256_sound.opl(1, $05, $01)             ; the OPL3's own mode
        f256_sound.opl(0, $20, $01)             ; modulator: its multiple
        f256_sound.opl(0, $40, $10)             ; its level
        f256_sound.opl(0, $60, $f0)             ; attack, decay
        f256_sound.opl(0, $80, $77)             ; sustain, release
        f256_sound.opl(0, $23, $01)             ; carrier
        f256_sound.opl(0, $43, $00)
        f256_sound.opl(0, $63, $f0)
        f256_sound.opl(0, $83, $77)
        f256_sound.opl(0, $c0, $30)             ; left and right
        f256_sound.opl(0, $a0, $98)             ; pitch, low
        f256_sound.opl(0, $b0, $31)             ; key on, octave, pitch high
    }
}
