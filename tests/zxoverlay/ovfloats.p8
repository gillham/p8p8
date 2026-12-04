%import textio
%import floats
%zeropage basicsafe

; Overlays on the ZX Spectrum 128 with floats (make zxoverlay): such a program is linked
; by z88dk's zcc, and the overlays are sections of that link.

main {
    sub start() {
        txt.print("floats ")
        floats.print(maths.half(7.0))
        txt.spc()
        floats.print(other.area(2.0))
        txt.spc()
        txt.print_uw(maths.count)
        txt.nl()
    }
}

maths {
    %overlay 1
    uword count

    sub half(float x) -> float {
        count++
        return x / 2.0
    }
}

other {
    %overlay 2

    sub area(float r) -> float {
        return floats.π * r * r + maths.half(1.0)
    }
}
