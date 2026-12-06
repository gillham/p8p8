%import textio
%import compression
%zeropage basicsafe

; compression.encode_rle and decode_rle: a round trip of runs and single bytes
main {
    ubyte[100] plain
    ubyte[160] packed
    ubyte[100] back

    sub start() {
        ubyte k
        for k in 0 to 99 {
            if k < 40
                plain[k] = 7
            else if k < 60
                plain[k] = k
            else
                plain[k] = k / 16
        }
        uword size = compression.encode_rle(&plain, 100, &packed, true)
        txt.print_uw(size)
        txt.spc()
        ; (what decode_rle returns is the size on most targets and the end's address on the 68000 ones)
        void compression.decode_rle(&packed, &back, 100)
        ubyte wrong = 0
        for k in 0 to 99 {
            if back[k] != plain[k]
                wrong++
        }
        txt.print_ub(wrong)
        txt.nl()
        for k in 0 to 11 {
            txt.print_ubhex(packed[k], false)
            txt.spc()
        }
        txt.nl()
    }
}
