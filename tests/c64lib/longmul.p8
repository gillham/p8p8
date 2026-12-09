%import textio
%zeropage basicsafe

; A long times a long (make c64libcheck): multipliers whose bits are not in the low byte
; of either of their words, which upstream's routine took for 0 after the first shift.

main {
    sub start() {
        uword @shared a = 257
        uword @shared b = 1024
        ubyte @shared c = 3
        uword @shared d = 256
        long @shared big = $20000
        long @shared minus = -1024
        long @shared seven = 7
        txt.print_ulhex(a as long * b, false)           ; 00040400
        txt.spc()
        txt.print_ulhex(c as long * d, false)           ; 00000300
        txt.spc()
        txt.print_ulhex(seven * big, false)             ; 000e0000
        txt.nl()
        txt.print_ulhex(seven * minus, false)           ; ffffe400
        txt.spc()
        txt.print_ulhex(minus * minus, false)           ; 00100000
        txt.spc()
        txt.print_ulhex(seven * 512, false)             ; 00000e00
        txt.spc()
        txt.print_ulhex(big * 0, false)                 ; 00000000
        txt.nl()
    }
}
