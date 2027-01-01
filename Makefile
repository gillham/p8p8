#
# Makefile for p8p8, a Prog8 compiler written in Prog8.
#
# The compiler is the LLVM branch of Prog8, run as `prog8c-llvm`, and the
# llvm64 target needs clang 15 or newer to build the executables.
# `java -jar prog8c-14.0-BETA3-llvm.1-all.jar` would be equivalent to
# running `prog8c-llvm` for example.
#
# Make targets:
# all:
#     builds the compiler, the executable p8c, for the llvm64 target (the default):
#     from the seed in seed/ when there is one (BOOT=seed), with a p8c that is
#     installed (BOOT=p8c, the way on a 32-bit machine), else with prog8c-llvm
#     (BOOT=prog8c)
# seed:
#     writes the seed of the compiler that was just built
# seedcheck:
#     the compiler from the seed and the one from prog8c-llvm must be the same
# check:
#     runs a compiler syntax check of all programs without building them
# dist:
#     an archive of the compiler and the library for this machine, in dist/
# install:
#     copies p8c to PREFIX/bin, the library LIB to PREFIX/lib/p8p8 and the documents
#     for writing programs to PREFIX/share/doc/p8p8
#     (PREFIX defaults to ~/.local, LIB to lib)
# run:
#     builds p8p8 and runs it on the example program with -stats
# test:
#     builds and runs every test program in TESTS and compares its output
#     with tests/expected/llvm64_<name>.txt, then runs p8p8 on the sample
#     files in tests/ and compares its dumps with tests/expected/
# corpus:
#     runs p8p8 over every .p8 file of the Prog8 reference material (the
#     standard library, examples and compiler tests) and prints statistics;
#     every file must go through without an error
# roundtrip:
#     prints every corpus file back from its AST, reparses that, and checks
#     that the two AST dumps are identical (tests/roundtrip.sh)
# programs:
#     loads every example program with its imports resolved against the
#     library of its target (tests/programs.sh)
# stats:
#     reports source line counts and the size of the executables
# clean:
#     removes everything in build/
#
# Other llvm targets (llvm32 for wasm, for instance) can be added with a
# src/<target>/ directory holding the *_platform.p8 modules for it.

ifeq ($(OS),Windows_NT)
    CLEAN = del /S /Q build\*
    RM = del /Q
    MD = mkdir
    EXE = .exe
else
    CLEAN = rm -fr build/*
    RM = rm -f
    MD = mkdir -p
    EXE =
endif

PCC=prog8c-llvm
# The compiler is a program for the machine it is built on: llvm64, or llvm32 on a
# 32-bit machine, where the host layer is src/llvm32 over src/llvm64.
TARGET=llvm64
SRCDIRS=src:src/llvm64
ifneq ($(filter armv6l armv7l armv8l riscv32 i686,$(shell uname -m 2> /dev/null)),)
    TARGET=llvm32
    SRCDIRS=src:src/llvm32:src/llvm64
endif
PCCARGS=-srcdirs $(SRCDIRS) -plaintext -target $(TARGET)

MAIN	= src/main.p8
SRCS	= $(wildcard src/*.p8) $(wildcard src/llvm64/*.p8) $(wildcard src/llvm32/*.p8)
TESTS	= test_phase0
OUT	= build/$(TARGET)
P8P8	= $(OUT)/p8c$(EXE)
TESTBIN	= $(addprefix $(OUT)/,$(addsuffix $(EXE),$(TESTS)))
EXAMPLE	= tests/hello.p8

CORPUS	= $(shell find -L lib/prog8lib lib/common lib/targets .prog8-reference/examples .prog8-reference/compiler/test -name '*.p8')

.PHONY:	slatecmp f256sound f256flatcmp f256flathw ovsmallcheck f256cmp analyzecheck rpassets rp6502cmp plus4cmp plus4ramcmp depcheck zpkeep c64high unstable c64libcheck keycheck reucheck hostsdk zxcmp zxscreen zx128cmp zxoverlay m4overlay m65lib m65assets genesisports c64zp cbench fmtcheck genesiscmp genesissound snescmp snessound nescmp nescmpmmc1 entropycheck maccmp stcmp stscreen stargs stfloat amigafloat500 a2dos a2prodos doscmp dosexecmp dossoftcmp dosnofpucmp a2cmp ataricmp mapcheck coco3ramcmp m6809cmp cococmp cocoramcmp dragoncmp coco3cmp coco3screen cocosys z80bench z80sys trs80sys z80cmp z80ref trs80cmp trs80cmp3 trs80cmp4 trs80screen trs80dos quick816 emucmp816 emucmp64816 qemucmp qemucmpir amigacmp amigacmp500 amigacmpfloat coppercmp cross wasihost upstreamcheck conformance all check seed seedcheck install dist test corpus roundtrip programs clean run stats vmcmp nativecmp nativecmp32 nativecmp16 nativecmp16c64 hostcmp hostbootstrap buildall gfxcmp bootstrap emucmp emucmp64 irroundtrip

all: $(OUT) $(P8P8)

$(OUT):
	$(MD) $(OUT)

# How the compiler is built: from the seed (BOOT=seed), which is p8c's own earlier
# output as LLVM IR, by a p8c that is already there (BOOT=p8c, the one in the PATH or
# P8C=<file>), or by prog8c-llvm (BOOT=prog8c).  The seed is used when it is there; on a
# 32-bit machine it cannot be (its pointers are 64 bits wide), and a p8c is used.
# A p8c that is older than the seed may not know everything the sources use.
#
# From the seed: clang makes stage 0 of it, stage 0 compiles the sources, and clang
# makes p8c of that.  (make bootstrap then checks that p8c reproduces itself.)
# The seed has no target lines, so it is the same file for macOS and Linux.
SEED	= seed/p8c.ll.gz
ifeq ($(TARGET),llvm32)
    BOOT ?= p8c
endif
BOOT	?= $(if $(wildcard $(SEED)),seed,prog8c)
P8C	?= p8c
ifeq ($(BOOT),p8c)
    STAGE0 = $(P8C)
    STAGE0DEP =
else
    STAGE0 = build/stage0/p8c$(EXE)
    STAGE0DEP = $(STAGE0)
endif
P8CARGS	= -target $(TARGET) -lib lib -srcdirs $(SRCDIRS)
CLANG	?= clang
CFLAGS	?= -O2
# (the math library is a library of its own on Linux; naming it does no harm elsewhere)
LDLIBS	?= -lm

ifneq ($(filter seed p8c,$(BOOT)),)

ifeq ($(BOOT),seed)
$(STAGE0): $(SEED)
	$(MD) build/stage0
	gzip -dc $(SEED) > build/stage0/p8c.ll
	$(CLANG) $(CFLAGS) -Wno-override-module build/stage0/p8c.ll -o $@ $(LDLIBS)
endif

$(P8P8): $(SRCS) $(STAGE0DEP) | $(OUT)
	$(STAGE0) $(P8CARGS) -llvm -out $(OUT) $(MAIN)
	mv $(OUT)/main.ll $(OUT)/p8c.ll
	$(CLANG) $(CFLAGS) -Wno-override-module $(OUT)/p8c.ll -o $@ $(LDLIBS)

$(OUT)/test_%$(EXE): src/test_%.p8 $(SRCS) $(P8P8) | $(OUT)
	$(P8P8) $(P8CARGS) -out $(OUT) -build $<

check:	$(P8P8)
	$(P8P8) $(P8CARGS) -check $(MAIN)
	@for t in $(TESTS); do $(P8P8) $(P8CARGS) -check src/$$t.p8 || exit 1; done

else

# -o names the executable; clang builds it from the .ll written next to it
$(P8P8): $(SRCS) | $(OUT)
	$(PCC) $(PCCARGS) -o $@ $(MAIN)

$(OUT)/test_%$(EXE): src/test_%.p8 $(SRCS) | $(OUT)
	$(PCC) $(PCCARGS) -o $@ $<

check:
	$(PCC) -check -quiet $(PCCARGS) $(MAIN) $(addprefix src/,$(addsuffix .p8,$(TESTS)))

endif

# make seed: the seed of this compiler, for the next one to be built from.
# (Without the two target lines, which are all that differs between macOS and Linux;
# gzip -n leaves out the time, so the same compiler gives the same file.)
seed:	$(P8P8)
	$(MD) seed build/seed
	$(P8P8) $(P8CARGS) -llvm -out build/seed $(MAIN)
	grep -v '^target ' build/seed/main.ll | gzip -9 -n > $(SEED)
	@ls -l $(SEED) | awk '{print "wrote", $$9 ":", $$5, "bytes"}'

# make upstreamcheck PROG8_SRC=<checkout of Prog8> [FROM=commit] [TO=rev]: what changed
# upstream since the commit the library follows, sorted by what it means for p8p8
# (docs/UPSTREAM.md)
upstreamcheck:
	@python3 tools/upstream_diff.py $(if $(FROM),--from $(FROM)) $(if $(TO),--to $(TO))

# make seedcheck: the compiler built from the seed and the one built by prog8c-llvm must
# be the same compiler: each compiles the sources, and the two results must be identical.
seedcheck:
	@tests/seedcheck.sh $(SEED) "$(PCC) $(PCCARGS)" "$(P8CARGS)" $(MAIN)

# make install [PREFIX=dir] [LIB=dir]: the compiler in PREFIX/bin and the library it builds
# programs with in PREFIX/lib/p8p8, where p8c finds it by itself.  LIB is the library
# (the directory with prog8lib/, common/ and targets/ in it).
PREFIX	?= $(HOME)/.local
DOCDIR	= $(PREFIX)/share/doc/p8p8
USERDOCS = docs/TARGETS.md docs/DIFFERENCES.md docs/OVERLAYS.md docs/GENESIS.md docs/HATARI.md \
	docs/MACPLUS.md docs/NES.md docs/SNES.md
LIB	?= lib
# (the compiler that is installed: this machine's, unless make cross gives another)
BIN	?= $(P8P8)
BINEXE	?= $(EXE)
install: $(P8P8)
	@test -f $(LIB)/prog8lib/prog8_lib.p8 || { echo "no library in '$(LIB)': give its directory with LIB=..."; exit 1; }
	$(MD) $(PREFIX)/bin $(PREFIX)/lib/p8p8
	cp $(BIN) $(PREFIX)/bin/p8c$(BINEXE)
	rm -rf $(PREFIX)/lib/p8p8/prog8lib $(PREFIX)/lib/p8p8/common $(PREFIX)/lib/p8p8/targets $(PREFIX)/lib/p8p8/triples
	cp -R $(LIB)/prog8lib $(LIB)/common $(LIB)/targets $(PREFIX)/lib/p8p8/
	@if [ -d $(LIB)/triples ]; then cp -R $(LIB)/triples $(PREFIX)/lib/p8p8/; fi
	cp $(LIB)/VERSION $(LIB)/LICENSE $(PREFIX)/lib/p8p8/
	$(MD) $(PREFIX)/lib/p8p8/runtime
	cp runtime/windows-console.c runtime/hosted-keys.c runtime/mos-c64-support.c $(PREFIX)/lib/p8p8/runtime/
	@echo "installed $(PREFIX)/bin/p8c and $(PREFIX)/lib/p8p8"
	@# the documents for someone who writes programs with p8c, laid out as in the
	@# repository so that their links to each other hold (the ones about the compiler's
	@# insides, DESIGN, INTERNALS and UPSTREAM, stay in the repository)
	rm -rf $(DOCDIR)
	$(MD) $(DOCDIR)/docs $(DOCDIR)/lib/docs
	cp README.md CHANGELOG.md LICENSE $(DOCDIR)/
	cp $(USERDOCS) $(DOCDIR)/docs/
	@if ls $(LIB)/docs/*.md > /dev/null 2>&1; then cp $(LIB)/docs/*.md $(DOCDIR)/lib/docs/; fi
	@echo "installed $(DOCDIR)"
	@# p8size (tools/p8size.py, a Python script that reads the maps of p8c -map): only
	@# where there is a python3 to run it; the compiler itself needs none
	@if command -v python3 > /dev/null 2>&1; then \
		cp tools/p8size.py $(PREFIX)/bin/p8size && chmod +x $(PREFIX)/bin/p8size && echo "installed $(PREFIX)/bin/p8size"; \
	else echo "p8size not installed: no python3"; fi
	@# p8fmt (tools/p8fmt.py, the formatter for Prog8 source): the same
	@if command -v python3 > /dev/null 2>&1; then \
		cp tools/p8fmt.py $(PREFIX)/bin/p8fmt && chmod +x $(PREFIX)/bin/p8fmt && echo "installed $(PREFIX)/bin/p8fmt"; \
	else echo "p8fmt not installed: no python3"; fi
	@# p8m65assets (tools/p8m65assets.py, pictures and sounds for the MEGA65): the same
	@if command -v python3 > /dev/null 2>&1; then \
		cp tools/p8m65assets.py $(PREFIX)/bin/p8m65assets && chmod +x $(PREFIX)/bin/p8m65assets && echo "installed $(PREFIX)/bin/p8m65assets"; \
	else echo "p8m65assets not installed: no python3"; fi
	@# p8rpassets (tools/p8rpassets.py, pictures and sounds for the Picocomputer 6502): the same
	@if command -v python3 > /dev/null 2>&1; then \
		cp tools/p8rpassets.py $(PREFIX)/bin/p8rpassets && chmod +x $(PREFIX)/bin/p8rpassets && echo "installed $(PREFIX)/bin/p8rpassets"; \
	else echo "p8rpassets not installed: no python3"; fi
	@# p8analyze (tools/p8analyze.py, analyses of a built program: the overlays): the same
	@if command -v python3 > /dev/null 2>&1; then \
		cp tools/p8analyze.py $(PREFIX)/bin/p8analyze && chmod +x $(PREFIX)/bin/p8analyze && echo "installed $(PREFIX)/bin/p8analyze"; \
	else echo "p8analyze not installed: no python3"; fi
	@# p8f256run (tools/f256hw.py, runs a program on a real Foenix F256 over its debug port): the same
	@if command -v python3 > /dev/null 2>&1; then \
		cp tools/f256hw.py $(PREFIX)/bin/p8f256run && chmod +x $(PREFIX)/bin/p8f256run && echo "installed $(PREFIX)/bin/p8f256run"; \
	else echo "p8f256run not installed: no python3"; fi

# make dist: an archive of the compiler for this machine, to unpack anywhere and use:
# dist/p8p8-<version>-<system>-<cpu>.tar.gz, with bin/p8c and lib/p8p8 in it as make
# install lays them out, the documents in share/doc/p8p8.  (On Windows: tools\build-windows.ps1 -Dist.)
VERSION	= $(shell sed -n 's/.*str number = "\(.*\)".*/\1/p' src/version.p8)
HOSTNAME = $(shell uname -s | tr A-Z a-z)-$(shell uname -m)
DISTNAME = p8p8-$(VERSION)-$(HOSTNAME)
dist:	$(P8P8)
	rm -rf dist/$(DISTNAME)
	$(MAKE) install PREFIX=dist/$(DISTNAME) LIB=$(LIB)
	cp README.md CHANGELOG.md LICENSE dist/$(DISTNAME)/
	tar czf dist/$(DISTNAME).tar.gz -C dist $(DISTNAME)
	rm -rf dist/$(DISTNAME)
	@ls -l dist/$(DISTNAME).tar.gz | awk '{print "wrote", $$9 ":", $$5, "bytes"}'

# make cross TRIPLE=<profile> SYSROOT=<dir>: the compiler for a 32-bit machine of another
# kind, built here, as an archive like make dist's: dist/p8p8-<version>-<triple>.tar.gz.
# TRIPLE is a profile of the library's triples/ (armv7-unknown-linux-gnueabihf,
# riscv32-unknown-linux-gnu), SYSROOT that platform's C library and startup files; a
# gcc directory in it is used too.  CROSS_CLANG is a clang that knows the platform and
# links with lld (Homebrew's where there is one, else clang); CROSS_FLAGS are more
# arguments for it (-static, when the machine's C library is older than the sysroot's).
CROSS_CLANG ?= $(firstword $(wildcard /opt/homebrew/opt/llvm/bin/clang) clang)
CROSS_FLAGS ?=
CROSSDIR = build/cross/$(TRIPLE)
CROSSNAME = p8p8-$(VERSION)-$(TRIPLE)
cross:	$(P8P8)
	@test -n "$(TRIPLE)" || { echo "which machine?  make cross TRIPLE=<profile> SYSROOT=<dir>"; exit 1; }
	@test -d "$(SYSROOT)" || { echo "no sysroot '$(SYSROOT)': give the directory with SYSROOT=..."; exit 1; }
	$(MD) $(CROSSDIR)
	P8P8_CLANG=$(CROSS_CLANG) $(P8P8) -lib $(LIB) -target llvm32 -triple $(TRIPLE) \
	    -Xcompile --sysroot=$(SYSROOT) $(if $(wildcard $(SYSROOT)/gcc),-Xcompile --gcc-install-dir=$(SYSROOT)/gcc) \
	    -Xcompile -fuse-ld=lld $(foreach flag,$(CROSS_FLAGS),-Xcompile $(flag)) \
	    -srcdirs src:src/llvm32:src/llvm64 -o $(CROSSDIR)/p8c $(MAIN)
	rm -rf dist/$(CROSSNAME)
	$(MAKE) install BIN=$(CROSSDIR)/p8c BINEXE= PREFIX=dist/$(CROSSNAME) LIB=$(LIB)
	cp README.md CHANGELOG.md LICENSE dist/$(CROSSNAME)/
	COPYFILE_DISABLE=1 tar --no-xattrs -czf dist/$(CROSSNAME).tar.gz -C dist $(CROSSNAME)
	rm -rf dist/$(CROSSNAME)
	@ls -l dist/$(CROSSNAME).tar.gz | awk '{print "wrote", $$9 ":", $$5, "bytes"}'

clean:
	$(CLEAN)

run:	$(P8P8)
	$(P8P8) -stats $(EXAMPLE)

test:	$(TESTBIN) $(P8P8)
	@for t in $(TESTS); do \
	    echo "test $$t"; \
	    $(OUT)/$$t$(EXE) | diff -u tests/expected/$(TARGET)_$$t.txt - || exit 1; \
	done
	@echo "test tokens lexsample"
	@$(P8P8) -tokens tests/lexsample.p8 | diff -u tests/expected/$(TARGET)_tokens_lexsample.txt -
	@echo "test ast lexsample"
	@$(P8P8) -parse -ast tests/lexsample.p8 | diff -u tests/expected/$(TARGET)_ast_lexsample.txt -
	@echo "test build and run hello"
	@$(P8P8) -out $(OUT) -run tests/hello.p8 | diff -u tests/expected/$(TARGET)_run_hello.txt -
	@echo "test the address of an array element in initial values"
	@$(P8P8) -out $(OUT) -run tests/elemaddr.p8 | diff -u tests/expected/elemaddr.txt -
	@$(P8P8) -lib lib -target cx16 -asm -out $(OUT) tests/elemaddr.p8
	@grep -q "p8v_controls+6$$" $(OUT)/elemaddr.asm
	@echo "test target list"
	@$(P8P8) -lib lib -target list | grep -q "^  cx16  *65c02$$"
	@$(P8P8) -lib lib -target list | grep -q "^  macplus  *68000$$"
	@if $(P8P8) -lib lib -target list | grep -q "^  z80 "; then echo "z80 is not a target"; exit 1; fi
	@echo "test modules hello"
	@$(P8P8) -lib lib -modules tests/hello.p8 | diff -u tests/expected/$(TARGET)_modules_hello.txt -
	@echo "test target file"
	@$(P8P8) -target tests/targets/variant.properties -codegen own -ir -out $(OUT) tests/targets/variant.p8 > /dev/null
	@grep '^\* = \|VARIANT\|variant\|^P8ZP\|p8v_.* = [0-9]\|memtop=' $(OUT)/variant.asm | diff -u tests/expected/$(TARGET)_target_variant.txt -
	@echo "test modules override"
	@$(P8P8) -lib lib -srcdirs tests/override -modules tests/override/main.p8 2> /dev/null | grep '^conv:' | diff -u tests/expected/$(TARGET)_modules_override.txt -
	@for t in encodings encodings_sc; do \
	    echo "test literals $$t"; \
	    $(P8P8) -types -ast -nopos -nolib tests/$$t.p8 | diff -u tests/expected/$(TARGET)_literals_$$t.txt - || exit 1; \
	done
	@echo "test warnings"
	@$(P8P8) -lib lib -check -warnall tests/warnings.p8 2>&1 | diff -u tests/expected/$(TARGET)_warnings.txt -
	@$(P8P8) -lib lib -check tests/warnings.p8 2>&1 | diff -u /dev/null -
	@$(P8P8) -lib lib -target c64 -out $(OUT) tests/zpfull.p8 2>&1 | diff -u tests/expected/zpfull.txt -
	@# (these two assemble programs: only where the assembler is)
	@if command -v 64tass > /dev/null 2>&1; then \
		tests/directivecheck.sh $(P8P8) $(OUT) | diff -u tests/expected/directives.txt - && \
		tests/romcheck.sh $(P8P8) $(OUT) | diff -u tests/expected/romable.txt -; \
	else echo "(no 64tass here: the directive and ROM checks are left out)"; fi
	@echo "test literals encoding_option"
	@$(P8P8) -target c64 -encoding iso -types -ast -nopos -nolib tests/encoding_option.p8 | diff -u tests/expected/$(TARGET)_literals_encoding_option.txt -
	@echo "test -encoding leaves the library alone"
	@$(P8P8) -lib lib -target cx16 -encoding iso -asm -out $(OUT) tests/encoding_library.p8 > /dev/null
	@grep -c -E 'modifier +\.byte +44,83,44,63,0|\.byte +72,101,108,108,111,32,97,98,99,0' $(OUT)/encoding_library.asm | diff -u tests/expected/encoding_library.txt -
	@echo "test option order"
	@$(P8P8) tests/encoding_option.p8 -nolib -nopos -ast -types -encoding iso -target c64 | diff -u tests/expected/$(TARGET)_literals_encoding_option.txt -
	@$(P8P8) -lib lib -ir -out $(OUT) -target c64 tests/hello.p8 && mv $(OUT)/hello.p8ir $(OUT)/hello_before.p8ir
	@$(P8P8) tests/hello.p8 -target c64 -out $(OUT) -ir -lib lib && cmp $(OUT)/hello_before.p8ir $(OUT)/hello.p8ir
	@$(P8P8) tests/hello.p8 -target 2>&1 | diff -u tests/expected/option_value.txt -
	@echo "test srcdirs separators"
	@$(P8P8) -lib lib -target llvm64 -srcdirs "nonexistent;src;src/llvm64" -check $(MAIN)
	@$(P8P8) -lib lib -target llvm64 -srcdirs "nonexistent:src;src/llvm64" -check $(MAIN)
	@echo "test many srcdirs"
	@d=""; i=0; while [ $$i -lt 40 ]; do d="$$d""none$$i;"; i=$$((i+1)); done; \
	    $(P8P8) -lib lib -target llvm64 -srcdirs "$$d""tests/manydirs/last" -check tests/manydirs/main.p8
	@echo "test triple profiles"
	@$(P8P8) -lib lib -target llvm32 -triple armv7-unknown-linux-gnueabihf -llvm -out $(OUT) tests/hello.p8
	@sed -n '4,5p' $(OUT)/hello.ll | diff -u tests/expected/triple_arm.txt -
	@$(P8P8) -lib lib -target llvm32 -llvm -out $(OUT) tests/hello.p8
	@sed -n '4,5p' $(OUT)/hello.ll | diff -u tests/expected/triple_wasm.txt -
	@$(P8P8) -lib lib -target llvm32 -triple nosuch -check tests/hello.p8 2>&1 | diff -u tests/expected/triple_nosuch.txt -
	@$(P8P8) -lib lib -target llvm32 -triple tests/triple_unknown.properties -check tests/hello.p8 2>&1 | diff -u tests/expected/triple_unknown.txt -
	@echo "test 68000 IR"
	@$(P8P8) -lib lib -target qemu68k -ir -out $(OUT) tests/m68kir.p8
	@tools/m68kir.sh $(OUT)/m68kir.p8ir | diff -u tests/expected/m68kir_qemu.txt -
	@$(P8P8) -lib lib -target amiga500 -ir -out $(OUT) tests/m68kir.p8
	@grep -q '^output=AMIGAHUNK$$' $(OUT)/m68kir.p8ir
	@grep -q '^exec.OpenLibrary = -552 ; @bank 1$$' $(OUT)/m68kir.p8ir
	@grep -q '^callfar #1,-552,exec.OpenLibrary(r[0-9]*\.p@s19,r[0-9]*\.l@s10):r[0-9]*\.p@s10$$' $(OUT)/m68kir.p8ir
	@echo "test 68000 target files (upstream's three without one; a file of one's own)"
	@$(P8P8) -lib lib/prog8lib -target amiga500 -ir -out $(OUT) tests/m68kir.p8
	@grep -q '^output=AMIGAHUNK$$' $(OUT)/m68kir.p8ir
	@$(P8P8) -lib lib/prog8lib -target qemu68k -ir -out $(OUT) tests/m68kir.p8
	@grep -q '^loadAddress=\$$00010000$$' $(OUT)/m68kir.p8ir
	@if $(P8P8) -lib lib/prog8lib -target macplus -ir -out $(OUT) tests/hello.p8 2>&1 | grep -q "no configuration for target macplus"; then :; else echo "macplus without its file: no error"; exit 1; fi
	@mkdir -p $(OUT)/ownmac
	@$(P8P8) -lib lib -target macplus -asm -out $(OUT)/ownmac tests/hello.p8 && mv $(OUT)/ownmac/hello.asm $(OUT)/ownmac/macplus.asm
	@$(P8P8) -lib lib -target tests/m68k/ownmac.properties -asm -out $(OUT)/ownmac tests/hello.p8
	@cmp $(OUT)/ownmac/macplus.asm $(OUT)/ownmac/hello.asm
	@echo "test Amiga chip memory"
	@$(P8P8) -lib lib -target amiga500 -codegen own -ir -out $(OUT) tests/programs/amiga/chipram.p8
	@grep '^    section  .*_c,' $(OUT)/chipram.asm | diff -u tests/expected/chipram_sections.txt -
	@grep -q '^<BLOCK NAME="p8b_chip" ADDRESS="" AMIGACHIPRAM="true"' $(OUT)/chipram.p8ir
	@echo "test structmapped (a struct variable at a fixed address, in the IR)"
	@$(P8P8) -lib lib -target virtual -ir -out $(OUT) tests/structmapped.p8
	@grep -q '^@main.Point main.p=\$$c000$$' $(OUT)/structmapped.p8ir
	@grep -q '^^^main.Point\[1\] main.ptrs=\$$c000 ' $(OUT)/structmapped.p8ir
	@grep -q '^main.Point prog8_struct_instances.main_copy size=3$$' $(OUT)/structmapped.p8ir
	@echo "test image (GameTank: the program file is the image of the cartridge; -noimage: the program alone)"
	@if command -v 64tass > /dev/null 2>&1; then set -e; \
		rm -f $(OUT)/accname.gtr $(OUT)/accname.bin; \
		$(P8P8) -lib lib -target gametank -out $(OUT) tests/accname.p8 2> /dev/null; \
		test "$$(wc -c < $(OUT)/accname.gtr | tr -d ' ')" = 2097152; test ! -f $(OUT)/accname.bin; \
		$(P8P8) -lib lib -target gametank -noimage -out $(OUT) tests/accname.p8 2> /dev/null; \
		test "$$(wc -c < $(OUT)/accname.bin | tr -d ' ')" = 16384; \
		tail -c 16384 $(OUT)/accname.gtr | cmp -s - $(OUT)/accname.bin; \
		test "$$(head -c 2080768 $(OUT)/accname.gtr | LC_ALL=C tr -d '\377' | wc -c | tr -d ' ')" = 0; \
	else echo "(no 64tass here: the image check is left out)"; fi
	@echo "test fixedblock (GameTank: a block at an address is placed out of line, up to the vectors)"
	@$(P8P8) -lib lib -target gametank -asm -out $(OUT) tests/fixedblock.p8
	@grep -q '^\* = p8_apart_from_1$$' $(OUT)/fixedblock.asm
	@grep -q '^    .cerror p8_apart_at_1 < prog8_program_end' $(OUT)/fixedblock.asm
	@if command -v 64tass > /dev/null 2>&1; then set -e; \
		$(P8P8) -lib lib -target gametank -noimage -out $(OUT) tests/fixedblock.p8; \
		test "$$(wc -c < $(OUT)/fixedblock.bin | tr -d ' ')" = 16384; \
		test "$$(tail -c 514 $(OUT)/fixedblock.bin | head -c 12)" = P8FIXEDBLOCK; \
		test "$$(LC_ALL=C grep -c -a 'P8FIXEDBLOCK' $(OUT)/fixedblock.bin)" = 1; \
	fi
	@$(P8P8) -lib lib -target cx16 -asm -out $(OUT) tests/accname.p8 2> /dev/null
	@if grep -q p8_apart $(OUT)/accname.asm; then echo "fixedblock: placed apart on a machine without the key"; exit 1; fi
	@echo "test vars_golden (GameTank: the variables are in the golden ram without an option)"
	@$(P8P8) -lib lib -target gametank -asm -out $(OUT) tests/fixedblock.p8
	@grep -q '^  \* = \$$600$$' $(OUT)/fixedblock.asm
	@if grep -q '^txt\.vcol  *\.byte' $(OUT)/fixedblock.asm; then echo "vars_golden: a variable with an initial value is in the ROM"; exit 1; fi
	@grep -q '^txt\.vcol  *\.fill  1$$' $(OUT)/fixedblock.asm
	@$(P8P8) -lib lib -target gametank -varshigh 1 -asm -out $(OUT) tests/fixedblock.p8
	@grep -q '^  \* = \$$1e00$$' $(OUT)/fixedblock.asm
	@echo "test i8086 (the 8086 code generator writes its assembly: no assembler is needed for that)"
	@$(P8P8) -lib lib -target dos -asm -out $(OUT) tests/programs/divmix.p8
	@grep -q '^    call  p8rt_div16$$' $(OUT)/divmix.asm
	@grep -q '^    org  256$$' $(OUT)/divmix.asm
	@grep -q '^    cpu  8086$$' $(OUT)/divmix.asm
	@$(P8P8) -lib lib -target dos -floats soft -asm -out $(OUT) tests/programs/floatcast.p8
	@grep -q '^%define p8f_mode 1$$' $(OUT)/floatcast.asm
	@$(P8P8) -lib lib -target dos -floats hard -asm -out $(OUT) tests/programs/floatcast.p8
	@grep -q '^%define p8f_mode 0$$' $(OUT)/floatcast.asm
	@$(P8P8) -lib lib -target dos -asm -out $(OUT) tests/programs/floatcast.p8
	@grep -q '^%define p8f_mode 2$$' $(OUT)/floatcast.asm
	@if $(P8P8) -lib lib -target cx16 -floats soft -check tests/programs/floatcast.p8 > /dev/null 2>&1; then echo "-floats was taken for a target that has no choice"; exit 1; fi
	@echo "test m6809 (the 6809 code generator writes its assembly: no assembler is needed for that)"
	@$(P8P8) -lib lib -target sim6809 -asm -out $(OUT) tests/programs/divmix.p8
	@grep -q '^    jsr  p8rt_div16$$' $(OUT)/divmix.asm
	@grep -q '^    end  p8_start$$' $(OUT)/divmix.asm
	@$(P8P8) -lib lib -target coco2 -asm -out $(OUT) tests/programs/divmix.p8
	@grep -q '^    org  3584$$' $(OUT)/divmix.asm
	@grep -q '^p8_memory_end:  equ  32256$$' $(OUT)/divmix.asm
	@grep -q '^    ifgt  \*-p8_memory_end$$' $(OUT)/divmix.asm
	@$(P8P8) -lib lib -target coco2ram -varshigh 0 -asm -out $(OUT) tests/programs/divmix.p8
	@grep -q '^p8_upper_start:$$' $(OUT)/divmix.asm
	@$(P8P8) -lib lib -target coco2ram -asm -out $(OUT) tests/programs/divmix.p8
	@grep -q '^p8_upper_end:  equ  32768$$' $(OUT)/divmix.asm
	@! $(P8P8) -lib lib -target coco2 -varshigh 0 -asm -out $(OUT) tests/programs/divmix.p8 > /dev/null 2>&1
	@$(P8P8) -lib lib -target coco3ram -asm -out $(OUT) tests/programs/divmix.p8
	@grep -q '^    org  32768$$' $(OUT)/divmix.asm
	@grep -q '^p8_upper_start:$$' $(OUT)/divmix.asm
	@sed -n '/^p8_upper_start:/,$$p' $(OUT)/divmix.asm | grep -q '^p8r_.*:  rmb  2$$'
	@! sed -n '/^p8_upper_start:/,$$p' $(OUT)/divmix.asm | grep -q ':  rmb  5$$'
	@$(P8P8) -lib lib -target llvm16 -triple mc6809-coco -address 0x2500 -asm -out $(OUT) tests/programs/divmix.p8
	@grep -q '^    org  9472$$' $(OUT)/divmix.asm
	@grep -q '^    jsr  \[\$$a000\]$$' $(OUT)/divmix.asm || grep -q '^    stx  \$$88$$' $(OUT)/divmix.asm
	@echo "test bad_m6809 (the 6809's registers in the declaration of a routine in assembly)"
	@$(P8P8) -lib lib -target sim6809 -check tests/bad_m6809.p8 2>&1 | diff -u tests/expected/bad_m6809.txt -
	@echo "test bad_i8086 (the 8086's registers in the declaration of a routine in assembly)"
	@$(P8P8) -lib lib -target dos -check tests/bad_i8086.p8 2>&1 | diff -u tests/expected/bad_i8086.txt -
	@echo "test hostfont (the host library's font module is what the font file gives)"
	@if command -v python3 > /dev/null 2>&1; then python3 tools/hostfont.py check lib/targets/host/font8x8.txt lib/targets/host/host_font.p8; else echo "(no python3: not checked)"; fi
	@echo "test bad_address64 (addresses and words where a pointer is wider than a word: what is refused, llvm64 and a 68000)"
	@$(P8P8) -lib lib -target llvm64 -check tests/bad_address64.p8 2>&1 | diff -u tests/expected/bad_address64.txt -
	@$(P8P8) -lib lib -target qemu68k -check tests/bad_address64.p8 2>&1 | diff -u tests/expected/bad_address68k.txt -
	@echo "test ticks (sys.ticks() on the host is a clock)"
	@$(P8P8) -lib lib -target llvm64 -o $(OUT)/ticks tests/ticks.p8 && $(OUT)/ticks | diff -u tests/expected/ticks.txt -
	@echo "test bad_link (%link: what is refused)"
	@$(P8P8) -lib lib -target llvm64 -check tests/bad_link.p8 2>&1 | diff -u tests/expected/bad_link.txt -
	@echo "test link (%link: C libraries a module names, built here and linked)"
	@tests/link.sh $(P8P8) 2>&1 | diff -u tests/expected/link.txt -
	@echo "test bad_defer68k (defer in a subroutine that can be entered again: refused for a 68000 only)"
	@$(P8P8) -lib lib -target qemu68k -check tests/bad_defer68k.p8 2>&1 | diff -u tests/expected/bad_defer68k.txt -
	@$(P8P8) -lib lib -target genesis -check tests/bad_defer68k.p8 2>&1 | diff -u tests/expected/bad_defer68k.txt -
	@$(P8P8) -lib lib -target cx16 -check tests/bad_defer68k.p8 2>&1 | diff -u /dev/null -
	@$(P8P8) -lib lib -target cpm -check tests/bad_defer68k.p8 2>&1 | diff -u /dev/null -
	@echo "test accname (a variable named a in an unprefixed block: no operand a for the accumulator)"
	@for t in cx16 c64 mega65; do \
		$(P8P8) -lib lib -target $$t -asm -out $(OUT) tests/accname.p8 2> /dev/null || exit 1; \
		if awk '/^test\.run +\.proc/,/\.pend/' $(OUT)/accname.asm | grep -E '^ +(inc|dec|asl|lsr|rol|ror) +a *$$'; then echo "accname ($$t): an accumulator instruction names a"; exit 1; fi; \
	done
	@$(P8P8) -lib lib -target cx16 -asm -out $(OUT) tests/accname.p8 2>&1 | grep -q "^tests/accname.p8:19:15: warning: 'a' in a block with %option no_symbol_prefixing"
	@$(P8P8) -lib lib -target cx16 -check tests/accname.p8 2>&1 | grep -q "^tests/accname.p8:44:[0-9]*: warning: 'a' in a block"
	@if $(P8P8) -lib lib -target cpm -check tests/accname.p8 2>&1 | grep -q warning; then echo "accname: a warning on a Z80 machine"; exit 1; fi
	@grep -q '^    ina$$' $(OUT)/accname.asm
	@grep -q '^    lsr$$' $(OUT)/accname.asm
	@echo "test console runtime"
	@$(P8P8) -lib lib -target llvm64 -llvm -out $(OUT) tests/console.p8
	@grep -c '^declare i32 @prog8_getkey()\|^declare i32 @prog8_termsize()' $(OUT)/console.ll | diff -u tests/expected/console_two.txt -
	@echo "test report"
	@$(P8P8) -selfcrash tests/hello.p8 2>&1 | diff -u tests/expected/crash_message.txt -
	@rm -rf $(OUT)/report $(OUT)/report2
	@$(P8P8) -lib lib -target c64 -ir tests/hello.p8 -report $(OUT)/report | diff -u tests/expected/report_done.txt -
	@cmp tests/hello.p8 $(OUT)/report/src/hello.p8
	@test -s $(OUT)/report/out/hello.p8ir && test -s $(OUT)/report/output.txt
	@grep -c '^command: \|^exit status: 0\|^host: \|^p8p8 \|copied to src/hello.p8' $(OUT)/report/report.txt | diff -u tests/expected/report_lines.txt -
	@$(P8P8) -lib lib -target c64 -ir -selfcrash tests/hello.p8 -reportnosource -report $(OUT)/report2 | diff -u tests/expected/report_crash.txt -
	@grep -c 'internal error: the compiler crashed' $(OUT)/report2/output.txt | diff -u tests/expected/report_one.txt -
	@test ! -e $(OUT)/report2/src
	@for t in bad_resolve bad_types bad_strings bad_checks; do \
	    echo "test $$t (must be rejected)"; \
	    $(P8P8) tests/$$t.p8 > $(OUT)/$$t.out 2>&1; \
	    [ $$? -eq 1 ] || { echo "expected exit status 1"; exit 1; }; \
	    diff -u tests/expected/$(TARGET)_$$t.txt $(OUT)/$$t.out || exit 1; \
	done
	@echo "test -asm (the assembly and no more)"
	@rm -rf build/asmtest && mkdir -p build/asmtest/6502 build/asmtest/z80
	@$(P8P8) -lib lib -target cx16 -asm -out build/asmtest/6502 tests/hello.p8
	@$(P8P8) -lib lib -target cpm -asm -out build/asmtest/z80 tests/hello.p8
	@test "$$(ls build/asmtest/6502 build/asmtest/z80 | tr '\n' ' ')" = "build/asmtest/6502: hello.asm  build/asmtest/z80: hello.asm "
	@echo "test the Picocomputer's .sym has the zero page's variables"
	@if command -v 64tass > /dev/null 2>&1; then \
		$(P8P8) -lib lib -target rp6502 -out $(OUT) tests/rp6502/symzp.p8 && \
		grep -q '^main\.counter address 0x00[0-9a-f][0-9a-f] ' $(OUT)/symzp.sym && \
		grep -q '^main\.pointer1 address 0x00[0-9a-f][0-9a-f] ' $(OUT)/symzp.sym && \
		grep -q '^main\.start\.local address 0x00[0-9a-f][0-9a-f] ' $(OUT)/symzp.sym && \
		grep -q '^main\.table address 0x0[2-9a-f]' $(OUT)/symzp.sym || { echo "symzp.sym is not as expected"; exit 1; }; \
	else echo "(no 64tass here: left out)"; fi
	@echo "test the Plus/4's system routines assemble, and a program past \$$8000 is refused"
	@if command -v 64tass > /dev/null 2>&1; then \
		$(P8P8) -lib lib -target plus4 -out $(OUT) tests/plus4/routines.p8 || exit 1; \
		if $(P8P8) -lib lib -target plus4 -out $(OUT) tests/plus4/toolong.p8 > $(OUT)/toolong.out 2>&1; then echo "toolong.p8 was built"; exit 1; fi; \
		grep -q 'memtop=\$$8000' $(OUT)/toolong.out || { cat $(OUT)/toolong.out; exit 1; }; \
	else echo "(no 64tass here: left out)"; fi
	@echo "test the Plus/4 with its ROMs switched out: that program fits, the library above \$$8000 assembles"
	@if command -v 64tass > /dev/null 2>&1; then \
		mkdir -p $(OUT)/plus4ram && \
		$(P8P8) -lib lib -target plus4ram -out $(OUT)/plus4ram tests/plus4/routines.p8 && \
		$(P8P8) -lib lib -target plus4ram -out $(OUT)/plus4ram tests/plus4/toolong.p8 && \
		$(P8P8) -lib lib -target plus4ram -out $(OUT)/plus4ram tests/plus4/ramhigh.p8 || exit 1; \
		awk '$$3 == ".sys:set_rasterirq" && $$2 < "8000" { print "ramhigh.p8: the library is not above $$8000"; bad = 1 } END { exit bad }' $(OUT)/plus4ram/ramhigh.vice-mon-list || exit 1; \
	else echo "(no 64tass here: left out)"; fi
	@echo "test the F256 with flat memory: 65816 code in native mode, SRAM_EN at the start, the vectors in RAM"
	@mkdir -p $(OUT)/f256flat && $(P8P8) -lib lib -target f256flat -asm -out $(OUT)/f256flat tests/f256flat/flat.p8 && \
		grep -q '^p8_f256_flat = 8$$' $(OUT)/f256flat/flat.asm && grep -q 'sta  @l ' $(OUT)/f256flat/flat.asm && \
		grep -q '^p8_f256_native = 1$$' $(OUT)/f256flat/flat.asm && grep -q '^    xce$$' $(OUT)/f256flat/flat.asm && \
		$(P8P8) -lib lib -target f256flat -asm -out $(OUT)/f256flat tests/f256flat/xregions.p8 && \
		$(P8P8) -lib lib -target f256 -asm -out $(OUT)/f256flat tests/hello.p8 && grep -q '^p8_f256_flat = 0$$' $(OUT)/f256flat/hello.asm && \
		grep -q '^p8_f256_native = 0$$' $(OUT)/f256flat/hello.asm
	@if command -v 64tass > /dev/null 2>&1; then \
		$(P8P8) -lib lib -target f256flat -out $(OUT)/f256flat tests/f256flat/flat.p8 && \
		$(P8P8) -lib lib -target f256flat -out $(OUT)/f256flat tests/f256flat/xregions.p8 && \
		$(P8P8) -lib lib -target f256flat -out $(OUT)/f256flat tests/f256flat/banks.p8 || exit 1; \
		python3 -c "import sys; d=open(sys.argv[1],'rb').read(); a=[]; at=1; exec('while at+6<=len(d):\n n=int.from_bytes(d[at+3:at+6],\'little\'); a.append(int.from_bytes(d[at:at+3],\'little\')); at+=6+n\n if n==0: break'); sys.exit(0 if a==[0x200,0x10200,0x30200,0x200] else 'banks.pgz: segments at '+str([hex(x) for x in a]))" $(OUT)/f256flat/banks.pgz || exit 1; \
	else echo "(no 64tass here: left out)"; fi
	@echo "test an overlay with nothing in it"
	@if command -v 64tass > /dev/null 2>&1; then \
		$(P8P8) -lib lib -target c64 -out $(OUT) tests/overlay/emptyblock.p8 2>&1 | diff -u tests/expected/overlay_emptyblock.txt -; \
	else echo "(no 64tass here: left out)"; fi
	@echo "test bad_overlay (%overlay: where it may stand)"
	@$(P8P8) -lib lib -target cx16 -check tests/bad_overlay.p8 2>&1 | diff -u tests/expected/bad_overlay.txt -
	@echo "test bad_builtin_names (an asmsub or extsub named as a builtin function)"
	@$(P8P8) -lib lib -target cx16 -check tests/bad_builtin_names.p8 2>&1 | diff -u tests/expected/bad_builtin_names.txt -
	@echo "test bad_multivalue (a call with several values inside an expression)"
	@$(P8P8) -lib lib -target cx16 -check tests/bad_multivalue.p8 2>&1 | diff -u tests/expected/bad_multivalue.txt -
	@echo "test compat (-compat: what upstream's compiler would not take)"
	@{ $(P8P8) -lib lib -target cx16 -check -compat tests/compat/main.p8; echo "-- a machine of p8p8's own"; $(P8P8) -lib lib -target coco2 -check -compat tests/hello.p8; echo "-- without the option: $$($(P8P8) -lib lib -target cx16 -check tests/compat/main.p8 2>&1 | wc -l | tr -d ' ') lines"; } 2>&1 | diff -u tests/expected/compat.txt -
	@echo "test bad_signed_number (a signed value with a number of the unsigned type only)"
	@$(P8P8) -lib lib -target cx16 -check tests/bad_signed_number.p8 2>&1 | diff -u tests/expected/bad_signed_number.txt -
	@echo "test bad_far (far memory on the MEGA65: what is refused)"
	@$(P8P8) -lib lib -target mega65 -check tests/bad_far.p8 2>&1 | diff -u tests/expected/bad_far.txt -
	@for t in bad_upstream bad_upstream2 bad_upstream_syntax bad_ranges bad_structvars bad_upstream3; do \
	    echo "test $$t (upstream's checks, for the X16; must be rejected)"; \
	    $(P8P8) -lib lib -target cx16 -check tests/$$t.p8 > $(OUT)/$$t.out 2>&1; \
	    [ $$? -eq 1 ] || { echo "expected exit status 1"; exit 1; }; \
	    diff -u tests/expected/$$t.txt $(OUT)/$$t.out || exit 1; \
	done

corpus:	$(P8P8)
	@echo "$(words $(CORPUS)) files"
	@$(P8P8) -parse -stats $(CORPUS)

roundtrip:	$(P8P8)
	@tests/roundtrip.sh $(P8P8) $(CORPUS)

programs:	$(P8P8)
	@tests/programs.sh $(P8P8) .prog8-reference

# generate IR for the test programs with p8p8 and with prog8c-llvm, run both in the VM, compare the output
# (the graphics examples bouncegfx, fountain and pixelshader run until their window closes, so they are left out)
# (the pointer examples for the cx16 and the graphical fountain are left out too)
PTRTESTS=$(addprefix .prog8-reference/examples/pointers/,animalgame.p8 binarytree.p8 hashtable.p8 sortedlist.p8 sorting.p8)
# (tests/programs holds p8p8's own programs for features the upstream tests do not reach)
# (tests/conformance goes through the language feature by feature; make conformance runs
#  only those, in the virtual machine and natively)
CONFTESTS=$(wildcard tests/conformance/*.p8)
VMTESTS=$(wildcard .prog8-reference/compiler/test/arithmetic/*.p8 .prog8-reference/compiler/test/comparisons/*.p8) .prog8-reference/examples/virtual/bsieve.p8 .prog8-reference/examples/virtual/sincos.p8 $(PTRTESTS) $(wildcard tests/programs/*.p8) $(CONFTESTS)
vmcmp:	$(P8P8)
	@tests/vmcmp.sh $(P8P8) .prog8-reference $(VMTESTS)

# a .p8ir file as input: p8c's own IR, read back, gives the same IR and the same code
IRTESTS=tests/hello.p8 $(wildcard tests/programs/*.p8)
irroundtrip:	$(P8P8)
	@tests/irroundtrip.sh $(P8P8) cx16 $(IRTESTS)
	@tests/irroundtrip.sh $(P8P8) c64 $(IRTESTS)
	@tests/irroundtrip.sh $(P8P8) llvm64 $(IRTESTS)
	@tests/irroundtrip.sh $(P8P8) qemu68k $(IRTESTS)

conformance:	$(P8P8)
	@tests/vmcmp.sh $(P8P8) .prog8-reference $(CONFTESTS)
	@tests/nativecmp.sh $(P8P8) .prog8-reference $(CONFTESTS)

# compile the test programs natively with both compilers (p8p8 -llvm plus clang) and compare the output
NATIVETESTS=$(filter-out %/structmapped.p8,$(VMTESTS)) $(wildcard .prog8-reference/examples/llvm/*.p8)
nativecmp:	$(P8P8)
	@tests/nativecmp.sh $(P8P8) .prog8-reference $(NATIVETESTS)

# the same for llvm32: WebAssembly, run with wasmtime (needs Homebrew's llvm, lld and wasi-libc, see tests/nativecmp.sh)
nativecmp32:	$(P8P8)
	@NATIVECMP_TARGET=llvm32 tests/nativecmp.sh $(P8P8) .prog8-reference $(NATIVETESTS)

# llvm64 on another kind of machine, reached by ssh: make hostcmp P8P8_HOST=<ssh name> TRIPLE=x86_64-unknown-linux-gnu
# compares programs built and run there with the same ones here; make hostbootstrap builds p8p8 there and has it
# compile itself.  (Not the programs whose output depends on the machine.)
HOSTTESTS=$(filter-out %/ls.p8 %/find.p8 %/clib.p8 %/hexdump.p8 %/wordcount.p8,$(NATIVETESTS)) tests/hello.p8
hostcmp:	$(P8P8)
	@tests/hostcmp.sh $(P8P8) $(TRIPLE) .prog8-reference $(HOSTTESTS)
hostbootstrap:	$(P8P8)
	@tests/hostbootstrap.sh $(P8P8) $(TRIPLE) .prog8-reference $(MAIN) $(SRCDIRS)

# the compiler itself on a 32-bit host: p8c built for llvm32 (WebAssembly) and run with wasmtime must write
# what the native p8c writes, for its own source and for the 6502 assembly of test programs and examples
WASITESTS=$(wildcard tests/programs/*.p8) $(CONFTESTS) $(wildcard .prog8-reference/examples/*.p8 .prog8-reference/examples/c64/*.p8 .prog8-reference/examples/cx16/*.p8)
wasihost:	$(P8P8)
	@tests/wasihost.sh $(P8P8) $(MAIN) $(WASITESTS)

# the 68000: programs built for qemu68k by prog8c-llvm and by p8p8's own code generator, run in QEMU
# (needs vasmm68k_mot, vlink and qemu-system-m68k; not localzero.p8: a @dirty local is in the
#  frame upstream and static here, and not callpointer.p8: it keeps addresses in words)
QEMUTESTS=tests/hello.p8 $(filter-out %/localzero.p8 %/callpointer.p8,$(wildcard tests/programs/*.p8)) $(CONFTESTS) \
	$(addprefix .prog8-reference/examples/,fibonacci.p8 primes.p8)
qemucmp:	$(P8P8)
	@tests/qemucmp.sh $(P8P8) $(QEMUTESTS)

# p8p8's IR built by prog8c-llvm's 68000 back end (-codegen upstream), against prog8c-llvm from the source
qemucmpir:	$(P8P8)
	@QEMUCMP_CODEGEN=upstream tests/qemucmp.sh $(P8P8) $(QEMUTESTS)

# the same for the Amiga 1200, run in vamos (P8P8_VAMOS names it when it is not in the PATH)
AMIGATESTS=$(QEMUTESTS) $(wildcard tests/programs/amiga/*.p8)
amigacmp:	$(P8P8)
	@QEMUCMP_TARGET=amiga1200 tests/qemucmp.sh $(P8P8) $(AMIGATESTS)

# an Amiga 1200 with an FPU in the Copperline emulator: the programs with floats, which vamos cannot run
amigacmpfloat:	$(P8P8)
	@QEMUCMP_TARGET=amiga1200 QEMUCMP_COPPERLINE=1 tests/qemucmp.sh $(P8P8) tests/hello.p8 tests/conformance/floating.p8

# upstream's Amiga examples, the ones that open screens and windows too: both compilers'
# programs in Copperline, the screen after 90 emulated seconds compared (the picture is
# finished by then; p8p8's code is slower).  Not the ones that keep moving (3d, rasters,
# star-blit, window3d, agabobs, penrose-triangle, beachballs, lineclip-easygfx) or print how long something
# took (lowlevel-timer, hwtimers).
# COPPERCMP_TARGET=amiga1200 for that machine; COPPERCMP_ROM names a Kickstart file.
COPPERTESTS=$(filter-out %/3d.p8 %/rasters.p8 %/star-blit.p8 %/window3d.p8 %/agabobs.p8 %/penrose-triangle.p8 %/beachballs.p8 %/lineclip-easygfx.p8 %/lowlevel-timer.p8 %/hwtimers.p8,$(wildcard .prog8-reference/examples/amiga/*.p8))
coppercmp:	$(P8P8)
	@COPPERCMP_SECONDS=$${COPPERCMP_SECONDS:-90} tests/coppercmp.sh $(P8P8) $(COPPERTESTS)

# the Atari ST (the atarist target): the programs as GEMDOS programs in Hatari, against
# the host.  ST_TOS names a TOS image; without it Hatari runs its EmuTOS.
STTESTS=tests/hello.p8 $(wildcard tests/programs/*.p8) $(CONFTESTS) $(wildcard $(patsubst %.out,%.p8,$(wildcard tests/atarist/*.out)))
stcmp:	$(P8P8)
	@tests/stcmp.sh $(P8P8) $(STTESTS)

# make maccmp: the same comparison for the Macintosh Plus, in MAME (tests/macrun.sh:
# MAC_ROMS and MAC_SYSTEM name MAME's ROM directory and a system disk)
# (fromtests_floats writes to $0400, which is the system's table of calls there)
MACTESTS=$(filter-out tests/atarist/system.p8 tests/atarist/files.p8 %/fromtests_floats.p8,$(STTESTS)) $(wildcard tests/macplus/*.p8)
maccmp:	$(P8P8)
	@STCMP_TARGET=macplus tests/stcmp.sh $(P8P8) $(MACTESTS)

# make genesiscmp: the same comparison for the Sega Genesis, in MAME (tests/genesisrun.sh;
# MAME needs no ROM file for this machine), with the machine's own programs
# (not callpointer.p8: it keeps addresses in words, which is right on this machine and not on
#  the host; not fromtests_floats.p8: it writes to $0400, which is the cartridge's ROM here)
GENESISTESTS=tests/hello.p8 $(filter-out %/callpointer.p8 %/fromtests_floats.p8,$(wildcard tests/programs/*.p8)) $(CONFTESTS) $(wildcard tests/genesis/*.p8)
genesiscmp:	$(P8P8)
	@STCMP_TARGET=genesis tests/stcmp.sh $(P8P8) $(GENESISTESTS)

# make genesissound: what the Genesis's sound chips play for tests/genesis/sound.p8, from
# MAME's recording (python3)
genesissound:	$(P8P8)
	@tests/genesissound.sh $(P8P8) | diff -u tests/expected/genesissound.txt - && echo "Genesis sound: as expected"

# make stfloat: the 68000 machines' float routines against Python's arithmetic, in Hatari
stfloat:
	@tests/softfloat/run.sh

# make amigafloat500: the programs with floats on the Amiga 500 (p8p8's float routines:
# upstream builds them for an FPU), in vamos, against the host.  Not floatrange (its
# numbers stand against each other) and fromtests_floats (it pokes at an address)
FLOATTESTS=$(shell grep -l '^%import floats' tests/programs/*.p8 tests/conformance/*.p8)
amigafloat500:	$(P8P8)
	@STCMP_TARGET=amiga500 tests/stcmp.sh $(P8P8) $(filter-out %/floatrange.p8 %/fromtests_floats.p8,$(FLOATTESTS))

# make stargs: an ST program's command line (tests/atarist/args.sh)
stargs:	$(P8P8)
	@tests/atarist/args.sh $(P8P8) > build/stargs.txt 2>&1; \
	if cmp -s build/stargs.txt tests/expected/stargs.txt; then echo "Atari ST command line: as expected"; \
	else echo "Atari ST command line: DIFFERENT"; diff build/stargs.txt tests/expected/stargs.txt | head -20; exit 1; fi

# make stscreen: the ST's text screen in its three resolutions, read back from the
# screen's memory (tests/stscreen.sh)
stscreen:	$(P8P8)
	@tests/stscreen.sh $(P8P8) > build/stscreen.txt 2>&1; \
	if cmp -s build/stscreen.txt tests/expected/stscreen.txt; then echo "Atari ST screen: as expected"; \
	else echo "Atari ST screen: DIFFERENT"; diff build/stscreen.txt tests/expected/stscreen.txt | head -20; exit 1; fi

# and for the Amiga 500: a 68000, long multiplication and division by the library's routines
amigacmp500:	$(P8P8)
	@QEMUCMP_TARGET=amiga500 tests/qemucmp.sh $(P8P8) $(AMIGATESTS)

# and for llvm16: a 6502 program built with the llvm-mos SDK, run in its simulator mos-sim
# (LLVM_MOS names the SDK, default ~/.local/llvm-mos; programs with floats are skipped: upstream has none on llvm16)
nativecmp16:	$(P8P8)
	@NATIVECMP_TARGET=llvm16 tests/nativecmp.sh $(P8P8) .prog8-reference tests/hello.p8 $(NATIVETESTS)

# llvm16 with the mos-c64 profile: Commodore 64 programs, run in VICE (needs x64sc)
# (not the programs that wait for a key: their last frame is not the same twice; and not fnv64.p8,
#  which needs four times the cycles the others are given)
nativecmp16c64:	$(P8P8)
	@NATIVECMP_TARGET=llvm16 NATIVECMP_TRIPLE=mos-c64 tests/nativecmp.sh $(P8P8) .prog8-reference tests/hello.p8 \
	    $(wildcard tests/programs/c64/*.p8) $(addprefix .prog8-reference/examples/,fibonacci.p8 primes.p8) \
	    $(filter-out %/bitshift.p8 %/animalgame.p8 %/testforloops.p8 %/fnv64.p8,$(NATIVETESTS))

# every cx16 and c64 example must build to a program file through p8p8 (nothing is run)
# (not examples/test.p8: upstream's scratch file, for whatever machine was worked on last)
buildall:	$(P8P8)
	@tests/buildall.sh $(P8P8) .prog8-reference cx16 $(filter-out %/examples/test.p8,$(wildcard .prog8-reference/examples/*.p8 .prog8-reference/examples/cx16/*.p8))
	@tests/buildall.sh $(P8P8) .prog8-reference c64 $(filter-out %/examples/test.p8,$(wildcard .prog8-reference/examples/*.p8 .prog8-reference/examples/c64/*.p8))

# what programs draw: recordings of x16emu's video for the reference build and p8p8's (see tests/gfxcmp.sh)
gfxcmp:	$(P8P8)
	@tests/gfxcmp.sh $(P8P8) .prog8-reference $(wildcard .prog8-reference/examples/*.p8 .prog8-reference/examples/cx16/*.p8)

# the 8-bit oracle: build from source and from p8p8's IR, run both in an emulator, compare what they print
# (needs 64tass and x16emu; text programs only, each runs for a few seconds)
# Left out, because they print how long they took: queens, mandelbrot, cube3d-float, cx16/sortingbench;
# and cx16/interpolation, which moves on to a next screen after a delay
EMUTESTS_COMMON=$(wildcard .prog8-reference/compiler/test/arithmetic/*.p8 .prog8-reference/compiler/test/comparisons/*.p8) \
	$(addprefix .prog8-reference/examples/,fibonacci.p8 primes.p8 maze.p8 screencodes.p8 swirl-float.p8 numbergame.p8) $(PTRTESTS) $(wildcard tests/programs/*.p8) $(CONFTESTS)
EMUTESTS=$(EMUTESTS_COMMON) .prog8-reference/examples/cx16/floatparse.p8 $(wildcard tests/programs/cx16/*.p8)
emucmp:	$(P8P8)
	@tests/emucmp.sh $(P8P8) .prog8-reference $(EMUTESTS)

# the same for the c64, in VICE (needs x64sc): the text screen is compared when the program ends
# (floatzp.p8 is not compared: the reference compiler's program does not survive it on this
# machine; make c64zp runs p8p8's)
# (bitshift.p8 waits for input, so it never ends)
# (animalgame.p8 waits for input too: its cursor blinks)
# (swirl-float.p8, numbergame.p8 and maze.p8 never end, and the last frame of a program that is
#  stopped is not the same in both builds)
EMUTESTS64=$(filter-out %/swirl-float.p8 %/numbergame.p8 %/maze.p8 %/bitshift.p8 %/animalgame.p8 %/floatzp.p8,$(EMUTESTS_COMMON)) \
	$(addprefix .prog8-reference/examples/c64/,banking.p8 charset.p8)
# the 45GS02, on the MEGA65 in xmega65 (Xemu): p8p8's 6502 code for that machine (-cpu 6502)
# against its code for the machine's own CPU; no other compiler has one to compare with
emucmp65:	$(P8P8)
	@tests/emucmp65.sh $(P8P8) $(EMUTESTS64)

# the MEGA65's own library modules (interrupts, textio in each screen, the frame, DMA
# jobs, tiles and colours), as 45GS02 code and as 6502 code in xmega65
m65lib:	$(P8P8)
	@tests/m65lib.sh $(P8P8) tests/m65lib/*.p8 | diff -u tests/expected/m65lib.txt - && echo "mega65 library: as expected"

# tools/p8m65assets.py (python3): pictures and a sound converted for the MEGA65, and
# what it refuses
m65assets:
	@tests/m65assets.sh | diff -u tests/expected/m65assets.txt - && echo "p8m65assets: as expected"

# the host library (the library's targets/host: a window with a text screen, pads): programs
# draw without a display and their pictures are compared; needs SDL2 (sdl2-config)
hostsdk:	$(P8P8)
	@tests/hostsdk.sh $(P8P8) | diff -u tests/expected/hostsdk.txt - && echo "host library: as expected"

# addresses of more than 16 bits, in assembly written by hand: the 65816's four long
# addressing modes (x16emu -c816, xscpu64) and the 45GS02's [zp],z (xmega65)
farcheck:	$(P8P8)
	@tests/farcheck.sh $(P8P8) | diff -u tests/expected/farcheck.txt -

# make c64libcheck: what p8p8's library changed in upstream's modules for the C64 and C128
c64libcheck:	$(P8P8)
	@tests/c64libcheck.sh $(P8P8) | diff -u tests/expected/c64libcheck.txt - && echo "c64 library check: as expected"

# make keycheck: the keyboard scanner (the keyboard module): its events from scans that the
# test makes up, on the host and on a C64, and the keyboards of the C64 and the VIC-20
# turned on and off
keycheck:	$(P8P8)
	@tests/keycheck.sh $(P8P8) | diff -u tests/expected/keycheck.txt - && echo "keyboard check: as expected"

# make depcheck: the rule for make that -depfile writes: a program is built by a
# Makefile that includes it, and make is run again after each kind of file it was
# built from was touched (needs 64tass)
depcheck:	$(P8P8)
	@tests/depfile.sh $(P8P8) | diff -u tests/expected/depfile.txt - && echo "dependency file: as expected"

# make c64high: a C64 program that reaches beyond $a000 starts, ends and resets: its
# startup block is below the BASIC ROM (the target's startup_first).  Needs x64sc.
c64high:	$(P8P8)
	@tests/c64high.sh $(P8P8) | diff -u tests/expected/c64high.txt - && echo "long C64 programs: as expected"

# make zpkeep: a basicsafe program puts back the zero page locations of the target's
# zp_restore list (JiffyDOS's) that it got for its variables; in x64sc and xvic
zpkeep:	$(P8P8)
	@tests/zpkeep.sh $(P8P8) | diff -u tests/expected/zpkeep.txt - && echo "zero page kept for the ROM: as expected"

# make unstable: 64tass gives up on a branch (its --long-branch going back and forth);
# p8c writes the branch out long and runs it again.  With a stand-in assembler.
unstable:	$(P8P8)
	@tests/unstable.sh $(P8P8) | diff -u tests/expected/unstable.txt - && echo "assembler that does not settle: as expected"

# make reucheck: the REU's driver (the reu module) on the C64 with every size of REU that
# VICE has and without one, and on the C128
reucheck:	$(P8P8)
	@tests/reucheck.sh $(P8P8) | diff -u tests/expected/reucheck.txt - && echo "reu check: as expected"

# make overlaycheck: programs with overlays (%overlay n) on the Commander X16, built with
# their loader and run in x16emu
overlaycheck:	$(P8P8)
	@tests/overlaycheck.sh $(P8P8) | diff -u tests/expected/overlaycheck.txt - && echo "overlay check: as expected"

# make ovsmallcheck: the same programs built with -ovsmall (thunks of three instructions on
# the C64, the C128 and the MEGA65) must print the same.
ovsmallcheck:	$(P8P8)
	@tests/ovsmall.sh $(P8P8) | diff -u tests/expected/overlaycheck.txt - && echo "overlay check with -ovsmall: as expected"

# make a2cmp: the Apple II target: the programs built for it by the reference compiler
# and by p8p8, both run in bobbin (no window), and what they print compared; then the
# text screen's routines (tests/a2/screen.p8) against what they should give
a2cmp:	$(P8P8)
	@tests/a2cmp.sh $(P8P8) tests/hello.p8 $(wildcard tests/programs/*.p8 tests/conformance/*.p8 tests/a2/*.p8) \
		$(wildcard .prog8-reference/compiler/test/arithmetic/*.p8 .prog8-reference/compiler/test/comparisons/*.p8)
	@tests/a2cmp.sh -screen $(P8P8) | diff -u tests/expected/a2screen.txt - && echo "Apple II screen: as expected"

# make ataricmp: the Atari target: the programs built for it by the reference compiler
# and by p8p8, both run in atari800 (no window) until they end, and the text screens
# they leave compared; then the text screen's routines (tests/atari/screen.p8) against
# what they should give, and the file routines on the emulator's H: device
ataricmp:	$(P8P8)
	@tests/ataricmp.sh $(P8P8) tests/hello.p8 $(wildcard tests/programs/*.p8 tests/conformance/*.p8) \
		$(wildcard .prog8-reference/compiler/test/arithmetic/*.p8 .prog8-reference/compiler/test/comparisons/*.p8)
	@tests/ataricmp.sh -screen $(P8P8) tests/atari/screen.p8 | diff -u tests/expected/atariscreen.txt - && echo "Atari screen: as expected"
	@tests/ataricmp.sh -screen $(P8P8) tests/atari/files.p8 | diff -u tests/expected/atarifiles.txt - && echo "Atari files: as expected"
	@tests/ataricmp.sh -screen $(P8P8) tests/atari/rename.p8 | diff -u tests/expected/atarirename.txt - && echo "Atari rename: as expected"

# make a2dos A2DOS33=<disk image>: the Apple II's file routines (diskio), run from a copy
# of a disk that starts DOS 3.3 (Apple's, so it does not come with p8p8), in bobbin
a2dos:	$(P8P8)
	@if [ -n "$(A2DOS33)" ]; then A2DOS33="$(A2DOS33)" tests/a2dos.sh $(P8P8) | diff -u tests/expected/a2dos.txt - && echo "Apple II files (DOS 3.3): as expected"; \
	else echo "Apple II files: not run (A2DOS33 names no DOS 3.3 disk image)"; fi

# make a2prodos A2PRODOS=<disk image>: the prodos target's file routines (diskio), run
# with ProDOS started from a copy of the disk (Apple's too; bobbin comes with one)
a2prodos:	$(P8P8)
	@if [ -n "$(A2PRODOS)" ]; then A2PRODOS="$(A2PRODOS)" tests/prodos.sh $(P8P8) | diff -u tests/expected/prodos.txt - && echo "Apple II files (ProDOS): as expected"; \
	else echo "Apple II files (ProDOS): not run (A2PRODOS names no ProDOS disk image)"; fi

# make z80cmp: the Z80 code generator (new): the test programs built for the host and for
# CP/M on the Z80 (the cpm target), run in tnylpo, their output compared.
# What it cannot build yet is counted, not a failure.
z80cmp:	$(P8P8)
	@tests/z80cmp.sh $(P8P8) $(wildcard tests/programs/*.p8 tests/conformance/*.p8 tests/z80/*.p8)

# make nescmp: the nes target against the host: the test programs built for both, the
# second run in nes_py (NES_PYTHON names a Python that has it), their output compared.
# A program that writes to an array with values differs there: the program is ROM.
nescmp:	$(P8P8)
	@tests/nescmp.sh $(P8P8) tests/hello.p8 $(wildcard tests/programs/*.p8 tests/conformance/*.p8)

# make nescmpmmc1: the same for the nesmmc1 target (a cartridge with the MMC1: the
# variables in its RAM, overlays in its banks), with the overlays' test programs.
nescmpmmc1:	$(P8P8)
	@NES_TARGET=nesmmc1 tests/nescmp.sh $(P8P8) tests/hello.p8 $(wildcard tests/programs/*.p8 tests/conformance/*.p8) \
		tests/overlay/words.p8 tests/overlay/subs.p8 tests/overlay/listed.p8 tests/overlay/data.p8 tests/overlay/named.p8

# make snescmp: the snes target against the host: the test programs built for both, the
# second run in MAME (SNES_ROMS names a directory with its ROM for the snes machine),
# their output compared.  The code is the 65816's, in native mode.  The overlays' test
# programs are built with their code in the cartridge's other banks.
snescmp:	$(P8P8)
	@tests/snescmp.sh $(P8P8) tests/hello.p8 $(wildcard tests/programs/*.p8 tests/conformance/*.p8) \
		tests/overlay/words.p8 tests/overlay/subs.p8 tests/overlay/listed.p8 tests/overlay/data.p8 tests/overlay/named.p8

# make snessound: what the SNES's sound chip plays for tests/snes/sound.p8, from MAME's
# recording (SNES_ROMS as for snescmp; python3)
snessound:	$(P8P8)
	@if [ -z "$$SNES_ROMS" ]; then echo "SNES sound: not run (SNES_ROMS names no directory with MAME's ROM for snes)"; \
	else tests/snessound.sh $(P8P8) | diff -u tests/expected/snessound.txt - && echo "SNES sound: as expected"; fi

# make doscmp: the 8086 code generator against the host: the programs built for the dos
# target (.COM files) and run in DOSBox-X, without a window (needs nasm and dosbox-x).
doscmp:	$(P8P8)
	@tests/doscmp.sh $(P8P8) $(wildcard tests/programs/*.p8 tests/conformance/*.p8 tests/z80/*.p8 tests/dos/*.p8)

# make dossoftcmp: the same programs with the float routines that use no 8087.
# make dosnofpucmp: the programs with floats as make doscmp builds them (both kinds of
# routines), on an emulated machine without an 8087.
# make dosexecmp: the same programs as .EXE files (the dosexe target: code and data in
# segments of their own).
dossoftcmp:	$(P8P8)
	@DOSCMP_FLOATS=soft tests/doscmp.sh $(P8P8) $(wildcard tests/programs/*.p8 tests/conformance/*.p8 tests/z80/*.p8 tests/dos/*.p8)

dosnofpucmp:	$(P8P8)
	@DOSCMP_NOFPU=1 tests/doscmp.sh $(P8P8) $(wildcard tests/programs/float*.p8 tests/programs/longfloat_in.p8 tests/conformance/floating.p8)

dosexecmp:	$(P8P8)
	@DOSCMP_TARGET=dosexe tests/doscmp.sh $(P8P8) $(wildcard tests/programs/*.p8 tests/conformance/*.p8 tests/z80/*.p8 tests/dos/*.p8)

# make m6809cmp: the 6809 code generator against the host: the programs built for the
# sim6809 target and run in usim09batch (needs lwasm of lwtools, and usim09batch).
m6809cmp:	$(P8P8)
	@tests/m6809cmp.sh $(P8P8) $(wildcard tests/programs/*.p8 tests/conformance/*.p8 tests/z80/*.p8 tests/m6809/*.p8)

# tools/p8rpassets.py (python3): pictures and a sound converted for the Picocomputer
# 6502, and what it refuses
rpassets:
	@tests/rpassets.sh | diff -u tests/expected/rpassets.txt - && echo "p8rpassets: as expected"

# make rp6502cmp: the Picocomputer 6502 target against the host: the programs built for
# it and run in rp6502-emu without a window (needs clang, 64tass and rp6502-emu).  Not
# convedge and strlib: upstream's conv and strings for the 6502 read hex digits as
# PETSCII has them and hash another way than the host's, on every 6502 machine.
# The overlay suite's programs are run here too: this machine's overlays are files in
# its ROM file.
RP6502TESTS = $(filter-out %/convedge.p8 %/strlib.p8,$(wildcard tests/programs/*.p8 tests/conformance/*.p8)) $(wildcard tests/rp6502/*.p8) $(wildcard tests/overlay/*.p8)
rp6502cmp:	$(P8P8)
	@tests/rp6502cmp.sh $(P8P8) tests/hello.p8 $(RP6502TESTS)

# make slatecmp: the Slate target against the host: the programs built for both, the
# second started from a card in Slate's terminal in x16emu, and what they print compared;
# every listing is looked through for page 0 reached by an absolute address
# (tests/slatecmp.sh; SLATE_SRC and SLATE_EMU name Slate's checkout and the emulator
# with its test patch)
SLATETESTS = $(filter-out %/convedge.p8 %/strlib.p8 %/rangecast.p8,$(wildcard tests/programs/*.p8 tests/conformance/*.p8)) $(wildcard tests/slate/*.p8) $(wildcard tests/overlay/*.p8)
slatecmp:	$(P8P8)
	@tests/slatecmp.sh $(P8P8) tests/hello.p8 $(SLATETESTS)

# make plus4cmp: the Plus/4 target against the C64: the programs built for both and run
# in VICE without a window, the screens they leave compared (needs 64tass, xplus4 and
# x64sc).  A program with floats, which the Plus/4 target does not have, is not built
# and is counted.  Not rangecast, which adds what happens to be in the virtual registers
# (zero on the C64, the cassette buffer's bytes here), structmapped, which writes
# at $8000, where this machine reads its ROM, and fromtests_structs, which writes at
# $0600 and $0700: the C64's screen, this machine's own variables.
PLUS4TESTS = $(filter-out %/rangecast.p8 %/structmapped.p8 %/fromtests_structs.p8,$(wildcard tests/programs/*.p8 tests/conformance/*.p8))
plus4cmp:	$(P8P8)
	@tests/plus4cmp.sh $(P8P8) tests/hello.p8 $(PLUS4TESTS)

# make f256cmp: the Foenix F256 target against the host: the programs built for both and
# run (the second in MAME's F256K; tests/f256run.sh says what F256_MAME, F256_ROMS and
# F256_SDCARD must name), what they print compared; and tests/f256, which try the library
# on the MicroKernel: the keys, the clock, events and the files on the SD card.
# The overlay suite's programs are run here too: this machine's overlays are segments of
# the program's file, in RAM blocks beyond its 64 KB.
# Not convedge and strlib (upstream's conv and strings for the 6502 read hex digits as
# PETSCII has them and hash another way than the host's) and rangecast (it adds what
# happens to be in the virtual registers).
# F256_KERNEL=2026 says that F256_ROMS has a MicroKernel of 2026, with the current
# directory and the kinds of directory entries: tests/f256new is run too then.
ifeq ($(F256_KERNEL),2026)
F256NEW = $(wildcard tests/f256new/*.p8)
endif
F256TESTS = $(F256NEW) $(wildcard tests/f256/*.p8) $(wildcard tests/overlay/*.p8) $(filter-out %/convedge.p8 %/strlib.p8 %/rangecast.p8,$(wildcard tests/programs/*.p8 tests/conformance/*.p8))
f256cmp:	$(P8P8)
	@tests/f256cmp.sh $(P8P8) tests/hello.p8 $(F256TESTS)

# make f256sound: what the F256's sound generators play in MAME's F256K, from its recording
# (tests/f256sound.sh; F256_MAME, F256_ROMS and F256_SDCARD as for f256cmp)
f256sound:	$(P8P8)
	@tests/f256sound.sh $(P8P8) | diff -u tests/expected/f256sound.txt - && echo "F256 sound: as expected"

# make f256flathw: the f256flat target on a real F256K2 or Jr2 over its debug port (there is
# no emulator of an F256 with a 65816): tests/f256flat and the far memory tests.
f256flathw:	$(P8P8)
	@tests/f256flathw.sh $(P8P8)

# make f256flatcmp: the test programs built for f256flat print on a real machine what they
# print on the host (tests/f256flatcmp.sh says how the screen is compared); half an hour
f256flatcmp:	$(P8P8)
	@tests/f256flatcmp.sh $(P8P8) tests/hello.p8 $(filter-out %/convedge.p8 %/strlib.p8 %/rangecast.p8,$(wildcard tests/programs/*.p8 tests/conformance/*.p8))

# make plus4ramcmp: the same for the plus4ram target (the program with the ROMs switched
# out, in the memory up to $fd00), and tests/plus4/ramhigh.p8, which has the library
# above $8000 and uses what needs the ROM from there (its screen is in tests/plus4ram/).
plus4ramcmp:	$(P8P8)
	@PLUS4CMP_TARGET=plus4ram tests/plus4cmp.sh $(P8P8) tests/hello.p8 tests/plus4/ramhigh.p8 $(PLUS4TESTS)

# make cococmp: the same for the Color Computer 2, run in XRoar without a window (it needs
# the machine's ROMs where XRoar looks for them); a few seconds for each program.
cococmp:	$(P8P8)
	@M6809CMP_MACHINE=coco2 tests/m6809cmp.sh $(P8P8) $(wildcard tests/programs/*.p8 tests/conformance/*.p8 tests/z80/*.p8 tests/m6809/*.p8)

# make coco3cmp: the same for the coco3 target on XRoar's Color Computer 3, on its 32
# column screen and then on its 80 column one; make coco3screen: what is in the 80
# column screen's memory after a program wrote to it
coco3cmp:	$(P8P8)
	@M6809CMP_MACHINE=coco3 tests/m6809cmp.sh $(P8P8) $(wildcard tests/programs/*.p8 tests/conformance/*.p8 tests/z80/*.p8 tests/m6809/*.p8)
	@M6809CMP_MACHINE=coco3w tests/m6809cmp.sh $(P8P8) $(wildcard tests/programs/*.p8 tests/conformance/*.p8 tests/z80/*.p8 tests/m6809/*.p8)

# make coco3ramcmp: the same for the coco3ram target (the program with blocks of its
# own where BASIC is), on the 80 column screen
coco3ramcmp:	$(P8P8)
	@M6809CMP_MACHINE=coco3ram tests/m6809cmp.sh $(P8P8) $(wildcard tests/programs/*.p8 tests/conformance/*.p8 tests/z80/*.p8 tests/m6809/*.p8)

# make cocoramcmp: the same for the coco2ram target (the program with the ROMs switched out)
cocoramcmp:	$(P8P8)
	@M6809CMP_MACHINE=coco2ram tests/m6809cmp.sh $(P8P8) $(wildcard tests/programs/*.p8 tests/conformance/*.p8 tests/z80/*.p8 tests/m6809/*.p8)
	@echo "and with -varshigh 0 (variables in the memory where the ROMs were)"
	@M6809CMP_MACHINE=coco2ram M6809CMP_OPTIONS="-varshigh 0" tests/m6809cmp.sh $(P8P8) $(wildcard tests/programs/*.p8 tests/conformance/*.p8 tests/z80/*.p8 tests/m6809/*.p8)

# make dragoncmp: the same for the dragon32 target, on XRoar's Dragon 32 and Dragon 64
dragoncmp:	$(P8P8)
	@M6809CMP_MACHINE=dragon32 tests/m6809cmp.sh $(P8P8) $(wildcard tests/programs/*.p8 tests/conformance/*.p8 tests/z80/*.p8 tests/m6809/*.p8)
	@M6809CMP_MACHINE=dragon64 tests/m6809cmp.sh $(P8P8) $(wildcard tests/programs/*.p8 tests/conformance/*.p8 tests/z80/*.p8 tests/m6809/*.p8)

coco3screen:	$(P8P8)
	@tests/coco3screen.sh $(P8P8)

# make cocosys: files on the Color Computer (diskio), in XRoar with a disk image that
# toolshed's decb makes and reads back, and the memory modules (highram)
cocosys:	$(P8P8)
	@tests/cocosys.sh $(P8P8)

# make mapcheck: the program's map (-map) for every CPU: test programs are built for a
# number of targets, and tools/p8size.py says of each map whether its entries fill the
# program's regions to the byte.  (No emulator; a target whose assembler is missing is
# left out.)
mapcheck:	$(P8P8)
	@tests/mapcheck.sh $(P8P8)

# make analyzecheck: p8analyze (tools/p8analyze.py, python3) on a program with overlays,
# built for a machine that copies them and one that has them in banks (needs 64tass)
analyzecheck:	$(P8P8)
	@python3 tests/analyzecheck.py $(P8P8)

# make fmtcheck: the formatter (tools/p8fmt.py, python3) against its samples in
# tests/p8fmt, and on every Prog8 source here: what it writes must be the same program
# (its own check, and p8c parses it to the same tree).  Nothing is rewritten.
fmtcheck:	$(P8P8)
	@python3 tests/fmtcheck.py $(P8P8)

# make genesisports: no clr on a chip's register in a Genesis program (the 68000 reads before
# it clears, and the picture chip stops a real machine for that; MAME does not notice)
genesisports:	$(P8P8)
	@python3 tests/genesisports.py $(P8P8)

# make c64zp: variables in the zero page of a C64 program with floating point stay what they
# are (tests/programs/floatzp.p8 in VICE)
c64zp:	$(P8P8)
	@python3 tests/c64zp.py $(P8P8)

# make zpcheck [ZPTARGETS="c64 pet32"]: the free zero page locations of the Commodore
# targets are free: a program fills each list and looks at it again five seconds later,
# in VICE, and the interrupt handler's code in the ROM is followed (tests/zpcheck.py).
zpcheck:	$(P8P8)
	@$(MD) build/zpcheck
	@python3 tests/zpcheck.py $(P8P8) lib build/zpcheck $(ZPTARGETS)

# make cbench: the benchmarks of C-Bench-64 that upstream has in Prog8, built for the C64 by
# p8c, by prog8c-llvm and (where OSCAR64 names it and CBENCH_SRC the C sources) by Oscar64,
# and timed in VICE to the cycle.  It prints a table; see tests/cbench.py.
cbench:	$(P8P8)
	@python3 tests/cbench.py $(P8P8) $(BENCH)

# make entropycheck: sys.entropy() (p8p8's own) is in every target's library.
entropycheck:	$(P8P8)
	@tests/entropycheck.sh $(P8P8)

# make trs80cmp: the same against the host for the TRS-80 Model I, run in trs80gp (TRS80GP
# names it), which opens a window for each program.
trs80cmp:	$(P8P8)
	@Z80CMP_MACHINE=trs80 tests/z80cmp.sh $(P8P8) $(wildcard tests/programs/*.p8 tests/conformance/*.p8 tests/z80/*.p8)

# make trs80cmp3: the same on the Model III, with TRSDOS 1.3 and then with LDOS
trs80cmp3:	$(P8P8)
	@TRS80_MODEL="-m3" Z80CMP_MACHINE=trs80 tests/z80cmp.sh $(P8P8) $(wildcard tests/programs/*.p8 tests/conformance/*.p8 tests/z80/*.p8)
	@TRS80_MODEL="-m3 -ld" Z80CMP_MACHINE=trs80 tests/z80cmp.sh $(P8P8) $(wildcard tests/programs/*.p8 tests/conformance/*.p8 tests/z80/*.p8)

# make trs80cmp4: the same on the Model 4 (the trs80m4 target)
trs80cmp4:	$(P8P8)
	@Z80CMP_MACHINE=trs80m4 tests/z80cmp.sh $(P8P8) $(wildcard tests/programs/*.p8 tests/conformance/*.p8 tests/z80/*.p8)

# make m4overlay: overlays on the Model 4 with 128 KB (two banks at $8000, each overlay a
# file of its own beside the program), run from a disk in trs80gp
m4overlay:	$(P8P8)
	@tests/m4overlay.sh $(P8P8) | diff -u tests/expected/m4overlay.txt - && echo "overlays on the TRS-80 Model 4: as expected"

# make zxcmp: the same on the ZX Spectrum (the zxspectrum target), in MAME; ZX_ROMS names
# the directory with the Spectrum's ROM for MAME (spectrum/spectrum.rom)
zxcmp:	$(P8P8)
	@Z80CMP_MACHINE=zxspectrum tests/z80cmp.sh $(P8P8) $(wildcard tests/programs/*.p8 tests/conformance/*.p8 tests/z80/*.p8)

# make zxscreen: the screen, the colours, the pixels and the clock of the zxspectrum target
zxscreen:	$(P8P8)
	@tests/zxscreen.sh $(P8P8) | diff -u tests/expected/zxscreen.txt - && echo "zx spectrum screen: as expected"

# make zx128cmp: make zxcmp for the zxspectrum128 target, on MAME's +2 (specpls2)
zx128cmp:	$(P8P8)
	@Z80CMP_MACHINE=zxspectrum128 tests/z80cmp.sh $(P8P8) $(wildcard tests/programs/*.p8 tests/conformance/*.p8 tests/z80/*.p8)

# make zxoverlay: programs with overlays (%overlay n) on the ZX Spectrum 128, loaded from
# their tape files and run in MAME's +2
zxoverlay:	$(P8P8)
	@tests/zxoverlay.sh $(P8P8) | diff -u tests/expected/zxoverlay.txt - && echo "zx spectrum overlays: as expected"

# make trs80screen: the screen routines of the TRS-80 targets, on the three models
trs80screen:	$(P8P8)
	@tests/trs80screen.sh $(P8P8)

# make trs80dos: the DOS must still work after a program has ended (with floats and without)
trs80dos:	$(P8P8)
	@tests/trs80dos.sh $(P8P8)

# make z80bench: the size and running time of a small benchmark as a CP/M program
z80bench:	$(P8P8)
	@tests/z80bench.sh $(P8P8)

# make z80sys: the command line, the wait and files on CP/M, against what they must print
z80sys:	$(P8P8)
	@tests/z80sys.sh $(P8P8)

# make trs80sys: the command line, the directory and files on the TRS-80 models
trs80sys:	$(P8P8)
	@tests/trs80sys.sh $(P8P8)

# make z80ref: the same programs built for CP/M by prog8c-llvm (llvm-z80 and z88dk) and by
# p8c, both run in tnylpo.  The comparison for floats, which are 32 bits there and 64 on
# the host.  Needs LLVM_Z80 and Z88DK.
z80ref:	$(P8P8)
	@tests/z80ref.sh $(P8P8) $(wildcard tests/programs/*.p8 tests/conformance/*.p8 tests/z80/*.p8)

emucmp64:	$(P8P8)
	@EMUCMP_TARGET=c64 tests/emucmp.sh $(P8P8) .prog8-reference $(EMUTESTS64)

# the 65816: p8p8's code for that CPU (-cpu 65816) on x16emu -c816 and on VICE's SuperCPU C64 (xscpu64),
# against the reference compiler's 65C02 and 6502 programs on the same machines
emucmp816:	$(P8P8)
	@EMUCMP_CPU=65816 EMUCMP_CODEGEN=own tests/emucmp.sh $(P8P8) .prog8-reference $(EMUTESTS)
emucmp64816:	$(P8P8)
	@EMUCMP_CPU=65816 EMUCMP_CODEGEN=own EMUCMP_TARGET=c64 tests/emucmp.sh $(P8P8) .prog8-reference $(EMUTESTS64)

# make quick816: a few minutes, for use after every change to the 65816 code.  The
# programs that have caught mistakes there so far, on both machines; the full suites
# (emucmp816, emucmp64816, and the 6502 ones) are for a finished piece of work.
QUICK816=tests/hello.p8 tests/programs/wordruns.p8 tests/programs/constmul.p8 tests/programs/defer.p8 \
	tests/conformance/arith.p8 tests/conformance/assign.p8 tests/conformance/arrays.p8 tests/conformance/pointers.p8 \
	tests/conformance/compare.p8 tests/conformance/control.p8 .prog8-reference/compiler/test/arithmetic/minus.p8 \
	.prog8-reference/compiler/test/comparisons/more_compares.p8
QUICK816C64=tests/programs/wordruns.p8 tests/conformance/arith.p8 tests/conformance/compare.p8 tests/conformance/floating.p8 \
	.prog8-reference/compiler/test/arithmetic/div.p8
quick816:	$(P8P8)
	@EMUCMP_SECONDS=3 EMUCMP_CPU=65816 EMUCMP_CODEGEN=own tests/emucmp.sh $(P8P8) .prog8-reference $(QUICK816) | grep -v '^ok'
	@EMUCMP_CPU=65816 EMUCMP_CODEGEN=own EMUCMP_TARGET=c64 tests/emucmp.sh $(P8P8) .prog8-reference $(QUICK816C64) | grep -v '^ok'

# the self-hosting test: stage 2 is p8p8 compiled by itself, stage 3 must be identical to stage 2
bootstrap:	$(P8P8)
	@BOOTSTRAP_TARGET=$(TARGET) tests/bootstrap.sh $(P8P8) .prog8-reference $(MAIN) $(SRCDIRS)

stats:	$(P8P8)
	@echo "source lines:"; wc -l $(SRCS) | sort -n
	@echo "executables:"; ls -l $(P8P8) $(TESTBIN) 2>/dev/null | awk '{print $$5, $$9}'

#
# end-of-file
#
