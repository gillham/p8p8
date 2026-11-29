%zeropage basicsafe

; A program without the text module: the library's startup does not need it.
main {
    sub start() {
        snes.cell(1, 2, 2, 5)
        sys.wait(3)
        ; what a test prints goes to the last byte of the machine's RAM
        %asm {{
            lda  #1
            ldx  #2
            ldy  #2
            jsr  snes.cell_get
            clc
            adc  #'0'
            sta  @l $7fffff
            lda  #10
            sta  @l $7fffff
        }}
    }
}
