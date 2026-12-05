; Saved data of the host library (host_save): slots in a directory, read back, replaced,
; erased.  tests/hostsdk.sh runs it in an empty work directory; it prints to the terminal.
%import textio
%import host_save

main {
    ubyte[8] scores = [9, 8, 7, 6, 5, 4, 3, 2]
    ubyte[16] back

    sub start() {
        ubyte k
        host_save.directory("")
        txt.print("empty slot: ")
        txt.print_uw(host_save.read(0, &back, 16))
        txt.nl()
        txt.print("write: ")
        txt.print_bool(host_save.write(0, &scores, 8))
        txt.spc()
        txt.print_bool(host_save.write(1, "second", 6))
        txt.nl()
        txt.print("read: ")
        txt.print_uw(host_save.read(0, &back, 16))
        for k in 0 to 7 {
            txt.spc()
            txt.print_ub(back[k])
        }
        txt.nl()
        scores[0] = 100
        void host_save.write(0, &scores, 3)
        txt.print("after a shorter write: ")
        txt.print_uw(host_save.read(0, &back, 16))
        txt.spc()
        txt.print_ub(back[0])
        txt.nl()
        txt.print("a part: ")
        txt.print_uw(host_save.read(1, &back, 4))
        txt.spc()
        txt.chrout(back[0])
        txt.chrout(back[3])
        txt.nl()
        host_save.erase(0)
        txt.print("erased: ")
        txt.print_uw(host_save.read(0, &back, 16))
        txt.spc()
        txt.print_uw(host_save.read(1, &back, 16))
        txt.nl()
    }
}
