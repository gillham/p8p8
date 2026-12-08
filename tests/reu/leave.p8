%import textio
%import xmem
%zeropage basicsafe

; Leaves a kept region and a scratch one in the REU, for tools/reucat.py to find in the
; REU's image (make reucheck).

main {
    ubyte[] message = [72, 101, 108, 108, 111, 32, 102, 114, 111, 109, 32, 116, 104, 101, 32, 82, 69, 85, 10]

    sub start() {
        void xmem.init()
        long note = xmem.keep("note", 4096)
        reu.stash(&message, note, len(message))
        xmem.set_used("note", len(message), 42)
        void xmem.reserve("scratch", 20000)
        txt.print("left\n")
    }
}
