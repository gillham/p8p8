#!/usr/bin/env python3
"""Makes lib/targets/slate/slate_rt.p8, the entries of Slate's runtime library in ROM,
from Slate's include/runtime.inc:

    tools/slatert.py <Slate checkout>/include/runtime.inc > lib/targets/slate/slate_rt.p8
    tools/slatert.py <Slate checkout>/include/runtime.inc asm > lib/targets/slate/runtime.asm

The library is a draft while RT_DRAFT has its top bit set: its addresses may change
with every ROM, and this file is made again then.  A program compares rt.version()
with rt.DRAFT before it uses an entry (rt.ready()).
"""
import re, sys

def number(text):
    text = text.strip()
    return int(text[1:], 16) if text.startswith("$") else int(text)

lines = open(sys.argv[1]).read().splitlines()
values, entries, others = {}, [], []
for line in lines:
    m = re.match(r"(RT_\w+)\s*=\s*RT_BASE \+ 3 \* \$([0-9A-Fa-f]{2})\s*;\s*(.*)", line)
    if m:
        entries.append((m.group(1)[3:], int(m.group(2), 16), m.group(3).strip()))
        continue
    m = re.match(r"(\w+)\s*=\s*(\$[0-9A-Fa-f]+|\d+)\s*(?:;\s*(.*))?$", line)
    if m:
        values[m.group(1)] = number(m.group(2))
        if m.group(1) not in ("RT_BASE",):
            others.append((m.group(1), number(m.group(2)), (m.group(3) or "").strip()))
base = values["RT_BASE"]
if sys.argv[2:] == ["asm"]:
    # the same for the library's own assembly: lib/targets/slate/runtime.asm
    print(f"; The entries of Slate's runtime library in ROM, for the library's assembly.  MADE BY")
    print(f"; tools/slatert.py from Slate's include/runtime.inc (draft ${values['RT_DRAFT']:04x}); do not change it by hand.")
    for name, value, comment in others:
        print(f"{name} = ${value:04x}")
    for name, slot, comment in entries:
        print(f"RT_{name} = ${base + 3 * slot:04x}")
    sys.exit(0)
print(f"""; The entries of Slate's runtime library in ROM: -target slate.  MADE BY tools/slatert.py
; from Slate's include/runtime.inc (draft ${values['RT_DRAFT']:04x}); do not change it by hand.
;
; The library is a ROM bank that the system has selected when a program starts.  An
; entry is called with 16-bit registers; rt.entry does that for a Prog8 program:
;       failed, result = rt.entry(rt.MUL16, 300)       ; cx16.r11 = 500 before it
; See rt.entry below for where the other registers are.  Slate's docs/RUNTIME.md
; describes the entries; the comments here are its own short ones.

rt {{
    %option no_symbol_prefixing, ignore_unused
""")
taken = {name for name, slot, comment in entries}
for name, value, comment in others:
    short = name[3:] if name.startswith("RT_") else name
    # (a constant with the name of an entry without its RT_: the constant is F_NAME here)
    if short in taken: short = "F_" + short
    print(f"    const uword {short} = ${value:04x}" + (f"    ; {comment}" if comment else ""))
print()
for name, slot, comment in entries:
    print(f"    const uword {name} = ${base + 3 * slot:04x}    ; {comment}")
print("""
    ; Calls an entry (rt.entry: "call" is a builtin of the language).  What the library takes in A is the argument; X is cx16.r10, Y is
    ; cx16.r11, and r0-r7 are cx16.r0-r7.  Returns the carry and what the library left
    ; in A; X and Y are in cx16.r10 and cx16.r11 afterwards, r0-r7 in cx16.r0-r7.
    asmsub entry(uword address @R9, uword a @AY) -> bool @Pc, uword @AY {
        %asm {{
            sta  P8ZP_SCRATCH_W1
            sty  P8ZP_SCRATCH_W1+1
            rep  #$30
            .al
            .xl
            lda  cx16.r0
            sta  $00
            lda  cx16.r1
            sta  $02
            lda  cx16.r2
            sta  $04
            lda  cx16.r3
            sta  $06
            lda  cx16.r4
            sta  $08
            lda  cx16.r5
            sta  $0a
            lda  cx16.r6
            sta  $0c
            lda  cx16.r7
            sta  $0e
            pea  #_back-1
            lda  cx16.r9
            dec  a
            pha
            ldx  cx16.r10
            ldy  cx16.r11
            lda  P8ZP_SCRATCH_W1
            rts                         ; to the entry, which returns to _back
_back       stx  cx16.r10
            sty  cx16.r11
            pha                         ; (none of this changes the carry)
            lda  $00
            sta  cx16.r0
            lda  $02
            sta  cx16.r1
            lda  $04
            sta  cx16.r2
            lda  $06
            sta  cx16.r3
            lda  $08
            sta  cx16.r4
            lda  $0a
            sta  cx16.r5
            lda  $0c
            sta  cx16.r6
            lda  $0e
            sta  cx16.r7
            pla
            sep  #$30
            .as
            .xs
            xba
            tay
            xba
            rts
        }}
    }

    asmsub version() -> uword @AY {
        ; -- what the library in this ROM says it is; rt.DRAFT is what this file is for
        %asm {{
            rep  #$30
            .al
            .xl
            jsr  VERSION
            sep  #$30
            .as
            .xs
            xba
            tay
            xba
            rts
        }}
    }

    sub ready() -> bool {
        ; -- is the library the one this program was built for?
        return version() == DRAFT
    }
}""")
