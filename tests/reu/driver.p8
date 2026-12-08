%import textio
%import reu
%zeropage basicsafe

; The REU's driver (make reucheck): the size, that finding it changes nothing, and the
; copies.  Run in VICE with every size of REU and without one.

main {
    ubyte[256] buffer
    ubyte[256] other
    uword before = memory("before", 2048, 1)      ; the last 8 bytes of every bank number, before detect()
    ubyte[8] now

    sub start() {
        ; the bytes detect() works with, of all 256 bank numbers, by the registers
        ; themselves: whatever answers there
        uword b
        for b in 0 to 255
            raw(before + b * 8, lsb(b), reu.FETCH)
        uword kb = reu.detect()
        txt.print("size ")
        txt.print_uw(kb)
        txt.spc()
        txt.print_uw(reu.banks)
        txt.nl()
        if not reu.present {
            txt.print("done\n")
            return
        }
        uword changed = 0
        ubyte i
        for b in 0 to 255 {
            raw(&now, lsb(b), reu.FETCH)
            for i in 0 to 7 {
                if now[i] != @(before + b * 8 + i)
                    changed++
            }
        }
        txt.print("detect changed ")
        txt.print_uw(changed)
        txt.nl()

        ; a copy across the end of bank 0, and back
        pattern(3)
        reu.stash(&buffer, $00ff80, 256)
        clear()
        reu.fetch(&buffer, $00ff80, 256)
        txt.print("across a bank ")
        txt.print_uw(wrong(3))
        ; ... the second half is in bank 1, not at the start of bank 0
        reu.fetch(&other, $010000, 128)
        txt.spc()
        txt.print_ub(other[0])          ; 128 * 3 + 7 = 135 (mod 256)
        txt.spc()
        txt.print_bool(reu.verify(&buffer, $00ff80, 256))
        buffer[200]++
        txt.spc()
        txt.print_bool(reu.verify(&buffer, $00ff80, 256))
        buffer[200]--
        txt.nl()

        ; swap
        pattern(5)
        reu.exchange(&buffer, $00ff80, 256)         ; the 3s come back, the 5s go in
        txt.print("swap ")
        txt.print_uw(wrong(3))
        reu.fetch(&buffer, $00ff80, 256)
        txt.spc()
        txt.print_uw(wrong(5))
        txt.nl()

        ; fill, more than one bank's rest: 256 bytes in bank 1 and 344 in bank 2
        reu.fill($020000, 512, $11)
        reu.fill($01ff00, 600, $a5)
        reu.fetch(&buffer, $01ff00, 256)
        reu.fetch(&other, $020100, 256)
        txt.print("fill ")
        txt.print_ub(buffer[0])
        txt.spc()
        txt.print_ub(buffer[255])
        txt.spc()
        txt.print_ub(other[87])         ; the last of the 600
        txt.spc()
        txt.print_ub(other[88])         ; and the first after them
        txt.nl()

        ; the memory a copy sees: the RAM at $a000 as the program has it, or BASIC's ROM
        @($a000) = 77
        reu.stash($a000, $001100, 1)
        reu.memory_config = $37
        reu.stash($a000, $001101, 1)
        reu.memory_config = 0
        reu.fetch(&buffer, $001100, 2)
        txt.print("memory ")
        txt.print_ub(buffer[0])
        txt.spc()
        txt.print_ub(buffer[1])         ; $94, the first byte of BASIC's ROM (C64)
        txt.spc()
        txt.print_ub(@($a000))
        txt.nl()

        ; a rectangle of the screen: 5 columns, 3 rows from row 20, column 2
        const uword SCREEN = $0400
        uword corner = SCREEN + 20 * 40 + 2
        ubyte row
        ubyte column
        for row in 0 to 2 {
            for column in 0 to 4
                @(corner + row * $0028 + column) = row * 16 + column + 1
        }
        reu.stash_rect(corner, 5, 3, 40, $001000)
        for row in 0 to 2 {
            for column in 0 to 4
                @(corner + row * $0028 + column) = 32
        }
        reu.fetch(&buffer, $001000, 15)
        txt.print("rect ")
        txt.print_ub(buffer[0])
        txt.spc()
        txt.print_ub(buffer[5])
        txt.spc()
        txt.print_ub(buffer[14])
        reu.fetch_rect(corner, 5, 3, 40, $001000)
        txt.spc()
        txt.print_ub(@(corner + 2 * 40 + 4))
        txt.spc()
        txt.print_ub(@(corner + 5))             ; beside the rectangle: untouched
        ; the same across the end of a bank of the REU
        reu.stash_rect(corner, 5, 3, 40, $02fffa)
        for row in 0 to 2 {
            for column in 0 to 4
                @(corner + row * $0028 + column) = 32
        }
        reu.fetch(&buffer, $030000, 9)          ; its last nine bytes are in the next bank
        txt.spc()
        txt.print_ub(buffer[8])
        reu.fetch_rect(corner, 5, 3, 40, $02fffa)
        txt.spc()
        txt.print_ub(@(corner))
        txt.spc()
        txt.print_ub(@(corner + 2 * 40 + 4))
        for row in 0 to 2 {
            for column in 0 to 4
                @(corner + row * $0028 + column) = 32
        }
        txt.nl()

        ; a count of 0 is nothing
        pattern(9)
        reu.fetch(&buffer, $00ff80, 0)
        txt.print("nothing ")
        txt.print_uw(wrong(9))
        txt.nl()
        txt.print("done\n")
    }

    sub pattern(ubyte step) {
        ubyte i
        for i in 0 to 255
            buffer[i] = i * step + 7
    }

    sub clear() {
        ubyte i
        for i in 0 to 255
            buffer[i] = 0
    }

    sub wrong(ubyte step) -> uword {
        uword count = 0
        ubyte i
        for i in 0 to 255 {
            if buffer[i] != i * step + 7
                count++
        }
        return count
    }

    ; a transfer of 8 bytes at $fff8 of a bank, by the registers
    sub raw(uword address, ubyte bank, ubyte command) {
        pokew($df02, address)
        pokew($df04, $fff8)
        @($df06) = bank
        pokew($df07, 8)
        @($df09) = 0
        @($df0a) = 0
        @($df01) = command
    }
}
