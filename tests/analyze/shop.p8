; A program for tests/analyzecheck.sh: what p8analyze has to find in it.
;   - stock.count (overlay 1) calls main.total, which calls main.price, which calls
;     ledger.lookup (overlay 2): a call from main memory with overlay 1 waiting, two
;     subroutines of main memory below the overlay
;   - stock.list calls ledger.line in a loop: a call from one overlay into another
;   - "in place" is printed by the library; "handed on" goes to main.note, which
;     calls into the other overlay
;   - main.report is called by one overlay only; main.tick's address is taken
;   - ledger.fail is for --cold
;   - main.menu is a dispatcher: five calls of which one runs, one of them an error's.
;     It uses both overlays, so each of its calls may bring one in
;   - main.again is called by overlay 1 and calls back into it: nothing is brought in
%import textio
%zeropage basicsafe
%overlay 1, stock
%overlay 2, ledger

main {
    uword hook
    uword sum

    sub start() {
        hook = &tick
        stock.list()
        txt.print_uw(stock.count())
        txt.nl()
        void call(hook)
        ubyte choice
        for choice in 0 to 4
            menu(choice)
    }

    sub menu(ubyte choice) {
        when choice {
            0 -> stock.list()
            1 -> ledger.line(1)
            2 -> ledger.line(2)
            3 -> void stock.count()
            else -> ledger.fail()
        }
    }

    sub again() {
        stock.tally()
    }

    sub tick() {
        sum++
    }

    sub total(ubyte n) -> uword {
        sum = 0
        ubyte i
        for i in 0 to n - 1
            sum += price(i)
        return sum
    }

    sub price(ubyte item) -> uword {
        return ledger.lookup(item) * 2
    }

    sub note(str text) {
        txt.print(text)
        ledger.line(0)
    }

    sub report(uword value) {
        txt.print_uw(value)
        txt.spc()
        txt.print_uw(value * 3)
        txt.spc()
        txt.print_uw(value * 5)
        txt.nl()
    }
}

stock {
    sub list() {
        ubyte i
        for i in 0 to 3
            ledger.line(i)
        txt.print("in place")
        txt.nl()
        main.note("handed on")
    }

    sub count() -> uword {
        uword n = main.total(4)
        main.report(n)
        main.again()
        return n
    }

    sub tally() {
        main.sum++
    }
}

ledger {
    ubyte[] prices = [3, 5, 7, 11]

    sub lookup(ubyte item) -> uword {
        if item > 3 {
            fail()
            return 0
        }
        return prices[item]
    }

    sub line(ubyte item) {
        txt.print_uw(lookup(item))
        txt.nl()
    }

    sub fail() {
        txt.print("no such item")
        txt.nl()
    }
}
