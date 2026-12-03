; mega65_files: files of the SD card into the attic RAM and chip RAM (tests/m65lib.sh makes them);
; and a save through the KERNAL to a disk image, with the MEGA65's registers still there afterwards.
%import textio
%import diskio
%import mega65_files
%import mega65_dma
%zeropage basicsafe

main {
    ubyte[4] got
    ubyte[16] scores = [1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16]
    ubyte[16] back

    sub start() {
        ; a file of 70000 bytes into the attic RAM: the first byte, one in the middle, the last
        txt.print_bool(mega65_files.load("data.bin", $8040000))
        mega65_dma.copy($8040000, &got as long, 1)
        mega65_dma.copy($8040000 + 300, &got as long + 1, 1)
        mega65_dma.copy($8050000 + 4463, &got as long + 2, 1)
        txt.spc()
        txt.print_ub(got[0])
        txt.spc()
        txt.print_ub(got[1])
        txt.spc()
        txt.print_ub(got[2])
        txt.nl()
        ; a small one into chip RAM, bank 4
        txt.print_bool(mega65_files.load("small.bin", $48000))
        mega65_dma.copy($48000 + 199, &got as long, 1)
        txt.spc()
        txt.print_ub(got[0])
        txt.nl()
        ; one that is not there
        txt.print_bool(mega65_files.load("nothere.bin", $48000))
        txt.nl()
        ; saving: through the KERNAL, to the disk image in drive 8
        ubyte before = mega65.CHRCOUNT
        diskio.delete("scores")
        txt.print_bool(diskio.save("scores", &scores, 16))
        txt.spc()
        txt.print_uw(diskio.load("scores", &back) - &back)
        txt.spc()
        txt.print_ub(back[15])
        txt.spc()
        ; are the MEGA65's registers still there after the KERNAL's disk routines
        txt.print_bool(mega65.CHRCOUNT == before)
        mega65.unlock()
        txt.print_bool(mega65.CHRCOUNT == before)
        txt.nl()
    }
}
