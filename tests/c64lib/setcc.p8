%import textio
%zeropage basicsafe

; txt.setcc with the screen somewhere else (make c64libcheck).  A program that moves its
; screen writes the new rows into the library's table of screen rows; the colours stay
; at $d800.  Here row 0 of the table is made $5000.

main {
    sub start() {
        ; where it is now: the screen at $0400
        txt.setcc(5, 20, 1, 7)
        txt.print_ub(@($0400 + 20 * 40 + 5))
        txt.spc()
        txt.print_ub(@($d800 + 20 * 40 + 5) & 15)
        txt.spc()
        @($0400 + 20 * 40 + 5) = 32

        @($5003) = 0
        @($2403) = 99                   ; ($5000 + $d400 comes round to here, where the colour went before)
        %asm {{
            lda  #<$5000
            sta  txt.setchr._screenrows
            lda  #>$5000
            sta  txt.setchr._screenrows+1
        }}
        txt.setcc(3, 0, 2, 5)
        %asm {{
            lda  #<$0400
            sta  txt.setchr._screenrows
            lda  #>$0400
            sta  txt.setchr._screenrows+1
        }}
        txt.print_ub(@($5003))          ; the character in the moved row
        txt.spc()
        txt.print_ub(@($d803) & 15)     ; its colour where colours are
        txt.spc()
        txt.print_ub(@($2403))          ; and nothing where they are not
        txt.nl()
    }
}
