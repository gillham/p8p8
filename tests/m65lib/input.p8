; mega65_input: with nothing pressed no button is down, and the keyboard goes on afterwards.
%import textio
%import mega65_input
%zeropage basicsafe

main {
    sub start() {
        ; nothing is pressed (once the RETURN of the RUN is let go): no button of either
        ; pad is down, with the keys read as well
        mega65.pad_buttons = true
        mega65.wait_frames(50)
        mega65.update_inputs()
        mega65.wait_frame()
        mega65.update_inputs()
        txt.print_uwhex(mega65.player1_buttons, true)
        txt.spc()
        txt.print_uwhex(mega65.player1_new_buttons, true)
        txt.spc()
        txt.print_uwhex(mega65.player2_buttons, true)
        txt.spc()
        txt.print_ubhex(mega65.read_keys(), true)
        txt.nl()
        ; the paddle lines, where a pad's second and third button are: at rest
        txt.print_ubhex(mega65.POTAX, true)
        txt.print_ubhex(mega65.POTBX, true)
        txt.nl()
        ; the KERNAL's keyboard goes on after it
        txt.print_ubhex(c64.CIA1PRA, true)
        txt.nl()
    }
}
