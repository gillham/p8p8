; A program of several banks: what crosses from one bank to another.  A string of the
; main program given to an overlay, a string written in one overlay and read in another,
; a table of strings (addresses among the initial values, which are adjusted too), an
; array that two overlays share, calls from overlay to overlay and back into the main
; program, a call through a pointer, and a subroutine in assembly with the carry as an
; argument and as a result.
%import textio
%import strings

%overlay 1, first
%overlay 2, second
%overlay 3, main.flags

main {
    str greeting = "from main"
    str[] names = ["one", "two", "three"]
    uword[4] shared
    ubyte[20] scratch
    uword calls

    sub start() {
        first.show(greeting)
        first.fill()
        second.report()
        ubyte i
        for i in 0 to 2 {
            txt.print(names[i])
            txt.chrout('=')
            txt.print_ub(second.measure(names[i]))
            txt.spc()
        }
        txt.nl()
        first.write_text()
        second.read_text()
        uword routine = &second.report
        void call(routine)
        txt.print_bool(flags(100, true))
        txt.spc()
        txt.print_bool(flags(200, true))
        txt.spc()
        txt.print_uw(first.chain(5))
        txt.spc()
        txt.print_uw(calls)
        txt.nl()
    }

    sub helper(uword v) -> uword {
        calls++
        return v * 3
    }

    asmsub flags(ubyte value @A, bool carry @Pc) -> bool @Pc {
        ; carry out = carry in, turned over when the value is 200 or more
        %asm {{
            php
            cmp  #200
            bcc  +
            plp
            bcs  _clear
            sec
            rts
_clear      clc
            rts
+           plp
            rts
        }}
    }
}

first {
    sub show(str text) {
        txt.print("first: ")
        txt.print(text)
        txt.nl()
    }
    sub fill() {
        ubyte i
        for i in 0 to 3
            main.shared[i] = 1000 * (i + 1)
    }
    sub write_text() {
        void strings.copy("written in the first", main.scratch)
    }
    sub chain(uword v) -> uword {
        ; into the other overlay, which calls the main program
        return second.twice(v) + main.helper(v)
    }
}

second {
    sub report() {
        txt.print("second:")
        ubyte i
        for i in 0 to 3 {
            txt.spc()
            txt.print_uw(main.shared[i])
        }
        txt.nl()
    }
    sub measure(str text) -> ubyte {
        return strings.length(text)
    }
    sub read_text() {
        txt.print(main.scratch)
        txt.nl()
    }
    sub twice(uword v) -> uword {
        return main.helper(v) * 2
    }
}
