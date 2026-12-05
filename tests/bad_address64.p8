; Addresses and words where a pointer is wider than a word: what is refused, on llvm64
; (8 bytes) in the words of upstream's LLVM branch, and on a 68000 (4 bytes), where a long
; holds an address.  An address does not go into a word or a byte without a cast, nor a
; word into a pointer to something.  The last block is p8p8's own: a word array whose
; value has addresses in it.
main {
    struct S {
        ubyte v
    }
    str one = "one"
    str two = "two"
    ubyte[4] bytes
    uword[2] slots
    uword plain
    word signed
    ubyte small
    long big
    pointer anyp
    ^^ubyte bp
    ^^S sp

    sub take(uword address) {
        plain = address
    }

    sub give() -> uword {
        return bp                   ; refused
    }

    sub start() {
        ubyte k = 1
        plain = one                 ; refused
        plain = bp                  ; refused
        plain = sp                  ; refused
        slots[1] = one              ; refused
        signed = bp                 ; refused
        small = bp                  ; refused
        big = bp                    ; refused
        big = one                   ; refused
        take(one)                   ; refused
        take(bytes)                 ; refused
        take(bp)                    ; refused
        bp = plain                  ; refused
        sp = plain                  ; refused
        bp = bp + k as uword * 2    ; refused: the cast is of the whole sum
        bp = plain + 2              ; refused
        ^^ubyte lp = plain          ; refused
        ; what is fine
        anyp = plain
        anyp = bp
        bp = anyp
        bp = one
        bp = bp + (k as uword) * 2
        plain = &bytes as uword
        plain = bp as uword
        bp = plain as ^^ubyte
        bp = 4096
        plain = give()
        pointer[2] wide = [one, two]
        str[2] texts = [one, two]
        anyp = wide[0]
        bp = texts[1]
    }
}

tables {
    str one = "one"
    str two = "two"
    uword[2] names = [one, two]             ; refused, twice
    uword[] literals = ["a", "b"]           ; refused, twice
}
