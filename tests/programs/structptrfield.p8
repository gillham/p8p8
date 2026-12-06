%import textio
%zeropage basicsafe

; pointer fields of direct struct variables, read and written through, and by an alias;
; word array elements compared; on..goto with an array selector in a loop
main {
    struct S {
        ^^bool pb
        ^^ubyte pu
    }
    S s
    bool @shared b
    ubyte @shared u
    ^^S sp
    uword[4] wordarray = [10, 20, 30, 40]
    uword[4] @nosplit packed = [10, 20, 30, 40]
    uword @shared count = 25
    ubyte[4] modes = [2, 1, 1, 0]
    word result
    word check

    sub start() {
        b = false
        s.pb = &b
        s.pb^^ = true
        txt.print_bool(b)
        txt.spc()
        bool r = s.pb^^
        txt.print_bool(r)
        txt.nl()

        u = 0
        s.pu = &u
        s.pu^^ += 5
        s.pu^^ += 2
        txt.print_ub(u)
        txt.spc()
        txt.print_ub(s.pu^^)
        txt.nl()

        b = false
        sp = &s
        alias al = main.sp.pb
        al^^ = true
        txt.print_bool(b)
        b = false
        al[0] = true
        txt.spc()
        txt.print_bool(b)
        txt.nl()

        if count < wordarray[2]
            txt.print("lt ")
        if count <= wordarray[2]
            txt.print("le ")
        if count > wordarray[1]
            txt.print("gt ")
        if count >= wordarray[1]
            txt.print("ge ")
        if count < wordarray[1]
            txt.print("wrong ")
        if count > wordarray[2]
            txt.print("wrong ")
        if wordarray[3] > count
            txt.print("gt2 ")
        if count < packed[2]
            txt.print("lt3 ")
        if count >= packed[3]
            txt.print("wrong ")
        txt.nl()

        ubyte i
        for i in 0 to 3 {
            on modes[i] goto (zero, one, two)
            zero:
                result = $0000
                goto next
            one:
                result = $0011
                goto next
            two:
                result = $0022
            next:
                check += result
        }
        txt.print_w(result)
        txt.spc()
        txt.print_w(check)
        txt.nl()
        if u == 7 {
            on modes[3] + 1 goto (first, second)
            first:
                result = 1
                goto done
            second:
                result = 2
            done:
                result += 100
        }
        txt.print_w(result)
        txt.nl()

        bool c
        c = b == true
        txt.print_bool(c)
        c = b != false
        txt.print_bool(c)
        c = b == false
        txt.print_bool(c)
        c = b != true
        txt.print_bool(c)
        txt.nl()
    }
}
