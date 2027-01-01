; Slate's runtime library in ROM, group 6a: MADE BY tools/slatertgen.py, with what it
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

        put(&b0, "")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_LENGTH, &b0)
        txt.print("STR_LENGTH")
        show_u(" a=", a)
        txt.nl()
        put(&b0, "hello")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_LENGTH, &b0)
        txt.print("STR_LENGTH")
        show_u(" a=", a)
        txt.nl()
        put(&b0, "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_LENGTH, &b0)
        txt.print("STR_LENGTH")
        show_u(" a=", a)
        txt.nl()
        put(&b0, "hello")
        put(&b1, "..........")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_COPY, &b0)
        txt.print("STR_COPY")
        show_text(&b1)
        show_u(" a=", a)
        txt.nl()
        put(&b0, "")
        put(&b1, "..........")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_COPY, &b0)
        txt.print("STR_COPY")
        show_text(&b1)
        show_u(" a=", a)
        txt.nl()
        put(&b0, "hello")
        put(&b1, "..........")
        cx16.r10 = &b1
        cx16.r11 = 3
        c, a = rt.entry(rt.STR_COPY_MAX, &b0)
        txt.print("STR_COPY_MAX")
        show_text(&b1)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "hi")
        put(&b1, "..........")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_COPY_MAX, &b0)
        txt.print("STR_COPY_MAX")
        show_text(&b1)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "hi")
        put(&b1, "..........")
        cx16.r10 = &b1
        cx16.r11 = 2
        c, a = rt.entry(rt.STR_COPY_MAX, &b0)
        txt.print("STR_COPY_MAX")
        show_text(&b1)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "hi")
        put(&b1, "..........")
        cx16.r10 = &b1
        cx16.r11 = 9
        c, a = rt.entry(rt.STR_COPY_MAX, &b0)
        txt.print("STR_COPY_MAX")
        show_text(&b1)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "ab")
        put(&b1, "cde")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_APPEND, &b0)
        txt.print("STR_APPEND")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        put(&b0, "")
        put(&b1, "")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_APPEND, &b0)
        txt.print("STR_APPEND")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        put(&b0, "ab")
        put(&b1, "cde")
        cx16.r10 = &b1
        cx16.r11 = 4
        c, a = rt.entry(rt.STR_APPEND_MAX, &b0)
        txt.print("STR_APPEND_MAX")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "ab")
        put(&b1, "cde")
        cx16.r10 = &b1
        cx16.r11 = 5
        c, a = rt.entry(rt.STR_APPEND_MAX, &b0)
        txt.print("STR_APPEND_MAX")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "ab")
        put(&b1, "cde")
        cx16.r10 = &b1
        cx16.r11 = 2
        c, a = rt.entry(rt.STR_APPEND_MAX, &b0)
        txt.print("STR_APPEND_MAX")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "abcd")
        put(&b1, "e")
        cx16.r10 = &b1
        cx16.r11 = 3
        c, a = rt.entry(rt.STR_APPEND_MAX, &b0)
        txt.print("STR_APPEND_MAX")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "abc")
        put(&b1, "abd")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_COMPARE, &b0)
        txt.print("STR_COMPARE")
        show_u(" a=", a)
        txt.nl()
        put(&b0, "abc")
        put(&b1, "abc")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_COMPARE, &b0)
        txt.print("STR_COMPARE")
        show_u(" a=", a)
        txt.nl()
        put(&b0, "b")
        put(&b1, "abc")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_COMPARE, &b0)
        txt.print("STR_COMPARE")
        show_u(" a=", a)
        txt.nl()
        put(&b0, "")
        put(&b1, "a")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_COMPARE, &b0)
        txt.print("STR_COMPARE")
        show_u(" a=", a)
        txt.nl()
        put(&b0, "ab")
        put(&b1, "a")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_COMPARE, &b0)
        txt.print("STR_COMPARE")
        show_u(" a=", a)
        txt.nl()
        put(&b0, "")
        put(&b1, "")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_COMPARE, &b0)
        txt.print("STR_COMPARE")
        show_u(" a=", a)
        txt.nl()
        put(&b0, "abc")
        put(&b1, "abd")
        cx16.r10 = &b1
        cx16.r11 = 2
        c, a = rt.entry(rt.STR_COMPARE_MAX, &b0)
        txt.print("STR_COMPARE_MAX")
        show_u(" a=", a)
        txt.nl()
        put(&b0, "abc")
        put(&b1, "abd")
        cx16.r10 = &b1
        cx16.r11 = 3
        c, a = rt.entry(rt.STR_COMPARE_MAX, &b0)
        txt.print("STR_COMPARE_MAX")
        show_u(" a=", a)
        txt.nl()
        put(&b0, "ab")
        put(&b1, "abc")
        cx16.r10 = &b1
        cx16.r11 = 2
        c, a = rt.entry(rt.STR_COMPARE_MAX, &b0)
        txt.print("STR_COMPARE_MAX")
        show_u(" a=", a)
        txt.nl()
    }
}
