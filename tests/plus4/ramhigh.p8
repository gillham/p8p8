; The plus4ram target with the library above $8000 (the bytes at main's start push it
; there): what needs the ROM from there.  An interrupt handler, a raster interrupt's
; handler that hands on to the kernal's (the clock must go on), the keyboard scanner's
; tables, which are the kernal's, and a file's name for the kernal's routines.
%import textio
%import keyboard
%zeropage basicsafe

main {
    %asm {{
        .fill 28700, 0
    }}

    uword ticks
    uword lines

    sub handler() -> bool {
        ticks++
        return true
    }

    sub raster() -> bool {
        lines++
        return true
    }

    sub around(uword value, uword wanted) -> bool {
        return value + 3 >= wanted and value <= wanted + 3
    }

    sub start() {
        txt.print("library above $8000: ")
        txt.print_bool(&sys.set_rasterirq >= $8000)
        txt.nl()

        cbm.SETTIM(0, 0, 0)
        sys.set_irq(&handler)
        repeat 30 sys.waitvsync()
        sys.restore_irq()
        txt.print("irq: ")
        txt.print_bool(around(ticks, 30))
        txt.spc()
        txt.print_bool(around(cbm.RDTIM16(), 35))
        txt.nl()

        cbm.SETTIM(0, 0, 0)
        sys.set_rasterirq(&raster, 100)
        repeat 30 sys.waitvsync()
        sys.restore_irq()
        txt.print("raster: ")
        txt.print_bool(around(lines, 30))
        txt.spc()
        txt.print_bool(around(cbm.RDTIM16(), 35))
        txt.nl()

        cbm.SETTIM(0, 0, 0)
        keyboard.on()
        repeat 30 sys.waitvsync()
        txt.print("keys: ")
        txt.print_ub(kdev.key_of(kdev.RETURN))
        txt.spc()
        txt.print_ub(kdev.typed_of(10, 0))
        txt.spc()
        txt.print_ub(kdev.typed_of(10, 1))
        txt.spc()
        txt.print_bool(around(cbm.RDTIM16(), 35))
        txt.nl()
        keyboard.off()

        repeat 10 sys.waitvsync()
        txt.print("after: ")
        txt.print_bool(cbm.RDTIM16() >= 38)
        txt.nl()
    }
}
