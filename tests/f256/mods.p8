; The modifier keys as f256.poll() follows them, and each key's raw code and modifiers
; with it: a, Shift+b, F1 (a key with the kernel's META flag and an ASCII code), Enter.
%import textio

main {
    sub start() {
        repeat 4 {
            ubyte c = txt.waitkey()
            txt.print_ub(c)
            txt.spc()
            txt.print_ub(f256.key_raw)
            txt.print(" shift ")
            txt.print_bool(f256.key_mods & f256.MOD_SHIFT != 0)
            txt.print(" other ")
            txt.print_ub(f256.key_mods & ~f256.MOD_SHIFT)
            txt.nl()
        }
        sys.wait(30)
        f256.poll_all()
        txt.print("down now ")
        txt.print_ub(f256.mod_keys)
        txt.nl()
    }
}
