%import textio
%zeropage basicsafe

; The controller's routines.  The test's runner holds buttons of the first controller
; (tests/snes/inputs.pad): what changes is printed, start ends the program.
main {
    sub start() {
        uword last = 0
        repeat {
            sys.waitvsync()
            snes.update_inputs()
            if snes.player1_buttons != last {
                last = snes.player1_buttons
                txt.print("held ")
                txt.print_uwhex(last, true)
                txt.print(" new ")
                txt.print_uwhex(snes.player1_new_buttons, true)
                txt.print(" second ")
                txt.print_uwhex(snes.player2_buttons, true)
                txt.nl()
            }
            if snes.player1_new_buttons & snes.PAD_START != 0
                break
        }
        txt.print("done\n")
    }
}
