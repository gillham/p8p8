; Binary data in an overlay: the file is in the overlay's block of the RAM with its
; code, and xdev.overlay_address() gives the address it has there, a long, which is
; what the video chip and the copying routines take.  The same on f256 (overlay n is a
; block of 8 KB at $a000) and on f256flat (overlay n is bank n).
%import textio
%import xmem
%import f256_pixels

main {
    ubyte[8] back

    sub start() {
        void xmem.init()
        f256_pixels.start()
        long first = xdev.overlay_address(1, assets.where())
        long second = xdev.overlay_address(3, more.where())
        txt.print("sizes ")
        txt.print_uw(assets.size())
        txt.spc()
        txt.print_uw(more.size())
        txt.nl()
        show(first)
        show(first + 292)
        show(second)
        txt.print("code beside it ")
        txt.print_ub(assets.twice(21))
        txt.spc()
        txt.print_ub(more.thrice(5))
        txt.nl()
        f256_pixels.done()
    }

    sub show(long at) {
        f256_pixels.take(&back, at, 8)
        ubyte i
        for i in 0 to 7 {
            if i != 0
                txt.spc()
            txt.print_ub(back[i])
        }
        txt.nl()
    }
}

assets {
    %overlay 1

    ; (a subroutine that is never called: its place is the file's)
    sub data() {
        return
        blob:
            %asmbinary "tests/f256/blob.bin"
        blob_end:
    }

    sub where() -> uword {
        return &assets.data.blob
    }

    sub size() -> uword {
        return &assets.data.blob_end - &assets.data.blob
    }

    sub twice(ubyte n) -> ubyte {
        return n * 2
    }
}

more {
    %overlay 3

    ; (a subroutine that is never called: its place is the file's)
    sub data() {
        return
        blob:
            %asmbinary "tests/f256/blob.bin", 100, 50
        blob_end:
    }

    sub where() -> uword {
        return &more.data.blob
    }

    sub size() -> uword {
        return &more.data.blob_end - &more.data.blob
    }

    sub thrice(ubyte n) -> ubyte {
        return n * 3
    }
}
