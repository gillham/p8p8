; swap() of struct variables, struct types from another block, fields of direct struct variables
%import textio
%zeropage basicsafe

shapes {
    struct Point {
        ubyte x
        uword y
    }
    struct Node {
        ^^uword ptr
        long l
    }
}

main {
    shapes.Point p = [1, 2000]
    shapes.Point q = [3, 4000]
    shapes.Point[3] arr
    shapes.Node n
    uword target = 5

    sub show(str name, ubyte x, uword y) {
        txt.print(name)
        txt.spc()
        txt.print_ub(x)
        txt.spc()
        txt.print_uw(y)
        txt.nl()
    }

    sub start() {
        swap(p, q)
        show("p", p.x, p.y)
        show("q", q.x, q.y)
        ubyte i
        for i in 0 to 2 {
            if i != 1
                swap(p, q)
            show("lp", p.x, p.y)
        }
        p.x = 0
        p.y = 0
        show("zero", p.x, p.y)
        arr[0].x = 10
        arr[0].y = 100
        arr[2].x = 30
        arr[2].y = 300
        swap(arr[0], arr[2])
        show("a0", arr[0].x, arr[0].y)
        show("a2", arr[2].x, arr[2].y)
        n.ptr = &target
        n.ptr^^ = 1234
        txt.print_uw(target)
        txt.nl()
        n.l = 100000
        n.l += 23456
        txt.print_l(n.l)
        txt.nl()
        q.y += p.x + 7
        show("q", q.x, q.y)
    }
}
