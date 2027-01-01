#!/usr/bin/env python3
"""Looks through assembler listings (p8c -asmlist: name.list) for instructions that
reach page 0 of memory by an absolute address: "lda $0024,y", "jmp ($0024)".

On a machine where the direct page is not page 0 (-target slate: every task has its
own) such an instruction reads or writes somebody else's memory, and the assembler
writes it without a word wherever a direct page cell is used with an addressing mode
the direct page does not have.  Prints each one; the exit code is 1 if there was any.

    dpcheck.py name.list ...
"""
import re, sys

ABSOLUTE = {0x0C, 0x0D, 0x0E, 0x1C, 0x20, 0x2C, 0x2D, 0x2E, 0x4C, 0x4D, 0x4E, 0x6D, 0x6E, 0x8C, 0x8D, 0x8E,
            0x9C, 0xAC, 0xAD, 0xAE, 0xCC, 0xCD, 0xCE, 0xEC, 0xED, 0xEE,                     # abs
            0x1D, 0x1E, 0x3C, 0x3D, 0x3E, 0x5D, 0x5E, 0x7D, 0x7E, 0x9D, 0x9E, 0xBC, 0xBD, 0xDD, 0xDE, 0xFD, 0xFE,  # abs,x
            0x19, 0x39, 0x59, 0x79, 0x99, 0xB9, 0xBE, 0xD9, 0xF9,                           # abs,y
            0x6C, 0x7C, 0xFC, 0xDC}                                                         # (abs) (abs,x) [abs]
CODE = re.compile(r"^\.([0-9a-f]{4,6})\t([0-9a-f]{2}) ([0-9a-f]{2}) ([0-9a-f]{2})\t(.*)$")

found = 0
for path in sys.argv[1:]:
    for line in open(path, errors="replace"):
        m = CODE.match(line.rstrip("\n"))
        if m and int(m.group(2), 16) in ABSOLUTE and m.group(4) == "00":
            found += 1
            print(f"{path}: ${m.group(1)}: {' '.join(m.group(5).split())}")
sys.exit(1 if found else 0)
