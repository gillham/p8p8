; As back.p8, but the program has the zero page: at its end the machine is reset.
%import textio

main {
    sub start() {
        txt.print("started\n")
    }
    %asm {{
        .fill  FILL, 0
    }}
}
