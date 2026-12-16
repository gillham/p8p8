; The files of the Picocomputer 6502 (make rp6502cmp): diskio on the system's calls, in
; the directory that the emulator was started in.  What it must print is files.out.

%import textio
%import diskio
%zeropage basicsafe
main {
    ubyte[100] buffer
    sub start() {
        txt.print_bool(diskio.exists("rptest-nothing.txt"))
        txt.spc()
        txt.print_ub(diskio.status_code())
        txt.nl()
        if diskio.f_open_w("rptest-out.txt") {
            void diskio.f_write("first line\nsecond line\n", 23)
            diskio.f_close_w()
        }
        txt.print_bool(diskio.exists("rptest-out.txt"))
        txt.nl()
        if diskio.f_open("rptest-out.txt") {
            repeat {
                ubyte n = diskio.f_readline(&buffer)
                if diskio.f_eof()
                    break
                txt.print_ub(n)
                txt.spc()
                txt.print(&buffer)
                txt.nl()
            }
            diskio.f_seek(6)
            txt.print_uw(diskio.f_read(&buffer, 4))
            buffer[4] = 0
            txt.spc()
            txt.print(&buffer)
            txt.spc()
            txt.print_l(diskio.f_tell())
            txt.nl()
            diskio.f_close()
        }
        diskio.rename("rptest-out.txt", "rptest-moved.txt")
        txt.print_bool(diskio.exists("rptest-out.txt"))
        txt.print_bool(diskio.exists("rptest-moved.txt"))
        txt.nl()
        uword end = diskio.load("rptest-moved.txt", &buffer)
        txt.print_uw(end - &buffer)
        txt.spc()
        txt.print_uw(diskio.load_size())
        txt.nl()
        if diskio.lf_start_list("") {
            while diskio.lf_next_entry() {
                ; (the directory has other things in it: only the file of this test)
                if diskio.list_filename[0] == 'r' and diskio.list_filename[1] == 'p' and diskio.list_filename[2] == 't' {
                    txt.print(diskio.list_filename)
                    txt.spc()
                    txt.print_l(diskio.list_filesize)
                    txt.spc()
                    txt.print_bool(diskio.list_is_dir)
                    txt.nl()
                }
            }
            diskio.lf_end_list()
        }
        diskio.mkdir("rptest-dir")
        diskio.chdir("rptest-dir")
        void diskio.save("inside.bin", &buffer, 23)
        diskio.chdir("..")
        txt.print_bool(diskio.exists("rptest-dir/inside.bin"))
        diskio.delete("rptest-dir/inside.bin")
        diskio.rmdir("rptest-dir")
        txt.print_bool(diskio.exists("rptest-dir"))
        txt.nl()
        void diskio.f_open("rptest-nothing.txt")
        txt.print_ub(diskio.status_code())
        txt.spc()
        txt.print(diskio.status())
        txt.nl()
        diskio.delete("rptest-moved.txt")
        txt.print_bool(diskio.exists("rptest-moved.txt"))
        txt.nl()
        txt.print(diskio.status())
        txt.nl()
    }
}
