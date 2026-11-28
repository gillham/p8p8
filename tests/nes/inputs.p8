%import textio
%zeropage basicsafe

; The controller's routines.  The test's runner holds buttons of the first controller
; (tests/nes/inputs.pad): what changes is printed, start ends the program.
main {
    sub start() {
        ubyte last = 0
        repeat {
            sys.waitvsync()
            nes.update_inputs()
            if nes.player1_buttons != last {
                last = nes.player1_buttons
                txt.print("held ")
                txt.print_ubhex(last, true)
                txt.print(" new ")
                txt.print_ubhex(nes.player1_new_buttons, true)
                txt.print(" second ")
                txt.print_ubhex(nes.player2_buttons, true)
                txt.nl()
            }
            if nes.player1_new_buttons & nes.PAD_START != 0
                break
        }
        txt.print("done\n")
    }
}
