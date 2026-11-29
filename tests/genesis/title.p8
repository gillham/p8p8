%import textio

; The cartridge header's name is the program's own: the 48 characters at $150.
main {
    sub start() {
        ubyte i
        for i in 0 to 19
            txt.chrout(@($150 + i))
        txt.chrout('|')
        txt.chrout(@($1b0))
        txt.chrout('|')
        txt.nl()
    }
}

genesisheader {
    %option force_output
    %asm {{
p8_genesis_title macro
            dc.b    "A GAME OF MINE"
            endm
    }}
}
