; pointer[constant] with a constant of 256 and more: the 6502's Y register reaches 255
; bytes, the rest is added to the pointer.
%import textio

main {
    ^^ubyte buf = memory("ptrindexfar", 800, 0)
    ^^uword words = memory("ptrindexfar_w", 800, 0)

    sub start() {
        ^^ubyte ptr = buf
        buf[299] = 11
        buf[43] = 22
        ptr[699] = 33
        ptr[187] = 44
        buf[255] = 55
        buf[256] = 66
        txt.print_ub(buf[299])
        txt.spc()
        txt.print_ub(buf[43])
        txt.spc()
        txt.print_ub(ptr[699])
        txt.spc()
        txt.print_ub(ptr[187])
        txt.spc()
        txt.print_ub(buf[255])
        txt.spc()
        txt.print_ub(buf[256])
        txt.spc()
        ubyte v = buf[300 - 1] + ptr[700 - 1]
        txt.print_ub(v)
        txt.nl()

        words[127] = $1234
        words[128] = $5678
        words[300] = $9abc
        txt.print_uwhex(words[127], true)
        txt.spc()
        txt.print_uwhex(words[128], true)
        txt.spc()
        txt.print_uwhex(words[300], true)
        txt.nl()

        uword i
        for i in 0 to 299
            buf[i + 400] = lsb(i) ^ msb(i)
        txt.print_ub(buf[699])
        txt.spc()
        txt.print_ub(buf[400 + 255])
        txt.spc()
        buf[700] = 7
        buf[699] += 3
        buf[700]++
        txt.print_ub(buf[699])
        txt.spc()
        txt.print_ub(buf[700])
        txt.nl()
    }
}
