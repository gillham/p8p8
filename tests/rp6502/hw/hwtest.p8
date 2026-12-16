%import textio
%import diskio
%import graphics
%import rp6502_xram
%import rp6502_process
%import rp6502_time
%import rp6502_sound
%import rp6502_input
%import rp6502_net
%zeropage basicsafe

; The library on a real Picocomputer 6502: not part of a suite, to be run by hand on
; the machine (load hwtest.rp6502).  First what the program can judge by itself: the
; clock, random numbers, files and directories, the extended memory, the network when
; there is one.  Then what needs eyes and ears: a picture, three kinds of sound, the
; keyboard; after each it asks, and y, n or s (skipped) is the answer.
;
; Every line is on the screen and in the file hwtest.txt, in the directory the
; program was started in, which is written again after each part: so what was done
; is there even when a later part hangs.  The last line says how many failed.
main {
    uword report = memory("report", 4000, 1)
    uword used = 0
    ubyte failed = 0
    ubyte passed = 0
    ubyte[200] buffer
    uword block = memory("block", 300, 1)
    uword back = memory("back", 300, 1)

    sub start() {
        say("p8p8 hardware test, Picocomputer 6502\n")
        system()
        save()
        files()
        save()
        xram()
        save()
        network()
        save()
        picture()
        save()
        sound()
        save()
        keyboard()
        say("passed ")
        num(passed)
        say(", failed ")
        num(failed)
        say("\n")
        save()
        txt.print("the report is in hwtest.txt\n")
    }

    ; ---- the clock, the arguments, random numbers ----
    sub system() {
        say("-- system\n")
        say("arguments: ")
        num(rp6502_process.args())
        say(" program: ")
        say(rp6502_process.arg(0))
        say("\n")
        bool have = rp6502_time.now()
        say("local time: ")
        num(rp6502_time.year)
        say("-")
        num(rp6502_time.month)
        say("-")
        num(rp6502_time.day)
        say(" ")
        num(rp6502_time.hour)
        say(":")
        num(rp6502_time.minute)
        say(":")
        num(rp6502_time.second)
        say(" weekday ")
        num(rp6502_time.weekday)
        say("\n")
        check("clock gives a time", have and rp6502_time.month >= 1 and rp6502_time.month <= 12 and rp6502_time.day >= 1 and rp6502_time.day <= 31)
        if rp6502_time.year < 2025
            say("  (the year is before 2025: is the machine's clock set?)\n")
        ; two seconds of frames against the clock's seconds
        long before = rp6502_time.seconds()
        sys.wait(120)
        long passed_s = rp6502_time.seconds() - before
        say("120 frames took seconds: ")
        num(lsw(passed_s))
        say("\n")
        check("120 frames are about 2 seconds", passed_s >= 1 and passed_s <= 3)
        uword r1 = sys.entropy()
        uword r2 = sys.entropy()
        uword r3 = sys.entropy()
        say("random: ")
        num(r1)
        say(" ")
        num(r2)
        say(" ")
        num(r3)
        say("\n")
        check("random numbers differ", r1 != r2 or r2 != r3)
    }

    ; ---- files and directories ----
    sub files() {
        say("-- files\n")
        diskio.delete("hwt-out.txt")
        diskio.delete("hwt-moved.txt")
        check("a missing file does not exist", not diskio.exists("hwt-nothing.txt"))
        bool ok = diskio.f_open_w("hwt-out.txt")
        if ok {
            ok = diskio.f_write("first line\nsecond line\n", 23)
            diskio.f_close_w()
        }
        check("write a file", ok and diskio.exists("hwt-out.txt"))
        ok = false
        if diskio.f_open("hwt-out.txt") {
            ubyte n1 = diskio.f_readline(&buffer)
            bool first = n1 == 10 and buffer[0] == 'f' and buffer[9] == 'e'
            ubyte n2 = diskio.f_readline(&buffer)
            check("read it by lines", first and n2 == 11 and buffer[0] == 's')
            diskio.f_seek(6)
            uword got = diskio.f_read(&buffer, 4)
            check("seek and read", got == 4 and buffer[0] == 'l' and buffer[3] == 'e' and diskio.f_tell() == 10)
            diskio.f_close()
        }
        else
            check("open it for reading", false)
        if diskio.f_open_w_append("hwt-out.txt") {
            void diskio.f_write("third\n", 6)
            diskio.f_close_w()
        }
        diskio.rename("hwt-out.txt", "hwt-moved.txt")
        check("rename", diskio.exists("hwt-moved.txt") and not diskio.exists("hwt-out.txt"))
        uword end = diskio.load_raw("hwt-moved.txt", &buffer)
        check("append, and load whole", end - &buffer == 29 and buffer[23] == 't')
        bool listed = false
        if diskio.lf_start_list("") {
            while diskio.lf_next_entry() {
                if diskio.list_filename[0] == 'h' and diskio.list_filename[3] == '-' and diskio.list_filename[4] == 'm' {
                    listed = diskio.list_filesize == 29 and not diskio.list_is_dir
                    say("directory entry: ")
                    say(diskio.list_filename)
                    say("\n")
                }
            }
            diskio.lf_end_list()
        }
        check("directory lists it with its size", listed)
        diskio.mkdir("hwt-dir")
        diskio.chdir("hwt-dir")
        void diskio.save_raw("inside.bin", &buffer, 29)
        diskio.chdir("..")
        check("mkdir, chdir, save inside", diskio.exists("hwt-dir/inside.bin"))
        diskio.delete("hwt-dir/inside.bin")
        diskio.rmdir("hwt-dir")
        check("delete and rmdir", not diskio.exists("hwt-dir"))
        diskio.delete("hwt-moved.txt")
        check("delete the file", not diskio.exists("hwt-moved.txt"))
        say("current directory: ")
        say(diskio.curdir())
        say("\n")
    }

    ; ---- the extended memory ----
    sub xram() {
        say("-- extended memory\n")
        rp6502_xram.poke8($1234, 77)
        rp6502_xram.poke16($2000, $beef)
        check("a byte and a word", rp6502_xram.peek8($1234) == 77 and rp6502_xram.peek16($2000) == $beef and rp6502_xram.peek8($2001) == $be)
        uword i
        for i in 0 to 299
            block[i] = lsb(i * 3 + 1)
        rp6502_xram.fill($8000, $55, 1000)
        rp6502_xram.write($8100, block, 300)
        rp6502_xram.read(back, $8100, 300)
        uword wrong = 0
        for i in 0 to 299 {
            if back[i] != block[i]
                wrong++
        }
        check("300 bytes there and back", wrong == 0)
        check("fill, and its edges", rp6502_xram.peek8($80ff) == $55 and rp6502_xram.peek8($8000 + 999) == $55 and rp6502_xram.peek8($8100 + 300) == $55)
        bool saved = rp6502_xram.save("hwt-xram.bin", $8100, 300)
        rp6502_xram.fill($9000, 0, 400)
        uword loaded = rp6502_xram.load("hwt-xram.bin", $9000)
        check("a file out of it and into it", saved and loaded == 300 and rp6502_xram.peek8($9000) == 1 and rp6502_xram.peek8($9000 + 299) == lsb(299 * 3 + 1) and rp6502_xram.peek8($9000 + 300) == 0)
        diskio.delete("hwt-xram.bin")
        ; the whole of it: a byte in every page, then all read back
        for i in 0 to 255
            rp6502_xram.poke8(i * 256 + lsb(i), lsb(i) ^ $a5)
        wrong = 0
        for i in 0 to 255 {
            if rp6502_xram.peek8(i * 256 + lsb(i)) != lsb(i) ^ $a5
                wrong++
        }
        check("every page of the 64K", wrong == 0)
    }

    ; ---- the network ----
    sub network() {
        say("-- network\n")
        if not rp6502_net.available() {
            say("SKIP no network in this machine\n")
            return
        }
        ubyte c = rp6502_net.connect("example.com", 80)
        if c == rp6502_net.NONE {
            say("connect error ")
            num(rp6502_net.last_error)
            say("\n")
            check("connect to example.com:80", false)
            return
        }
        check("connect to example.com:80", true)
        check("send a request", rp6502_net.send_all(c, "GET / HTTP/1.0\r\nHost: example.com\r\n\r\n", 37))
        uword total = 0
        uword idle = 0
        bool http = false
        bool closed = false
        repeat {
            uword got = rp6502_net.recv(c, &buffer, 200)
            if got != 0 {
                if total == 0
                    http = buffer[0] == 'H' and buffer[1] == 'T' and buffer[2] == 'T' and buffer[3] == 'P'
                total += got
                idle = 0
            }
            else {
                if not rp6502_net.connected(c) {
                    closed = true
                    break
                }
                idle++
                if idle == 900
                    break
                sys.waitvsync()
            }
        }
        say("bytes received: ")
        num(total)
        say("\n")
        check("the answer begins with HTTP", http)
        check("the server's closing is seen", closed)
        rp6502_net.close(c)
        ; a second and a third connection at the same time
        ubyte c1 = rp6502_net.connect("example.com", 80)
        ubyte c2 = rp6502_net.connect("example.com", 80)
        check("two connections at once", c1 != rp6502_net.NONE and c2 != rp6502_net.NONE and c1 != c2)
        if c1 != rp6502_net.NONE
            rp6502_net.close(c1)
        if c2 != rp6502_net.NONE
            rp6502_net.close(c2)
    }

    ; ---- a picture ----
    sub picture() {
        say("-- picture\n")
        txt.print("a picture for 5 seconds, on blue: lines from the middle in 12 colours,\na black box in a cyan frame on the left, a red disc in a white circle on the right\n")
        sys.wait(120)
        graphics.enable_bitmap_mode()
        graphics.clear_screen(15, 4)
        graphics.rect(0, 0, 320, 240)
        ubyte k
        for k in 0 to 11 {
            graphics.colors(k + 1, 0)
            graphics.line(160, 120, 20 + k * 25 as uword, 10)
            graphics.line(160, 120, 20 + k * 25 as uword, 229)
        }
        graphics.colors(0, 0)
        graphics.fillrect(21, 91, 59, 37)
        graphics.colors(14, 0)
        graphics.rect(20, 90, 61, 39)
        graphics.colors(9, 0)
        graphics.disc(250, 110, 30)
        graphics.colors(15, 0)
        graphics.circle(250, 110, 34)
        sys.wait(300)
        graphics.disable_bitmap_mode()
        ask("the picture was as described")
        ask("the text screen is back and readable")
    }

    ; ---- sound ----
    sub sound() {
        say("-- sound\n")
        txt.print("a square wave note (440 Hz) for a second\n")
        bool on = rp6502_sound.psg_on($fe00)
        rp6502_sound.psg_voice(1, rp6502_sound.WAVE_SQUARE, 128, 0)
        rp6502_sound.psg_envelope(1, 0, 2, 4, 8, 6)
        rp6502_sound.psg_note(1, 440)
        sys.wait(60)
        rp6502_sound.psg_release(1)
        sys.wait(30)
        rp6502_sound.psg_off()
        check("sound generator switched on", on)
        ask("heard the square wave note, and it stopped")

        txt.print("an FM note (OPL2) for a second\n")
        on = rp6502_sound.opl_on($fd00)
        rp6502_sound.opl($20, $01)
        rp6502_sound.opl($40, $10)
        rp6502_sound.opl($60, $f0)
        rp6502_sound.opl($80, $77)
        rp6502_sound.opl($23, $01)
        rp6502_sound.opl($43, $00)
        rp6502_sound.opl($63, $f0)
        rp6502_sound.opl($83, $77)
        rp6502_sound.opl_note(0, $244, 4)
        sys.wait(60)
        rp6502_sound.opl_release(0, $244, 4)
        sys.wait(30)
        rp6502_sound.opl_off()
        check("OPL2 switched on", on)
        ask("heard the FM note, and it stopped")

        txt.print("sampled sound: a buzz of 250 Hz for 2 seconds\n")
        ubyte i
        for i in 0 to 199
            buffer[i] = if i & 16 == 0 64 else 192
        on = rp6502_sound.pcm_open(8000, 8, 1)
        check("sampled sound opened", on)
        if on {
            ; 16000 samples: handed over as fast as they are taken
            uword left = 16000
            uword idle = 0
            while left != 0 and idle < 600 {
                uword took = rp6502_sound.pcm_write(&buffer, 200)
                if took == 0 {
                    idle++
                    sys.waitvsync()
                }
                else {
                    idle = 0
                    if took > left
                        left = 0
                    else
                        left -= took
                }
            }
            check("all samples were taken", left == 0)
            idle = 0
            while rp6502_sound.pcm_waiting() != 0 and idle < 300 {
                idle++
                sys.waitvsync()
            }
            say("frames until the last sample played: ")
            num(idle)
            say("\n")
            rp6502_sound.pcm_close()
            ask("heard the buzz for about 2 seconds")
        }
    }

    ; ---- the keyboard as keys ----
    sub keyboard() {
        say("-- keyboard\n")
        check("keyboard state switched on", rp6502_input.keyboard_on($ff00))
        txt.print("hold the space bar (10 seconds to do it)\n")
        uword frames = 0
        bool seen = false
        while frames < 600 {
            if rp6502_input.key(rp6502_input.KEY_SPACE) {
                seen = true
                break
            }
            frames++
            sys.waitvsync()
        }
        check("space bar seen as held", seen)
        txt.print("let go of it\n")
        frames = 0
        while frames < 300 and rp6502_input.any_key() {
            frames++
            sys.waitvsync()
        }
        check("no key held afterwards", not rp6502_input.any_key())
    }

    ; ---- the report ----
    sub say(str text) {
        txt.print(text)
        ubyte k = 0
        while text[k] != 0 and used < 3990 {
            report[used] = text[k]
            used++
            k++
        }
    }

    sub num(uword value) {
        say(conv.str_uw(value))
    }

    sub check(str what, bool good) {
        if good {
            say("PASS ")
            passed++
        }
        else {
            say("FAIL ")
            failed++
        }
        say(what)
        say("\n")
    }

    ; a question for the person at the machine: y, n, or s for "could not tell"
    sub ask(str what) {
        txt.print(what)
        txt.print("? (y/n/s) ")
        repeat {
            ubyte key = txt.waitkey()
            when key {
                'y', 'Y' -> {
                    txt.nl()
                    check(what, true)
                    return
                }
                'n', 'N' -> {
                    txt.nl()
                    check(what, false)
                    return
                }
                's', 'S' -> {
                    txt.nl()
                    say("SKIP ")
                    say(what)
                    say("\n")
                    return
                }
            }
        }
    }

    sub save() {
        diskio.delete("hwtest.txt")
        void diskio.save_raw("hwtest.txt", report, used)
    }
}
