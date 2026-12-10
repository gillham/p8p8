; -encoding is for the program's own modules: the library's stay in the target's
; encoding (diskio's ",s,?" is a command for the DOS and has to stay PETSCII).
%import textio
%import diskio

main {
    sub start() {
        txt.print("Hello abc")
        if diskio.f_open_w("name")
            diskio.f_close_w()
    }
}
