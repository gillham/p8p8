%import textio
%import rp6502_process
%import rp6502_time
%zeropage basicsafe

; The Picocomputer 6502's arguments, EXEC, clock, attributes and random numbers (make
; rp6502cmp).  The program starts itself once more with two arguments, and that run
; prints them.  What it must print is process.out.
main {
    sub start() {
        ubyte n = rp6502_process.args()
        txt.print("arguments ")
        txt.print_ub(n)
        ubyte k
        for k in 1 to 3 {
            txt.spc()
            txt.chrout('[')
            txt.print(rp6502_process.arg(k))
            txt.chrout(']')
        }
        txt.nl()
        if n == 1 {
            txt.print_bool(rp6502_time.now())
            txt.spc()
            txt.print_bool(rp6502_time.year >= 2026 and rp6502_time.month >= 1 and rp6502_time.month <= 12
                and rp6502_time.day >= 1 and rp6502_time.day <= 31 and rp6502_time.hour <= 23 and rp6502_time.minute <= 59)
            txt.spc()
            txt.print_bool(rp6502_time.seconds() > 1790000000)
            txt.nl()
            txt.print_bool(sys.entropy() != sys.entropy())
            txt.spc()
            txt.print_bool(rp6502.attr_get(rp6502.ATTR_PHI2_KHZ) >= 100)
            txt.spc()
            txt.print_bool(rp6502.attr_set(rp6502.ATTR_CODE_PAGE, 850))
            txt.spc()
            txt.print_l(rp6502.attr_get(rp6502.ATTR_CODE_PAGE))
            txt.spc()
            txt.print_bool(rp6502.attr_set(rp6502.ATTR_CODE_PAGE, 12345))
            txt.nl()
            txt.print("starting again\n")
            void rp6502_process.exec_with(rp6502_process.arg(0), "second", "run", 0)
            txt.print("not started: ")
            txt.print_ub(rp6502.ria_errno_lo)
            txt.nl()
        }
    }
}
