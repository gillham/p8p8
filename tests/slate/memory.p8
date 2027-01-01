; Low memory from the system (slate.memory_get, system version 5): two blocks are whole
; pages, apart, all zero, and can be written; one that is too large is refused.
%import slate
%import textio

slateapp {
    %option force_output
    %asm {{
system = 5
    }}
}

main {
    sub start() {
        bool failed
        uword one
        uword two
        failed, one = slate.memory_get(300)
        txt.print_bool(failed)
        txt.spc()
        txt.print_ub(lsb(one))
        txt.spc()
        txt.print_bool(one >= $6000 and one < $9f00)
        txt.nl()
        failed, two = slate.memory_get(1)
        txt.print_bool(failed)
        txt.spc()
        txt.print_bool(two >= one + 512 or two + 256 <= one)
        txt.nl()
        uword sum = 0
        uword k
        for k in 0 to 511
            sum += @(one + k)
        txt.print_uw(sum)
        txt.spc()
        @(one + 511) = 77
        @(two) = 88
        txt.print_ub(@(one + 511))
        txt.spc()
        txt.print_ub(@(two))
        txt.nl()
        failed, k = slate.memory_get($f000)
        txt.print_bool(failed)
        txt.spc()
        txt.print_uw(k)
        txt.nl()
        failed, k = slate.memory_give(one)
        txt.print_bool(failed)
        failed, k = slate.memory_give(one)
        txt.spc()
        txt.print_bool(failed)
        txt.nl()
    }
}
