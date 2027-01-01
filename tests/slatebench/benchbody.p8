; The same work on every machine: each test runs a fixed number of times and says how
; many ticks of the machine's clock it took, and a sum of its results (which must be
; the same everywhere).
%import textio
%import conv

bench {
    uword started
    uword sum

    sub begin(str name) {
        txt.print(name)
        txt.chrout(' ')
        sum = 0
        started = timer.now()
    }

    sub end() {
        uword took = timer.now() - started
        txt.print_uw(took)
        txt.chrout(' ')
        txt.print_uw(sum)
        txt.nl()
    }

    sub run() {
        uword i
        uword a
        uword b
        word sa
        word sb
        long la
        long lb
        long lsum

        txt.print("ticks/s ")
        txt.print_uw(timer.PER_SECOND)
        txt.nl()

        begin("loop16")             ; what the 16-bit loops cost without the operation
        for i in 1 to 20000 {
            a = i * 2 + 12345
            b = (i & 255) + 3
            sum += a ^ b
        }
        end()

        begin("mul16")
        for i in 1 to 20000 {
            a = i * 2 + 12345
            b = (i & 255) + 3
            sum += a * b
        }
        end()

        begin("udiv16")
        for i in 1 to 20000 {
            a = i * 2 + 12345
            b = (i & 255) + 3
            sum += a / b
        }
        end()

        begin("umod16")
        for i in 1 to 20000 {
            a = i * 2 + 12345
            b = (i & 255) + 3
            sum += a % b
        }
        end()

        begin("sdiv16")
        for i in 1 to 20000 {
            sa = (i * 3) as word - 20000
            sb = ((i & 127) as word) - 200
            sum += (sa / sb) as uword
        }
        end()

        begin("loop32")
        lsum = 0
        for i in 1 to 4000 {
            la = (i as long) * 70001 + 1234567
            lb = (i & 1023) + 77
            lsum += la ^ lb
        }
        sum = lsw(lsum)
        end()

        begin("mul32")
        lsum = 0
        for i in 1 to 4000 {
            la = (i as long) * 70001 + 1234567
            lb = (i & 1023) + 77
            lsum += la * lb
        }
        sum = lsw(lsum)
        end()

        begin("div32")
        lsum = 0
        for i in 1 to 4000 {
            la = (i as long) * 70001 + 1234567
            lb = (i & 1023) + 77
            lsum += la / lb
        }
        sum = lsw(lsum)
        end()

        begin("str_uw")             ; a word to decimal text, 5000 times
        for i in 1 to 5000 {
            uword text = conv.str_uw(i * 13)
            sum += @(text)
        }
        end()

        begin("str_l")              ; a long to decimal text
        for i in 1 to 1000 {
            la = (i as long) * 2000003
            uword ltext = conv.str_l(la)
            sum += @(ltext + 1)
        }
        end()

        begin("str2uword")          ; decimal text to a word
        for i in 1 to 5000 {
            sum += conv.str2uword("54321")
        }
        end()

        started = timer.now()       ; 2000 numbers, ten on a line
        for i in 1 to 2000 {
            txt.print_uw(i * 31)
            if i % 10 == 0
                txt.nl()
            else
                txt.chrout(' ')
        }
        uword took = timer.now() - started
        txt.print("print ")
        txt.print_uw(took)
        txt.nl()

        started = timer.now()       ; 8000 single characters, 80 on a line
        for i in 1 to 8000 {
            if i % 80 == 0
                txt.nl()
            else
                txt.chrout('a' + lsb(i) % 26)
        }
        took = timer.now() - started
        txt.print("chars ")
        txt.print_uw(took)
        txt.nl()
    }
}
