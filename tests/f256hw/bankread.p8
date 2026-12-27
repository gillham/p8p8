; An F256K2 with flat memory (-target f256flat): is a register that hands out the next
; byte of a buffer at every read read right by code in a bank other than 0?
;
; The same source twice, in a block of bank 0 (near) and in one of bank 1 (far1).
; The Ethernet chip (W6100) is asked for its first eight bytes, which are always
; 61 00 46 61 (its name and version) and four more; the bridge in front of it puts
; them into a FIFO that is read at $d8c8.  Who starts the transfer and who reads the
; FIFO are tried in all four ways.  Then the random number generator, seeded the same
; each time, is read from both banks.  No cable is needed.
;
; On an F256K2 with core 02020113 (2026-12-26): read in bank 0 the bytes are right;
; read in bank 1 the first byte comes twice and the rest one place late, whoever
; started the transfer; read in bank 1 through a pointer in the zero page they are
; right again (the bus cycle before the read is in bank 0 then, where with an address
; in the instruction it is in bank 1); the random numbers are the same from both.
%import textio

main {
    ubyte[8] bytes

    sub start() {
        txt.print("code in bank ")
        txt.print_ub(near.bank())
        txt.print(" and bank ")
        txt.print_ub(far1.bank())
        txt.nl()
        txt.print("started in 0, read in 0: ")
        near.begin()
        near.take(&bytes)
        show()
        txt.print("started in 1, read in 0: ")
        far1.begin()
        near.take(&bytes)
        show()
        txt.print("started in 0, read in 1: ")
        near.begin()
        far1.take(&bytes)
        show()
        txt.print("started in 1, read in 1: ")
        far1.begin()
        far1.take(&bytes)
        show()
        ; the same read with the bus cycle before it in bank 0 (the pointer's bytes
        ; in the zero page) and not in the code's bank (the instruction's own bytes)
        txt.print("read in 1 through a pointer: ")
        near.begin()
        far1.take_pointer(&bytes)
        show()
        txt.print("read in 0 through a pointer: ")
        near.begin()
        near.take_pointer(&bytes)
        show()
        txt.print("bytes waiting, seen from 0 and from 1: ")
        near.begin()
        txt.print_uw(near.waiting())
        txt.spc()
        txt.print_uw(far1.waiting())
        txt.nl()
        txt.print("random numbers, bank 0:       ")
        near.random(&bytes)
        show()
        txt.print("random numbers, bank 0 again: ")
        near.random(&bytes)
        show()
        txt.print("random numbers, bank 1:       ")
        far1.random(&bytes)
        show()
    }

    sub show() {
        ubyte i
        for i in 0 to 7 {
            txt.print_ubhex(bytes[i], false)
            txt.spc()
        }
        txt.nl()
    }
}

near {
    ; the bank this code runs in
    asmsub bank() -> ubyte @A {
        %asm {{
            phk
            pla
            rts
        }}
    }

    ; a burst of eight bytes from the chip's address 0 (its common registers)
    sub begin() {
        ubyte save = @($0001)
        @($0001) = 0
        @($d8c0) = $11          ; on, empty the FIFOs
        @($d8c0) = $01
        @($d8c1) = 0            ; the block
        @($d8c4) = 0            ; the address
        @($d8c5) = 0
        @($d8c6) = 8            ; the length
        @($d8c7) = 0
        @($d8c0) = $0b          ; on, read a burst
        @($d8c0) = $2b          ; and start
        uword n = 0
        while @($d8c0) & $80 != 0 and n < 20000
            n++
        @($0001) = save
    }

    sub waiting() -> uword {
        ubyte save = @($0001)
        @($0001) = 0
        uword count = mkword(@($d8c7), @($d8c6))
        @($0001) = save
        return count
    }

    sub take(uword buffer) {
        ubyte save = @($0001)
        @($0001) = 0
        ubyte i
        for i in 0 to 7
            buffer[i] = @($d8c8)
        @($0001) = save
    }

    asmsub take_pointer(uword buffer @AY) {
        %asm {{
            sta  cx16.r0
            sty  cx16.r0+1
            lda  $01
            pha
            stz  $01
            lda  #$c8
            sta  P8ZP_SCRATCH_W1
            lda  #$d8
            sta  P8ZP_SCRATCH_W1+1
            ldy  #0
-           lda  (P8ZP_SCRATCH_W1)
            sta  (cx16.r0),y
            iny
            cpy  #8
            bne  -
            pla
            sta  $01
            rts
        }}
    }

    ; eight bytes of the random number generator after the seed $1234
    sub random(uword buffer) {
        ubyte save = @($0001)
        @($0001) = 0
        @($d6a4) = $34
        @($d6a5) = $12
        @($d6a6) = 3            ; on, take the seed
        @($d6a6) = 1
        ubyte i
        for i in 0 to 7
            buffer[i] = @($d6a4)
        @($0001) = save
    }
}

far1 {
    %overlay 1

    asmsub bank() -> ubyte @A {
        %asm {{
            phk
            pla
            rts
        }}
    }

    sub begin() {
        ubyte save = @($0001)
        @($0001) = 0
        @($d8c0) = $11
        @($d8c0) = $01
        @($d8c1) = 0
        @($d8c4) = 0
        @($d8c5) = 0
        @($d8c6) = 8
        @($d8c7) = 0
        @($d8c0) = $0b
        @($d8c0) = $2b
        uword n = 0
        while @($d8c0) & $80 != 0 and n < 20000
            n++
        @($0001) = save
    }

    sub waiting() -> uword {
        ubyte save = @($0001)
        @($0001) = 0
        uword count = mkword(@($d8c7), @($d8c6))
        @($0001) = save
        return count
    }

    sub take(uword buffer) {
        ubyte save = @($0001)
        @($0001) = 0
        ubyte i
        for i in 0 to 7
            buffer[i] = @($d8c8)
        @($0001) = save
    }

    asmsub take_pointer(uword buffer @AY) {
        %asm {{
            sta  cx16.r0
            sty  cx16.r0+1
            lda  $01
            pha
            stz  $01
            lda  #$c8
            sta  P8ZP_SCRATCH_W1
            lda  #$d8
            sta  P8ZP_SCRATCH_W1+1
            ldy  #0
-           lda  (P8ZP_SCRATCH_W1)
            sta  (cx16.r0),y
            iny
            cpy  #8
            bne  -
            pla
            sta  $01
            rts
        }}
    }

    sub random(uword buffer) {
        ubyte save = @($0001)
        @($0001) = 0
        @($d6a4) = $34
        @($d6a5) = $12
        @($d6a6) = 3
        @($d6a6) = 1
        ubyte i
        for i in 0 to 7
            buffer[i] = @($d6a4)
        @($0001) = save
    }
}
