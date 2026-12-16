%import textio
%import rp6502_net
%zeropage basicsafe

; rp6502_net waiting for calls, on a Picocomputer 6502 with Wi-Fi: not part of a suite,
; to be run by hand on the machine and called from another one:
;
;   load netlisten.rp6502                   (on the machine)
;   printf 'hello\n' | nc <its address> 6502    (on the other; again for a second caller)
;
; For each of three callers it prints what the caller sent and sends the same back with
; "echo: " before it, until the caller closes.  A caller that sends at once, as the
; line above does, must not lose its first bytes.
main {
    ubyte[100] buffer

    sub start() {
        ubyte c = rp6502_net.listen(6502)
        if c == rp6502_net.NONE {
            txt.print("cannot listen: ")
            txt.print_ub(rp6502_net.last_error)
            txt.nl()
            return
        }
        txt.print("listening on port 6502\n")
        ubyte callers = 0
        while callers < 3 {
            if not rp6502_net.accept(c) {
                sys.waitvsync()
                continue
            }
            callers++
            txt.print("caller ")
            txt.print_ub(callers)
            txt.nl()
            uword total = 0
            while rp6502_net.connected(c) {
                uword got = rp6502_net.recv(c, &buffer, 99)
                if got == 0 {
                    sys.waitvsync()
                    continue
                }
                total += got
                buffer[lsb(got)] = 0
                txt.print(&buffer)
                void rp6502_net.send_all(c, "echo: ", 6)
                void rp6502_net.send_all(c, &buffer, got)
            }
            txt.print("gone after ")
            txt.print_uw(total)
            txt.print(" bytes\n")
        }
        rp6502_net.close(c)
        txt.print("done\n")
    }
}
