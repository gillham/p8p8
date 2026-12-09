; A keyboard for the tests (make keycheck): the matrix is what the test puts into `fake`,
; so that the scanner's shared part can be tried with any keys held, on the host and in
; an emulator.  It is laid out as the C64's: 8 rows, the two shifts, C= and CTRL where
; they are there, DEL, the cursor keys and space too.

kdev {
    %option ignore_unused

    const ubyte ROWS = 8
    const ubyte GHOSTS = 1              ; a matrix: three keys can make a fourth look pressed
    const ubyte MODS = 4
    ubyte[MODS] mod_row = [1, 6, 7, 7]          ; left shift (15), right shift (52), C= (61), CTRL (58)
    ubyte[MODS] mod_mask = [$80, $10, $20, $04]
    ubyte[MODS] mod_bit = [1, 8, 2, 4]
    const ubyte REPEATS = 4
    ubyte[REPEATS] repeats = [60, 0, 2, 7]      ; space, DEL, the two cursor keys
    ubyte[ROWS] now

    ubyte[ROWS] fake
    bool trusted = true

    sub read() -> bool {
        if not trusted
            return false
        ubyte i
        for i in 0 to ROWS - 1
            now[i] = fake[i]
        return true
    }

    ; which key: DEL, the two cursor keys and space as the C64 has them, every other key
    ; a number of its own
    sub key_of(ubyte code) -> ubyte {
        when code {
            0 -> return $14
            2 -> return $1d
            7 -> return $11
            60 -> return $20
            else -> return 100 + code
        }
    }

    ; what it types: the key; with shift 1 less; nothing with CTRL
    sub typed_of(ubyte code, ubyte mods) -> ubyte {
        if mods & 4 != 0
            return 0
        if mods & 9 != 0
            return key_of(code) - 1
        return key_of(code)
    }

    sub hook() {
    }

    sub unhook() {
    }
}
