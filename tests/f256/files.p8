; diskio on the SD card: save and load, a file that is not there, text lines (LF, CR LF
; and none at the end), seek before and after the file's end, rename, delete, the
; directory with a pattern, and directories.
%import textio
%import diskio

main {
    uword buf = memory("buf", 700, 0)
    ubyte[80] line

    sub start() {
        uword i
        for i in 0 to 699
            buf[i] = lsb(i) ^ msb(i) ^ 90
        txt.print("save_raw ")
        txt.print_bool(diskio.save_raw("p8test.bin", buf, 700))
        txt.spc()
        txt.print(diskio.status())
        txt.nl()
        sys.memset(buf, 700, 0)
        txt.print("load_raw ")
        txt.print_uw(diskio.load_raw("p8test.bin", buf) - buf)
        txt.print(" wrong ")
        txt.print_uw(wrong(700))
        txt.nl()

        txt.print("save ")
        txt.print_bool(diskio.save("p8test.prg", buf, 300))
        txt.print(" address ")
        txt.print_bool(diskio.get_loadaddress("p8test.prg") == buf)
        sys.memset(buf, 700, 0)
        txt.print(" load ")
        txt.print_uw(diskio.load("p8test.prg", 0) - buf)
        txt.print(" wrong ")
        txt.print_uw(wrong(300))
        txt.print(" moved ")
        txt.print_uw(diskio.load("p8test.prg", buf + 400) - buf)
        txt.spc()
        txt.print_bool(buf[400] == buf[0] and buf[699] == buf[299])
        txt.nl()

        txt.print("exists ")
        txt.print_bool(diskio.exists("p8test.bin"))
        txt.spc()
        txt.print_bool(diskio.exists("p8nothere.bin"))
        txt.spc()
        txt.print(diskio.status())
        txt.print(" load ")
        txt.print_uw(diskio.load_raw("p8nothere.bin", buf))
        txt.nl()

        if diskio.f_open_w("p8test.txt") {
            void diskio.f_write("one\x0atwo\x0d\x0a\x0afour", 14)
            diskio.f_close_w()
        }
        if diskio.f_open("p8test.txt") {
            repeat {
                ubyte n, st
                n, st = diskio.f_readline(&line)
                txt.chrout('[')
                txt.print(&line)
                txt.chrout(']')
                txt.print_ub(n)
                txt.spc()
                if st != 0
                    break
            }
            txt.nl()
            ; the end was reached: the file is opened again for this
            txt.print("seek ")
            txt.print_bool(diskio.f_seek(4))
            txt.spc()
            txt.print_uw(diskio.f_read(&line, 3))
            line[3] = 0
            txt.spc()
            txt.print(&line)
            txt.spc()
            txt.print_bool(diskio.f_seek(10))
            txt.spc()
            txt.print_uw(diskio.f_read(&line, 40))
            line[4] = 0
            txt.spc()
            txt.print(&line)
            diskio.f_close()
            txt.nl()
        }

        diskio.rename("p8test.txt", "p8other.txt")
        txt.print("rename ")
        txt.print_ub(diskio.status_code())
        txt.spc()
        txt.print_bool(diskio.exists("p8other.txt"))
        txt.spc()
        txt.print_bool(diskio.exists("p8test.txt"))
        txt.nl()

        txt.print("volume ")
        txt.print_bool(diskio.diskname() != 0)
        txt.nl()
        if diskio.lf_start_list("p8*") {
            while diskio.lf_next_entry() {
                txt.print(diskio.list_filename)
                txt.spc()
                txt.print_uw(diskio.list_blocks)
                txt.nl()
            }
            diskio.lf_end_list()
        }
        txt.print("free ")
        txt.print_bool(diskio.list_free != 0)
        txt.nl()

        diskio.mkdir("p8dir")
        txt.print("mkdir ")
        txt.print_ub(diskio.status_code())
        txt.print(" file in it ")
        txt.print_bool(diskio.save_raw("p8dir/inside.bin", buf, 10))
        txt.spc()
        txt.print_bool(diskio.exists("p8dir/inside.bin"))
        diskio.delete("p8dir/inside.bin")
        diskio.rmdir("p8dir")
        txt.print(" rmdir ")
        txt.print_ub(diskio.status_code())
        txt.nl()

        diskio.delete("p8other.txt")
        diskio.delete("p8test.bin")
        diskio.delete("p8test.prg")
        txt.print("delete ")
        txt.print_ub(diskio.status_code())
        txt.spc()
        txt.print_bool(diskio.exists("p8other.txt") or diskio.exists("p8test.bin") or diskio.exists("p8test.prg"))
        diskio.delete("p8nothere.bin")
        txt.spc()
        txt.print_ub(diskio.status_code())
        txt.nl()
    }

    sub wrong(uword count) -> uword {
        uword bad = 0
        uword i
        for i in 0 to count - 1
            if buf[i] != lsb(i) ^ msb(i) ^ 90
                bad++
        return bad
    }
}
