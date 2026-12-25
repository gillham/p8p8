; A key that stays down comes again (f256.key_repeat): "a" is held for a second, which is
; the first one, half a second of nothing and then one every 3 frames, about ten more.
; Then the same with the repeat turned off: one.  (Other keys are typed between the two,
; so that the second is well behind the first one's time.)
%import textio

main {
    sub start() {
        ubyte many = held()
        txt.print("with repeat: one ")
        txt.print_bool(many == 1)
        txt.print(" some ")
        txt.print_bool(many >= 6 and many <= 14)
        txt.nl()
        f256.key_repeat = false
        txt.print("without: ")
        txt.print_ub(held())
        txt.nl()
    }

    ; how many times the next "a" comes within a second and a half of its first
    sub held() -> ubyte {
        ubyte count = 1
        while txt.waitkey() != 'a' {
        }
        uword stop_at = f256.jiffies + 90
        while ((f256.jiffies - stop_at) as word) < 0 {
            if f256.key_get() == 'a'
                count++
        }
        return count
    }
}
