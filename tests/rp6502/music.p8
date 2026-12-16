%import textio
%import rp6502_music
%zeropage basicsafe

; The Picocomputer 6502's music player (make rp6502cmp): a song of two tracks and an
; effect, stepped a frame at a time by the program itself, with the sound generator's
; registers printed whenever they change.  What it must print is music.out.
main {
    ubyte[] song = [
        2, 32,
        rp6502_sound.WAVE_SQUARE, 12, 6,        69, 1,  72, 1,  0, 1,  81, 1,   255,
        rp6502_sound.WAVE_TRIANGLE, 15, 0,      45, 3,  57, 1,                  255
    ]
    ubyte[] zap = [ $00,$30,15,  $00,$24,12,  $00,$18,$89,  0,0,255 ]
    ubyte[4] kept

    sub start() {
        rp6502_music.init($fe00)
        txt.print_uw(rp6502_music.pitch(69))
        txt.spc()
        txt.print_uw(rp6502_music.pitch(60))
        txt.spc()
        txt.print_uw(rp6502_music.pitch(21))
        txt.nl()
        rp6502_music.play(&song, false)
        ubyte frame
        for frame in 0 to 11 {
            if frame == 3
                txt.print_bool(rp6502_music.effect(1, &zap, 5))
            if frame == 4
                txt.print_bool(rp6502_music.effect(1, &zap, 2))
            rp6502_music.frame()
            txt.print_ub(frame)
            ubyte c
            for c in 0 to 1 {
                txt.spc()
                txt.print_uw(rp6502_xram.peek16($fe00 + c * $0008))
                txt.chrout(if rp6502_xram.peek8($fe06 + c * $0008) & 1 != 0 '+' else '-')
            }
            txt.spc()
            txt.print_uwhex(rp6502_xram.peek16($fe38), false)
            txt.print_ubhex(rp6502_xram.peek8($fe3b), false)
            txt.print_ubhex(rp6502_xram.peek8($fe3d), false)
            txt.chrout(if rp6502_xram.peek8($fe3e) & 1 != 0 '+' else '-')
            txt.nl()
        }
        txt.print_bool(rp6502_music.playing)
        txt.print_bool(rp6502_music.effect_playing(1))
        txt.nl()
    }
}
