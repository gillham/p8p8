; A long variable that is changed where it is: l <<= 1, l ^= constant, l += word ...
%import textio
%zeropage basicsafe

main {
    long l
    long m
    ubyte b
    uword w

    sub show() {
        txt.print_ulhex(l, true)
        txt.spc()
    }

    sub start() {
        long loc = $12345678
        l = $12345678
        m = $0f0f0f0f
        b = $a5
        w = $beef
        l <<= 1
        show()
        l >>= 1
        show()
        l = $87654321
        l >>= 1                 ; (a long is signed)
        show()
        l ^= $04c11db7
        show()
        l &= $ffff00ff
        show()
        l |= $00008100
        show()
        l &= $00ff00ff
        show()
        l |= $ff
        show()
        l ^= $ffffffff
        show()
        txt.nl()
        l += 5
        show()
        l -= 70000
        show()
        l += 1
        show()
        l -= 1
        show()
        l += m
        show()
        l -= m
        show()
        l ^= m
        show()
        l &= m
        show()
        l |= m
        show()
        txt.nl()
        l = 0
        l ^= (b as long) << 24
        show()
        l ^= (w as long) << 8
        show()
        l += b
        show()
        l += w
        show()
        l -= b
        show()
        l |= w
        show()
        l &= $7fffffff
        show()
        l <<= 1
        if_cs
            txt.print("c ")
        l <<= 1
        if_cc
            txt.print("nc ")
        show()
        txt.nl()
        ; a local, and the carry of a shift used by what follows (a CRC's loop)
        repeat 8 {
            loc <<= 1
            if_cs
                loc ^= $04c11db7
        }
        txt.print_ulhex(loc, true)
        loc >>= 3
        txt.spc()
        txt.print_ulhex(loc, true)
        loc += loc
        txt.spc()
        txt.print_ulhex(loc, true)
        txt.nl()
    }
}
