; The 68000 code generator: IR to assembly for vasm (Motorola syntax).
;
; A first, plain translation, one IR instruction at a time:
;- every virtual register is a cell of four bytes, the value at its low end
;   (a byte in the last of the four), so that a value read narrower than it
;   was written is its low part; a float register is a cell of twelve
;   bytes that holds what the FPU had (fmove.x), while a float variable is
;   four bytes (fmove.s), as upstream and its library have it;
; - a subroutine's cells are in a stack frame under a5 (link/unlk), so
;   they survive a call of the subroutine by itself; a subroutine with
;   assembly text in it has no frame (the text may return on its own) and
;   its cells are in a static area;
; - variables are where the IR has them: static, under their names; except
;   the plain variables and parameters that only their own subroutine
;   names, which are in its frame (a subroutine that calls itself needs
;   that).  The caller still writes an argument to the static parameter;
;   the subroutine takes it into its frame when it is entered;
; - d0, d1, a0 and a1 are scratch within one instruction.  d2-d7 hold values
;   from one instruction to the next (see "registers" below): the variables
;   of a subroutine that it uses most, and virtual registers that live within
;   one chunk.  A subroutine saves the ones it uses, so a call leaves them be;
; - a subroutine's value comes back in d0; the arguments of an ordinary
;   subroutine go into its parameter variables, those of an assembly routine
;   into the registers its declaration names (slots 10-17 d0-d7, 18-24 a0-a6).
;
; Names are global and written in full (vasm's -ldots), there are no scopes.

%import ir
%import buf
%import mem
%import out
%import strings
%import strtab
%import io_platform
%import target

gen68k {
    ^^ir.Program prog = 0
    ^^buf.Buf o = 0
    ^^buf.Buf nb = 0
    long errors = 0
    ^^ir.Sub cursub = 0

    ; the cells of the virtual registers
    ^^long cell_of = 0              ; per register: its offset in the frame or in the static area
    ^^long cell_stamp = 0           ; per register: the number of the subroutine it was placed for
    long cell_cap = 0
    long stamp = 0
    long frame_size = 0             ; of the subroutine being written
    bool framed = false
    long static_size = 0            ; the static area so far
    long label_seq = 0
    bool cpu68000 = false           ; no 68020 instructions: the Amiga 500
    bool uses_fpu = false           ; the program has floating point: the assembler is told that there is an FPU
    bool amiga = false              ; AmigaOS: library calls, a hunk file, the system's stack
    bool soft = false               ; floats without an FPU: a float in a data register is its 32 bits, the
                                    ; arithmetic is calls of the library's routines (m68k_softfloat.asm)
    ; the frame pointer: a5, but a6 on a Macintosh, where a5 is the system's (QuickDraw's
    ; variables and the program's jump table are found through it)
    ^^ubyte fp_name = "a5"
    ^^ubyte fp_ind = "(a5)"
    bool mac = false                ; a 68000 Macintosh: built as a TOS program is (src/macapp.p8)
    bool static_home = false        ; the subroutine being written has no frame: see find_reentered
    bool genesis = false            ; the Sega Genesis: a cartridge, the stack is where the ROM's first vector says
    bool near = false               ; its variables are in the last 32 KB of the address space, where the
                                    ; 68000 reaches them with an address of 16 bits: (name).w
    bool tos = false                ; the Atari ST: a GEMDOS program, the stack is the library's to set
    long memtop = $00100000

    sub error(str message, ^^ubyte detail) {
        errors++
        if errors > 20
            return
        out.puts("68000 code generator: ")
        out.puts(message)
        if detail != 0 {
            out.puts(": ")
            out.puts(detail)
        }
        if cursub != 0 {
            out.puts(" (in ")
            out.puts(cursub.name)
            out.puts(")")
        }
        out.nl()
    }

    ; ---- text ----

    sub put(^^ubyte text) {
        buf.add_str(o, text)
    }

    sub putc(ubyte c) {
        buf.add_byte(o, c)
    }

    sub putn(long value) {
        buf.add_long(o, value)
    }

    sub nl() {
        buf.add_byte(o, '\n')
        line_done()
    }

    sub raw(str text) {
        buf.add_str(o, text)
        buf.add_byte(o, '\n')
        line_done()
    }

    ; A value that was just put in its cell or register is not fetched again:
    ;     move.w  d0,-6(a5)
    ;     move.w  -6(a5),d0        <-- left out
    long prev_line = -1             ; where the line before this one starts in the output, or -1
    long this_line = 0

    ; "Clean" registers: a data register that holds a byte variable of the subroutine
    ; has zeros in its upper 24 bits from the subroutine's start to its end, so that
    ; it is its own value made wider (share_wide).  That holds as long as every
    ; instruction that writes the register writes a byte.  Every line that is written
    ; is looked at: one that writes more to such a register is counted, and
    ; subroutine() then writes the subroutine again without the assumption.
    uword clean_mask = 0            ; of the subroutine being written: bit n for dn
    bool clean_on = true
    long clean_broken = 0

    sub clean_check(^^ubyte line, long length) {
        ; the destination: what follows the last comma, or the only operand
        if length < 8 or line[0] != ' ' or line[4] == ' '
            return
        long e = length
        if line[e - 1] == '\n'
            e--
        if e < 3 or line[e - 2] != 'd' or line[e - 1] < '2' or line[e - 1] > '7'
            return
        if line[e - 3] != ',' and line[e - 3] != ' '
            return
        uword bit = mask_bit(line[e - 1] - '0')
        if (clean_mask | wide8 | wide16) & bit == 0
            return
        bool word_too = wide16 & bit != 0 and (clean_mask | wide8) & bit == 0
        ; the mnemonic
        long m = 4
        long me = m
        while me < e and line[me] != ' '
            me++
        if me - m >= 2 and line[me - 2] == '.' and line[me - 1] == 'b'
            return                      ; a byte is written: the rest stays
        if word_too and me - m >= 2 and line[me - 2] == '.' and line[me - 1] == 'w'
            return                      ; (a word, where the value is a word)
        if buf.bytes_equal(line + m, "cmp", 3) or buf.bytes_equal(line + m, "tst", 3) or buf.bytes_equal(line + m, "btst", 4)
            return                      ; nothing is written
        if buf.bytes_equal(line + m, "movem", 5)
            return                      ; (the registers come back when the subroutine is left)
        if buf.bytes_equal(line + m, "moveq", 5) {
            ; a number from 0 to 127 has zeros above
            long q = me
            while q < e and line[q] == ' '
                q++
            if line[q] == '#' and line[q + 1] >= '0' and line[q + 1] <= '9' {
                long value = 0
                q++
                while line[q] >= '0' and line[q] <= '9' {
                    value = value * 10 + (line[q] - '0')
                    q++
                }
                if line[q] == ',' and value < 128
                    return
            }
        }
        if line[m] == 's' and line[e - 3] == ' ' and me - m <= 3 and not buf.bytes_equal(line + m, "sub", 3)
            return                      ; seq, sne and the others set a byte
        clean_broken++
    }

    sub line_done() {
        long cur = this_line
        long clen = o.len - cur
        if clean_mask | wide8 | wide16 != 0
            clean_check(o.data + cur, clen)
        if prev_line >= 0 {
            long plen = cur - prev_line
            ^^ubyte pl = o.data + prev_line
            ^^ubyte cl = o.data + cur
            if plen == clen and clen > 19 and buf.bytes_equal(pl, "    move.", 9) and buf.bytes_equal(pl, cl, 12)
                    and buf.bytes_equal(pl + 12, "d0,", 3) and buf.bytes_equal(cl + clen - 4, ",d0", 3)
                    and buf.bytes_equal(pl + 15, cl + 12, clen - 16) {
                ; only a cell or a data register: reading a device again is not the same
                ^^ubyte place = cl + 12
                long alen = clen - 16
                if (alen == 2 and place[0] == 'd') or buf.bytes_equal(place, "p8_regfile", 10) or buf.bytes_equal(place, "(p8_regfile", 11)
                        or (alen > 4 and buf.bytes_equal(place + alen - 4, fp_ind, 4)) {
                    o.len = cur
                    return
                }
            }
            ; a move has set the flags that a test of the same place would set:
            ;     move.b  (a0,d3.w),d2
            ;     tst.b  d2                <-- left out
            if clen > 12 and buf.bytes_equal(cl, "    tst.", 8) and buf.bytes_equal(pl, "    move.", 9) and pl[9] == cl[8] {
                long tlen = clen - 12           ; the operand of tst, without the line end
                if plen > tlen + 2 and pl[plen - tlen - 2] == ',' and buf.bytes_equal(pl + plen - tlen - 1, cl + 11, tlen)
                        and ((cl[11] == 'd' and tlen == 2) or (tlen > 4 and buf.bytes_equal(cl + 11 + tlen - 4, fp_ind, 4))) {
                    o.len = cur
                    return
                }
            }
        }
        prev_line = cur
        this_line = o.len
    }

    sub line_reset() {
        prev_line = -1
        this_line = o.len
    }

    sub comma() {
        buf.add_byte(o, ',')
    }

    sub puthex(long value) {
        buf.add_byte(o, '$')
        ubyte shift = 28
        repeat 8 {
            buf.add_byte(o, buf.hex_digit(((value >> shift) & 15) as ubyte))
            if shift >= 4
                shift -= 4
        }
    }

    ; "    mnemonic.s  " with the size letter of an IR type (none for T_NONE)
    sub op(str mnemonic, ubyte t) {
        put("    ")
        put(mnemonic)
        when t {
            ir.T_BYTE -> put(".b")
            ir.T_WORD -> put(".w")
            ir.T_LONG, ir.T_POINTER -> put(".l")
            ir.T_FLOAT -> put(".d")
        }
        put("  ")
    }

    ; a whole instruction without operands of its own
    sub ins(str text) {
        put("    ")
        raw(text)
    }

    sub label(^^ubyte name) {
        put(name)
        raw(":")
    }

    sub new_label() -> long {
        label_seq++
        return label_seq
    }

    sub put_gen(long n) {
        put("p8g_")
        putn(n)
    }

    sub gen_label(long n) {
        put_gen(n)
        raw(":")
    }

    sub type_size(ubyte t) -> ubyte {
        when t {
            ir.T_BYTE -> return 1
            ir.T_WORD -> return 2
            ir.T_FLOAT -> return 8
            else -> return 4
        }
    }

    ; ---- cells ----

    sub grow_cells() {
        long needed = ir.regcount as long + 1
        if needed > cell_cap {
            cell_of = mem.grow(cell_of, cell_cap * 4, needed * 4)
            cell_stamp = mem.grow(cell_stamp, cell_cap * 4, needed * 4)
            reg_of = mem.grow(reg_of, cell_cap, needed)
            use_home = mem.grow(use_home, cell_cap * 4, needed * 4)
            use_first = mem.grow(use_first, cell_cap * 4, needed * 4)
            use_last = mem.grow(use_last, cell_cap * 4, needed * 4)
            use_stamp = mem.grow(use_stamp, cell_cap * 4, needed * 4)
            const_of = mem.grow(const_of, cell_cap * sizeof(pointer), needed * sizeof(pointer))
            root_var = mem.grow(root_var, cell_cap * sizeof(pointer), needed * sizeof(pointer))
            sum_base = mem.grow(sum_base, cell_cap * 2, needed * 2)
            sum_index = mem.grow(sum_index, cell_cap * 2, needed * 2)
            def_instr = mem.grow(def_instr, cell_cap * sizeof(pointer), needed * sizeof(pointer))
            born = mem.grow(born, cell_cap, needed)
            clean_to = mem.grow(clean_to, cell_cap * 4, needed * 4)
            cell_cap = needed
        }
    }

    sub place(uword r) {
        if r == 0 or r >= cell_cap or cell_stamp[r] == stamp or reg_of[r] != 0
            return
        cell_stamp[r] = stamp
        long size = 4
        if ir.reg_type(r) == ir.T_FLOAT
            size = 12
        if framed and not static_home {
            frame_size += size
            cell_of[r] = frame_size         ; below a5
        }
        else {
            cell_of[r] = static_size
            static_size += size
        }
    }

    sub place_chunks(^^ir.Chunk c) {
        while c != 0 {
            ^^ir.Instr i = c.first
            while i != 0 {
                place(i.r1)
                place(i.r2)
                place(i.r3)
                ^^ir.Arg a = i.args
                while a != 0 {
                    place(a.reg)
                    a = a.next
                }
                a = i.results
                while a != 0 {
                    place(a.reg)
                    a = a.next
                }
                i = i.next
            }
            c = c.next
        }
    }

    sub has_assembly(^^ir.Chunk c) -> bool {
        while c != 0 {
            if c.kind == ir.C_ASM
                return true
            c = c.next
        }
        return false
    }

    ; the cell of a register as an operand of the size of type t, extra bytes on
    sub rgo(uword r, ubyte t, long extra) {
        long size = type_size(t)
        long adjust = 0
        if size < 4
            adjust = 4 - size
        if r < cell_cap and reg_of[r] == IS_CONSTANT {
            ; it is a number or an address: written where it is used
            ^^ir.Instr ci = const_of[r]
            if ci.sym != 0 {
                putc('#')
                put(ci.sym)
                if ci.offset > 0 {
                    putc('+')
                    putn(ci.offset)
                }
                else if ci.offset < 0
                    putn(ci.offset)
            }
            else
                imm(ci.value, t)
            return
        }
        if r < cell_cap and reg_of[r] == IS_MEM {
            ; it is the variable that it was loaded from, named where it is used (fold_load)
            bool was_indexed = indexed
            indexed = false
            memo(const_of[r], extra)
            indexed = was_indexed
            return
        }
        if r < cell_cap and reg_of[r] != 0 {
            if extra != 0
                error("a part of a value in a CPU register", 0)
            if reg_of[r] >= 10 {
                putc('a')
                putn(reg_of[r] - 8)
            }
            else {
                putc('d')
                putn(reg_of[r])
            }
            return
        }
        if r >= cell_cap or cell_stamp[r] != stamp {
            error("a register without a cell", 0)
            return
        }
        if framed and not static_home {
            putn(adjust + extra - cell_of[r])
            put(fp_ind)
        }
        else if near {
            put("(p8_regfile+")
            putn(cell_of[r] + adjust + extra)
            put(").w")
        }
        else {
            put("p8_regfile+")
            putn(cell_of[r] + adjust + extra)
        }
    }

    sub rg(uword r, ubyte t) {
        rgo(r, t, 0)
    }

    ; the whole cell (to clear what is above a narrow value)
    sub rg_whole(uword r) {
        rgo(r, ir.T_LONG, 0)
    }

    ; ---- memory operands ----

    bool indexed = false

    ; the plain memory operand of an instruction: a name and an offset, or an address
    sub memo(^^ir.Instr i, long extra) {
        if indexed {
            if extra != 0 {
                putn(extra)
            }
            put(index_operand)
            return
        }
        if i.sym != 0 {
            ^^ir.Var fv = var_of(i.sym)
            if fv != 0 and fv.stacklocal and framed and fv.owner == cursub and fv.hwreg != STATIC_HOME {
                if fv.hwreg >= 10 {
                    putc('a')
                    putn(fv.hwreg - 8)
                    return
                }
                if fv.hwreg != 0 {
                    putc('d')
                    putn(fv.hwreg)
                    return
                }
                putn(i.offset + extra - fv.zpaddr)
                put(fp_ind)
                return
            }
            ; (a variable of the program's in the RAM, not a label of its assembly)
            bool short = near and fv != 0 and (fv.kind == ir.V_VAR or fv.kind == ir.V_INSTANCE or fv.kind == ir.V_SLAB)
            if short
                putc('(')
            put(i.sym)
            long total = i.offset + extra
            if total > 0 {
                putc('+')
                putn(total)
            }
            else if total < 0
                putn(total)
            if short
                put(").w")
        }
        else
            puthex(i.offset + extra)
    }

    sub memop(^^ir.Instr i) {
        memo(i, 0)
    }

    ; Is the instruction's memory operand a variable of the program, in RAM?  Not an
    ; address that is a number, and not a variable that is laid over one: either may be
    ; a chip's register.
    sub own_ram(^^ir.Instr i) -> bool {
        if i.sym == 0
            return false
        ^^ir.Var ov = var_of(i.sym)
        return ov != 0 and ov.kind != ir.V_MEMVAR and ov.kind != ir.V_CONST
    }

    ; "clr" or "move #0," for a zero that goes to memory.  The 68000's clr reads the
    ; operand before it writes it, and a chip's register may not take a read lightly:
    ; the Genesis' picture chip stops the machine when its data port is read while it is
    ; set up for writing.  So clr is for the program's own variables only; through a
    ; pointer and at an address it is a move, which is as fast (and two bytes longer).
    sub zero_op(^^ir.Instr i, ubyte t, bool named) {
        if named and own_ram(i) {
            op("clr", t)
            return
        }
        op("move", t)
        imm(0, t)
        comma()
    }

    ; for loadx, storex, storezx: the address in a0 and the scaled index in d1
    str index_operand = "(a0,d1.l)    "

    ; the arrays whose addresses are in address registers all through the subroutine
    ; that is being written (see allocate)
    pointer[3] hoist_var
    ubyte[3] hoist_reg
    ubyte hoist_count = 0

    sub index_setup(^^ir.Instr i) {
        indexed = false
        ubyte base = 0
        if hoist_count != 0 and framed and i.sym != 0 and i.offset == 0 {
            ^^ir.Var hv = var_of(i.sym)
            ubyte hk
            for hk in 0 to hoist_count - 1 {
                if hoist_var[hk] == hv
                    base = hoist_reg[hk] - 8
            }
        }
        if base == 0 {
            put("    lea  ")
            memop(i)
            raw(",a0")
        }
        ubyte it = ir.reg_type(i.r2)
        void strings.copy("(a0,d1.l)", index_operand)
        index_operand[2] = '0' + base
        if in_reg(i.r2) and it != ir.T_BYTE and (i.scale <= 1 or (not cpu68000 and (i.scale == 2 or i.scale == 4 or i.scale == 8))) {
            ; the index is in a data register already (a word reaches every element: an
            ; array has no more than 32768); a 68020 scales it too
            index_operand[4] = 'd'
            index_operand[5] = '0' + reg_of[i.r2]
            index_operand[6] = '.'
            index_operand[7] = 'w'
            if it != ir.T_WORD
                index_operand[7] = 'l'
            index_operand[8] = ')'
            index_operand[9] = 0
            if i.scale > 1 {
                index_operand[8] = '*'
                index_operand[9] = '0' + i.scale
                index_operand[10] = ')'
                index_operand[11] = 0
            }
            indexed = true
            return
        }
        if in_reg(i.r2) and it == ir.T_WORD and i.scale == 2 and cpu68000 and framed and emit_index >= 0
                and use_home[i.r2] == emit_chunk and use_last[i.r2] == emit_index and i.r2 != i.r1 {
            ; a word index in a register of its own that is not used after this: doubled
            ; where it is (an array is no longer than 32768 bytes, so a word holds it)
            put("    add.w  d")
            putn(reg_of[i.r2])
            put(",d")
            putn(reg_of[i.r2])
            nl()
            index_operand[4] = 'd'
            index_operand[5] = '0' + reg_of[i.r2]
            index_operand[6] = '.'
            index_operand[7] = 'w'
            index_operand[8] = ')'
            index_operand[9] = 0
            indexed = true
            return
        }
        if it == ir.T_LONG or it == ir.T_POINTER {
            op("move", ir.T_LONG)
            rg(i.r2, ir.T_LONG)
            raw(",d1")
        }
        else {
            ins("moveq  #0,d1")
            op("move", it)
            rg(i.r2, it)
            raw(",d1")
        }
        when i.scale {
            0, 1 -> {
            }
            2 -> ins("add.l  d1,d1")
            4 -> ins("lsl.l  #2,d1")
            8 -> ins("lsl.l  #3,d1")
            else -> {
                put("    mulu.w  #")
                putn(i.scale)
                raw(",d1")
            }
        }
        indexed = true
    }

    ; ---- pieces of instructions ----

    sub imm(quad value, ubyte t) {
        putc('#')
        when t {
            ir.T_BYTE -> putn((value & 255) as long)
            ir.T_WORD -> putn((value & $ffff) as long)
            else -> putn(value as long)
        }
    }

    ; register r into a data register, the bits above the value zero
    sub load_zx(uword r, ubyte t, str dreg) {
        if t == ir.T_BYTE or t == ir.T_WORD {
            put("    moveq  #0,")
            raw(dreg)
        }
        op("move", t)
        rg(r, t)
        comma()
        raw(dreg)
    }

    ; register r into a data register, as a signed long
    sub load_sx(uword r, ubyte t, str dreg) {
        op("move", t)
        rg(r, t)
        comma()
        raw(dreg)
        if t == ir.T_BYTE {
            put("    ext.w  ")
            raw(dreg)
        }
        if t == ir.T_BYTE or t == ir.T_WORD {
            put("    ext.l  ")
            raw(dreg)
        }
    }

    sub load_ext(uword r, ubyte t, str dreg, bool signed) {
        if signed
            load_sx(r, t, dreg)
        else
            load_zx(r, t, dreg)
    }

    sub mem_ext(^^ir.Instr i, ubyte t, str dreg, bool signed) {
        if not signed and (t == ir.T_BYTE or t == ir.T_WORD) {
            put("    moveq  #0,")
            raw(dreg)
        }
        op("move", t)
        memop(i)
        comma()
        raw(dreg)
        if signed {
            if t == ir.T_BYTE {
                put("    ext.w  ")
                raw(dreg)
            }
            if t == ir.T_BYTE or t == ir.T_WORD {
                put("    ext.l  ")
                raw(dreg)
            }
        }
    }

    sub imm_long(quad value, ubyte t, str dreg, bool signed) {
        long v = value as long
        when t {
            ir.T_BYTE -> {
                v &= 255
                if signed and v > 127
                    v -= 256
            }
            ir.T_WORD -> {
                v &= $ffff
                if signed and v > 32767
                    v -= 65536
            }
        }
        put("    move.l  #")
        putn(v)
        comma()
        raw(dreg)
    }

    sub store_d0(uword r, ubyte t) {
        op("move", t)
        put("d0,")
        rg(r, t)
        nl()
    }

    ; r1 = r1 <operation> second operand, for add, sub, and, or (xor wants a data register)
    ; kind 0: #value, 1: register r2, 2: memory, the result in memory (operation with r1)
    ; in a data register
    sub in_reg(uword r) -> bool {
        return r < cell_cap and reg_of[r] != 0 and reg_of[r] < 10
    }

    ; in an address register (a virtual register that shares a pointer variable's)
    sub in_areg(uword r) -> bool {
        return r < cell_cap and reg_of[r] >= 10 and reg_of[r] <= 12
    }

    sub is_sum(uword r) -> bool {
        return r < cell_cap and reg_of[r] == IS_SUM
    }

    ; the CPU register of the variable that is the instruction's memory operand, or 0
    sub mem_hwreg(^^ir.Instr i) -> ubyte {
        if i.sym == 0 or not framed or cursub == 0
            return 0
        ^^ir.Var v = var_of(i.sym)
        if v != 0 and v.stacklocal and v.owner == cursub and v.hwreg != STATIC_HOME
            return v.hwreg
        return 0
    }

    ; "offset(aN)" for the address in register r: through its own address register, or a0
    sub through(uword r, long offset) {
        if is_sum(r) {
            ; base + index, in one addressing mode (base_a0 has set them up)
            uword br = sum_base[r]
            uword xr = sum_index[r]
            putn(offset)
            if in_areg(br) {
                put("(a")
                putn(reg_of[br] - 8)
            }
            else
                put("(a0")
            if in_reg(xr) {
                put(",d")
                putn(reg_of[xr])
            }
            else
                put(",d1")
            put(".l)")
            return
        }
        if in_areg(r) {
            putn(offset)
            put("(a")
            putn(reg_of[r] - 8)
            putc(')')
            return
        }
        putn(offset)
        put("(a0)")
    }

    sub base_a0(uword r) {
        if is_sum(r) {
            if not in_areg(sum_base[r]) {
                put("    movea.l  ")
                rg(sum_base[r], ir.T_LONG)
                raw(",a0")
            }
            if not in_reg(sum_index[r]) {
                put("    move.l  ")
                rg(sum_index[r], ir.T_LONG)
                raw(",d1")
            }
            return
        }
        if in_areg(r)
            return
        put("    movea.l  ")
        rg(r, ir.T_LONG)
        raw(",a0")
    }

    ; is the instruction's memory operand a variable that lives in a data register
    sub mem_in_reg(^^ir.Instr i) -> bool {
        if i.sym == 0 or not framed or cursub == 0
            return false
        ^^ir.Var v = var_of(i.sym)
        return v != 0 and v.stacklocal and v.owner == cursub and v.hwreg != 0 and v.hwreg < 10
    }

    ; or one that lives in an address register (a pointer: a2, a3 or a4)
    sub mem_in_areg(^^ir.Instr i) -> bool {
        if i.sym == 0 or not framed or cursub == 0
            return false
        ^^ir.Var v = var_of(i.sym)
        return v != 0 and v.stacklocal and v.owner == cursub and v.hwreg >= 10 and v.hwreg != STATIC_HOME
    }

    sub simple(str mnemonic, ^^ir.Instr i, ubyte kind, bool needs_dreg) {
        ubyte t = i.type
        when kind {
            0 -> {
                op(mnemonic, t)
                imm(i.value, t)
                comma()
                rg(i.r1, t)
                nl()
            }
            1 -> {
                if in_reg(i.r2) or (in_reg(i.r1) and not needs_dreg) {
                    ; one of the two is in a data register: the operation in one step
                    op(mnemonic, t)
                    rg(i.r2, t)
                    comma()
                    rg(i.r1, t)
                    nl()
                    return
                }
                op("move", t)
                rg(i.r2, t)
                raw(",d0")
                op(mnemonic, t)
                put("d0,")
                rg(i.r1, t)
                nl()
            }
            2 -> {
                if mem_in_areg(i) {
                    ; (only add and sub get here: see static_use)
                    if mnemonic[0] == 'a'
                        op("adda", t)
                    else
                        op("suba", t)
                    rg(i.r1, t)
                    comma()
                    memop(i)
                    nl()
                    return
                }
                if in_reg(i.r1) or (mem_in_reg(i) and not needs_dreg) {
                    op(mnemonic, t)
                    rg(i.r1, t)
                    comma()
                    memop(i)
                    nl()
                    return
                }
                op("move", t)
                rg(i.r1, t)
                raw(",d0")
                op(mnemonic, t)
                put("d0,")
                memop(i)
                nl()
            }
            3 -> {
                ; #value into memory
                if mem_in_areg(i) {
                    if mnemonic[0] == 'a'
                        op("adda", t)
                    else
                        op("suba", t)
                    imm(i.value, t)
                    comma()
                    memop(i)
                    nl()
                    return
                }
                op(mnemonic, t)
                imm(i.value, t)
                comma()
                memop(i)
                nl()
            }
        }
    }

    ; multiplication, division and remainder: the first operand in d0, the second in d1,
    ; both as longs; the result in d0
    const ubyte A_MUL = 0
    const ubyte A_DIV = 1
    const ubyte A_MOD = 2

    sub arith_d0_d1(ubyte what, ubyte t, bool signed) {
        bool wide = t == ir.T_LONG or t == ir.T_POINTER
        if wide and cpu68000 {
            ; the 68000 multiplies and divides words only: the library's routines
            ; (d0 and d1 in; the product or the quotient in d0, the remainder in d1)
            when what {
                A_MUL -> ins("jsr  p8_umult32")
                else -> {
                    if signed
                        ins("jsr  p8_sdivmod32")
                    else
                        ins("jsr  p8_udivmod32")
                    if what == A_MOD
                        ins("move.l  d1,d0")
                }
            }
            return
        }
        when what {
            A_MUL -> {
                if wide
                    ins("mulu.l  d1,d0")
                else
                    ins("mulu.w  d1,d0")
            }
            A_DIV -> {
                if wide {
                    if signed
                        ins("divs.l  d1,d0")
                    else
                        ins("divu.l  d1,d0")
                }
                else if signed
                    ins("divs.w  d1,d0")
                else
                    ins("divu.w  d1,d0")
            }
            A_MOD -> {
                if wide {
                    ins("move.l  d2,-(sp)")
                    if signed
                        ins("divsl.l  d1,d2:d0")
                    else
                        ins("divul.l  d1,d2:d0")
                    ins("move.l  d2,d0")
                    ins("move.l  (sp)+,d2")
                }
                else {
                    if signed
                        ins("divs.w  d1,d0")
                    else
                        ins("divu.w  d1,d0")
                    ins("swap  d0")
                }
            }
        }
    }

    ; kind as for simple(): 0 r1 with #value, 1 r1 with r2, 2 memory with r1 (into memory)
    ; the exponent of a power of two (from 2 on) that fits the type, or -1
    sub power_of_two(quad value, ubyte t) -> byte {
        long v = value as long
        when t {
            ir.T_BYTE -> v &= 255
            ir.T_WORD -> v &= $ffff
        }
        byte k
        long bit = 2
        for k in 1 to 30 {
            if v == bit
                return k
            bit <<= 1
        }
        return -1
    }

    ; r1 times, divided by, or modulo a constant power of two: shifts and masks
    ; (not a signed division, which rounds towards zero)
    sub arith_power(ubyte what, ^^ir.Instr i, bool signed) -> bool {
        ubyte t = i.type
        byte k = power_of_two(i.value, t)
        if k < 0 or (signed and what != A_MUL)
            return false
        when what {
            A_MUL -> shift_reg(S_LSL, i, k as long)
            A_DIV -> shift_reg(S_LSR, i, k as long)
            else -> {
                long mask = 1
                mask <<= k as ubyte
                mask--
                op("andi", t)
                putc('#')
                putn(mask)
                comma()
                rg(i.r1, t)
                nl()
            }
        }
        return true
    }

    ; Longs on a 68020, which multiplies and divides them with any operand: in
    ; the data register that holds the value when it is in one, else in d0.
    ; The remainder comes in d1.
    sub arith_long(ubyte what, ^^ir.Instr i, ubyte kind, bool signed) {
        bool in_place = kind != 2 and in_reg(i.r1)
        if not in_place {
            put("    move.l  ")
            if kind == 2
                memop(i)
            else
                rg(i.r1, ir.T_LONG)
            raw(",d0")
        }
        when what {
            A_MUL -> put("    mulu.l  ")
            A_DIV -> {
                if signed
                    put("    divs.l  ")
                else
                    put("    divu.l  ")
            }
            else -> {
                if signed
                    put("    divsl.l  ")
                else
                    put("    divul.l  ")
            }
        }
        when kind {
            0 -> {
                putc('#')
                putn(i.value as long)
            }
            1 -> rg(i.r2, ir.T_LONG)
            else -> rg(i.r1, ir.T_LONG)
        }
        comma()
        if what == A_MOD
            put("d1:")
        if in_place
            rg(i.r1, ir.T_LONG)
        else
            put("d0")
        nl()
        if what == A_MOD {
            put("    move.l  d1,")
            if in_place
                rg(i.r1, ir.T_LONG)
            else
                put("d0")
            nl()
        }
        if not in_place {
            put("    move.l  d0,")
            if kind == 2
                memop(i)
            else
                rg(i.r1, ir.T_LONG)
            nl()
        }
    }

    sub arith(ubyte what, ^^ir.Instr i, ubyte kind, bool signed) {
        ubyte t = i.type
        if kind == 0 and arith_power(what, i, signed)
            return
        if (t == ir.T_LONG or t == ir.T_POINTER) and not cpu68000 {
            arith_long(what, i, kind, signed)
            return
        }
        when kind {
            0 -> {
                load_ext(i.r1, t, "d0", signed)
                imm_long(i.value, t, "d1", signed)
            }
            1 -> {
                load_ext(i.r1, t, "d0", signed)
                load_ext(i.r2, t, "d1", signed)
            }
            2 -> {
                mem_ext(i, t, "d0", signed)
                load_ext(i.r1, t, "d1", signed)
            }
        }
        arith_d0_d1(what, t, signed)
        if kind == 2 {
            op("move", t)
            put("d0,")
            memop(i)
            nl()
        }
        else
            store_d0(i.r1, t)
    }

    const ubyte S_LSL = 0
    const ubyte S_LSR = 1
    const ubyte S_ASR = 2
    const ubyte S_ROL = 3
    const ubyte S_ROR = 4
    const ubyte S_ROXL = 5
    const ubyte S_ROXR = 6
    str[] shift_names = ["lsl", "lsr", "asr", "rol", "ror", "roxl", "roxr"]

    ; d0 shifted by a constant count
    sub shift_d0_const(ubyte kind, ubyte t, long count) {
        if count == 0
            return
        if count > 8 {
            put("    moveq  #")
            putn(count & 63)
            raw(",d1")
            op(shift_names[kind], t)
            raw("d1,d0")
            return
        }
        op(shift_names[kind], t)
        putc('#')
        putn(count)
        raw(",d0")
    }

    ; a register shifted or rotated: count -1 takes it from register r2
    sub shift_reg(ubyte kind, ^^ir.Instr i, long count) {
        ubyte t = i.type
        if in_reg(i.r1) {
            ; in its data register, where it is
            if count == 0
                return
            if count < 0 or count > 8 {
                if count < 0 {
                    ins("moveq  #0,d1")
                    op("move", ir.T_BYTE)
                    rg(i.r2, ir.T_BYTE)
                    raw(",d1")
                }
                else {
                    put("    moveq  #")
                    putn(count & 63)
                    raw(",d1")
                }
                op(shift_names[kind], t)
                put("d1,")
            }
            else {
                op(shift_names[kind], t)
                putc('#')
                putn(count)
                comma()
            }
            rg(i.r1, t)
            nl()
            return
        }
        op("move", t)
        rg(i.r1, t)
        raw(",d0")
        if count < 0 {
            ins("moveq  #0,d1")
            op("move", ir.T_BYTE)
            rg(i.r2, ir.T_BYTE)
            raw(",d1")
            op(shift_names[kind], t)
            raw("d1,d0")
        }
        else
            shift_d0_const(kind, t, count)
        store_d0(i.r1, t)
    }

    ; the same on a memory location; count -1 takes it from register r1
    sub shift_mem(ubyte kind, ^^ir.Instr i, long count) {
        ubyte t = i.type
        op("move", t)
        memop(i)
        raw(",d0")
        if count < 0 {
            ins("moveq  #0,d1")
            op("move", ir.T_BYTE)
            rg(i.r1, ir.T_BYTE)
            raw(",d1")
            op(shift_names[kind], t)
            raw("d1,d0")
        }
        else
            shift_d0_const(kind, t, count)
        op("move", t)
        put("d0,")
        memop(i)
        nl()
    }

    sub branch(str mnemonic, ^^ubyte target) {
        put("    ")
        put(mnemonic)
        put("  ")
        put(target)
        nl()
    }

    ; bgt, bge, blt, ble and their signed forms: r1 against #value or r2
    sub compare_branch(^^ir.Instr i, str mnemonic) {
        ubyte t = i.type
        if i.mode == ir.M_RIT {
            op("cmpi", t)
            imm(i.value, t)
            comma()
            rg(i.r1, t)
            nl()
        }
        else if in_reg(i.r1) {
            op("cmp", t)
            rg(i.r2, t)
            comma()
            rg(i.r1, t)
            nl()
        }
        else if in_reg(i.r2) and i.mode == ir.M_RRT {
            ; the first is in memory and the second in a data register: compared the
            ; other way round, and the branch turned with it
            op("cmp", t)
            rg(i.r1, t)
            comma()
            rg(i.r2, t)
            nl()
            when mnemonic[1] {
                'h' -> {
                    if mnemonic[2] == 'i'
                        branch("blo", i.sym)
                    else
                        branch("bls", i.sym)
                }
                'l' -> {
                    if mnemonic[2] == 'o'
                        branch("bhi", i.sym)
                    else if mnemonic[2] == 's'
                        branch("bhs", i.sym)
                    else if mnemonic[2] == 't'
                        branch("bgt", i.sym)
                    else
                        branch("bge", i.sym)
                }
                else -> {
                    if mnemonic[2] == 't'
                        branch("blt", i.sym)
                    else
                        branch("ble", i.sym)
                }
            }
            return
        }
        else {
            op("move", t)
            rg(i.r1, t)
            raw(",d0")
            op("cmp", t)
            rg(i.r2, t)
            raw(",d0")
        }
        branch(mnemonic, i.sym)
    }

    ; the name of the CPU register of a calling convention slot, or 0
    str[] slot_names = ["d0", "d1", "d2", "d3", "d4", "d5", "d6", "d7", "a0", "a1", "a2", "a3", "a4", "a5", "a6"]

    sub slot_name(ubyte slot) -> ^^ubyte {
        if slot >= 10 and slot <= 24
            return slot_names[slot - 10]
        return 0
    }

    ; a value into the CPU register of a slot: a register's cell (r != 0) or a number
    sub to_slot(ubyte slot, uword r, quad value, ubyte t) {
        ^^ubyte name = slot_name(slot)
        if name == 0 {
            error("this hardware register is not supported yet", 0)
            return
        }
        if slot == 23 and not mac
            error("a5 is the frame pointer and cannot take a value", 0)
        if slot == 23 and mac
            error("a5 is the system's on a Macintosh and cannot take a value", 0)
        if slot == 24 and mac
            error("a6 is the frame pointer and cannot take a value", 0)
        if r == 0 {
            put("    move.l  #")
            when t {
                ir.T_BYTE -> putn((value & 255) as long)
                ir.T_WORD -> putn((value & $ffff) as long)
                else -> putn(value as long)
            }
            comma()
            put(name)
            nl()
            return
        }
        if slot >= 18 {
            ; an address register: a narrow value goes through d0, without its sign
            if t == ir.T_BYTE or t == ir.T_WORD {
                load_zx(r, t, "d0")
                put("    movea.l  d0,")
                put(name)
                nl()
            }
            else {
                put("    movea.l  ")
                rg(r, ir.T_LONG)
                comma()
                put(name)
                nl()
            }
            return
        }
        if t == ir.T_BYTE or t == ir.T_WORD {
            put("    moveq  #0,")
            put(name)
            nl()
        }
        op("move", t)
        rg(r, t)
        comma()
        put(name)
        nl()
    }

    ; the CPU register of a slot into a register's cell
    sub from_slot(ubyte slot, uword r, ubyte t) {
        ^^ubyte name = slot_name(slot)
        if name == 0 {
            error("this hardware register is not supported yet", 0)
            return
        }
        if slot >= 18 and (t == ir.T_BYTE or t == ir.T_WORD) {
            put("    move.l  ")
            put(name)
            raw(",d0")
            store_d0(r, t)
            return
        }
        op("move", t)
        put(name)
        comma()
        rg(r, t)
        nl()
    }

    ; ---- subroutines ----

    sub find_sub(^^ubyte name) -> ^^ir.Sub {
        ^^ir.Block bl = prog.blocks
        while bl != 0 {
            ^^ir.Sub s = bl.subs
            while s != 0 {
                if strings.compare(s.name, name) == 0
                    return s
                s = s.next
            }
            bl = bl.next
        }
        return 0
    }

    ; is the name a label of the subroutine being written (a jump elsewhere leaves its frame)
    sub own_label(^^ubyte name) -> bool {
        if cursub == 0
            return true
        ^^ir.Chunk c = cursub.chunks
        while c != 0 {
            if c.label != 0 and strings.compare(c.label, name) == 0
                return true
            c = c.next
        }
        return false
    }

    sub leave() {
        if framed and not linked {
            ; nothing in a frame: the saved registers are on top of the stack
            if save_mask != 0 {
                put("    movem.l  (sp)+,")
                put_mask(save_mask)
                nl()
            }
            return
        }
        if framed {
            if save_mask != 0 {
                put("    movem.l  -")
                putn(frame_size + 4 * mask_count(save_mask))
                put(fp_ind)
                put(",")
                put_mask(save_mask)
                nl()
            }
            put("    unlk  ")
            raw(fp_name)
        }
    }

    bool linked = false             ; the subroutine being written has set up a5 (link)

    ; does the code move the stack pointer itself (then registers are restored by way of a5)
    sub moves_stack(^^ir.Chunk c) -> bool {
        while c != 0 {
            ^^ir.Instr i = c.first
            while i != 0 {
                if i.op == ir.OP_PUSH or i.op == ir.OP_POP or i.op == ir.OP_PUSHST or i.op == ir.OP_POPST
                    return true
                i = i.next
            }
            c = c.next
        }
        return false
    }

    ; The Amiga's libraries by the numbers upstream gives them (an extsub's bank): the
    ; base of each is in a variable of the sys block, that of exec at address 4.
    str[] library_names = ["", "Sys", "DOS", "Gfx", "Intuition", "GadTools", "Layers", "Asl", "ConsoleDevice", "Utility",
                           "Expansion", "Icon", "Workbench", "Diskfont", "IFFParse", "Input", "Keymap", "Locale", "Timer",
                           "LowLevel", "Math", "MathIeeeSingBas", "MathIeeeSingTrans", "MathIeeeDoubBas", "MathIeeeDoubTrans",
                           "MathTrans", "NV", "RealTime", "Translator", "RexxSys", "Cx", "DataTypes", "Disk", "AmigaGuide",
                           "ARexx", "BattClock", "BattMem"]
    ; (and those that are not the system's own, from 100 on)
    str[] other_library_names = ["AsyncIO", "AHI", "Socket", "UserGroup", "AmiSSLMaster", "AmiSSL", "AmiSSLExt"]

    ; a6 = the base of the library that the call target "#number,offset,name" names
    sub library_base(^^ubyte target) {
        long number = 0
        long k = 0
        if target[0] == '#'
            k = 1
        if target[k] == '$' {
            ; (the IR writes a number above nine in hexadecimal)
            buf.clear(nb)
            while target[k] != 0 and target[k] != ',' {
                buf.add_byte(nb, target[k])
                k++
            }
            buf.add_byte(nb, 0)
            number = hex_number(nb.data)
        }
        else {
            while target[k] >= '0' and target[k] <= '9' {
                number = number * 10 + (target[k] - '0')
                k++
            }
        }
        if number >= 100 and number < 100 + len(other_library_names) {
            put("    movea.l  sys.")
            put(other_library_names[(number - 100) as ubyte])
            raw("Base,a6")
            return
        }
        if number == 1 {
            ins("movea.l  4.w,a6")
            return
        }
        if number < 1 or number >= len(library_names) {
            error("a library that is not known", target)
            return
        }
        put("    movea.l  sys.")
        put(library_names[number as ubyte])
        raw("Base,a6")
    }

    ; The first two parameters of a subroutine that are not floats and live in
    ; its frame or in a register (that is: nothing but the subroutine itself
    ; names them) arrive in d0 and d1; every other one in its static variable,
    ; where the caller writes it.  1 for d0, 2 for d1, 0 for the variable.
    sub parameter_register(^^ir.Sub s, ^^ir.Var v) -> ubyte {
        if s == 0 or s.is_asm or v == 0 or io_platform.env("P8P8_NOREGS") != 0
            return 0
        ubyte n = 0
        ^^ir.Param p = s.params
        while p != 0 {
            ^^ir.Var pv = var_of(p.name)
            if pv != 0 and pv.stacklocal and pv.owner == s and not is_float(pv.typestr) {
                n++
                if pv == v
                    return n
                if n == 2
                    return 0
            }
            else if pv == v
                return 0
            p = p.next
        }
        return 0
    }

    ^^buf.Buf argname = 0

    ; the same seen from a call: the subroutine's name and the argument's
    sub argument_register(^^ubyte callee, ^^ubyte name) -> ubyte {
        ^^ir.Sub s = sub_of(callee, buf.cstr_len(callee))
        if s == 0 or s.is_asm
            return 0
        if argname == 0
            argname = buf.new(128)
        buf.clear(argname)
        buf.add_str(argname, callee)
        buf.add_byte(argname, '.')
        buf.add_str(argname, name)
        buf.add_byte(argname, 0)
        return parameter_register(s, var_of(argname.data))
    }

    sub call_instr(^^ir.Instr i) {
        bool library_call = i.op == ir.OP_CALLFAR
        if i.op == ir.OP_CALLFARVB {
            error("a library call with the library in a variable is not supported", i.sym)
            return
        }
        if library_call {
            if not amiga {
                error("a banked call on a machine without libraries", i.sym)
                return
            }
            library_base(i.sym)
        }
        ; the parameter variables first, then the CPU registers (nothing else touches those)
        ^^ir.Arg a = i.args
        while a != 0 {
            if a.slot == 255 {
                if a.name == 0
                    error("an argument without a place", i.sym)
                else if a.type == ir.T_FLOAT {
                    if a.reg == 0
                        error("a floating point number as an argument is not supported yet", i.sym)
                    else if soft {
                        put("    move.l  ")
                        frg(a.reg)
                        comma()
                        put(i.sym)
                        putc('.')
                        put(a.name)
                        nl()
                    }
                    else {
                        fload(a.reg)
                        put("    fmove.s  fp0,")
                        put(i.sym)
                        putc('.')
                        put(a.name)
                        nl()
                    }
                }
                else if argument_register(i.sym, a.name) == 0 {
                    op("move", a.type)
                    if a.reg != 0
                        rg(a.reg, a.type)
                    else
                        imm(a.value, a.type)
                    comma()
                    if near
                        putc('(')
                    put(i.sym)
                    putc('.')
                    put(a.name)
                    if near
                        put(").w")
                    nl()
                }
            }
            else if a.slot >= ir.SLOT_FLAGS
                error("a status flag as an argument is not supported yet", i.sym)
            a = a.next
        }
        ; the arguments that travel in d0 and d1 (see argument_register), after everything
        ; that may use those two on the way
        a = i.args
        while a != 0 {
            if a.slot == 255 and a.name != 0 and a.type != ir.T_FLOAT {
                ubyte ar = argument_register(i.sym, a.name)
                if ar != 0 {
                    op("move", a.type)
                    if a.reg != 0
                        rg(a.reg, a.type)
                    else
                        imm(a.value, a.type)
                    put(",d")
                    putn(ar - 1)
                    nl()
                }
            }
            a = a.next
        }
        ; (the address registers before the data registers: a byte or a word on its way
        ;  into an address register goes through d0, which may be an argument's own)
        a = i.args
        while a != 0 {
            if a.slot >= 18 and a.slot < 25
                to_slot(a.slot, a.reg, a.value, a.type)
            a = a.next
        }
        a = i.args
        while a != 0 {
            if a.slot >= 25 and a.slot <= 32 and soft {
                ; (without an FPU the float "registers" FP0 to FP7 are cells of memory)
                put("    move.l  ")
                frg(a.reg)
                comma()
                soft_fp(a.slot)
                nl()
            }
            else if a.slot >= 25 and a.slot <= 32 {
                put("    fmove.x  ")
                frg(a.reg)
                put(",fp")
                putn(a.slot - 25)
                nl()
            }
            else if a.slot < 18
                to_slot(a.slot, a.reg, a.value, a.type)
            a = a.next
        }
        ^^ir.Sub callee = 0
        if not library_call
            callee = find_sub(i.sym)
        if library_call {
            ; "#library,offset,name": through the library's jump table
            long k = 0
            while i.sym[k] != 0 and i.sym[k] != ','
                k++
            put("    jsr  ")
            if i.sym[k] == ',' {
                k++
                while i.sym[k] != 0 and i.sym[k] != ',' {
                    putc(i.sym[k])
                    k++
                }
            }
            raw("(a6)")
        }
        else if callee != 0 and callee.is_asm and callee.is_inline and callee.asmtext != 0 and not callee.asm_is_ir
            asm_text(callee.asmtext, callee.asmlen)
        else
            branch("jsr", i.sym)
        ^^ir.Arg r = i.results
        while r != 0 {
            if r.reg != 0 {
                if r.type == ir.T_FLOAT and soft {
                    put("    move.l  ")
                    if r.slot >= 25 and r.slot <= 32
                        soft_fp(r.slot)
                    else
                        put("d0")
                    comma()
                    frg(r.reg)
                    nl()
                }
                else if r.type == ir.T_FLOAT {
                    put("    fmove.x  fp")
                    if r.slot >= 25 and r.slot <= 32
                        putn(r.slot - 25)
                    else
                        putc('0')
                    comma()
                    frg(r.reg)
                    nl()
                }
                else if r.slot == 255
                    from_slot(10, r.reg, r.type)
                else if r.slot < ir.SLOT_FLAGS
                    from_slot(r.slot, r.reg, r.type)
                ; (a status flag: the instructions after the call make it a value)
            }
            r = r.next
        }
    }

    sub arg_n(^^ir.Instr i, ubyte n) -> ^^ir.Arg {
        ^^ir.Arg a = i.args
        while a != 0 and n != 0 {
            a = a.next
            n--
        }
        return a
    }

    sub hex_number(^^ubyte s) -> long {
        long v = 0
        long k = 0
        if s[0] == '$'
            k = 1
        while s[k] != 0 {
            ubyte c = s[k]
            if c >= '0' and c <= '9'
                v = v * 16 + (c - '0')
            else if c >= 'a' and c <= 'f'
                v = v * 16 + (c - 'a' + 10)
            else if c >= 'A' and c <= 'F'
                v = v * 16 + (c - 'A' + 10)
            k++
        }
        return v
    }

    ; an argument of a syscall into a data register, as a long
    sub arg_load(^^ir.Arg a, str dreg, bool signed) {
        if a == 0 {
            error("a syscall without the arguments it needs", 0)
            return
        }
        if a.reg != 0
            load_ext(a.reg, a.type, dreg, signed)
        else
            imm_long(a.value, a.type, dreg, signed)
    }

    ; the builtin functions that the IR leaves to the machine
    sub syscall(^^ir.Instr i) {
        long n = hex_number(i.sym)
        ^^ir.Arg a0 = arg_n(i, 0)
        ^^ir.Arg a1 = arg_n(i, 1)
        ^^ir.Arg a2 = arg_n(i, 2)
        ^^ir.Arg res = i.results
        long found
        long done
        when n {
            $100d -> {
                ; compare two strings: -1, 0 or 1
                arg_load(a0, "d0", false)
                arg_load(a1, "d1", false)
                ins("jsr  prog8_lib.strcmp")
            }
            $100e -> {
                ; is a character in a string
                found = new_label()
                done = new_label()
                long again = new_label()
                arg_load(a0, "d1", false)
                arg_load(a1, "d0", false)
                ins("movea.l  d0,a0")
                gen_label(again)
                ins("move.b  (a0)+,d0")
                put("    beq  ")
                put_gen(done)
                nl()
                ins("cmp.b  d1,d0")
                put("    bne  ")
                put_gen(again)
                nl()
                ins("moveq  #1,d0")
                gen_label(done)
            }
            $100f, $1010, $101b -> {
                ; is a value in an array: the value, the array, its length
                found = new_label()
                done = new_label()
                long next = new_label()
                arg_load(a1, "d0", false)
                ins("movea.l  d0,a0")
                arg_load(a2, "d1", false)
                arg_load(a0, "d0", false)
                put("    bra  ")
                put_gen(next)
                nl()
                long loop = new_label()
                gen_label(loop)
                when n {
                    $100f -> ins("cmp.b  (a0)+,d0")
                    $1010 -> ins("cmp.w  (a0)+,d0")
                    else -> ins("cmp.l  (a0)+,d0")
                }
                put("    beq  ")
                put_gen(found)
                nl()
                gen_label(next)
                put("    dbra  d1,")
                put_gen(loop)
                nl()
                ins("moveq  #0,d0")
                put("    bra  ")
                put_gen(done)
                nl()
                gen_label(found)
                ins("moveq  #1,d0")
                gen_label(done)
            }
            $1012, $1013, $1014, $1015, $1016 -> {
                ; clamp: the value, the least, the most
                bool signed = n == $1013 or n == $1015 or n == $1016
                long high = new_label()
                done = new_label()
                arg_load(a0, "d0", signed)
                arg_load(a1, "d1", signed)
                ins("cmp.l  d1,d0")
                if signed
                    put("    bge  ")
                else
                    put("    bhs  ")
                put_gen(high)
                nl()
                ins("move.l  d1,d0")
                put("    bra  ")
                put_gen(done)
                nl()
                gen_label(high)
                arg_load(a2, "d1", signed)
                ins("cmp.l  d1,d0")
                if signed
                    put("    ble  ")
                else
                    put("    bls  ")
                put_gen(done)
                nl()
                ins("move.l  d1,d0")
                gen_label(done)
            }
            else -> {
                error("syscall not supported yet", i.sym)
                return
            }
        }
        if res != 0 and res.reg != 0
            store_d0(res.reg, res.type)
    }

    ; ---- floating point ----
    ;
    ; Arithmetic is the FPU's (a 68881 or what the CPU has built in), in fp0.

    ; a float register's cell
    sub frg(uword r) {
        if r >= cell_cap or cell_stamp[r] != stamp {
            error("a register without a cell", 0)
            return
        }
        if framed and not static_home {
            putn(0 - cell_of[r])
            put(fp_ind)
        }
        else if near {
            put("(p8_regfile+")
            putn(cell_of[r])
            put(").w")
        }
        else {
            put("p8_regfile+")
            putn(cell_of[r])
        }
    }

    sub fload(uword r) {
        put("    fmove.x  ")
        frg(r)
        raw(",fp0")
    }

    sub fstore(uword r) {
        put("    fmove.x  fp0,")
        frg(r)
        nl()
    }

    ; "    mnemonic.s  #number,fp0"
    sub fimm(str mnemonic, float value) {
        put("    ")
        put(mnemonic)
        put(".s  #")
        ir.text = o
        ir.add_float(value)
        raw(",fp0")
    }

    ; "    mnemonic.s  memory,fp0"
    sub fmem(str mnemonic, ^^ir.Instr i) {
        put("    ")
        put(mnemonic)
        put(".s  ")
        memop(i)
        raw(",fp0")
    }

    sub fmem_store(^^ir.Instr i) {
        put("    fmove.s  fp0,")
        memop(i)
        nl()
    }

    ; "    mnemonic.x  cell,fp0"
    sub fcell(str mnemonic, uword r) {
        put("    ")
        put(mnemonic)
        put(".x  ")
        frg(r)
        raw(",fp0")
    }

    sub pointer_a0(uword r) {
        put("    movea.l  ")
        rg(r, ir.T_LONG)
        raw(",a0")
    }

    ; the FPU's name for add, sub, mul, div in their three forms; 0 for another instruction
    sub float_operation(ubyte opcode) -> ^^ubyte {
        when opcode {
            ir.OP_ADDR, ir.OP_ADD, ir.OP_ADDM -> return "fadd"
            ir.OP_SUBR, ir.OP_SUB, ir.OP_SUBM -> return "fsub"
            ir.OP_MULR, ir.OP_MUL, ir.OP_MULM, ir.OP_MULSR, ir.OP_MULS, ir.OP_MULSM -> return "fmul"
            ir.OP_DIVR, ir.OP_DIV, ir.OP_DIVM, ir.OP_DIVSR, ir.OP_DIVS, ir.OP_DIVSM -> return "fdiv"
        }
        return 0
    }

    ; ---- floating point without an FPU ----
    ; A float register's cell holds the float's 32 bits; d0 and d1 are the operands of
    ; the routines, which keep the other registers.

    ; the bits of a number as a 32-bit float, rounded to the nearest
    float scratch_float
    sub float_bits(float value) -> long {
        scratch_float = value
        uquad bits = peekq(&scratch_float) as uquad
        long sign = ((bits >> 63) & 1) as long
        long exponent = ((bits >> 52) & $7ff) as long
        long high = ((bits >> 29) & $7fffff) as long        ; the top 23 bits of the fraction
        long rest = (bits & $1fffffff) as long
        long result = 0
        if exponent == $7ff {
            result = $7f800000
            if high != 0 or rest != 0
                result = $7fc00000
        }
        else if exponent != 0 {
            high |= $800000
            if rest > $10000000 or (rest == $10000000 and (high & 1) != 0)
                high++
            exponent = exponent - 1023 + 127
            if high == $1000000 {
                high = $800000
                exponent++
            }
            if exponent >= 255
                result = $7f800000
            else if exponent > 0
                result = (exponent << 23) | (high & $7fffff)
        }
        if sign != 0
            result |= $80000000
        return result
    }

    ; the cell that stands for one of the FPU's registers (slots 25 to 32) where there is
    ; no FPU: a float that travels in FP0 is there.  A subroutine's one float result
    ; is in d0 as well.
    sub soft_fp(ubyte slot) {
        put("p8f_fp+")
        putn((slot - 25) * 4)
    }

    sub sload(uword r, str dreg) {
        put("    move.l  ")
        frg(r)
        comma()
        raw(dreg)
    }

    sub sstore(uword r) {
        put("    move.l  d0,")
        frg(r)
        nl()
    }

    sub simm(float value, str dreg) {
        put("    move.l  #")
        puthex(float_bits(value))
        comma()
        raw(dreg)
    }

    sub smem(^^ir.Instr i, str dreg) {
        put("    move.l  ")
        memop(i)
        comma()
        raw(dreg)
    }

    sub smem_store(^^ir.Instr i) {
        put("    move.l  d0,")
        memop(i)
        nl()
    }

    ; the routine for add, sub, mul, div in their three forms; 0 for another instruction
    sub soft_operation(ubyte opcode) -> ^^ubyte {
        when opcode {
            ir.OP_ADDR, ir.OP_ADD, ir.OP_ADDM -> return "jsr  p8f_add"
            ir.OP_SUBR, ir.OP_SUB, ir.OP_SUBM -> return "jsr  p8f_sub"
            ir.OP_MULR, ir.OP_MUL, ir.OP_MULM, ir.OP_MULSR, ir.OP_MULS, ir.OP_MULSM -> return "jsr  p8f_mul"
            ir.OP_DIVR, ir.OP_DIV, ir.OP_DIVM, ir.OP_DIVSR, ir.OP_DIVS, ir.OP_DIVSM -> return "jsr  p8f_div"
        }
        return 0
    }

    sub soft_instruction(^^ir.Instr i) {
        ^^ubyte routine = soft_operation(i.op)
        when i.op {
            ir.OP_LOAD -> {
                put("    move.l  #")
                puthex(float_bits(i.fvalue))
                comma()
                frg(i.r1)
                nl()
            }
            ; (the moves go from memory to memory: d0 and d1 may still hold the other
            ;  results of a call)
            ir.OP_LOADM -> {
                put("    move.l  ")
                memop(i)
                comma()
                frg(i.r1)
                nl()
            }
            ir.OP_LOADX -> {
                index_setup(i)
                put("    move.l  ")
                memop(i)
                comma()
                frg(i.r1)
                nl()
            }
            ir.OP_LOADI -> {
                pointer_a0(i.r2)
                put("    move.l  ")
                putn(i.offset)
                put("(a0),")
                frg(i.r1)
                nl()
            }
            ir.OP_LOADR -> {
                put("    move.l  ")
                frg(i.r2)
                comma()
                frg(i.r1)
                nl()
            }
            ir.OP_STOREM -> {
                put("    move.l  ")
                frg(i.r1)
                comma()
                memop(i)
                nl()
            }
            ir.OP_STOREX -> {
                index_setup(i)
                put("    move.l  ")
                frg(i.r1)
                comma()
                memop(i)
                nl()
            }
            ir.OP_STOREI -> {
                pointer_a0(i.r2)
                put("    move.l  ")
                frg(i.r1)
                comma()
                putn(i.offset)
                raw("(a0)")
            }
            ir.OP_STOREIM -> {
                simm(i.fvalue, "d0")
                smem_store(i)
            }
            ir.OP_ADDR, ir.OP_SUBR, ir.OP_MULR, ir.OP_MULSR, ir.OP_DIVR, ir.OP_DIVSR -> {
                sload(i.r1, "d0")
                sload(i.r2, "d1")
                ins(routine)
                sstore(i.r1)
            }
            ir.OP_ADD, ir.OP_SUB, ir.OP_MUL, ir.OP_MULS, ir.OP_DIV, ir.OP_DIVS -> {
                sload(i.r1, "d0")
                simm(i.fvalue, "d1")
                ins(routine)
                sstore(i.r1)
            }
            ir.OP_ADDM, ir.OP_SUBM, ir.OP_MULM, ir.OP_MULSM, ir.OP_DIVM, ir.OP_DIVSM -> {
                smem(i, "d0")
                sload(i.r1, "d1")
                ins(routine)
                smem_store(i)
            }
            ir.OP_NEG -> {
                sload(i.r1, "d0")
                ins("bchg  #31,d0")
                sstore(i.r1)
            }
            ir.OP_NEGM -> {
                smem(i, "d0")
                ins("bchg  #31,d0")
                smem_store(i)
            }
            ir.OP_INC, ir.OP_DEC -> {
                sload(i.r1, "d0")
                ins("move.l  #$3f800000,d1")
                if i.op == ir.OP_INC
                    ins("jsr  p8f_add")
                else
                    ins("jsr  p8f_sub")
                sstore(i.r1)
            }
            ir.OP_INCM, ir.OP_DECM -> {
                smem(i, "d0")
                ins("move.l  #$3f800000,d1")
                if i.op == ir.OP_INCM
                    ins("jsr  p8f_add")
                else
                    ins("jsr  p8f_sub")
                smem_store(i)
            }
            ir.OP_SQRT -> {
                sload(i.r2, "d0")
                ins("jsr  p8f_sqrt")
                sstore(i.r1)
            }
            ir.OP_FABS -> {
                sload(i.r2, "d0")
                ins("bclr  #31,d0")
                sstore(i.r1)
            }
            ir.OP_SGN -> {
                sload(i.r2, "d0")
                ins("jsr  p8f_sgn")
                store_d0(i.r1, ir.T_BYTE)
            }
            ir.OP_FFROMUB -> {
                load_zx(i.r2, ir.T_BYTE, "d0")
                ins("jsr  p8f_fromsl")
                sstore(i.r1)
            }
            ir.OP_FFROMSB -> {
                load_sx(i.r2, ir.T_BYTE, "d0")
                ins("jsr  p8f_fromsl")
                sstore(i.r1)
            }
            ir.OP_FFROMUW -> {
                load_zx(i.r2, ir.T_WORD, "d0")
                ins("jsr  p8f_fromsl")
                sstore(i.r1)
            }
            ir.OP_FFROMSW -> {
                load_sx(i.r2, ir.T_WORD, "d0")
                ins("jsr  p8f_fromsl")
                sstore(i.r1)
            }
            ir.OP_FFROMSL -> {
                put("    move.l  ")
                rg(i.r2, ir.T_LONG)
                raw(",d0")
                ins("jsr  p8f_fromsl")
                sstore(i.r1)
            }
            ir.OP_FTOUB, ir.OP_FTOSB -> {
                sload(i.r2, "d0")
                ins("jsr  p8f_tosl")
                store_d0(i.r1, ir.T_BYTE)
            }
            ir.OP_FTOUW, ir.OP_FTOSW -> {
                sload(i.r2, "d0")
                ins("jsr  p8f_tosl")
                store_d0(i.r1, ir.T_WORD)
            }
            ir.OP_FTOSL -> {
                sload(i.r2, "d0")
                ins("jsr  p8f_tosl")
                store_d0(i.r1, ir.T_LONG)
            }
            ir.OP_FCOMP -> {
                sload(i.r2, "d0")
                sload(i.r3, "d1")
                ins("jsr  p8f_cmp")
                store_d0(i.r1, ir.T_BYTE)
            }
            ir.OP_RETURNR -> {
                sload(i.r1, "d0")
                ins("move.l  d0,p8f_fp")
                leave()
                ins("rts")
            }
            ir.OP_RETURNI -> {
                simm(i.fvalue, "d0")
                ins("move.l  d0,p8f_fp")
                leave()
                ins("rts")
            }
            ir.OP_PUSH -> {
                put("    move.l  ")
                frg(i.r1)
                raw(",-(sp)")
            }
            ir.OP_POP -> {
                put("    move.l  (sp)+,")
                frg(i.r1)
                nl()
            }
            ir.OP_LOADHR -> {
                if i.slot < 25 or i.slot > 32
                    error("a float in this hardware register is not supported", 0)
                else {
                    put("    move.l  ")
                    soft_fp(i.slot)
                    comma()
                    frg(i.r1)
                    nl()
                }
            }
            ir.OP_STOREHR -> {
                if i.slot < 25 or i.slot > 32
                    error("a float in this hardware register is not supported", 0)
                else {
                    put("    move.l  ")
                    frg(i.r1)
                    comma()
                    soft_fp(i.slot)
                    nl()
                }
            }
            else -> error("floating point instruction not supported without an FPU", ir.opcode_names[i.op])
        }
    }

    sub float_instruction(^^ir.Instr i) {
        if soft and i.op != ir.OP_STOREZM and i.op != ir.OP_STOREZX and i.op != ir.OP_STOREZI {
            soft_instruction(i)
            return
        }
        if not soft
            uses_fpu = true
        ^^ubyte fop = float_operation(i.op)
        long l1
        long l2
        when i.op {
            ir.OP_LOAD -> {
                fimm("fmove", i.fvalue)
                fstore(i.r1)
            }
            ir.OP_LOADM -> {
                fmem("fmove", i)
                fstore(i.r1)
            }
            ir.OP_LOADX -> {
                index_setup(i)
                fmem("fmove", i)
                fstore(i.r1)
            }
            ir.OP_LOADI -> {
                pointer_a0(i.r2)
                put("    fmove.s  ")
                putn(i.offset)
                raw("(a0),fp0")
                fstore(i.r1)
            }
            ir.OP_LOADR -> {
                fload(i.r2)
                fstore(i.r1)
            }
            ir.OP_STOREM -> {
                fload(i.r1)
                fmem_store(i)
            }
            ir.OP_STOREX -> {
                index_setup(i)
                fload(i.r1)
                fmem_store(i)
            }
            ir.OP_STOREI -> {
                pointer_a0(i.r2)
                fload(i.r1)
                put("    fmove.s  fp0,")
                putn(i.offset)
                raw("(a0)")
            }
            ir.OP_STOREZM -> {
                put("    clr.l  ")
                memop(i)
                nl()
            }
            ir.OP_STOREZX -> {
                index_setup(i)
                put("    clr.l  ")
                memop(i)
                nl()
            }
            ir.OP_STOREZI -> {
                pointer_a0(i.r2)
                put("    clr.l  ")
                putn(i.offset)
                raw("(a0)")
            }
            ir.OP_STOREIM -> {
                fimm("fmove", i.fvalue)
                fmem_store(i)
            }
            ir.OP_ADDR, ir.OP_SUBR, ir.OP_MULR, ir.OP_MULSR, ir.OP_DIVR, ir.OP_DIVSR -> {
                fload(i.r1)
                fcell(fop, i.r2)
                fstore(i.r1)
            }
            ir.OP_ADD, ir.OP_SUB, ir.OP_MUL, ir.OP_MULS, ir.OP_DIV, ir.OP_DIVS -> {
                fload(i.r1)
                fimm(fop, i.fvalue)
                fstore(i.r1)
            }
            ir.OP_ADDM, ir.OP_SUBM, ir.OP_MULM, ir.OP_MULSM, ir.OP_DIVM, ir.OP_DIVSM -> {
                fmem("fmove", i)
                fcell(fop, i.r1)
                fmem_store(i)
            }
            ir.OP_NEG -> {
                fload(i.r1)
                ins("fneg  fp0")
                fstore(i.r1)
            }
            ir.OP_NEGM -> {
                fmem("fmove", i)
                ins("fneg  fp0")
                fmem_store(i)
            }
            ir.OP_INC, ir.OP_DEC -> {
                fload(i.r1)
                if i.op == ir.OP_INC
                    ins("fadd.s  #1.0,fp0")
                else
                    ins("fsub.s  #1.0,fp0")
                fstore(i.r1)
            }
            ir.OP_INCM, ir.OP_DECM -> {
                fmem("fmove", i)
                if i.op == ir.OP_INCM
                    ins("fadd.s  #1.0,fp0")
                else
                    ins("fsub.s  #1.0,fp0")
                fmem_store(i)
            }
            ir.OP_SQRT, ir.OP_FABS, ir.OP_FSIN, ir.OP_FCOS, ir.OP_FTAN, ir.OP_FATAN, ir.OP_FLN, ir.OP_FLOG -> {
                ; r1 = function of r2
                fload(i.r2)
                when i.op {
                    ir.OP_SQRT -> ins("fsqrt  fp0")
                    ir.OP_FABS -> ins("fabs  fp0")
                    ir.OP_FSIN -> ins("fsin  fp0")
                    ir.OP_FCOS -> ins("fcos  fp0")
                    ir.OP_FTAN -> ins("ftan  fp0")
                    ir.OP_FATAN -> ins("fatan  fp0")
                    ir.OP_FLN -> ins("flogn  fp0")
                    else -> ins("flog2  fp0")
                }
                fstore(i.r1)
            }
            ir.OP_SGN -> {
                ; r1 (a byte) = the sign of r2
                l1 = new_label()
                fload(i.r2)
                ins("moveq  #0,d0")
                ins("ftst  fp0")
                put("    fbeq  ")
                put_gen(l1)
                nl()
                ins("moveq  #1,d0")
                put("    fbgt  ")
                put_gen(l1)
                nl()
                ins("moveq  #-1,d0")
                gen_label(l1)
                store_d0(i.r1, ir.T_BYTE)
            }
            ir.OP_FFROMUB -> {
                load_zx(i.r2, ir.T_BYTE, "d0")
                ins("fmove.l  d0,fp0")
                fstore(i.r1)
            }
            ir.OP_FFROMSB -> {
                load_sx(i.r2, ir.T_BYTE, "d0")
                ins("fmove.l  d0,fp0")
                fstore(i.r1)
            }
            ir.OP_FFROMUW -> {
                load_zx(i.r2, ir.T_WORD, "d0")
                ins("fmove.l  d0,fp0")
                fstore(i.r1)
            }
            ir.OP_FFROMSW -> {
                load_sx(i.r2, ir.T_WORD, "d0")
                ins("fmove.l  d0,fp0")
                fstore(i.r1)
            }
            ir.OP_FFROMSL -> {
                put("    fmove.l  ")
                rg(i.r2, ir.T_LONG)
                raw(",fp0")
                fstore(i.r1)
            }
            ir.OP_FTOUB, ir.OP_FTOSB -> {
                ; (a cast cuts the fraction off; the FPU's own conversion would round)
                fload(i.r2)
                ins("fintrz  fp0")
                ins("moveq  #0,d0")
                ins("fmove.b  fp0,d0")
                store_d0(i.r1, ir.T_BYTE)
            }
            ir.OP_FTOUW, ir.OP_FTOSW -> {
                fload(i.r2)
                ins("fintrz  fp0")
                ins("fmove.w  fp0,d0")
                store_d0(i.r1, ir.T_WORD)
            }
            ir.OP_FTOSL -> {
                fload(i.r2)
                ins("fintrz  fp0")
                ins("fmove.l  fp0,d0")
                store_d0(i.r1, ir.T_LONG)
            }
            ir.OP_FCOMP -> {
                ; r1 (a byte) = -1, 0 or 1: r2 against r3
                l1 = new_label()
                l2 = new_label()
                fload(i.r2)
                fcell("fcmp", i.r3)
                ins("moveq  #0,d0")
                put("    fbeq  ")
                put_gen(l1)
                nl()
                ins("moveq  #1,d0")
                put("    fbgt  ")
                put_gen(l1)
                nl()
                ins("moveq  #-1,d0")
                gen_label(l1)
                store_d0(i.r1, ir.T_BYTE)
            }
            ir.OP_RETURNR -> {
                fload(i.r1)
                leave()
                ins("rts")
            }
            ir.OP_RETURNI -> {
                fimm("fmove", i.fvalue)
                leave()
                ins("rts")
            }
            ir.OP_PUSH -> {
                fload(i.r1)
                ins("fmove.x  fp0,-(sp)")
            }
            ir.OP_POP -> {
                ins("fmove.x  (sp)+,fp0")
                fstore(i.r1)
            }
            ir.OP_LOADHR -> {
                if i.slot < 25 or i.slot > 32
                    error("a float in this hardware register is not supported", 0)
                else {
                    put("    fmove.x  fp")
                    putn(i.slot - 25)
                    comma()
                    frg(i.r1)
                    nl()
                }
            }
            ir.OP_STOREHR -> {
                if i.slot < 25 or i.slot > 32
                    error("a float in this hardware register is not supported", 0)
                else {
                    put("    fmove.x  ")
                    frg(i.r1)
                    put(",fp")
                    putn(i.slot - 25)
                    nl()
                }
            }
            else -> error("floating point instruction not supported yet", ir.opcode_names[i.op])
        }
    }

    sub instruction(^^ir.Instr i) {
        ubyte t = i.type
        indexed = false
        if i.r1 != 0 and i.r1 < cell_cap and born[i.r1] == 1 and def_instr[i.r1] == i and reg_of[i.r1] >= 2 and reg_of[i.r1] <= 7 {
            ; the load of a value that is widened later: zeros first (share_wide_own)
            put("    moveq  #0,d")
            putn(reg_of[i.r1])
            nl()
            wide_on(i.r1)
        }
        if t == ir.T_FLOAT or i.t1 == ir.T_FLOAT or (i.op >= ir.OP_FFROMUB and i.op <= ir.OP_FCOMP) or (i.op >= ir.OP_FPOW and i.op <= ir.OP_FTOUQ) {
            float_instruction(i)
            return
        }
        if t == ir.T_QUAD {
            error("64 bit values are not supported", ir.opcode_names[i.op])
            return
        }
        when i.op {
            ir.OP_NOP, ir.OP_BREAKPOINT, ir.OP_SEI, ir.OP_CLI -> {
            }
            ir.OP_LOAD -> {
                if i.r1 < cell_cap and reg_of[i.r1] == IS_CONSTANT
                    return              ; written where it is used
                if i.sym != 0 {
                    put("    move.l  #")
                    put(i.sym)
                    if i.offset > 0 {
                        putc('+')
                        putn(i.offset)
                    }
                    else if i.offset < 0
                        putn(i.offset)
                    comma()
                    rg(i.r1, ir.T_LONG)
                    nl()
                }
                else if i.value == 0 {
                    op("clr", t)
                    rg(i.r1, t)
                    nl()
                }
                else {
                    op("move", t)
                    imm(i.value, t)
                    comma()
                    rg(i.r1, t)
                    nl()
                }
            }
            ir.OP_LOADM -> {
                if i.r1 < cell_cap and reg_of[i.r1] == IS_MEM
                    return              ; the next instruction takes it from memory (fold_load)
                if i.r1 < cell_cap and reg_of[i.r1] != 0 and reg_of[i.r1] == mem_hwreg(i)
                    return              ; it shares the variable's register
                op("move", t)
                memop(i)
                comma()
                rg(i.r1, t)
                nl()
            }
            ir.OP_LOADMZ -> {
                ; a byte from memory into a word register
                if in_reg(i.r1) and use_home[i.r1] == -2 and root_var[i.r1] != 0 and mem_in_reg(i) {
                    ^^ir.Var zv = root_var[i.r1]
                    if zv.hwreg == reg_of[i.r1]
                        return          ; the variable's register, which has the zeros (share_wide_load)
                }
                op("clr", ir.T_WORD)
                rg(i.r1, ir.T_WORD)
                nl()
                op("move", ir.T_BYTE)
                memop(i)
                comma()
                rg(i.r1, ir.T_BYTE)
                nl()
            }
            ir.OP_LOADR -> {
                if is_sum(i.r1)
                    return              ; an address that is formed where it is used
                if in_reg(i.r1) and reg_of[i.r1] == reg_of[i.r2]
                    return
                op("move", t)
                rg(i.r2, t)
                comma()
                rg(i.r1, t)
                nl()
            }
            ir.OP_LOADX -> {
                index_setup(i)
                op("move", t)
                memop(i)
                comma()
                rg(i.r1, t)
                nl()
            }
            ir.OP_STOREX -> {
                index_setup(i)
                op("move", t)
                rg(i.r1, t)
                comma()
                memop(i)
                nl()
            }
            ir.OP_STOREZX -> {
                index_setup(i)
                zero_op(i, t, true)
                memop(i)
                nl()
            }
            ir.OP_LOADI -> {
                base_a0(i.r2)
                op("move", t)
                through(i.r2, i.offset)
                comma()
                rg(i.r1, t)
                nl()
            }
            ir.OP_STOREI -> {
                base_a0(i.r2)
                op("move", t)
                rg(i.r1, t)
                comma()
                through(i.r2, i.offset)
                nl()
            }
            ir.OP_STOREZI -> {
                base_a0(i.r2)
                zero_op(i, t, false)
                through(i.r2, i.offset)
                nl()
            }
            ir.OP_STOREM -> {
                if in_reg(i.r1) and reg_of[i.r1] == mem_hwreg(i)
                    return              ; it was worked out in the variable's register
                op("move", t)
                rg(i.r1, t)
                comma()
                memop(i)
                nl()
            }
            ir.OP_STOREZM -> {
                if mem_in_areg(i) {
                    put("    suba.l  ")
                    memop(i)
                    comma()
                    memop(i)
                    nl()
                }
                else {
                    zero_op(i, t, true)
                    memop(i)
                    nl()
                }
            }
            ir.OP_STOREIM -> {
                if i.value == 0 and not mem_in_areg(i) and own_ram(i)
                    op("clr", t)
                else {
                    op("move", t)
                    imm(i.value, t)
                    comma()
                }
                memop(i)
                nl()
            }
            ir.OP_LOADHR -> from_slot(i.slot, i.r1, t)
            ir.OP_STOREHR -> to_slot(i.slot, i.r1, 0, t)
            ir.OP_JUMP -> {
                if own_label(i.sym)
                    branch("bra", i.sym)
                else {
                    leave()
                    branch("jmp", i.sym)
                }
            }
            ir.OP_JUMPI -> {
                put("    movea.l  ")
                rg(i.r1, ir.T_LONG)
                raw(",a0")
                leave()
                ins("jmp  (a0)")
            }
            ir.OP_CALLI -> {
                put("    movea.l  ")
                rg(i.r1, ir.T_LONG)
                raw(",a0")
                ins("jsr  (a0)")
            }
            ir.OP_CALL, ir.OP_CALLFAR, ir.OP_CALLFARVB -> call_instr(i)
            ir.OP_RETURN -> {
                leave()
                ins("rts")
            }
            ir.OP_RETURNR -> {
                op("move", t)
                rg(i.r1, t)
                raw(",d0")
                leave()
                ins("rts")
            }
            ir.OP_RETURNI -> {
                imm_long(i.value, t, "d0", false)
                leave()
                ins("rts")
            }
            ir.OP_BSTCC -> branch("bcc", i.sym)
            ir.OP_BSTCS -> branch("bcs", i.sym)
            ir.OP_BSTEQ -> branch("beq", i.sym)
            ir.OP_BSTNE -> branch("bne", i.sym)
            ir.OP_BSTNEG -> branch("bmi", i.sym)
            ir.OP_BSTPOS -> branch("bpl", i.sym)
            ir.OP_BSTVC -> branch("bvc", i.sym)
            ir.OP_BSTVS -> branch("bvs", i.sym)
            ir.OP_BGT, ir.OP_BGTR -> compare_branch(i, "bhi")
            ir.OP_BGE, ir.OP_BGER -> compare_branch(i, "bhs")
            ir.OP_BLT -> compare_branch(i, "blo")
            ir.OP_BLE -> compare_branch(i, "bls")
            ir.OP_BGTS, ir.OP_BGTSR -> compare_branch(i, "bgt")
            ir.OP_BGES, ir.OP_BGESR -> compare_branch(i, "bge")
            ir.OP_BLTS -> compare_branch(i, "blt")
            ir.OP_BLES -> compare_branch(i, "ble")
            ir.OP_INC -> {
                op("addq", t)
                put("#1,")
                rg(i.r1, t)
                nl()
            }
            ir.OP_DEC -> {
                op("subq", t)
                put("#1,")
                rg(i.r1, t)
                nl()
            }
            ir.OP_INCM -> {
                op("addq", t)
                put("#1,")
                memop(i)
                nl()
            }
            ir.OP_DECM -> {
                op("subq", t)
                put("#1,")
                memop(i)
                nl()
            }
            ir.OP_NEG -> {
                op("neg", t)
                rg(i.r1, t)
                nl()
            }
            ir.OP_NEGM -> {
                op("neg", t)
                memop(i)
                nl()
            }
            ir.OP_INV -> {
                op("not", t)
                rg(i.r1, t)
                nl()
            }
            ir.OP_INVM -> {
                op("not", t)
                memop(i)
                nl()
            }
            ir.OP_ADDR -> {
                if not is_sum(i.r1)
                    simple("add", i, 1, false)
            }
            ir.OP_ADD -> simple("addi", i, 0, false)
            ir.OP_ADDM -> simple("add", i, 2, false)
            ir.OP_ADDIM -> simple("addi", i, 3, false)
            ir.OP_SUBR -> simple("sub", i, 1, false)
            ir.OP_SUB -> simple("subi", i, 0, false)
            ir.OP_SUBM -> simple("sub", i, 2, false)
            ir.OP_SUBIM -> simple("subi", i, 3, false)
            ir.OP_ANDR -> simple("and", i, 1, false)
            ir.OP_AND -> simple("andi", i, 0, false)
            ir.OP_ANDM -> simple("and", i, 2, false)
            ir.OP_ORR -> simple("or", i, 1, false)
            ir.OP_OR -> simple("ori", i, 0, false)
            ir.OP_ORM -> simple("or", i, 2, false)
            ir.OP_XORR -> simple("eor", i, 1, true)
            ir.OP_XOR -> simple("eori", i, 0, true)
            ir.OP_XORM -> simple("eor", i, 2, true)
            ir.OP_MULR -> arith(A_MUL, i, 1, false)
            ir.OP_MUL -> arith(A_MUL, i, 0, false)
            ir.OP_MULM -> arith(A_MUL, i, 2, false)
            ir.OP_MULSR -> arith(A_MUL, i, 1, true)
            ir.OP_MULS -> arith(A_MUL, i, 0, true)
            ir.OP_MULSM -> arith(A_MUL, i, 2, true)
            ir.OP_DIVR -> arith(A_DIV, i, 1, false)
            ir.OP_DIV -> arith(A_DIV, i, 0, false)
            ir.OP_DIVM -> arith(A_DIV, i, 2, false)
            ir.OP_DIVSR -> arith(A_DIV, i, 1, true)
            ir.OP_DIVS -> arith(A_DIV, i, 0, true)
            ir.OP_DIVSM -> arith(A_DIV, i, 2, true)
            ir.OP_MODR -> arith(A_MOD, i, 1, false)
            ir.OP_MOD -> arith(A_MOD, i, 0, false)
            ir.OP_MODSR -> arith(A_MOD, i, 1, true)
            ir.OP_MODS -> arith(A_MOD, i, 0, true)
            ir.OP_DIVMODR -> {
                ; r1 = the quotient, r2 = the remainder
                load_zx(i.r1, t, "d0")
                load_zx(i.r2, t, "d1")
                if (t == ir.T_LONG or t == ir.T_POINTER) and cpu68000
                    ins("jsr  p8_udivmod32")
                else if t == ir.T_LONG or t == ir.T_POINTER {
                    ins("move.l  d2,-(sp)")
                    ins("divul.l  d1,d2:d0")
                    ins("move.l  d2,d1")
                    ins("move.l  (sp)+,d2")
                }
                else {
                    ins("divu.w  d1,d0")
                    ins("move.l  d0,d1")
                    ins("swap  d1")
                }
                store_d0(i.r1, t)
                op("move", t)
                put("d1,")
                rg(i.r2, t)
                nl()
            }
            ir.OP_SDIVMODR -> {
                ; the signed one: r1 = the quotient, towards zero, r2 = the remainder, with
                ; the sign of the first (a byte or a word; divmod() takes no long)
                load_sx(i.r1, t, "d0")
                load_sx(i.r2, t, "d1")
                ins("divs.w  d1,d0")
                ins("move.l  d0,d1")
                ins("swap  d1")
                store_d0(i.r1, t)
                op("move", t)
                put("d1,")
                rg(i.r2, t)
                nl()
            }
            ir.OP_SQRT -> {
                ; r1 = the root of r2, by the library's routines: of a byte or a word a byte, of a long a word
                ^^ubyte routine = "math._sqrt_ub"
                ubyte rt = ir.T_BYTE
                if t == ir.T_WORD
                    routine = "math._sqrt_uw"
                else if t != ir.T_BYTE {
                    routine = "math._sqrt_l"
                    rt = ir.T_WORD
                }
                op("move", t)
                rg(i.r2, t)
                comma()
                put(routine)
                raw(".value")
                branch("jsr", routine)
                store_d0(i.r1, rt)
            }
            ir.OP_SYSCALL -> syscall(i)
            ir.OP_SQUARE -> {
                load_zx(i.r1, t, "d0")
                ins("move.l  d0,d1")
                arith_d0_d1(A_MUL, t, false)
                store_d0(i.r1, t)
            }
            ir.OP_SGN -> {
                ; r1 (a byte) = the sign of r2
                long zero = new_label()
                ins("moveq  #0,d0")
                op("tst", t)
                rg(i.r2, t)
                nl()
                put("    beq  ")
                put_gen(zero)
                nl()
                ins("smi  d0")
                ins("or.b  #1,d0")
                gen_label(zero)
                store_d0(i.r1, ir.T_BYTE)
            }
            ir.OP_CMP -> {
                if in_reg(i.r1) {
                    op("cmp", t)
                    rg(i.r2, t)
                    comma()
                    rg(i.r1, t)
                    nl()
                }
                else {
                    op("move", t)
                    rg(i.r1, t)
                    raw(",d0")
                    op("cmp", t)
                    rg(i.r2, t)
                    raw(",d0")
                }
            }
            ir.OP_CMPI -> {
                if i.value == 0
                    op("tst", t)
                else {
                    op("cmpi", t)
                    imm(i.value, t)
                    comma()
                }
                rg(i.r1, t)
                nl()
            }
            ir.OP_EXT, ir.OP_EXTL -> {
                ; r1 (wider) = r2, zeros above
                if in_reg(i.r1) and i.r2 < cell_cap and reg_of[i.r1] == reg_of[i.r2] and use_home[i.r1] == -2 and root_var[i.r1] != 0
                    return              ; a byte variable's register, which has the zeros (share_wide)
                if in_reg(i.r1) and i.r2 < cell_cap and reg_of[i.r1] == reg_of[i.r2] and born[i.r1] == 3 {
                    ; widened where it is (widen_in_place)
                    wide_off(reg_of[i.r1])
                    if t == ir.T_WORD {
                        put("    swap  ")
                        rg_whole(i.r1)
                        nl()
                        put("    clr.w  ")
                        rg_whole(i.r1)
                        nl()
                        put("    swap  ")
                        rg_whole(i.r1)
                        nl()
                    }
                    else {
                        if i.op == ir.OP_EXTL
                            put("    andi.l  #255,")
                        else
                            put("    andi.w  #255,")
                        rg_whole(i.r1)
                        nl()
                    }
                    return
                }
                if in_reg(i.r1) and i.r2 < cell_cap and reg_of[i.r1] == reg_of[i.r2] and born[i.r1] == 2 {
                    ; the register was cleared before its load (share_wide_own): what is
                    ; watched from here on is the wider value, when that is widened again
                    wide_off(reg_of[i.r1])
                    if clean_to[i.r1] >= 0
                        wide_on(i.r1)
                    return
                }
                if in_reg(i.r1) and reg_of[i.r1] != reg_of[i.r2] {
                    ; straight into its data register
                    put("    moveq  #0,")
                    rg_whole(i.r1)
                    nl()
                    op("move", t)
                    rg(i.r2, t)
                    comma()
                    rg_whole(i.r1)
                    nl()
                    return
                }
                load_zx(i.r2, t, "d0")
                op("move", ir.T_LONG)
                put("d0,")
                rg_whole(i.r1)
                nl()
            }
            ir.OP_EXTS, ir.OP_EXTLS -> {
                load_sx(i.r2, t, "d0")
                op("move", ir.T_LONG)
                put("d0,")
                rg_whole(i.r1)
                nl()
            }
            ir.OP_LSIGB -> {
                if in_reg(i.r1) and reg_of[i.r1] == reg_of[i.r2]
                    return              ; the low end of the same register
                op("move", ir.T_BYTE)
                rg(i.r2, ir.T_BYTE)
                comma()
                rg(i.r1, ir.T_BYTE)
                nl()
            }
            ir.OP_LSIGW -> {
                if in_reg(i.r1) and reg_of[i.r1] == reg_of[i.r2]
                    return
                op("move", ir.T_WORD)
                rg(i.r2, ir.T_WORD)
                comma()
                rg(i.r1, ir.T_WORD)
                nl()
            }
            ir.OP_MSIGB -> {
                ; the highest byte of r2
                if in_reg(i.r2) {
                    op("move", t)
                    rg(i.r2, t)
                    raw(",d0")
                    if t == ir.T_WORD
                        ins("lsr.w  #8,d0")
                    else
                        ins("rol.l  #8,d0")
                    store_d0(i.r1, ir.T_BYTE)
                }
                else {
                    op("move", ir.T_BYTE)
                    rg(i.r2, t)
                    comma()
                    rg(i.r1, ir.T_BYTE)
                    nl()
                }
            }
            ir.OP_MSIGW -> {
                if in_reg(i.r2) {
                    op("move", ir.T_LONG)
                    rg(i.r2, ir.T_LONG)
                    raw(",d0")
                    ins("swap  d0")
                    store_d0(i.r1, ir.T_WORD)
                }
                else {
                    op("move", ir.T_WORD)
                    rg(i.r2, t)
                    comma()
                    rg(i.r1, ir.T_WORD)
                    nl()
                }
            }
            ir.OP_CONCAT -> {
                ; r1 (twice as wide) = r2 above r3
                op("move", t)
                rg(i.r2, t)
                raw(",d0")
                if t == ir.T_WORD {
                    ins("swap  d0")
                    op("move", t)
                    rg(i.r3, t)
                    raw(",d0")
                    store_d0(i.r1, ir.T_LONG)
                }
                else {
                    ins("lsl.w  #8,d0")
                    op("move", t)
                    rg(i.r3, t)
                    raw(",d0")
                    store_d0(i.r1, ir.T_WORD)
                }
            }
            ir.OP_LSLN -> shift_reg(S_LSL, i, -1)
            ir.OP_LSRN -> shift_reg(S_LSR, i, -1)
            ir.OP_ASRN -> shift_reg(S_ASR, i, -1)
            ir.OP_LSLI -> shift_reg(S_LSL, i, i.value as long)
            ir.OP_LSRI -> shift_reg(S_LSR, i, i.value as long)
            ir.OP_ASRI -> shift_reg(S_ASR, i, i.value as long)
            ir.OP_LSL -> shift_reg(S_LSL, i, 1)
            ir.OP_LSR -> shift_reg(S_LSR, i, 1)
            ir.OP_ASR -> shift_reg(S_ASR, i, 1)
            ir.OP_ROL -> shift_reg(S_ROL, i, 1)
            ir.OP_ROR -> shift_reg(S_ROR, i, 1)
            ir.OP_ROXL -> shift_reg(S_ROXL, i, 1)
            ir.OP_ROXR -> shift_reg(S_ROXR, i, 1)
            ir.OP_LSLM -> shift_mem(S_LSL, i, 1)
            ir.OP_LSRM -> shift_mem(S_LSR, i, 1)
            ir.OP_ASRM -> shift_mem(S_ASR, i, 1)
            ir.OP_ROLM -> shift_mem(S_ROL, i, 1)
            ir.OP_RORM -> shift_mem(S_ROR, i, 1)
            ir.OP_ROXLM -> shift_mem(S_ROXL, i, 1)
            ir.OP_ROXRM -> shift_mem(S_ROXR, i, 1)
            ir.OP_LSLNM -> shift_mem(S_LSL, i, -1)
            ir.OP_LSRNM -> shift_mem(S_LSR, i, -1)
            ir.OP_ASRNM -> shift_mem(S_ASR, i, -1)
            ir.OP_CLC -> ins("andi  #$ee,ccr")
            ir.OP_SEC -> ins("ori  #$11,ccr")
            ir.OP_PUSH -> {
                op("move", t)
                rg(i.r1, t)
                raw(",-(sp)")
            }
            ir.OP_POP -> {
                op("move", t)
                put("(sp)+,")
                rg(i.r1, t)
                nl()
            }
            ir.OP_ALIGN -> ins("even")
            else -> error("instruction not supported yet", ir.opcode_names[i.op])
        }
    }

    sub chunk_code(^^ir.Chunk c) {
        ^^ir.Instr i = c.first
        long index = 0
        wide8 = 0
        wide16 = 0
        while i != 0 {
            if wide8 | wide16 != 0 {
                ; the registers whose widening is behind this instruction are free again
                ubyte k
                for k in 2 to 7 {
                    if wide_until[k] < index
                        wide_off(k)
                }
            }
            emit_index = index
            instruction(i)
            index++
            i = i.next
        }
        emit_index = -1
        wide8 = 0
        wide16 = 0
    }

    ; where the code that is being written is, as allocate counted: the chunk of the
    ; subroutine (from 1) and the instruction in it (-1: nowhere)
    long emit_chunk = 0
    long emit_index = -1

    ; The data registers that hold a value which is going to be widened for nothing
    ; (share_wide_own), while the chunk is written: only bytes may be written to those
    ; of wide8, bytes and words to those of wide16, until the instruction wide_until.
    uword wide8 = 0
    uword wide16 = 0
    long[8] wide_until

    sub wide_on(uword r) {
        ubyte k = reg_of[r]
        if ir.reg_type(r) == ir.T_BYTE
            wide8 |= mask_bit(k)
        else
            wide16 |= mask_bit(k)
        wide_until[k] = clean_to[r]
    }

    sub wide_off(ubyte k) {
        wide8 &= mask_bit(k) ^ $ffff
        wide16 &= mask_bit(k) ^ $ffff
    }

    sub asm_text(^^ubyte text, long length) {
        if text == 0
            return
        buf.add_bytes(o, text, length)
        if length == 0 or text[length - 1] != '\n'
            nl()
        line_reset()
    }

    ; the frame of a piece of code: its cells placed, and the link instruction
    sub enter(^^ir.Chunk chunks, bool with_frame) {
        stamp++
        framed = with_frame
        frame_size = 0
        used_mask = 0
        hoist_count = 0
        clean_mask = 0
        static_home = false
        if framed and cursub != 0 and io_platform.env("P8P8_NOREGS") == 0 and io_platform.env("P8P8_FRAMES") == 0
            static_home = reentered[sub_index(cursub.name)] == 0
        if framed and cursub != 0 and io_platform.env("P8P8_NOREGS") == 0
            allocate(cursub)
        if static_home {
            ; the variables that got no register stay in memory under their names
            ^^ir.Var sv = prog.vars
            while sv != 0 {
                if sv.stacklocal and sv.owner == cursub and sv.hwreg == 0
                    sv.hwreg = STATIC_HOME
                sv = sv.next
            }
        }
        ; what is saved: every register that is used, but a leaf's free three
        save_mask = used_mask
        if cursub != 0 and leaf_free[sub_index(cursub.name)] != 0
            save_mask &= LEAF_FREE ^ $ffff
        place_chunks(chunks)
        if framed and cursub != 0
            place_variables(cursub)
        linked = framed
        if framed and frame_size == 0 and cursub != 0 and not moves_stack(chunks)
            linked = false
        if framed {
            if frame_size & 1 != 0
                frame_size++
            if linked {
                put("    link  ")
                put(fp_name)
                put(",#-")
                putn(frame_size)
                nl()
            }
            if save_mask != 0 {
                put("    movem.l  ")
                put_mask(save_mask)
                raw(",-(sp)")
            }
            if cursub != 0 {
                ; a byte variable's register starts with zeros above the byte
                clean_mask = 0
                ^^ir.Var cv = prog.vars
                while cv != 0 {
                    if clean_on and cv.owner == cursub and cv.stacklocal and cv.hwreg >= 2 and cv.hwreg <= 7 and element_size(cv.typestr) == 1 {
                        put("    moveq  #0,d")
                        putn(cv.hwreg)
                        nl()
                        clean_mask |= mask_bit(cv.hwreg)
                    }
                    cv = cv.next
                }
                take_parameters(cursub)
            }
            ubyte hk = 0
            while hk < hoist_count {
                ^^ir.Var hv = hoist_var[hk]
                put("    lea  ")
                if near
                    putc('(')
                put(hv.name)
                if near
                    put(").w")
                put(",a")
                putn(hoist_reg[hk] - 8)
                nl()
                hk++
            }
        }
    }

    ; ---- registers ----
    ;
    ; d2 to d7 keep values across instructions in a subroutine with a frame.
    ; Which of them a subroutine may use: not the ones that its calls pass
    ; arguments or take results in, or that an assembly routine it calls says
    ; it changes; none at all when it calls through a pointer or calls
    ; something that is not a subroutine of the program.  Of those,
    ; - the most used of its own plain variables (the ones in its frame
    ;   otherwise) get one each for the whole subroutine, all but two;
    ; - the rest go to virtual registers that are only named within one chunk,
    ;   each from its first to its last mention there.  (A chunk is entered at
    ;   its label only; when it jumps back to that label itself, the whole
    ;   chunk counts.)
    ; Everything else stays in memory as before.  The registers that are used
    ; are saved on entry and restored on leaving, so every call keeps them.

    ^^ubyte reg_of = 0              ; per virtual register: 2-7 for d2-d7, or 0
    ^^pointer def_instr = 0         ; per virtual register in a data register of its own: the plain load that
                                    ; gives it its first value, or 0 (see share_wide)
    ^^ubyte born = 0                ; 1: that load is to clear the register first; 2: the register came from
                                    ; a widening that cost nothing
    ^^long clean_to = 0             ; the instruction of its chunk up to which only its own size is written
    ^^long use_home = 0             ; per virtual register: the chunk it is named in, -1 for several
    ^^long use_first = 0            ; the first and last instruction of that chunk that names it
    ^^long use_last = 0
    ^^long use_stamp = 0
    ^^pointer const_of = 0          ; per virtual register that is a constant (reg_of 255): the load that says which
    ^^pointer root_var = 0          ; per virtual register that shares a variable's register: the variable
    const ubyte IS_CONSTANT = 255
    ^^uword sum_base = 0            ; per virtual register that is base + index (reg_of 254): the two
    ^^uword sum_index = 0
    const ubyte IS_SUM = 254
    const ubyte IS_MEM = 253        ; a virtual register that is the memory it was loaded from (const_of: the load)
    uword used_mask = 0             ; of the subroutine being written: bit n for dn, bit 8+n for an
    uword save_mask = 0             ; those of them that it saves and brings back
    ubyte free_mask = 0
    const uword ALL_REGS = %0001110011111100

    sub mask_bit(ubyte k) -> uword {
        uword bit = 1
        bit <<= k
        return bit
    }

    sub mask_count(uword mask) -> long {
        long n = 0
        ubyte k
        for k in 2 to 12 {
            if mask & mask_bit(k) != 0
                n++
        }
        return n
    }

    sub put_mask(uword mask) {
        bool first = true
        ubyte k
        for k in 2 to 12 {
            if mask & mask_bit(k) != 0 {
                if not first
                    putc('/')
                first = false
                if k >= 8 {
                    putc('a')
                    putn(k - 8)
                }
                else {
                    putc('d')
                    putn(k)
                }
            }
        }
    }

    ; the mask bit of a calling convention slot that is one of d2-d7 or a2-a4, or 0
    sub slot_bit(ubyte slot) -> uword {
        if slot >= 12 and slot <= 17
            return mask_bit(slot - 10)
        if slot >= 20 and slot <= 22
            return mask_bit(slot - 10)
        return 0
    }

    ; the registers that an instruction keeps a subroutine from using
    sub reserved_by(^^ir.Instr i) -> uword {
        uword mask = 0
        ^^ir.Arg a
        when i.op {
            ir.OP_CALLI, ir.OP_CALLFARVB -> return ALL_REGS
            ir.OP_LOADHR, ir.OP_STOREHR -> mask |= slot_bit(i.slot)
            ir.OP_CALL, ir.OP_CALLFAR -> {
                a = i.args
                while a != 0 {
                    mask |= slot_bit(a.slot)
                    a = a.next
                }
                a = i.results
                while a != 0 {
                    mask |= slot_bit(a.slot)
                    a = a.next
                }
                if i.op == ir.OP_CALL {
                    ^^ir.Sub callee = sub_of(i.sym, buf.cstr_len(i.sym))
                    if callee == 0
                        return ALL_REGS
                    if callee.is_asm {
                        ; what its declaration says it changes
                        ^^ubyte c = callee.clobbered
                        if c != 0 {
                            long k = 0
                            while c[k] != 0 {
                                if (c[k] == 'D' or c[k] == 'd') and c[k + 1] >= '2' and c[k + 1] <= '7'
                                    mask |= mask_bit(c[k + 1] - '0')
                                if (c[k] == 'A' or c[k] == 'a') and c[k + 1] >= '2' and c[k + 1] <= '4'
                                    mask |= mask_bit(c[k + 1] - '0' + 8)
                                k++
                            }
                        }
                    }
                    else if callee.returns != 0 {
                        ; several values come back in d0, d1, d2 ...: floats apart
                        ubyte count = 0
                        long p = 0
                        ^^ubyte rt = callee.returns
                        while rt[p] != 0 {
                            if not buf.bytes_equal(rt + p, "float", 5)
                                count++
                            while rt[p] != 0 and rt[p] != ','
                                p++
                            if rt[p] == ','
                                p++
                        }
                        while count > 2 and count <= 8 {
                            count--
                            mask |= mask_bit(count)
                        }
                    }
                }
            }
        }
        return mask
    }

    sub note_use(uword r, long chunk_number, long index) {
        if r == 0 or r >= cell_cap
            return
        if use_stamp[r] != stamp {
            use_stamp[r] = stamp
            use_home[r] = chunk_number
            use_first[r] = index
            use_last[r] = index
            reg_of[r] = 0
            def_instr[r] = 0
            born[r] = 0
            clean_to[r] = -1
        }
        else if use_home[r] != chunk_number
            use_home[r] = -1
        else
            use_last[r] = index
    }

    ; a register for r at instruction index of chunk number, when it starts there
    sub take_register(uword r, long chunk_number, long index) {
        if r == 0 or r >= cell_cap or reg_of[r] != 0 or use_home[r] != chunk_number or use_first[r] != index
            return
        if ir.reg_type(r) == ir.T_FLOAT or free_mask == 0
            return
        ubyte usable = free_mask
        if (leaf_count != 0 or leaf_many) and spans_leaf(use_first[r], use_last[r])
            usable &= lsb(LEAF_FREE) ^ 255
        ubyte k
        for k in 2 to 7 {
            if usable & (1 << k) != 0 {
                free_mask &= (1 << k) ^ 255
                used_mask |= mask_bit(k)
                reg_of[r] = k
                return
            }
        }
    }

    sub give_register(uword r, long chunk_number, long index) {
        if r == 0 or r >= cell_cap or reg_of[r] == 0 or use_home[r] != chunk_number or use_last[r] != index
            return
        free_mask |= 1 << reg_of[r]
    }

    ; is the instruction a call of a leaf that does not save d2 to d4
    sub leaf_call(^^ir.Instr i) -> bool {
        if i.op != ir.OP_CALL or i.sym == 0
            return false
        return leaf_free[sub_index(i.sym)] != 0
    }

    ; where the chunk whose registers are being given out calls such leaves
    long[32] leaf_at
    ubyte leaf_count = 0
    bool leaf_many = false

    ; would a value that lives from one instruction of the chunk to another be in
    ; use across one of those calls
    sub spans_leaf(long first, long last) -> bool {
        if leaf_many
            return true
        ubyte n = 0
        while n < leaf_count {
            if first < leaf_at[n] and leaf_at[n] < last
                return true
            n++
        }
        return false
    }

    ; (a part of allocate)
    sub hoist_arrays(^^ir.Sub s, uword available) -> uword {
        ; the arrays that a loop of the subroutine indexes: the address of each, which
        ; never changes, into one of a2-a4 that is left, once, when the subroutine is
        ; entered (index_setup then names that register and writes no lea)
        hoist_count = 0
        ^^ir.Chunk c
        ^^ir.Instr i
        ^^ir.Var v
        ubyte k
        if available & $1c00 != 0 {
            loop_marks(s)
            ; (an array is never in a frame: its count of uses is free for this)
            long pass
            for pass in 0 to 1 {
                long cn = 0
                c = s.chunks
                while c != 0 {
                    i = c.first
                    while i != 0 {
                        if i.sym != 0 and i.offset == 0 and (i.op == ir.OP_LOADX or i.op == ir.OP_STOREX or i.op == ir.OP_STOREZX) and i.type != ir.T_FLOAT {
                            v = var_of(i.sym)
                            if v != 0 and v.kind == ir.V_VAR and not v.stacklocal and not v.split {
                                if pass == 0
                                    v.uses = 0
                                else if loop_of[cn] != 0
                                    v.uses += LOOP_WEIGHT
                                else
                                    v.uses++
                            }
                        }
                        i = i.next
                    }
                    cn++
                    c = c.next
                }
            }
            while hoist_count < 3 and available & $1c00 != 0 {
                ^^ir.Var most = 0
                c = s.chunks
                while c != 0 {
                    i = c.first
                    while i != 0 {
                        if i.sym != 0 and i.offset == 0 and (i.op == ir.OP_LOADX or i.op == ir.OP_STOREX or i.op == ir.OP_STOREZX) and i.type != ir.T_FLOAT {
                            v = var_of(i.sym)
                            if v != 0 and v.kind == ir.V_VAR and not v.stacklocal and not v.split and v.uses >= LOOP_WEIGHT {
                                if most == 0 or v.uses > most.uses
                                    most = v
                            }
                        }
                        i = i.next
                    }
                    c = c.next
                }
                if most == 0
                    break
                for k in 12 downto 10 {
                    if available & mask_bit(k) != 0 {
                        available &= mask_bit(k) ^ $ffff
                        used_mask |= mask_bit(k)
                        hoist_var[hoist_count] = most
                        hoist_reg[hoist_count] = k
                        hoist_count++
                        break
                    }
                }
                most.uses = 0
            }
        }
        return available
    }

    sub allocate(^^ir.Sub s) {
        uword available = ALL_REGS
        bool calls_leaf = false
        bool own_leaf = leaf_free[sub_index(s.name)] != 0
        leaf_count = 0
        leaf_many = false
        ^^ir.Chunk c = s.chunks
        ^^ir.Instr i
        ^^ir.Arg a
        long chunk_number = 0
        long index
        ; what is named where, and what the calls need
        while c != 0 {
            chunk_number++
            index = 0
            bool loops = false
            i = c.first
            while i != 0 {
                available &= reserved_by(i) ^ $ffff
                if leaf_call(i)
                    calls_leaf = true
                note_use(i.r1, chunk_number, index)
                note_use(i.r2, chunk_number, index)
                note_use(i.r3, chunk_number, index)
                a = i.args
                while a != 0 {
                    note_use(a.reg, chunk_number, index)
                    a = a.next
                }
                a = i.results
                while a != 0 {
                    note_use(a.reg, chunk_number, index)
                    a = a.next
                }
                if c.label != 0 and i.sym != 0 and i.mode != ir.M_CALL and strings.compare(i.sym, c.label) == 0
                    loops = true
                index++
                i = i.next
            }
            if loops {
                ; the chunk runs again from its label: what it names lives all through it
                i = c.first
                while i != 0 {
                    whole_chunk(i.r1, chunk_number, index)
                    whole_chunk(i.r2, chunk_number, index)
                    whole_chunk(i.r3, chunk_number, index)
                    i = i.next
                }
            }
            c = c.next
        }
        ; the variables, the most used first: an address into a2-a4 when that will do,
        ; anything else into a data register, of which two are left for the rest
        uword for_vars = available
        if calls_leaf {
            for_vars &= LEAF_FREE ^ $ffff
            ; (its own callers count on d2 to d4 coming back: it saves them for the leaf;
            ;  but not one that it gives a value back in, or that a call of its own changes
            ;  with its callers' knowledge: those are not in "available")
            used_mask |= LEAF_FREE & available
        }
        long left = mask_count(for_vars & $00ff) - 2
        if calls_leaf {
            ; (the three that a leaf may change serve the values between the calls)
            long spare = mask_count(available & LEAF_FREE)
            if spare > 2
                spare = 2
            left += spare
        }
        ^^ir.Var v
        ubyte k
        repeat {
            ^^ir.Var best = 0
            v = prog.vars
            while v != 0 {
                ; (a leaf's free registers cost nothing: there one mention is enough for an
                ;  argument that arrives in a register, which would go through memory otherwise)
                if v.stacklocal and v.plain and v.owner == s and v.hwreg == 0 and (v.uses > 1 or (own_leaf and v.uses == 1 and parameter_register(s, v) != 0)) {
                    if (left > 0 or (v.addressable and available & $1c00 != 0)) and (best == 0 or v.uses > best.uses)
                        best = v
                }
                v = v.next
            }
            if best == 0
                break
            if best.addressable and available & $1c00 != 0 {
                for k in 12 downto 10 {
                    if available & mask_bit(k) != 0 {
                        available &= mask_bit(k) ^ $ffff
                        used_mask |= mask_bit(k)
                        best.hwreg = k
                        break
                    }
                }
            }
            else {
                ubyte pick = 0
                if own_leaf {
                    for k in 2 to 4 {
                        if for_vars & mask_bit(k) != 0 {
                            pick = k
                            break
                        }
                    }
                }
                if pick == 0 {
                    for k in 7 downto 2 {
                        if for_vars & mask_bit(k) != 0 {
                            pick = k
                            break
                        }
                    }
                }
                if pick != 0 {
                    available &= mask_bit(pick) ^ $ffff
                    for_vars &= mask_bit(pick) ^ $ffff
                    used_mask |= mask_bit(pick)
                    best.hwreg = pick
                }
                left--
            }
        }
        available = hoist_arrays(s, available)
        ; the virtual registers, chunk by chunk
        chunk_number = 0
        c = s.chunks
        while c != 0 {
            chunk_number++
            index = 0
            free_mask = lsb(available)
            leaf_count = 0
            leaf_many = false
            if calls_leaf {
                i = c.first
                while i != 0 {
                    if leaf_call(i) {
                        if leaf_count < 32 {
                            leaf_at[leaf_count] = index
                            leaf_count++
                        }
                        else
                            leaf_many = true
                    }
                    index++
                    i = i.next
                }
                index = 0
            }
            i = c.first
            while i != 0 {
                when i.op {
                    ir.OP_LOADM -> {
                        share_register(i, s, chunk_number, index)
                        fold_load(i, c, chunk_number)
                    }
                    ir.OP_LOAD -> constant_register(i, chunk_number, index)
                    ir.OP_LSIGB, ir.OP_LSIGW -> share_copy(i, chunk_number, index)
                    ir.OP_EXT, ir.OP_EXTL -> {
                        share_wide(i, chunk_number, index)
                        widen_in_place(i, chunk_number, index)
                    }
                    ir.OP_LOADMZ -> share_wide_load(i, s, chunk_number, index)
                    ir.OP_LOADR -> {
                        if not sum_register(i, chunk_number, index)
                            share_copy(i, chunk_number, index)
                    }
                }
                take_register(i.r1, chunk_number, index)
                take_register(i.r2, chunk_number, index)
                take_register(i.r3, chunk_number, index)
                if i.r1 != 0 and i.r1 < cell_cap and use_home[i.r1] == chunk_number and use_first[i.r1] == index
                        and reg_of[i.r1] >= 2 and reg_of[i.r1] <= 7 and (i.type == ir.T_BYTE or i.type == ir.T_WORD) {
                    ; (a plain load of a byte or a word into a data register of its own)
                    if (i.op == ir.OP_LOADM or i.op == ir.OP_LOADX or i.op == ir.OP_LOADI) and ir.reg_type(i.r1) == i.type
                        def_instr[i.r1] = i
                }
                a = i.args
                while a != 0 {
                    take_register(a.reg, chunk_number, index)
                    a = a.next
                }
                if i.mode == ir.M_CALL {
                    ; the arguments are done with before the results come back:
                    ; a result may have the register of an argument that ends here
                    a = i.args
                    while a != 0 {
                        give_register(a.reg, chunk_number, index)
                        a = a.next
                    }
                }
                a = i.results
                while a != 0 {
                    take_register(a.reg, chunk_number, index)
                    a = a.next
                }
                give_register(i.r1, chunk_number, index)
                give_register(i.r2, chunk_number, index)
                give_register(i.r3, chunk_number, index)
                if i.mode != ir.M_CALL {
                    a = i.args
                    while a != 0 {
                        give_register(a.reg, chunk_number, index)
                        a = a.next
                    }
                }
                a = i.results
                while a != 0 {
                    give_register(a.reg, chunk_number, index)
                    a = a.next
                }
                index++
                i = i.next
            }
            c = c.next
        }
    }

    ; Does the instruction only read its first register?  (Everything else writes it.)
    sub reads_first(ubyte opcode) -> bool {
        when opcode {
            ir.OP_STOREM, ir.OP_STOREX, ir.OP_STOREI, ir.OP_STOREHR, ir.OP_PUSH, ir.OP_RETURNR, ir.OP_CMP, ir.OP_CMPI,
            ir.OP_BGT, ir.OP_BGTR, ir.OP_BLT, ir.OP_BGTS, ir.OP_BGTSR, ir.OP_BLTS, ir.OP_BGE, ir.OP_BGER, ir.OP_BLE,
            ir.OP_BGES, ir.OP_BGESR, ir.OP_BLES, ir.OP_ADDM, ir.OP_SUBM, ir.OP_MULM, ir.OP_MULSM, ir.OP_DIVM, ir.OP_DIVSM,
            ir.OP_ANDM, ir.OP_ORM, ir.OP_XORM, ir.OP_ASRNM, ir.OP_LSRNM, ir.OP_LSLNM, ir.OP_JUMPI, ir.OP_CALLI -> return true
        }
        return false
    }

    ; From the instruction after i (at index) to the last mention of r: is r
    ; only read, and do the variable v and the virtual register src (either may
    ; be 0) keep their values?  With address set, r may only be used as an
    ; address (through it, or copied on); with constant set, only where a number
    ; can stand.
    sub stays(^^ir.Instr i, long index, uword r, ^^ir.Var v, uword src, bool address, bool constant) -> bool {
        ^^ir.Instr j = i.next
        long k = index + 1
        ^^ir.Arg a
        while j != 0 and k <= use_last[r] {
            if v != 0 and j.sym != 0 and j.mode != ir.M_CALL and j.op != ir.OP_LOADM and j.op != ir.OP_LOADMZ {
                if var_of(j.sym) == v
                    return false
            }
            if j.r1 == r and (address or not reads_first(j.op))
                return false
            if src != 0 and ((j.r1 == src and not reads_first(j.op)) or (j.r2 == src and (j.op == ir.OP_DIVMODR or j.op == ir.OP_SDIVMODR)))
                return false
            if constant and j.r1 == r {
                when j.op {
                    ir.OP_STOREM, ir.OP_STOREX, ir.OP_STOREI, ir.OP_STOREHR, ir.OP_PUSH, ir.OP_RETURNR,
                    ir.OP_ADDM, ir.OP_SUBM, ir.OP_MULM, ir.OP_MULSM, ir.OP_DIVM, ir.OP_DIVSM,
                    ir.OP_ANDM, ir.OP_ORM, ir.OP_XORM, ir.OP_ASRNM, ir.OP_LSRNM, ir.OP_LSLNM -> {
                    }
                    else -> return false
                }
            }
            if j.r2 == r {
                if (j.op == ir.OP_DIVMODR or j.op == ir.OP_SDIVMODR)
                    return false
                if address and j.op != ir.OP_LOADI and j.op != ir.OP_STOREI and j.op != ir.OP_STOREZI and j.op != ir.OP_LOADR
                    return false
                if address and j.type == ir.T_FLOAT
                    return false
                if constant and (j.op == ir.OP_MSIGB or j.op == ir.OP_MSIGW)
                    return false
            }
            if j.r3 == r and address
                return false
            a = j.args
            while a != 0 {
                if a.reg == r and address
                    return false
                a = a.next
            }
            a = j.results
            while a != 0 {
                if a.reg == r or (src != 0 and a.reg == src)
                    return false
                a = a.next
            }
            j = j.next
            k++
        }
        return true
    }

    ; is x written by instruction j (x a virtual register; its variable, when it shares one's register)
    sub changed_by(^^ir.Instr j, uword x) -> bool {
        if (j.r1 == x and not reads_first(j.op)) or (j.r2 == x and (j.op == ir.OP_DIVMODR or j.op == ir.OP_SDIVMODR))
            return true
        ^^ir.Arg a = j.results
        while a != 0 {
            if a.reg == x
                return true
            a = a.next
        }
        if x < cell_cap and use_home[x] == -2 and root_var[x] != 0 and reg_of[x] != IS_CONSTANT and reg_of[x] != IS_SUM {
            if j.sym != 0 and j.mode != ir.M_CALL and j.op != ir.OP_LOADM and j.op != ir.OP_LOADMZ {
                if var_of(j.sym) == root_var[x]
                    return true
            }
        }
        return false
    }

    ; "copy the base; add the index; use the sum as an address": when the sum is
    ; used for nothing else, the 68000 forms it in the addressing mode,
    ; offset(base,index.l), and neither the copy nor the addition is written.
    ; i is the copy, at this index of the chunk.
    sub sum_register(^^ir.Instr i, long chunk_number, long index) -> bool {
        uword r = i.r1
        ^^ir.Instr add = i.next
        if not starts_here(r, chunk_number, index) or add == 0 or add.op != ir.OP_ADDR or add.r1 != r
            return false
        uword br = i.r2
        uword xr = add.r2
        if br == 0 or xr == 0 or br == r or xr == r or br >= cell_cap or xr >= cell_cap
            return false
        if (i.type != ir.T_POINTER and i.type != ir.T_LONG) or (add.type != ir.T_POINTER and add.type != ir.T_LONG)
            return false
        if reg_of[br] == IS_SUM or reg_of[xr] == IS_SUM or ir.reg_type(xr) == ir.T_FLOAT or ir.reg_type(br) == ir.T_FLOAT
            return false
        if reg_of[br] == IS_MEM or reg_of[xr] == IS_MEM
            return false
        ^^ir.Instr j = add.next
        long k = index + 2
        ^^ir.Arg a
        bool used = false
        while j != 0 and k <= use_last[r] {
            if j.r1 == r or j.r3 == r
                return false
            if j.r2 == r {
                if j.op != ir.OP_LOADI and j.op != ir.OP_STOREI and j.op != ir.OP_STOREZI
                    return false
                if j.type == ir.T_FLOAT or j.offset < -128 or j.offset > 127
                    return false
                used = true
            }
            a = j.args
            while a != 0 {
                if a.reg == r
                    return false
                a = a.next
            }
            a = j.results
            while a != 0 {
                if a.reg == r
                    return false
                a = a.next
            }
            ; base and index must still be what they were when the sum is used
            ; (an instruction that uses the sum may change them: it reads first)
            if k < use_last[r] and (changed_by(j, br) or changed_by(j, xr))
                return false
            j = j.next
            k++
        }
        if not used
            return false
        ; base and index keep their registers until then (which must not take one that
        ; a leaf may change across a call of such a leaf)
        if use_home[br] == chunk_number and use_last[br] < use_last[r] {
            if reg_of[br] >= 2 and reg_of[br] <= 4 and spans_leaf(use_first[br], use_last[r])
                return false
        }
        if use_home[xr] == chunk_number and use_last[xr] < use_last[r] {
            if reg_of[xr] >= 2 and reg_of[xr] <= 4 and spans_leaf(use_first[xr], use_last[r])
                return false
        }
        if use_home[br] == chunk_number and use_last[br] < use_last[r]
            use_last[br] = use_last[r]
        if use_home[xr] == chunk_number and use_last[xr] < use_last[r]
            use_last[xr] = use_last[r]
        reg_of[r] = IS_SUM
        sum_base[r] = br
        sum_index[r] = xr
        use_home[r] = -2
        return true
    }

    sub starts_here(uword r, long chunk_number, long index) -> bool {
        return r != 0 and r < cell_cap and reg_of[r] == 0 and use_home[r] == chunk_number and use_first[r] == index
            and ir.reg_type(r) != ir.T_FLOAT
    }

    ; A virtual register that is loaded from a variable which lives in a CPU
    ; register is that register, as long as neither changes while it is in use:
    ; the load i (at this index of the chunk) then costs nothing.  For a pointer
    ; variable in an address register only when the copy is used as an address.
    sub share_register(^^ir.Instr i, ^^ir.Sub s, long chunk_number, long index) {
        uword r = i.r1
        if not starts_here(r, chunk_number, index) or i.sym == 0
            return
        ^^ir.Var v = var_of(i.sym)
        if v == 0 or not v.stacklocal or v.owner != s or v.hwreg == 0 or v.hwreg == STATIC_HOME
            return
        if not stays(i, index, r, v, 0, v.hwreg >= 10, false) {
            if v.hwreg < 10 and updates(i, index, r, v, chunk_number) {
                ; "load the variable, work on it, store it back": worked on where it is
                reg_of[r] = v.hwreg
                root_var[r] = 0
                use_home[r] = -2
            }
            return
        }
        reg_of[r] = v.hwreg
        root_var[r] = v
        use_home[r] = -2            ; (not one of the pool's: nothing is given back for it)
        shared_until(v, chunk_number, use_last[r])
    }

    ; a variable in a register remembers how long a virtual register shares it
    ; (in fields that are free once it has its register: uses is the chunk, zpaddr the index)
    sub shared_until(^^ir.Var v, long chunk_number, long last) {
        if v.uses != chunk_number {
            v.uses = chunk_number
            v.zpaddr = last
        }
        else if v.zpaddr < last
            v.zpaddr = last
    }

    ; Is r, loaded from v by instruction i, stored back to v by its last
    ; mention, with nothing else naming v in between and nothing sharing v's
    ; register any more?
    sub updates(^^ir.Instr i, long index, uword r, ^^ir.Var v, long chunk_number) -> bool {
        if v.uses == chunk_number and v.zpaddr > index
            return false
        ^^ir.Instr j = i.next
        long k = index + 1
        ^^ir.Arg a
        while j != 0 and k < use_last[r] {
            if j.sym != 0 and j.mode != ir.M_CALL {
                if var_of(j.sym) == v
                    return false
            }
            a = j.results
            while a != 0 {
                if a.reg == r
                    return false
                a = a.next
            }
            if j.r2 == r and (j.op == ir.OP_DIVMODR or j.op == ir.OP_SDIVMODR)
                return false
            if j.type == ir.T_FLOAT and (j.r1 == r or j.r2 == r)
                return false
            j = j.next
            k++
        }
        if j == 0 or k != use_last[r] or j.op != ir.OP_STOREM or j.r1 != r or j.sym == 0
            return false
        return var_of(j.sym) == v and j.offset == 0 and type_size(j.type) == element_size(v.typestr)
    }

    ; A virtual register that is loaded with a number or an address and never
    ; changed is that number wherever it is used; the load is not written.
    sub constant_register(^^ir.Instr i, long chunk_number, long index) {
        uword r = i.r1
        if not starts_here(r, chunk_number, index) or i.type == ir.T_FLOAT
            return
        if not stays(i, index, r, 0, 0, false, true)
            return
        reg_of[r] = IS_CONSTANT
        const_of[r] = i
        use_home[r] = -2
    }

    ; A copy of a value in a data register (the whole of it, or its low byte
    ; or word) is that register too, while neither changes.
    sub share_copy(^^ir.Instr i, long chunk_number, long index) {
        uword r = i.r1
        uword src = i.r2
        if not starts_here(r, chunk_number, index) or src == 0 or src >= cell_cap or reg_of[src] < 2 or reg_of[src] > 7
            return
        if use_home[src] == -2 {
            ; the source shares a variable's register
            ^^ir.Var v = root_var[src]
            if v == 0 or not stays(i, index, r, v, 0, false, false)
                return
            root_var[r] = v
            shared_until(v, chunk_number, use_last[r])
        }
        else {
            ; the source is in a register of its own, which it keeps until the copy is done with
            if use_home[src] != chunk_number or not stays(i, index, r, 0, src, false, false)
                return
            if use_last[src] < use_last[r] {
                ; (not when that keeps the value, in a register that a leaf may change, across a call of one)
                if LEAF_FREE & mask_bit(reg_of[src]) != 0 and spans_leaf(use_first[src], use_last[r])
                    return
                use_last[src] = use_last[r]
            }
            root_var[r] = 0
        }
        reg_of[r] = reg_of[src]
        use_home[r] = -2
    }

    ; A byte variable in a data register has zeros above it there (see "clean" at
    ; line_done), so the same value made wider, with zeros above, is that register
    ; too, while the variable does not change: an index needs no instruction.
    sub share_wide(^^ir.Instr i, long chunk_number, long index) {
        uword r = i.r1
        uword src = i.r2
        if not clean_on or (i.type != ir.T_BYTE and i.type != ir.T_WORD)
            return
        if not starts_here(r, chunk_number, index) or src == 0 or src >= cell_cap or reg_of[src] < 2 or reg_of[src] > 7
            return
        if use_home[src] != -2 {
            share_wide_own(i, chunk_number, index)
            return
        }
        if i.type != ir.T_BYTE
            return
        ^^ir.Var v = root_var[src]
        if v == 0 or v.hwreg != reg_of[src] or element_size(v.typestr) != 1 or not stays(i, index, r, v, 0, false, false)
            return
        root_var[r] = v
        shared_until(v, chunk_number, use_last[r])
        reg_of[r] = reg_of[src]
        use_home[r] = -2
    }

    ; "Load a variable; use the value once, in the next instruction, as the operand
    ; that an instruction of the 68000 can take from memory": the value is the variable
    ; there, and neither a register nor the load is needed.  The next instruction is an
    ; addition, subtraction, and, or, or a comparison with a branch, of the load's size.
    sub fold_load(^^ir.Instr i, ^^ir.Chunk c, long chunk_number) {
        uword r = i.r1
        ^^ir.Instr j = i.next
        if r == 0 or r >= cell_cap or reg_of[r] != 0 or use_home[r] != chunk_number or j == 0
            return
        if i.type != ir.T_BYTE and i.type != ir.T_WORD and i.type != ir.T_LONG
            return
        if j.type != i.type or ir.reg_type(r) != i.type or j.r3 == r or j.args != 0 or j.results != 0 or j.r1 == j.r2
            return
        when j.op {
            ir.OP_ADDR, ir.OP_SUBR, ir.OP_ANDR, ir.OP_ORR -> {
                if j.r2 != r or j.r1 >= cell_cap or reg_of[j.r1] == IS_SUM or reg_of[j.r1] == IS_MEM or reg_of[j.r1] == IS_CONSTANT
                    return
            }
            ir.OP_BGTR, ir.OP_BGER, ir.OP_BGTSR, ir.OP_BGESR -> {
                if j.r1 != r and j.r2 != r
                    return
                uword other = j.r1
                if other == r
                    other = j.r2
                if other >= cell_cap or reg_of[other] == IS_MEM
                    return
            }
            else -> return
        }
        ; nothing else in the chunk names it
        long mentions = 0
        ^^ir.Instr k = c.first
        ^^ir.Arg a
        while k != 0 {
            if k.r1 == r
                mentions++
            if k.r2 == r
                mentions++
            if k.r3 == r
                mentions++
            a = k.args
            while a != 0 {
                if a.reg == r
                    mentions++
                a = a.next
            }
            a = k.results
            while a != 0 {
                if a.reg == r
                    mentions++
                a = a.next
            }
            k = k.next
        }
        if mentions != 2
            return
        reg_of[r] = IS_MEM
        const_of[r] = i
        use_home[r] = -2
        root_var[r] = 0
    }

    ; A value in a data register of its own that is made wider and not used after
    ; that, when no register is free for the wider value (it would live in memory, and
    ; so would what is done with it): the wider value takes the register over, and
    ; the bits above the narrow one are cleared there.
    sub widen_in_place(^^ir.Instr i, long chunk_number, long index) {
        uword r = i.r1
        uword src = i.r2
        if i.type != ir.T_BYTE and i.type != ir.T_WORD
            return
        if not starts_here(r, chunk_number, index) or src == 0 or src >= cell_cap or reg_of[src] < 2 or reg_of[src] > 7
            return
        if use_home[src] != chunk_number or use_last[src] != index or ir.reg_type(src) != i.type
            return
        bool across = (leaf_count != 0 or leaf_many) and spans_leaf(index, use_last[r])
        ubyte usable = free_mask
        if across
            usable &= lsb(LEAF_FREE) ^ 255
        if usable != 0
            return                  ; (it gets a register of its own: two short instructions)
        if across and LEAF_FREE & mask_bit(reg_of[src]) != 0
            return
        reg_of[r] = reg_of[src]
        born[r] = 3
        use_home[src] = -2
        root_var[src] = 0
    }

    ; The same for a value in a data register of its own that a plain load put there
    ; (or a widening that cost nothing): the register is cleared before the load, and
    ; from the load to the widening only the value's own size is written to it (which
    ; clean_check sees to), so the wider value is the register as it is.  When the
    ; narrow value is not used after that, the wider one takes the register over;
    ; otherwise the two share it while neither changes.
    sub share_wide_own(^^ir.Instr i, long chunk_number, long index) {
        uword r = i.r1
        uword src = i.r2
        if use_home[src] != chunk_number or ir.reg_type(src) != i.type
            return
        if def_instr[src] == 0 and born[src] != 2
            return
        bool takes_over = use_last[src] == index
        if not takes_over {
            if not stays(i, index, r, 0, src, false, false)
                return
            if use_last[src] < use_last[r] {
                if LEAF_FREE & mask_bit(reg_of[src]) != 0 and spans_leaf(use_first[src], use_last[r])
                    return
            }
        }
        else if LEAF_FREE & mask_bit(reg_of[src]) != 0 and spans_leaf(index, use_last[r])
            return
        if born[src] == 0
            born[src] = 1
        clean_to[src] = index
        reg_of[r] = reg_of[src]
        born[r] = 2
        if takes_over {
            ; (the register is r's from here on: it is given back at r's last mention)
            use_home[src] = -2
            root_var[src] = 0
        }
        else {
            if use_last[src] < use_last[r]
                use_last[src] = use_last[r]
            use_home[r] = -2
            root_var[r] = 0
        }
    }

    ; (the same for "a byte variable into a word register, zeros above")
    sub share_wide_load(^^ir.Instr i, ^^ir.Sub s, long chunk_number, long index) {
        uword r = i.r1
        if not clean_on or not starts_here(r, chunk_number, index) or i.sym == 0 or i.offset != 0
            return
        ^^ir.Var v = var_of(i.sym)
        if v == 0 or not v.stacklocal or v.owner != s or v.hwreg < 2 or v.hwreg > 7 or element_size(v.typestr) != 1
            return
        if not stays(i, index, r, v, 0, false, false)
            return
        reg_of[r] = v.hwreg
        root_var[r] = v
        use_home[r] = -2
        shared_until(v, chunk_number, use_last[r])
    }

    sub whole_chunk(uword r, long chunk_number, long length) {
        if r == 0 or r >= cell_cap or use_home[r] != chunk_number
            return
        use_first[r] = 0
        use_last[r] = length
    }

    ; ---- variables in the frame ----
    ;
    ; The names of variables and subroutines are found through the string table:
    ; a symbol's stamp says that its extra field is ours, the number of the
    ; variable (from 1) or minus the number of the subroutine.

    const long OURS = 68000
    ^^pointer var_table = 0
    ^^pointer sub_table = 0

    sub var_of(^^ubyte name) -> ^^ir.Var {
        ^^strtab.Sym s = strtab.intern_sym(name, buf.cstr_len(name) as uword)
        if s.stamp != OURS or s.extra <= 0
            return 0
        return var_table[s.extra]
    }

    sub sub_of(^^ubyte name, long length) -> ^^ir.Sub {
        ^^strtab.Sym s = strtab.intern_sym(name, length as uword)
        if s.stamp != OURS or s.extra >= 0
            return 0
        return sub_table[0 - s.extra]
    }

    ; the subroutine a variable's name is in: the longest part before a dot that is one
    sub owner_of(^^ubyte name) -> ^^ir.Sub {
        long i = buf.cstr_len(name)
        while i > 0 {
            i--
            if name[i] == '.' {
                ^^ir.Sub s = sub_of(name, i)
                if s != 0
                    return s
            }
        }
        return 0
    }

    sub name_char(ubyte c) -> bool {
        return (c >= 'a' and c <= 'z') or (c >= 'A' and c <= 'Z') or (c >= '0' and c <= '9') or c == '_' or c == '.'
    }

    ; a variable that assembly text names stays where the text expects it
    sub names_in_assembly(^^ubyte text, long length) {
        if text == 0
            return
        long p = 0
        while p < length {
            if name_char(text[p]) {
                long q = p
                while q < length and name_char(text[q])
                    q++
                ^^strtab.Sym s = strtab.intern_sym(text + p, (q - p) as uword)
                if s.stamp == OURS and s.extra > 0 {
                    ^^ir.Var v = var_table[s.extra]
                    v.stacklocal = false
                }
                else if s.stamp == OURS and s.extra < 0
                    escaped[0 - s.extra] = 1    ; (a subroutine that assembly names: see find_reentered)
                p = q
            }
            else
                p++
        }
    }

    ; Which chunks of a subroutine are inside a loop: those from the chunk that a
    ; branch goes back to, to the chunk with the branch.  A mention there counts for
    ; LOOP_WEIGHT mentions when the registers are given out.
    ^^ubyte loop_of = 0             ; per chunk of the subroutine (from 0): 1 inside a loop
    long loop_cap = 0
    const long LOOP_WEIGHT = 8

    sub loop_marks(^^ir.Sub s) {
        long n = 0
        ^^ir.Chunk c = s.chunks
        while c != 0 {
            n++
            c = c.next
        }
        if n + 1 > loop_cap {
            loop_of = mem.grow(loop_of, loop_cap, n + 64)
            loop_cap = n + 64
        }
        long k
        for k in 0 to n
            loop_of[k] = 0
        long j = 0
        c = s.chunks
        while c != 0 {
            ^^ir.Instr i = c.first
            while i != 0 {
                if i.sym != 0 and (i.mode == ir.M_T or i.mode == ir.M_RIT or i.mode == ir.M_RRT) {
                    ; a branch: back to a chunk before this one, or to this one?
                    ^^ir.Chunk b = s.chunks
                    k = 0
                    while b != 0 and k <= j {
                        if b.label != 0 and strings.compare(b.label, i.sym) == 0 {
                            while k <= j {
                                loop_of[k] = 1
                                k++
                            }
                            break
                        }
                        k++
                        b = b.next
                    }
                }
                i = i.next
            }
            j++
            c = c.next
        }
    }

    sub static_use(^^ir.Instr i, ^^ir.Sub s, long weight) {
        if i.sym == 0
            return
        ^^ir.Var v = var_of(i.sym)
        if v == 0 or not v.stacklocal
            return
        ; a symbol as a value is its address; a use from elsewhere shares it
        if i.mode == ir.M_RI or i.mode == ir.M_I or i.mode == ir.M_RRI or v.owner != s
            v.stacklocal = false
        ; for a CPU register: only ever used whole, and not a float
        v.uses += weight
        if i.offset != 0 or i.type == ir.T_FLOAT or type_size(i.type) != element_size(v.typestr)
                or i.op == ir.OP_LOADX or i.op == ir.OP_STOREX or i.op == ir.OP_STOREZX
            v.plain = false
        when i.op {
            ir.OP_LOADM, ir.OP_STOREM, ir.OP_STOREZM, ir.OP_STOREIM, ir.OP_INCM, ir.OP_DECM,
            ir.OP_ADDM, ir.OP_SUBM, ir.OP_ADDIM, ir.OP_SUBIM -> {
            }
            else -> v.addressable = false
        }
    }

    sub mark_frame_variables() {
        long nvars = 0
        long nsubs = 0
        ^^ir.Var v = prog.vars
        while v != 0 {
            nvars++
            v = v.next
        }
        ^^ir.Block bl = prog.blocks
        ^^ir.Sub s
        while bl != 0 {
            s = bl.subs
            while s != 0 {
                nsubs++
                s = s.next
            }
            bl = bl.next
        }
        var_table = mem.alloc((nvars + 1) * sizeof(pointer))
        sub_table = mem.alloc((nsubs + 1) * sizeof(pointer))
        sub_count = nsubs
        escaped = mem.alloc(nsubs + 2)
        reentered = mem.alloc(nsubs + 2)
        leaf_free = mem.alloc(nsubs + 2)
        long zk
        for zk in 0 to nsubs + 1 {
            escaped[zk] = 0
            reentered[zk] = 0
            leaf_free[zk] = 0
        }
        ^^strtab.Sym sy
        long k = 0
        bl = prog.blocks
        while bl != 0 {
            s = bl.subs
            while s != 0 {
                k++
                sub_table[k] = s
                sy = strtab.intern_sym(s.name, buf.cstr_len(s.name) as uword)
                sy.stamp = OURS
                sy.extra = 0 - k
                s = s.next
            }
            bl = bl.next
        }
        k = 0
        v = prog.vars
        while v != 0 {
            k++
            var_table[k] = v
            v.stacklocal = false
            v.owner = 0
            sy = strtab.intern_sym(v.name, buf.cstr_len(v.name) as uword)
            if sy.stamp != OURS {
                sy.stamp = OURS
                sy.extra = k
                if v.kind == ir.V_VAR and not v.shared and not v.dirty and v.align == 0 and array_length(v.typestr) == 0 and element_size(v.typestr) <= 8 and not v.split {
                    ^^ir.Sub owner = owner_of(v.name)
                    if owner != 0 and not owner.is_asm and not has_assembly(owner.chunks) {
                        v.owner = owner
                        v.stacklocal = true
                        v.plain = not is_float(v.typestr)
                        v.addressable = starts_with(v.typestr, "pointer") or v.typestr[0] == '^'
                        v.hwreg = 0
                        v.uses = 0
                    }
                }
            }
            v = v.next
        }
        ; what takes a variable out again
        ^^ir.Chunk c
        ^^ir.Instr i
        bl = prog.blocks
        while bl != 0 {
            c = bl.chunks
            while c != 0 {
                if c.kind == ir.C_ASM
                    names_in_assembly(c.text, c.textlen)
                c = c.next
            }
            s = bl.subs
            while s != 0 {
                names_in_assembly(s.asmtext, s.asmlen)
                loop_marks(s)
                long cn = 0
                c = s.chunks
                while c != 0 {
                    if c.kind == ir.C_ASM
                        names_in_assembly(c.text, c.textlen)
                    long weight = 1
                    if loop_of[cn] != 0
                        weight = LOOP_WEIGHT
                    i = c.first
                    while i != 0 {
                        static_use(i, s, weight)
                        i = i.next
                    }
                    cn++
                    c = c.next
                }
                s = s.next
            }
            bl = bl.next
        }
        if prog.initglobals != 0 {
            i = prog.initglobals.first
            while i != 0 {
                static_use(i, 0, 1)
                i = i.next
            }
        }
        ; and an address in an initializer
        v = prog.vars
        while v != 0 {
            if v.init != 0 {
                long p = 0
                while v.init[p] != 0 {
                    if v.init[p] == '@' {
                        long q = p + 1
                        while v.init[q] != 0 and v.init[q] != ','
                            q++
                        names_in_assembly(v.init + p + 1, q - p - 1)
                        p = q
                    }
                    else
                        p++
                }
            }
            v = v.next
        }
    }

    ; ---- subroutines that need no frame ----
    ;
    ; The frame is there so that a subroutine that runs a second time while its first
    ; run is not over (it calls itself, or something it calls does) has its variables
    ; twice.  A subroutine of which that cannot happen keeps them in memory under their
    ; names, where the caller puts the arguments anyway, and its cells in the static
    ; area: no link and unlk, and an argument is used where it arrived.
    ;
    ; It can happen when the subroutine is reached again along the calls that start
    ; in it.  A call of an assembly routine, a call through a pointer and a call of
    ; something unknown count as a call of every "escaped" subroutine: one that
    ; assembly text names or whose address is taken.

    long sub_count = 0
    ^^ubyte escaped = 0             ; per subroutine (from 1)
    ^^ubyte reentered = 0           ; per subroutine: 1 when it may run again while it runs
    const ubyte STATIC_HOME = 200   ; a variable's hwreg: in memory under its name

    ; A subroutine that calls nothing (a leaf), and that only the program's own
    ; subroutines call by name, uses d2, d3 and d4 without saving them: a short
    ; routine then saves nothing at all.  Its callers know (leaf_call): they keep
    ; no variable in those three, and no value there across such a call.
    ^^ubyte leaf_free = 0           ; per subroutine: 1 when it is such a leaf
    const uword LEAF_FREE = %00011100

    sub sub_index(^^ubyte name) -> long {
        if name == 0
            return 0
        ^^strtab.Sym s = strtab.intern_sym(name, buf.cstr_len(name) as uword)
        if s.stamp != OURS or s.extra >= 0
            return 0
        return 0 - s.extra
    }

    ^^long edge_list = 0
    long edge_len = 0
    long edge_cap = 0

    sub add_edge(long t) {
        if edge_len >= edge_cap {
            edge_list = mem.grow(edge_list, edge_cap * 4, (edge_cap + 1024) * 4)
            edge_cap += 1024
        }
        edge_list[edge_len] = t
        edge_len++
    }

    long leaf_seen = 0

    sub hex_number_dec(^^ubyte text) -> long {
        long n = 0
        long k = 0
        while text[k] >= '0' and text[k] <= '9' {
            n = n * 10 + (text[k] - '0')
            k++
        }
        return n
    }

    ^^ubyte jumped_into = 0         ; per subroutine: another one jumps into it

    sub find_leaves() {
        ^^ir.Sub s
        ^^ir.Chunk c
        ^^ir.Instr i
        long k
        ; the leaves: no call of any kind, no jump out, not named by assembly, no
        ; address taken, not jumped into
        if io_platform.env("P8P8_NOREGS") == 0 and io_platform.env("P8P8_SAVEALL") == 0 {
            for k in 1 to sub_count {
                s = sub_table[k]
                if s.is_asm or has_assembly(s.chunks) or escaped[k] != 0 or jumped_into[k] != 0
                    continue
                if strings.compare(s.name, "p8b_main.p8s_start") == 0
                    continue
                bool calls = false
                c = s.chunks
                while c != 0 and not calls {
                    i = c.first
                    while i != 0 {
                        if i.mode == ir.M_CALL or i.op == ir.OP_CALLI or i.op == ir.OP_JUMPI or i.op == ir.OP_CALLFAR or i.op == ir.OP_CALLFARVB or i.op == ir.OP_SYSCALL
                            calls = true
                        else if i.sym != 0 and i.mode == ir.M_T and sub_index(i.sym) != 0
                            calls = true
                        i = i.next
                    }
                    c = c.next
                }
                if not calls {
                    leaf_free[k] = 1
                    ; (for finding a subroutine that goes wrong with it: P8P8_LEAFMAX=n makes
                    ;  only the first n leaves free, and P8P8_LEAFLOG lists them)
                    leaf_seen++
                    ^^ubyte lm = io_platform.env("P8P8_LEAFMAX")
                    if lm != 0 and leaf_seen > hex_number_dec(lm)
                        leaf_free[k] = 0
                    else if io_platform.env("P8P8_LEAFLOG") != 0 {
                        out.err()
                        out.puts(s.name)
                        out.nl()
                    }
                }
            }
        }
    }

    sub find_reentered() {
        if sub_count == 0
            return
        ; who calls whom: for each subroutine its list in edges (numbers; 0 is "every
        ; escaped one"), from edge_start[k] to edge_start[k + 1]
        ^^long edge_start = mem.alloc((sub_count + 3) * 4)
        jumped_into = mem.alloc(sub_count + 2)
        long jk
        for jk in 0 to sub_count + 1
            jumped_into[jk] = 0
        edge_len = 0
        ^^ir.Sub s
        ^^ir.Chunk c
        ^^ir.Instr i
        long k
        long t
        for k in 1 to sub_count {
            edge_start[k] = edge_len
            s = sub_table[k]
            if s.is_asm
                continue
            if has_assembly(s.chunks)
                add_edge(0)
            c = s.chunks
            while c != 0 {
                i = c.first
                while i != 0 {
                    if i.op == ir.OP_CALLI or i.op == ir.OP_JUMPI or i.op == ir.OP_CALLFAR or i.op == ir.OP_CALLFARVB
                        add_edge(0)
                    else if i.sym != 0 {
                        t = sub_index(i.sym)
                        if i.op == ir.OP_CALL {
                            if t == 0
                                add_edge(0)
                            else {
                                ^^ir.Sub callee = sub_table[t]
                                if callee.is_asm or has_assembly(callee.chunks)
                                    add_edge(0)
                                else
                                    add_edge(t)
                            }
                        }
                        else if t != 0 {
                            if i.mode == ir.M_T {
                                add_edge(t)      ; a jump into another subroutine
                                if t != k
                                    jumped_into[t] = 1
                            }
                            else if i.mode != ir.M_CALL
                                escaped[t] = 1              ; its address is taken
                        }
                    }
                    i = i.next
                }
                c = c.next
            }
        }
        edge_start[sub_count + 1] = edge_len
        find_leaves()
        ^^long edge = edge_list
        ^^long seen = mem.alloc((sub_count + 2) * 4)
        ^^long todo = mem.alloc((sub_count + 2) * 4)
        for k in 0 to sub_count + 1
            seen[k] = 0
        long start
        for start in 1 to sub_count {
            s = sub_table[start]
            if s.is_asm
                continue
            long depth = 0
            bool all_escaped = false
            todo[0] = start
            depth = 1
            bool again = false
            while depth > 0 and not again {
                depth--
                long from = todo[depth]
                long e = edge_start[from]
                while e < edge_start[from + 1] {
                    t = edge[e]
                    if t == 0 {
                        if not all_escaped {
                            all_escaped = true
                            for k in 1 to sub_count {
                                if escaped[k] != 0 {
                                    if k == start
                                        again = true
                                    else if seen[k] != start {
                                        seen[k] = start
                                        todo[depth] = k
                                        depth++
                                    }
                                }
                            }
                        }
                    }
                    else if t == start
                        again = true
                    else if seen[t] != start {
                        seen[t] = start
                        todo[depth] = t
                        depth++
                    }
                    e++
                }
            }
            if again
                reentered[start] = 1
        }
    }

    ; the frame places of a subroutine's own variables
    sub place_variables(^^ir.Sub s) {
        ^^ir.Var v = prog.vars
        while v != 0 {
            if v.stacklocal and v.owner == s and v.hwreg == 0 {
                long size = element_size(v.typestr)
                if size > 1 and frame_size & 1 != 0
                    frame_size++
                frame_size += size
                v.zpaddr = frame_size
            }
            v = v.next
        }
    }

    ; the arguments, from the static parameters where the caller put them
    ; a variable in memory under its name (with a 16-bit address where the target has those)
    sub put_static(^^ubyte name, long offset) {
        if near
            putc('(')
        put(name)
        if offset != 0 {
            putc('+')
            putn(offset)
        }
        if near
            put(").w")
    }

    sub take_parameters(^^ir.Sub s) {
        ^^ir.Param p = s.params
        while p != 0 {
            ^^ir.Var v = var_of(p.name)
            if v != 0 and v.stacklocal and v.owner == s {
                long size = element_size(v.typestr)
                ubyte arrives = 0
                if size != 8
                    arrives = parameter_register(s, v)
                if v.hwreg == STATIC_HOME {
                    ; it stays where the caller put it; from a register it goes there
                    if arrives != 0 {
                        when size {
                            1 -> put("    move.b  d")
                            2 -> put("    move.w  d")
                            else -> put("    move.l  d")
                        }
                        putn(arrives - 1)
                        comma()
                        put_static(v.name, 0)
                        nl()
                    }
                }
                else if size == 8 {
                    put("    move.l  ")
                    put_static(v.name, 0)
                    comma()
                    putn(0 - v.zpaddr)
                    raw(fp_ind)
                    put("    move.l  ")
                    put_static(v.name, 4)
                    comma()
                    putn(4 - v.zpaddr)
                    raw(fp_ind)
                }
                else {
                    when size {
                        1 -> put("    move.b  ")
                        2 -> put("    move.w  ")
                        else -> put("    move.l  ")
                    }
                    if arrives != 0 {
                        putc('d')
                        putn(arrives - 1)
                    }
                    else
                        put_static(v.name, 0)
                    comma()
                    if v.hwreg >= 10 {
                        putc('a')
                        putn(v.hwreg - 8)
                        nl()
                    }
                    else if v.hwreg != 0 {
                        putc('d')
                        putn(v.hwreg)
                        nl()
                    }
                    else {
                        putn(0 - v.zpaddr)
                        raw(fp_ind)
                    }
                }
            }
            p = p.next
        }
    }

    sub subroutine(^^ir.Sub s) {
        cursub = s
        nl()
        if s.is_asm {
            ; an assembly routine: its text, unless it is put in place of every call
            if s.is_inline or s.asmtext == 0 or s.asm_is_ir {
                cursub = 0
                return
            }
            raw("    even")
            label(s.name)
            asm_text(s.asmtext, s.asmlen)
            cursub = 0
            return
        }
        put("; ---- Subroutine: ")
        put(s.name)
        raw(" ----")
        raw("    even")
        label(s.name)
        if strings.compare(s.name, "p8b_main.p8s_start") == 0
            ins("jsr  run_global_inits")
        long body = o.len
        long errors_before = errors
        repeat {
            clean_broken = 0
            enter(s.chunks, not has_assembly(s.chunks))
            emit_chunk = 0
            ^^ir.Chunk c = s.chunks
            while c != 0 {
                emit_chunk++
                if c.label != 0 and strings.compare(c.label, s.name) != 0
                    label(c.label)
                if c.kind == ir.C_ASM
                    asm_text(c.text, c.textlen)
                else
                    chunk_code(c)
                c = c.next
            }
            if clean_broken == 0 or not clean_on
                break
            ; an instruction wrote more than a byte to a register that share_wide counted
            ; on: the subroutine again, without that
            if io_platform.env("P8P8_CLEANLOG") != 0 {
                out.err()
                out.puts("68000: written again without clean byte registers: ")
                out.puts(s.name)
                out.nl()
            }
            o.len = body
            line_reset()
            errors = errors_before
            ^^ir.Var rv = prog.vars
            while rv != 0 {
                if rv.owner == s and rv.stacklocal
                    rv.hwreg = 0
                rv = rv.next
            }
            clean_on = false
        }
        clean_on = true
        clean_mask = 0
        cursub = 0
    }

    ; A Macintosh loads the program where it has room and changes nothing in it: the
    ; program puts its own address into every place that holds one.  The list of those
    ; places is behind the program, as the assembler writes it for a TOS program (a
    ; long, the first place; then bytes, the distance to the next, 1 for 254 more and 0
    ; at the end).  The two longs after the first branch are filled in when the
    ; application is made (src/macapp.p8): the length of text and data, and of the BSS,
    ; which is asked for here (NewPtr, cleared) and takes the addresses from there on.
    ; Nothing before the end of this may use an address.
    sub mac_start() {
        ins("bra.s   .p8_go")
        ins("dc.l    0,0")
        raw(".p8_go:")
        ins("lea     prog8_program_start(pc),a3")
        ins("move.l  2(a3),d3")
        ins("move.l  6(a3),d0")
        ins("dc.w    $a31e                  ; _NewPtr, cleared")
        ins("move.l  a0,d4")
        ins("bne.s   .p8_mem")
        ins("dc.w    $a9f4                  ; no memory: _ExitToShell")
        raw(".p8_mem:")
        ins("sub.l   d3,d4")
        ins("lea     0(a3,d3.l),a1")
        ins("move.l  (a1)+,d0")
        ins("beq.s   .p8_done")
        ins("lea     0(a3,d0.l),a2")
        raw(".p8_fix:")
        ins("move.l  (a2),d1")
        ins("cmp.l   d3,d1")
        ins("bhs.s   .p8_bss")
        ins("add.l   a3,d1")
        ins("bra.s   .p8_put")
        raw(".p8_bss:")
        ins("add.l   d4,d1")
        raw(".p8_put:")
        ins("move.l  d1,(a2)")
        raw(".p8_next:")
        ins("moveq   #0,d0")
        ins("move.b  (a1)+,d0")
        ins("beq.s   .p8_done")
        ins("cmp.b   #1,d0")
        ins("bne.s   .p8_step")
        ins("lea     254(a2),a2")
        ins("bra.s   .p8_next")
        raw(".p8_step:")
        ins("adda.l  d0,a2")
        ins("bra.s   .p8_fix")
        raw(".p8_done:")
    }

    sub code() {
        raw("prog8_program_start:")
        if not amiga and not tos and not genesis {
            put("    move.l  #")
            puthex(memtop)
            raw(",sp")
        }
        if mac
            mac_start()
        ins("jsr  p8_sys_startup.init_system")
        ins("jsr  p8_sys_startup.init_system_phase2")
        ins("jsr  p8b_main.p8s_start")
        ins("moveq  #0,d0")
        ; (qemu68k: the library's routine that halts the machine, as upstream has it)
        if not amiga and not tos and not mac
            ins("jmp  p8_sys_startup.terminate")
        else
            ins("jmp  p8_sys_startup.cleanup_at_exit")
        nl()
        raw("run_global_inits:")
        if prog.initglobals != 0 {
            enter(prog.initglobals, true)
            chunk_code(prog.initglobals)
            leave()
        }
        ins("rts")
        ^^ir.Block bl = prog.blocks
        while bl != 0 {
            nl()
            if bl.chipram and amiga
                raw("    section  code_c,code,chip")
            put("; Block: ")
            put(bl.name)
            nl()
            label(bl.name)
            ^^ir.Chunk c = bl.chunks
            while c != 0 {
                if c.label != 0
                    label(c.label)
                if c.kind == ir.C_ASM
                    asm_text(c.text, c.textlen)
                else if c.first != 0
                    error("code outside of a subroutine", bl.name)
                c = c.next
            }
            ^^ir.Sub s = bl.subs
            while s != 0 {
                subroutine(s)
                s = s.next
            }
            if bl.chipram and amiga
                raw("    section  .text,code")
            bl = bl.next
        }
    }

    ; ---- data ----

    sub starts_with(^^ubyte s, str prefix) -> bool {
        return buf.bytes_equal(s, prefix, strings.length(prefix))
    }

    sub array_length(^^ubyte t) -> long {
        long i = 0
        while t[i] != 0 and t[i] != '['
            i++
        if t[i] == 0
            return 0
        long n = 0
        i++
        while t[i] >= '0' and t[i] <= '9' {
            n = n * 10 + (t[i] - '0')
            i++
        }
        return n
    }

    sub element_size(^^ubyte t) -> long {
        if starts_with(t, "ubyte") or starts_with(t, "byte") or starts_with(t, "bool")
            return 1
        if starts_with(t, "uword") or starts_with(t, "word")
            return 2
        if starts_with(t, "long") or starts_with(t, "pointer") or t[0] == '^'
            return 4
        if starts_with(t, "float")
            return 4
        long i = 0
        while t[i] != 0 and t[i] != '['
            i++
        ^^ir.Var v = prog.vars
        while v != 0 {
            if v.kind == ir.V_STRUCT and buf.cstr_len(v.name) == i and buf.bytes_equal(v.name, t, i)
                return v.size
            v = v.next
        }
        return 1
    }

    sub is_float(^^ubyte t) -> bool {
        return starts_with(t, "float")
    }

    sub var_size(^^ir.Var v) -> long {
        long n = array_length(v.typestr)
        if n == 0
            n = 1
        return n * element_size(v.typestr)
    }

    sub directive(long size, bool isfloat) {
        if isfloat {
            put("    dc.s  ")
            return
        }
        when size {
            2 -> put("    dc.w  ")
            4 -> put("    dc.l  ")
            else -> put("    dc.b  ")
        }
    }

    ; one value of an initializer from position p; gives the position after it
    sub put_value(^^ubyte t, long p) -> long {
        if t[p] == '@'
            p++
        while t[p] != 0 and t[p] != ',' {
            putc(t[p])
            p++
        }
        return p
    }

    sub values(^^ubyte init, long size, bool isfloat) {
        long p = 0
        ubyte column = 0
        while init[p] != 0 {
            if column == 0
                directive(size, isfloat)
            else
                comma()
            p = put_value(init, p)
            if init[p] == ','
                p++
            column++
            if column == 16 {
                nl()
                column = 0
            }
        }
        if column != 0
            nl()
    }

    ; "type:value,type:value": a line of data for each field of a struct instance
    sub instance_values(^^ubyte t) {
        long p = 0
        while t[p] != 0 {
            long colon = p
            while t[colon] != ':' and t[colon] != 0
                colon++
            if t[colon] == 0
                return
            buf.clear(nb)
            buf.add_bytes(nb, t + p, colon - p)
            buf.add_byte(nb, 0)
            directive(element_size(nb.data), is_float(nb.data))
            p = put_value(t, colon + 1)
            nl()
            if t[p] == ','
                p++
        }
    }

    sub is_struct_array(^^ubyte t) -> bool {
        long i = 0
        while t[i] != 0 and t[i] != '['
            i++
        if t[i] == 0
            return false
        ^^ir.Var v = prog.vars
        while v != 0 {
            if v.kind == ir.V_STRUCT and buf.cstr_len(v.name) == i and buf.bytes_equal(v.name, t, i)
                return true
            v = v.next
        }
        return false
    }

    ; "@instance,@instance": each instance's field values (zeros for one without)
    sub struct_array_values(^^ubyte t, long struct_size) {
        long p = 0
        while t[p] != 0 {
            long stop = p
            while t[stop] != 0 and t[stop] != ','
                stop++
            ^^ir.Var inst = 0
            if t[p] == '@' {
                inst = var_of(strtab.intern(t + p + 1, (stop - p - 1) as uword))
                if inst != 0 and inst.kind != ir.V_INSTANCE
                    inst = 0
            }
            if inst != 0 and inst.init != 0
                instance_values(inst.init)
            else {
                put("    dcb.b  ")
                putn(struct_size)
                raw(",0")
            }
            p = stop
            if t[p] == ','
                p++
        }
    }

    ; The size of a struct and the offsets of its fields, for assembly text:
    ; name_size and name.p8v_field, as upstream writes them.
    sub struct_equates() {
        raw("; struct types")
        ^^ir.Var v = prog.vars
        while v != 0 {
            if v.kind == ir.V_STRUCT and v.typestr != 0 {
                put(v.name)
                put("_size equ ")
                putn(v.size)
                nl()
                long offset = 0
                long p = 0
                ^^ubyte f = v.typestr
                while f[p] != 0 {
                    ; "type name;"
                    long space = p
                    while f[space] != 0 and f[space] != ' ' and f[space] != ';'
                        space++
                    if f[space] != ' '
                        break
                    buf.clear(nb)
                    buf.add_bytes(nb, f + p, space - p)
                    buf.add_byte(nb, 0)
                    long count = array_length(nb.data)
                    if count == 0
                        count = 1
                    long size = element_size(nb.data) * count
                    long stop = space + 1
                    while f[stop] != 0 and f[stop] != ';'
                        stop++
                    put(v.name)
                    putc('.')
                    if not buf.bytes_equal(f + space + 1, "p8v_", 4)
                        put("p8v_")
                    buf.add_bytes(o, f + space + 1, stop - space - 1)
                    put(" equ ")
                    putn(offset)
                    nl()
                    offset += size
                    p = stop
                    if f[p] == ';'
                        p++
                }
            }
            v = v.next
        }
        nl()
    }

    sub constants() {
        raw("; constants and memory-mapped variables")
        ^^ir.Var v = prog.vars
        while v != 0 {
            ; (not a float constant: the assembler has no such names, and the IR has the
            ; number wherever the program uses one)
            if (v.kind == ir.V_CONST or v.kind == ir.V_MEMVAR) and v.init != 0 and not (v.kind == ir.V_CONST and is_float(v.typestr)) {
                put(v.name)
                put(" = ")
                put(v.init)
                nl()
            }
            v = v.next
        }
        nl()
    }

    ; is the variable one of a block with %option amiga_chipram (its name starts with the block's)
    sub in_chip(^^ubyte name) -> bool {
        if not amiga
            return false
        long dot = 0
        while name[dot] != 0 and name[dot] != '.'
            dot++
        ^^ir.Block bl = prog.blocks
        while bl != 0 {
            if bl.chipram and buf.cstr_len(bl.name) == dot and buf.bytes_equal(bl.name, name, dot)
                return true
            bl = bl.next
        }
        return false
    }

    sub data() {
        data_of(false)
        if any_chip
            data_of(true)
    }

    bool any_chip = false

    sub data_of(bool chip) {
        nl()
        if chip
            raw("    section  data_c,data,chip")
        else
            raw("    section  .data,data")
        ^^ir.Var v = prog.vars
        while v != 0 {
            if in_chip(v.name) != chip {
                v = v.next
                continue
            }
            if v.kind == ir.V_VAR and v.init != 0 {
                long esize = element_size(v.typestr)
                raw("    even")
                label(v.name)
                if is_struct_array(v.typestr)
                    struct_array_values(v.init, esize)
                else
                    values(v.init, esize, is_float(v.typestr))
            }
            else if v.kind == ir.V_INSTANCE and v.init != 0 {
                raw("    even")
                label(v.name)
                instance_values(v.init)
            }
            v = v.next
        }
    }

    sub bss() {
        bss_of(false)
        if any_chip
            bss_of(true)
    }

    sub bss_of(bool chip) {
        nl()
        if chip
            raw("    section  bss_c,bss,chip")
        else
            raw("    section  .bss,bss")
        ^^ir.Var v = prog.vars
        while v != 0 {
            if in_chip(v.name) != chip {
                v = v.next
                continue
            }
            long size = -1
            if v.kind == ir.V_VAR and v.init == 0
                size = var_size(v)
            else if v.kind == ir.V_SLAB or (v.kind == ir.V_INSTANCE and v.init == 0)
                size = v.size
            if size >= 0 {
                if v.align > 2 {
                    put("    cnop  0,")
                    putn(v.align)
                    nl()
                }
                else
                    raw("    even")
                put(v.name)
                put(":  ds.b  ")
                putn(size)
                nl()
            }
            v = v.next
        }
        if not chip {
            raw("    even")
            put("p8_regfile:  ds.b  ")
            putn(static_size + 4)
            nl()
        }
    }

    ; ---- jumps to jumps ----
    ; The IR's code for a loop's end or a break is a branch to a label where only a
    ; jump is:
    ;         bhi  p8_label_gen_7            bhi  p8_label_gen_3
    ;         bra  p8_label_gen_4            (nothing: the label follows)
    ;     p8_label_gen_7:                    (not named any more)
    ;         bra  p8_label_gen_3            (never reached)
    ;     p8_label_gen_4:                p8_label_gen_4:
    ; When all the assembly is written, every branch to such a label is made a branch
    ; to where its jump goes; then the labels that nothing names are left out, a jump
    ; right behind a jump too, and a jump to the label that follows it.  Only the IR's
    ; own labels are touched (p8_label_gen_N): what assembly text names stays.

    str gen_prefix = "p8_label_gen_"

    ; the number of the label that the text at p is, or -1; its end in gen_end
    long gen_end = 0

    sub gen_number(^^ubyte text, long at, long limit) -> long {
        if at + 13 >= limit or not buf.bytes_equal(text + at, gen_prefix, 13)
            return -1
        long k = at + 13
        long n = 0
        if text[k] < '0' or text[k] > '9'
            return -1
        while k < limit and text[k] >= '0' and text[k] <= '9' {
            n = n * 10 + (text[k] - '0')
            k++
        }
        gen_end = k
        return n
    }

    ; is the line at p a jump to one of those labels (its number), or -1
    sub jump_line(^^ubyte text, long at, long limit) -> long {
        if at + 9 < limit and buf.bytes_equal(text + at, "    bra  ", 9) {
            long n = gen_number(text, at + 9, limit)
            if n >= 0 and text[gen_end] == '\n'
                return n
        }
        return -1
    }

    ; is the line at p one of those labels alone (its number), or -1
    sub label_line(^^ubyte text, long at, long limit) -> long {
        long n = gen_number(text, at, limit)
        if n >= 0 and text[gen_end] == ':' and text[gen_end + 1] == '\n'
            return n
        return -1
    }

    sub thread_jumps() {
        ^^ubyte text = o.data
        long size = o.len
        ; the largest label number
        long top = -1
        long at = 0
        long n
        while at < size {
            n = gen_number(text, at, size)
            if n >= 0 {
                if n > top
                    top = n
                at = gen_end
            }
            else
                at++
        }
        if top < 0
            return
        ^^long goes = mem.alloc((top + 2) * 4)
        ^^long named = mem.alloc((top + 2) * 4)
        long k
        for k in 0 to top {
            goes[k] = -1
            named[k] = 0
        }
        ; which labels have only a jump behind them (several labels may stand together)
        long first_label = -1           ; where the labels that stand together begin
        at = 0
        while at < size {
            long line_end = at
            while text[line_end] != '\n'
                line_end++
            n = label_line(text, at, size)
            if n >= 0 {
                if first_label < 0
                    first_label = at
            }
            else {
                long m = jump_line(text, at, size)
                if m >= 0 and first_label >= 0 {
                    long la = first_label
                    while la < at {
                        n = label_line(text, la, size)
                        if n != m
                            goes[n] = m
                        la = gen_end + 2
                    }
                }
                first_label = -1
            }
            at = line_end + 1
        }
        ; every branch goes to where the jumps end
        ^^buf.Buf second = buf.new(size + 16)
        at = 0
        while at < size {
            line_end = at
            while text[line_end] != '\n'
                line_end++
            bool done = false
            if buf.bytes_equal(text + at, "    b", 5) {
                long q = at + 5
                while text[q] != ' ' and text[q] != '\n'
                    q++
                if text[q] == ' ' and text[q + 1] == ' ' {
                    n = gen_number(text, q + 2, size)
                    if n >= 0 and text[gen_end] == '\n' and goes[n] >= 0 {
                        ubyte hops = 0
                        while goes[n] >= 0 and hops < 16 {
                            n = goes[n]
                            hops++
                        }
                        buf.add_bytes(second, text + at, q + 2 - at)
                        buf.add_str(second, gen_prefix)
                        ; (the number, written through the output's own routine)
                        ^^buf.Buf keep = o
                        o = second
                        putn(n)
                        o = keep
                        buf.add_byte(second, '\n')
                        done = true
                    }
                }
            }
            if not done
                buf.add_bytes(second, text + at, line_end + 1 - at)
            at = line_end + 1
        }
        ; which labels are still named (anywhere but at the start of their own line)
        text = second.data
        size = second.len
        at = 0
        bool line_start = true
        while at < size {
            n = gen_number(text, at, size)
            if n >= 0 {
                if not line_start or text[gen_end] != ':'
                    named[n]++
                at = gen_end
                line_start = false
            }
            else {
                line_start = text[at] == '\n'
                at++
            }
        }
        ; the labels that nothing names go, and a jump right behind a jump
        buf.clear(o)
        bool after_jump = false
        at = 0
        while at < size {
            line_end = at
            while text[line_end] != '\n'
                line_end++
            n = label_line(text, at, size)
            if n >= 0 and named[n] == 0 {
                at = line_end + 1
                continue
            }
            m = jump_line(text, at, size)
            if m >= 0 {
                if after_jump {
                    named[m]--
                    at = line_end + 1
                    continue
                }
                ; a jump to a label that stands right behind it
                ; (behind labels that nothing names, and jumps between them that are
                ;  never reached: those are left out as well)
                long look = line_end + 1
                bool follows = false
                bool unreached = true
                while look < size {
                    long ln = label_line(text, look, size)
                    if ln >= 0 {
                        if ln == m
                            follows = true
                        if named[ln] != 0
                            unreached = false
                        look = gen_end + 2
                    }
                    else if unreached and jump_line(text, look, size) >= 0
                        look = gen_end + 1
                    else
                        break
                }
                if follows {
                    ; (the jumps between here and the label stay unreached: they go too)
                    after_jump = true
                    at = line_end + 1
                    continue
                }
            }
            after_jump = buf.bytes_equal(text + at, "    bra  ", 9)
            buf.add_bytes(o, text + at, line_end + 1 - at)
            at = line_end + 1
        }
    }

    sub generate(^^ir.Program p, ^^buf.Buf output) {
        prog = p
        o = output
        errors = 0
        line_reset()
        label_seq = 0
        static_size = 0
        cursub = 0
        if nb == 0
            nb = buf.new(256)
        grow_cells()
        mark_frame_variables()
        find_reentered()
        ; (which system the program is for is what its file is: the target's output_format)
        mac = target.format("macapp")
        tos = target.format("tos") or mac
        fp_name = "a5"
        fp_ind = "(a5)"
        if mac {
            fp_name = "a6"
            fp_ind = "(a6)"
        }
        genesis = target.format("genesis")
        near = false
        if genesis {
            ; The variables go into the last 32 KB of the address space when they fit
            ; there with room to spare (the cells of subroutines without a frame and
            ; the library's own memory come on top, 4 KB are the stack's).
            long ram = 0
            ^^ir.Var rv = p.vars
            while rv != 0 {
                if rv.kind == ir.V_VAR
                    ram += var_size(rv) + 1
                else if rv.kind == ir.V_SLAB or rv.kind == ir.V_INSTANCE
                    ram += rv.size + 1
                rv = rv.next
            }
            near = ram <= 20000
        }
        cpu68000 = target.m68k_cpu() == 68000
        amiga = target.format("amigahunk")
        any_chip = false
        uses_fpu = false
        ^^ir.Block cb = p.blocks
        while cb != 0 {
            ; (the floats library's own assembly has the FPU's instructions)
            if strings.compare(cb.name, "floats") == 0 and not soft
                uses_fpu = true
            if cb.chipram and amiga
                any_chip = true
            cb = cb.next
        }
        put("; Program: ")
        put(p.name)
        nl()
        raw("; Generated by p8p8's 68000 code generator, for vasm (Motorola syntax)")
        nl()
        raw("    section  .text,code")
        constants()
        struct_equates()
        code()
        data()
        bss()
        if tos {
            ; (a TOS program's sections follow each other in memory as they are long: one
            ;  of an odd length would put the next one's words at odd addresses)
            nl()
            raw("    section  .text,code")
            raw("    even")
            raw("    section  .data,data")
            raw("    even")
        }
        thread_jumps()
        if genesis {
            ; (the cartridge's vectors and header: a macro of the library's, called
            ;  here so that it sees what the program's own assembly has defined)
            nl()
            raw("    p8_genesis_header")
        }
        if tos and uses_fpu
            error("the FPU's floats are not there on this machine (it has a 68000)", 0)
    }
}
