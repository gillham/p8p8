; Slate's runtime library in ROM, group 2a: MADE BY tools/slatertgen.py, with what it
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
        cx16.r11 = 1
        cx16.r0 = 34464
        cx16.r1 = 1
        c, a = rt.entry(rt.MUL32, 34464)
        txt.print("MUL32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 65535
        cx16.r0 = 65535
        cx16.r1 = 65535
        c, a = rt.entry(rt.MUL32, 65535)
        txt.print("MUL32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 0
        cx16.r0 = 12345
        cx16.r1 = 0
        c, a = rt.entry(rt.MUL32, 0)
        txt.print("MUL32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 65535
        cx16.r0 = 3
        cx16.r1 = 0
        c, a = rt.entry(rt.MUL32, 65529)
        txt.print("MUL32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 1
        cx16.r0 = 0
        cx16.r1 = 1
        c, a = rt.entry(rt.MUL32, 0)
        txt.print("MUL32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 1
        cx16.r0 = 789
        cx16.r1 = 0
        c, a = rt.entry(rt.MUL32, 57920)
        txt.print("MUL32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 65535
        cx16.r0 = 65535
        cx16.r1 = 65535
        c, a = rt.entry(rt.UMUL64, 65535)
        txt.print("UMUL64")
        show_long(" q=", cx16.r3, cx16.r2)
        show_long("", cx16.r1, cx16.r0)
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 1
        cx16.r0 = 34464
        cx16.r1 = 1
        c, a = rt.entry(rt.UMUL64, 34464)
        txt.print("UMUL64")
        show_long(" q=", cx16.r3, cx16.r2)
        show_long("", cx16.r1, cx16.r0)
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 0
        cx16.r0 = 5
        cx16.r1 = 0
        c, a = rt.entry(rt.UMUL64, 0)
        txt.print("UMUL64")
        show_long(" q=", cx16.r3, cx16.r2)
        show_long("", cx16.r1, cx16.r0)
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 4660
        cx16.r0 = 57072
        cx16.r1 = 39612
        c, a = rt.entry(rt.UMUL64, 22136)
        txt.print("UMUL64")
        show_long(" q=", cx16.r3, cx16.r2)
        show_long("", cx16.r1, cx16.r0)
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 1
        cx16.r0 = 7
        cx16.r1 = 0
        c, a = rt.entry(rt.UDIV32, 34464)
        txt.print("UDIV32")
        show_long(" ay=", cx16.r11, a)
        show_long(" r=", cx16.r1, cx16.r0)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 65535
        cx16.r0 = 1
        cx16.r1 = 0
        c, a = rt.entry(rt.UDIV32, 65535)
        txt.print("UDIV32")
        show_long(" ay=", cx16.r11, a)
        show_long(" r=", cx16.r1, cx16.r0)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 65535
        cx16.r0 = 65535
        cx16.r1 = 65535
        c, a = rt.entry(rt.UDIV32, 65535)
        txt.print("UDIV32")
        show_long(" ay=", cx16.r11, a)
        show_long(" r=", cx16.r1, cx16.r0)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 0
        cx16.r0 = 34464
        cx16.r1 = 1
        c, a = rt.entry(rt.UDIV32, 5)
        txt.print("UDIV32")
        show_long(" ay=", cx16.r11, a)
        show_long(" r=", cx16.r1, cx16.r0)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 61035
        cx16.r0 = 1
        cx16.r1 = 1
        c, a = rt.entry(rt.UDIV32, 10240)
        txt.print("UDIV32")
        show_long(" ay=", cx16.r11, a)
        show_long(" r=", cx16.r1, cx16.r0)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 0
        cx16.r0 = 0
        cx16.r1 = 0
        c, a = rt.entry(rt.UDIV32, 77)
        txt.print("UDIV32")
        show_long(" ay=", cx16.r11, a)
        show_long(" r=", cx16.r1, cx16.r0)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 65535
        cx16.r0 = 2
        cx16.r1 = 0
        c, a = rt.entry(rt.SDIV32, 65529)
        txt.print("SDIV32")
        show_long(" ay=", cx16.r11, a)
        show_long(" r=", cx16.r1, cx16.r0)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 0
        cx16.r0 = 65534
        cx16.r1 = 65535
        c, a = rt.entry(rt.SDIV32, 7)
        txt.print("SDIV32")
        show_long(" ay=", cx16.r11, a)
        show_long(" r=", cx16.r1, cx16.r0)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 65535
        cx16.r0 = 65534
        cx16.r1 = 65535
        c, a = rt.entry(rt.SDIV32, 65529)
        txt.print("SDIV32")
        show_long(" ay=", cx16.r11, a)
        show_long(" r=", cx16.r1, cx16.r0)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 32768
        cx16.r0 = 65535
        cx16.r1 = 65535
        c, a = rt.entry(rt.SDIV32, 0)
        txt.print("SDIV32")
        show_long(" ay=", cx16.r11, a)
        show_long(" r=", cx16.r1, cx16.r0)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 32767
        cx16.r0 = 65535
        cx16.r1 = 65535
        c, a = rt.entry(rt.SDIV32, 65535)
        txt.print("SDIV32")
        show_long(" ay=", cx16.r11, a)
        show_long(" r=", cx16.r1, cx16.r0)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 65534
        cx16.r0 = 7
        cx16.r1 = 0
        c, a = rt.entry(rt.SDIV32, 31072)
        txt.print("SDIV32")
        show_long(" ay=", cx16.r11, a)
        show_long(" r=", cx16.r1, cx16.r0)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 0
        cx16.r0 = 0
        cx16.r1 = 0
        c, a = rt.entry(rt.SDIV32, 9)
        txt.print("SDIV32")
        show_long(" ay=", cx16.r11, a)
        show_long(" r=", cx16.r1, cx16.r0)
        show_carry()
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 15258
        cx16.r0 = 0
        cx16.r1 = 42852
        cx16.r2 = 46771
        cx16.r3 = 3552
        c, a = rt.entry(rt.UDIV64, 51719)
        txt.print("UDIV64")
        show_long(" q=", cx16.r3, cx16.r2)
        show_long("", cx16.r1, cx16.r0)
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 0
        cx16.r0 = 65535
        cx16.r1 = 65535
        cx16.r2 = 65535
        cx16.r3 = 65535
        c, a = rt.entry(rt.UDIV64, 1)
        txt.print("UDIV64")
        show_long(" q=", cx16.r3, cx16.r2)
        show_long("", cx16.r1, cx16.r0)
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 65535
        cx16.r0 = 65535
        cx16.r1 = 65535
        cx16.r2 = 65535
        cx16.r3 = 65535
        c, a = rt.entry(rt.UDIV64, 65535)
        txt.print("UDIV64")
        show_long(" q=", cx16.r3, cx16.r2)
        show_long("", cx16.r1, cx16.r0)
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 0
        cx16.r0 = 5
        cx16.r1 = 0
        cx16.r2 = 0
        cx16.r3 = 0
        c, a = rt.entry(rt.UDIV64, 7)
        txt.print("UDIV64")
        show_long(" q=", cx16.r3, cx16.r2)
        show_long("", cx16.r1, cx16.r0)
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 1
        cx16.r0 = 52719
        cx16.r1 = 35243
        cx16.r2 = 17767
        cx16.r3 = 291
        c, a = rt.entry(rt.UDIV64, 0)
        txt.print("UDIV64")
        show_long(" q=", cx16.r3, cx16.r2)
        show_long("", cx16.r1, cx16.r0)
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 32768
        c, a = rt.entry(rt.SHL32, 1)
        txt.print("SHL32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 1
        cx16.r11 = 32768
        c, a = rt.entry(rt.SHL32, 1)
        txt.print("SHL32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
    }
}
