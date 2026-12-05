; Sound of the host library (host_audio): the samples of a second, made without the
; machine's sound (render), and what is in them.  tests/hostsdk.sh runs it; it prints to
; the terminal.  With an argument it plays a scale and some noise instead.
%import textio
%import host
%import host_audio

main {
    word[4410] samples

    ; how often the samples go from below zero to not below, in count of them
    sub rises(uword count) -> uword {
        uword k
        uword found = 0
        for k in 1 to count - 1 {
            if samples[k - 1] < 0 and samples[k] >= 0
                found++
        }
        return found
    }

    sub loudest(uword count) -> word {
        uword k
        word top = 0
        for k in 0 to count - 1 {
            if samples[k] > top
                top = samples[k]
        }
        return top
    }

    sub tenth(str what) {
        ; (a hundredth of a second for a new volume to be there, then a tenth: 4410 samples)
        host_audio.render(&samples, 441)
        host_audio.render(&samples, 4410)
        txt.print(what)
        txt.print(": ")
        txt.print_uw(rises(4410))
        ; (in hundreds: the last digits may differ between machines' arithmetic)
        txt.print(" rises, loudest about ")
        txt.print_w(loudest(4410) / 100)
        txt.print("00\n")
    }

    sub start() {
        ubyte v
        if sys.argc() > 1 {
            play()
            return
        }
        ; (init() is not called: its first lines here, so that nothing of the machine is opened)
        for v in 0 to host_audio.VOICES - 1 {
            host_audio.width(v, 128)
            host_audio.release(v, 2)
        }
        tenth("silence")
        host_audio.voice(0, host_audio.PULSE, 440, 15)
        tenth("pulse 440")
        host_audio.voice(0, host_audio.PULSE, 440, 7)
        tenth("at volume 7")
        host_audio.voice(0, host_audio.SAW, 1000, 15)
        tenth("saw 1000")
        host_audio.voice(0, host_audio.TRIANGLE, 250, 15)
        tenth("triangle 250")
        host_audio.voice_fine(0, host_audio.PULSE, 7045, 15)
        tenth("pulse 440.3")
        host_audio.voice(1, host_audio.PULSE, 880, 15)
        tenth("with a second voice")
        host_audio.master(7)
        tenth("master 7")
        host_audio.master(15)
        host_audio.silence()
        tenth("let go")
        tenth("after the release")
        host_audio.voice(2, host_audio.NOISE, 8000, 15)
        host_audio.render(&samples, 4410)
        txt.print("noise: loudest ")
        txt.print_bool(loudest(4410) > 3000)
        txt.nl()
        ; a program that is held up: the sound fades, and is back when the program is
        host_audio.silence()
        host_audio.render(&samples, 4410)
        host_audio.voice(0, host_audio.PULSE, 440, 15)
        host_audio.stall(6)
        host.pulse[0]++
        tenth("the program came by")
        tenth("it has not for 0.2 s")
        host.pulse[0]++
        tenth("it is back")
        host.pulse[1] = 1
        tenth("it says it is away")
        host.pulse[1] = 0
        host.pulse[0]++
        tenth("and back")
        host_audio.stall(0)
        tenth("never fading: after 0.1 s")
        tenth("after 0.2 s")
    }

    uword[] scale = [262, 294, 330, 349, 392, 440, 494, 523]

    sub play() {
        ubyte note
        if not host_audio.init() {
            txt.print("no sound on this machine\n")
            return
        }
        for note in 0 to 7 {
            host_audio.voice(0, host_audio.PULSE, scale[note], 12)
            host_audio.voice(1, host_audio.TRIANGLE, scale[note] / 2, 15)
            sys.wait(12)
            host_audio.voice(0, host_audio.PULSE, 0, 0)
            sys.wait(3)
        }
        host_audio.silence()
        host_audio.release(2, 30)
        host_audio.voice(2, host_audio.NOISE, 6000, 12)
        sys.wait(10)
        host_audio.voice(2, host_audio.NOISE, 1500, 0)
        sys.wait(40)
    }
}
