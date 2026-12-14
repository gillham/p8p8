%import textio
%zeropage basicsafe

; A signed value with a number that only the unsigned type of its size holds, and an
; unsigned word compared with a negative number: errors, with upstream's words.  The
; lines after "accepted" are not.
main {
    const ubyte KU = 200
    const uword KBIG = 40000
    const byte KNEG = -1

    sub start() {
        byte sb = cx16.r0sL
        word sw = cx16.r0s
        uword uw = cx16.r0
        ubyte ub = cx16.r0L
        long sl = cx16.r0
        bool b
        b = sb > 200
        b = sb < 128
        b = 200 == sb
        b = sb != KU
        b = sb > 100 * 2
        b = sb > $c8
        b = sw > 40000
        b = sw == $ffff
        b = sw >= KBIG
        b = uw > -1
        b = uw == KNEG
        sw = sb + 200
        sb = sb * 200
        sb += 200
        sb -= 255
        sw += 40000
        sl = sw + 40000
        ; accepted
        b = sb > 127
        b = sb > -128
        b = sb > (200 as byte)
        b = sb > (240-64 as word)
        b = (sb as ubyte) > 200
        b = sb & 200 == 0
        sb ^= 200
        b = sw > 32767
        b = sw > 70000
        b = sw & $ffff == 0
        b = ub > 200
        b = ub > -1
        b = uw > 40000
        b = uw > -70000
        b = sl > 40000
        b = sl > 3000000000
        sw += 200
        cx16.r5 = b as ubyte
    }
}
