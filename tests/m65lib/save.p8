; mega65_save: a table saved to the disk image and read back; files that are not to be trusted.
%import textio
%import diskio
%import mega65_save
%zeropage basicsafe

main {
    ubyte[40] scores
    ubyte[40] back
    ubyte[46] raw

    sub start() {
        ubyte i
        ubyte before = mega65.CHRCOUNT
        for i in 0 to 39
            scores[i] = i * 3 + 1
        txt.print_uwhex(mega65_save.checksum(&scores, 40), true)
        txt.spc()
        txt.print_bool(mega65_save.read("scores", &back, 40))       ; nothing there yet
        txt.spc()
        txt.print_bool(mega65_save.write("scores", &scores, 40))
        txt.spc()
        txt.print_bool(mega65_save.read("scores", &back, 40))
        txt.spc()
        txt.print_ub(back[39])
        txt.spc()
        txt.print_bool(mega65_save.read("scores", &back, 39))       ; another size: refused
        txt.nl()
        ; saved again with other numbers: the newer file is the one that is read
        scores[5] = 99
        txt.print_bool(mega65_save.write("scores", &scores, 40))
        txt.spc()
        txt.print_bool(mega65_save.read("scores", &back, 40))
        txt.spc()
        txt.print_ub(back[5])
        txt.nl()
        ; the same file with one byte changed, and one that is cut short
        void diskio.f_open("scores")
        txt.print_uw(diskio.f_read(&raw, 46))
        diskio.f_close()
        raw[10]++
        txt.spc()
        void diskio.f_open_w("changed")
        void diskio.f_write(&raw, 46)
        diskio.f_close_w()
        txt.print_bool(mega65_save.read("changed", &back, 40))
        txt.spc()
        raw[10]--
        void diskio.f_open_w("short")
        void diskio.f_write(&raw, 30)
        diskio.f_close_w()
        txt.print_bool(mega65_save.read("short", &back, 40))
        txt.spc()
        void diskio.f_open_w("whole")
        void diskio.f_write(&raw, 46)
        diskio.f_close_w()
        txt.print_bool(mega65_save.read("whole", &back, 40))
        txt.nl()
        mega65_save.erase("scores")
        txt.print_bool(mega65_save.read("scores", &back, 40))
        txt.spc()
        txt.print_bool(mega65.CHRCOUNT == before)                        ; the MEGA65's registers are still there
        txt.nl()
    }
}
