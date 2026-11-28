; a float field of a struct variable, changed in place
%import textio
%import floats
%zeropage basicsafe

main {
    struct Node {
        ubyte tag
        float f
    }
    Node n
    Node m = [2, 1.25]

    sub start() {
        n.f = 5.5
        n.f -= 2.0
        txt.print_f(n.f)
        txt.nl()
        m.f *= 4.0
        m.f += n.f
        txt.print_f(m.f)
        txt.nl()
        swap(n, m)
        txt.print_f(n.f)
        txt.spc()
        txt.print_ub(n.tag)
        txt.spc()
        txt.print_f(m.f)
        txt.nl()
    }
}
