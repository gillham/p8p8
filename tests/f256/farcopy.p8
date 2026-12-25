; farmem on the F256 (the DMA controller): a copy from main memory to the RAM beyond
; 64 KB and back, a fill, copies that overlap, far apart and close, and
; copies between an even address and an odd one.
%import textio
%import farmem

main {
    uword buf = memory("buf", 1024, 0)
    const long FAR = $020000

    sub start() {
        uword i
        for i in 0 to 1023
            buf[i] = lsb(i) ^ msb(i)
        farmem.copy(buf, FAR, 1024)
        sys.memset(buf, 1024, 0)
        farmem.copy(FAR, buf, 1024)
        txt.print("there and back, wrong ")
        txt.print_uw(wrong(0, 1024, 0))
        txt.nl()

        farmem.fill(FAR + 10, 500, $aa)
        farmem.copy(FAR, buf, 1024)
        txt.print("filled ")
        txt.print_ubhex(buf[9], false)
        txt.spc()
        txt.print_ubhex(buf[10], false)
        txt.spc()
        txt.print_ubhex(buf[509], false)
        txt.spc()
        txt.print_ubhex(buf[510], false)
        txt.nl()

        ; upwards by 300 and by 5, over itself
        for i in 0 to 1023
            buf[i] = lsb(i) ^ msb(i)
        farmem.copy(buf, FAR, 1024)
        farmem.copy(FAR, FAR + 300, 700)
        farmem.copy(FAR, buf, 1024)
        txt.print("up 300, wrong ")
        txt.print_uw(wrong(300, 700, 0))
        txt.nl()
        for i in 0 to 1023
            buf[i] = lsb(i) ^ msb(i)
        farmem.copy(buf, FAR, 1024)
        farmem.copy(FAR, FAR + 5, 1000)
        farmem.copy(FAR, buf, 1024)
        txt.print("up 5, wrong ")
        txt.print_uw(wrong(5, 1000, 0))
        txt.nl()
        ; downwards by 5, over itself
        farmem.copy(FAR + 5, FAR, 1000)
        farmem.copy(FAR, buf, 1024)
        txt.print("down again, wrong ")
        txt.print_uw(wrong(0, 1000, 0))
        txt.nl()

        ; an even address and an odd one (one of the two is, wherever buf is), which a
        ; machine with 2 MB cannot have its controller do
        ubyte off
        for off in 1 to 2 {
            for i in 0 to 1023
                buf[i] = lsb(i) ^ msb(i)
            farmem.copy(buf, FAR + off, 1000)
            sys.memset(buf, 1024, 0)
            farmem.copy(FAR + off, buf, 1000)
            txt.print("at +")
            txt.print_ub(off)
            txt.print(", wrong ")
            txt.print_uw(wrong(0, 1000, 0))
            ; and over itself, upwards by 3
            farmem.copy(FAR + off, FAR + off + 3, 900)
            farmem.copy(FAR + off + 3, buf, 900)
            txt.print(" up 3, wrong ")
            txt.print_uw(wrong(0, 900, 0))
            txt.nl()
        }
        ; a fill at an odd address, of an odd length
        farmem.fill(FAR, 64, 0)
        farmem.fill(FAR + 5, 33, $c3)
        farmem.copy(FAR, buf, 64)
        txt.print("odd fill ")
        txt.print_ubhex(buf[4], false)
        txt.spc()
        txt.print_ubhex(buf[5], false)
        txt.spc()
        txt.print_ubhex(buf[37], false)
        txt.spc()
        txt.print_ubhex(buf[38], false)
        txt.nl()
    }

    ; how many of the count bytes from buf[at] on are not what index from + k has
    sub wrong(uword at, uword count, uword from) -> uword {
        uword bad = 0
        uword k
        for k in 0 to count - 1 {
            uword v = from + k
            if buf[at + k] != lsb(v) ^ msb(v)
                bad++
        }
        return bad
    }
}
