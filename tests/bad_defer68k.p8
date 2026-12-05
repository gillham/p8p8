; defer in a subroutine that can be entered again, which the 68000 targets refuse when the
; deferred code names something of the subroutine's (upstream's TestDeferRecursionCheck).
; The lines marked "refused" are the errors; the same program is accepted for a 6502.
main {
    struct S {
        ^^ubyte pu
    }
    struct Node {
        ubyte value
    }
    const ubyte LIMIT = 10
    ubyte @shared global
    S block_s

    sub direct(ubyte n) {
        ubyte local = n
        defer local++                       ; refused
        if n < LIMIT
            direct(n + 1)
    }

    sub by_field(ubyte n) {
        S s
        defer s.pu^^ = 99                   ; refused
        if n < LIMIT
            by_field(n + 1)
    }

    sub by_block_field(ubyte n) {
        defer block_s.pu^^ = 99
        if n < LIMIT
            by_block_field(n + 1)
    }

    sub only_global(ubyte n) {
        ubyte local = n
        defer global = LIMIT
        if local < LIMIT
            only_global(n + 1)
    }

    sub not_recursive(ubyte n) {
        ubyte local = n
        defer local++
    }

    sub ping(ubyte n) {
        ubyte count = n
        defer count--                       ; refused
        if n != 0
            pong(n - 1)
    }

    sub pong(ubyte n) {
        if n != 0
            ping(n - 1)
    }

    sub taken() {
        ubyte local
        defer local = 1                     ; refused
    }

    sub in_loop(ubyte n) {
        ubyte k
        for k in 0 to 2 {
            if k == 1 {
                defer k = 0                 ; refused
            }
        }
        if n < LIMIT
            in_loop(n + 1)
    }

    sub by_pointer(ubyte n) {
        ^^Node p = 20000
        defer p.value = 0                   ; refused
        if n < LIMIT
            by_pointer(n + 1)
    }

    sub by_parameter(ubyte n) {
        defer global = n                    ; refused
        if n < LIMIT
            by_parameter(n + 1)
    }

    sub by_index(ubyte n) {
        ubyte[4] cells
        defer cells[1] = 0                  ; refused
        if n < LIMIT
            by_index(n + 1)
    }

    sub by_alias(ubyte n) {
        ubyte local
        alias other = local
        defer other = 1                     ; refused
        if n < LIMIT
            by_alias(n + 1)
    }

    sub dispatched() {
        ubyte local
        defer local = 2                     ; refused
    }

    sub plain() {
        global++
    }

    sub start() {
        direct(0)
        by_field(0)
        by_block_field(0)
        only_global(0)
        not_recursive(0)
        ping(4)
        pointer address = &taken
        global = address == 0 as ubyte
        in_loop(0)
        by_pointer(0)
        by_parameter(0)
        by_index(0)
        by_alias(0)
        on global call (dispatched, plain)
    }
}
