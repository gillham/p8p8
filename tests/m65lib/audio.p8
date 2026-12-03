; mega65_audio: what can be checked without ears: the pitch's arithmetic, where the voices'
; registers are, the sample channel's registers.  (Xemu's SIDs give nothing back to read.)
%import textio
%import mega65_audio
%import mega65_dma
%zeropage basicsafe

main {
    sub start() {
        mega65_audio.init()
        txt.print_uw(mega65_audio.pitch(440))
        txt.spc()
        txt.print_uwhex(mega65_audio.registers(0), true)
        txt.spc()
        txt.print_uwhex(mega65_audio.registers(5), true)
        txt.spc()
        txt.print_uwhex(mega65_audio.registers(9), true)
        txt.nl()
        ubyte voice
        for voice in 0 to 11 {
            mega65_audio.tone(voice, mega65_audio.pitch(220 + voice * 20), 12)
            mega65_audio.tone(voice, mega65_audio.pitch(220 + voice * 20), 5)
            mega65_audio.noise(voice, 3000, 15)
        }
        txt.print_ub(mega65_audio.volumes[7])
        txt.spc()
        txt.print_ubhex(mega65_audio.sounding[7], true)
        mega65_audio.sound_off()
        txt.spc()
        txt.print_ubhex(mega65_audio.sounding[7], true)
        txt.nl()
        mega65_dma.fill($48000, 8000, $40)
        mega65_audio.sample(1, $48000, 8000, 8000, 255, true)
        txt.print_bool(mega65_audio.sample_playing(1))
        txt.spc()
        txt.print_uwhex(peekw($d734), true)
        txt.spc()
        txt.print_uwhex(peekw($d737), true)
        mega65_audio.sample_off(1)
        txt.spc()
        txt.print_bool(mega65_audio.sample_playing(1))
        txt.nl()
    }
}
