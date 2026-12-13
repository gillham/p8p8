; -depfile: a program with a module of its own, one from a directory with a space in
; its name, an included assembly file and an included binary one
%import textio
%import part
%import other
%zeropage basicsafe

main {
    sub start() {
        txt.print_ub(part.value())
        txt.print_ub(other.value())
        txt.print_ub(table[1])
        txt.nl()
    }

    asmsub more() {
        %asminclude "extra.asm"
    }

    table:
        %asmbinary "table.bin"
}
