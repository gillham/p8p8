; Which machine: f256.machine() and what follows from it.  The suite runs MAME's F256K.
%import textio

main {
    sub start() {
        ubyte io = f256.io_ctrl
        txt.print("id ")
        txt.print_ubhex(f256.machine_id() & $7f, true)
        txt.print(" machine ")
        txt.print_ub(f256.machine())
        txt.nl()
        txt.print("k ")
        txt.print_bool(f256.machine() == f256.MACHINE_K)
        txt.print(" wifi ")
        txt.print_bool(f256.has_wifi())
        txt.print(" ethernet ")
        txt.print_bool(f256.has_ethernet())
        txt.nl()
        txt.print("mapping kept ")
        txt.print_bool(f256.io_ctrl == io)
        txt.nl()
    }
}
