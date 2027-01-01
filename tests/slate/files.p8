; The system's files through the module slate: a file is written to the card, read back
; in pieces, found in the directory's listing, renamed and removed; what a call that
; fails returns; and the program's arguments (none here).
%import slate
%import textio
%import strings

main {
    ubyte[40] buffer
    str name = "sd:P8FILES.TMP"
    str name2 = "sd:P8FILES2.TMP"

    sub start() {
        bool failed
        ubyte handle
        uword count

        failed, handle = slate.open("sd:NO SUCH FILE", slate.O_READ)
        txt.print("missing: ")
        txt.print_bool(failed)
        txt.spc()
        txt.print_ub(handle)
        txt.nl()

        failed, handle = slate.open(name, slate.O_WRITE | slate.O_CREATE | slate.O_TRUNC)
        txt.print("create: ")
        txt.print_bool(failed)
        txt.nl()
        str line = "the quick brown fox\n"
        repeat 3 {
            failed, count = slate.write(handle, line, strings.length(line))
            txt.print_uw(count)
            txt.spc()
        }
        failed, handle = slate.close(handle)
        txt.print_bool(failed)
        txt.nl()

        failed, handle = slate.open(name, slate.O_READ)
        uword total = 0
        repeat {
            failed, count = slate.read(handle, &buffer, 25)
            if failed or count == 0
                break
            total += count
            buffer[count] = 0
            txt.print(&buffer)
            txt.chrout('|')
        }
        txt.nl()
        txt.print_uw(total)
        txt.nl()
        void slate.close(handle)

        failed, handle = slate.rename(name, name2)
        txt.print("rename: ")
        txt.print_bool(failed)
        failed, handle = slate.open(name, slate.O_READ)
        txt.print(" old: ")
        txt.print_bool(failed)
        failed, handle = slate.open(name2, slate.O_READ)
        txt.print(" new: ")
        txt.print_bool(failed)
        void slate.close(handle)
        failed, handle = slate.remove(name2)
        txt.print(" remove: ")
        txt.print_bool(failed)
        failed, handle = slate.open(name2, slate.O_READ)
        txt.print(" gone: ")
        txt.print_bool(failed)
        txt.nl()

        txt.print("arguments: [")
        txt.print(slate.arguments())
        txt.print("]\n")
        uword before = slate.ticks()
        slate.sleep(10)
        txt.print("slept: ")
        txt.print_bool(slate.ticks() - before >= 10)
        txt.nl()
    }
}
