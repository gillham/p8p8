; Slate's runtime library in ROM, group 1a: MADE BY tools/slatertgen.py, with what it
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

        cx16.r10 = 0
        cx16.r11 = 3
        c, a = rt.entry(rt.MUL16, 50000)
        txt.print("MUL16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 65535
        c, a = rt.entry(rt.MUL16, 32768)
        txt.print("MUL16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 1234
        c, a = rt.entry(rt.MUL16, 0)
        txt.print("MUL16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 255
        c, a = rt.entry(rt.MUL16, 255)
        txt.print("MUL16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 65535
        c, a = rt.entry(rt.MUL16, 65535)
        txt.print("MUL16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 1
        c, a = rt.entry(rt.MUL16, 1)
        txt.print("MUL16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 3
        c, a = rt.entry(rt.SMUL16, 65529)
        txt.print("SMUL16")
        show_s(" a=", a as word)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 300
        c, a = rt.entry(rt.SMUL16, 300)
        txt.print("SMUL16")
        show_s(" a=", a as word)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 65535
        c, a = rt.entry(rt.SMUL16, 32768)
        txt.print("SMUL16")
        show_s(" a=", a as word)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 181
        c, a = rt.entry(rt.SMUL16, 65355)
        txt.print("SMUL16")
        show_s(" a=", a as word)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 65436
        c, a = rt.entry(rt.SMUL16, 100)
        txt.print("SMUL16")
        show_s(" a=", a as word)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 65531
        c, a = rt.entry(rt.SMUL16, 0)
        txt.print("SMUL16")
        show_s(" a=", a as word)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 7
        c, a = rt.entry(rt.UDIV16, 50000)
        txt.print("UDIV16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 9
        c, a = rt.entry(rt.UDIV16, 5)
        txt.print("UDIV16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 1
        c, a = rt.entry(rt.UDIV16, 65535)
        txt.print("UDIV16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 65535
        c, a = rt.entry(rt.UDIV16, 65535)
        txt.print("UDIV16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 3
        c, a = rt.entry(rt.UDIV16, 0)
        txt.print("UDIV16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.UDIV16, 50000)
        txt.print("UDIV16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.UDIV16, 0)
        txt.print("UDIV16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 2
        c, a = rt.entry(rt.SDIV16, 65529)
        txt.print("SDIV16")
        show_s(" a=", a as word)
        show_s(" y=", cx16.r11 as word)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 65534
        c, a = rt.entry(rt.SDIV16, 7)
        txt.print("SDIV16")
        show_s(" a=", a as word)
        show_s(" y=", cx16.r11 as word)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 65534
        c, a = rt.entry(rt.SDIV16, 65529)
        txt.print("SDIV16")
        show_s(" a=", a as word)
        show_s(" y=", cx16.r11 as word)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 2
        c, a = rt.entry(rt.SDIV16, 7)
        txt.print("SDIV16")
        show_s(" a=", a as word)
        show_s(" y=", cx16.r11 as word)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 65535
        c, a = rt.entry(rt.SDIV16, 32768)
        txt.print("SDIV16")
        show_s(" a=", a as word)
        show_s(" y=", cx16.r11 as word)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 1
        c, a = rt.entry(rt.SDIV16, 32768)
        txt.print("SDIV16")
        show_s(" a=", a as word)
        show_s(" y=", cx16.r11 as word)
        show_carry()
        txt.nl()
    }
}
