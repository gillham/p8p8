%import benchbody
%zeropage basicsafe
%option no_sysinit
timer {
    const uword PER_SECOND = 60
    sub now() -> uword {
        return cbm.RDTIM16()
    }
}
main {
    sub start() {
        txt.iso()
        bench.run()
    }
}
