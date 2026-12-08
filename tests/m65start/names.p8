%import textio
%import diskio
%zeropage basicsafe

; Started by BASIC 65's LOAD (tests/m65lib.sh), which leaves the bank file names are read
; from at 1: the files this program makes must have their names all the same.  The second
; half sets that bank to 1 itself, as a program might that loads into another bank.

main {
    ubyte[16] data = [1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16]
    sub start() {
        if diskio.f_open_w("first.txt") {
            void diskio.f_write(&data, 16)
            diskio.f_close_w()
        }
        void diskio.save("second.bin", &data, 16)
        diskio.rename("first.txt", "third.txt")
        txt.print_bool(diskio.exists("second.bin"))
        txt.spc()
        txt.print_bool(diskio.exists("third.txt"))
        txt.spc()
        txt.print_bool(diskio.exists("first.txt"))
        txt.nl()
        cbm.SETBNK(0, 1)
        void diskio.save("fourth.bin", &data, 16)
        txt.print_bool(diskio.exists("fourth.bin"))
        txt.nl()
    }
}
