; p[i] in a for loop over a word i: the loops that can keep the element's address in a
; pointer that steps with i, and the ones that must not (the body changes p or i, calls
; something, or the address of one of them is known).  Every line is a checksum.
%import textio
%zeropage basicsafe

main {
    ^^ubyte bytes = memory("walkbytes", 700, 0)
    ^^uword words = memory("walkwords", 700, 0)
    ^^ubyte moving = memory("walkmoving", 700, 0)
    uword escaped
    uword total

    sub clear() {
        uword k
        for k in 0 to 699 {
            bytes[k] = 0
            moving[k] = 0
        }
        for k in 0 to 349
            words[k] = 0
    }

    sub sum_bytes() {
        uword k
        total = 0
        for k in 0 to 699
            total += bytes[k] * ((k & 7) + 1)
        txt.print_uw(total)
        txt.spc()
    }

    sub sum_moving() {
        uword k
        total = 0
        for k in 0 to 699
            total += moving[k] * ((k & 7) + 1)
        txt.print_uw(total)
        txt.spc()
    }

    sub sum_words() {
        uword k
        total = 0
        for k in 0 to 349
            total += words[k] ^ k
        txt.print_uw(total)
        txt.spc()
    }

    sub bump() {
        bytes++
    }

    sub by_parameter(uword from, uword upto, ^^ubyte where) {
        uword n
        for n in from to upto
            where[n] = lsb(n) | 1
    }

    sub start() {
        uword i
        uword j
        uword a
        uword b
        ^^ubyte local
        uword plain

        ; constant ranges, up and down, steps
        clear()
        for i in 0 to 299
            bytes[i] = lsb(i)
        sum_bytes()
        for i in 699 downto 400
            bytes[i] = msb(i) + 3
        sum_bytes()
        for i in 1 to 699 step 2
            bytes[i] += 5
        sum_bytes()
        for i in 690 downto 3 step -7
            bytes[i] ^= 255
        sum_bytes()
        txt.nl()

        ; ranges that are known when the program runs; an empty one
        clear()
        a = 5
        b = 611
        for i in a to b
            bytes[i] = lsb(i * 3)
        sum_bytes()
        for i in b downto a
            bytes[i] += 1
        sum_bytes()
        a = 20
        b = 10
        for i in a to b
            bytes[i] = 99
        sum_bytes()
        txt.nl()

        ; several uses, break and continue, the variable afterwards
        clear()
        for i in 0 to 500 {
            if i & 3 == 0
                continue
            if bytes[i] == 0
                bytes[i] = 7
            else
                bytes[i]++
            if i == 444
                break
            bytes[i] += bytes[i]
        }
        sum_bytes()
        txt.print_uw(i)
        txt.spc()
        txt.print_ub(bytes[i])
        txt.nl()

        ; words, and two loops in each other
        clear()
        for i in 0 to 349
            words[i] = i * 5
        sum_words()
        for i in 300 downto 2
            words[i] += words[i - 1]
        sum_words()
        for i in 0 to 20 {
            for j in 0 to 30 {
                bytes[j] += lsb(i)
                words[i] += bytes[j]
            }
            bytes[i + 100] = lsb(words[i])
        }
        sum_bytes()
        sum_words()
        txt.nl()

        ; a pointer of the subroutine, a word used as one, parameters
        clear()
        local = bytes + 50
        for i in 0 to 299
            local[i] = lsb(i) ^ 85
        plain = bytes + 400
        for i in 0 to 255
            plain[i] = lsb(i) + 1
        sum_bytes()
        by_parameter(3, 300, bytes)
        by_parameter(9, 2, bytes)
        sum_bytes()
        txt.nl()

        ; the high end of the range: the addresses wrap as the sum p + i does
        clear()
        local = bytes + 10
        for i in 65530 to 65535
            local[i] = 200
        sum_bytes()
        txt.nl()

        ; the body changes the loop variable
        clear()
        for i in 0 to 600 {
            bytes[i] = 1
            if i & 15 == 3
                i += 2
        }
        sum_bytes()
        ; the body changes the pointer
        local = bytes
        for i in 0 to 300 {
            local[i] = 2
            if i == 150
                local = moving
        }
        sum_bytes()
        sum_moving()
        ; a call in the body changes the pointer
        for i in 0 to 100 {
            bytes[i] = 3
            if i & 31 == 31
                bump()
        }
        bytes -= 3
        sum_bytes()
        txt.nl()

        ; the pointer is changed through its address
        clear()
        escaped = bytes
        ^^uword handle = &escaped
        for i in 0 to 300 {
            escaped[i] = 4
            if i == 99
                handle[0] = moving
        }
        sum_bytes()
        sum_moving()
        txt.nl()

        ; the pointer is declared in the body, so it gets its value there every round
        clear()
        for i in 0 to 200 {
            ^^ubyte inner = bytes
            if i & 1 == 1
                inner = moving
            inner[i] = 5
        }
        sum_bytes()
        sum_moving()
        txt.nl()

        ; a return in the body runs the subroutine's deferred statements
        clear()
        leaving(77)
        sum_bytes()
        sum_moving()
        txt.nl()
    }

    sub leaving(uword last) {
        ^^ubyte dp = bytes
        uword di
        defer {
            dp = moving
            dp[di] = 7
        }
        for di in 0 to 200 {
            dp[di] = 6
            if di == last
                return
        }
    }
}
