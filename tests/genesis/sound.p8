%import textio

; Sound: the sound generator's square wave and noise, then an FM voice.
; (What is heard is not checked by make genesiscmp; tests/genesissound.sh records it.)
main {
    sub start() {
        genesis.tone(0, 440, 15)
        sys.wait(30)
        genesis.tone(0, 0, 0)
        genesis.tone(1, 880, 12)
        sys.wait(30)
        genesis.tone(1, 0, 0)
        genesis.noise(5, 14)
        sys.wait(30)
        genesis.noise(5, 0)
        genesis.fm_tone(0, 440, 15)
        sys.wait(30)
        genesis.fm_tone(4, 660, 15)
        genesis.fm_off(0)
        sys.wait(30)
        genesis.sound_off()
        sys.wait(30)
        txt.print("done\n")
    }
}
