; The F256's sound generators (f256_sound): a PSG's tones by their pitch, its noise, and
; silence.  make f256sound records what MAME's F256K plays and says what is heard.
%import textio
%import f256_sound

main {
    sub start() {
        f256_sound.psg_quiet(f256_sound.PSG_BOTH)
        sys.wait(40)
        f256_sound.psg_frequency(f256_sound.PSG_BOTH, 0, 440)
        f256_sound.psg_volume(f256_sound.PSG_BOTH, 0, 15)
        sys.wait(50)
        f256_sound.psg_frequency(f256_sound.PSG_BOTH, 0, 880)
        sys.wait(50)
        f256_sound.psg_volume(f256_sound.PSG_BOTH, 0, 0)
        f256_sound.psg_frequency(f256_sound.PSG_LEFT, 1, 220)
        f256_sound.psg_volume(f256_sound.PSG_LEFT, 1, 15)
        sys.wait(50)
        f256_sound.psg_quiet(f256_sound.PSG_LEFT)
        f256_sound.psg_noise(f256_sound.PSG_BOTH, f256_sound.NOISE_WHITE | f256_sound.NOISE_HIGH)
        f256_sound.psg_volume(f256_sound.PSG_BOTH, 3, 15)
        sys.wait(50)
        f256_sound.psg_quiet(f256_sound.PSG_BOTH)
        sys.wait(40)
        txt.print("played")
        txt.nl()
    }
}
