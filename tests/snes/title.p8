%import textio
%zeropage basicsafe

; The cartridge header's title is the program's own: the 21 characters at $ffc0.
main {
    sub start() {
        ubyte i
        for i in 0 to 20
            txt.chrout(@($ffc0 + i))
        txt.chrout('|')
        txt.nl()
    }
}

snesheader {
    %option force_output
    %asm {{
title = "A GAME OF MINE"
    }}
}
