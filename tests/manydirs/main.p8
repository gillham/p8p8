; A program with more source directories than the 16 that p8c once kept.
%import manydirs_last

main {
    sub start() {
        cx16.r0L = manydirs_last.ANSWER
    }
}
