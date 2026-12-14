%import textio
%import xmem
%import keyboard
%import part
%zeropage basicsafe
%overlay 1, part

; what -compat says: each line here builds with p8c and not with upstream's compiler
main {
    sub start() {
        byte sb = cx16.r0sL
        uword uw = cx16.r0
        word sw
        bool b
        b = sb > 300
        b = 300 > sb
        b = sb > uw
        b = uw > sb
        sw = sb + uw
        sb += 300
        sw = sw % 7
        sb %= 3
        ; nothing is said about these
        b = sb > 100
        b = sb > sw
        b = sw > uw
        sw = sb + 100
        part.work()
        cx16.r5 = b as ubyte
    }
}
