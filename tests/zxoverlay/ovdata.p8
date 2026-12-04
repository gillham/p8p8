%import textio
%import strings
%zeropage basicsafe

; "%option overlay_data" on the ZX Spectrum 128 (make zxoverlay): a block's strings and
; arrays are in its overlay with its code, the library and the main program are handed
; them, what is written to them is still there after another overlay ran, and a string
; that the main program names too stays in main memory.

%overlay 1, credits
%overlay 2, level

main {
    sub start() {
        txt.print("data ")
        credits.show()
        txt.spc()
        txt.print_uw(level.total())
        txt.spc()
        txt.print_ub(level.count("shared words"))
        txt.spc()
        txt.print_ub(strings.length("shared words"))
        txt.nl()
        ; where things are: in the window ($c000 on) or below it
        txt.print_bool(credits.where_title() >= $c000)
        txt.print_bool(credits.where_literal() >= $c000)
        txt.print_bool(credits.where_shared() >= $c000)
        txt.print_bool(credits.where_state() >= $c000)
        txt.print_bool(level.where_table() >= $c000)
        txt.nl()
        ; written to, another overlay runs, still there
        credits.mark('*')
        level.bump(5)
        txt.print_uw(level.total())
        txt.spc()
        credits.show()
        txt.spc()
        txt.print_uw(level.through())
        txt.nl()
    }

    ; a subroutine of the main program that is handed an overlay's string
    sub shout(str text) -> ubyte {
        txt.print(text)
        return strings.length(text)
    }
}

credits {
    %option overlay_data
    str title = "space man"
    ubyte[] colours = [3, 14, 15, 92]
    ubyte shown                     ; (no value: main memory)

    sub show() {
        shown++
        txt.print(title)
        txt.print(" by many")
        txt.print_ub(main.shout(" hands") + colours[3] + shown)
    }

    sub mark(ubyte c) {
        title[0] = c
        colours[3]++
    }

    sub where_title() -> uword {
        return &title
    }

    sub where_literal() -> uword {
        return " only here"
    }

    sub where_shared() -> uword {
        return "shared words"
    }

    sub where_state() -> uword {
        return &shown
    }
}

level {
    %option overlay_data
    uword[] @nosplit table = [1000, 2000, 3000, 4]
    uword[] ways = [&level.one, &level.two]

    sub one() -> uword {
        return 11
    }

    sub two() -> uword {
        return 22
    }

    sub total() -> uword {
        uword sum = 0
        ubyte i
        for i in 0 to 3
            sum += table[i]
        return sum
    }

    sub bump(uword by) {
        table[3] += by
    }

    sub count(str text) -> ubyte {
        return strings.length(text)
    }

    sub where_table() -> uword {
        return &table
    }

    sub through() -> uword {
        return call(ways[0]) + call(ways[1])
    }
}
