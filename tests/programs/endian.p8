; sys.bswap16 and the other endian helpers: the same on every machine, whatever its byte order
%import textio
main {
    ubyte[8] data       ; filled when the program runs: a ROM machine cannot swap initial values in place
    sub start() {
        ubyte k
        for k in 0 to 7 {
            data[k] = $12 + k * $22
        }
        txt.print_uwhex(sys.bswap16($1234), true)
        txt.spc()
        txt.print_ulhex(sys.bswap32($12345678), true)
        txt.spc()
        txt.print_uwhex(sys.read_le_uword(&data), true)
        txt.spc()
        txt.print_uwhex(sys.read_be_uword(&data), true)
        txt.spc()
        txt.print_ulhex(sys.read_le_long(&data), true)
        txt.spc()
        txt.print_ulhex(sys.read_be_long(&data), true)
        txt.nl()
        sys.bswap16_array(&data, 2)
        sys.bswap32_array(&data + 4, 1)
        ubyte i
        for i in 0 to 7 {
            txt.print_ubhex(data[i], false)
        }
        txt.nl()
    }
}
