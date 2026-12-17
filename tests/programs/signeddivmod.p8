%import textio
%zeropage basicsafe

; The signed divmod() and the signed remainder: the quotient is cut off towards
; zero and the remainder has the sign of the first number, on every target.
; (Upstream has them on the 6502 since 14.1; the remainder of a long too.)
; (Eighteen lines: what a screen of 25 keeps from the start.)

main {
    sub start() {
        bytes(-7, 3)
        bytes(7, -3)
        bytes(-7, -3)
        bytes(-128, 127)
        bytes(127, -128)
        words(-7, 3)
        words(-30000, 7)
        words(30000, -7)
        words(-32768, 32767)
        words(-1, 1000)
        longs(-100000, 7)
        longs(100000, -7)
        longs(2000000000, 1000000007)
        longs(-2000000000, 1000000007)
        longs(-1, 5)

        ; with a number that is known (divmod wants both of one type)
        const byte SEVEN = 7
        const word THREEHUNDRED = 300
        byte b = -100
        byte bq
        byte br
        bq, br = divmod(b, SEVEN)
        txt.print_b(bq)
        txt.spc()
        txt.print_b(br)
        txt.spc()
        txt.print_b(b % 7)
        txt.nl()
        word w = -20000
        word wq
        word wr
        wq, wr = divmod(w, THREEHUNDRED)
        txt.print_w(wq)
        txt.spc()
        txt.print_w(wr)
        txt.spc()
        txt.print_w(w % 300)
        txt.nl()
        long l = -123456789
        txt.print_l(l % 1000)
        txt.spc()
        l %= 77
        txt.print_l(l)
        txt.nl()
    }

    sub bytes(byte a, byte b) {
        byte q
        byte r
        q, r = divmod(a, b)
        txt.print_b(q)
        txt.spc()
        txt.print_b(r)
        txt.spc()
        txt.print_b(a / b)
        txt.spc()
        txt.print_b(a % b)
        txt.nl()
    }

    sub words(word a, word b) {
        word q
        word r
        q, r = divmod(a, b)
        txt.print_w(q)
        txt.spc()
        txt.print_w(r)
        txt.spc()
        txt.print_w(a / b)
        txt.spc()
        txt.print_w(a % b)
        txt.nl()
    }

    sub longs(long a, long b) {
        txt.print_l(a / b)
        txt.spc()
        txt.print_l(a % b)
        txt.nl()
    }
}
