; The F256 with flat memory (f256flat): the RAM at its 24-bit addresses.  The MMU's
; control register has SRAM_EN; a long is an address anywhere in the 2 MB; the kernel's
; calls and the clock go on; farmem copies and fills over the ends of banks and of its
; own pieces, forwards and backwards.
%import textio
%import farmem
%zeropage basicsafe

main {
    const long HIGH = $1e8000           ; above 512 KB, below the monitor's blocks
    &ubyte far_one = $012345
    &uword far_word = $0ffffe
    &ubyte[16] far_array = HIGH
    ubyte[16] near

    sub start() {
        txt.print("flat ")
        txt.print_bool(f256.mem_ctrl & 8 != 0)
        txt.nl()

        far_one = 17
        far_word = 51966
        ubyte i
        for i in 0 to 15
            far_array[i] = i * 5
        sys.wait(3)                     ; (the kernel and its interrupts in between)
        txt.print_ub(far_one)
        txt.spc()
        txt.print_uw(far_word)
        txt.spc()
        txt.print_ub(@($0fffff))
        txt.spc()
        txt.print_ub(far_array[15])
        txt.spc()
        txt.print_bool(f256.mem_ctrl & 8 != 0)
        txt.nl()

        ; the program's own memory is bank 0
        near[3] = 123
        txt.print("bank 0 ")
        long here = &near
        txt.print_ub(@(here + 3))
        txt.spc()
        ; the same offset in bank 1 is other memory
        @(here + $10003) = 45
        txt.print_ub(near[3])
        txt.spc()
        txt.print_ub(@(here + $10003))
        txt.nl()

        ; a copy longer than a piece, over the end of a bank at both ends
        long a = $02f000
        long b = $05fff0
        uword n
        for n in 0 to 9999
            @(a + n) = lsb(n) ^ msb(n)
        farmem.copy(a, b, 10000)
        txt.print("copy wrong ")
        txt.print_uw(wrong(b, 10000, 0))
        txt.nl()

        ; overlapping, upwards and downwards
        farmem.copy(b, b + 100, 10000)
        txt.print("up wrong ")
        txt.print_uw(wrong(b + 100, 10000, 0))
        farmem.copy(b + 100, b + 3, 10000)
        txt.print(" down wrong ")
        txt.print_uw(wrong(b + 3, 10000, 0))
        txt.nl()

        ; a fill over the end of a bank, and what is around it
        @($08fff7) = 1
        @($09100a) = 2
        farmem.fill($08fff8, 4114, $a5)
        uword bad = 0
        for n in 0 to 4113 {
            if @($08fff8 + n) != $a5
                bad++
        }
        txt.print("fill wrong ")
        txt.print_uw(bad)
        txt.spc()
        txt.print_ub(@($08fff7))
        txt.spc()
        txt.print_ub(@($09100a))
        txt.nl()

        ; to and from the program's memory
        farmem.copy(HIGH, &near, 16)
        txt.print("near ")
        txt.print_ub(near[1])
        txt.spc()
        txt.print_ub(near[15])
        near[0] = 200
        farmem.copy(&near, HIGH + 16, 16)
        txt.spc()
        txt.print_ub(@(HIGH + 16))
        txt.spc()
        txt.print_ub(@(HIGH + 31))
        txt.nl()
        txt.print("clock ")
        uword before = cbm.RDTIM16()
        sys.wait(5)
        txt.print_bool(cbm.RDTIM16() - before >= 5)
        txt.nl()
    }

    sub wrong(long at, uword count, uword first) -> uword {
        uword bad = 0
        uword k
        for k in 0 to count - 1 {
            uword v = k + first
            if @(at + k) != lsb(v) ^ msb(v)
                bad++
        }
        return bad
    }
}
