; %assert outside a block, with builtin functions and a name of the program in it
%import textio
%zeropage basicsafe

%assert sizeof(pointer) == 2 or sizeof(pointer) == 4 or sizeof(pointer) == 8, "unsupported pointer size"
%assert len("abc") == 3
%assert main.COUNT == 5, "the constant"

main {
    const ubyte COUNT = 5

    sub start() {
        ubyte x = COUNT
        x += len("abc")
        txt.print_ub(x)
        txt.nl()
    }
}
