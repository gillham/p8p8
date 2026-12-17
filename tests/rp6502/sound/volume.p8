%import textio
%import rp6502_sound
%zeropage basicsafe

; The sound generator's volume (make rp6502cmp, with the emulator's script
; volume.script, which looks at the channel's registers in XRAM): psg_volume changes the
; decay level and leaves the decay rate, and a later envelope starts from its own.
main {
    sub start() {
        txt.print_bool(rp6502_sound.psg_on($fe00))
        rp6502_sound.psg_voice(2, rp6502_sound.WAVE_SAWTOOTH, 128, 0)
        rp6502_sound.psg_envelope(2, 0, 2, 4, 8, 6)
        rp6502_sound.psg_note(2, 220)
        txt.print(" held\n")
        sys.wait(10)
        rp6502_sound.psg_volume(2, 9)
        txt.print("quieter\n")
        sys.wait(10)
        rp6502_sound.psg_volume(2, 15)
        txt.print("silent\n")
        sys.wait(5)
        rp6502_sound.psg_envelope(2, 1, 3, 2, 5, 7)
        rp6502_sound.psg_volume(2, 0)
        txt.print("again\n")
        sys.wait(5)
        rp6502_sound.psg_release(2)
    }
}
