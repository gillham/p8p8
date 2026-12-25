; diskio.f_eof (true when f_readline found nothing more), diskio.list_is_dir, and a
; listing with "" for a pattern, which is everything.
%import textio
%import diskio
%import strings

main {
    ubyte[80] line

    sub start() {
        str text = "one\ntwo\n\nlast"
        void diskio.f_open_w("p8eof.txt")
        void diskio.f_write(text, strings.length(text))
        diskio.f_close_w()

        if diskio.f_open("p8eof.txt") {
            txt.print("at the start ")
            txt.print_bool(diskio.f_eof())
            txt.nl()
            repeat {
                ubyte length, status
                length, status = diskio.f_readline(&line)
                if diskio.f_eof()
                    break
                txt.print_ub(length)
                txt.print(" [")
                txt.print(&line)
                txt.print("]\n")
            }
            txt.print("at the end ")
            txt.print_bool(diskio.f_eof())
            txt.nl()
            diskio.f_close()
        }

        ubyte found = 0
        ubyte entries = 0
        if diskio.lf_start_list("") {
            while diskio.lf_next_entry() {
                entries++
                if diskio.list_filename == "p8eof.txt" {
                    found++
                    txt.print("listed, a directory: ")
                    txt.print_bool(diskio.list_is_dir)
                    txt.nl()
                }
            }
            diskio.lf_end_list()
        }
        txt.print("found ")
        txt.print_ub(found)
        txt.print(" more than one entry ")
        txt.print_bool(entries > 1)
        txt.nl()
        diskio.delete("p8eof.txt")
    }
}
