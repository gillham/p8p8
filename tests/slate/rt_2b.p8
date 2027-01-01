; Slate's runtime library in ROM, group 2b: MADE BY tools/slatertgen.py, with what it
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

        cx16.r10 = 4
        cx16.r11 = 4660
        c, a = rt.entry(rt.SHL32, 22136)
        txt.print("SHL32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 16
        cx16.r11 = 32768
        c, a = rt.entry(rt.SHL32, 1)
        txt.print("SHL32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 31
        cx16.r11 = 61440
        c, a = rt.entry(rt.SHL32, 0)
        txt.print("SHL32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 32
        cx16.r11 = 61440
        c, a = rt.entry(rt.SHL32, 0)
        txt.print("SHL32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 40
        cx16.r11 = 4660
        c, a = rt.entry(rt.SHL32, 22136)
        txt.print("SHL32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 300
        cx16.r11 = 32768
        c, a = rt.entry(rt.SHL32, 0)
        txt.print("SHL32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 32768
        c, a = rt.entry(rt.SHR32, 1)
        txt.print("SHR32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 1
        cx16.r11 = 32768
        c, a = rt.entry(rt.SHR32, 1)
        txt.print("SHR32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 4
        cx16.r11 = 4660
        c, a = rt.entry(rt.SHR32, 22136)
        txt.print("SHR32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 16
        cx16.r11 = 32768
        c, a = rt.entry(rt.SHR32, 1)
        txt.print("SHR32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 31
        cx16.r11 = 61440
        c, a = rt.entry(rt.SHR32, 0)
        txt.print("SHR32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 32
        cx16.r11 = 61440
        c, a = rt.entry(rt.SHR32, 0)
        txt.print("SHR32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 40
        cx16.r11 = 4660
        c, a = rt.entry(rt.SHR32, 22136)
        txt.print("SHR32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 300
        cx16.r11 = 32768
        c, a = rt.entry(rt.SHR32, 0)
        txt.print("SHR32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 32768
        c, a = rt.entry(rt.SAR32, 1)
        txt.print("SAR32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 1
        cx16.r11 = 32768
        c, a = rt.entry(rt.SAR32, 1)
        txt.print("SAR32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 4
        cx16.r11 = 4660
        c, a = rt.entry(rt.SAR32, 22136)
        txt.print("SAR32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 16
        cx16.r11 = 32768
        c, a = rt.entry(rt.SAR32, 1)
        txt.print("SAR32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 31
        cx16.r11 = 61440
        c, a = rt.entry(rt.SAR32, 0)
        txt.print("SAR32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 32
        cx16.r11 = 61440
        c, a = rt.entry(rt.SAR32, 0)
        txt.print("SAR32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 40
        cx16.r11 = 4660
        c, a = rt.entry(rt.SAR32, 22136)
        txt.print("SAR32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 300
        cx16.r11 = 32768
        c, a = rt.entry(rt.SAR32, 0)
        txt.print("SAR32")
        show_long(" ay=", cx16.r11, a)
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.SQRT32, 0)
        txt.print("SQRT32")
        show_u(" a=", a)
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.SQRT32, 1)
        txt.print("SQRT32")
        show_u(" a=", a)
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 15
        c, a = rt.entry(rt.SQRT32, 16960)
        txt.print("SQRT32")
        show_u(" a=", a)
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 65535
        c, a = rt.entry(rt.SQRT32, 65535)
        txt.print("SQRT32")
        show_u(" a=", a)
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 1
        c, a = rt.entry(rt.SQRT32, 0)
        txt.print("SQRT32")
        show_u(" a=", a)
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 65534
        c, a = rt.entry(rt.SQRT32, 1)
        txt.print("SQRT32")
        show_u(" a=", a)
        txt.nl()
        cx16.r10 = 0
        cx16.r11 = 65534
        c, a = rt.entry(rt.SQRT32, 0)
        txt.print("SQRT32")
        show_u(" a=", a)
        txt.nl()
    }
}
