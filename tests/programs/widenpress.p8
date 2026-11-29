; Values made wider while many others are alive: a code generator that keeps values
; in registers runs out of them here, and widens where the value is.
; Compared with upstream by make vmcmp, make nativecmp and the emulator suites.

%import textio
%zeropage basicsafe

main {
    sub mix(uword a, uword b, uword c, uword d) -> long {
        uword e = a ^ b
        uword f = c + d
        uword g = a + c
        long s = (a as long) + (b as long) * 3 + ((c ^ d) as long) + ((e + f) as long) * 5 + ((g - d) as long) + ((e & f) as long) * 7
        s += ((a | d) as long) + ((b + g) as long) + (f as long) * (e as long)
        return s
    }

    sub bytes(ubyte a, ubyte b, ubyte c, ubyte d) -> uword {
        ubyte e = a ^ b
        ubyte f = c + d
        ubyte g = a + c
        uword s = (a as uword) + (b as uword) * 3 + ((c ^ d) as uword) + ((e + f) as uword) * 5 + ((g - d) as uword) + ((e & f) as uword) * 7
        s += ((a | d) as uword) + ((b + g) as uword) + (f as uword) * (e as uword)
        return s
    }

    sub wide(ubyte a, ubyte b, ubyte c, ubyte d) -> long {
        ubyte e = a ^ b
        ubyte f = c + d
        long s = (a as long) * 1000 + (b as long) * 70000 + ((c ^ d) as long) + ((e + f) as long) * 100000 + ((e & f) as long)
        s += ((a | d) as long) * 300 + (f as long) * (e as long)
        return s
    }

    sub start() {
        txt.print_l(mix(51234, 60000, 1234, 65535))
        txt.spc()
        txt.print_l(mix(1, 2, 3, 4))
        txt.spc()
        txt.print_l(mix(65535, 65535, 65535, 65535))
        txt.nl()
        txt.print_uw(bytes(201, 250, 17, 255))
        txt.spc()
        txt.print_uw(bytes(1, 2, 3, 4))
        txt.spc()
        txt.print_uw(bytes(255, 255, 255, 255))
        txt.nl()
        txt.print_l(wide(201, 250, 17, 255))
        txt.spc()
        txt.print_l(wide(1, 2, 3, 4))
        txt.spc()
        txt.print_l(wide(255, 255, 255, 255))
        txt.nl()
    }
}
