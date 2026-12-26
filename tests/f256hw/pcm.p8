; sampled sound on the K2: a second of a 500 Hz square wave at 8000 samples a second
%import textio
%import f256_sound

main {
    ubyte[200] samples

    sub start() {
        txt.print("codec ")
        txt.print_bool(f256_sound.has_pcm())
        txt.nl()
        ubyte i
        for i in 0 to 199
            samples[i] = if (i >> 3) & 1 == 0 96 else 160
        f256_sound.pcm_start(8000)
        txt.print("empty ")
        txt.print_uw(f256_sound.pcm_waiting())
        txt.print(" room ")
        txt.print_uw(f256_sound.pcm_room())
        txt.nl()
        uword sent = 0
        uword most = 0
        uword start_time = cbm.RDTIM16()
        while sent < 40000 {
            if f256_sound.pcm_room() >= 200 {
                f256_sound.pcm_put(&samples, 200)
                sent += 200
            }
            uword waiting = f256_sound.pcm_waiting()
            if waiting > most
                most = waiting
        }
        uword took = cbm.RDTIM16() - start_time
        txt.print("sent ")
        txt.print_uw(sent)
        txt.print(" fifo filled up to ")
        txt.print_bool(most > 1500)
        txt.print(" paced by the codec ")
        txt.print_bool(took >= 240 and took <= 300)
        txt.spc()
        txt.print_uw(took)
        txt.nl()
        f256_sound.pcm_stop()
        txt.print("stopped")
        txt.nl()
    }
}
