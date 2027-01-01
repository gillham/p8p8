; Slate's runtime library in ROM, group 7: MADE BY tools/slatertgen.py, with what it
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

        put(&b0, "Hi, you 2!")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_LOWER, &b0)
        txt.print("STR_LOWER")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        put(&b0, "Hi, you 2!")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_UPPER, &b0)
        txt.print("STR_UPPER")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        put(&b0, "")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_LOWER, &b0)
        txt.print("STR_LOWER")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        put(&b0, "")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_UPPER, &b0)
        txt.print("STR_UPPER")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        put(&b0, "ABCxyz[]{}@`")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_LOWER, &b0)
        txt.print("STR_LOWER")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        put(&b0, "ABCxyz[]{}@`")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_UPPER, &b0)
        txt.print("STR_UPPER")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        put(&b0, "  hello  ")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_TRIM, &b0)
        txt.print("STR_TRIM")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        put(&b0, "hello")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_TRIM, &b0)
        txt.print("STR_TRIM")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        put(&b0, "   ")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_TRIM, &b0)
        txt.print("STR_TRIM")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        put(&b0, "")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_TRIM, &b0)
        txt.print("STR_TRIM")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        put(&b0, " a b ")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_TRIM, &b0)
        txt.print("STR_TRIM")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        put(&b0, "42")
        cx16.r10 = 48
        cx16.r11 = 5
        c, a = rt.entry(rt.STR_PAD_LEFT, &b0)
        txt.print("STR_PAD_LEFT")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        put(&b0, "42")
        cx16.r10 = 48
        cx16.r11 = 5
        c, a = rt.entry(rt.STR_PAD_RIGHT, &b0)
        txt.print("STR_PAD_RIGHT")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        put(&b0, "hello")
        cx16.r10 = 42
        cx16.r11 = 3
        c, a = rt.entry(rt.STR_PAD_LEFT, &b0)
        txt.print("STR_PAD_LEFT")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        put(&b0, "hello")
        cx16.r10 = 42
        cx16.r11 = 3
        c, a = rt.entry(rt.STR_PAD_RIGHT, &b0)
        txt.print("STR_PAD_RIGHT")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        put(&b0, "")
        cx16.r10 = 45
        cx16.r11 = 4
        c, a = rt.entry(rt.STR_PAD_LEFT, &b0)
        txt.print("STR_PAD_LEFT")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        put(&b0, "")
        cx16.r10 = 45
        cx16.r11 = 4
        c, a = rt.entry(rt.STR_PAD_RIGHT, &b0)
        txt.print("STR_PAD_RIGHT")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        put(&b0, "ab")
        cx16.r10 = 32
        cx16.r11 = 2
        c, a = rt.entry(rt.STR_PAD_LEFT, &b0)
        txt.print("STR_PAD_LEFT")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        put(&b0, "ab")
        cx16.r10 = 32
        cx16.r11 = 2
        c, a = rt.entry(rt.STR_PAD_RIGHT, &b0)
        txt.print("STR_PAD_RIGHT")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        put(&b0, "one two")
        put(&b1, " ")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_TOKEN, &b0)
        txt.print("STR_TOKEN")
        show_u(" at=", a - &b0)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "  one")
        put(&b1, " ")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_TOKEN, &b0)
        txt.print("STR_TOKEN")
        show_u(" at=", a - &b0)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, ",,a,b")
        put(&b1, ",")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_TOKEN, &b0)
        txt.print("STR_TOKEN")
        show_u(" at=", a - &b0)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "   ")
        put(&b1, " ")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_TOKEN, &b0)
        txt.print("STR_TOKEN")
        show_carry()
        txt.nl()
        put(&b0, "")
        put(&b1, " ")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_TOKEN, &b0)
        txt.print("STR_TOKEN")
        show_carry()
        txt.nl()
        put(&b0, "word")
        put(&b1, " ,")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_TOKEN, &b0)
        txt.print("STR_TOKEN")
        show_u(" at=", a - &b0)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "hello.txt")
        put(&b1, "*.txt")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_MATCH, &b0)
        txt.print("STR_MATCH")
        show_carry()
        txt.nl()
        put(&b0, "hello.txt")
        put(&b1, "h?llo.*")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_MATCH, &b0)
        txt.print("STR_MATCH")
        show_carry()
        txt.nl()
        put(&b0, "hello.txt")
        put(&b1, "*.bin")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_MATCH, &b0)
        txt.print("STR_MATCH")
        show_carry()
        txt.nl()
        put(&b0, "")
        put(&b1, "*")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_MATCH, &b0)
        txt.print("STR_MATCH")
        show_carry()
        txt.nl()
        put(&b0, "")
        put(&b1, "?")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_MATCH, &b0)
        txt.print("STR_MATCH")
        show_carry()
        txt.nl()
        put(&b0, "abc")
        put(&b1, "abc")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_MATCH, &b0)
        txt.print("STR_MATCH")
        show_carry()
        txt.nl()
        put(&b0, "abc")
        put(&b1, "ab")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_MATCH, &b0)
        txt.print("STR_MATCH")
        show_carry()
        txt.nl()
        put(&b0, "aXbXc")
        put(&b1, "a*b*c")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_MATCH, &b0)
        txt.print("STR_MATCH")
        show_carry()
        txt.nl()
        put(&b0, "abc")
        put(&b1, "***")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_MATCH, &b0)
        txt.print("STR_MATCH")
        show_carry()
        txt.nl()
        put(&b0, "abc")
        put(&b1, "a*d")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_MATCH, &b0)
        txt.print("STR_MATCH")
        show_carry()
        txt.nl()
        put(&b0, "mississippi")
        put(&b1, "m*iss*ppi")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.STR_MATCH, &b0)
        txt.print("STR_MATCH")
        show_carry()
        txt.nl()
    }
}
