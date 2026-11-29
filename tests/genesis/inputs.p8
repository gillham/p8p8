%import textio

; The controller's routines.  The test's runner holds buttons of the first controller
; (tests/genesis/inputs.pad): what changes is printed, start ends the program.
main {
    sub start() {
        uword last = 0
        repeat {
            sys.waitvsync()
            genesis.update_inputs()
            if genesis.player1_buttons != last {
                last = genesis.player1_buttons
                txt.print("held ")
                txt.print_uwhex(last, true)
                txt.print(" new ")
                txt.print_uwhex(genesis.player1_new_buttons, true)
                txt.print(" second ")
                txt.print_uwhex(genesis.player2_buttons, true)
                txt.nl()
            }
            if genesis.player1_new_buttons & genesis.PAD_START != 0
                break
        }
        txt.print("done\n")
    }
}
