; mega65_dma: copies through bank 5 and the attic RAM, the transparent value, steps, a list of jobs.
%import textio
%import mega65_dma
%zeropage basicsafe

main {
    ubyte[16] @shared src = [1,2,0,4,0,6,7,0,9,0,0,12,13,0,15,16]
    ubyte[32] @shared dst
    ubyte[mega65_dma.JOB_SIZE * 4] list

    sub show(ubyte n) {
        ubyte i
        for i in 0 to n-1 {
            txt.print_ubhex(dst[i], false)
        }
        txt.nl()
    }

    sub start() {
        ; plain, by way of bank 5 and the attic RAM
        mega65_dma.fill(&dst as long, 32, $ee)
        mega65_dma.copy(&src as long, $50010, 16)
        mega65_dma.copy($50010, $8000100, 16)
        mega65_dma.copy($8000100, &dst as long, 16)
        show(16)
        ; zeros left out
        mega65_dma.fill(&dst as long, 32, $ee)
        mega65_dma.transparent(0)
        mega65_dma.copy($8000100, &dst as long, 16)
        show(16)
        ; every fourth byte of the target, the zeros still left out
        mega65_dma.fill(&dst as long, 32, $ee)
        mega65_dma.steps($0100, $0400)
        mega65_dma.copy(&src as long, &dst as long, 8)
        show(32)
        ; every second byte of the source; every byte of the source twice
        mega65_dma.opaque()
        mega65_dma.fill(&dst as long, 32, $ee)
        mega65_dma.steps($0200, $0100)
        mega65_dma.copy(&src as long, &dst as long, 8)
        mega65_dma.steps($0080, $0100)
        mega65_dma.copy(&src as long, &dst as long + 16, 16)
        show(32)
        ; a list of three: two columns and a fill between them
        mega65_dma.plain()
        mega65_dma.fill(&dst as long, 32, $ee)
        mega65_dma.list_begin(&list)
        mega65_dma.steps($0100, $0800)
        mega65_dma.list_copy(&src as long, &dst as long, 4)
        mega65_dma.list_copy(&src as long + 12, &dst as long + 1, 4)
        mega65_dma.plain()
        mega65_dma.list_fill(&dst as long + 10, 4, $55)
        txt.print_ub(mega65_dma.list_count())
        txt.spc()
        mega65_dma.list_run()
        show(32)
        dst[0] = 0
        mega65_dma.list_run()
        show(32)
    }
}
