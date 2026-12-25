%import textio
%zeropage basicsafe

; the address of an array element in initial values: of a struct, of an array, of a variable

main {
    struct Dlg {
        ubyte count
        ^^uword first
        pointer plain
        ^^ubyte bp
    }
    const ubyte FIRST = 3
    uword[8] @nosplit controls
    ubyte[10] bytes
    uword[6] @nosplit words
    str name = "abcdefgh"
    ^^Dlg dlg = ^^Dlg:[2, &&controls[FIRST], &words[2], &&bytes[FIRST+1]]
    ^^Dlg dlg0 = ^^Dlg:[2, &&controls[0], &words, &&bytes[0]]
    pointer[] tab = [&bytes[4], &words[2], &bytes, &name[7]]
    pointer[] @nosplit tab2 = [&bytes[9], &words[5]]
    pointer single = &bytes[5]

    sub show(pointer a, pointer b) {
        txt.print_uw((a - b) as uword)
    }

    sub start() {
        show(dlg.first, dlg0.first)
        txt.spc()
        show(dlg.plain, dlg0.plain)
        txt.spc()
        show(dlg.bp, dlg0.bp)
        txt.spc()
        show(tab[0], &bytes)
        txt.spc()
        show(tab[1], &words)
        txt.spc()
        show(tab[2], &bytes)
        txt.spc()
        show(tab[3], &name)
        txt.spc()
        show(tab2[0], &bytes)
        txt.spc()
        show(tab2[1], &words)
        txt.spc()
        show(single, &bytes)
        txt.nl()
    }
}
