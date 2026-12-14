%import textio
%zeropage basicsafe

; enough zero page variables to get every location of the basicsafe list, those that
; JiffyDOS keeps something in among them (the target's zp_restore)
main {
    uword @zp wa = $1111
    uword @zp wb = $2222
    uword @zp wc = $3333
    uword @zp wd = $4444
    uword @zp we = $5555
    ubyte @zp ba = 1
    ubyte @zp bb = 2
    ubyte @zp bc = 3
    ubyte @zp bd = 4
    ubyte @zp be = 5
    ubyte @zp bf = 6
    sub start() {
        wa++
        wb++
        wc++
        wd++
        we++
        ba++
        bb++
        bc++
        bd++
        be++
        bf++
        txt.print_uw(wa / 256 + wb / 256 + wc / 256 + wd / 256 + we / 256 + ba + bb + bc + bd + be + bf)
        txt.nl()
        leave()
    }

    sub leave() {
        sys.exit(0)
    }
}
