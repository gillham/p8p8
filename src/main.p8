; p8p8: a Prog8 compiler written in Prog8.
; Driver: command line, then the stages that exist so far.

%import rp6502rom
%import out
%import mem
%import strtab
%import source
%import strings
%import lexer
%import parser
%import printer
%import importer
%import symtab
%import resolver
%import typer
%import encoding
%import checker
%import irgen
%import llvmgen
%import gen6502
%import gen68k
%import genz80
%import gen6809
%import gen8086
%import irprune
%import target
%import peep6502
%import ir
%import io_platform
%import buf
%import types
%import ast
%import diag
%import version
%import crumb
%import warn
%import triple
%import irread
%import sizemap
%import macapp
%zeropage basicsafe

main {
    bool opt_stats = false
    bool opt_tokens = false
    bool opt_ast = false
    bool opt_print = false
    bool opt_parse = false
    bool opt_modules = false
    bool opt_symbols = false
    bool opt_nolib = false
    bool opt_check = false
    bool opt_ir = false
    bool opt_llvm = false
    bool opt_asm = false            ; -asm: the assembly that p8p8's code generator writes, and no more (p8p8)
    bool opt_build = false          ; -build: go on to the executable or program file
    bool opt_run = false            ; -run: and start it
    bool cross = false              ; -triple names the platform of an llvm64 program
    ^^buf.Buf xcompile = 0          ; -Xcompile: more arguments for clang
    ^^buf.Buf run_args = 0          ; after "--": the arguments of the program that -run starts
    ^^buf.Buf xlink = 0             ; -Xlink: more arguments for the link step
    ^^buf.Buf asm_defines = 0       ; -D NAME=VALUE: symbols for the assembler
    ^^ubyte opt_clang = 0           ; -clang: the clang that builds programs of the llvm targets
    ^^ubyte opt_level = 0           ; -O: 0, 1, 2, 3, s or z
    ^^ubyte opt_target = 0          ; -target: a name, or a .properties file

    ; A subroutine that is defined in the body of a while, a do-until or a repeat
    ; without a count is the enclosing subroutine's own, as if it stood after the
    ; loop: upstream turns these loops into labels and jumps before anything looks,
    ; and their statements are the subroutine's then.  (In a for, a counted repeat, an
    ; if or a when a subroutine stays where it is, and the checker refuses it, as
    ; upstream does.)  Programs have them: a parser's helpers inside its "repeat {".
    ^^ast.Node lifted_first = 0
    ^^ast.Node lifted_last = 0

    sub lift_program() {
        ^^importer.Module m = importer.modules
        while m != 0 {
            ^^ast.Node b = m.tree.a
            while b != 0 {
                if b.kind == ast.N_BLOCK {
                    ^^ast.Node s = b.a
                    while s != 0 {
                        if s.kind == ast.N_SUB
                            lift_in_sub(s)
                        s = s.next
                    }
                }
                b = b.next
            }
            m = m.next
        }
    }

    sub lift_in_sub(^^ast.Node owner) {
        lifted_first = 0
        lifted_last = 0
        ^^ast.Node s = owner.c
        ^^ast.Node tail = 0
        while s != 0 {
            lift_in_loop(s)
            tail = s
            s = s.next
        }
        if lifted_first != 0 {
            if tail == 0
                owner.c = lifted_first
            else
                tail.next = lifted_first
        }
        ; the subroutines inside this one, the ones that came out of loops too
        s = owner.c
        while s != 0 {
            if s.kind == ast.N_SUB
                lift_in_sub(s)
            s = s.next
        }
    }

    ; a loop whose body is the subroutine's own: its subroutines come out
    sub lift_in_loop(^^ast.Node n) {
        if n.kind == ast.N_WHILE
            n.b = lift_from(n.b)
        else if n.kind == ast.N_UNTIL
            n.a = lift_from(n.a)
        else if n.kind == ast.N_REPEAT and n.a == 0
            n.b = lift_from(n.b)
    }

    ; the list without its subroutines, which go to the end of the lifted ones
    sub lift_from(^^ast.Node first) -> ^^ast.Node {
        ^^ast.Node head = 0
        ^^ast.Node last = 0
        ^^ast.Node s = first
        while s != 0 {
            ^^ast.Node following = s.next
            if s.kind == ast.N_SUB {
                s.next = 0
                if lifted_first == 0
                    lifted_first = s
                else
                    lifted_last.next = s
                lifted_last = s
            }
            else {
                lift_in_loop(s)
                s.next = 0
                if head == 0
                    head = s
                else
                    last.next = s
                last = s
            }
            s = following
        }
        return head
    }

    ; -target with a file of the user's own (upstream has those too) and not a name
    sub target_is_file(^^ubyte t) -> bool {
        if t == 0
            return false
        long i = 0
        while t[i] != 0 {
            if t[i] == '/' or t[i] == '.' or t[i] == 92
                return true
            i++
        }
        return false
    }
    bool opt_own = false            ; p8p8's 6502 code generator, not prog8c-llvm's back end
    bool is_m68k = false            ; the target is a 68000 machine
    bool opt_floats = false         ; -floats was given (p8p8)
    bool is_i8086 = false           ; an 8086 machine (cpu = 8086 in its target file): p8p8's own 8086 code generator
    bool is_m6809 = false           ; a 6809 machine (cpu = 6809 in its target file): p8p8's own 6809 code generator
    bool is_z80 = false             ; a Z80 machine (cpu = z80 in its target file): p8p8's own Z80 code generator
    ubyte opt_codegen = 0           ; -codegen: 0 not given, 1 own, 2 upstream
    ubyte opt_encoding = encoding.E_INVALID     ; -encoding: the default encoding, in place of the target's
    bool opt_asmlist = false        ; -asmlist: the assembler writes a listing
    bool host_machine = false       ; the target is the host with a library of its own (cpu = llvm64 in its file)
    ^^ubyte host_link = 0           ; and what its file adds to the link command
    bool explicit_mode = false      ; an option said what to do (-check, -ir, -build, a dump ...)
    bool opt_keepunused = false
    ^^ubyte outdir = 0

    ^^pointer files = 0             ; the source files of the command line, in order
    uword file_count = 0

    ; the options that are followed by a value
    sub takes_value(^^ubyte arg) -> bool {
        return strings.compare(arg, "-srcdirs") == 0 or strings.compare(arg, "-lib") == 0
            or strings.compare(arg, "-target") == 0 or strings.compare(arg, "-codegen") == 0 or strings.compare(arg, "-cpu") == 0
            or strings.compare(arg, "-triple") == 0 or strings.compare(arg, "-Xcompile") == 0 or strings.compare(arg, "-encoding") == 0
            or strings.compare(arg, "-Xlink") == 0 or strings.compare(arg, "-D") == 0 or strings.compare(arg, "-clang") == 0
            or strings.compare(arg, "-O") == 0 or strings.compare(arg, "-address") == 0 or strings.compare(arg, "-breakinstr") == 0
            or strings.compare(arg, "-varshigh") == 0 or strings.compare(arg, "-varsaddress") == 0
            or strings.compare(arg, "-floats") == 0
            or strings.compare(arg, "-ovname") == 0 or strings.compare(arg, "-ovpath") == 0
            or strings.compare(arg, "-asset") == 0
            or strings.compare(arg, "-depfile") == 0
            or strings.compare(arg, "-out") == 0 or strings.compare(arg, "-o") == 0
            or strings.compare(arg, "-output") == 0 or strings.compare(arg, "-report") == 0
    }

    ; The compiler itself went wrong (a signal): say where, and how to report it.
    sub crashed() {
        out.err()
        out.puts("p8c: internal error: the compiler crashed")
        if crumb.stage != 0 {
            out.puts(" while ")
            out.puts(crumb.stage)
            if crumb.name != 0 {
                out.puts(" (")
                out.puts(crumb.name)
                out.puts(")")
            }
        }
        out.nl()
        out.puts("This is a bug in p8c.  To report it, run the same command with  -report <directory>")
        out.nl()
        out.puts("added (a directory that does not exist yet) and attach what it writes there.")
        out.nl()
        out.exit(70)
    }

    ^^ubyte opt_report = 0          ; -report: the directory a report of this run is written to
    bool opt_report_nosource = false
    bool opt_selfcrash = false
    ^^ubyte opt_modules_file = 0    ; (what -report asks of the compiler it starts: the list of loaded files)

    sub start() {
        out.init()
        io_platform.catch_crashes(&crashed)
        crumb.at("reading the command line")
        uword argc = sys.argc()
        ; what follows "--" is for the program that -run starts
        uword dd = 1
        while dd < argc {
            ^^ubyte darg = sys.argv(dd)
            if darg[0] == '-' and darg[1] == '-' and darg[2] == 0 {
                uword ra = dd + 1
                run_args = buf.new(256)
                while ra < argc {
                    buf.add_str(run_args, " \"")
                    buf.add_str(run_args, sys.argv(ra))
                    buf.add_byte(run_args, '"')
                    ra++
                }
                argc = dd
                break
            }
            dd++
        }
        uword files_done = 0
        uword i = 1
        while i < argc {
            ^^ubyte arg = sys.argv(i)
            ; (upstream takes its options with one dash or two: --target is -target)
            if arg[0] == '-' and arg[1] == '-' and arg[2] != 0
                arg = arg + 1
            ; -emu is upstream's name for building the program and running it
            if strings.compare(arg, "-emu") == 0
                arg = "-run"
            ; and -noasm (no assembly is made) and -dumpsymbols are its names for these
            if strings.compare(arg, "-noasm") == 0
                arg = "-check"
            if strings.compare(arg, "-dumpsymbols") == 0
                arg = "-symbols"
            if strings.compare(arg, "-check") == 0 or strings.compare(arg, "-ir") == 0 or strings.compare(arg, "-llvm") == 0
                    or strings.compare(arg, "-build") == 0 or strings.compare(arg, "-run") == 0 or strings.compare(arg, "-modules") == 0
                    or strings.compare(arg, "-asm") == 0
                    or strings.compare(arg, "-symbols") == 0 or strings.compare(arg, "-types") == 0 or strings.compare(arg, "-tokens") == 0
                    or strings.compare(arg, "-ast") == 0 or strings.compare(arg, "-parse") == 0 or strings.compare(arg, "-print") == 0
                    or strings.compare(arg, "-stats") == 0
                explicit_mode = true
            ^^ubyte value = 0
            if i + 1 < argc
                value = sys.argv(i + 1)
            if strings.compare(arg, "-stats") == 0
                opt_stats = true
            else if strings.compare(arg, "-modules") == 0
                opt_modules = true
            else if strings.compare(arg, "-symbols") == 0
                opt_symbols = true
            else if strings.compare(arg, "-types") == 0 {
                opt_ast = true
                ast.show_types = true
            }
            else if strings.compare(arg, "-srcdirs") == 0 and value != 0 {
                importer.set_srcdirs(value)
                i++
            }
            else if strings.compare(arg, "-lib") == 0 and value != 0 {
                lib_choice = value
                lib_ready = false
                i++
            }
            else if strings.compare(arg, "-libpath") == 0
                opt_libpath = true
            else if strings.compare(arg, "-report") == 0 and value != 0 {
                opt_report = value
                i++
            }
            else if strings.compare(arg, "-reportnosource") == 0
                opt_report_nosource = true
            else if strings.compare(arg, "-reportmodules") == 0 and value != 0 {
                opt_modules_file = value
                i++
            }
            else if strings.compare(arg, "-selfcrash") == 0 {
                ; (for the test of the message below: the compiler goes wrong on purpose)
                opt_selfcrash = true
            }
            else if strings.compare(arg, "-version") == 0
                opt_version = true
            else if strings.compare(arg, "-target") == 0 and value != 0 {
                opt_target = value
                if strings.compare(value, "llvm") == 0
                    opt_target = "llvm64"       ; (upstream's other name for it)
                i++
            }
            else if strings.compare(arg, "-h") == 0 or strings.compare(arg, "-help") == 0 or strings.compare(arg, "--help") == 0 {
                usage_status = 0        ; (asked for: not a mistake)
                usage()
            }
            else if strings.compare(arg, "-cpu") == 0 and value != 0 {
                ; the CPU to write 6502 code for, whatever the target's file says: 6502, 65c02, 65816, 45gs02
                long ck = 0
                while value[ck] != 0 {
                    if value[ck] >= 'A' and value[ck] <= 'Z'
                        value[ck] += 32
                    ck++
                }
                gen6502.cpu_option = value
                i++
            }
            else if strings.compare(arg, "-codegen") == 0 and value != 0 {
                if strings.compare(value, "own") == 0
                    opt_codegen = 1
                else if strings.compare(value, "upstream") == 0
                    opt_codegen = 2
                else
                    usage()
                i++
            }
            else if strings.compare(arg, "-Xcompile") == 0 and value != 0 {
                ; one more argument for clang (a sysroot, for another machine)
                if xcompile == 0
                    xcompile = buf.new(256)
                buf.add_str(xcompile, " \"")
                buf.add_str(xcompile, value)
                buf.add_byte(xcompile, '"')
                i++
            }
            else if strings.compare(arg, "-triple") == 0 and value != 0 {
                importer.triple = value
                i++
            }
            else if strings.compare(arg, "-tokens") == 0
                opt_tokens = true
            else if strings.compare(arg, "-ast") == 0
                opt_ast = true
            else if strings.compare(arg, "-nopos") == 0
                ast.show_positions = false
            else if strings.compare(arg, "-nolib") == 0
                opt_nolib = true
            else if strings.compare(arg, "-check") == 0
                opt_check = true
            else if strings.compare(arg, "-ignorefootguns") == 0 {
                ; (upstream's: p8p8 has no such warnings to leave out)
            }
            else if strings.compare(arg, "-breakinstr") == 0 and value != 0 {
                if strings.compare(value, "brk") != 0 and strings.compare(value, "stp") != 0
                    usage()
                gen6502.break_instruction = value
                i++
            }
            else if strings.compare(arg, "-ir") == 0
                opt_ir = true
            else if strings.compare(arg, "-llvm") == 0
                opt_llvm = true
            else if strings.compare(arg, "-build") == 0
                opt_build = true
            else if strings.compare(arg, "-asm") == 0 {
                ; (the code generator runs as for a build; the assembler and what
                ; follows it do not)
                opt_build = true
                opt_asm = true
            }
            else if strings.compare(arg, "-run") == 0 {
                opt_build = true
                opt_run = true
            }
            else if strings.compare(arg, "-plaintext") == 0 or strings.compare(arg, "-quiet") == 0
                    or strings.compare(arg, "-quietasm") == 0 or strings.compare(arg, "-nosourcelines") == 0
                    or strings.compare(arg, "-timings") == 0
                    or strings.compare(arg, "-warnimplicitcasts") == 0 or strings.compare(arg, "-ircomments") == 0 {
                ; options of upstream that only concern what it prints or notes in its
                ; output, and that have nothing to switch here: taken and ignored, so that
                ; a command line written for prog8c works as it is
            }
            else if strings.compare(arg, "-asmlist") == 0
                opt_asmlist = true
            else if strings.compare(arg, "-map") == 0 {
                opt_map = true
                gen6502.map_labels = true
                gen6502.want_verdicts = true        ; (what cannot go into an overlay: the map says)
                gen8086.map_symbols = true
            }
            else if strings.compare(arg, "-varsgolden") == 0
                gen6502.vars_golden = true
            else if strings.compare(arg, "-encoding") == 0 and value != 0 {
                opt_encoding = encoding.from_name(value)
                if opt_encoding == encoding.E_INVALID or opt_encoding == encoding.E_DEFAULT
                    usage()
                i++
            }
            else if strings.compare(arg, "-varshigh") == 0 and value != 0 {
                bool hok
                hok, gen6502.vars_high_bank = target.parse_number(value)
                if not hok
                    usage()
                i++
            }
            else if strings.compare(arg, "-Xlink") == 0 and value != 0 {
                if xlink == 0
                    xlink = buf.new(256)
                buf.add_str(xlink, " \"")
                buf.add_str(xlink, value)
                buf.add_byte(xlink, '"')
                i++
            }
            else if strings.compare(arg, "-D") == 0 and value != 0 {
                if asm_defines == 0
                    asm_defines = buf.new(256)
                buf.add_str(asm_defines, " -D \"")
                buf.add_str(asm_defines, value)
                buf.add_byte(asm_defines, '"')
                i++
            }
            else if strings.compare(arg, "-clang") == 0 and value != 0 {
                opt_clang = value
                i++
            }
            else if strings.compare(arg, "-O") == 0 and value != 0 {
                if value[1] != 0 or not (value[0] == '0' or value[0] == '1' or value[0] == '2' or value[0] == '3' or value[0] == 's' or value[0] == 'z')
                    usage()
                opt_level = value
                i++
            }
            else if strings.compare(arg, "-address") == 0 and value != 0 {
                bool adok
                adok, irgen.option_address = target.parse_number(value)
                if not adok
                    usage()
                i++
            }
            else if strings.compare(arg, "-floats") == 0 and value != 0 {
                ; (p8p8) how the float arithmetic is written, in place of what the target
                ; file says: with the machine's coprocessor, without it, or both
                if strings.compare(value, "hard") == 0
                    gen8086.floats_option = 0
                else if strings.compare(value, "soft") == 0
                    gen8086.floats_option = 1
                else if strings.compare(value, "auto") == 0
                    gen8086.floats_option = 2
                else
                    usage()
                opt_floats = true
                i++
            }
            else if strings.compare(arg, "-varsaddress") == 0 and value != 0 {
                bool aok
                aok, gen6502.vars_address = target.parse_number(value)
                if not aok
                    usage()
                i++
            }
            else if strings.compare(arg, "-noopt") == 0 {
                peep6502.enabled = false
                genz80.optimize = false
                gen6809.optimize = false
                gen8086.optimize = false
            }
            else if strings.compare(arg, "-keepunused") == 0
                opt_keepunused = true
            else if strings.compare(arg, "-out") == 0 and value != 0 {
                outdir = value
                i++
            }
            else if (strings.compare(arg, "-o") == 0 or strings.compare(arg, "-output") == 0) and value != 0 {
                ; (it names the program file, so the program is built)
                output_file(value)
                opt_build = true
                i++
            }
            else if strings.compare(arg, "-verbose") == 0
                opt_verbose = true
            else if strings.compare(arg, "-meminfo") == 0
                opt_meminfo = true
            else if strings.compare(arg, "-noimage") == 0
                opt_noimage = true
            else if strings.compare(arg, "-nooverlays") == 0
                gen6502.overlays_off = true
            else if strings.compare(arg, "-ovsmall") == 0
                gen6502.ov_small = true
            else if strings.compare(arg, "-ovnofallback") == 0
                gen6502.ov_root = false
            else if strings.compare(arg, "-asset") == 0 and value != 0 {
                if asset_count == len(asset_specs) {
                    out.err()
                    out.puts("-asset: no more than 64 of them")
                    out.nl()
                    out.exit(1)
                }
                asset_specs[asset_count] = value
                asset_count++
                i++
            }
            else if strings.compare(arg, "-ovname") == 0 and value != 0 {
                if value[0] == 0 or strings.contains(value, '/') or strings.contains(value, ':') {
                    out.err()
                    out.puts("-ovname: the name of the overlay file, without a directory (-ovpath has those)")
                    out.nl()
                    out.exit(1)
                }
                gen6502.ov_name = value
                i++
            }
            else if strings.compare(arg, "-ovpath") == 0 and value != 0 {
                if ov_dirs_count == len(ov_dirs) or value[0] == 0 {
                    out.err()
                    out.puts("-ovpath: a directory, and no more than eight of them")
                    out.nl()
                    out.exit(1)
                }
                ov_dirs[ov_dirs_count] = value
                ov_dirs_count++
                i++
            }
            else if strings.compare(arg, "-overlayinfo") == 0 {
                opt_overlayinfo = true
                gen6502.want_verdicts = true
            }
            else if strings.compare(arg, "-traceimports") == 0
                importer.trace = true
            else if strings.compare(arg, "-depfile") == 0 and value != 0 {
                opt_depfile = value
                i++
            }
            else if strings.compare(arg, "-compat") == 0
                importer.compat = true
            else if strings.compare(arg, "-warnunused") == 0
                warn.unused = true
            else if strings.compare(arg, "-warnunreachable") == 0
                warn.unreachable = true
            else if strings.compare(arg, "-warnshadow") == 0
                opt_warnshadow = true
            else if strings.compare(arg, "-warnall") == 0 {
                warn.unused = true
                warn.unreachable = true
                opt_warnshadow = true
            }
            else if strings.compare(arg, "-print") == 0
                opt_print = true
            else if strings.compare(arg, "-parse") == 0
                opt_parse = true
            else if arg[0] == '-' {
                out.err()
                if takes_value(arg) {
                    out.puts(arg)
                    out.puts(" needs a value")
                }
                else {
                    out.puts("unknown option: ")
                    out.puts(arg)
                }
                out.nl()
                out.exit(1)
            }
            else {
                ; a source file: compiled when the whole command line has been read, so
                ; that an option counts wherever it stands, before the file or after it
                if files == 0
                    files = mem.alloc(argc as long * sizeof(pointer))
                files[file_count] = arg
                file_count++
            }
            i++
        }
        if opt_report != 0
            make_report()
        if opt_selfcrash {
            crumb.at("testing the crash message")
            crumb.name = "on purpose"
            ^^ubyte nowhere = 8 as ^^ubyte
            nowhere[argc] = 1
        }
        if opt_version {
            print_version()
            out.exit(0)
        }
        if opt_libpath {
            prepare_library()
            out.puts(lib_root)
            out.nl()
            out.exit(0)
        }
        if opt_target != 0 and strings.compare(opt_target, "list") == 0 {
            list_targets()
            out.exit(0)
        }
        for i in 0 to file_count - 1 {
            if i < file_count {
                compile_file(files[i])
                files_done++
            }
        }
        if files_done == 0
            usage()
        if opt_stats {
            source.stats()
            lexer.stats()
            ast.stats()
            symtab.stats()
            resolver.stats()
            types.stats()
            typer.stats()
            encoding.stats()
            checker.stats()
            if opt_ir or opt_llvm or opt_build {
                ir.stats()
                if not opt_keepunused
                    irprune.stats()
            }
            strtab.stats()
            mem.stats()
        }
        if diag.errors > 0
            out.exit(1)
        out.exit(0)
    }

    ; ---- where the library is ----
    ;
    ; -lib says it; else P8P8_LIB; else it is looked for from where the compiler itself
    ; is: ../lib/p8p8 (installed: bin/p8c and lib/p8p8 under one directory) and ../../lib
    ; (built in its repository: build/<host>/p8c); else the reference material in the
    ; current directory, as before.

    ^^ubyte lib_choice = 0          ; what -lib named
    bool lib_ready = false
    ^^ubyte lib_root = 0            ; the directory that was chosen
    bool layered = false            ; it is a library in parts: prog8lib/, common/, targets/
    bool opt_libpath = false        ; -libpath: print the library directory and stop
    bool opt_version = false        ; -version: print the compiler's version and the library's, and stop

    ; The compiler's version, and which library it would use with what that says of
    ; itself (its VERSION file): the two things a report of a problem needs.
    sub print_version() {
        out.puts("p8p8 ")
        out.puts(version.number)
        out.puts(", a Prog8 compiler written in Prog8")
        out.nl()
        out.puts("This software is licensed under the GNU GPL 3.0, see https://www.gnu.org/licenses/gpl.html")
        out.nl()
        prepare_library()
        ^^ubyte docs = documents()
        if docs != 0 {
            out.puts("documents: ")
            out.puts(docs)
            out.nl()
        }
        out.puts("library: ")
        out.puts(lib_root)
        out.nl()
        ^^buf.Buf vb = buf.new(256)
        buf.add_str(vb, lib_root)
        buf.add_str(vb, "/VERSION")
        buf.add_byte(vb, 0)
        long size = io_platform.file_size(vb.data)
        if size <= 0 {
            out.puts("  (it has no VERSION file)")
            out.nl()
            return
        }
        ^^ubyte text = mem.alloc(size + 2)
        long got = io_platform.read_file(vb.data, text, size)
        long i = 0
        while i < got {
            ; each line of it, indented
            long start = i
            while i < got and text[i] != '\n' and text[i] != '\r'
                i++
            if i > start {
                out.puts("  ")
                out.put_bytes(text + start, i - start)
                out.nl()
            }
            while i < got and (text[i] == '\n' or text[i] == '\r')
                i++
        }
    }
    ^^ubyte program_found = 0

    ; -target list: the machines in the library that would be used, with the processor of
    ; each.  (Not in upstream's compiler, whose machines are built in.)
    sub list_targets() {
        prepare_library()
        ^^buf.Buf dir = buf.new(256)
        buf.add_str(dir, lib_root)
        buf.add_str(dir, "/targets")
        buf.add_byte(dir, 0)
        const long SIZE = 16384
        ^^ubyte names = mem.alloc(SIZE)
        if not io_platform.list_directory(dir.data, names, SIZE) {
            out.err()
            out.puts("error: cannot list the directory ")
            out.puts(dir.data)
            out.nl()
            out.exit(1)
        }
        out.puts("targets in ")
        out.puts(dir.data)
        out.puts(":")
        out.nl()
        long at = 0
        while names[at] != 0 {
            long start = at
            while names[at] != 0 and names[at] != '\n' and names[at] != '\r'
                at++
            ^^ubyte name = strtab.intern(names + start, (at - start) as uword)
            while names[at] == '\n' or names[at] == '\r'
                at++
            if name[0] == 0
                continue
            ^^ubyte what = 0
            void target.resolve(name, lib_root)
            if target.loaded {
                what = target.get("cpu")
                if what == 0
                    what = "6502"
            }
            else
                what = target.builtin(name)
            if what == 0
                continue                ; (modules that machines share, not a machine)
            out.puts("  ")
            out.puts(name)
            long pad = 14 - buf.cstr_len(name)
            while pad > 0 {
                out.putc(' ')
                pad--
            }
            long k = 0
            while what[k] != 0 {
                ubyte c = what[k]
                if target.loaded and c >= 'A' and c <= 'Z'
                    c += 32
                out.putc(c)
                k++
            }
            out.nl()
        }
    }

    sub prepare_library() {
        if lib_ready
            return
        lib_ready = true
        lib_root = lib_choice
        if lib_root == 0 {
            ^^ubyte fromenv = io_platform.env("P8P8_LIB")
            if fromenv != 0 and fromenv[0] != 0
                lib_root = fromenv
        }
        if lib_root == 0
            lib_root = library_beside("/../lib/p8p8")
        if lib_root == 0
            lib_root = library_beside("/../../lib")
        if lib_root == 0
            lib_root = ".prog8-reference/compiler/res/prog8lib"
        ; A library in parts: prog8lib/ with upstream's modules as they come, common/ and
        ; targets/ with what is added (docs/TARGETS.md).
        layered = false
        importer.libdir = lib_root
        importer.common_library = 0
        ^^buf.Buf lb = buf.new(256)
        buf.add_str(lb, lib_root)
        buf.add_str(lb, "/prog8lib/prog8_lib.p8")
        buf.add_byte(lb, 0)
        if io_platform.file_size(lb.data) >= 0 {
            layered = true
            lb.len -= 14             ; ("/prog8_lib.p8" and the zero)
            importer.libdir = strtab.intern(lb.data, lb.len as uword)
            buf.clear(lb)
            buf.add_str(lb, lib_root)
            buf.add_str(lb, "/common")
            importer.common_library = strtab.intern(lb.data, lb.len as uword)
        }
    }

    ; The directory of the support sources that some programs are built with
    ; (windows-console.c, hosted-keys.c, mos-c64-support.c): P8P8_RUNTIME, "runtime" where the compiler
    ; runs, or beside the compiler: ../lib/p8p8/runtime (installed), ../../runtime (its
    ; repository).
    sub runtime_dir() -> ^^ubyte {
        ^^ubyte rt = io_platform.env("P8P8_RUNTIME")
        if rt != 0 and rt[0] != 0
            return rt
        if io_platform.file_size("runtime/windows-console.c") >= 0
            return "runtime"
        ^^ubyte prog = program_path()
        long cut = -1
        long i = 0
        while prog[i] != 0 {
            if prog[i] == '/' or prog[i] == '\\'
                cut = i
            i++
        }
        if cut >= 0 {
            ^^buf.Buf pb = buf.new(512)
            ubyte k
            for k in 0 to 1 {
                buf.clear(pb)
                buf.add_bytes(pb, prog, cut)
                if k == 0
                    buf.add_str(pb, "/../lib/p8p8/runtime")
                else
                    buf.add_str(pb, "/../../runtime")
                long keep = pb.len
                buf.add_str(pb, "/windows-console.c")
                buf.add_byte(pb, 0)
                if io_platform.file_size(pb.data) >= 0
                    return strtab.intern(pb.data, keep as uword)
            }
        }
        return "runtime"
    }

    ; the library directory at this place from the compiler's own directory, or 0
    sub library_beside(str place) -> ^^ubyte {
        return beside(place, "/prog8lib/prog8_lib.p8")
    }

    ; The documents for writing programs, where they are found from where the compiler
    ; is: ../share/doc/p8p8 (installed), ../.. (built in its repository); 0 when not.
    sub documents() -> ^^ubyte {
        ^^ubyte found = beside("/../share/doc/p8p8", "/docs/OVERLAYS.md")
        if found == 0
            found = beside("/../..", "/docs/OVERLAYS.md")
        return found
    }

    ; the directory `place` from the compiler's own, when the file `probe` is in it
    sub beside(str place, str probe) -> ^^ubyte {
        ^^ubyte prog = program_path()
        long cut = -1
        long i = 0
        while prog[i] != 0 {
            if prog[i] == '/' or prog[i] == '\\'
                cut = i
            i++
        }
        if cut < 0
            return 0
        ^^buf.Buf pb = buf.new(512)
        buf.add_bytes(pb, prog, cut)
        buf.add_str(pb, place)
        long keep = pb.len
        buf.add_str(pb, probe)
        buf.add_byte(pb, 0)
        if io_platform.file_size(pb.data) < 0
            return 0
        return io_platform.real_path(strtab.intern(pb.data, keep as uword))
    }

    ; Where the compiler's executable really is: found in PATH when it was started by its
    ; name alone, and with symbolic links followed (an installed p8c may be one).
    sub program_path() -> ^^ubyte {
        if program_found != 0
            return program_found
        ^^ubyte arg0 = sys.argv(0)
        bool has_dir = false
        long i = 0
        while arg0[i] != 0 {
            if arg0[i] == '/' or arg0[i] == '\\'
                has_dir = true
            i++
        }
        ^^buf.Buf pb = buf.new(1024)
        if not has_dir {
            ^^ubyte path = io_platform.env("PATH")
            ^^ubyte os = io_platform.env("OS")
            bool windows = os != 0 and os[0] == 'W' and os[1] == 'i' and os[2] == 'n'
            ubyte separator = ':'
            if windows
                separator = ';'
            i = 0
            while path != 0 and path[i] != 0 {
                long start = i
                while path[i] != 0 and path[i] != separator
                    i++
                if i > start {
                    buf.clear(pb)
                    buf.add_bytes(pb, path + start, i - start)
                    buf.add_byte(pb, '/')
                    buf.add_str(pb, arg0)
                    long plain = pb.len
                    buf.add_byte(pb, 0)
                    bool there = io_platform.file_size(pb.data) >= 0
                    if not there and windows {
                        pb.len = plain
                        buf.add_str(pb, ".exe")
                        buf.add_byte(pb, 0)
                        there = io_platform.file_size(pb.data) >= 0
                    }
                    if there {
                        arg0 = strtab.intern(pb.data, (pb.len - 1) as uword)
                        break
                    }
                }
                if path[i] != 0
                    i++
            }
        }
        program_found = io_platform.real_path(arg0)
        return program_found
    }

    ubyte usage_status = 1

    ; " -O" and the level of the command line, or the one given
    sub add_level(^^ubyte usual) {
        buf.add_str(cmd, " -O")
        if opt_level != 0
            buf.add_str(cmd, opt_level)
        else
            buf.add_str(cmd, usual)
    }

    sub usage() {
        out.puts("usage: p8c [options] file.p8 ...")
        out.nl()
        out.puts("  file.p8ir      in place of a source file: an IR file (as -ir writes it) is built for the target it names")
        out.nl()
        out.puts("  -version       print the version of the compiler and of the library it uses")
        out.nl()
        out.puts("  -report dir    run as without it, and write a report of the run into the new directory dir: versions,")
        out.nl()
        out.puts("                 the command, the output, the files written and the program's sources (-reportnosource: not those)")
        out.nl()
        out.puts("  -warnunused    warn about variables, parameters and subroutines that nothing uses")
        out.nl()
        out.puts("  -warnunreachable  warn about statements after a return, goto, break or continue")
        out.nl()
        out.puts("  -warnshadow    let the assembler warn about symbols that hide others;  -warnall: all of these")
        out.nl()
        out.puts("  -compat        warn about what upstream's compiler (prog8c) would not take, of the differences that are known")
        out.nl()
        out.puts("  (options may be written with two dashes; -emu is -run; -plaintext, -quiet, -quietasm, -nosourcelines,")
        out.nl()
        out.puts("   -timings, -warnimplicitcasts and -ircomments of prog8c are accepted and ignored)")
        out.nl()
        out.puts("  -Xcompile arg  one more argument for clang (llvm32); can be repeated")
        out.nl()
        out.puts("  -srcdirs a:b   directories searched first for imported modules (a;b as well)")
        out.nl()
        out.puts("  -lib dir       the library directory (default: P8P8_LIB, or lib/p8p8 beside the compiler's bin directory,")
        out.nl()
        out.puts("                 or .prog8-reference/compiler/res/prog8lib);  -libpath: print which one it is")
        out.nl()
        out.puts("  -target name   the compilation target, which selects the library subdirectory (default llvm64)")
        out.nl()
        out.puts("                 -target list shows the targets that the library has (p8p8)")
        out.nl()
        out.puts("  -triple name   the platform of an llvm target: mos-c64 (Commodore 64) with llvm16; with llvm64 (default: this machine)")
        out.nl()
        out.puts("                 arm64-apple-macosx, x86_64-apple-macosx, x86_64-unknown-linux-gnu or aarch64-unknown-linux-gnu")
        out.nl()
        out.puts("  -modules       list the loaded modules")
        out.nl()
        out.puts("  -symbols       dump the symbol table")
        out.nl()
        out.puts("  -types         dump the AST of every module with the inferred types")
        out.nl()
        out.puts("  -tokens        dump the tokens of the main file")
        out.nl()
        out.puts("  -ast           dump the AST of every module (-nopos: without positions)")
        out.nl()
        out.puts("  -nolib         leave the library modules out of the AST dump")
        out.nl()
        out.puts("  -print         print the AST of the main file back as source")
        out.nl()
        out.puts("  -parse         parse the main file only: no imports, no symbol resolution")
        out.nl()
        out.puts("  -stats         print statistics at the end")
        out.nl()
        out.puts("  -check         only check the program, like prog8c -check")
        out.nl()
        out.puts("  -out dir       the directory for the output files (default: the current one)")
        out.nl()
        out.puts("  -o file        the program file: its directory is where the output goes, its name that of every output file")
        out.nl()
        out.puts("  -traceimports  print which file every imported module comes from")
        out.nl()
        out.puts("  -depfile FILE  after a build: write a rule for make to FILE, the program and every file it was built from (for the Makefile's -include)")
        out.nl()
        out.puts("  -verbose       print the commands that are run, and let the assembler print its summary of the program")
        out.nl()
        out.puts("  -noimage       a machine whose program file is the image of a whole cartridge (GameTank): the program alone")
        out.nl()
        out.puts("  -nooverlays    take no notice of %overlay: the program in one piece, as for a machine without overlays")
        out.nl()
        out.puts("  -ovsmall       smaller ways into the overlays, through code that they share: 9 bytes for a subroutine where the C64, C128, MEGA65 and Picocomputer 6502 have about 47, and a call about 60 cycles slower")
        out.nl()
        out.puts("  -ovnofallback  the file with a program's overlays is looked for in the current directory only: not in the root, and the Commander X16's loader does not ask")
        out.nl()
        out.puts("  -asset X=FILE  (p8p8; a Picocomputer 6502 ROM) a file in the ROM: X a name, which the program opens as ROM:X, or an address, where the machine loads it ($10000 on: XRAM)")
        out.nl()
        out.puts("  -ovname FILE   the name of the file with a program's overlays, in place of name.non (written beside the program, and asked for by it)")
        out.nl()
        out.puts("  -ovpath DIR    Commander X16: a directory on the machine where the program's file is looked for when it is not in the current one; then the root, then the user is asked (may be given more than once)")
        out.nl()
        out.puts("  -overlayinfo   for a 6502 machine: list the blocks and main's subroutines with their sizes, and what stands against moving each into an overlay")
        out.nl()
        out.puts("  -meminfo       for a 6502 or Z80 machine: print what the program takes of main memory and of each overlay, and what is left")
        out.nl()
        out.puts("  -ir            generate the IR and write it as <module>.p8ir (-out dir: where, default .)")
        out.nl()
        out.puts("  -llvm          generate the IR and write it as LLVM IR text <module>.ll")
        out.nl()
        out.puts("  -asm           write the assembly of p8p8's code generator (name.asm) and stop: no assembler or linker is run\n")
        out.puts("  -build         also build the program: clang for the llvm targets, prog8c-llvm's back end for the others")
        out.nl()
        out.puts("  -run           build the program and run it (in wasmtime, mos-sim, x16emu or x64sc where that applies)")
        out.nl()
        out.puts("  -codegen own|upstream   for a 6502 machine: p8p8's own code generator and 64tass (the default), or prog8c-llvm's back end")
        out.nl()
        out.puts("                          (the same choice for the 68000 machines, with vasm and vlink)")
        out.nl()
        out.puts("  -cpu 6502|65c02|65816   for a 6502 machine: the CPU to write code for, in place of the one in the target's file")
        out.nl()
        out.puts("  -asmlist       the assembler writes a listing (name.list)")
        out.nl()
        out.puts("  -map           (p8p8) after the build, name.p8map: where every block, subroutine and variable is and its size")
        out.nl()
        out.puts("  -keepunused    keep subroutines and variables that nothing refers to")
        out.nl()
        out.puts("  -encoding E    the encoding of strings and characters without a prefix (iso, petscii, sc, ...) in place of the target's")
        out.nl()
        out.puts("  -varsgolden    with -codegen own: the variables without an initial value in the target's golden ram")
        out.nl()
        out.puts("  -varshigh N    in its high ram, bank N;  -varsaddress A: at address A ($hex or decimal)")
        out.nl()
        out.puts("  -floats KIND   on an 8086 machine: float arithmetic for the 8087 (hard), without one (soft), or both (auto)")
        out.nl()
        out.puts("  -noopt         with -codegen own: every IR instruction translated by itself, no value tracking")
        out.nl()
        out.puts("  -Xlink arg     one more argument for the link step of the llvm targets, such as -lfoo; can be repeated")
        out.nl()
        out.puts("  -O level       how clang optimizes programs of the llvm targets: 0, 1, 2 (the default), 3, s or z")
        out.nl()
        out.puts("  -clang path    the clang that builds programs of the llvm targets")
        out.nl()
        out.puts("  -address A     load the program at address A ($hex or decimal), in place of %address")
        out.nl()
        out.puts("  -D NAME=VALUE  a symbol for the assembler; can be repeated")
        out.nl()
        out.puts("  -breakinstr brk|stp   that instruction at every %breakpoint as well")
        out.nl()
        out.puts("  -noasm         as -check;  -dumpsymbols: as -symbols")
        out.nl()
        out.puts("  -h, -help      this text")
        out.nl()
        ^^ubyte docs = documents()
        if docs != 0 {
            out.puts("documents (the README, overlays, target files, the machines' pages and SDK references): ")
            out.puts(docs)
            out.nl()
        }
        out.exit(usage_status)
    }

    ; What the compiler knows of the build, for the program to ask: the library's module
    ; p8c_build declares constants that are given their values here, before anything is
    ; looked up or folded.  (p8p8's own; the reference compiler has no such thing.)
    ;       p8c_build.OVERLAYS      the program has code in overlays (%overlay, on a
    ;                               machine that has them, and not -nooverlays)
    sub build_constants() {
        bool overlays = false
        if not gen6502.overlays_off and (target.text("overlay_thunk") != 0 or target.text("overlay_call") != 0) {
            ^^importer.Module m = importer.modules
            while m != 0 {
                if has_overlay_directive(m.tree.a)
                    overlays = true
                m = m.next
            }
        }
        m = importer.modules
        while m != 0 {
            ^^ast.Node b = m.tree.a
            while b != 0 {
                if b.kind == ast.N_BLOCK and b.name != 0 and strings.compare(b.name, "p8c_build") == 0 {
                    ^^ast.Node d = b.a
                    while d != 0 {
                        if d.kind == ast.N_VARDECL and d.op == token.T_KW_CONST and d.b != 0 and d.b.kind == ast.N_BOOL
                           and d.c != 0 and d.c.name != 0 and strings.compare(d.c.name, "OVERLAYS") == 0 {
                            d.b.value = 0
                            if overlays
                                d.b.value = 1
                        }
                        d = d.next
                    }
                }
                b = b.next
            }
            m = m.next
        }
    }

    ; is there %overlay in these statements, or in a block or a subroutine among them?
    sub has_overlay_directive(^^ast.Node n) -> bool {
        while n != 0 {
            if n.kind == ast.N_DIRECTIVE and n.name != 0 and strings.compare(n.name, "overlay") == 0
                return true
            if n.kind == ast.N_BLOCK {
                if has_overlay_directive(n.a)
                    return true
            }
            else if n.kind == ast.N_SUB {
                if has_overlay_directive(n.c)
                    return true
            }
            n = n.next
        }
        return false
    }

    sub compile_file(str path) {
        if opt_tokens or opt_print or opt_parse {
            ; single-file modes: no imports
            ^^source.File f = source.load(path)
            if f == 0 {
                out.err()
                out.puts("can't read ")
                out.puts(path)
                out.nl()
                out.exit(1)
            }
            ^^lexer.Tokens toks = lexer.tokenize(f)
            if opt_tokens
                lexer.dump(toks)
            ^^ast.Node module = parser.parse(toks)
            if opt_ast
                ast.dump(module, 0)
            if opt_print
                printer.print_module(module)
            return
        }
        prepare_library()
        ^^ubyte irtext = 0
        long irsize = 0
        if is_ir_file(path) {
            ; an IR file says what it is for: that is the target, unless -target names one
            irtext, irsize = file_bytes(path)
            deps.add(path)
            if irtext == 0 {
                out.err()
                out.puts("can't read ")
                out.puts(path)
                out.nl()
                out.exit(1)
            }
            if opt_target == 0
                opt_target = ir_file_target(irtext, irsize)
        }
        ; the target: a machine with a configuration file (see target.p8), or one p8p8 knows by itself
        ; (without -target the program is for the machine p8c runs on)
        if opt_target == 0 and not explicit_mode
            opt_llvm = true         ; (the machine p8c runs on is an llvm target)
        if opt_target == 0 and sizeof(pointer) == 4
            importer.target = "llvm32"
        importer.family = importer.target
        ; (prog8c-llvm's spelling of CP/M on the Z80 names the cpm target here, unless the
        ; LLVM IR is asked for)
        if opt_target != 0 and not opt_llvm and importer.triple != 0 and strings.compare(opt_target, "llvm16") == 0
                and strings.compare(importer.triple, "z80-cpm") == 0 {
            opt_target = "cpm"
            importer.triple = 0
        }
        ; (and its 6809 profiles name the Color Computer 2 and the bare 6809 of usim09batch)
        if opt_target != 0 and not opt_llvm and importer.triple != 0 and strings.compare(opt_target, "llvm16") == 0 {
            if strings.compare(importer.triple, "mc6809-coco") == 0 {
                opt_target = "coco2"
                importer.triple = 0
            }
            else if strings.compare(importer.triple, "mc6809-sim") == 0 {
                opt_target = "sim6809"
                importer.triple = 0
            }
        }
        if opt_target != 0 {
            ^^ubyte tname = target.resolve(opt_target, lib_root)
            if tname == 0 {
                out.puts("error: ")
                out.puts(target.error_text)
                out.puts(": ")
                out.puts(opt_target)
                out.nl()
                out.exit(1)
            }
            ; A machine that is the host itself with modules of its own (the library's
            ; `host`: `cpu = llvm64` in its file): the program is one for llvm64, its
            ; directory is searched for modules after -srcdirs, and its link_args go on
            ; the command that links.
            host_machine = false
            host_link = 0
            if target.loaded and target.text("cpu") != 0 and strings.compare(target.text("cpu"), "llvm64") == 0 {
                host_machine = true
                ; (Windows' command line is another language: it has words of its own)
                if io_platform.is_windows() {
                    if target.text("link_args_windows") != 0
                        host_link = strtab.intern_cstr(target.text("link_args_windows"))
                }
                else if target.text("link_args") != 0
                    host_link = strtab.intern_cstr(target.text("link_args"))
                if target.dir != 0
                    importer.add_srcdir(strtab.intern_cstr(target.dir))
                tname = target.resolve("llvm64", lib_root)
            }
            importer.target = tname
            importer.target_library = 0
            importer.own_library = 0
            ; A machine with a configuration is compiled like prog8c does it: to a program,
            ; unless an option asks for something else; and by p8p8's own code generator,
            ; unless -codegen upstream asks for prog8c-llvm's back end.
            ; a 68000 machine: its file says so (cpu = 68000 or 68020), and which kind of
            ; program file it has (output_format), which is also which system it is for
            is_m68k = target.m68k()
            importer.m68k = is_m68k
            importer.amiga = is_m68k and target.format("amigahunk")
            ; a Z80 machine: the language is what it is for llvm16 (16 bit addresses, no
            ; 6502 conventions), and the program is made by p8p8's Z80 code generator
            is_z80 = target.z80()
            is_m6809 = target.m6809()
            ; (for the front end a 6809 machine is what a Z80 machine is: the language of
            ; llvm16, assembly of its own in %asm)
            is_i8086 = target.i8086()
            if opt_floats and not is_i8086 and not is_m68k {
                out.err()
                out.puts("error: -floats: this target has one kind of float arithmetic (the option is for the 8086 and 68000 machines)\n")
                out.exit(1)
            }
            importer.z80 = is_z80 or is_m6809 or is_i8086
            importer.m6809 = is_m6809
            importer.i8086 = is_i8086
            if is_z80 or is_m6809 or is_i8086 {
                importer.family = "llvm16"
                importer.triple_library = target.text("library_platform")
            }
            else
                importer.family = tname
            if not explicit_mode {
                ; no option says what to do: what prog8c does for the target.  A program for
                ; a machine, the LLVM IR for an llvm target, the IR for the virtual machine.
                if target.loaded or is_m68k or host_machine
                    opt_build = true
                else if buf.bytes_equal(tname, "llvm", 4)
                    opt_llvm = true
                else if strings.compare(tname, "virtual") == 0
                    opt_ir = true
            }
            if opt_depfile != 0 and (not opt_build or opt_asm or opt_check) {
                out.err()
                out.puts("-depfile: the rule is for a program that is built; this run builds none")
                out.nl()
                out.exit(1)
            }
            opt_own = opt_codegen == 1 or (opt_codegen == 0 and target.loaded and opt_build)
            if is_z80 or is_m6809 or is_i8086
                opt_own = false         ; (opt_own is the 6502 and 68000 generators)
            ; a 68000 machine: p8p8's own code generator when a program is asked for
            ; (there is no other way to build one from here yet)
            if is_m68k
                opt_own = opt_codegen == 1 or (opt_codegen == 0 and opt_build)
            gen68k.soft = false
            importer.soft_floats = false
            if is_m68k and opt_own {
                ; floats without an FPU (p8p8's own routines) where the machine has a 68000,
                ; which cannot have one; -floats soft or hard says it for the others
                ; (fpu = none: it cannot; optional: it has none unless it is added; yes.
                ; Not said: a 68000 has none, a 68020 has one)
                bool no_fpu = target.is("fpu", "none")
                bool soft68k = no_fpu or target.is("fpu", "optional")
                if target.text("fpu") == 0
                    soft68k = target.m68k_cpu() == 68000
                if opt_floats {
                    if gen8086.floats_option == 2 {
                        out.err()
                        out.puts("error: -floats auto: not there for the 68000 machines yet (soft or hard)\n")
                        out.exit(1)
                    }
                    soft68k = gen8086.floats_option == 1
                }
                if not soft68k and no_fpu {
                    out.err()
                    out.puts("error: -floats hard: this machine's 68000 cannot have an FPU\n")
                    out.exit(1)
                }
                gen68k.soft = soft68k
                importer.soft_floats = soft68k
            }
            if not target.loaded and (opt_ir or opt_build or not explicit_mode) and not buf.bytes_equal(tname, "llvm", 4)
                    and strings.compare(tname, "virtual") != 0 {
                out.puts("error: no configuration for target ")
                out.puts(tname)
                out.puts(": no ")
                out.puts(tname)
                out.puts("/target.properties or targets/")
                out.puts(tname)
                out.puts("/target.properties in the library ")
                out.puts(lib_root)
                out.puts(" (p8c -target list shows what it has)")
                out.nl()
                out.exit(1)
            }
            ^^ubyte tlib = target.text("library")
            if tlib != 0 {
                if tlib[0] == '~' and tlib[1] == '/' {
                    ; (the home directory, as upstream expands it)
                    ^^buf.Buf hb = buf.new(256)
                    ^^ubyte home = io_platform.env("HOME")
                    if home != 0
                        buf.add_str(hb, home)
                    buf.add_str(hb, tlib + 1)
                    tlib = strtab.intern(hb.data, hb.len as uword)
                }
                else if target.dir != 0 and tlib[0] == '.' and tlib[1] == '.' and tlib[2] == '/' {
                    ; ("../vic20": the library of another machine, beside this one's directory;
                    ; any other path is from where the compiler runs, as upstream has it)
                    ^^buf.Buf rb = buf.new(256)
                    buf.add_str(rb, target.dir)
                    buf.add_byte(rb, '/')
                    buf.add_str(rb, tlib)
                    tlib = strtab.intern(rb.data, rb.len as uword)
                }
                importer.target_library = tlib
                ; (a machine's own modules come before those of the library it shares)
                if target.dir != 0
                    importer.own_library = target.dir
            }
            else if layered and target.loaded and target.dir != 0
                importer.target_library = target.dir    ; the machine's own modules come first
        }
        if layered and importer.target_library == 0 {
            ; (a target without a configuration file has its directory there too)
            ^^buf.Buf ob = buf.new(256)
            buf.add_str(ob, lib_root)
            buf.add_str(ob, "/targets/")
            buf.add_str(ob, importer.target)
            importer.target_library = strtab.intern(ob.data, ob.len as uword)
        }
        ; the platform profile of an llvm target: its own library files come first
        bool hosted = strings.compare(importer.target, "llvm64") == 0
        cross = false
        if strings.compare(importer.target, "llvm32") == 0 {
            ; llvm32: the platform is a triple profile, a file of the library; on a
            ; 32-bit machine, that machine's when nothing else is asked for
            if importer.triple == 0 and sizeof(pointer) == 4
                importer.triple = io_platform.host_triple()
            if not triple.load(importer.triple, lib_root) {
                out.err()
                out.puts("error: -triple ")
                if importer.triple != 0
                    out.puts(importer.triple)
                out.puts(": ")
                out.puts(triple.error_text)
                if triple.bad_key != 0 {
                    out.puts(": ")
                    out.puts(triple.bad_key)
                }
                out.nl()
                out.exit(1)
            }
        }
        else if importer.triple != 0 {
            if strings.compare(importer.triple, "mos-c64") == 0 and strings.compare(importer.target, "llvm16") == 0
                importer.triple_library = "c64"
            else if strings.compare(importer.triple, "z80-cpm") == 0 and strings.compare(importer.target, "llvm16") == 0
                importer.triple_library = "cpm"     ; (with -llvm: the LLVM IR of the CP/M library)
            else if hosted and (strings.compare(importer.triple, "arm64-apple-macosx") == 0
                    or strings.compare(importer.triple, "x86_64-apple-macosx") == 0
                    or strings.compare(importer.triple, "x86_64-unknown-linux-gnu") == 0
                    or strings.compare(importer.triple, "x86_64-pc-windows-msvc") == 0
                    or strings.compare(importer.triple, "aarch64-unknown-linux-gnu") == 0)
                cross = true        ; (clang is told the platform, in case it is not this machine)
            else {
                out.puts("error: unknown -triple for this target: ")
                out.puts(importer.triple)
                out.puts(" (p8p8 knows mos-c64 with -target llvm16, and with llvm64: arm64-apple-macosx, x86_64-apple-macosx, x86_64-unknown-linux-gnu, aarch64-unknown-linux-gnu, x86_64-pc-windows-msvc)")
                out.nl()
                out.exit(1)
            }
        }
        else if hosted {
            ; llvm64 is for the machine p8p8 runs on
            importer.triple = io_platform.host_triple()
            if importer.triple == 0
                importer.triple = "arm64-apple-macosx"
        }
        if irtext != 0 {
            ; the IR is there already: no front end
            if is_m68k
                types.set_target("m68k")
            else
                types.set_target(importer.family)
            if importer.m6809
                types.FLOAT_SIZE = 5        ; (the five bytes of the BASIC in the machine's ROM)
            if importer.i8086
                types.FLOAT_SIZE = 8        ; (an IEEE double)
            encoding.set_target(importer.family)
            if parser.scratch == 0
                parser.scratch = buf.new(64)        ; (the driver's own scratch buffer is the parser's)
            crumb.at("reading the IR file")
            ^^ir.Program irprog = irread.read(irtext, irsize, path)
            if irprog == 0
                out.exit(1)
            if strings.compare(irprog.target, importer.target) != 0 {
                out.err()
                out.puts(path)
                out.puts(": error: the IR is for target ")
                out.puts(irprog.target)
                out.puts(", not ")
                out.puts(importer.target)
                out.nl()
                out.exit(1)
            }
            if not target.loaded
                irprog.options = 0          ; (the options are a target file's; without one, the defaults)
            else if is_m68k
                irprog.options = target.m68k_options()
            ; the virtual registers that were moved into the zero page (irgen.zeropage_registers)
            ^^ir.Var rv = irprog.vars
            while rv != 0 {
                if rv.kind == ir.V_MEMVAR and strings.compare(rv.name, "cx16.r0") == 0 and target.number("virtual_registers", -1) >= 256 {
                    bool rok
                    long raddress
                    rok, raddress = target.parse_number(rv.init)
                    if rok and raddress < 256
                        irgen.vregs_moved_to = raddress
                }
                rv = rv.next
            }
            if opt_ir or opt_llvm or opt_build
                code_from_ir(irprog, irprog.name)
            return
        }
        crumb.at("reading the program")
        ^^importer.Module mainmod = importer.load_program(path)
        if opt_modules_file != 0
            write_module_list()
        if mainmod == 0
            out.exit(1)
        if opt_modules
            importer.list_modules()
        if diag.errors > 0
            out.exit(1)
        build_constants()
        lift_program()
        crumb.at("building the symbol table")
        symtab.build()
        if opt_symbols
            symtab.dump()
        if diag.errors > 0
            out.exit(1)
        crumb.at("resolving names")
        resolver.resolve_program()
        if diag.errors > 0
            out.exit(1)
        if is_m68k
            types.set_target("m68k")
        else
            types.set_target(importer.family)
        if importer.m6809
            types.FLOAT_SIZE = 5        ; (the five bytes of the BASIC in the machine's ROM)
        if importer.i8086
            types.FLOAT_SIZE = 8        ; (an IEEE double)
        types.far_bits = 0
        if target.loaded and target.number("far_address_bits", 0) != 0 {
            ; (only for the CPU that has the instructions: the one of -cpu, or the target's)
            ^^ubyte cpuname = gen6502.cpu_option
            if cpuname == 0
                cpuname = target.text("cpu")
            if cpuname != 0 and (strings.compare(cpuname, "65816") == 0 or strings.compare(cpuname, "45gs02") == 0
                    or strings.compare(cpuname, "65c816") == 0 or strings.compare(cpuname, "w65c816") == 0)
                types.far_bits = target.number("far_address_bits", 0) as ubyte
            ; (or for any CPU, where the memory is behind a portal of the machine's)
            if target.text("far_portal") != 0
                types.far_bits = target.number("far_address_bits", 0) as ubyte
        }
        encoding.set_target(importer.family)
        if opt_encoding != encoding.E_INVALID {
            encoding.library_default = encoding.target_default
            encoding.target_default = opt_encoding
        }
        crumb.at("typing the program")
        typer.run()
        crumb.at("checking the program")
        if importer.compat and not importer.upstream_target() and not target_is_file(opt_target) {
            buf.clear(parser.scratch)
            buf.add_str(parser.scratch, "the machine '")
            buf.add_str(parser.scratch, importer.target)
            buf.add_str(parser.scratch, "' is p8p8's: upstream's compiler does not have it built in (-compat)")
            buf.add_byte(parser.scratch, 0)
            diag.warning_at(0, 0, 0, parser.scratch.data)
        }
        checker.run()
        if diag.errors == 0
            warn.run()
        if (opt_ir or opt_llvm or opt_build) and diag.errors == 0
            generate_ir()
        if opt_ast {
            ^^importer.Module m = importer.modules
            while m != 0 {
                if not (opt_nolib and m.is_library) {
                    out.puts("; module ")
                    out.puts(m.name)
                    out.puts(" from ")
                    out.puts(m.file.name)
                    out.nl()
                    ast.dump(m.tree, 0)
                }
                m = m.next
            }
        }
    }

    ; -o file: the program file, as upstream has it.  Its directory is where all the
    ; output goes, and its name without the extension is the name of every output file
    ; in place of the main module's (build/game-c64.prg: also build/game-c64.asm).  An
    ; extension that is not the one the program gets by itself is given to it afterwards.
    ^^ubyte out_name = 0
    ^^ubyte out_ext = 0
    ^^ubyte built_ext = 0           ; the extension build() gave the program
    bool opt_warnshadow = false     ; -warnshadow: the assembler's warnings about symbols that hide others
    bool opt_overlayinfo = false    ; -overlayinfo: after a 6502 program is built, what of it could go into an overlay
    bool opt_noimage = false        ; -noimage: the program file as it is, not in the image of a cartridge
    bool opt_map = false            ; -map: after the build, the program's map (sizemap)
    ^^ir.Program map_prog = 0       ; the program that was built, for its map
    bool opt_meminfo = false        ; -meminfo: after a 6502 program is built, how much memory it takes and leaves
    ^^ubyte opt_depfile = 0         ; -depfile FILE: a rule for make, the program and every file it was built from
    bool opt_verbose = false        ; -verbose: say what is run, and let the assembler print its summary

    sub output_file(^^ubyte path) {
        long slash = -1
        long dot = -1
        long i = 0
        while path[i] != 0 {
            if path[i] == '/' or path[i] == '\\' {
                slash = i
                dot = -1
            }
            else if path[i] == '.'
                dot = i
            i++
        }
        if slash > 0
            outdir = strtab.intern(path, slash as uword)
        long start = slash + 1
        if dot > start {
            out_name = strtab.intern(path + start, (dot - start) as uword)
            out_ext = strtab.intern(path + dot, (i - dot) as uword)
        }
        else if i > start
            out_name = strtab.intern(path + start, (i - start) as uword)
    }

    ; does the name end in .p8ir?
    sub is_ir_file(^^ubyte path) -> bool {
        long n = buf.cstr_len(path)
        return n > 5 and buf.bytes_equal(path + n - 5, ".p8ir", 5)
    }

    ; the compTarget of an IR file's options; 0 when it has none
    sub ir_file_target(^^ubyte data, long size) -> ^^ubyte {
        long k = 0
        while k + 11 < size {
            if data[k] == '<' and data[k + 1] == 'V'
                break               ; (<VARS>: the options are behind us)
            if data[k] == 'c' and buf.bytes_equal(data + k, "compTarget=", 11) {
                long from = k + 11
                long upto = from
                while upto < size and data[upto] != '\n' and data[upto] != '\r'
                    upto++
                return strtab.intern(data + from, (upto - from) as uword)
            }
            k++
        }
        return 0
    }

    sub generate_ir() {
        ^^importer.Module mainmod = importer.modules
        crumb.at("generating the IR")
        ^^ir.Program p = irgen.generate(mainmod.name)
        if diag.errors > 0
            return
        code_from_ir(p, mainmod.name)
    }

    ; The libraries of the modules' %link directives, for the command that links: each
    ; once, at its last place, so that a library comes after those of the modules that
    ; import it (a linker that reads its libraries once, as GNU ld, needs that).
    sub add_link_libraries() {
        long total = 0
        ubyte round
        ^^pointer values = 0
        ^^buf.Buf one = buf.new(256)
        ; (counted first, then kept)
        for round in 0 to 1 {
            long at = 0
            ^^importer.Module m = importer.modules
            while m != 0 {
                ^^ast.Node d = m.tree.a
                while d != 0 {
                    if d.kind == ast.N_DIRECTIVE and d.name != 0 and strings.compare(d.name, "link") == 0 {
                        ^^ast.Node arg = d.a
                        while arg != 0 {
                            if arg.kind == ast.N_STR and arg.name != 0 {
                                if round == 1 {
                                    buf.clear(one)
                                    checker.link_argument(arg.name, m, one)
                                    values[at] = strtab.intern(one.data, one.len as uword)
                                }
                                at++
                            }
                            arg = arg.next
                        }
                    }
                    d = d.next
                }
                m = m.next
            }
            if round == 0 {
                total = at
                if total == 0
                    return
                values = mem.alloc(total * sizeof(pointer))
            }
        }
        long k
        long later
        for k in 0 to total - 1 {
            bool again = false
            for later in k + 1 to total - 1 {
                if values[later] == values[k]
                    again = true
            }
            if not again {
                buf.add_str(cmd, " \"")
                buf.add_str(cmd, values[k])
                buf.add_byte(cmd, '"')
            }
        }
    }

    ; What is asked for from the IR: the IR file, the LLVM IR, the assembly, the program.
    sub code_from_ir(^^ir.Program p, ^^ubyte oname) {
        if out_name != 0
            oname = out_name
        gen6502.out_name = out_name
        genz80.out_name = out_name
        bool is_llvm = buf.bytes_equal(importer.family, "llvm", 4)
        irprune.asmsubs_kept = not opt_own or is_llvm
        ; (a Z80, 6809 or 8086 machine: a routine in assembly that nothing uses is left
        ; out, and what assembly names is found by the names as the code generators
        ; write them)
        if is_i8086 or is_z80 or is_m6809 {
            irprune.asmsubs_kept = false
            irprune.mangled = true
        }
        crumb.at("removing unused code")
        if not opt_keepunused
            irprune.run(p)
        ^^buf.Buf b = buf.new(65536)
        map_prog = p
        if opt_asm and not is_z80 and not is_m6809 and not is_i8086 and (is_llvm or not opt_own) {
            out.err()
            out.puts("error: -asm: p8p8 writes no assembly for this target (it has a code generator for the 6502 family, the 68000, the Z80, the 6809 and the 8086)\n")
            out.exit(1)
        }
        if opt_build {
            ; what the build step starts from
            if is_z80 {
                buf.clear(b)
                crumb.at("generating Z80 code")
                genz80.generate(p, b)
                if genz80.errors > 0
                    out.exit(1)
                write_output(oname, ".asm", b)
            }
            else if is_i8086 {
                buf.clear(b)
                crumb.at("generating 8086 code")
                gen8086.generate(p, b)
                if gen8086.errors > 0
                    out.exit(1)
                write_output(oname, ".asm", b)
            }
            else if is_m6809 {
                buf.clear(b)
                crumb.at("generating 6809 code")
                gen6809.generate(p, b)
                if gen6809.errors > 0
                    out.exit(1)
                write_output(oname, ".asm", b)
            }
            else if is_llvm
                opt_llvm = true
            else if not opt_own
                opt_ir = true           ; (prog8c-llvm's back end starts from the IR file)
        }
        if opt_ir {
            ir.write(p, b)
            write_output(oname, ".p8ir", b)
        }
        if opt_llvm {
            buf.clear(b)
            crumb.at("generating LLVM IR")
            llvmgen.generate(p, b)
            if llvmgen.errors > 0
                out.exit(1)
            write_output(oname, ".ll", b)
        }
        if opt_own and is_m68k {
            ; p8p8's own 68000 code generator: assembly for vasm
            buf.clear(b)
            crumb.at("generating 68000 code")
            gen68k.generate(p, b)
            if gen68k.errors > 0
                out.exit(1)
            write_output(oname, ".asm", b)
        }
        else if opt_own and not is_llvm {
            ; p8p8's own 6502 code generator: assembly for 64tass
            buf.clear(b)
            crumb.at("generating 6502 code")
            gen6502.generate(p, b)
            if gen6502.errors > 0
                out.exit(1)
            write_output(oname, ".asm", b)
        }
        if opt_build and not opt_asm {
            crumb.at("building the program")
            build(oname, is_llvm)
            if out_ext != 0 and built_ext != 0 and strings.compare(out_ext, built_ext) != 0 {
                ; the program under the name that was asked for
                ^^buf.Buf fromb = buf.new(256)
                ^^buf.Buf tob = buf.new(256)
                if outdir != 0 {
                    buf.add_str(fromb, outdir)
                    buf.add_byte(fromb, '/')
                    buf.add_str(tob, outdir)
                    buf.add_byte(tob, '/')
                }
                buf.add_str(fromb, oname)
                buf.add_str(fromb, built_ext)
                buf.add_byte(fromb, 0)
                buf.add_str(tob, oname)
                buf.add_str(tob, out_ext)
                buf.add_byte(tob, 0)
                if not io_platform.move_file(fromb.data, tob.data) {
                    out.err()
                    out.puts("can't name the program ")
                    out.puts(tob.data)
                    out.nl()
                    out.exit(1)
                }
            }
            if opt_depfile != 0
                write_depfile(oname)
        }
    }

    ; -depfile: "program: file file ..." as make reads it, and every file as a target
    ; with nothing behind it, so that one that is gone later does not stop make.
    sub dep_name(^^buf.Buf db, ^^ubyte path) {
        long i = 0
        while path[i] != 0 {
            if path[i] == ' ' or path[i] == '#'
                buf.add_byte(db, '\\')
            else if path[i] == '$'
                buf.add_byte(db, '$')
            buf.add_byte(db, path[i])
            i++
        }
    }

    sub write_depfile(^^ubyte oname) {
        ^^buf.Buf db = buf.new(4096)
        ^^buf.Buf pb = buf.new(256)
        if outdir != 0 {
            buf.add_str(pb, outdir)
            buf.add_byte(pb, '/')
        }
        buf.add_str(pb, oname)
        if out_ext != 0 and built_ext != 0
            buf.add_str(pb, out_ext)
        else if built_ext != 0
            buf.add_str(pb, built_ext)
        buf.add_byte(pb, 0)
        dep_name(db, pb.data)
        buf.add_byte(db, ':')
        uword k = 0
        while k < deps.count {
            buf.add_str(db, " \\\n    ")
            dep_name(db, deps.get(k))
            k++
        }
        buf.add_byte(db, '\n')
        k = 0
        while k < deps.count {
            dep_name(db, deps.get(k))
            buf.add_str(db, ":\n")
            k++
        }
        if not io_platform.write_file(opt_depfile, db.data, db.len) {
            out.err()
            out.puts("cannot write ")
            out.puts(opt_depfile)
            out.nl()
            out.exit(1)
        }
    }

    ; 64tass lists the files it read (-M): all but the first, which is the assembly
    ; that p8c wrote itself, are files the program was built from.
    sub dep_assembler(^^ubyte path) {
        ^^ubyte text
        long size
        text, size = file_bytes(path)
        io_platform.delete_file(path)
        if text == 0
            return
        long i = 0
        while i < size and not (text[i] == ':' and (text[i + 1] == ' ' or text[i + 1] == '\n'))
            i++
        i++
        ^^buf.Buf nb = buf.new(256)
        bool first = true
        while i < size {
            ubyte c = text[i]
            if c == '\\' and i + 1 < size and text[i + 1] != '\n' and text[i + 1] != '\r' {
                buf.add_byte(nb, text[i + 1])
                i += 2
                continue
            }
            if c == ' ' or c == '\n' or c == '\r' or c == '\t' or c == '\\' {
                if nb.len != 0 {
                    if not first
                        deps.add_bytes(nb.data, nb.len)
                    first = false
                    buf.clear(nb)
                }
                i++
                continue
            }
            buf.add_byte(nb, c)
            i++
        }
        if nb.len != 0 and not first
            deps.add_bytes(nb.data, nb.len)
    }

    ; ---- -report: everything about one run of the compiler, in a directory ----
    ;
    ; The compiler starts itself with the same command line, has that run write its
    ; output and its files into the directory, and adds what a report of a problem
    ; needs: versions, the command, which files were loaded, and the program's own
    ; source files.  A second process, so that a run that crashes is reported too.

    ^^buf.Buf rep = 0               ; report.txt
    ^^buf.Buf rpath = 0

    sub report_path(str name) -> ^^ubyte {
        buf.clear(rpath)
        buf.add_str(rpath, opt_report)
        buf.add_byte(rpath, '/')
        buf.add_str(rpath, name)
        buf.add_byte(rpath, 0)
        return rpath.data
    }

    sub quoted(^^buf.Buf b, ^^ubyte text) {
        buf.add_byte(b, '"')
        buf.add_str(b, text)
        buf.add_byte(b, '"')
    }

    ; the whole file in memory, zero terminated; 0 when it can't be read
    sub file_bytes(^^ubyte path) -> ^^ubyte, long {
        long size = io_platform.file_size(path)
        if size < 0
            return 0, 0
        ^^ubyte data = mem.alloc(size + 1)
        long got = io_platform.read_file(path, data, size)
        if got != size
            return 0, 0
        data[size] = 0
        return data, size
    }

    ; the name of a file without its directories
    sub base_name(^^ubyte path) -> ^^ubyte {
        ^^ubyte base = path
        long k = 0
        while path[k] != 0 {
            if path[k] == '/' or path[k] == '\\'
                base = path + k + 1
            k++
        }
        return base
    }

    uword sources_copied = 0

    sub copy_source(^^ubyte path) {
        buf.add_str(rep, "  ")
        buf.add_str(rep, path)
        if opt_report_nosource {
            buf.add_byte(rep, '\n')
            return
        }
        ^^ubyte data
        long size
        data, size = file_bytes(path)
        buf.clear(rpath)
        buf.add_str(rpath, opt_report)
        buf.add_str(rpath, "/src/")
        buf.add_str(rpath, base_name(path))
        buf.add_byte(rpath, 0)
        if data != 0 and io_platform.write_file(rpath.data, data, size) {
            buf.add_str(rep, "  (copied to src/")
            buf.add_str(rep, base_name(path))
            buf.add_str(rep, ")\n")
            sources_copied++
        }
        else
            buf.add_str(rep, "  (could not be copied)\n")
    }

    ; (in the compiler that -report starts) the files that were loaded, one on a line,
    ; with L before those of the library and U before the program's own
    sub write_module_list() {
        ^^buf.Buf lb = buf.new(4096)
        ^^importer.Module m = importer.modules
        while m != 0 {
            if m.is_library
                buf.add_byte(lb, 'L')
            else
                buf.add_byte(lb, 'U')
            buf.add_byte(lb, ' ')
            buf.add_str(lb, m.file.name)
            buf.add_byte(lb, '\n')
            m = m.next
        }
        void io_platform.write_file(opt_modules_file, lb.data, lb.len)
    }

    sub make_report() {
        rep = buf.new(8192)
        rpath = buf.new(1024)
        ^^buf.Buf cb = buf.new(2048)
        bool windows = io_platform.is_windows()
        uword argc = sys.argc()
        uword i

        ; the directory, with out/ for what the run writes and src/ for the sources
        buf.add_str(cb, "mkdir ")
        quoted(cb, opt_report)
        buf.add_byte(cb, 0)
        if io_platform.run_command(cb.data) != 0 {
            out.err()
            out.puts("-report: can't make the directory (it must not exist yet): ")
            out.puts(opt_report)
            out.nl()
            out.exit(1)
        }
        buf.clear(cb)
        buf.add_str(cb, "mkdir ")
        quoted(cb, report_path("out"))
        buf.add_byte(cb, 0)
        void io_platform.run_command(cb.data)
        if not opt_report_nosource {
            buf.clear(cb)
            buf.add_str(cb, "mkdir ")
            quoted(cb, report_path("src"))
            buf.add_byte(cb, 0)
            void io_platform.run_command(cb.data)
        }

        ; versions
        ^^buf.Buf saved = out.current
        out.flush()
        out.current = rep
        print_version()
        out.current = saved
        buf.add_str(rep, "host: ")
        ^^ubyte host = io_platform.host_triple()
        if host == 0
            host = "unknown"
        buf.add_str(rep, host)
        buf.add_str(rep, "\ncommand: p8c")
        for i in 1 to argc - 1 {
            if i < argc {
                buf.add_byte(rep, ' ')
                buf.add_str(rep, sys.argv(i))
            }
        }
        buf.add_byte(rep, '\n')

        ; the same command again, without -report, its files and its output in the directory
        buf.clear(cb)
        if windows
            buf.add_byte(cb, '"')       ; (cmd takes the outermost quotes away)
        quoted(cb, program_path())
        i = 1
        while i < argc {
            ^^ubyte arg = sys.argv(i)
            ^^ubyte plain_arg = arg
            if arg[0] == '-' and arg[1] == '-' and arg[2] != 0
                plain_arg = arg + 1
            if strings.compare(plain_arg, "-report") == 0
                i++
            else if strings.compare(plain_arg, "-reportnosource") != 0 {
                buf.add_byte(cb, ' ')
                quoted(cb, arg)
            }
            i++
        }
        buf.add_str(cb, " -verbose -traceimports -out ")
        quoted(cb, report_path("out"))
        buf.add_str(cb, " -reportmodules ")
        quoted(cb, report_path("modules.txt"))
        buf.add_str(cb, " > ")
        quoted(cb, report_path("output.txt"))
        buf.add_str(cb, " 2>&1")
        if windows
            buf.add_byte(cb, '"')
        buf.add_byte(cb, 0)
        ubyte status = io_platform.run_command(cb.data)
        buf.add_str(rep, "exit status: ")
        buf.add_long(rep, status)
        if status == 70
            buf.add_str(rep, " (the compiler crashed: see output.txt)")
        else if status == 255
            buf.add_str(rep, " (the compiler could not be started, or was stopped)")
        buf.add_str(rep, "\nwhat it printed is in output.txt, the files it wrote are in out/\n")

        ; the files of the program
        buf.add_str(rep, "\nsource files of the program:\n")
        ^^ubyte list
        long list_size
        list, list_size = file_bytes(report_path("modules.txt"))
        ^^buf.Buf libs = buf.new(4096)
        if list != 0 and list_size > 0 {
            long at = 0
            while at < list_size {
                long eol = at
                while list[eol] != 0 and list[eol] != '\n'
                    eol++
                list[eol] = 0
                if list[at] == 'U'
                    copy_source(list + at + 2)
                else if list[at] == 'L' {
                    buf.add_str(libs, "  ")
                    buf.add_str(libs, list + at + 2)
                    buf.add_byte(libs, '\n')
                }
                at = eol + 1
            }
        }
        else {
            ; the run did not get as far as loading the program: what the command names
            for i in 0 to file_count - 1 {
                if i < file_count
                    copy_source(files[i])
            }
        }
        if opt_report_nosource
            buf.add_str(rep, "(not copied: -reportnosource)\n")
        if libs.len > 0 {
            buf.add_str(rep, "\nlibrary modules that were loaded:\n")
            buf.add_bytes(rep, libs.data, libs.len)
        }
        buf.add_str(rep, "\nthe tools (what they say of themselves is in tools.txt)\n")
        if not io_platform.write_file(report_path("report.txt"), rep.data, rep.len) {
            out.err()
            out.puts("-report: can't write into ")
            out.puts(opt_report)
            out.nl()
            out.exit(1)
        }
        void io_platform.remove(report_path("modules.txt"))
        buf.clear(cb)
        buf.add_str(cb, "64tass --version > ")
        quoted(cb, report_path("tools.txt"))
        buf.add_str(cb, " 2>&1")
        buf.add_byte(cb, 0)
        void io_platform.run_command(cb.data)
        buf.clear(cb)
        buf.add_str(cb, "clang --version >> ")
        quoted(cb, report_path("tools.txt"))
        buf.add_str(cb, " 2>&1")
        buf.add_byte(cb, 0)
        void io_platform.run_command(cb.data)

        out.puts("report written to ")
        out.puts(opt_report)
        out.puts(": the run ended with status ")
        out.putl(status)
        out.puts(", what it printed is in output.txt")
        out.nl()
        if sources_copied > 0 {
            out.puts("it contains the program's source files (")
            out.putl(sources_copied)
            out.puts(", in src/); -reportnosource leaves them out")
            out.nl()
        }
        out.exit(status)
    }

    ; ---- building and running ----
    ;
    ; The compilers and emulators are other programs, started through the shell, which
    ; also fills in the directories: LLVM_MOS (default ~/.local/llvm-mos) for llvm16,
    ; WASI_SYSROOT and P8P8_WASM_CLANG (default Homebrew's wasi-libc and llvm) for llvm32,
    ; P8P8_RUNTIME (default runtime) for the Commodore 64 support source.

    ^^buf.Buf cmd = 0

    ; "dir/name" of the output files, quoted for the shell, into cmd
    ; %breakpoint: after the labels in the file for VICE's monitor come the commands that
    ; set a breakpoint at each p8_breakpoint_N, as upstream writes them
    ; <name>.bankedcalls: the call-site IDs of the extsubs with a bank selector subroutine
    sub banked_calls_file(^^ubyte name) {
        ^^buf.Buf text = irgen.banked_calls()
        if text == 0
            return
        ^^buf.Buf path = buf.new(256)
        if outdir != 0 {
            buf.add_str(path, outdir)
            buf.add_byte(path, '/')
        }
        buf.add_str(path, name)
        buf.add_str(path, ".bankedcalls")
        buf.add_byte(path, 0)
        void io_platform.write_file(path.data, text.data, text.len)
    }

    sub breakpoint_list(^^ubyte name) {
        ^^buf.Buf path = buf.new(256)
        if outdir != 0 {
            buf.add_str(path, outdir)
            buf.add_byte(path, '/')
        }
        buf.add_str(path, name)
        buf.add_str(path, ".vice-mon-list")
        buf.add_byte(path, 0)
        long capacity = 4 * 1024 * 1024
        ^^ubyte text = mem.alloc(capacity)
        long length = io_platform.read_file(path.data, text, capacity - 4096)
        if length <= 0
            return
        ^^buf.Buf list = buf.new(1024)
        buf.add_str(list, "; breakpoint list now follows\n; ")
        buf.add_long(list, gen6502.breakpoints)
        buf.add_str(list, " breakpoints have been defined\ndel\n")
        ; a label's line is "al <address> .<name>"
        long at = 0
        while at < length {
            long stop = at
            while stop < length and text[stop] != '\n'
                stop++
            long k = at
            bool found = false
            while k + 14 <= stop {
                if buf.bytes_equal(text + k, "p8_breakpoint_", 14) {
                    found = true
                    break
                }
                k++
            }
            if found and stop - at > 4 and text[at] == 'a' and text[at + 1] == 'l' and text[at + 2] == ' ' {
                buf.add_str(list, "break $")
                k = at + 3
                while k < stop and text[k] != ' ' {
                    buf.add_byte(list, text[k])
                    k++
                }
                buf.add_byte(list, '\n')
            }
            at = stop + 1
        }
        if length + list.len < capacity {
            long n
            for n in 0 to list.len - 1
                text[length + n] = list.data[n]
            void io_platform.write_file(path.data, text, length + list.len)
        }
    }

    ; A TRS-80 command file from the plain image name.bin: load records (1, the length of
    ; what follows less 2 with 0 for 256, the address, up to 256 bytes less the address),
    ; then the record that starts the program (2, 2, its address).
    sub cmd_file(^^ubyte name, ^^ubyte extension, long address) {
        ^^buf.Buf pathb = buf.new(256)
        if outdir != 0 {
            buf.add_str(pathb, outdir)
            buf.add_byte(pathb, '/')
        }
        buf.add_str(pathb, name)
        buf.add_str(pathb, ".bin")
        buf.add_byte(pathb, 0)
        ^^ubyte image
        long size
        image, size = file_bytes(pathb.data)
        if image == 0 {
            out.err()
            out.puts("can't read ")
            out.puts(pathb.data)
            out.nl()
            out.exit(1)
        }
        ^^buf.Buf cb = buf.new(size + size / 60 + 16)
        long start = address
        long at = 0
        while at < size {
            long n = size - at
            if n > 254
                n = 254
            buf.add_byte(cb, 1)
            buf.add_byte(cb, ((n + 2) & 255) as ubyte)
            buf.add_byte(cb, (address & 255) as ubyte)
            buf.add_byte(cb, ((address >> 8) & 255) as ubyte)
            buf.add_bytes(cb, image + at, n)
            at += n
            address += n
        }
        buf.add_byte(cb, 2)
        buf.add_byte(cb, 2)
        buf.add_byte(cb, (start & 255) as ubyte)
        buf.add_byte(cb, ((start >> 8) & 255) as ubyte)
        write_output(name, extension, cb)
    }

    ; The overlays of a Z80 program as files of their own beside it (the target's
    ; overlay_files is their extension without the number: "ov" gives name.ov1,
    ; name.ov2): each in the load records of a command file, at the window's address,
    ; for the DOS's own loader to put into the memory that the program has brought there.
    sub overlay_cmd_files(^^ubyte name) {
        ^^ubyte ext = target.text("overlay_files")
        ubyte n
        for n in 1 to genz80.overlay_max {
            long size = io_platform.file_size(z80_overlay_path(name, n))
            if size > 0 {
                ^^ubyte image
                image, size = file_bytes(z80_overlay_path(name, n))
                ^^buf.Buf cb = buf.new(size + size / 60 + 16)
                long start = target.number("overlay_window_start", $8000)
                long address = start
                long at = 0
                while at < size {
                    long count = size - at
                    if count > 254
                        count = 254
                    buf.add_byte(cb, 1)
                    buf.add_byte(cb, ((count + 2) & 255) as ubyte)
                    buf.add_byte(cb, (address & 255) as ubyte)
                    buf.add_byte(cb, ((address >> 8) & 255) as ubyte)
                    buf.add_bytes(cb, image + at, count)
                    at += count
                    address += count
                }
                buf.add_byte(cb, 2)
                buf.add_byte(cb, 2)
                buf.add_byte(cb, (start & 255) as ubyte)
                buf.add_byte(cb, ((start >> 8) & 255) as ubyte)
                ^^buf.Buf eb = buf.new(32)
                buf.add_byte(eb, '.')
                buf.add_str(eb, ext)
                buf.add_long(eb, n)
                buf.add_byte(eb, 0)
                write_output(name, eb.data, cb)
            }
            if n == 255
                break
        }
    }

    ; A ZX Spectrum tape file (.tap) of a Z80 program (output_format = tap): the plain
    ; image name.bin behind a BASIC program of one line that makes room for it, loads
    ; it and calls it:
    ;     10 CLEAR address-1: LOAD "" CODE: RANDOMIZE USR address
    ; A tape file is blocks, each its length (2 bytes), a flag (0 a header, 255 data),
    ; the bytes, and all of them from the flag on combined with exclusive or.  A file
    ; on tape is two blocks: a header of 17 bytes and the data.
    sub tap_file(^^ubyte name, ^^ubyte extension, long address) {
        ^^buf.Buf pathb = buf.new(256)
        if outdir != 0 {
            buf.add_str(pathb, outdir)
            buf.add_byte(pathb, '/')
        }
        buf.add_str(pathb, name)
        buf.add_str(pathb, ".bin")
        buf.add_byte(pathb, 0)
        ^^ubyte image
        long size
        image, size = file_bytes(pathb.data)
        if image == 0 {
            out.err()
            out.puts("can't read ")
            out.puts(pathb.data)
            out.nl()
            out.exit(1)
        }
        if address + size > 65536 {
            out.err()
            out.puts("error: the program does not fit in the memory above its load address\n")
            out.exit(1)
        }
        ; the BASIC line
        ^^buf.Buf line = buf.new(96)
        buf.add_byte(line, $fd)                     ; CLEAR
        tap_number(line, address - 1)
        buf.add_byte(line, ':')
        buf.add_byte(line, $ef)                     ; LOAD
        buf.add_byte(line, '"')
        buf.add_byte(line, '"')
        buf.add_byte(line, $af)                     ; CODE
        buf.add_byte(line, ':')
        buf.add_byte(line, $f9)                     ; RANDOMIZE
        buf.add_byte(line, $c0)                     ; USR
        tap_number(line, address)
        buf.add_byte(line, 13)
        ^^buf.Buf basic = buf.new(128)
        buf.add_byte(basic, 0)                      ; line 10 (the high byte first)
        buf.add_byte(basic, 10)
        buf.add_byte(basic, (line.len & 255) as ubyte)
        buf.add_byte(basic, (line.len >> 8) as ubyte)
        buf.add_bytes(basic, line.data, line.len)
        ^^buf.Buf tb = buf.new(size + 256)
        ; (a BASIC program: it starts by itself at line 10; its variables begin at its end)
        tap_header(tb, 0, name, basic.len, 10, basic.len)
        tap_block(tb, 255, basic.data, basic.len)
        ; (bytes: where they go, and 32768 as the ROM's SAVE writes it)
        tap_header(tb, 3, name, size, address, 32768)
        tap_block(tb, 255, image, size)
        ; (the overlays, each a block without a header, in the order of their numbers:
        ; the program's first instructions load them into their memory)
        if genz80.overlay_max != 0 {
            ubyte n
            for n in 1 to genz80.overlay_max {
                long osize = io_platform.file_size(z80_overlay_path(name, n))
                if osize > 0 {
                    ^^ubyte obytes
                    obytes, osize = file_bytes(z80_overlay_path(name, n))
                    tap_block(tb, 255, obytes, osize)
                }
                if n == 255
                    break
            }
        }
        write_output(name, extension, tb)
    }

    ; the file that the assembler writes for overlay n of a Z80 program: name_p8ov_n.bin
    sub z80_overlay_path(^^ubyte name, ubyte n) -> ^^ubyte {
        if z80_path == 0
            z80_path = buf.new(1024)
        buf.clear(z80_path)
        if outdir != 0 {
            buf.add_str(z80_path, outdir)
            buf.add_byte(z80_path, '/')
        }
        buf.add_str(z80_path, name)
        buf.add_str(z80_path, "_p8ov_")
        buf.add_long(z80_path, n)
        buf.add_str(z80_path, ".bin")
        buf.add_byte(z80_path, 0)
        return z80_path.data
    }
    ^^buf.Buf z80_path = 0

    ; A Z80 program with overlays, after the assembler: does the main program end below
    ; the window, and does each overlay fit?  With -meminfo (and -verbose), what each
    ; takes and leaves.  The assembler's map has the addresses.
    sub z80_memory(^^ubyte name) {
        if ov_front == 0 {
            ov_front = buf.new(4096)
            ov_path = buf.new(1024)
            ov_ext = buf.new(64)
            ov_file = buf.new(65536)
        }
        ^^ubyte data
        long size
        data, size = map_file(name, ".map", not opt_map)
        sizemap.read_z80asm(data, size)
        long first = target.number("load_address", $0100)
        long last = sizemap.value("p8_bss_end")
        ; (a program that zcc links: the last byte of all its sections outside the overlays)
        long zcc_end = sizemap.value("__BSS_END_tail")
        if zcc_end > last and zcc_end <= 65536
            last = zcc_end
        long window = genz80.overlay_end - genz80.overlay_start
        bool show = opt_meminfo or opt_verbose
        bool failed = false
        if show {
            out.puts("memory of ")
            out.puts(name)
            out.puts(" (")
            out.puts(importer.target)
            out.puts("):")
            out.nl()
            out.puts("  main program  ")
            report_hex(first)
            out.putc('-')
            report_hex(last - 1)
            report_number(last - first, 7)
            out.puts(" bytes with its variables")
            if genz80.overlay_max != 0 and last <= genz80.overlay_start {
                out.puts(", ")
                report_number(genz80.overlay_start - last, 1)
                out.puts(" free below ")
                report_hex(genz80.overlay_start)
            }
            out.nl()
        }
        if genz80.overlay_max == 0
            return
        if last > genz80.overlay_start and first < genz80.overlay_start {
            out.err()
            out.puts("error: the main program and its variables reach the overlays' memory by ")
            report_number(last - genz80.overlay_start, 1)
            out.puts(" bytes\n")
            out.std()
            failed = true
        }
        ubyte n
        for n in 1 to genz80.overlay_max {
            long osize = io_platform.file_size(z80_overlay_path(name, n))
            if osize > 0 {
                if show {
                    out.puts("  overlay ")
                    report_number(n, 3)
                    out.puts("   ")
                    report_hex(genz80.overlay_start)
                    out.putc('-')
                    report_hex(genz80.overlay_start + osize - 1)
                    report_number(osize, 7)
                    out.puts(" bytes")
                    if osize <= window {
                        out.puts(", ")
                        report_number(window - osize, 1)
                        out.puts(" free of ")
                        report_number(window, 1)
                    }
                    out.nl()
                }
                if osize > window {
                    out.err()
                    out.puts("error: overlay ")
                    report_number(n, 1)
                    out.puts(" is too large by ")
                    report_number(osize - window, 1)
                    out.puts(" bytes\n")
                    out.std()
                    failed = true
                }
            }
            if n == 255
                break
        }
        if show {
            long stubs_from = sizemap.value("p8ov_ways")
            long stubs_to = sizemap.value("p8ov_ways_end")
            if stubs_from >= 0 and stubs_to >= stubs_from {
                out.puts("  for them in main memory ")
                report_number(stubs_to - stubs_from, 1)
                out.puts(" bytes\n")
            }
        }
        if failed
            out.exit(1)
    }

    ; the files of the overlays are in the tape file now
    sub z80_overlay_files_remove(^^ubyte name) {
        ubyte n
        for n in 1 to genz80.overlay_max {
            if io_platform.file_size(z80_overlay_path(name, n)) >= 0
                io_platform.delete_file(z80_overlay_path(name, n))
            if n == 255
                break
        }
    }

    ; a number in a BASIC line: its digits, then 14 and the five bytes of its value
    sub tap_number(^^buf.Buf b, long value) {
        ubyte[6] digits
        ubyte n = 0
        long v = value
        repeat {
            digits[n] = '0' + (v % 10) as ubyte
            n++
            v /= 10
            if v == 0
                break
        }
        while n != 0 {
            n--
            buf.add_byte(b, digits[n])
        }
        buf.add_byte(b, 14)
        buf.add_byte(b, 0)
        buf.add_byte(b, 0)
        buf.add_byte(b, (value & 255) as ubyte)
        buf.add_byte(b, ((value >> 8) & 255) as ubyte)
        buf.add_byte(b, 0)
    }

    ; a tape header: the kind of file (0 a program, 3 bytes), its name in ten
    ; characters, its length and two numbers that depend on the kind
    sub tap_header(^^buf.Buf b, ubyte kind, ^^ubyte name, long length, long first, long second) {
        ^^buf.Buf h = buf.new(32)
        buf.add_byte(h, kind)
        ubyte i = 0
        while i < 10 and name[i] != 0 {
            buf.add_byte(h, name[i])
            i++
        }
        while i < 10 {
            buf.add_byte(h, ' ')
            i++
        }
        buf.add_byte(h, (length & 255) as ubyte)
        buf.add_byte(h, ((length >> 8) & 255) as ubyte)
        buf.add_byte(h, (first & 255) as ubyte)
        buf.add_byte(h, ((first >> 8) & 255) as ubyte)
        buf.add_byte(h, (second & 255) as ubyte)
        buf.add_byte(h, ((second >> 8) & 255) as ubyte)
        tap_block(b, 0, h.data, h.len)
    }

    sub tap_block(^^buf.Buf b, ubyte flag, ^^ubyte bytes, long count) {
        long total = count + 2
        buf.add_byte(b, (total & 255) as ubyte)
        buf.add_byte(b, ((total >> 8) & 255) as ubyte)
        buf.add_byte(b, flag)
        buf.add_bytes(b, bytes, count)
        ubyte sum = flag
        long k
        for k in 0 to count - 1
            sum ^= bytes[k]
        buf.add_byte(b, sum)
    }

    ; A DECB file of a program with code above the ROMs' address (gen6809, "Code in
    ; that memory"): LOADM can only load what is below, so the records for the memory
    ; above are taken out and put after the record that ends the file, where LOADM
    ; does not look: each as its length, its address and its bytes, and a length of 0
    ; last.  The program's first instructions read them from there.
    sub decb_upper(^^ubyte name, ^^ubyte extension) {
        ^^buf.Buf pathb = buf.new(256)
        if outdir != 0 {
            buf.add_str(pathb, outdir)
            buf.add_byte(pathb, '/')
        }
        buf.add_str(pathb, name)
        buf.add_str(pathb, extension)
        buf.add_byte(pathb, 0)
        ^^ubyte image
        long size
        image, size = file_bytes(pathb.data)
        if image == 0 {
            out.err()
            out.puts("can't read ")
            out.puts(pathb.data)
            out.nl()
            out.exit(1)
        }
        long above = target.number("rom_start", $8000)
        ^^buf.Buf low = buf.new(size + 16)
        ^^buf.Buf high = buf.new(size + 16)
        long at = 0
        while at + 5 <= size and image[at] == 0 {
            long n = (image[at + 1] as long) * 256 + image[at + 2]
            long address = (image[at + 3] as long) * 256 + image[at + 4]
            if address >= above {
                if n != 0
                    buf.add_bytes(high, image + at + 1, n + 4)
            }
            else
                buf.add_bytes(low, image + at, n + 5)
            at += n + 5
        }
        if at + 5 > size {
            out.err()
            out.puts("error: the assembler's file is not a DECB file with an end: ")
            out.puts(pathb.data)
            out.nl()
            out.exit(1)
        }
        buf.add_bytes(low, image + at, 5)
        buf.add_bytes(low, high.data, high.len)
        repeat 4
            buf.add_byte(low, 0)
        write_output(name, extension, low)
    }

    sub add_output(^^ubyte name, ^^ubyte extension) {
        buf.add_byte(cmd, '"')
        if outdir != 0 {
            buf.add_str(cmd, outdir)
            buf.add_byte(cmd, '/')
        }
        buf.add_str(cmd, name)
        buf.add_str(cmd, extension)
        buf.add_byte(cmd, '"')
    }

    ; ---- a program with overlays (gen6502, "overlays") ----
    ; cmd holds the assembler's command up to its output.  The assembly is assembled once
    ; for every overlay and last for the main program (prog8_overlay = n: that part is
    ; there, the others are virtual).  The run for overlay n writes the main program too,
    ; with the overlay behind it at the window's address; its bytes are cut out of that.
    ; Then name.non is written, the main program and the overlays as records of 64tass's
    ; nonlinear format (length, address, bytes), each overlay after a record of one byte
    ; that chooses it (the target's "overlay_select": on the X16 the RAM bank's
    ; register), and the target's loader is assembled as name.prg.
    ^^buf.Buf ov_front = 0
    ^^buf.Buf ov_path = 0
    ^^buf.Buf ov_file = 0
    ^^buf.Buf ov_ext = 0
    long[256] ov_sizes              ; the bytes of each overlay's code
    long ov_loader_size = 0
    long ov_file_size = 0
    ^^ubyte[8] ov_dirs              ; -ovpath: where else the loader looks for the file
    ubyte ov_dirs_count = 0
    ^^buf.Buf ov_try = 0

    ; the path the overlay file is written to: name.non, or what -ovname gave
    sub ov_non(^^ubyte name) -> ^^ubyte {
        if gen6502.ov_name != 0
            return ov_output(gen6502.ov_name, "")
        return ov_output(name, ".non")
    }

    ; a name for the loader to try, into its source: the length and the text, with the
    ; directory in front (0: none) the way the X16's DOS wants it, "//dir/:name"
    sub ov_candidate(^^ubyte name, ^^ubyte dir) {
        if ov_try == 0
            ov_try = buf.new(512)
        buf.clear(ov_try)
        if dir != 0 {
            long dl = strings.length(dir)
            while dl > 0 and dir[dl - 1] == ':'
                dl--
            buf.add_bytes(ov_try, dir, dl)
            if dl == 0 or dir[dl - 1] != '/'
                buf.add_byte(ov_try, '/')
            buf.add_byte(ov_try, ':')
        }
        if gen6502.ov_name != 0
            buf.add_str(ov_try, gen6502.ov_name)
        else {
            buf.add_str(ov_try, name)
            buf.add_str(ov_try, ".non")
        }
        if ov_try.len > 255 {
            out.err()
            out.puts("-ovpath: a directory and the overlay file's name are more than 255 characters")
            out.nl()
            out.exit(1)
        }
        buf.add_str(ov_file, "    .byte  ")
        buf.add_long(ov_file, ov_try.len)
        buf.add_byte(ov_file, ',')
        buf.add_byte(ov_try, 0)
        gen6502.petscii_text(ov_file, ov_try.data)
        buf.add_byte(ov_file, '\n')
    }

    ; the value of a label in the assembler's list ("al C:0817 .name"), or -1
    sub label_value(^^ubyte data, long size, str name) -> long {
        long length = strings.length(name)
        long k = 0
        while k < size - length - 1 {
            if data[k] == '.' and label_is(data + k + 1, name, length) and (data[k + 1 + length] == '\n' or data[k + 1 + length] == '\r') {
                long e = k - 1
                while e > 0 and data[e] == ' '
                    e--
                long first = e
                while first > 0 and hex_value(data[first - 1]) >= 0
                    first--
                long value = 0
                while first <= e {
                    value = value * 16 + hex_value(data[first])
                    first++
                }
                return value
            }
            k++
        }
        return -1
    }

    ; (the list has a colon where a name has a dot between its scopes)
    sub label_is(^^ubyte listed, ^^ubyte name, long length) -> bool {
        long k
        for k in 0 to length - 1 {
            if listed[k] != name[k] and not (listed[k] == ':' and name[k] == '.')
                return false
        }
        return true
    }

    sub report_number(long value, ubyte width) {
        buf.clear(ov_ext)
        buf.add_long(ov_ext, value)
        long pad = width as long - ov_ext.len
        while pad > 0 {
            out.putc(' ')
            pad--
        }
        buf.add_byte(ov_ext, 0)
        out.puts(ov_ext.data)
    }

    sub report_hex(long value) {
        out.putc('$')
        byte shift = 12
        while shift >= 0 {
            out.putc(buf.hex_digit(((value >> shift) & 15) as ubyte))
            shift -= 4
        }
    }

    ; a block's or a subroutine's name as the source has it (without p8b_ and p8s_)
    sub report_name(^^ubyte name) {
        long k = 0
        bool at_start = true
        ubyte width = 0
        while name[k] != 0 {
            if at_start and name[k] == 'p' and name[k + 1] == '8' and (name[k + 2] == 'b' or name[k + 2] == 's') and name[k + 3] == '_'
                k += 4
            at_start = name[k] == '.'
            out.putc(name[k])
            width++
            k++
        }
        while width < 32 {
            out.putc(' ')
            width++
        }
    }

    ; What is in overlay n: its blocks, and the subroutines that are there by themselves,
    ; each with its bytes.  They follow each other in the overlay, so an entry's size is
    ; from where it begins (the assembler's list of labels) to where the next one does.
    const ubyte CONTENTS = 128
    ^^pointer content_names = 0
    long[CONTENTS] content_starts

    sub overlay_contents(ubyte n, ^^ubyte labels, long labels_size) {
        if content_names == 0
            content_names = mem.alloc(CONTENTS as long * sizeof(pointer))
        ubyte count = 0
        ^^ir.Block bl = gen6502.prog.blocks
        while bl != 0 {
            if bl.overlay == n {
                if bl.subs != 0 or bl.chunks != 0
                    count = content_add(count, bl.name, labels, labels_size)
            }
            else {
                ^^ir.Sub s = bl.subs
                while s != 0 {
                    if s.overlay == n and gen6502.parent_of(bl, s) == 0
                        count = content_add(count, s.name, labels, labels_size)
                    s = s.next
                }
            }
            bl = bl.next
        }
        buf.clear(ov_ext)
        buf.add_str(ov_ext, "p8ov_strings_and_arrays_")
        buf.add_long(ov_ext, n)
        buf.add_byte(ov_ext, 0)
        ^^ubyte data_label = strtab.intern_cstr(ov_ext.data)
        long data_start = label_value(labels, labels_size, data_label)
        if data_start >= 0 and data_start < gen6502.overlay_start + ov_sizes[n]
            count = content_add(count, data_label, labels, labels_size)
        if count < 2
            return              ; (one thing: the overlay's line says it all)
        ubyte k
        for k in 0 to count - 1 {
            ; the next one that begins after this one, or the overlay's end
            long finish = gen6502.overlay_start + ov_sizes[n]
            ubyte other
            for other in 0 to count - 1 {
                if content_starts[other] > content_starts[k] and content_starts[other] < finish
                    finish = content_starts[other]
            }
            out.puts("      ")
            if content_names[k] == data_label
                out.puts("(its strings and arrays)        ")
            else
                report_name(content_names[k])
            report_number(finish - content_starts[k], 6)
            out.nl()
        }
    }

    sub content_add(ubyte count, ^^ubyte name, ^^ubyte labels, long labels_size) -> ubyte {
        long start = label_value(labels, labels_size, name)
        if start < 0 or count == CONTENTS
            return count
        content_names[count] = name
        content_starts[count] = start
        return count + 1
    }

    ; -overlayinfo: every block that has code in main memory with its bytes, and whether
    ; it could go into an overlay (what gen6502.overlay_verdicts found); under a block
    ; that cannot go as a whole, its larger subroutines one by one.  Sizes are from where
    ; a block or a subroutine begins in the assembler's list of labels to the next one.
    const uword INFO_STARTS = 2048
    ^^long info_starts = 0
    uword info_count = 0

    sub info_next(long start, long otherwise) -> long {
        long best = otherwise
        uword k = 0
        while k < info_count {
            if info_starts[k] > start and info_starts[k] < best
                best = info_starts[k]
            k++
        }
        return best
    }

    sub info_line(^^ubyte name, ubyte indent, long bytes, ubyte overlay, ^^ubyte why_not, bool keeps_data) {
        ubyte k
        for k in 1 to indent
            out.putc(' ')
        report_name(name)
        if overlay != 0
            out.puts("      ")
        else
            report_number(bytes, 6)
        out.puts("   ")
        if overlay != 0 {
            out.puts("in overlay ")
            report_number(overlay, 1)
        }
        else if why_not != 0 {
            out.puts("no: ")
            out.puts(why_not)
        }
        else if keeps_data and (target.image_size() != 0 or target.text("overlay_return") == 0) {
            out.puts("no: its assembly keeps variables in its own code")
            if target.image_size() != 0
                out.puts(" (an overlay is ROM here)")
            else
                out.puts(" (an overlay is copied in afresh here)")
        }
        else
            out.puts("yes")
        out.nl()
    }

    sub overlay_info(^^ubyte name) {
        if ov_front == 0 {
            ov_front = buf.new(4096)
            ov_path = buf.new(1024)
            ov_ext = buf.new(64)
            ov_file = buf.new(65536)
        }
        if io_platform.file_size(ov_output(name, ".vice-mon-list")) <= 0
            return
        ^^ubyte labels
        long labels_size
        labels, labels_size = ov_read(ov_path.data)
        long finish = label_value(labels, labels_size, "prog8_program_end")
        if info_starts == 0
            info_starts = mem.alloc(INFO_STARTS as long * 4)
        ; where everything begins that is in main memory
        info_count = 0
        ^^ir.Block bl = gen6502.prog.blocks
        while bl != 0 {
            long start = label_value(labels, labels_size, bl.name)
            if start >= 0 and bl.overlay == 0 and info_count < INFO_STARTS {
                info_starts[info_count] = start
                info_count++
            }
            ^^ir.Sub s = bl.subs
            while s != 0 {
                start = label_value(labels, labels_size, s.name)
                if start >= 0 and s.overlay == 0 and info_count < INFO_STARTS {
                    info_starts[info_count] = start
                    info_count++
                }
                s = s.next
            }
            bl = bl.next
        }
        ; (the thunks and what else follows the blocks end the last of them)
        long after = label_value(labels, labels_size, "run_global_inits")
        if after >= 0 and info_count < INFO_STARTS {
            info_starts[info_count] = after
            info_count++
        }
        after = label_value(labels, labels_size, "p8ov_thunks_start")
        if after >= 0 and info_count < INFO_STARTS {
            info_starts[info_count] = after
            info_count++
        }
        out.puts("what could go into an overlay, of ")
        out.puts(name)
        out.puts(" (")
        out.puts(importer.target)
        out.puts("):")
        out.nl()
        bl = gen6502.prog.blocks
        while bl != 0 {
            start = label_value(labels, labels_size, bl.name)
            if start >= 0 and bl.overlay == 0 {
                ; the block's bytes: to the next block (its own subroutines are inside it)
                long block_end = finish
                uword k = 0
                ^^ir.Block other = gen6502.prog.blocks
                while other != 0 {
                    long other_start = label_value(labels, labels_size, other.name)
                    if other != bl and other.overlay == 0 and other_start > start and other_start < block_end
                        block_end = other_start
                    other = other.next
                }
                if after >= 0 and after > start and after < block_end
                    block_end = after
                long run_inits = label_value(labels, labels_size, "run_global_inits")
                if run_inits > start and run_inits < block_end
                    block_end = run_inits
                long bytes = block_end - start
                if bytes > 0 {
                    bool whole = bl.why_not == 0 and strings.compare(bl.name, "p8b_main") != 0
                    if strings.compare(bl.name, "p8b_main") == 0
                        info_line(bl.name, 2, bytes, 0, "main stays; its subroutines can go one by one", false)
                    else
                        info_line(bl.name, 2, bytes, 0, bl.why_not, bl.keeps_data)
                    if not whole and not bl.library {
                        ; a block of the program that stays: its subroutines of some size
                        s = bl.subs
                        while s != 0 {
                            long sub_start = label_value(labels, labels_size, s.name)
                            if sub_start >= 0 and gen6502.parent_of(bl, s) == 0 {
                                long sub_bytes = info_next(sub_start, block_end) - sub_start
                                if s.overlay != 0
                                    info_line(s.name, 6, 0, s.overlay, 0, false)
                                else if sub_bytes >= 100 {
                                    if strings.compare(s.name, "p8b_main.p8s_start") == 0
                                        info_line(s.name, 6, sub_bytes, 0, "the program begins here", false)
                                    else
                                        info_line(s.name, 6, sub_bytes, 0, s.why_not, s.keeps_data)
                                }
                            }
                            s = s.next
                        }
                    }
                }
            }
            else if bl.overlay != 0 and (bl.subs != 0 or bl.chunks != 0)
                info_line(bl.name, 2, 0, bl.overlay, 0, false)
            bl = bl.next
        }
        out.puts("  (yes: nothing in how the program is put together stands against it.  Code that uses an address")
        out.nl()
        out.puts("  in the overlay's window, or chooses a bank itself, has to stay out all the same: that cannot be seen.)")
        out.nl()
    }

    ; -meminfo (and -verbose): what the program that was just built takes and leaves
    sub memory_report(^^ubyte name) {
        if ov_front == 0 {
            ov_front = buf.new(4096)
            ov_path = buf.new(1024)
            ov_ext = buf.new(64)
            ov_file = buf.new(65536)
        }
        ^^ubyte data
        long size
        if io_platform.file_size(ov_output(name, ".vice-mon-list")) <= 0
            return
        data, size = ov_read(ov_path.data)
        long first = label_value(data, size, "prog8_program_start")
        long last = label_value(data, size, "prog8_program_end")
        if first < 0 or last < 0
            return
        out.puts("memory of ")
        out.puts(name)
        out.puts(" (")
        out.puts(importer.target)
        out.puts("):")
        out.nl()
        out.puts("  main program  ")
        report_hex(first)
        out.putc('-')
        report_hex(last - 1)
        report_number(last - first, 7)
        out.puts(" bytes")
        if gen6502.memtop > 0 {
            out.puts(", ")
            report_number(gen6502.memtop - last, 1)
            out.puts(" free below ")
            report_hex(gen6502.memtop)
        }
        out.nl()
        if gen6502.overlay_max == 0
            return
        long window = gen6502.overlay_end - gen6502.overlay_start
        ubyte n
        for n in 1 to gen6502.overlay_max {
            if ov_sizes[n] != 0 {
                out.puts("  overlay ")
                report_number(n, 3)
                out.puts("   ")
                report_hex(gen6502.overlay_start)
                out.putc('-')
                report_hex(gen6502.overlay_start + ov_sizes[n] - 1)
                report_number(ov_sizes[n], 7)
                out.puts(" bytes, ")
                report_number(window - ov_sizes[n], 1)
                out.puts(" free of ")
                report_number(window, 1)
                out.nl()
                overlay_contents(n, data, size)
            }
        }
        ; what the overlays cost in main memory
        long thunks = label_value(data, size, "p8ov_thunks_end") - label_value(data, size, "p8ov_thunks_start")
        long stubs = label_value(data, size, "p8ov_stubs_end") - label_value(data, size, "p8ov_stubs_start")
        long support = label_value(data, size, "p8ov_support_end") - label_value(data, size, "p8ov_support_start")
        if thunks >= 0 and stubs >= 0 and support >= 0 {
            out.puts("  for them in main memory ")
            report_number(thunks + stubs + support, 1)
            out.puts(" bytes: the ways in ")
            report_number(thunks, 1)
            out.puts(", the ways out and back ")
            report_number(stubs, 1)
            out.puts(", the code they share ")
            report_number(support, 1)
            out.nl()
        }
        if target.image_size() != 0 {
            out.puts("  file: ")
            out.puts(name)
            if target.image_ext() != 0
                out.puts(target.image_ext())
            out.puts(", the whole cartridge, ")
            report_number(ov_file_size, 1)
            out.puts(" bytes")
            out.nl()
            return
        }
        if target.format("rp6502") {
            out.puts("  file: ")
            out.puts(name)
            out.puts(".rp6502 ")
            report_number(ov_file_size, 1)
            out.puts(" bytes, the overlays in it as files of their own (ROM:p8ov01 ...)")
            out.nl()
            return
        }
        if target.format("pgz") {
            out.puts("  file: the program's, ")
            report_number(ov_file_size, 1)
            out.puts(" bytes, the overlays in it as segments (the main program ")
            report_number(ov_loader_size, 1)
            out.puts(")")
            out.nl()
            return
        }
        out.puts("  files: ")
        out.puts(name)
        if target.text("overlay_loader") != 0
            out.puts(".prg (the loader) ")
        else
            out.puts(".prg ")
        report_number(ov_loader_size, 1)
        out.puts(" bytes, ")
        if gen6502.ov_name != 0
            out.puts(gen6502.ov_name)
        else {
            out.puts(name)
            out.puts(".non")
        }
        out.puts(" ")
        report_number(ov_file_size, 1)
        out.puts(" bytes")
        out.nl()
    }

    sub ov_extension(str text, ubyte n) -> ^^ubyte {
        buf.clear(ov_ext)
        buf.add_str(ov_ext, text)
        if n != 255
            buf.add_long(ov_ext, n)
        buf.add_byte(ov_ext, 0)
        return ov_ext.data
    }

    ; the path of an output file, in ov_path
    sub ov_output(^^ubyte name, ^^ubyte extension) -> ^^ubyte {
        if ov_path == 0
            ov_path = buf.new(1024)
        buf.clear(ov_path)
        if outdir != 0 {
            buf.add_str(ov_path, outdir)
            buf.add_byte(ov_path, '/')
        }
        buf.add_str(ov_path, name)
        buf.add_str(ov_path, extension)
        buf.add_byte(ov_path, 0)
        return ov_path.data
    }

    ; a file's bytes, in memory that is the program's from now on
    sub ov_read(^^ubyte path) -> ^^ubyte, long {
        long size = io_platform.file_size(path)
        if size <= 0 {
            out.err()
            out.puts("cannot read ")
            out.puts(path)
            out.nl()
            out.exit(1)
        }
        ^^ubyte data = mem.alloc(size + 1)
        void io_platform.read_file(path, data, size)
        return data, size
    }

    sub ov_word(long value) {
        buf.add_byte(ov_file, (value & 255) as ubyte)
        buf.add_byte(ov_file, ((value >> 8) & 255) as ubyte)
    }

    ; An overlay's number and bytes into the number that stands for all of them: each
    ; turns it left by a bit and is put into its low byte (what the target's code does
    ; with the bytes it finds, overlay_reu.asm).
    sub overlay_sum(uword id, ubyte n, ^^ubyte path) -> uword {
        ^^ubyte data
        long size
        data, size = ov_read(path)
        long skip = gen6502.overlay_start - (data[0] + (data[1] as long << 8)) + 2
        if size <= skip
            return id
        id = overlay_step(id, n)
        long k
        for k in skip to size - 1
            id = overlay_step(id, data[k])
        return id
    }

    sub overlay_step(uword id, ubyte value) -> uword {
        uword turned = id << 1
        if id & $8000 != 0
            turned |= 1
        return turned ^ value
    }

    sub overlay_build(^^ubyte name) {
        if ov_front == 0 {
            ov_front = buf.new(4096)
            ov_path = buf.new(1024)
            ov_ext = buf.new(64)
            ov_file = buf.new(65536)
        }
        buf.clear(ov_front)
        buf.add_bytes(ov_front, cmd.data, cmd.len)
        ubyte n = gen6502.overlay_max
        ; (a number made of the overlays' bytes, which the main program is assembled with:
        ; a machine that keeps the overlays where they outlast the program can see
        ; whether they are there already.  The overlays are assembled first for that.)
        uword overlay_id = 0
        repeat {
            if target.format("slate")
                break               ; (slate_overlays assembles each bank itself, three times)
            if n == 0 or gen6502.overlay_used(n) {
                buf.clear(cmd)
                buf.add_bytes(cmd, ov_front.data, ov_front.len)
                buf.add_str(cmd, " -D prog8_overlay=")
                buf.add_long(cmd, n)
                buf.add_str(cmd, " -D p8_overlay_id=")
                if n == 0
                    buf.add_long(cmd, overlay_id)
                else
                    buf.add_byte(cmd, '0')
                buf.add_str(cmd, " --output ")
                add_output(name, ov_extension(".ov", n))
                buf.add_byte(cmd, ' ')
                add_output(name, ".asm")
                run_cmd("building the program")
                if n != 0 and target.image_size() == 0
                    overlay_id = overlay_sum(overlay_id, n, ov_output(name, ov_extension(".ov", n)))
            }
            if n == 0
                break
            n--
        }
        if target.format("rp6502") {
            rp6502_overlays(name)
            return
        }
        if target.format("pgz") {
            pgz_overlays(name)
            return
        }
        if target.format("slate") {
            slate_overlays(name)
            return
        }
        if target.image_size() != 0 {
            if gen6502.ov_name != 0 or ov_dirs_count != 0 {
                out.err()
                out.puts("-ovname, -ovpath: this machine's overlays are in the cartridge, there is no file of them")
                out.nl()
                out.exit(1)
            }
            if opt_noimage {
                out.err()
                out.puts("-noimage: a program with overlays is the image of the cartridge, its parts are banks of it")
                out.nl()
                out.exit(1)
            }
            overlay_image(name)
            return
        }
        ; the file with everything in it
        buf.clear(ov_file)
        ^^ubyte data
        long size
        data, size = ov_read(ov_output(name, ov_extension(".ov", 0)))
        long load = data[0] + (data[1] as long << 8)
        ^^ubyte loader = target.text("overlay_loader")
        if not gen6502.ov_root and ov_dirs_count != 0 {
            out.err()
            out.puts("-ovnofallback and -ovpath: the one says to look nowhere else, the other where else")
            out.nl()
            out.exit(1)
        }
        if loader == 0 and ov_dirs_count != 0 {
            out.err()
            out.puts("-ovpath: only a machine whose program is started by a loader (the Commander X16) looks in more than one place")
            out.nl()
            out.exit(1)
        }
        if loader == 0 and gen6502.ov_name != 0 and strings.length(gen6502.ov_name) > 16 {
            out.err()
            out.puts("-ovname: a file name on this machine has 16 characters at most")
            out.nl()
            out.exit(1)
        }
        if loader != 0 {
            ; (the stamp: a record of two bytes that are filled in below)
            ov_word(2)
            ov_word($07fe)
            ov_word(0)
            ov_word(size - 2)
            ov_word(load)
            buf.add_bytes(ov_file, data + 2, size - 2)
        }
        else {
            ; no loader: the main program is the .prg itself, and brings its overlays in
            if not io_platform.write_file(ov_output(name, ".prg"), data, size) {
                out.err()
                out.puts("cannot write ")
                out.puts(ov_path.data)
                out.nl()
                out.exit(1)
            }
            ov_loader_size = size
        }
        long select = target.number("overlay_select", 0)
        long window = gen6502.overlay_start
        for n in 1 to gen6502.overlay_max {
            ov_sizes[n] = 0
            if not gen6502.overlay_used(n)
                continue
            data, size = ov_read(ov_output(name, ov_extension(".ov", n)))
            long skip = window - load + 2
            if size > skip {
                ov_sizes[n] = size - skip
                ov_word(1)
                ov_word(select)
                buf.add_byte(ov_file, n)
                ov_word(size - skip)
                ov_word(window)
                buf.add_bytes(ov_file, data + skip, size - skip)
            }
        }
        if loader != 0 {
            ; (and the bank that a program finds when it is started)
            ov_word(1)
            ov_word(select)
            buf.add_byte(ov_file, 1)
        }
        ov_word(0)
        ov_file_size = ov_file.len
        uword stamp = 0
        if loader != 0 {
            long sk
            for sk in 6 to ov_file.len - 1
                stamp = overlay_step(stamp, ov_file.data[sk])
            ov_file.data[4] = lsb(stamp)
            ov_file.data[5] = msb(stamp)
        }
        if not io_platform.write_file(ov_non(name), ov_file.data, ov_file.len) {
            out.err()
            out.puts("cannot write ")
            out.puts(ov_path.data)
            out.nl()
            out.exit(1)
        }
        ; (what the assembler wrote for each part has been used)
        for n in 0 to gen6502.overlay_max {
            if n == 0 or gen6502.overlay_used(n)
                io_platform.delete_file(ov_output(name, ov_extension(".ov", n)))
        }
        if loader == 0
            return
        ; where the program begins: the assembler's list of labels says
        data, size = ov_read(ov_output(name, ".vice-mon-list"))
        long entry = label_value(data, size, "prog8_entrypoint")
        if entry < 0 {
            out.err()
            out.puts("a program with overlays needs a launcher: no prog8_entrypoint in ")
            out.puts(ov_path.data)
            out.nl()
            out.exit(1)
        }
        ; the loader: a few lines that name the file and the entry, and the target's code
        buf.clear(ov_file)
        buf.add_str(ov_file, "; the loader of ")
        buf.add_str(ov_file, name)
        buf.add_str(ov_file, ": written by p8c\np8_entry = ")
        buf.add_long(ov_file, entry)
        buf.add_str(ov_file, "\np8_stamp = ")
        buf.add_long(ov_file, stamp)
        buf.add_str(ov_file, "\np8_ask = ")
        if gen6502.ov_root
            buf.add_byte(ov_file, '1')
        else
            buf.add_byte(ov_file, '0')
        buf.add_str(ov_file, "\np8_files  .macro\n")
        ov_candidate(name, 0)
        ubyte dn = 0
        while dn < ov_dirs_count {
            ov_candidate(name, ov_dirs[dn])
            dn++
        }
        if gen6502.ov_root
            ov_candidate(name, "//")
        buf.add_str(ov_file, "    .byte  0\n    .endm\n    .include \"")
        buf.add_str(ov_file, loader)
        buf.add_str(ov_file, "\"\n")
        if not io_platform.write_file(ov_output(name, ".loader.asm"), ov_file.data, ov_file.len) {
            out.err()
            out.puts("cannot write ")
            out.puts(ov_path.data)
            out.nl()
            out.exit(1)
        }
        buf.clear(cmd)
        buf.add_str(cmd, "64tass")
        if gen6502.c816
            buf.add_str(cmd, " --m65816")
        else if gen6502.c02
            buf.add_str(cmd, " --m65c02")
        buf.add_str(cmd, " --cbm-prg --ascii --case-sensitive --no-monitor")
        if not opt_verbose
            buf.add_str(cmd, " --quiet")
        if target.dir != 0 {
            buf.add_str(cmd, " -I \"")
            buf.add_str(cmd, target.dir)
            buf.add_byte(cmd, '"')
        }
        buf.add_str(cmd, " --output ")
        add_output(name, ".prg")
        buf.add_byte(cmd, ' ')
        add_output(name, ".loader.asm")
        run_cmd("building the program's loader")
        ov_loader_size = io_platform.file_size(ov_output(name, ".prg"))
    }

    ; A machine whose overlays are banks of a cartridge: one file with the whole of it
    ; (the target's "overlay_image_size" bytes).  Bank "overlay_image_first" is at its
    ; start, each bank as large as the window, and the main program at its end, where
    ; the fixed bank is.  In an overlay's run the assembler's file begins with the
    ; overlay, the window being below the main program.
    ; The same file for a program without overlays: the image filled with $ff and the
    ; program at its end.  The assembler's file is not kept.  Returns the extension.
    ^^ubyte image_whole = 0         ; the image's file in memory: the header, then the image
    long image_head = 0             ; the bytes of the header (the target's "image_header")

    ; The memory of a cartridge's image, filled with $ff, behind the bytes that the
    ; target's "image_header" names (pairs of hex digits; an iNES file's 16).  Returns
    ; where the image itself begins.
    sub image_new(long image_size) -> ^^ubyte {
        image_whole = mem.alloc(image_size + 64)
        image_head = 0
        ^^ubyte hex = target.text("image_header")
        if hex != 0 {
            long i = 0
            bool half = false
            ubyte value = 0
            while hex[i] != 0 and image_head < 64 {
                ubyte c = hex[i]
                ubyte digit = 255
                if c >= '0' and c <= '9'
                    digit = c - '0'
                else if c >= 'a' and c <= 'f'
                    digit = c - 'a' + 10
                else if c >= 'A' and c <= 'F'
                    digit = c - 'A' + 10
                if digit != 255 {
                    if half {
                        image_whole[image_head] = value * 16 + digit
                        image_head++
                    }
                    else
                        value = digit
                    half = not half
                }
                i++
            }
        }
        ^^ubyte image = image_whole + image_head
        long k
        for k in 0 to image_size - 1
            image[k] = $ff
        return image
    }

    ; "image_bank_tail" bytes at the image's end (the fixed bank's: the vectors, and what
    ; the reset goes through) are put at the end of every bank of "image_bank_size" too:
    ; for a cartridge that can start with any of its banks where the fixed one belongs.
    sub image_tails(^^ubyte image, long image_size) {
        long tail = target.number("image_bank_tail", 0)
        long bank = target.number("image_bank_size", 0)
        if tail <= 0 or bank <= 0
            return
        long end = bank
        while end < image_size {
            ; (what the assembler left empty in an overlay's bank is 0, the rest of the image $ff)
            long k
            for k in 1 to tail {
                if image[end - k] != $ff and image[end - k] != 0 {
                    out.err()
                    out.puts("a bank of the cartridge is full: there is no room for the bytes that every bank ends in")
                    out.nl()
                    out.exit(1)
                }
            }
            mem.copy(image + image_size - tail, image + end - tail, tail)
            end += bank
        }
    }

    sub plain_image(^^ubyte name, ^^ubyte built) -> ^^ubyte {
        long image_size = target.image_size()
        long header = 2
        if strings.compare(gen6502.output_type, "RAW") == 0
            header = 0
        ^^ubyte data
        long size
        data, size = ov_read(ov_output(name, built))
        long main_size = size - header
        if main_size > image_size {
            out.err()
            out.puts("the program is larger than the cartridge")
            out.nl()
            out.exit(1)
        }
        ^^ubyte image = image_new(image_size)
        mem.copy(data + header, image + image_size - main_size, main_size)
        ^^ubyte extension = target.image_ext()
        if extension == 0
            extension = ".bin"
        bool same = strings.compare(extension, built) == 0
        if not same
            io_platform.delete_file(ov_path.data)
        image_tails(image, image_size)
        if not io_platform.write_file(ov_output(name, extension), image_whole, image_size + image_head) {
            out.err()
            out.puts("cannot write ")
            out.puts(ov_path.data)
            out.nl()
            out.exit(1)
        }
        return extension
    }

    ; The SNES's checksum: the 16-bit sum of all bytes of the ROM, and before it that
    ; sum's complement, at the place in the file that the target's "snes_checksum_at"
    ; names (the four bytes count as $ff, $ff, 0, 0, which is what they add up to
    ; whatever the sum is).
    sub snes_checksum(^^ubyte image, long size) {
        long at = target.number("snes_checksum_at", 0)
        if at == 0 or at + 4 > size
            return
        image[at] = $ff
        image[at + 1] = $ff
        image[at + 2] = 0
        image[at + 3] = 0
        long total = 0
        long k
        for k in 0 to size - 1
            total += image[k]
        total &= $ffff
        image[at + 2] = (total & 255) as ubyte
        image[at + 3] = (total >> 8) as ubyte
        total ^= $ffff
        image[at] = (total & 255) as ubyte
        image[at + 1] = (total >> 8) as ubyte
    }

    ; A cartridge for the Sega Genesis from what the linker wrote: the file is filled
    ; up with $ff to a power of two (128 KB at least), and the header gets the ROM's
    ; last address ($1a4) and the checksum ($18e: the sum of the words from $200 on).
    sub genesis_cartridge(^^ubyte name) {
        ^^ubyte data
        long size
        data, size = ov_read(ov_output(name, ".gen"))
        long full = $20000
        while full < size
            full <<= 1
        ^^ubyte image = mem.alloc(full + 2)
        mem.copy(data, image, size)
        long k
        for k in size to full - 1
            image[k] = $ff
        long last = full - 1
        image[$1a4] = ((last >> 24) & 255) as ubyte
        image[$1a5] = ((last >> 16) & 255) as ubyte
        image[$1a6] = ((last >> 8) & 255) as ubyte
        image[$1a7] = (last & 255) as ubyte
        long total = 0
        k = $200
        while k < full {
            total += (image[k] as long) * 256 + image[k + 1]
            k += 2
        }
        image[$18e] = ((total >> 8) & 255) as ubyte
        image[$18f] = (total & 255) as ubyte
        void io_platform.write_file(ov_path.data, image, full)
    }

    ; (the same for the file of a program without overlays, which the assembler wrote)
    ; The Picocomputer 6502: the ROM file that the machine loads, made of the program as
    ; the assembler wrote it (rp6502rom.p8).  The program starts where it is loaded.
    pointer[64] asset_specs             ; -asset: "name=file" or "address=file"
    ubyte asset_count = 0

    sub asset_error(^^ubyte spec, str what) {
        out.err()
        out.puts("-asset ")
        out.puts(spec)
        out.puts(": ")
        out.puts(what)
        out.nl()
        out.exit(1)
    }

    sub rp6502_assets() {
        ubyte k = 0
        while k < asset_count {
            ^^ubyte spec = asset_specs[k]
            long eq = 0
            while spec[eq] != 0 and spec[eq] != '='
                eq++
            if spec[eq] == 0 or eq == 0 or spec[eq + 1] == 0
                asset_error(spec, "a name or an address, =, and a file")
            ^^ubyte file = spec + eq + 1
            long size = io_platform.file_size(file)
            if size < 0
                asset_error(spec, "cannot read the file")
            if size == 0
                asset_error(spec, "the file is empty")
            ^^ubyte data = mem.alloc(size + 1)
            void io_platform.read_file(file, data, size)
            ^^ubyte key = mem.alloc(eq + 1)
            mem.copy(spec, key, eq)
            key[eq] = 0
            ^^ubyte named = key
            long address = 0
            if (key[0] >= '0' and key[0] <= '9') or key[0] == '$' {
                bool ok
                ok, address = target.parse_number(key)
                if not ok
                    asset_error(spec, "the address is not a number")
                ; the program's memory, or XRAM: a piece stays inside its 64 KB
                if address < 0 or address + size > $20000 or (address < $10000 and address + size > $ff00)
                    asset_error(spec, "it does not fit there: $0000-$FEFF is the program's memory, $10000-$1FFFF XRAM")
                named = 0
            }
            if not rp6502rom.add(named, address, data, size)
                asset_error(spec, "too many")
            k++
        }
    }

    ; A Picocomputer 6502 program with overlays: each overlay is a file inside the ROM
    ; file (ROM:p8ov01 ...: the number in two hex digits, as the target's overlay_rom.asm
    ; asks for it), made of what the assembler wrote for that part from the window on.
    ; A program with overlays for a machine whose program file is a .pgz (the Foenix F256):
    ; a file of segments, each an address of 24 bits, a length of 24 bits and the bytes,
    ; after a "Z" and before a segment of length 0 whose address is where the program
    ; starts.  The loader puts a segment anywhere in the machine's RAM, so the overlays are
    ; segments of the program's own file: overlay n at the address of RAM block 7+n
    ; ($010000 for overlay 1; the target's overlay_block_first is the 8, blocks of the
    ; window's size).  The assembler wrote a .pgz for every part: the main program's
    ; segments are taken as they are, and of an overlay's run the bytes at the window.
    ; (the name the target gives such a file: .pgz, or .bin where it gives none)
    sub pgz_extension() -> ^^ubyte {
        if target.text("output_extension") != 0
            return target.text("output_extension")
        return ".bin"
    }

    sub pgz_overlays(^^ubyte name) {
        if gen6502.ov_name != 0 or ov_dirs_count != 0 {
            out.err()
            out.puts("-ovname, -ovpath: this machine's overlays are in the program's file, there is no file of them")
            out.nl()
            out.exit(1)
        }
        ^^ubyte data
        long size
        long window = gen6502.overlay_start
        long window_size = gen6502.overlay_end - gen6502.overlay_start
        long first = target.number("overlay_block_first", 8)
        ; (overlay_block_size: where a block is more than the window, which then begins
        ; inside its block: the banks of 64 KB of the F256 with flat memory)
        long stride = target.number("overlay_block_size", window_size)
        long block_start = window - window % stride
        buf.clear(ov_file)
        ; the main program: everything before the segment of length 0
        data, size = ov_read(ov_output(name, ov_extension(".ov", 0)))
        io_platform.delete_file(ov_path.data)
        long at = 1
        long address
        long length
        repeat {
            if size < 7 or data[0] != 'Z' or at + 6 > size {
                out.err()
                out.puts("error: the assembler's file is not a .pgz with an end: ")
                out.puts(ov_path.data)
                out.nl()
                out.exit(1)
            }
            length = pgz_number(data + at + 3)
            if length == 0
                break
            at += 6 + length
        }
        buf.add_bytes(ov_file, data, at)
        long start_address = pgz_number(data + at)
        ov_loader_size = at
        ubyte n
        for n in 1 to gen6502.overlay_max {
            ov_sizes[n] = 0
            if not gen6502.overlay_used(n)
                continue
            ^^ubyte odata
            long osize
            odata, osize = ov_read(ov_output(name, ov_extension(".ov", n)))
            io_platform.delete_file(ov_path.data)
            long oat = 1
            while oat + 6 <= osize {
                address = pgz_number(odata + oat)
                length = pgz_number(odata + oat + 3)
                if length == 0
                    break
                if address >= window and address < window + window_size {
                    pgz_put(((first + n - 1) * stride) + (address - block_start))
                    pgz_put(length)
                    buf.add_bytes(ov_file, odata + oat + 6, length)
                    ov_sizes[n] += address - window + length
                }
                oat += 6 + length
            }
        }
        pgz_put(start_address)
        pgz_put(0)
        ov_file_size = ov_file.len
        if not io_platform.write_file(ov_output(name, pgz_extension()), ov_file.data, ov_file.len) {
            out.err()
            out.puts("cannot write ")
            out.puts(ov_path.data)
            out.nl()
            out.exit(1)
        }
    }

    sub pgz_number(^^ubyte p) -> long {
        return p[0] + (p[1] as long << 8) + (p[2] as long << 16)
    }

    sub pgz_put(long value) {
        buf.add_byte(ov_file, lsb(value))
        buf.add_byte(ov_file, lsb(value >> 8))
        buf.add_byte(ov_file, lsb(value >> 16))
    }

    sub rp6502_overlays(^^ubyte name) {
        rp6502_assets()
        ^^ubyte data
        long size
        long skip = gen6502.overlay_start - gen6502.load_address
        ubyte n
        for n in 1 to gen6502.overlay_max {
            ov_sizes[n] = 0
            if not gen6502.overlay_used(n)
                continue
            data, size = ov_read(ov_output(name, ov_extension(".ov", n)))
            io_platform.delete_file(ov_path.data)
            if size > skip {
                ov_sizes[n] = size - skip
                ^^ubyte asset = mem.alloc(8)
                asset[0] = 'p'
                asset[1] = '8'
                asset[2] = 'o'
                asset[3] = 'v'
                asset[4] = buf.hex_digit(n >> 4)        ; (the machine takes a name in either case)
                asset[5] = buf.hex_digit(n & 15)
                asset[6] = 0
                if not rp6502rom.add(asset, 0, data + skip, size - skip) {
                    out.err()
                    out.puts("too many files in the ROM (the overlays and -asset together: 64)")
                    out.nl()
                    out.exit(1)
                }
            }
        }
        data, size = ov_read(ov_output(name, ov_extension(".ov", 0)))
        io_platform.delete_file(ov_path.data)
        ^^buf.Buf rom = rp6502rom.make(data, size, gen6502.load_address, gen6502.load_address)
        ov_file_size = rom.len
        ov_loader_size = size
        if not io_platform.write_file(ov_output(name, ".rp6502"), rom.data, rom.len) {
            out.err()
            out.puts("cannot write ")
            out.puts(ov_path.data)
            out.nl()
            out.exit(1)
        }
        rp6502_sym(name)
    }

    ; The names of a Picocomputer 6502 program for the machine's tools (<name>.sym
    ; beside the ROM file: the emulator's scripts take a name from it where a number
    ; goes), from the assembler's list of labels.  A line is a name, "address", the
    ; value and three things a label does not have; a name is the one in the source,
    ; with dots (main.start.count).  The variables in the zero page are there too.
    sub rp6502_sym(^^ubyte name) {
        if io_platform.file_size(ov_output(name, ".vice-mon-list")) <= 0
            return
        ^^ubyte labels
        long size
        labels, size = ov_read(ov_path.data)
        ^^buf.Buf sym = buf.new(size + size / 2 + 64)
        long at = 0
        while at < size {
            long line = at
            while at < size and labels[at] != '\n'
                at++
            long end = at
            at++
            ; "al 846 .p8b_main:p8v_arrow"
            if end - line < 7 or labels[line] != 'a' or labels[line + 1] != 'l' or labels[line + 2] != ' '
                continue
            long digits = line + 3
            long dot = digits
            while dot < end and labels[dot] != ' '
                dot++
            if dot - digits > 4 or dot + 2 >= end or labels[dot + 1] != '.'
                continue
            long c = dot + 2
            bool first = true
            while c < end {
                ; (a part's "p8b_", "p8s_", "p8v_" is the compiler's, not the source's)
                if first and c + 4 < end and labels[c] == 'p' and labels[c + 1] == '8' and labels[c + 3] == '_'
                    c += 4
                first = false
                if labels[c] == ':' {
                    buf.add_byte(sym, '.')
                    first = true
                } else if labels[c] != '\r'
                    buf.add_byte(sym, labels[c])
                c++
            }
            buf.add_str(sym, " address 0x")
            repeat 4 - ((dot - digits) as ubyte)
                buf.add_byte(sym, '0')
            buf.add_bytes(sym, labels + digits, dot - digits)
            buf.add_str(sym, " - - -\n")
        }
        ; The variables in the zero page are not labels but names with a value in the
        ; assembly, which the assembler's list leaves out: they come from the generator.
        str hex = "0123456789abcdef"
        ^^ir.Var v = gen6502.prog.vars
        while v != 0 {
            if v.zpaddr != 0 {
                ^^ubyte spelled = v.name
                first = true
                c = 0
                while spelled[c] != 0 {
                    if first and spelled[c] == 'p' and spelled[c + 1] == '8' and spelled[c + 2] != 0 and spelled[c + 3] == '_'
                        c += 4
                    first = spelled[c] == '.'
                    if spelled[c] == 0
                        break
                    buf.add_byte(sym, spelled[c])
                    c++
                }
                buf.add_str(sym, " address 0x")
                buf.add_byte(sym, hex[((v.zpaddr >> 12) & 15) as ubyte])
                buf.add_byte(sym, hex[((v.zpaddr >> 8) & 15) as ubyte])
                buf.add_byte(sym, hex[((v.zpaddr >> 4) & 15) as ubyte])
                buf.add_byte(sym, hex[(v.zpaddr & 15) as ubyte])
                buf.add_str(sym, " - - -\n")
            }
            v = v.next
        }
        if not io_platform.write_file(ov_output(name, ".sym"), sym.data, sym.len) {
            out.err()
            out.puts("cannot write ")
            out.puts(ov_path.data)
            out.nl()
            out.exit(1)
        }
    }

    sub rp6502_rom(^^ubyte name, ^^ubyte built) -> ^^ubyte {
        ^^ubyte data
        long size
        data, size = ov_read(ov_output(name, built))
        rp6502_assets()
        long skip = 2
        if strings.compare(gen6502.output_type, "RAW") == 0
            skip = 0
        ^^buf.Buf rom = rp6502rom.make(data + skip, size - skip, gen6502.load_address, gen6502.load_address)
        if not io_platform.write_file(ov_output(name, ".rp6502"), rom.data, rom.len) {
            out.err()
            out.puts("cannot write ")
            out.puts(ov_path.data)
            out.nl()
            out.exit(1)
        }
        io_platform.delete_file(ov_output(name, built))
        rp6502_sym(name)
        return ".rp6502"
    }

    ; A program for Slate (output_format = slate): the header at the start of the file,
    ; which the library's startup.asm wrote, gets the file's size (the word at 14, its
    ; high word at 34) and the checksum (the word at 16: it makes the sum of all the
    ; file's words 0, an odd last byte counting as a word with 0 above it).
    sub slate_app_file(^^ubyte name, ^^ubyte extension) {
        ^^ubyte data
        long size
        data, size = ov_read(ov_output(name, extension))
        if size < 40 or size > $2000 {
            out.err()
            out.puts("error: the program is ")
            out.putl(size)
            out.puts(" bytes; a program for Slate without overlays has one bank of 8192")
            out.nl()
            out.exit(1)
        }
        slate_finish(data, size)
        void io_platform.write_file(ov_path.data, data, size)
    }

    sub slate_finish(^^ubyte data, long size) {
        data[14] = (size & 255) as ubyte
        data[15] = ((size >> 8) & 255) as ubyte
        data[16] = 0
        data[17] = 0
        data[34] = ((size >> 16) & 255) as ubyte
        data[35] = 0
        long total = 0
        long k = 0
        while k < size {
            total += data[k]
            if k + 1 < size
                total += (data[k + 1] as long) << 8
            k += 2
        }
        total = (0 - total) & $ffff
        data[16] = (total & 255) as ubyte
        data[17] = ((total >> 8) & 255) as ubyte
    }

    ; A program with overlays for Slate (experimental).  The file has a bank of 8 KB for
    ; the main program and one for each overlay number up to the highest; all of them
    ; are at $a000 when the program runs, one at a time.  Every bank begins with the
    ; same main program (the assembler's file of an overlay has it in front of the
    ; overlay, which is in the window behind it), so code there goes on running when it
    ; chooses another bank.
    ;
    ; The variables are in memory that the program asks the system for when it starts,
    ; at an address nobody knows now.  Every bank is therefore assembled three times,
    ; with that memory at three addresses (whole pages): a byte that differs is the high
    ; byte of an address in it, and is listed.  The list is behind the bank's code, a
    ; byte for each place: how far it is from the one before (255: go on 254 without
    ; one there, 0: the end); its address is the word at offset 72 of the bank.  The
    ; library's start code adds the page that the system gave to each of them
    ; (lib/targets/slate/overlay_banks.asm).
    const long SLATE_BANK = $2000
    ^^ubyte[3] slate_builds
    long[3] slate_sizes
    long[3] slate_bases = [$6200, $6300, $9500]

    sub slate_overlays(^^ubyte name) {
        ubyte banks = gen6502.overlay_max + 1
        long window = gen6502.overlay_start - gen6502.load_address
        long whole = (banks as long) * SLATE_BANK
        ^^ubyte image = mem.alloc(whole + 2)
        long k = 0
        while k < whole {
            image[k] = 0
            k++
        }
        long last_end = 0
        long first_size = 0
        ubyte n
        for n in 0 to gen6502.overlay_max {
            long bank_at = (n as long) * SLATE_BANK
            ^^ubyte bank = image + bank_at
            if n != 0 and not gen6502.overlay_used(n) {
                ; (a number without an overlay: the main program is there too, since the
                ; start code visits every bank)
                mem.copy(image, bank, first_size)
                last_end = bank_at + first_size
                continue
            }
            ubyte pass
            for pass in 0 to 2 {
                buf.clear(cmd)
                buf.add_bytes(cmd, ov_front.data, ov_front.len)
                buf.add_str(cmd, " -D prog8_overlay=")
                buf.add_long(cmd, n)
                buf.add_str(cmd, " -D p8_overlay_id=0 -D p8_low_base=")
                buf.add_long(cmd, slate_bases[pass])
                buf.add_str(cmd, " --output ")
                add_output(name, ov_extension(".ov", n))
                buf.add_byte(cmd, ' ')
                add_output(name, ".asm")
                run_cmd("building the program")
                ^^ubyte built_data
                long built_size
                built_data, built_size = ov_read(ov_output(name, ov_extension(".ov", n)))
                slate_builds[pass] = built_data
                slate_sizes[pass] = built_size
            }
            io_platform.delete_file(ov_path.data)
            long size = slate_sizes[0]
            if slate_sizes[1] != size or slate_sizes[2] != size {
                out.err()
                out.puts("error: the program's size depends on where its variables are")
                out.nl()
                out.exit(1)
            }
            if n == 0 and size > window {
                out.err()
                out.puts("error: the main program is ")
                out.putl(size)
                out.puts(" bytes, and the overlays begin ")
                out.putl(window)
                out.puts(" bytes into the bank (overlay_window_start)")
                out.nl()
                out.exit(1)
            }
            ; the list of places, behind the code (the main program's: where the window begins)
            long list = size
            if n == 0
                list = window
            long at = list
            long before = -1
            ^^ubyte build0 = slate_builds[0]
            ^^ubyte build1 = slate_builds[1]
            ^^ubyte build2 = slate_builds[2]
            k = -1
            repeat {
                k++
                if k >= size
                    break
                ubyte a = build0[k]
                ubyte b = build1[k]
                ubyte c = build2[k]
                if a == b and a == c
                    continue
                if b != a + 1 or c != a + $33 {
                    out.err()
                    out.puts("error: the program computes with the address of a variable in a way that cannot be adjusted when the program starts (more than the address plus a constant); at ")
                    out.putl(gen6502.load_address + k)
                    if n != 0 {
                        out.puts(" of overlay ")
                        out.putl(n)
                    }
                    out.nl()
                    out.exit(1)
                }
                long step = k - before
                before = k
                while step > 254 {
                    if at < SLATE_BANK
                        bank[at] = 255
                    at++
                    step -= 254
                }
                if at < SLATE_BANK
                    bank[at] = step as ubyte
                at++
            }
            at++            ; (the 0 at the end)
            if at > SLATE_BANK {
                out.err()
                if n == 0
                    out.puts("error: the main program")
                else {
                    out.puts("error: overlay ")
                    out.putl(n)
                }
                out.puts(" with its list of addresses is ")
                out.putl(at - SLATE_BANK)
                out.puts(" bytes too large for its bank")
                out.nl()
                out.exit(1)
            }
            mem.copy(build0, bank, size)
            bank[72] = ((gen6502.load_address + list) & 255) as ubyte
            bank[73] = ((gen6502.load_address + list) >> 8) as ubyte
            bank[12] = banks
            bank[13] = 0
            if n == 0
                first_size = at
            ov_sizes[n] = size
            if n != 0
                ov_sizes[n] = size - window
            last_end = bank_at + at
        }
        ; (an unused number's copy of the main program was made before the counts were
        ; in it: the same for all)
        for n in 1 to gen6502.overlay_max {
            if not gen6502.overlay_used(n)
                mem.copy(image, image + (n as long) * SLATE_BANK, first_size)
        }
        while last_end > 0 and image[last_end - 1] == 0
            last_end--
        slate_finish(image, last_end)
        ov_file_size = last_end
        ov_loader_size = first_size
        if not io_platform.write_file(ov_output(name, ".app"), image, last_end) {
            out.err()
            out.puts("cannot write ")
            out.puts(ov_path.data)
            out.nl()
            out.exit(1)
        }
    }

    sub snes_checksum_file(^^ubyte name, ^^ubyte extension) {
        if target.format("slate") {
            slate_app_file(name, extension)
            return
        }
        if target.number("snes_checksum_at", 0) == 0
            return
        ^^ubyte data
        long size
        data, size = ov_read(ov_output(name, extension))
        snes_checksum(data, size)
        void io_platform.write_file(ov_path.data, data, size)
    }

    sub overlay_image(^^ubyte name) {
        long image_size = target.image_size()
        long first = target.number("overlay_image_first", 0)
        long bank_size = gen6502.overlay_end - gen6502.overlay_start
        long header = 2
        if strings.compare(gen6502.output_type, "RAW") == 0
            header = 0
        ; (a machine whose main program is the image's first bank, the overlays after it:
        ; the target's "image_main = first".  In an overlay's run the assembler's file
        ; begins with the main program there, and the overlay is where the window is.)
        bool main_first = target.is("image_main", "first")
        if gen6502.load_address < gen6502.overlay_end and not main_first {
            out.err()
            out.puts("a program with overlays has to be above the window they run in (in the fixed bank), not at its load address")
            out.nl()
            out.exit(1)
        }
        ^^ubyte image = image_new(image_size)
        ^^ubyte data
        long size
        data, size = ov_read(ov_output(name, ov_extension(".ov", 0)))
        long main_size = size - header
        if main_size > image_size {
            out.err()
            out.puts("the program is larger than the cartridge")
            out.nl()
            out.exit(1)
        }
        if main_first
            mem.copy(data + header, image, main_size)
        else
            mem.copy(data + header, image + image_size - main_size, main_size)
        ; (the sizes, for -meminfo: the assembler's list of labels has them)
        ^^ubyte labels
        long labels_size
        labels, labels_size = ov_read(ov_output(name, ".vice-mon-list"))
        ubyte n
        for n in 1 to gen6502.overlay_max {
            ov_sizes[n] = 0
            if gen6502.overlay_used(n) and io_platform.file_size(ov_output(name, ov_extension(".ov", n))) > header {
                data, size = ov_read(ov_path.data)
                long place = (n as long - first) * bank_size
                long skip = 0
                bool fits = place + bank_size <= image_size - main_size
                if main_first {
                    skip = gen6502.overlay_start - gen6502.load_address
                    fits = place + bank_size <= image_size and place >= main_size and size > header + skip
                }
                if n < first or not fits {
                    out.err()
                    out.puts("overlay ")
                    buf.clear(ov_ext)
                    buf.add_long(ov_ext, n)
                    buf.add_byte(ov_ext, 0)
                    out.puts(ov_ext.data)
                    out.puts(" is not a bank of the cartridge that an overlay can be in")
                    out.nl()
                    out.exit(1)
                }
                long length = size - header - skip
                if length > bank_size
                    length = bank_size
                mem.copy(data + header + skip, image + place, length)
                buf.clear(ov_ext)
                buf.add_str(ov_ext, "p8ov_size_")
                buf.add_long(ov_ext, n)
                buf.add_byte(ov_ext, 0)
                ov_sizes[n] = label_value(labels, labels_size, ov_ext.data)
                if ov_sizes[n] < 0
                    ov_sizes[n] = length
                if ov_sizes[n] > bank_size - target.number("image_bank_tail", 0) {
                    out.err()
                    out.puts("overlay ")
                    out.puts(ov_ext.data + 10)
                    out.puts(" does not fit in its bank")
                    out.nl()
                    out.exit(1)
                }
            }
        }
        ^^ubyte extension = target.image_ext()
        if extension == 0
            extension = ".bin"
        image_tails(image, image_size)
        snes_checksum(image, image_size)
        if not io_platform.write_file(ov_output(name, extension), image_whole, image_size + image_head) {
            out.err()
            out.puts("cannot write ")
            out.puts(ov_path.data)
            out.nl()
            out.exit(1)
        }
        ov_loader_size = 0
        ov_file_size = image_size + image_head
        for n in 0 to gen6502.overlay_max {
            if n == 0 or gen6502.overlay_used(n)
                io_platform.delete_file(ov_output(name, ov_extension(".ov", n)))
        }
    }

    sub hex_value(ubyte c) -> byte {
        if c >= '0' and c <= '9'
            return (c - '0') as byte
        if c >= 'a' and c <= 'f'
            return (c - 'a' + 10) as byte
        if c >= 'A' and c <= 'F'
            return (c - 'A' + 10) as byte
        return -1
    }

    ; 64tass, with what it says kept in a file beside the assembly so that one of its
    ; errors can be dealt with: "can't calculate stable value" at a branch.  With
    ; --long-branch it sends a branch that does not reach to a jmp to the same label
    ; nearby, when another branch has left one there; with many branches to one label
    ; at the wrong distance, each pass undoes the pass before and it gives up.  The
    ; branch it names is written out as the long form then ("bne x" as "beq *+5 / jmp
    ; x"), which takes it out of the question, and the assembler runs again.
    sub run_64tass() -> ubyte {
        ; the assembly is the last thing on the line, in quotes
        long last = cmd.len - 2
        while last > 0 and cmd.data[last] != '"'
            last--
        long first = last - 1
        while first > 0 and cmd.data[first] != '"'
            first--
        if last <= first + 1 or cmd.data[first] != '"'
            return io_platform.run_command(cmd.data)
        ^^buf.Buf said = buf.new(300)
        buf.add_bytes(said, cmd.data + first + 1, last - first - 1)
        buf.add_str(said, ".err")
        buf.add_byte(said, 0)
        ^^buf.Buf line = buf.new(cmd.len + 320)
        buf.add_bytes(line, cmd.data, cmd.len - 1)
        buf.add_str(line, " 2> \"")
        buf.add_bytes(line, said.data, said.len - 1)
        buf.add_str(line, "\"")
        buf.add_byte(line, 0)
        ubyte status
        ubyte tries = 0
        repeat {
            status = io_platform.run_command(line.data)
            long size = io_platform.file_size(said.data)
            ^^ubyte text = 0
            if size > 0 {
                text = mem.alloc(size + 1)
                size = io_platform.read_file(said.data, text, size)
                if size < 0
                    size = 0
                text[size] = 0
            }
            if status != 0 and text != 0 and tries < 40 and long_branch_at(text) {
                tries++
                continue
            }
            if text != 0 and size > 0 {
                out.flush()
                out.err()
                out.put_bytes(text, size)
                out.flush()
                out.std()
            }
            io_platform.delete_file(said.data)
            break
        }
        return status
    }

    ; the assembler's "file:line:column: error: can't calculate stable value": the
    ; branch on that line as its long form.  False when it is not that, or not a branch.
    sub long_branch_at(^^ubyte text) -> bool {
        str wanted = ": error: can't calculate stable value"
        long wl = buf.cstr_len(wanted)
        long i = 0
        long start = 0
        while text[i] != 0 {
            if text[i] == '\n'
                start = i + 1
            else if text[i] == ':' and buf.bytes_equal(text + i, wanted, wl)
                break
            i++
        }
        if text[i] == 0
            return false
        ; back over ":column" and ":line"
        long e = i - 1
        while e > start and text[e] >= '0' and text[e] <= '9'
            e--
        if text[e] != ':'
            return false
        long lend = e
        e--
        while e > start and text[e] >= '0' and text[e] <= '9'
            e--
        if text[e] != ':' or e + 1 >= lend
            return false
        long lineno = 0
        long k
        for k in e + 1 to lend - 1
            lineno = lineno * 10 + (text[k] - '0')
        ^^buf.Buf name = buf.new(e - start + 1)
        buf.add_bytes(name, text + start, e - start)
        buf.add_byte(name, 0)
        long asize = io_platform.file_size(name.data)
        if asize <= 0
            return false
        ^^ubyte asm = mem.alloc(asize + 1)
        asize = io_platform.read_file(name.data, asm, asize)
        if asize <= 0
            return false
        asm[asize] = 0
        ; the line
        long at = 0
        long n = 1
        while n < lineno and at < asize {
            if asm[at] == '\n'
                n++
            at++
        }
        if n != lineno
            return false
        long eol = at
        while eol < asize and asm[eol] != '\n'
            eol++
        long m = at
        while m < eol and (asm[m] == ' ' or asm[m] == '\t')
            m++
        if m + 4 >= eol or asm[m] != 'b' or (asm[m + 3] != ' ' and asm[m + 3] != '\t')
            return false
        ; the branch for the other case
        str pairs = "neeqeqnecccscsccplmimiplvcvsvsvc"
        ubyte other1 = 0
        ubyte other2 = 0
        ubyte p = 0
        while p < 32 {
            if pairs[p] == asm[m + 1] and pairs[p + 1] == asm[m + 2] {
                other1 = pairs[p + 2]
                other2 = pairs[p + 3]
                break
            }
            p += 4
        }
        if other1 == 0
            return false
        long operand = m + 3
        while operand < eol and (asm[operand] == ' ' or asm[operand] == '\t')
            operand++
        if operand >= eol or asm[operand] == '*'
            return false
        ^^buf.Buf made = buf.new(asize + 64)
        buf.add_bytes(made, asm, at)
        buf.add_str(made, "    b")
        buf.add_byte(made, other1)
        buf.add_byte(made, other2)
        buf.add_str(made, "  *+5\n    jmp  ")
        buf.add_bytes(made, asm + operand, eol - operand)
        buf.add_bytes(made, asm + eol, asize - eol)
        return io_platform.write_file(name.data, made.data, made.len)
    }

    sub run_cmd(str what) {
        buf.add_byte(cmd, 0)
        if opt_verbose {
            out.puts(cmd.data)
            out.nl()
        }
        out.flush()
        ^^buf.Buf listed = 0
        if opt_depfile != 0 and buf.bytes_equal(cmd.data, "64tass ", 7) {
            ; (the assembler's own list of what it read, into a file beside the rule's)
            listed = buf.new(256)
            buf.add_str(listed, opt_depfile)
            buf.add_str(listed, ".tmp")
            buf.add_byte(listed, 0)
            ^^buf.Buf full = buf.new(cmd.len + 300)
            buf.add_str(full, "64tass -M \"")
            buf.add_bytes(full, listed.data, listed.len - 1)
            buf.add_byte(full, '"')
            buf.add_bytes(full, cmd.data + 6, cmd.len - 6)
            cmd = full
        }
        ubyte status
        if buf.bytes_equal(cmd.data, "64tass ", 7)
            status = run_64tass()
        else
            status = io_platform.run_command(cmd.data)
        if listed != 0 and status == 0
            dep_assembler(listed.data)
        if status != 0 {
            if buf.bytes_equal(cmd.data, "64tass ", 7)
                map_of_unfit()
            out.err()
            out.puts(what)
            out.puts(" failed: ")
            out.puts(cmd.data)
            out.nl()
            out.exit(1)
        }
    }

    ; runs a 68000 program: qemu68k in QEMU, an Amiga program in vamos (which runs
    ; programs that only use the console; P8P8_VAMOS names it)
    sub run_68k(^^ubyte name) {
        buf.clear(cmd)
        if target.format("amigahunk") {
            if target.m68k_cpu() == 68000
                buf.add_str(cmd, "\"${P8P8_VAMOS:-vamos}\" -C 68000 ")
            else
                buf.add_str(cmd, "\"${P8P8_VAMOS:-vamos}\" -C 68020 ")
            add_output(name, "")
        }
        else if target.format("tos") {
            ; the Atari ST: Hatari starts a program that it is given (P8P8_HATARI names
            ; it, with the options that say which machine and TOS)
            buf.add_str(cmd, "${P8P8_HATARI:-hatari} ")
            add_output(name, ".tos")
        }
        else if target.format("genesis") {
            ; the Sega Genesis: P8P8_GENESISRUN names what runs a cartridge (an emulator,
            ; or tests/genesisrun.sh)
            buf.add_str(cmd, "\"${P8P8_GENESISRUN:-p8p8-genesisrun}\" ")
            add_output(name, ".gen")
        }
        else if target.format("macapp") {
            ; a Macintosh: the application has to be on a disk that the machine starts
            ; from; P8P8_MACRUN names what does that (tests/macrun.sh is one)
            buf.add_str(cmd, "\"${P8P8_MACRUN:-p8p8-macrun}\" ")
            add_output(name, ".bin")
        }
        else {
            buf.add_str(cmd, "qemu-system-m68k -M virt -cpu m68020 -m 1M -nographic -kernel ")
            add_output(name, ".elf")
        }
        run_cmd("running the program")
    }

    sub build(^^ubyte name, bool is_llvm) {
        if cmd == 0
            cmd = buf.new(512)
        buf.clear(cmd)
        if opt_own and not is_llvm
            map_name = name
        bool llvm32 = strings.compare(importer.target, "llvm32") == 0
        bool mos = strings.compare(importer.target, "llvm16") == 0
        bool mos_c64 = mos and importer.triple_library != 0
        bool windows = is_llvm and not llvm32 and not mos and importer.triple != 0 and strings.compare(importer.triple, "x86_64-pc-windows-msvc") == 0
        ^^ubyte extension = ""
        if is_i8086 {
            ; the assembly that p8p8 wrote: nasm makes the program of it, a flat file
            ; that is loaded where the target says (a .COM file at $0100).  What -run
            ; runs is the target's (run_command with {file} for the program).
            ^^ubyte xext = target.text("output_extension")
            if xext == 0
                xext = ".com"
            buf.add_str(cmd, "nasm -f bin -w-number-deprecated-hex -o ")
            add_output(name, xext)
            buf.add_byte(cmd, ' ')
            add_output(name, ".asm")
            if opt_map {
                ; (nasm writes the list of its symbols where its output goes)
                buf.add_str(cmd, " > ")
                add_output(name, ".map")
            }
            run_cmd("assembling the program")
            built_ext = xext
            if opt_map
                map_8086(name)
            if opt_run {
                ^^ubyte xrun = target.text("run_command")
                if xrun == 0 {
                    out.err()
                    out.puts("error: -run: the target file has no run_command for this machine\n")
                    out.exit(1)
                }
                buf.clear(cmd)
                long xk = 0
                while xrun[xk] != 0 {
                    if buf.bytes_equal(xrun + xk, "{file}", 6) {
                        add_output(name, xext)
                        xk += 6
                    }
                    else {
                        buf.add_byte(cmd, xrun[xk])
                        xk++
                    }
                }
                run_cmd("running the program")
            }
            return
        }
        if is_m6809 {
            ; the assembly that p8p8 wrote: lwasm (lwtools) makes the program of it, in
            ; the format that the target file names (output_format: decb, a file for
            ; LOADM; ihex, srec, raw).  What -run runs is the target's (run_command with
            ; {file} for the program).
            ^^ubyte mext = target.text("output_extension")
            if mext == 0
                mext = ".bin"
            ^^ubyte mfmt = target.text("output_format")
            if mfmt == 0
                mfmt = "decb"
            if gen6809.piece_count != 0 {
                ; A target with memory above for code (gen6809, "Code in that memory"):
                ; the program is assembled once without a file, for the places of its
                ; parts; when it is too long for the memory below, the assembly is
                ; written again with some of its blocks above.
                buf.add_str(cmd, "lwasm --6809 --format=raw --no-output --define=p8_measure=1 --symbol-dump=")
                add_output(name, ".sym")
                buf.add_byte(cmd, ' ')
                add_output(name, ".asm")
                run_cmd("measuring the program")
                buf.clear(parser.scratch)
                if outdir != 0 {
                    buf.add_str(parser.scratch, outdir)
                    buf.add_byte(parser.scratch, '/')
                }
                buf.add_str(parser.scratch, name)
                buf.add_str(parser.scratch, ".sym")
                buf.add_byte(parser.scratch, 0)
                ^^ubyte symbols
                long symsize
                symbols, symsize = file_bytes(parser.scratch.data)
                io_platform.delete_file(parser.scratch.data)
                if symbols != 0 and gen6809.place(symbols, symsize)
                    write_output(name, ".asm", gen6809.out_buf)
                buf.clear(cmd)
            }
            buf.add_str(cmd, "lwasm --6809 --format=")
            buf.add_str(cmd, mfmt)
            if opt_map {
                buf.add_str(cmd, " --symbol-dump=")
                add_output(name, ".sym")
            }
            buf.add_str(cmd, " -o ")
            add_output(name, mext)
            buf.add_byte(cmd, ' ')
            add_output(name, ".asm")
            run_cmd("assembling the program")
            built_ext = mext
            if gen6809.has_high
                decb_upper(name, mext)
            if opt_map
                map_6809(name)
            if opt_run {
                ^^ubyte mrun = target.text("run_command")
                if mrun == 0 {
                    out.err()
                    out.puts("error: -run: the target file has no run_command for this machine\n")
                    out.exit(1)
                }
                buf.clear(cmd)
                long mk = 0
                while mrun[mk] != 0 {
                    if buf.bytes_equal(mrun + mk, "{file}", 6) {
                        add_output(name, mext)
                        mk += 6
                    }
                    else {
                        buf.add_byte(cmd, mrun[mk])
                        mk++
                    }
                }
                run_cmd("running the program")
            }
            return
        }
        if is_z80 {
            ; the assembly that p8p8 wrote: z88dk's z80asm makes the CP/M program of it
            ; (Z88DK names z88dk's directory when its bin is not in the PATH)
            ; The program's extension and what -run runs are the target's
            ; (output_extension, run_command with {file} for the program).
            ^^ubyte zext = target.text("output_extension")
            if zext == 0
                zext = ".bin"
            ; (output_format = cmd: a TRS-80 command file, the program in load records;
            ; the assembler writes name.bin and cmd_file makes name.cmd of it, zcc's
            ; -create-app does the same.  output_format = tap: a ZX Spectrum tape file,
            ; made the same way by tap_file, or by zcc)
            ^^ubyte zfmt = target.text("output_format")
            bool as_tap = zfmt != 0 and strings.compare(zfmt, "tap") == 0
            bool as_cmd = (zfmt != 0 and strings.compare(zfmt, "cmd") == 0) or as_tap
            ^^ubyte zmade = zext
            if as_cmd
                zmade = ".bin"
            ; (the assembler's map, for a program with overlays and for -meminfo)
            bool zmem = genz80.overlay_max != 0 or opt_meminfo
            if genz80.overlay_max != 0 and (gen6502.ov_name != 0 or ov_dirs_count != 0) {
                out.err()
                out.puts("-ovname, -ovpath: this machine's overlays are not in a file of that kind")
                out.nl()
                out.exit(1)
            }
            if genz80.linked() {
                ; A program with floats, or one that calls routines of z88dk's C library,
                ; is linked by z88dk's zcc for the machine (zcc_platform); with floats
                ; also with its 32-bit maths library and the target's float source, a C
                ; file beside the target file.
                ^^ubyte zplat = target.text("zcc_platform")
                ; (a machine whose programs with overlays are linked another way)
                if genz80.overlay_max != 0 and target.text("overlay_zcc_platform") != 0
                    zplat = target.text("overlay_zcc_platform")
                ^^ubyte zsrc = target.text("float_source")
                if zplat == 0 or target.dir == 0 or (genz80.uses_floats and zsrc == 0) {
                    out.err()
                    out.puts("error: floats or C routines: the target file has no zcc_platform (and float_source) for this machine\n")
                    out.exit(1)
                }
                buf.add_str(cmd, "PATH=\"${Z88DK:+$Z88DK/bin:}$PATH\" ZCCCFG=\"${ZCCCFG:-${Z88DK:+$Z88DK/lib/config}}\" zcc ")
                buf.add_str(cmd, zplat)
                if genz80.uses_floats
                    buf.add_str(cmd, " --math32")
                ; (-Xlink: more for zcc, as a heap for malloc: -pragma-define:CRT_HEAP_ENABLE=1)
                if xlink != 0 and xlink.len != 0 {
                    buf.add_byte(cmd, ' ')
                    buf.add_bytes(cmd, xlink.data, xlink.len)
                }
                if opt_map or zmem
                    buf.add_str(cmd, " -m")
                buf.add_str(cmd, " -o ")
                add_output(name, zmade)
                buf.add_byte(cmd, ' ')
                add_output(name, ".asm")
                if genz80.uses_floats {
                    buf.add_str(cmd, " \"")
                    if zsrc[0] != '/' {
                        ; (beside the target file, unless it is a whole path)
                        buf.add_str(cmd, target.dir)
                        buf.add_byte(cmd, '/')
                    }
                    buf.add_str(cmd, zsrc)
                    buf.add_str(cmd, "\"")
                }
                run_cmd("linking the program with z88dk")
                if zmem
                    z80_memory(name)
                ; (a tape file that zcc does not make itself: -create-app knows nothing
                ; of overlays)
                if as_tap and not genz80.text_has(zplat, "-create-app")
                    tap_file(name, zext, target.number("load_address", $8000))
                else if as_cmd and not as_tap and not genz80.text_has(zplat, "-create-app")
                    cmd_file(name, zext, target.number("load_address", $5200))
            }
            else {
                buf.add_str(cmd, "\"${Z88DK:+$Z88DK/bin/}z88dk-z80asm\" -b ")
                if opt_map or zmem
                    buf.add_str(cmd, "-m ")
                buf.add_str(cmd, "-o=")
                add_output(name, zmade)
                buf.add_byte(cmd, ' ')
                add_output(name, ".asm")
                run_cmd("assembling the program")
                if zmem
                    z80_memory(name)
                if as_tap
                    tap_file(name, zext, target.number("load_address", $8000))
                else if as_cmd
                    cmd_file(name, zext, target.number("load_address", $5200))
            }
            if as_cmd {
                ; (the plain image is of no further use)
                buf.clear(cmd)
                if outdir != 0 {
                    buf.add_str(cmd, outdir)
                    buf.add_byte(cmd, '/')
                }
                buf.add_str(cmd, name)
                buf.add_str(cmd, ".bin")
                buf.add_byte(cmd, 0)
                io_platform.delete_file(cmd.data)
                if genz80.overlay_max != 0 {
                    if target.text("overlay_files") != 0
                        overlay_cmd_files(name)
                    z80_overlay_files_remove(name)
                }
            }
            built_ext = zext
            if opt_map
                map_z80(name)
            if opt_run {
                ^^ubyte zrun = target.text("run_command")
                if zrun == 0 {
                    out.err()
                    out.puts("error: -run: the target file has no run_command for this machine\n")
                    out.exit(1)
                }
                buf.clear(cmd)
                long zk = 0
                while zrun[zk] != 0 {
                    if buf.bytes_equal(zrun + zk, "{file}", 6) {
                        add_output(name, zext)
                        zk += 6
                    }
                    else {
                        buf.add_byte(cmd, zrun[zk])
                        zk++
                    }
                }
                run_cmd("running the program")
            }
            return
        }
        if is_m68k and opt_own {
            ; the assembly that p8p8 wrote: vasm makes an object file, vlink the program,
            ; laid out by the target's link.ld in the library
            if target.format("amigahunk") {
                ; AmigaOS: vasm writes the program file itself, a hunk file without an extension
                if target.m68k_cpu() == 68000 {
                    ; a 68000 and Kickstart 1.3's hunks.  A program with floats needs an FPU and,
                    ; for the floats library's own assembly, a 68020, as upstream has it.
                    if gen68k.uses_fpu
                        buf.add_str(cmd, "vasmm68k_mot -m68020 -m68881")
                    else
                        buf.add_str(cmd, "vasmm68k_mot -m68000")
                    buf.add_str(cmd, " -Fhunkexe -kick1hunks -opt-speed -ldots -spaces -nosym -quiet -o ")
                }
                else
                    buf.add_str(cmd, "vasmm68k_mot -m68020 -m68881 -Fhunkexe -opt-speed -ldots -spaces -nosym -quiet -o ")
                add_output(name, "")
                map_68k_option(name)
                buf.add_byte(cmd, ' ')
                add_output(name, ".asm")
                run_cmd("assembling the program")
                built_ext = ""
                if opt_map
                    map_68k(name)
                if opt_run
                    run_68k(name)
                return
            }
            if target.format("tos") {
                ; TOS: vasm writes the program file itself, with its relocations
                buf.add_str(cmd, "vasmm68k_mot -m68000 -Ftos -opt-speed -ldots -spaces -nosym -quiet -o ")
                add_output(name, ".tos")
                map_68k_option(name)
                buf.add_byte(cmd, ' ')
                add_output(name, ".asm")
                run_cmd("assembling the program")
                built_ext = ".tos"
                if opt_map
                    map_68k(name)
                if opt_run
                    run_68k(name)
                return
            }
            if target.format("genesis") {
                ; the Sega Genesis: an object file, which vlink lays out as the library's
                ; link.ld says (the code in the ROM, the variables in the machine's RAM
                ; with their values in the ROM) and writes as the cartridge's bytes
                buf.add_str(cmd, "vasmm68k_mot -m68000 -Felf -opt-speed -ldots -spaces -quiet -o ")
                add_output(name, ".o")
                map_68k_option(name)
                buf.add_byte(cmd, ' ')
                add_output(name, ".asm")
                run_cmd("assembling the program")
                if opt_map
                    map_68k(name)
                buf.clear(cmd)
                buf.add_str(cmd, "vlink -b rawbin1 -T \"")
                buf.add_str(cmd, lib_root)
                if gen68k.near
                    buf.add_str(cmd, "/targets/genesis/link.ld\" -o ")
                else
                    buf.add_str(cmd, "/targets/genesis/link_far.ld\" -o ")
                add_output(name, ".gen")
                buf.add_byte(cmd, ' ')
                add_output(name, ".o")
                run_cmd("linking the program")
                genesis_cartridge(name)
                built_ext = ".gen"
                if opt_run
                    run_68k(name)
                return
            }
            if target.format("macapp") {
                ; a Macintosh: the assembler writes a TOS program file, for the list of
                ; addresses that it has, and src/macapp.p8 makes the application of it
                buf.add_str(cmd, "vasmm68k_mot -m68000 -Ftos -opt-speed -ldots -spaces -nosym -quiet -o ")
                add_output(name, ".tos")
                map_68k_option(name)
                buf.add_byte(cmd, ' ')
                add_output(name, ".asm")
                run_cmd("assembling the program")
                mac_application(name)
                built_ext = ".bin"
                if opt_map
                    map_68k(name)
                if opt_run
                    run_68k(name)
                return
            }
            buf.add_str(cmd, "vasmm68k_mot -m68020 -m68881 -Felf -opt-speed -ldots -spaces -quiet -o ")
            add_output(name, ".o")
            map_68k_option(name)
            buf.add_byte(cmd, ' ')
            add_output(name, ".asm")
            run_cmd("assembling the program")
            if opt_map
                map_68k(name)
            buf.clear(cmd)
            buf.add_str(cmd, "vlink -b elf32m68k -n -T \"")
            buf.add_str(cmd, lib_root)
            buf.add_str(cmd, "/prog8lib/")
            buf.add_str(cmd, importer.target)
            buf.add_str(cmd, "/link.ld\" -o ")
            add_output(name, ".elf")
            buf.add_byte(cmd, ' ')
            add_output(name, ".o")
            run_cmd("linking the program")
            built_ext = ".elf"
            if opt_run
                run_68k(name)
            return
        }
        if not is_llvm and opt_own {
            ; the assembly that p8p8 wrote: 64tass makes the program
            ; (the options upstream gives 64tass for each output type)
            extension = ".prg"
            buf.add_str(cmd, "64tass")
            ; (the CPU on the command line too: it is what ".cpu 'default'" goes back to after
            ; assembly text that switched to another for a few lines)
            if gen6502.c45
                buf.add_str(cmd, " --m45gs02")
            else if gen6502.c816
                buf.add_str(cmd, " --m65816")
            else if gen6502.c02
                buf.add_str(cmd, " --m65c02")
            if asm_defines != 0
                buf.add_bytes(cmd, asm_defines.data, asm_defines.len)
            if strings.compare(gen6502.output_type, "XEX") == 0 {
                buf.add_str(cmd, " --atari-xex")
                extension = ".xex"
            }
            else if strings.compare(gen6502.output_type, "RAW") == 0 {
                buf.add_str(cmd, " --nostart")
                extension = ".bin"
                ; (a machine whose file has a name of its own: .nes)
                if target.text("output_extension") != 0
                    extension = target.text("output_extension")
            }
            else if strings.compare(gen6502.output_type, "LIBRARY") == 0 {
                buf.add_str(cmd, " --ascii")
                extension = ".bin"
            }
            else
                buf.add_str(cmd, " --cbm-prg --ascii")
            buf.add_str(cmd, " --case-sensitive --long-branch -Wall -Wno-implied-reg --no-monitor")
            if not opt_warnshadow
                buf.add_str(cmd, " -Wno-shadow")
            if not opt_verbose
                buf.add_str(cmd, " --quiet")
            buf.add_str(cmd, " --vice-labels --labels=")
            add_output(name, ".vice-mon-list")
            if opt_asmlist {
                buf.add_str(cmd, " --list=")
                add_output(name, ".list")
            }
            ; (files that the machine's startup code includes are beside its configuration)
            if target.dir != 0 {
                buf.add_str(cmd, " -I \"")
                buf.add_str(cmd, target.dir)
                buf.add_byte(cmd, '"')
            }
            ; the target's own options come before --output: they may hold one themselves
            if target.text("assembler_options") != 0 {
                buf.add_byte(cmd, ' ')
                buf.add_str(cmd, target.text("assembler_options"))
            }
            if gen6502.overlay_max != 0 {
                ; a program with overlays: the assembler once for each part, then the
                ; file that holds them all and the loader that reads it
                overlay_build(name)
                built_ext = ".prg"
                if target.format("rp6502")
                    built_ext = ".rp6502"
                if target.format("pgz")
                    built_ext = pgz_extension()
                if opt_meminfo or opt_verbose
                    memory_report(name)
                if opt_overlayinfo
                    overlay_info(name)
                if gen6502.breakpoints != 0
                    breakpoint_list(name)
                banked_calls_file(name)
                if opt_map
                    map_6502(name)
                return
            }
            buf.add_str(cmd, " --output ")
            add_output(name, extension)
            buf.add_byte(cmd, ' ')
            add_output(name, ".asm")
            if strings.compare(gen6502.output_type, "LIBRARY") == 0 {
                if strings.compare(importer.target, "c64") == 0 or strings.compare(importer.target, "c128") == 0 or strings.compare(importer.target, "pet32") == 0
                    buf.add_str(cmd, " --cbm-prg")
                else
                    buf.add_str(cmd, " --nostart")
            }
        }
        else if not is_llvm {
            ; the 6502 targets: upstream's code generator and the assembler finish the IR
            buf.add_str(cmd, "prog8c-llvm -target ")
            buf.add_str(cmd, importer.target)
            buf.add_str(cmd, " -quiet -out \"")
            if outdir != 0
                buf.add_str(cmd, outdir)
            else
                buf.add_byte(cmd, '.')
            buf.add_str(cmd, "\" ")
            add_output(name, ".p8ir")
            extension = ".prg"
            if is_m68k {
                ; (a 68000 machine: prog8c-llvm's back end writes the program as p8p8's own does)
                run_cmd("building the program")
                built_ext = ".elf"
                if target.format("amigahunk")
                    built_ext = ""
                if target.format("tos")
                    built_ext = ".tos"
                if opt_run
                    run_68k(name)
                return
            }
        }
        else {
            if llvm32 {
                ; the triple profile's clang arguments.  Apple's clang has no WebAssembly:
                ; there it is Homebrew's unless P8P8_WASM_CLANG names another.
                if buf.bytes_equal(triple.name, "wasm", 4)
                    buf.add_str(cmd, "\"${P8P8_WASM_CLANG:-/opt/homebrew/opt/llvm/bin/clang}\" ")
                else if opt_clang != 0 {
                    buf.add_byte(cmd, '"')
                    buf.add_str(cmd, opt_clang)
                    buf.add_str(cmd, "\" ")
                }
                else
                    buf.add_str(cmd, "\"${P8P8_CLANG:-clang}\" ")
                buf.add_str(cmd, triple.clang_args)
                add_level("2")
                if xcompile != 0
                    buf.add_bytes(cmd, xcompile.data, xcompile.len)
                if triple.getkey_source != 0 and (llvmgen.console_keys or llvmgen.console_size) {
                    buf.add_str(cmd, " \"")
                    buf.add_str(cmd, runtime_dir())
                    buf.add_byte(cmd, '/')
                    buf.add_str(cmd, triple.getkey_source)
                    buf.add_byte(cmd, '"')
                }
                extension = triple.output_extension
            }
            else if mos_c64 {
                buf.add_str(cmd, "\"${LLVM_MOS:-$HOME/.local/llvm-mos}/bin/mos-c64-clang\" -Os \"")
                buf.add_str(cmd, runtime_dir())
                buf.add_str(cmd, "/mos-c64-support.c\"")
                extension = ".prg"
            }
            else if mos {
                buf.add_str(cmd, "\"${LLVM_MOS:-$HOME/.local/llvm-mos}/bin/mos-sim-clang\" -Oz")
                extension = ".sim"
            }
            else {
                if opt_clang != 0 {
                    buf.add_byte(cmd, '"')
                    buf.add_str(cmd, opt_clang)
                    buf.add_byte(cmd, '"')
                }
                else
                    buf.add_str(cmd, "clang")
                add_level("2")
                if cross {
                    buf.add_str(cmd, " --target=")
                    buf.add_str(cmd, importer.triple)
                }
                if llvmgen.console_keys or llvmgen.console_size {
                    ; the console runtime: keys in raw mode, the terminal's size
                    buf.add_str(cmd, " \"")
                    buf.add_str(cmd, runtime_dir())
                    buf.add_str(cmd, "/hosted-keys.c\"")
                }
                if windows {
                    ; the console support source: binary streams, usleep, the directory routines
                    ; (its directory comes from the environment here: cmd has no ${...:-...})
                    buf.add_str(cmd, " \"")
                    buf.add_str(cmd, runtime_dir())
                    buf.add_str(cmd, "/windows-console.c\"")
                    extension = ".exe"
                }
            }
            buf.add_str(cmd, " -Wno-override-module ")
            add_output(name, ".ll")
            buf.add_str(cmd, " -o ")
            add_output(name, extension)
            ; (the math library is apart on Linux)
            if llvm32 and triple.link_args != 0 {
                buf.add_byte(cmd, ' ')
                buf.add_str(cmd, triple.link_args)
            }
            if not llvm32 and not mos and importer.triple != 0 and buf.cstr_len(importer.triple) > 10 and buf.bytes_equal(importer.triple + buf.cstr_len(importer.triple) - 9, "linux-gnu", 9)
                buf.add_str(cmd, " -lm")
            if xlink != 0
                buf.add_bytes(cmd, xlink.data, xlink.len)
            add_link_libraries()
            ; (a host machine's own, as its file has them: the shell reads them, so
            ;  that the file can ask a tool where a library is)
            if host_link != 0 {
                buf.add_byte(cmd, ' ')
                buf.add_str(cmd, host_link)
            }
        }
        if asset_count != 0 and not target.format("rp6502") {
            out.err()
            out.puts("-asset: only a Picocomputer 6502's ROM file has files in it (-target rp6502)")
            out.nl()
            out.exit(1)
        }
        run_cmd("building the program")
        built_ext = extension
        if opt_own and not is_llvm and not opt_noimage and target.image_size() != 0
                and strings.compare(gen6502.output_type, "LIBRARY") != 0
                and not target.is("image_plain", "false")
            built_ext = plain_image(name, extension)
        else if opt_own and not is_llvm and target.format("rp6502")
            built_ext = rp6502_rom(name, extension)
        else if opt_own and not is_llvm
            snes_checksum_file(name, extension)
        if opt_own and not is_llvm and (opt_meminfo or opt_verbose)
            memory_report(name)
        if opt_own and not is_llvm and opt_map
            map_6502(name)
        if opt_own and not is_llvm and opt_overlayinfo
            overlay_info(name)
        if opt_own and not is_llvm and gen6502.breakpoints != 0
            breakpoint_list(name)
        banked_calls_file(name)
        if not opt_run
            return
        buf.clear(cmd)
        if llvm32 {
            ; the profile's run command with the program for {file}, or the program itself
            if triple.run_command == 0 {
                if outdir == 0
                    buf.add_str(cmd, "./")
                add_output(name, extension)
            }
            else {
                long rk = 0
                while triple.run_command[rk] != 0 {
                    if buf.bytes_equal(triple.run_command + rk, "{file}", 6) {
                        add_output(name, extension)
                        rk += 6
                    }
                    else {
                        buf.add_byte(cmd, triple.run_command[rk])
                        rk++
                    }
                }
            }
            run_cmd("running the program")
            return
        }
        if not is_llvm {
            ; a 6502 machine whose target file says what runs it (run_command, with {file}
            ; for the program)
            ^^ubyte srun = target.text("run_command")
            if srun != 0 {
                long sk = 0
                while srun[sk] != 0 {
                    if buf.bytes_equal(srun + sk, "{file}", 6) {
                        add_output(name, extension)
                        sk += 6
                    }
                    else {
                        buf.add_byte(cmd, srun[sk])
                        sk++
                    }
                }
                run_cmd("running the program")
                return
            }
        }
        if mos_c64 or strings.compare(importer.target, "c64") == 0
            buf.add_str(cmd, "x64sc -autostart ")
        else if mos
            buf.add_str(cmd, "\"${LLVM_MOS:-$HOME/.local/llvm-mos}/bin/mos-sim\" ")
        else if strings.compare(importer.target, "cx16") == 0
            buf.add_str(cmd, "x16emu -run -prg ")
        else if not is_llvm {
            out.err()
            out.puts("-run: no emulator known for target ")
            out.puts(importer.target)
            out.nl()
            out.exit(1)
        }
        if windows {
            ; (cmd takes a / in a command for an option: the path with backslashes)
            if outdir != 0 {
                long k = 0
                while outdir[k] != 0 {
                    if outdir[k] == '/'
                        buf.add_byte(cmd, 92)
                    else
                        buf.add_byte(cmd, outdir[k])
                    k++
                }
                buf.add_byte(cmd, 92)
            }
            buf.add_str(cmd, name)
            buf.add_str(cmd, extension)
            run_cmd("running the program")
            return
        }
        if is_llvm and not mos and outdir == 0
            buf.add_str(cmd, "./")
        add_output(name, extension)
        if is_llvm and run_args != 0
            buf.add_bytes(cmd, run_args.data, run_args.len)
        run_cmd("running the program")
    }

    ; ---- the program's map (-map; sizemap) ----
    ; The assembler's list of symbols is read, and with what the compiler knows of
    ; the program (its target, the files of its blocks, where its memory ends) the
    ; map is written beside the program: name.p8map.

    sub map_file(^^ubyte name, str extension, bool remove) -> ^^ubyte, long {
        buf.clear(parser.scratch)
        if outdir != 0 {
            buf.add_str(parser.scratch, outdir)
            buf.add_byte(parser.scratch, '/')
        }
        buf.add_str(parser.scratch, name)
        buf.add_str(parser.scratch, extension)
        buf.add_byte(parser.scratch, 0)
        ^^ubyte data
        long size
        data, size = file_bytes(parser.scratch.data)
        if data == 0 {
            out.err()
            out.puts("-map: cannot read the assembler's symbols, ")
            out.puts(parser.scratch.data)
            out.nl()
            out.exit(1)
        }
        if remove
            io_platform.delete_file(parser.scratch.data)
        return data, size
    }

    sub map_head(^^ubyte name, str cpu) {
        sizemap.put("p8map 1\n")
        sizemap.head("program", name)
        sizemap.head("target", importer.target)
        sizemap.head("cpu", cpu)
    }

    sub map_end(^^ubyte name) {
        if map_prog != 0
            sizemap.modules(map_prog)
        sizemap.entries()
        write_output(name, ".p8map", sizemap.o)
    }

    sub map_6502(^^ubyte name) {
        ^^ubyte data
        long size
        data, size = map_file(name, ".vice-mon-list", false)
        sizemap.read_vice(data, size)
        if gen6502.c45
            map_head(name, "45gs02")
        else if gen6502.c816
            map_head(name, "65816")
        else if gen6502.c02
            map_head(name, "65c02")
        else
            map_head(name, "6502")
        long first = sizemap.value("prog8_program_start")
        long last = sizemap.value("prog8_program_end")
        long vars_from = sizemap.value("p8map_vars")
        long vars_to = sizemap.value("p8map_vars_end")
        sizemap.vars(vars_from, vars_to)
        if vars_from >= first and vars_from < last
            sizemap.region("image", first, vars_from)       ; (the variables are at its end)
        else
            sizemap.region("image", first, last)
        sizemap.region("vars", vars_from, vars_to)
        if gen6502.memtop > 0 and last >= 0 {
            sizemap.limit(gen6502.memtop)
            sizemap.number("free", gen6502.memtop - last)
        }
        map_overlays()
        map_verdicts()
        ^^ir.Var v = gen6502.prog.vars
        while v != 0 {
            if v.zpaddr != 0
                sizemap.entry("zp", v.name, v.zpaddr, gen6502.var_size(v))
            v = v.next
        }
        map_end(name)
    }

    ; A program with overlays: which overlay every name is in (they are all at the
    ; window's addresses, so the addresses do not tell), where each overlay ends, and
    ; what the overlays take of main memory.  The sizes are the assembler's
    ; (p8ov_size_N), which are there for a program that does not fit as well.
    ^^long map_ov_sizes = 0

    sub map_ov_name(str text, ubyte n) -> ^^ubyte {
        if ov_ext == 0
            ov_ext = buf.new(64)
        buf.clear(ov_ext)
        buf.add_str(ov_ext, text)
        buf.add_long(ov_ext, n)
        buf.add_byte(ov_ext, 0)
        return ov_ext.data
    }

    sub map_overlays() {
        if gen6502.overlay_max == 0
            return
        if map_ov_sizes == 0
            map_ov_sizes = mem.alloc(256 * sizeof(long))
        long start = gen6502.overlay_start
        ubyte n
        for n in 1 to gen6502.overlay_max {
            map_ov_sizes[n] = 0
            if gen6502.overlay_used(n) {
                ^^ubyte size_name = map_ov_name("p8ov_size_", n)
                map_ov_sizes[n] = sizemap.value(size_name)
                if map_ov_sizes[n] < 0
                    map_ov_sizes[n] = 0
                sizemap.drop(size_name)
            }
        }
        ; a block first, then the subroutines that are elsewhere than their block,
        ; then the strings and arrays: each by where the generator put it
        ^^ir.Block bl = gen6502.prog.blocks
        while bl != 0 {
            if bl.overlay != 0
                sizemap.place(bl.name, bl.overlay, start, start + map_ov_sizes[bl.overlay])
            bl = bl.next
        }
        bl = gen6502.prog.blocks
        while bl != 0 {
            ^^ir.Sub s = bl.subs
            while s != 0 {
                if s.overlay != 0 and gen6502.parent_of(bl, s) == 0
                    sizemap.place(s.name, s.overlay, start, start + map_ov_sizes[s.overlay])
                s = s.next
            }
            bl = bl.next
        }
        ^^ir.Var v = gen6502.prog.vars
        while v != 0 {
            if v.home != 0
                sizemap.place(v.name, v.home, start, start + map_ov_sizes[v.home])
            v = v.next
        }
        sizemap.put("window ")
        sizemap.put_hex(start)
        sizemap.put(" ")
        sizemap.put_hex(gen6502.overlay_end)
        sizemap.put("\n")
        for n in 1 to gen6502.overlay_max {
            if gen6502.overlay_used(n) {
                sizemap.place(map_ov_name("p8ov_strings_and_arrays_", n), n, start, start + map_ov_sizes[n] + 1)
                sizemap.add("p8map_overlay_end", 17, n, start + map_ov_sizes[n])
                sizemap.overlay_region(n, start, start + map_ov_sizes[n])
            }
        }
        ; what they take of main memory: the ways in, the ways out and back, the code
        ; they share; and the loader, where the program is started by one
        long thunks = sizemap.value("p8ov_thunks_end") - sizemap.value("p8ov_thunks_start")
        long stubs = sizemap.value("p8ov_stubs_end") - sizemap.value("p8ov_stubs_start")
        long support = sizemap.value("p8ov_support_end") - sizemap.value("p8ov_support_start")
        ; (names of where those begin and end: no entries of their own)
        sizemap.drop("p8ov_thunks_start")
        sizemap.drop("p8ov_thunks_end")
        sizemap.drop("p8ov_stubs_start")
        sizemap.drop("p8ov_stubs_end")
        sizemap.drop("p8ov_support_start")
        sizemap.drop("p8ov_support_end")
        if thunks >= 0
            sizemap.number("ways_in", thunks)
        if stubs >= 0
            sizemap.number("ways_out", stubs)
        if support >= 0
            sizemap.number("shared", support)
        if not map_unfit and target.text("overlay_loader") != 0 and ov_loader_size > 0
            sizemap.number("loader", ov_loader_size)
    }

    ; What -overlayinfo finds, for a tool that makes up a layout: the blocks and the
    ; subroutines that cannot go into an overlay, each with the reason.
    ;   placing copied|banked|rom    how an overlay comes into the window on this machine
    ;   stays <block> - <reason>     nothing of the block can go
    ;   stays <block> <sub> <reason> this subroutine cannot
    ;   apart <block> <reason>       the block cannot go as a whole; its subroutines can,
    ;                                each by itself, unless a line says they stay
    ; Only for a machine that has overlays (its target file says where they run).
    sub map_name_part(^^ubyte name) {
        if name[0] == 'p' and name[1] == '8' and (name[2] == 'b' or name[2] == 's') and name[3] == '_'
            name += 4
        sizemap.put(name)
    }

    sub map_verdict(str kind, ^^ir.Block bl, ^^ir.Sub s, ^^ubyte why) {
        sizemap.put(kind)
        sizemap.put(" ")
        map_name_part(bl.name)
        sizemap.put(" ")
        if s != 0 {
            map_name_part(gen6502.unscoped(s.name))
            sizemap.put(" ")
        }
        else if kind[0] == 's'
            sizemap.put("- ")
        sizemap.put(why)
        sizemap.put("\n")
    }

    sub map_verdicts() {
        if target.number("overlay_window_start", -1) < 0
            return
        bool afresh = target.image_size() != 0 or target.text("overlay_return") == 0
        if target.image_size() != 0
            sizemap.put("placing rom\n")
        else if target.text("overlay_return") != 0
            sizemap.put("placing banked\n")
        else
            sizemap.put("placing copied\n")
        str keeps = "its assembly keeps variables in its own code"
        ^^ir.Block bl = gen6502.prog.blocks
        while bl != 0 {
            bool all = false
            if strings.compare(bl.name, "p8b_main") == 0
                map_verdict("apart", bl, 0, "main stays; its subroutines can go one by one")
            else if bl.why_not != 0 {
                ; (the two reasons that are about the block and everything in it)
                all = bl.why_not[0] == 't' or (bl.why_not[0] == 'i' and bl.why_not[1] == 't' and bl.why_not[3] == 'h')
                if all
                    map_verdict("stays", bl, 0, bl.why_not)
                else
                    map_verdict("apart", bl, 0, bl.why_not)
            }
            else if bl.keeps_data and afresh
                map_verdict("apart", bl, 0, keeps)
            if not all {
                ^^ir.Sub s = bl.subs
                while s != 0 {
                    if gen6502.parent_of(bl, s) == 0 {
                        if strings.compare(s.name, "p8b_main.p8s_start") == 0
                            map_verdict("stays", bl, s, "the program begins here")
                        else if s.why_not != 0
                            map_verdict("stays", bl, s, s.why_not)
                        else if s.keeps_data and afresh
                            map_verdict("stays", bl, s, keeps)
                    }
                    s = s.next
                }
            }
            bl = bl.next
        }
    }

    ; The assembler has refused the program: when -map was given, once more without the
    ; limits (the program too long, an overlay too large), for the map of the program
    ; as it would be.  What that run writes as the program is not one, and is removed.
    ^^ubyte map_name = 0            ; the program that is being built
    bool map_unfit = false

    sub map_of_unfit() {
        if not opt_map or map_name == 0 or map_unfit or not gen6502.map_labels
            return
        map_unfit = true
        ^^buf.Buf again = buf.new(cmd.len + 64)
        buf.add_str(again, "64tass -D p8map_nolimit:=1")
        buf.add_bytes(again, cmd.data + 6, cmd.len - 7)
        buf.add_str(again, " 2> \"")
        buf.add_str(again, ov_output(map_name, ".p8map.err"))
        buf.add_str(again, "\"")
        buf.add_byte(again, 0)
        ubyte status = io_platform.run_command(again.data)
        io_platform.delete_file(ov_output(map_name, ".p8map.err"))
        ; the file that the run wrote: what follows " --output "
        str option = " --output "
        long ol = buf.cstr_len(option)
        long at = 0
        while at + ol < cmd.len and not buf.bytes_equal(cmd.data + at, option, ol)
            at++
        if at + ol < cmd.len {
            at += ol
            ubyte stop = ' '
            if cmd.data[at] == '"' {
                stop = '"'
                at++
            }
            ^^buf.Buf written = buf.new(1024)
            while at < cmd.len and cmd.data[at] != stop and cmd.data[at] != 0 {
                buf.add_byte(written, cmd.data[at])
                at++
            }
            buf.add_byte(written, 0)
            io_platform.delete_file(written.data)
        }
        if status != 0
            return
        map_6502(map_name)
        out.err()
        out.puts("note: -map: ")
        out.puts(map_name)
        out.puts(".p8map is the map of the program as it would be (it does not fit)")
        out.nl()
        out.std()
    }

    sub map_6809(^^ubyte name) {
        ^^ubyte data
        long size
        data, size = map_file(name, ".sym", true)
        sizemap.read_lwasm(data, size)
        map_head(name, "6809")
        long first = sizemap.value("p8_start")
        long vars_from = sizemap.value("p8_bss_start")
        long vars_to = sizemap.value("p8_stack_top")
        if vars_to < 0
            vars_to = sizemap.value("p8_bss_end")
        sizemap.vars(vars_from, vars_to)
        sizemap.vars(sizemap.value("p8_upper_start"), sizemap.value("p8_upper_vars_end"))
        sizemap.region("image", first, vars_from)
        sizemap.region("vars", vars_from, vars_to)
        if sizemap.value("p8_upper_start") >= 0 {
            sizemap.region("uppervars", sizemap.value("p8_upper_start"), sizemap.value("p8_upper_vars_end"))
            if gen6809.has_high
                sizemap.region("upper", sizemap.value("p8_upper_vars_end"), sizemap.value("p8_upper_end"))
        }
        long limit = target.number("memory_end", 0)
        if limit > 0 and first >= 0 and first < limit and vars_to >= 0 {
            sizemap.limit(limit)
            sizemap.number("free", limit - vars_to)
        }
        ; (the names that are only other names for a value, from the assembly itself)
        ^^ubyte text
        long length
        text, length = map_file(name, ".asm", false)
        sizemap.drop_equates(text, length)
        map_end(name)
    }

    ; nasm's map.  A .COM program is one run of addresses; an .EXE has its code and
    ; its data in a segment each, both of which begin low: sections, as on the 68000.
    sub map_8086(^^ubyte name) {
        ^^ubyte data
        long size
        data, size = map_file(name, ".map", true)
        sizemap.read_nasm(data, size, gen8086.exe)
        map_head(name, "8086")
        long vars_from = sizemap.value("p8_bss_start")
        long vars_to = sizemap.value("p8_bss_end")
        if gen8086.exe {
            sizemap.put("relocatable\n")
            sizemap.region("image", 0, sizemap.value("p8_code_end"))
            sizemap.region("data", sizemap.value("p8_data_start"), vars_from)
        }
        else {
            sizemap.vars(vars_from, vars_to)
            sizemap.values(sizemap.value("p8_data_start"), vars_from)
            sizemap.region("image", sizemap.value("p8_start"), vars_from)
        }
        sizemap.region("vars", vars_from, vars_to)
        long limit = target.number("memory_end", 0)
        if limit > 0 and vars_to >= 0 and vars_to <= limit {
            sizemap.limit(limit)
            sizemap.number("free", limit - vars_to)
        }
        ^^ubyte text
        long length
        text, length = map_file(name, ".asm", false)
        sizemap.drop_equates(text, length)
        map_end(name)
    }

    sub map_z80(^^ubyte name) {
        ^^ubyte data
        long size
        data, size = map_file(name, ".map", true)
        sizemap.read_z80asm(data, size)
        map_head(name, "z80")
        long vars_from = sizemap.value("p8_bss_start")
        long vars_to = sizemap.value("p8_bss_end")
        sizemap.vars(vars_from, vars_to)
        sizemap.region("image", sizemap.value("__head"), vars_from)
        sizemap.region("vars", vars_from, vars_to)
        map_end(name)
    }

    ; vasm's listing has its symbols: the option for it
    ; name.tos, as the assembler wrote it, becomes name.bin: the application in a
    ; MacBinary file
    sub mac_application(^^ubyte name) {
        ^^buf.Buf path = buf.new(256)
        if outdir != 0 {
            buf.add_str(path, outdir)
            buf.add_byte(path, '/')
        }
        buf.add_str(path, name)
        long stem = path.len
        buf.add_str(path, ".tos")
        ^^ubyte data
        long size
        data, size = file_bytes(path.data)
        ^^buf.Buf app = 0
        if data != 0 {
            app = macapp.wrap(data, size, name)
            io_platform.delete_file(path.data)
        }
        else
            macapp.problem = "it cannot be read"
        if app == 0 {
            out.err()
            out.puts("error: the assembled program ")
            out.puts(path.data)
            out.puts(": ")
            out.puts(macapp.problem)
            out.nl()
            out.exit(1)
        }
        path.len = stem
        buf.add_str(path, ".bin")
        if not io_platform.write_file(path.data, app.data, app.len) {
            out.err()
            out.puts("error: cannot write ")
            out.puts(path.data)
            out.nl()
            out.exit(1)
        }
    }

    sub map_68k_option(^^ubyte name) {
        if opt_map {
            buf.add_str(cmd, " -Lnf -L ")
            add_output(name, ".lst")
        }
    }

    sub map_68k(^^ubyte name) {
        ^^ubyte data
        long size
        data, size = map_file(name, ".lst", true)
        sizemap.read_vasm(data, size)
        map_head(name, "68000")
        sizemap.put("relocatable\n")
        ubyte sn
        for sn in 0 to 15 {
            if sizemap.sect_end[sn] > 0 {
                when sizemap.sect_kind[sn] {
                    sizemap.K_VAR -> sizemap.region("vars", 0, sizemap.sect_end[sn])
                    sizemap.K_DATA -> sizemap.region("data", 0, sizemap.sect_end[sn])
                    else -> sizemap.region("image", 0, sizemap.sect_end[sn])
                }
            }
        }
        map_end(name)
    }

    sub write_output(^^ubyte name, str extension, ^^buf.Buf b) {
        buf.clear(parser.scratch)
        if outdir != 0 {
            buf.add_str(parser.scratch, outdir)
            buf.add_byte(parser.scratch, '/')
        }
        buf.add_str(parser.scratch, name)
        buf.add_str(parser.scratch, extension)
        buf.add_byte(parser.scratch, 0)
        if not io_platform.write_file(parser.scratch.data, b.data, b.len) {
            out.err()
            out.puts("can't write ")
            out.puts(parser.scratch.data)
            out.nl()
            out.exit(1)
        }
    }
}
