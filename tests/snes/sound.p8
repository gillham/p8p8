%import textio
%zeropage basicsafe

; Sound: the driver is in the sound processor, a voice plays a tone and stops.
; (What is heard is not checked by make snescmp; tests/snessound.sh records it.)
main {
    sub start() {
        txt.print_bool(snes.sound_ready != 0)
        txt.nl()
        snes.tone(0, 901, 100)              ; 440 Hz
        sys.wait(30)
        snes.wave(1, snes.WAVE_TRIANGLE)
        snes.tone(0, 0, 0)
        snes.tone(1, 1802, 100)             ; 880 Hz
        sys.wait(30)
        snes.tone(1, 0, 0)
        snes.noise(2, 28, 90)
        sys.wait(30)
        snes.sound_off()
        sys.wait(10)
        txt.print("done\n")
    }
}
