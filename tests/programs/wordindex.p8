; A byte or a word through a pointer with a word index, and at an address plus
; a word index: the 65816's code takes the index into a 16-bit index register.
%import textio
%zeropage basicsafe

main {
    uword buffer = memory("wibuffer", 3000, 1)
    ubyte[40] small
    uword total

    sub start() {
        uword n
        for n in 0 to 2999
            buffer[n] = lsb(n) ^ msb(n)
        show("fill", sum(buffer, 3000))
        show("work", work(1000, 7))
        show("work", work(255, 256))
        show("work", work(2998, 0))
        show("after", sum(buffer, 3000))
        show("words", words(500))
        show("words", words(2997))
        show("after", sum(buffer, 3000))
        show("fixed", fixed(3))
        show("fixed", fixed(38))
        show("copy", copy(1500))
        show("after", sum(buffer, 3000))
        show("signed", signed(4, -3))
        show("back", back(1))
        show("sieve", sieve())
        show("computed", computed(300, 41))
        show("computed", computed(1200, 0))
        show("after", sum(buffer, 3000))
    }

    sub show(str name, uword value) {
        txt.print(name)
        txt.spc()
        txt.print_uw(value)
        txt.nl()
    }

    sub sum(uword p, uword count) -> uword {
        uword @zp q = p
        uword s = 0
        uword k = 0
        while k < count {
            s += q[k]
            s = (s << 1) | (s >> 15)
            k++
        }
        return s
    }

    ; bytes: read, written, changed in place, one further, as an operand, in a condition
    sub work(uword n, uword k) -> uword {
        uword @zp p = buffer
        ubyte b
        p[n] = 5
        b = p[n]
        p[n] = b + 1
        p[n+1] = b
        p[n]++
        p[n] += 3
        b = buffer[n] + buffer[k]
        if p[n] == 10
            b++
        if p[k] != p[n]
            b += 2
        b += peek(p + n)
        poke(p + k, b)
        p[k+1] = 0
        return mkword(p[k], b) + p[n+1]
    }

    ; words, by peekw and pokew
    sub words(uword n) -> uword {
        uword @zp p = buffer
        pokew(p + n, $1234 + n)
        uword w = peekw(p + n)
        pokew(p + n + 1, w ^ $ff00)
        return peekw(p + n) + p[n+2]
    }

    ; an address and an index
    sub fixed(uword n) -> uword {
        uword at = &small
        ubyte i
        for i in 0 to 39
            small[i] = i * 3
        @(&small + n) = 200
        ubyte b = @(&small + n) + @(&small + n + 1)
        @(&small + n - 1) = b
        return mkword(small[lsb(n) - 1], small[lsb(n)]) + @(at + n)
    }

    ; from one place to another
    sub copy(uword count) -> uword {
        uword @zp from = buffer
        uword @zp dest = buffer + 1500
        uword n = 0
        while n < count {
            dest[n] = from[n] + 1
            n++
        }
        return dest[0] + dest[count - 1]
    }

    ; an index that may be negative, and the element before the first: as on any CPU
    sub signed(word up, word down) -> uword {
        uword @zp p = buffer + 100
        p[up] = 77
        p[down] = 88
        return mkword(buffer[104], buffer[97])
    }

    sub back(uword n) -> uword {
        uword @zp p = buffer + 200
        p[n - 1] = 9
        n--
        p[n - 1] = 8
        return mkword(buffer[200], buffer[199])
    }

    ; an index that is worked out: the sum is an address that is only followed
    sub computed(uword n, uword k) -> uword {
        uword @zp p = buffer
        p[n * 2] = 17
        p[n + k] = lsb(k) + 1
        p[n * 2 + 1]++
        pokew(p + n + k + 2, n ^ k)
        ubyte b = p[(n << 1) + 1] + p[n + k]
        return peekw(p + k + n + 2) + mkword(b, p[n * 2])
    }

    sub sieve() -> uword {
        uword @zp flags = buffer
        uword count = 0
        uword i
        uword n
        sys.memset(flags, 3000, 1)
        for i in 2 to 2999 {
            if flags[i] != 0 {
                count++
                n = i * 2
                while n < 3000 {
                    flags[n] = 0
                    n += i
                }
            }
        }
        return count
    }
}
