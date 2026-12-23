%import textio
%import diskio
%zeropage basicsafe

; The current directory and the kinds of directory entries: the SD card with a MicroKernel
; of 2026 (f256.has_chdir).

main {
    ubyte[8] data = [1, 2, 3, 4, 5, 6, 7, 8]

    sub start() {
        txt.print("chdir call ")
        txt.print_bool(f256.has_chdir())
        txt.print(" types ")
        txt.print_bool(diskio.has_types())
        txt.nl()

        diskio.rmdir("p8dir/p8sub")
        diskio.delete("p8dir/inside.bin")
        diskio.rmdir("p8dir")
        diskio.delete("p8plain.bin")

        txt.print("at the start [")
        txt.print(diskio.curdir())
        txt.print("] ")
        txt.print_ub(diskio.status_code())
        txt.nl()

        diskio.mkdir("p8dir")
        void diskio.save_raw("p8plain.bin", &data, 8)
        list("all", 0)
        list("files", 1)
        list("dirs", 2)

        diskio.chdir("p8dir")
        txt.print("chdir ")
        txt.print_ub(diskio.status_code())
        txt.print(" [")
        txt.print(diskio.curdir())
        txt.print("]\n")
        void diskio.save_raw("inside.bin", &data, 8)
        diskio.mkdir("p8sub")
        txt.print("here: ")
        txt.print_bool(diskio.exists("inside.bin"))
        txt.spc()
        txt.print_bool(diskio.exists("p8plain.bin"))
        txt.nl()
        list("in it", 0)

        diskio.chdir("p8sub")
        txt.print("deeper [")
        txt.print(diskio.curdir())
        txt.print("]\n")
        diskio.chdir("..")
        txt.print("up [")
        txt.print(diskio.curdir())
        txt.print("]\n")
        diskio.chdir("nosuchdir")
        txt.print("missing ")
        txt.print_ub(diskio.status_code())
        txt.print(" [")
        txt.print(diskio.curdir())
        txt.print("]\n")
        diskio.chdir("/")
        txt.print("top [")
        txt.print(diskio.curdir())
        txt.print("] ")
        txt.print_bool(diskio.exists("p8dir/inside.bin"))
        txt.spc()
        txt.print_bool(diskio.exists("inside.bin"))
        txt.nl()

        diskio.rmdir("p8dir/p8sub")
        diskio.delete("p8dir/inside.bin")
        diskio.rmdir("p8dir")
        diskio.delete("p8plain.bin")
        txt.print("gone ")
        txt.print_bool(diskio.exists("p8plain.bin"))
        txt.nl()
    }

    sub list(str what, ubyte which) {
        bool ok
        txt.print(what)
        txt.print(":")
        when which {
            1 -> ok = diskio.lf_start_list_files("p8*")
            2 -> ok = diskio.lf_start_list_dirs("p8*")
            else -> ok = diskio.lf_start_list("p8*")
        }
        if ok {
            while diskio.lf_next_entry() {
                txt.spc()
                txt.print(diskio.list_filename)
                txt.chrout('=')
                txt.print(diskio.list_filetype)
            }
            diskio.lf_end_list()
        }
        txt.nl()
    }
}
