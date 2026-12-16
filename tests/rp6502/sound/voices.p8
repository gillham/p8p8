%import textio
%import rp6502_sound
%zeropage basicsafe

; The Picocomputer 6502's sound (make rp6502cmp, with the emulator's script
; voices.script, which looks at the generators' registers in XRAM after each step).
; A note on the sound generator, a note on the OPL2, and a second of sampled sound.
main {
    ubyte[200] samples

    sub start() {
        txt.print_bool(rp6502_sound.psg_on($fe00))
        rp6502_sound.psg_voice(1, rp6502_sound.WAVE_SQUARE, 128, -20)
        rp6502_sound.psg_envelope(1, 0, 2, 4, 8, 6)
        rp6502_sound.psg_note(1, 440)
        txt.print(" psg on\n")
        sys.wait(20)
        rp6502_sound.psg_release(1)
        txt.print("psg released\n")
        sys.wait(5)

        txt.print_bool(rp6502_sound.opl_on($fd00))
        rp6502_sound.opl($20, $01)
        rp6502_sound.opl($40, $10)
        rp6502_sound.opl($60, $f0)
        rp6502_sound.opl($80, $77)
        rp6502_sound.opl($23, $01)
        rp6502_sound.opl($43, $00)
        rp6502_sound.opl($63, $f0)
        rp6502_sound.opl($83, $77)
        rp6502_sound.opl_note(0, $244, 4)
        txt.print(" opl on\n")
        sys.wait(20)
        rp6502_sound.opl_release(0, $244, 4)
        txt.print("opl released\n")
        sys.wait(5)

        ; a square wave of 8-bit samples at 8000 a second: 200 bytes a time
        ubyte i
        for i in 0 to 199
            samples[i] = if i & 16 == 0 64 else 192
        txt.print_bool(rp6502_sound.pcm_open(8000, 8, 1))
        txt.spc()
        uword sent = 0
        repeat 10
            sent += rp6502_sound.pcm_write(&samples, 200)
        txt.print_uw(sent)
        txt.spc()
        txt.print_bool(rp6502_sound.pcm_waiting() > 0)
        rp6502_sound.pcm_stop()
        txt.spc()
        txt.print_uw(rp6502_sound.pcm_waiting())
        rp6502_sound.pcm_close()
        txt.print(" pcm done\n")
        txt.print_bool(rp6502_sound.pcm_open(60000, 8, 1))
        txt.nl()
    }
}
