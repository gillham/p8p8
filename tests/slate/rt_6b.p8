; Slate's runtime library in ROM, group 6b: MADE BY tools/slatertgen.py, with what it
; must print in the .out file beside it.  Do not change it by hand.
%import textio
%import slate_rt

slateapp {
    %option force_output
    %asm {{
system = 6
    }}
}

main {
    ubyte[96] b0
    ubyte[96] b1
    ubyte[96] b2
    ubyte[96] b3
    bool c
    uword a

    sub put(uword buffer, str text) {
        ubyte i = 0
        repeat {
            @(buffer + i) = text[i]
            if text[i] == 0
                break
            i++
        }
    }
    sub show_text(uword buffer) {
        txt.print(" [")
        txt.print(buffer)
        txt.chrout(']')
    }
    sub show_u(str label, uword v) {
        txt.print(label)
        txt.print_uw(v)
    }
    sub show_s(str label, word v) {
        txt.print(label)
        txt.print_w(v)
    }
    sub show_long(str label, uword high, uword low) {
        txt.print(label)
        txt.print_uwhex(high, false)
        txt.print_uwhex(low, false)
    }
    sub show_carry() {
        txt.print(" c=")
        txt.chrout('0' + (c as ubyte))
    }

    sub start() {
        if not rt.ready() {
            txt.print("the runtime library is not the one this was built for\n")
            return
        }

        put(&b0, "x")
        put(&b1, "y")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_COMPARE_MAX, &b0)
        txt.print("STR_COMPARE_MAX")
        show_u(" a=", a)
        txt.nl()
        put(&b0, "Hello")
        put(&b1, "hELLO")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_COMPARE_CASE, &b0)
        txt.print("STR_COMPARE_CASE")
        show_u(" a=", a)
        txt.nl()
        put(&b0, "abc")
        put(&b1, "ABD")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_COMPARE_CASE, &b0)
        txt.print("STR_COMPARE_CASE")
        show_u(" a=", a)
        txt.nl()
        put(&b0, "B")
        put(&b1, "a")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_COMPARE_CASE, &b0)
        txt.print("STR_COMPARE_CASE")
        show_u(" a=", a)
        txt.nl()
        put(&b0, "a1")
        put(&b1, "A2")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_COMPARE_CASE, &b0)
        txt.print("STR_COMPARE_CASE")
        show_u(" a=", a)
        txt.nl()
        put(&b0, "hello")
        cx16.r10 = 0
        cx16.r11 = 108
        c, a = rt.entry(rt.STR_FIND, &b0)
        txt.print("STR_FIND")
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "hello")
        cx16.r10 = 0
        cx16.r11 = 108
        c, a = rt.entry(rt.STR_FIND_LAST, &b0)
        txt.print("STR_FIND_LAST")
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "hello")
        cx16.r10 = 0
        cx16.r11 = 122
        c, a = rt.entry(rt.STR_FIND, &b0)
        txt.print("STR_FIND")
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "hello")
        cx16.r10 = 0
        cx16.r11 = 122
        c, a = rt.entry(rt.STR_FIND_LAST, &b0)
        txt.print("STR_FIND_LAST")
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "")
        cx16.r10 = 0
        cx16.r11 = 97
        c, a = rt.entry(rt.STR_FIND, &b0)
        txt.print("STR_FIND")
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "hello")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_FIND, &b0)
        txt.print("STR_FIND")
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "hello world")
        put(&b1, " ,")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_FIND_ANY, &b0)
        txt.print("STR_FIND_ANY")
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "hello")
        put(&b1, "xyz")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_FIND_ANY, &b0)
        txt.print("STR_FIND_ANY")
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "hello")
        put(&b1, "ol")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_FIND_ANY, &b0)
        txt.print("STR_FIND_ANY")
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "")
        put(&b1, "a")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_FIND_ANY, &b0)
        txt.print("STR_FIND_ANY")
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "   hello")
        put(&b1, " ")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_FIND_OTHER, &b0)
        txt.print("STR_FIND_OTHER")
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "aaa")
        put(&b1, "a")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_FIND_OTHER, &b0)
        txt.print("STR_FIND_OTHER")
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "hello")
        put(&b1, "xyz")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_FIND_OTHER, &b0)
        txt.print("STR_FIND_OTHER")
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "hello")
        put(&b1, "llo")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_FIND_STR, &b0)
        txt.print("STR_FIND_STR")
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "hello")
        put(&b1, "lol")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_FIND_STR, &b0)
        txt.print("STR_FIND_STR")
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "hello")
        put(&b1, "")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_FIND_STR, &b0)
        txt.print("STR_FIND_STR")
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "hello")
        put(&b1, "hello!")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_FIND_STR, &b0)
        txt.print("STR_FIND_STR")
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "aaab")
        put(&b1, "aab")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_FIND_STR, &b0)
        txt.print("STR_FIND_STR")
        show_u(" a=", a)
        show_carry()
        txt.nl()
    }
}
