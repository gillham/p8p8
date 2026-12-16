%import textio
%import rp6502_net
%zeropage basicsafe

; rp6502_net on a machine without a network (make rp6502cmp: the emulator has none):
; nothing is there, a connection cannot be made, and the routines say so without
; waiting.  What it must print is nonet.out.  (With a network: tests/rp6502/hw/nettest.p8,
; by hand on the machine.)
main {
    ubyte[32] buffer
    sub start() {
        txt.print_bool(rp6502_net.available())
        txt.spc()
        ubyte c = rp6502_net.connect("example.com", 80)
        txt.print_bool(c == rp6502_net.NONE)
        txt.spc()
        txt.print_bool(rp6502_net.listen(8080) == rp6502_net.NONE)
        txt.spc()
        txt.print_bool(rp6502_net.connected(0))
        txt.spc()
        txt.print_uw(rp6502_net.send(0, "x", 1))
        txt.spc()
        txt.print_uw(rp6502_net.recv(0, &buffer, 32))
        txt.nl()
        rp6502_net.close(0)
        rp6502_net.close(rp6502_net.NONE)
    }
}
