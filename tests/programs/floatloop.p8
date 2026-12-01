; Loop counters of a program with floating point: on a Commodore the ROM's routines write
; to cells of the zero page (an integer that becomes a float clears $0d on the C64), and a
; counter that lives in one of them never reaches its end.  (The pow benchmark of
; C-Bench-64, smaller.)
%import textio
%import floats

main {
    sub start() {
        test.benchmark()
        txt.print_f(floats.floor(test.res))
        txt.nl()
        txt.print_uw(test.res as uword)
        txt.nl()
    }
}

test {
    const ubyte N_ITER = 3
    const ubyte SIZE = 8
    float[SIZE] array
    float res

    sub benchmark() {
        ubyte i,j
        res = 0
        for j in 0 to SIZE-1 {
            array[j]=0
        }
        for i in 0 to N_ITER-1 {
            for j in 0 to SIZE-1 {
                array[j] += testpow(2.5 / ((i + 1) as float), j)
            }
        }
        for j in 0 to SIZE-1 {
            res += array[j]
        }
    }

    sub testpow(float x, ubyte y) -> float {
        float tmp = x
        if y == 0
            return 1
        repeat y-1
            tmp *= x
        return tmp
    }
}
