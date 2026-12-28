; A C64 program that reaches beyond $a000, where the BASIC ROM is while BASIC runs.
; It prints a line and ends: BASIC must be back.  (FILL is set by tests/c64high.sh.)
%import textio
%zeropage basicsafe

main {
    sub start() {
        txt.print("started\n")
    }
    %asm {{
        .fill  FILL, 0
    }}
}
