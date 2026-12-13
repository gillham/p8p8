; A call of a subroutine with several values inside an expression: refused, for an
; ordinary subroutine as for an asmsub.  As the whole value of an assignment, a
; declaration or a return, and as a statement, it is fine.
%import textio
%import strings
%zeropage basicsafe

main {
    sub pair(ubyte x) -> ubyte, bool {
        return x + 1, x > 3
    }
    sub both(ubyte x) -> ubyte, bool {
        return pair(x)                          ; fine: every value is passed on
    }
    sub twins() -> ubyte, ubyte {
        return 1, 2
    }
    sub start() {
        ubyte v = 5
        bool flag
        str s = "hello"
        v, flag = pair(v)                       ; fine
        ubyte first
        bool second
        first, second = both(v)                 ; fine
        ubyte one, two = twins()                ; fine
        void pair(v)                            ; fine
        pair(v)                                 ; fine
        v, void = strings.find(s, 'l')          ; fine
        if pair(v) != 255                       ; refused
            txt.print("a")
        if v == 0 or pair(v) != 255             ; refused
            txt.print("b")
        while pair(v) == 3                      ; refused
            v++
        txt.print_ub(pair(v))                   ; refused
        if strings.find(s, 'l') != 255          ; refused
            txt.print("c")
        v = s[pair(v)]                          ; refused
        v = pair(v) + 1                         ; refused (as an assignment value)
        txt.print_ub(first)
        txt.print_bool(second)
        txt.print_ub(one + two)
    }
}
