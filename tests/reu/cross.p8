; xmem's copies and fills where they go over the end of 64 KB of the extended memory
; (the MEGA65's DMA controller counts in 16 bits: the device does them in pieces).
; Prints: the size, the bytes that came back wrong (0), the fill around the copy, the
; fill's end, the fill over the second boundary.

%import textio
%import xmem
%zeropage basicsafe
main {
    ubyte[250] buf
    ubyte[250] back
    sub start() {
        if not xmem.init() {
            txt.print("none")
            return
        }
        txt.print("cross ")
        txt.print_uw(xmem.size_kb())
        txt.nl()
        long at = xmem.reserve("cross", 200000)
        uword i
        for i in 0 to 249
            buf[i] = lsb(i * 7 + 3)
        xmem.fill(at, 200000, $55)
        xmem.stash(&buf, at + 65436, 250)       ; over the end of the first 64 KB
        xmem.fetch(&back, at + 65436, 250)
        uword wrong = 0
        for i in 0 to 249 {
            if back[i] != buf[i]
                wrong++
        }
        txt.print("cross ")
        txt.print_uw(wrong)
        txt.nl()
        xmem.fetch(&back, at + 65436 - 150, 250)
        txt.print("cross ")
        txt.print_ub(back[0])
        txt.spc()
        txt.print_ub(back[149])
        txt.spc()
        txt.print_ub(back[150])
        txt.spc()
        txt.print_ub(back[249])
        txt.nl()
        xmem.fetch(&back, at + 199999 - 249, 250)
        txt.print("cross ")
        txt.print_ub(back[0])
        txt.spc()
        txt.print_ub(back[249])
        txt.nl()
        xmem.fetch(&back, at + 131072 - 10, 20)     ; the fill over the second boundary
        txt.print("cross ")
        txt.print_ub(back[9])
        txt.spc()
        txt.print_ub(back[10])
        txt.nl()
    }
}
