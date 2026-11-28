%import textio
%import arena
main {
    arena.Arena a1
    arena.Arena a2
    sub start() {
        arena.init(&&a1, memory("slab1", 100, 0), 100)
        arena.init(&&a2, memory("slab2", 50, 0), 50)
        pointer p1 = arena.alloc(&&a1, 60)
        pointer p2 = arena.alloc(&&a1, 60)
        pointer p3 = arena.alloc(&&a2, 40)
        txt.print_bool(p1 != 0)
        txt.print_bool(p2 == 0)
        txt.print_bool(p3 != 0)
        arena.reset(&&a1)
        txt.print_bool(arena.alloc(&&a1, 60) == p1)
        txt.nl()
    }
}
