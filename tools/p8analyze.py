#!/usr/bin/env python3
"""Analyses of a Prog8 program built by p8c, to find what could be smaller or faster.

Experimental: the reports and their options may still change.

    p8analyze overlays PROG.asm              # the calls that cross overlays (PROG.p8map beside it)
    p8analyze overlays PROG.asm --suggest    # and a layout that fits
    p8analyze overlays PROG.asm --free 4000  # and one with 4000 bytes of main memory free
    p8analyze overlays PROG.asm -v           # and the subroutines that run the most
    p8analyze overlays PROG.asm --json       # everything, for a script

overlays
    Reads the assembly that p8c wrote for a 6502 program with overlays for its
    calls, and the map of the same build (p8c -map: name.p8map) for the bytes
    of each subroutine, where each one is, and what the ways into the overlays
    and the loader take.  p8c writes both also when the program does not fit.
    It reports

      * how full main memory and each overlay are: as the map has them, and
        for a layout that the tool makes up, an estimate from there
      * the calls from one overlay into another: each brings the callee's
        overlay in and the caller's back, every time (a copy of the whole
        overlay where the machine copies them: the C64's REU, the MEGA65;
        a change of bank on the X16 and in a cartridge, which is quick)
        A call from main memory is one of them when an overlay waits above it
        ("main, overlay 4 waits"), through however many subroutines there,
        with the runs that come by way of that overlay.
      * the calls from main memory that may bring an overlay in each time:
        the caller, or what calls it, uses another overlay in between, so
        the two take turns.  A call back into the overlay that waits brings
        nothing in.
      * the subroutines in main memory that only one overlay calls: they can
        go into that overlay and cost nothing in calls
      * with --suggest, %overlay lines for a layout that fits, moving first
        what costs nothing and then what runs least for its bytes; each move
        shows the calls it makes cross and how often the subroutine runs.
        An overlay that is too big as it was built gives subroutines to the
        others that have the room (--overlays N for empty ones) before that.
        The lines name subroutines and blocks: the strings and arrays of a
        block with %option overlay_data go with their block.
        For a program that fits: what could leave main memory next, with the
        bytes each move frees; --free N writes the lines for N bytes free.
        What a move frees is the subroutine's bytes and the difference in
        the ways in and out around it (on a machine with banks: a way in
        from main memory, one from another overlay, a way out for each
        overlay that calls a routine of main memory)
      * the largest subroutines that have to stay, with the reason

    How often a call runs is estimated, for one run of the program's start: a
    loop (the branches back to one label in a subroutine) counts 8 times for
    each call inside it, and a subroutine runs as often as all the calls to it
    together, so a call inside a loop of a subroutine that a loop calls counts
    64.  Subroutines that call each other in a circle count as one.  Four
    calls or more in a subroutine of which only one can run (a when's arms)
    share its runs; a call of something cold is no such arm.  -v lists
    the subroutines that run the most.  Calls through an address (callbacks,
    vectors) are not seen: a subroutine whose address the program takes stays
    in main memory, and counts as run once.  --callbacks lets those move too.
    That is safe (the address of a subroutine in an overlay is its way in's,
    and the map says which ones are interrupt handlers or named by assembly:
    those stay); what is not known is how often they are called, so each
    place that takes the address counts as one call from there.  The report
    names the subroutines with calls through an address, and each one whose
    address is taken with where.

    --cold NAME and --hot NAME say what the estimate cannot know: a cold one
    (an error, a dialog that waits for a key) counts as never run, with what
    only it calls; a hot one (the key loop, a redraw) as run 4096 times at
    least.  NAME is a block, a block.sub or a pattern (uilib.ask_*).  Options
    can be in a file, one to a line: @layout.opts.

    What cannot go into an overlay is the compiler's to say, and the map has
    it (p8c -map since 0.12.2: "stays" and "apart" lines, with the reason): the
    blocks its own code calls, a subroutine that assembly elsewhere names, an
    interrupt handler, assembly that keeps variables in its own code where an
    overlay is copied in afresh.  With an older map the tool guesses, and what
    it suggests has to be tried.

    Strings: p8c keeps a string in main memory unless the block that uses it
    has %option overlay_data.  The report says how many bytes of strings only
    one overlay's code names, block by block, and how many of them the code
    hands on to something that may not have the overlay in its window (they
    need a copy in main memory first).  A string is followed into the call
    that it is an argument of, no further.

    What a subroutine does with memory is not seen either: one that works on
    data in the overlays' window, or memory that the program wants free below
    it (a text buffer from sys.progend() up), needs --keep or --margin.
    --overlay-margin is the room that a move leaves in an overlay.

    A map that is older than the assembly, or has subroutines in other places
    than it, is another build's: a warning says so.

    A map without overlays (an older p8c, or -nooverlays) still gives the
    sizes; the places are then read from the assembly, and the loader is not
    counted.
"""

import argparse
import fnmatch
import json
import os
import re
import sys
from collections import Counter, defaultdict

MAIN = 0  # the place of what is not in an overlay
# The ways in and out, in main memory: p8ovt_ into an overlay from main memory, p8ovx_
# from another overlay (where that is a routine of its own: the X16, a cartridge), and
# p8ovr_N_ out of overlay N into main memory and back (the same machines).
STUBS = ("p8ovt_", "p8ovx_", "p8ovr_")

# blocks that stay in main memory: the compiler's own code calls them by name
RUNTIME_BLOCKS = {
    "(runtime)",
    "sys",
    "prog8_lib",
    "prog8_math",
    "floats",
    "cbm",
    "c64",
    "c128",
    "cx16",
    "mega65",
    "c65",
    "pet32",
    "plus4",
    "vic20",
    "f256",
}
WEIGHT_PER_LOOP = 8
MAX_RUNS = WEIGHT_PER_LOOP**8  # how often a subroutine runs is counted up to this
MAX_LOOPS = 3
COST_INTO = 1  # main memory -> an overlay: a way in, a copy now and then
COST_ACROSS = 50  # overlay -> another one: two copies of an overlay, every call
COST_ACROSS_BANKED = 3  # ... where an overlay is a bank: two changes of bank
HOT_RUNS = WEIGHT_PER_LOOP**4  # how often a subroutine named with --hot runs at least
COST_COPY = 25  # main memory -> an overlay that is not the one in the window: one copy
COST_COPY_BANKED = 1.5
ARMS = 4  # so many calls of which only one can run are a dispatcher: they share the runs
STRING_REACH = 8  # instructions after a string is named in which its call is looked for
DEFAULT_THUNK = 47  # bytes of a way in, when the assembly has none to count


def unprefix(name):
    """p8b_uilib.p8s_list_far.p8v_x -> uilib.list_far.x"""
    return ".".join(
        p[4:] if p[:4] in ("p8b_", "p8s_", "p8v_", "p8c_") else p
        for p in name.split(".")
    )


def unit_of(name):
    """what %overlay can name: block.sub for a subroutine (its own subroutines go with it)"""
    parts = name.split(".")
    return ".".join(parts[:2])


def thunk_target(name):
    """p8ovt_p8b_search_p8s_show_position -> search.show_position"""
    if not name.startswith("p8ovt_p8b_") or "_p8s_" not in name:
        return None
    block, sub = name[len("p8ovt_p8b_") :].split("_p8s_", 1)
    return f"{block}.{sub}"


# ---- the map ----


class Sizes:
    def __init__(self, path):
        self.path = path
        self.units = Counter()  # unit -> bytes of code and data
        self.strings = {}  # string_12 -> bytes
        self.var_bytes = 0
        self.other = 0  # code and data that belongs to no unit that can move
        self.start = None
        self.limit = None
        self.free = None
        self.window = None
        self.place = {}  # unit -> the overlay it is in (from the map's "in N" lines)
        self.overlay_bytes = {}  # overlay -> its bytes, as the assembler has them
        self.overlay_other = Counter()  # overlay -> bytes of no unit (a block's data)
        self.costs = {}  # ways_in, ways_out, shared, loader
        self.target = self.cpu = None
        self.modules = {}  # block -> its source file
        self.placing = None  # copied, banked or rom: how an overlay comes into the window
        self.stays = {}  # unit, or block for all of it -> the compiler's reason
        self.apart = {}  # block that cannot go as a whole -> the reason
        self.block_data = Counter()  # block -> bytes of its own tables in main memory
        self.stubs = defaultdict(list)  # p8ovt, p8ovx, p8ovr -> the bytes of each one
        with open(path, encoding="utf-8", errors="replace") as f:
            if not f.readline().startswith("p8map"):
                sys.exit(f"{path}: not a p8map file")
            for raw in f:
                fields = raw.split()
                if not fields:
                    continue
                key = fields[0]
                place = MAIN
                if key == "in":
                    place, fields = int(fields[1]), fields[2:]
                    key = fields[0]
                if key == "target":
                    self.target = fields[1]
                elif key == "cpu":
                    self.cpu = fields[1]
                elif key == "region" and fields[1] == "image":
                    self.start = int(fields[2], 16)
                elif key == "limit":
                    self.limit = int(fields[1], 16)
                elif key == "free":
                    self.free = int(fields[1])
                elif key == "window":
                    self.window = int(fields[2], 16) - int(fields[1], 16)
                elif key == "overlay":
                    self.overlay_bytes[int(fields[1])] = int(fields[3], 16) - int(
                        fields[2], 16
                    )
                elif key in ("ways_in", "ways_out", "shared", "loader"):
                    self.costs[key] = int(fields[1])
                elif key == "module":
                    self.modules[fields[1]] = " ".join(fields[2:])
                elif key == "placing":
                    self.placing = fields[1]
                elif key == "stays":
                    unit = fields[1] if fields[2] == "-" else f"{fields[1]}.{fields[2]}"
                    self.stays[unit] = " ".join(fields[3:])
                elif key == "apart":
                    self.apart[fields[1]] = " ".join(fields[2:])
                elif key in ("code", "data", "var"):
                    size, block = int(fields[2]), fields[3]
                    name = " ".join(fields[4:])
                    if name.startswith(STUBS):
                        # (a way in or out: counted for the layout that is looked at)
                        self.stubs[name[:5]].append(size)
                        continue
                    if block == "p8_overlay" or name.startswith(("p8_overlay", "p8ov_")):
                        # (the loader and what the ways share: "shared" counts them)
                        continue
                    unit = (
                        block
                        if name in ("(block)", "-")
                        else f"{block}.{name.split('.')[0]}"
                    )
                    if place != MAIN:
                        # (a variable of a subroutine in an overlay is there too)
                        if key == "data" and "." not in name:
                            self.overlay_other[place] += size
                        else:
                            self.units[unit] += size
                            self.place[unit] = place
                    elif key == "var":
                        self.var_bytes += size
                    elif key == "data" and "." not in name:
                        # (a block's own tables and strings stay in main memory)
                        self.other += size
                        self.block_data[block] += size
                    elif block == "prog8_interned_strings":
                        self.strings[name] = size
                    else:
                        self.units[unit] += size


# ---- the assembly ----

PROC = re.compile(r"^([A-Za-z_][\w.]*)\s+\.proc\b")
PEND = re.compile(r"^\s*\.pend\b")
LABEL = re.compile(r"^([A-Za-z_][\w.]*|[+-])(?::|\s|$)")
INSTR = re.compile(r"^\s*(?:[+-]\s+)?([a-z]{3,4})(?:\s+(.*?))?\s*$")
SEGMENT = re.compile(r"^p8ov_part_(\d+)\s+\.segment\b")
BRANCHES = {
    "bcc",
    "bcs",
    "beq",
    "bmi",
    "bne",
    "bpl",
    "bvc",
    "bvs",
    "bra",
    "jmp",
    "lbcc",
    "lbcs",
    "lbeq",
    "lbmi",
    "lbne",
    "lbpl",
    "lbvc",
    "lbvs",
    "lbra",
}
ADDRESS_OF = re.compile(
    r"#\s*[<>]\s*\(?\s*([A-Za-z_][\w.]*)|\.(?:word|addr)\s+([A-Za-z_][\w.]*)"
)
STRING = re.compile(r"prog8_interned_strings\.(string_\d+)")
LIMIT = re.compile(r"\.cerror\s+prog8_program_end\s*>=\s*\$([0-9a-fA-F]+)")
WINDOW = re.compile(r'\.cerror\s+\*\s*>\s*\$([0-9a-fA-F]+),\s*"overlay')
ORIGIN = re.compile(r"^\*\s*=\s*\$([0-9a-fA-F]+)")


def instruction_bytes(mnemonic, operand):
    """a rough size of a 65xx instruction (for the ways into overlays only)"""
    if not operand:
        return 1
    if operand.startswith("#"):
        return 2
    if mnemonic in BRANCHES and mnemonic != "jmp":
        return 2
    return 3


class Program:
    def __init__(self, path, known_units, callbacks=False):
        self.path = path
        self.callbacks = callbacks  # a place that takes an address counts as a call
        self.known_units = (
            known_units  # the map's: for the routines of a block in assembly
        )
        self.place = {}  # unit (or block) -> MAIN or the overlay's number
        self.calls = defaultdict(Counter)  # caller -> callee -> weight
        self.sites = defaultdict(Counter)  # caller -> callee -> calls written
        self.loops = defaultdict(Counter)  # caller -> callee -> deepest loop of a call
        self.address_taken = set()
        self.indirect = 0
        self.limit = self.window = self.origin = None
        self.overlays = 0
        self.thunk_bytes = None
        self.proc_units = set()  # what is a subroutine (the rest of the map is data)
        self.thunks = {}  # the name of a way in -> the unit it leads to
        self.string_users = defaultdict(set)  # string_12 -> the units whose code names it
        # string_12 -> what its address is given to: a unit, a name outside the program
        # (a ROM's routine), or None where no call follows (kept in a variable, returned)
        self.string_receivers = defaultdict(set)
        self.address_sites = defaultdict(set)  # unit whose address is taken -> where
        self.indirect_sites = Counter()  # unit -> calls through an address in it
        # every call that is written: [caller, callee, loops around it, the calls of the
        # same subroutine and loops of which only one can run (indexes into this list)]
        self.rows = []
        self.read()

    def read(self):
        with open(self.path, encoding="utf-8", errors="replace") as f:
            lines = f.read().splitlines()
        procs = {m.group(1) for m in map(PROC.match, lines) if m}
        # A way in names what it leads to in its own lines (".word conv.str_uw", "jsr
        # p8b_main.p8s_execute"): its own name does not say where a block's name ends
        # when the block has no prefix (p8ovt_conv_str_uw).
        current = None
        for raw in lines:
            m = PROC.match(raw)
            if m:
                current = m.group(1) if m.group(1).startswith(STUBS) else None
                continue
            if current is None:
                continue
            if PEND.match(raw):
                current = None
                continue
            m = re.match(r"\s+(?:\.word|jsr|jmp)\s+([A-Za-z_][\w.]*)", raw)
            if m and not m.group(1).startswith(("p8_overlay", "p8ov")):
                unit = unit_of(unprefix(m.group(1)))
                if m.group(1) in procs or unit in self.known_units:
                    self.thunks.setdefault(current, unit)
        place = MAIN
        stack = []  # (proc name, unit)
        labels = {}  # (proc, label) -> line
        minus = {}  # proc -> line of the last '-'
        backward = defaultdict(list)  # proc -> [(from line, to line)]
        calls = []  # (line, proc, caller, callee)
        in_thunks = False
        thunk_sizes = []
        thunk = None
        pending = []  # [string, instructions left] named and not yet given to a call
        flow = defaultdict(list)  # proc -> [(line, op, the label it may go to)]
        plus = defaultdict(list)  # proc -> the lines of its '+' labels
        for i, raw in enumerate(lines):
            line = raw.split(";", 1)[0].rstrip()
            if not line.strip():
                continue
            m = SEGMENT.match(line)
            if m:
                place = int(m.group(1))
                self.overlays = max(self.overlays, place)
                continue
            if line.strip() == ".endm" or line.strip() == ".endsegment":
                if place != MAIN and not stack:
                    place = MAIN
                continue
            m = LIMIT.search(line)
            if m:
                self.limit = int(m.group(1), 16)
            m = WINDOW.search(line)
            if m and self.origin is not None:
                self.window = int(m.group(1), 16) - self.origin
            m = ORIGIN.match(line.strip())
            if m:
                self.origin = int(m.group(1), 16)
            if line.startswith("p8ov_thunks_start"):
                in_thunks = True
            elif line.startswith("p8ov_thunks_end"):
                in_thunks = False
            m = PROC.match(line)
            if m:
                name = m.group(1)
                if name.startswith("p8ovt_"):
                    thunk = 0
                unit = unit_of(unprefix(name))
                self.place.setdefault(unit, place)
                if "." in unit and not name.startswith("p8ov"):
                    self.proc_units.add(unit)
                stack.append((name, unit))
                continue
            if PEND.match(line):
                for name, _ in pending:
                    self.string_receivers[name].add(None)
                pending = []
                if stack:
                    name, _ = stack.pop()
                    if name.startswith("p8ovt_") and thunk is not None:
                        thunk_sizes.append(thunk)
                        thunk = None
                continue
            if not stack:
                continue
            proc, unit = stack[-1]
            if re.match(r"\s+[A-Za-z_]\w*\s*(?:=|:=|\.\w+)", line) and not INSTR.match(
                line
            ):
                continue
            body = line
            m = LABEL.match(line)
            if m and not line[0].isspace():
                body = " " + line[m.end(1) :].lstrip(":")
                label = m.group(1)
                if label == "-":
                    minus[proc] = i
                elif label == "+":
                    plus[proc].append(i)
                else:
                    labels[(proc, label)] = i
                    # a routine of a library block written in assembly: block.label
                    full = f"{unprefix(proc)}.{label}"
                    if "." not in unprefix(proc) and full in self.known_units:
                        stack[-1] = (proc, full)
                        unit = full
                        self.place.setdefault(full, place)
            m = INSTR.match(body)
            if not m:
                continue
            op, operand = m.group(1).lower(), (m.group(2) or "").strip()
            if thunk is not None:
                thunk += instruction_bytes(op, operand)
            flow[proc].append((i, op, operand.split()[0] if operand else ""))
            if in_thunks or proc.startswith("p8ov"):
                continue
            if op in ("jsr", "jmp") and (
                operand.startswith("(") or re.match(r"p8ovr_\d+_pointer\b", operand)
            ):
                self.indirect += 1
                self.indirect_sites[unit] += 1
            elif (op == "jsr" or op in BRANCHES) and operand:
                # (a jmp or a branch to another subroutine is a call too: a tail call)
                callee = self.resolve(operand.split()[0], proc, procs)
                if callee is not None and callee != unit:
                    calls.append((i, proc, unit, callee))
                if op == "jsr" or callee is not None:
                    # (what the strings named just before are given to)
                    for name, _ in pending:
                        self.string_receivers[name].add(
                            callee if callee is not None else operand.split()[0]
                        )
                    pending = []
            elif op in ("sta", "stx", "sty") and pending:
                # (an argument: the string's address goes into a variable of the
                # subroutine that is called with it)
                owner = re.split(r"[+\s,]", operand)[0].rsplit(".", 1)[0]
                if owner in procs and unit_of(unprefix(owner)) != unit:
                    for entry in pending:
                        if entry[1] >= STRING_REACH - 2:
                            self.string_receivers[entry[0]].add(unit_of(unprefix(owner)))
                            entry[1] = 0
                    pending = [e for e in pending if e[1] > 0]
            for entry in pending:
                entry[1] -= 1
            for name, left in pending:
                if left <= 0:
                    self.string_receivers[name].add(None)
            pending = [e for e in pending if e[1] > 0]
            if op in BRANCHES and operand:
                target = operand.split()[0]
                if target == "-" and proc in minus:
                    backward[proc].append((minus[proc], i))
                elif (proc, target) in labels:
                    backward[proc].append((labels[(proc, target)], i))
            for m in STRING.finditer(operand):
                self.string_users[m.group(1)].add(unit)
                if all(e[0] != m.group(1) for e in pending):
                    pending.append([m.group(1), STRING_REACH])
            for a, b in ADDRESS_OF.findall(operand):
                name = a or b
                if self.thunk_target(name):
                    # (the address of a subroutine in an overlay is its way in's: calls
                    # through it are seen as calls from here, once)
                    calls.append((i, proc, unit, self.thunk_target(name)))
                    self.address_sites[self.thunk_target(name)].add(unit)
                elif name in procs and not name.startswith(("p8ov", "prog8_interned")):
                    taken = unit_of(unprefix(name))
                    self.address_taken.add(taken)
                    self.address_sites[taken].add(unit)
                    if self.callbacks and taken != unit:
                        calls.append((i, proc, unit, taken))
        # one loop for each label that branches go back to (a when's cases that each
        # jump back to the top of a repeat are one loop): from it to the last of them
        loops = defaultdict(dict)
        for proc, ranges in backward.items():
            for a, b in ranges:
                loops[proc][a] = max(b, loops[proc].get(a, b))
        by_proc = defaultdict(list)
        for line, proc, caller, callee in calls:
            around = tuple(sorted(a for a, b in loops[proc].items() if a <= line <= b))
            by_proc[proc].append((line, len(self.rows)))
            self.rows.append([caller, callee, min(MAX_LOOPS, len(around)), [], around])
        # Of the calls in one subroutine, which can run in the same pass through it?
        # One that no way leads to from another, nor from it to the other, is in another
        # arm of a when or an if: forward through the instructions, branches followed.
        for proc, sites in by_proc.items():
            if len(sites) < ARMS:
                continue
            instrs = flow[proc]
            at = {line: n for n, (line, _, _) in enumerate(instrs)}
            site_bit = {}
            for line, row in sites:
                if line in at:
                    site_bit.setdefault(at[line], 0)
                    site_bit[at[line]] |= 1 << row
            lines_of = [line for line, _, _ in instrs]

            def first_at(line):
                # (the first instruction at or after a label's line)
                lo, hi = 0, len(lines_of)
                while lo < hi:
                    mid = (lo + hi) // 2
                    if lines_of[mid] < line:
                        lo = mid + 1
                    else:
                        hi = mid
                return lo

            reach = [0] * (len(instrs) + 1)
            for n in range(len(instrs) - 1, -1, -1):
                line, op, target = instrs[n]
                r = site_bit.get(n, 0)
                if op not in ("jmp", "bra", "lbra", "rts", "rti"):
                    r |= reach[n + 1]
                if op in BRANCHES and target:
                    to = None
                    if target == "+":
                        later = [x for x in plus[proc] if x > line]
                        to = first_at(later[0]) if later else None
                    elif (proc, target) in labels and labels[(proc, target)] > line:
                        to = first_at(labels[(proc, target)])
                    if to is not None and to > n:
                        r |= reach[to]
                reach[n] = r
            reached = {}  # row -> the rows that can run after it
            for n, bits in site_bit.items():
                for line, row in sites:
                    if bits >> row & 1:
                        reached[row] = reach[n]
            for _, row in sites:
                for _, other in sites:
                    if (
                        other != row
                        and self.rows[other][4] == self.rows[row][4]
                        and not reached.get(row, 0) >> other & 1
                        and not reached.get(other, 0) >> row & 1
                    ):
                        self.rows[row][3].append(other)
            for _, row in sites:
                self.rows[row].append(reached.get(row, 0))
        self.weigh(set())
        if thunk_sizes:
            self.thunk_bytes = max(thunk_sizes)

    def weigh(self, cold):
        """how much each call counts: 8 for each loop around it, and where it is one of
        ARMS or more of which only one can run (a when's arms), a share of that.  Calls of
        what is cold are no arms: an error's way out takes nothing from the others."""
        self.calls = defaultdict(Counter)
        self.sites = defaultdict(Counter)
        self.loops = defaultdict(Counter)
        self.shared = defaultdict(Counter)  # caller -> callee -> the arms it is one of
        for row in self.rows:
            caller, callee, depth, others = row[0], row[1], row[2], row[3]
            arms = []  # of the others, ones of which no two can run together either
            if callee not in cold:
                for other in others:
                    if self.rows[other][1] in cold:
                        continue
                    reached = self.rows[other][5] if len(self.rows[other]) > 5 else 0
                    if all(
                        not reached >> a & 1
                        and not (self.rows[a][5] if len(self.rows[a]) > 5 else 0) >> other & 1
                        for a in arms
                    ):
                        arms.append(other)
            share = len(arms) + 1 if len(arms) + 1 >= ARMS else 1
            self.calls[caller][callee] += WEIGHT_PER_LOOP**depth / share
            self.sites[caller][callee] += 1
            self.loops[caller][callee] = max(self.loops[caller][callee], depth)
            self.shared[caller][callee] = max(self.shared[caller][callee], share)

    def thunk_target(self, name):
        """what a way in or out leads to (None: the name is no such thing)"""
        if not name.startswith(STUBS):
            return None
        return self.thunks.get(name) or thunk_target("p8ovt_" + name[6:])

    def resolve(self, target, proc, procs):
        """the unit that a jsr or a branch in proc goes to, None for a label of its own"""
        t = self.thunk_target(target)
        if t:
            return t
        if target in procs or target.startswith("p8b_"):
            return unit_of(unprefix(target))
        # a name relative to the scopes around (jsr p8s_run inside block xdev)
        scope = proc.split(".")
        while scope:
            candidate = ".".join(scope) + "." + target
            if candidate in procs:
                return unit_of(unprefix(candidate))
            scope.pop()
        unit = unit_of(unprefix(target))
        return unit if unit in self.known_units else None


# ---- the analysis ----


def frequencies(calls, roots, cold=(), hot=()):
    """how often each subroutine runs, for one run of the program's start: the sum over
    its callers of how often the caller runs times the weight of its calls (8 for each
    loop around one).  A subroutine that nothing is seen to call (the start, a callback,
    an interrupt) runs once.  Subroutines that call each other in a circle are taken
    together: each runs as often as calls come in from outside the circle.  A cold one
    never runs (and so nothing that only it calls); a hot one runs HOT_RUNS at least."""
    nodes = set(calls) | {c for cs in calls.values() for c in cs} | set(roots)
    # the circles, with Tarjan's algorithm (without recursion), callees first
    index, low, on_stack, stack, order = {}, {}, set(), [], []
    counter = 0
    for start in sorted(nodes):
        if start in index:
            continue
        work = [(start, iter(sorted(calls.get(start, ()))))]
        index[start] = low[start] = counter
        counter += 1
        stack.append(start)
        on_stack.add(start)
        while work:
            node, it = work[-1]
            for nxt in it:
                if nxt not in index:
                    index[nxt] = low[nxt] = counter
                    counter += 1
                    stack.append(nxt)
                    on_stack.add(nxt)
                    work.append((nxt, iter(sorted(calls.get(nxt, ())))))
                    break
                if nxt in on_stack:
                    low[node] = min(low[node], index[nxt])
            else:
                work.pop()
                if work:
                    low[work[-1][0]] = min(low[work[-1][0]], low[node])
                if low[node] == index[node]:
                    group = []
                    while True:
                        n = stack.pop()
                        on_stack.discard(n)
                        group.append(n)
                        if n == node:
                            break
                    order.append(group)
    group_of = {n: i for i, g in enumerate(order) for n in g}
    called = Counter()  # group -> how often calls come in from outside it
    freq = {}
    for i in reversed(range(len(order))):  # callers first
        group = order[i]
        runs = called[i]
        if runs == 0 or any(n in roots for n in group):
            runs += 1
        if any(n in hot for n in group):
            runs = max(runs, HOT_RUNS)
        if any(n in cold for n in group):
            runs = 0
        runs = min(runs, MAX_RUNS)
        for n in group:
            freq[n] = runs
        for n in group:
            for callee, w in calls.get(n, {}).items():
                j = group_of[callee]
                if j != i:
                    called[j] = min(called[j] + runs * w, MAX_RUNS)
    return freq, [order[i] for i in reversed(range(len(order)))]


class Layout:
    def __init__(self, prog, sizes, args):
        self.prog, self.sizes = prog, sizes
        units = set(sizes.units)
        self.size = {u: sizes.units.get(u, 0) for u in units}
        self.place = {}
        for u in units:
            p = sizes.place.get(u, MAIN) if sizes.overlay_bytes else prog.place.get(u)
            if p is None:
                p = prog.place.get(u.split(".")[0], MAIN)
            self.place[u] = p
        self.callers = defaultdict(Counter)
        for caller, callees in prog.calls.items():
            for callee, w in callees.items():
                if callee in units:
                    self.callers[callee][caller] += w
        self.limit = args.limit if args.limit is not None else sizes.limit or prog.limit
        self.window = (
            args.window if args.window is not None else sizes.window or prog.window
        )
        self.start = sizes.start or 0
        self.thunk = prog.thunk_bytes or DEFAULT_THUNK

        def each(kind):
            sizes_of = sizes.stubs.get(kind)
            return round(sum(sizes_of) / len(sizes_of)) if sizes_of else None

        # the bytes of a way in from main memory, of one from another overlay where
        # that is another routine, and of a way out (None: the machine has none)
        self.thunk = each("p8ovt") or self.thunk
        self.cross = each("p8ovx")
        self.out = each("p8ovr")
        self.measured = bool(sizes.stubs)
        self.loader = sizes.costs.get(
            "shared"
        )  # the code in main memory that loads them
        self.overlays = max(prog.overlays, len(sizes.overlay_bytes), args.overlays or 0)
        self.correction = (0, {})
        self.pinned = {}
        # what the compiler says cannot go (the map's "stays" lines); a map without them
        # is an older p8c's, and then this is a guess from the names of the blocks
        self.verdicts = sizes.placing is not None
        if self.verdicts:
            for u in units:
                why = sizes.stays.get(u) or sizes.stays.get(u.split(".")[0])
                if why:
                    self.pinned[u] = why
        else:
            for u in units:
                block = u.split(".")[0]
                if block in RUNTIME_BLOCKS or block.startswith(("prog8_", "p8_")):
                    self.pinned[u] = "runtime"
            for u in list(self.pinned):
                for callee in prog.calls.get(u, {}):
                    if callee in units and callee not in self.pinned:
                        self.pinned[callee] = f"called by the runtime ({u})"
        banked = sizes.placing in ("banked", "rom")
        self.across_cost = COST_ACROSS_BANKED if banked else COST_ACROSS
        self.copy_cost = COST_COPY_BANKED if banked else COST_COPY
        self.warnings = []
        self.spare = args.overlay_margin  # bytes that a move leaves free in an overlay
        self.wait_runs = {}
        self.reaches = {}
        self.entered = {}
        if not args.callbacks:
            for u in prog.address_taken & units:
                self.pinned.setdefault(
                    u, "its address is taken (the calls through it are not seen)"
                )
        for u in units:
            if "." not in u:
                self.pinned.setdefault(u, "code of the block itself")
        self.pinned.setdefault("main.start", "the program's start")
        # (a subroutine whose address is taken is called in a way that is not seen)
        names = set(units) | set(prog.calls)

        def named(patterns):
            return {
                u
                for u in names
                for pat in patterns or []
                if fnmatch.fnmatchcase(u, pat) or u.startswith(pat + ".")
            }

        self.cold = named(args.cold)
        self.hot = named(args.hot) - self.cold
        if self.cold:
            # (a call of something cold is no arm of a dispatcher)
            prog.weigh(self.cold)
            self.callers = defaultdict(Counter)
            for caller, callees in prog.calls.items():
                for callee, w in callees.items():
                    if callee in units:
                        self.callers[callee][caller] += w
        self.freq, self.order = frequencies(
            prog.calls,
            {"main.start"} | (set() if args.callbacks else prog.address_taken),
            self.cold,
            self.hot,
        )
        self.waiting = {}
        for pattern in args.keep or []:
            for u in units:
                if u == pattern or u.startswith(pattern + "."):
                    self.pinned[u] = "--keep"
        self.calibrate()

    def calibrate(self):
        """what the map says the layout as it is takes, against the estimate: the
        difference is added to every estimate after"""
        sizes = self.sizes
        if not sizes.overlay_bytes or sizes.free is None or sizes.limit is None:
            return
        main, used, thunks = self.usage()
        real_main = sizes.limit - self.start - sizes.free
        if thunks and "ways_in" in sizes.costs and not self.measured:
            self.thunk = round(sizes.costs["ways_in"] / thunks)
            main, used, thunks = self.usage()
        self.correction = (
            real_main - main,
            {k: n - used.get(k, 0) for k, n in sizes.overlay_bytes.items()},
        )

    def where(self, u):
        return self.place.get(u, MAIN)

    def find_waiting(self):
        """for each unit in main memory, the overlays whose code may be waiting while it runs:
        a call from it into another overlay copies that one in and the waiting one back
        """
        waiting = defaultdict(set)
        todo = []
        for caller, callees in self.prog.calls.items():
            a = self.where(caller)
            if a == MAIN:
                continue
            for callee in callees:
                if (
                    callee in self.size
                    and self.where(callee) == MAIN
                    and a not in waiting[callee]
                ):
                    waiting[callee].add(a)
                    todo.append(callee)
        while todo:
            u = todo.pop()
            for callee in self.prog.calls.get(u, {}):
                if (
                    callee in self.size
                    and self.where(callee) == MAIN
                    and not waiting[u] <= waiting[callee]
                ):
                    waiting[callee] |= waiting[u]
                    todo.append(callee)
        self.waiting = waiting
        # How often each of them runs with each overlay waiting: the runs that come
        # from that overlay's code, and through main memory's from there.
        runs = defaultdict(lambda: defaultdict(float))
        for group in self.order:
            for u in group:
                if u not in self.size or self.where(u) != MAIN or u in self.cold:
                    continue
                mine = runs[u]
                for c, w in self.callers[u].items():
                    a = self.where(c)
                    if a != MAIN:
                        mine[a] += self.freq.get(c, 1) * w
                    elif c in runs:
                        for j, n in runs[c].items():
                            mine[j] += n * w
                most = self.freq.get(u, 1)
                for j in mine:
                    mine[j] = min(mine[j], most)
        self.wait_runs = runs
        self.reaches = self.reach()
        self.entered = {}
        return waiting

    def waiting_runs(self, caller, callee, b):
        """of the runs of a call from main memory into overlay b, those with another
        overlay waiting: they bring b in and the waiting one back"""
        w = self.runs(caller, callee)
        mine = self.wait_runs.get(caller)
        if not mine or not w:
            return 0
        n = sum(x for j, x in mine.items() if j != b) * self.prog.calls[caller][callee]
        return min(w, n)

    def entries(self, u, b):
        """how often u, in main memory, is come to with no overlay waiting and maybe
        not overlay b in the window"""
        key = (u, b)
        if key in self.entered:
            return self.entered[key]
        self.entered[key] = 0  # (a circle of calls)
        callers = [c for c in self.callers[u] if c != u]
        if not callers:
            n = 1
        else:
            n = 0
            for c in callers:
                if self.where(c) != MAIN:
                    continue  # (b itself: it is there; another: counted as waiting)
                if self.reaches.get(c, set()) - {b}:
                    n += self.runs(c, u)
                else:
                    n += min(self.runs(c, u), self.entries(c, b))
        self.entered[key] = n
        return n

    def brings_in(self, caller, callee, b):
        """how often a call from main memory into overlay b may have to bring it in,
        with no overlay waiting: every time where the caller uses another overlay as
        well (the two then take turns), else as often as the caller is come to from
        code that does"""
        w = self.runs(caller, callee)
        plain = w - self.waiting_runs(caller, callee, b)
        if plain <= 0:
            return 0
        if self.reaches.get(caller, set()) - {b}:
            return plain
        return min(plain, self.entries(caller, b))

    def unseen(self):
        """units that nothing is seen to call"""
        called = set()
        for caller, callees in self.prog.calls.items():
            called.update(c for c in callees if c != caller)
        return sorted(
            u
            for u in self.size
            if u not in called and u not in self.pinned and u in self.prog.proc_units
        )

    def called_from_outside(self, u):
        p = self.where(u)
        return p != MAIN and any(self.where(c) != p for c in self.callers[u])

    def ways(self, u):
        """the bytes in main memory of the ways into u, and of the ways out to it"""
        p = self.where(u)
        places = {self.where(c) for c in self.callers[u] if c != u}
        if p == MAIN:
            return 0 if self.out is None else self.out * len(places - {MAIN})
        places.discard(p)
        if self.cross is None:
            return self.thunk if places else 0
        return (self.thunk if MAIN in places else 0) + (
            self.cross if places - {MAIN} else 0
        )

    def ways_bytes(self):
        return sum(self.ways(u) for u in self.size)

    def gain(self, u, k):
        """the bytes that main memory has more with u in overlay k: its own, less what
        the ways in and out around it take more"""
        around = [u] + [c for c in self.prog.calls.get(u, {}) if c in self.size]
        before = sum(self.ways(c) for c in around)
        was = self.place[u]
        self.place[u] = k
        after = sum(self.ways(c) for c in around)
        self.place[u] = was
        return self.size[u] - (after - before)

    def usage(self):
        """bytes in main memory and in each overlay"""
        used = Counter()
        for u, n in self.size.items():
            used[self.where(u)] += n
        used.update(self.sizes.overlay_other)
        # (p8c keeps the interned strings in main memory, also those only an overlay uses)
        used[MAIN] += sum(self.sizes.strings.values())
        thunks = sum(1 for u in self.size if self.called_from_outside(u))
        main = (
            used[MAIN]
            + self.sizes.var_bytes
            + self.sizes.other
            + self.ways_bytes()
            + ((self.loader or 0) if self.overlays else 0)
            + self.correction[0]
        )
        fix = self.correction[1]
        return (
            main,
            {k: used[k] + fix.get(k, 0) for k in range(1, self.overlays + 1)},
            thunks,
        )

    def room(self):
        return None if self.limit is None else self.limit - self.start

    def runs(self, caller, callee):
        """how often a call from caller to callee runs (relative: see frequencies())"""
        if callee in self.cold:
            return 0
        return min(self.freq.get(caller, 1) * self.prog.calls[caller][callee], MAX_RUNS)

    def crossings(self):
        """calls that copy two overlays (across: also from main memory while another one
        waits, a is then the waiting one's number, negative), and calls from main memory
        """
        self.find_waiting()
        across, into = [], []
        for caller, callees in self.prog.calls.items():
            a = self.where(caller)
            for callee in callees:
                if callee not in self.size:
                    continue
                w = self.runs(caller, callee)
                b = self.where(callee)
                if b == MAIN or a == b:
                    continue
                waits = (
                    sorted(self.waiting.get(caller, set()) - {b}) if a == MAIN else []
                )
                rest = (
                    caller,
                    a,
                    callee,
                    b,
                    self.prog.sites[caller][callee],
                    self.prog.loops[caller][callee],
                    waits,
                    w,
                    self.prog.shared[caller][callee],
                )
                if a != MAIN:
                    across.append((w,) + rest)
                else:
                    # (the first number of a row is what it is sorted by: for a call
                    # from main memory, how often it may bring the overlay in)
                    into.append((self.brings_in(caller, callee, b),) + rest)
                    if waits:
                        across.append((self.waiting_runs(caller, callee, b),) + rest)
        across.sort(key=lambda r: (-r[0], r[1], r[3]))
        into.sort(key=lambda r: (-r[0], r[1], r[3]))
        return across, into

    def movable(self, u):
        return (
            u not in self.pinned
            and self.where(u) == MAIN
            and self.size.get(u, 0) > 0
            and u in self.prog.proc_units
            and self.callers[u]
        )

    def cost_of_move(self, u, k):
        """what the calls around u cost more (or less) with u in k: see edge()"""
        before = after = 0
        for caller in self.callers[u]:
            before += self.edge(caller, u, self.where(caller), self.where(u))
            after += self.edge(caller, u, self.where(caller), k)
        for callee in self.prog.calls.get(u, {}):
            if callee in self.size:
                b = self.where(callee)
                before += self.edge(u, callee, self.where(u), b)
                after += self.edge(u, callee, k, b)
        return after - before

    def edge(self, caller, callee, a, b):
        """what a call costs with the caller in a and the callee in b, for all its runs:
        50 for each run that brings two overlays in (from another overlay, or from main
        memory while another waits), 25 for one that may bring one in (from main memory,
        where another overlay is used in between), 1 for the way in alone; 3 and 1.5
        where an overlay is a bank"""
        if b == MAIN or a == b:
            return 0
        w = self.runs(caller, callee)
        if a != MAIN:
            return self.across_cost * w
        if self.where(caller) != MAIN:
            return COST_INTO * w  # (a caller that would move out: not looked at further)
        was = self.place.get(callee)
        self.place[callee] = b
        waits = self.waiting_runs(caller, callee, b)
        if self.reaches.get(caller, set()) - {b}:
            copies = w - waits
        else:
            copies = min(w - waits, self.entries(caller, b))
        self.place[callee] = was
        return COST_INTO * w + self.across_cost * waits + self.copy_cost * copies

    def overlay_bytes(self, k):
        return self.usage()[1].get(k, 0)

    def free_moves(self):
        """what only one overlay calls, and that calls nothing in another: into that overlay"""
        moves = []
        changed = True
        while changed:
            changed = False
            for u in sorted(self.size):
                if not self.movable(u):
                    continue
                places = {self.where(c) for c in self.callers[u] if c != u}
                if len(places) != 1:
                    continue
                k = places.pop()
                if k == MAIN:
                    continue
                if any(
                    self.where(c) not in (MAIN, k)
                    for c in self.prog.calls.get(u, {})
                    if c in self.size
                ):
                    continue
                if (
                    self.window
                    and self.overlay_bytes(k) + self.size[u] > self.window - self.spare
                ):
                    continue
                self.place[u] = k
                moves.append((u, k))
                changed = True
        return moves

    def greedy(self, room, most=None):
        """move what is called least for the bytes it frees until main memory has the
        room (or, with most, that many moves): (unit, overlay, calls across more, bytes
        freed, main memory's bytes then)"""
        moves = []
        while True:
            self.find_waiting()
            main, used, _ = self.usage()
            if room is None or main <= room or (most is not None and len(moves) >= most):
                return moves, room is None or main <= room
            best = None
            for u in self.size:
                if not self.movable(u):
                    continue
                for k in range(1, self.overlays + 1):
                    if (
                        self.window
                        and used.get(k, 0) + self.size[u] > self.window - self.spare
                    ):
                        continue
                    freed = self.gain(u, k)
                    if freed <= 0:
                        continue  # (the ways in and out would take more than it has)
                    cost = max(0, self.cost_of_move(u, k))
                    score = (cost + 0.01) / freed
                    if best is None or score < best[0]:
                        best = (score, cost, u, k, freed)
            if best is None:
                return moves, False
            _, cost, u, k, freed = best
            self.place[u] = k
            moves.append((u, k, cost, freed, self.usage()[0]))

    def relieve(self):
        """an overlay that has more than the window holds: its subroutines into the
        others that have the room, the least cost for the bytes first, until it fits:
        (unit, overlay it was in, overlay, cost)"""
        moves = []
        if not self.window:
            return moves
        most = self.window - self.spare
        while True:
            self.find_waiting()
            _, used, _ = self.usage()
            over = [k for k in range(1, self.overlays + 1) if used.get(k, 0) > self.window]
            if not over:
                return moves
            best = None
            for k in over:
                for u in self.size:
                    n = self.size[u]
                    if self.where(u) != k or n <= 0 or u not in self.prog.proc_units:
                        continue
                    for j in range(1, self.overlays + 1):
                        if j == k or used.get(j, 0) + n > most:
                            continue
                        cost = max(0, self.cost_of_move(u, j))
                        # (an overlay with nothing in it last, among equals)
                        score = ((cost + 0.01) / n, used.get(j, 0) == 0, j)
                        if best is None or score < best[0]:
                            best = (score, cost, u, k, j)
            if best is None:
                return moves
            _, cost, u, k, j = best
            self.place[u] = j
            moves.append((u, k, j, cost))

    def reach(self):
        """for each unit in main memory, the overlays that it calls into, itself or
        through others in main memory"""
        direct = defaultdict(set)
        inner = defaultdict(set)
        for caller, callees in self.prog.calls.items():
            if self.where(caller) != MAIN:
                continue
            for callee in callees:
                if callee not in self.size:
                    continue
                if self.where(callee) == MAIN:
                    inner[callee].add(caller)
                else:
                    direct[caller].add(self.where(callee))
        todo = list(direct)
        while todo:
            u = todo.pop()
            for caller in inner.get(u, ()):
                if not direct[u] <= direct[caller]:
                    direct[caller] |= direct[u]
                    todo.append(caller)
        return direct

    def library_blocks(self):
        """the blocks that a block with %option overlay_data calls with its overlay left
        in the window: the library's, and those with %option overlay_safe (read from the
        sources that the map names, where they are still there)"""
        modules = self.sizes.modules
        roots = {
            path.split("/prog8lib/")[0] + "/" for path in modules.values() if "/prog8lib/" in path
        }
        safe = set()
        for block, path in modules.items():
            if any(path.startswith(root) for root in roots):
                safe.add(block)
                continue
            try:
                with open(path, encoding="utf-8", errors="replace") as f:
                    if re.search(r"^\s*%option\b[^;\n]*\boverlay_safe\b", f.read(), re.M):
                        safe.add(block)
            except OSError:
                pass
        return safe


def strings_hint(layout):
    """the strings in main memory that only one overlay's code names: overlay -> block
    -> [bytes, how many, bytes that are handed on, to what].  They go with the code when
    the block has %option overlay_data; "handed on" are those whose address the code
    gives to something that may not find the overlay there (see string_stays)."""
    found = {}
    reach = layout.reach()
    safe = layout.library_blocks()
    banked = layout.sizes.placing in ("banked", "rom")
    for name, size in layout.sizes.strings.items():
        users = layout.prog.string_users.get(name)
        if not users:
            continue
        places = {layout.where(u) for u in users}
        if len(places) != 1 or MAIN in places:
            continue
        k = places.pop()
        block = "+".join(sorted({u.split(".")[0] for u in users}))
        onward = set()
        for r in layout.prog.string_receivers.get(name, ()):
            if r is None:
                onward.add("a variable or the caller")
            elif r not in layout.size or r.split(".")[0] in safe:
                continue  # (a ROM's routine, the library: called with the overlay there)
            elif layout.where(r) == k:
                continue
            elif layout.where(r) != MAIN:
                onward.add(r)
            elif banked or reach.get(r, set()) - {k}:
                # (main memory's code: on a machine with banks the overlay is switched
                # away for it; where overlays are copied it is still there, until that
                # code calls into another overlay)
                onward.add(r)
        row = found.setdefault(k, {}).setdefault(block, [0, 0, 0, set()])
        row[0] += size
        row[1] += 1
        if onward:
            row[2] += size
            row[3] |= onward
    return found


def overlay_lines(layout):
    """%overlay lines: whole blocks where every subroutine of one is in the overlay"""
    out = []
    for k in range(1, layout.overlays + 1):
        # (only subroutines can be named: the strings and arrays that the map has in an
        # overlay for a block with %option overlay_data go with their block)
        subs = layout.prog.proc_units
        names = sorted(u for u in layout.size if layout.where(u) == k and u in subs)
        blocks = defaultdict(list)
        for u in names:
            blocks[u.split(".")[0]].append(u)
        items = []
        for block, members in sorted(blocks.items()):
            # (a block's name moves its own code and, with %option overlay_data, its tables
            # too, which the estimate did not move: only where the block is there already)
            whole = [u for u in layout.size if u.split(".")[0] == block and u in subs]
            if len(members) == len(whole) and layout.prog.place.get(block) == k:
                items.append(block)
            else:
                items.extend(members)
        if items:
            out.append(f"%overlay {k}, " + ", ".join(items))
    return out


def where_name(p):
    return "main" if p == MAIN else f"overlay {p}"


def runs_text(n, cold=True):
    if n == 0:
        return "cold" if cold else "0"
    if n < 1:
        return "<1"
    n = round(n)
    return f"{n}" if n < 100000 else f"{n // 1000}k" if n < MAX_RUNS else "max"


def report(layout, args):
    prog, sizes = layout.prog, layout.sizes
    room = layout.room()

    def memory(title):
        main, used, thunks = layout.usage()
        print(title)
        line = f"  main memory   {main:6d} bytes"
        if room is not None:
            line += f" of {room}: " + (
                f"{room - main} free" if main <= room else f"TOO BIG by {main - room}"
            )
        ways = f"{thunks} ways into overlays, ~{layout.thunk} bytes each"
        if layout.cross is not None or layout.out is not None:
            # (a machine with banks: up to three kinds, each with its own bytes)
            def places(u):
                return {layout.where(c) for c in layout.callers[u] if c != u}

            inside = [u for u in layout.size if layout.where(u) != MAIN]
            from_main = sum(1 for u in inside if MAIN in places(u))
            ways = f"ways into overlays: {from_main} from main memory, {layout.thunk} bytes each"
            if layout.cross is not None:
                others = sum(1 for u in inside if places(u) - {MAIN, layout.where(u)})
                ways += f", {others} from other overlays, {layout.cross} each"
            if layout.out is not None:
                outs = sum(
                    len(places(u) - {MAIN}) for u in layout.size if layout.where(u) == MAIN
                )
                ways += f"; {outs} ways out, {layout.out} each"
        print(
            line
            + f"  ({ways}"
            + (
                "; the overlay loader not counted: the map does not say)"
                if layout.loader is None
                else f"; the loader {layout.loader})"
            )
        )
        for k, n in used.items():
            line = f"  overlay {k}     {n:6d} bytes"
            if layout.window:
                line += f" of {layout.window}: " + (
                    f"{layout.window - n} free"
                    if n <= layout.window
                    else f"TOO BIG by {n - layout.window}"
                )
            print(line)

    what = " ".join(x for x in (sizes.target, sizes.cpu) if x)
    print(f"{prog.path}" + (f"  ({what})" if what else ""))
    memory(
        "as it is (from the map):"
        if layout.correction != (0, {})
        else "as it is (an estimate):"
    )
    across, into = layout.crossings()

    def rows(title, items, top):
        if not items:
            return
        print(title)
        for w, caller, a, callee, b, sites, depth, waits, runs, arms in items[:top]:
            loop = (
                f", in {'a loop' if depth == 1 else f'{depth} loops'}" if depth else ""
            )
            if arms > 1:
                loop += f", one of {arms} ways"
            if round(runs) != round(w):
                loop += f"; of {runs_text(runs)} runs"
            here = where_name(a)
            if waits:
                here += (
                    f", overlay{'s' if len(waits) > 1 else ''} "
                    + ", ".join(str(j) for j in waits)
                    + f" wait{'' if len(waits) > 1 else 's'}"
                )
            print(
                f"  {runs_text(w, runs == 0):>6}  {caller} ({here}) -> {callee} ({where_name(b)})  {sites} call{'s' if sites > 1 else ''}{loop}"
            )
        if len(items) > top:
            print(f"          ({len(items) - top} more)")

    for line in layout.warnings:
        print("WARNING: " + line)
    print(
        "(how often a call runs, for one run of the start; a loop around it counts 8, here "
        f"or in a caller; {ARMS} calls or more of which one can run share the count)"
    )
    banked = sizes.placing in ("banked", "rom")
    rows(
        "calls from one overlay into another "
        + ("(two changes of bank each" if banked else "(two copies each")
        + "; from main memory: the runs that come by way of the overlay that waits):",
        across,
        args.top,
    )
    if not layout.verdicts:
        print(
            "the map does not say what cannot go into an overlay (an older p8c): "
            "what is suggested here is a guess from the blocks' names, try it"
        )
    into.sort(key=lambda r: (-r[0], r[1], r[3]))
    rows(
        "calls from main memory that may bring an overlay in each time: the caller, or "
        "what calls it, uses another overlay in between "
        + ("(a change of bank" if banked else "(a copy")
        + "; not the runs with an overlay waiting, which are above, nor a call back "
        "into the overlay that waits):",
        [r for r in into if r[0] >= WEIGHT_PER_LOOP],
        args.top,
    )
    if layout.cold or layout.hot:
        print(
            f"--cold: {len(layout.cold)} subroutines never run here, nor what only they call; "
            f"--hot: {len(layout.hot)} run {HOT_RUNS} times at least"
        )
    if prog.indirect or prog.address_sites:
        taken = sorted(u for u in prog.address_taken if u in layout.size)
        print(
            f"not seen: {prog.indirect} calls through an address; "
            f"{len(taken)} subroutines whose address is taken "
            + (
                "can move (--callbacks: each place that takes the address counts as a call)"
                if args.callbacks
                else "stay in main memory (--callbacks lets them move)"
            )
        )
        if prog.indirect_sites:
            print(
                "  the calls through an address are in: "
                + ", ".join(
                    f"{u} ({where_name(layout.where(u))})"
                    + (f" {n} times" if n > 1 else "")
                    for u, n in sorted(prog.indirect_sites.items())
                )
            )
        known = {u: s for u, s in prog.address_sites.items() if u in layout.size}
        if known:
            print("  the subroutines whose address is taken, and where:")
            for u, sites in sorted(known.items()):
                print(
                    f"    {u} ({where_name(layout.where(u))}) in "
                    + ", ".join(f"{s} ({where_name(layout.where(s))})" for s in sorted(sites))
                )
    if args.verbose:
        often = sorted(
            (u for u in layout.size if u in prog.proc_units),
            key=lambda u: (-layout.freq.get(u, 0), u),
        )
        print("how often these run, the most first:")
        for u in often[: args.top]:
            print(
                f"  {runs_text(layout.freq.get(u, 0), u in layout.freq):>6}  {u} ({where_name(layout.where(u))})"
            )
    unseen = layout.unseen()
    if unseen:
        print(
            "no calls seen of these (not used, or called in a way that is not seen): left where they are"
        )
        for u in unseen:
            print(f"  {layout.size[u]:6d}  {u}")
    free = layout.free_moves()
    if free:
        print("only one overlay calls these (no calls cross for them in that overlay):")
        for u, k in free:
            print(f"  {layout.size[u]:6d}  {u} -> overlay {k}")
    def strings():
        hint = strings_hint(layout)
        if hint:
            print(
                "strings in main memory that only one overlay's code names "
                "(%option overlay_data in the block puts them there; handed on: given to "
                "code that may not have that overlay in the window, so copied first):"
            )
        out = {}
        for k, blocks in sorted(hint.items()):
            print(
                f"  {sum(r[0] for r in blocks.values()):6d}  overlay {k}: "
                f"{sum(r[1] for r in blocks.values())} strings"
            )
            for block, (n, count, onward_bytes, onward) in sorted(blocks.items()):
                line = f"          {n:6d}  {block}"
                if onward_bytes:
                    to = sorted(onward)
                    line += (
                        f": {n - onward_bytes} as they are, {onward_bytes} handed on to "
                        + ", ".join(to[:4])
                        + (f" and {len(to) - 4} more" if len(to) > 4 else "")
                    )
                print(line)
            out[str(k)] = {
                "bytes": sum(r[0] for r in blocks.values()),
                "strings": sum(r[1] for r in blocks.values()),
                "blocks": {
                    b: {
                        "bytes": r[0],
                        "strings": r[1],
                        "handed_on_bytes": r[2],
                        "handed_on_to": sorted(r[3]),
                    }
                    for b, r in sorted(blocks.items())
                },
            }
        return out

    def stays():
        """the largest subroutines that cannot move, with the reason: where one is
        large, cutting it in two is where the room is"""
        big = sorted(
            (
                u
                for u in layout.size
                if u in layout.pinned and layout.where(u) == MAIN and u in prog.proc_units
            ),
            key=lambda u: (-layout.size[u], u),
        )[: max(3, args.top // 4)]
        if big:
            print(
                "the largest that stay in main memory (a part of one, as a subroutine "
                "of its own, can move):"
            )
            for u in big:
                print(f"  {layout.size[u]:6d}  {u}: {layout.pinned[u]}")
        return [{"unit": u, "bytes": layout.size[u], "why": layout.pinned[u]} for u in big]

    def moves_rows(moves):
        for u, k, cost, freed, main in moves:
            line = (
                f"  {freed:6d}  {u} -> overlay {k}  (cost {round(cost):+d}, "
                f"runs {runs_text(layout.freq.get(u, 0), u in layout.freq)}"
            )
            if freed != layout.size[u]:
                line += f", {layout.size[u]} bytes of its own"
            if room is not None:
                line += f"; {room - main} free then"
            print(line + ")")

    if not args.suggest:
        if free:
            memory("with those moved:")
        return {"free": free, "strings": strings()}
    extra = {"free": free}
    relieved = layout.relieve()
    if relieved:
        print("out of an overlay that is too big, into others with the room:")
        for u, k, j, cost in relieved:
            print(f"  {layout.size[u]:6d}  {u}: overlay {k} -> overlay {j}  (cost {round(cost):+d})")
    extra["relieved"] = relieved
    goal = None if room is None else room - (args.free if args.free is not None else args.margin)
    main_now = layout.usage()[0]
    if args.free is None and room is not None and main_now <= goal:
        # It fits: what could leave main memory next, for room for something new.  The
        # layout that is suggested stays the one it has.
        kept = dict(layout.place)
        more, _ = layout.greedy(-1, args.top)
        layout.place = kept
        layout.find_waiting()
        if more:
            print(
                "it fits; what could leave main memory next, the least cost for the "
                "bytes first (--free N: the lines for N bytes free; a run of a call costs "
                + ("3 across overlays, 1.5" if banked else "50 across overlays, 25")
                + " from main memory where it may bring the overlay in, else 1):"
            )
            moves_rows(more)
        extra["more"] = more
    moves, fits = layout.greedy(goal)
    if moves:
        print(
            "then, the least cost for the bytes (a run of a call costs "
            + ("3 across overlays, 1.5" if banked else "50 across overlays, 25")
            + " from main memory where it may bring the overlay in, else 1):"
        )
        moves_rows(moves)
    extra["stays"] = stays()
    memory(
        "suggested (an estimate):"
        if fits
        else "the best found, and it does not fit:"
        if args.free is None
        else f"the best found, and it does not leave {args.free} bytes free:"
    )
    across, into = layout.crossings()
    rows("calls from one overlay into another then:", across, args.top)
    print("the overlay lines:")
    for line in overlay_lines(layout):
        print("  " + line)
    extra.update({"moves": moves, "fits": fits, "strings": strings()})
    return extra


def as_json(layout, before, extra):
    """the program as it is, and the moves (with --suggest, what that layout leaves)"""
    after = dict(layout.place)
    layout.place = before
    main, used, thunks = layout.usage()
    across, into = layout.crossings()
    ways_bytes = layout.ways_bytes()
    layout.place = after

    def row(r):
        w, caller, a, callee, b, sites, depth, waits, runs, arms = r
        return {
            "runs": runs,
            "counted": w,
            "one_of": arms,
            "caller": caller,
            "caller_in": a,
            "waiting": waits,
            "callee": callee,
            "callee_in": b,
            "calls": sites,
            "loops": depth,
        }

    def move(m):
        u, k, cost, freed, main = m
        return {
            "unit": u,
            "overlay": k,
            "bytes": layout.size[u],
            "freed": freed,
            "cost": cost,
            "main_then": main,
        }

    return {
        "program": layout.prog.path,
        "target": layout.sizes.target,
        "cpu": layout.sizes.cpu,
        "room": layout.room(),
        "window": layout.window,
        "main": main,
        "overlays": {str(k): n for k, n in used.items()},
        "ways_in": thunks,
        "way_in_bytes": layout.thunk,
        "way_in_from_overlay_bytes": layout.cross,
        "way_out_bytes": layout.out,
        "ways_bytes": ways_bytes,
        "units": {
            u: {
                "bytes": n,
                "in": before.get(u, MAIN),
                "keep": layout.pinned.get(u),
                "runs": layout.freq.get(u, 0),
            }
            for u, n in sorted(layout.size.items())
        },
        "across": [row(r) for r in across],
        "into": [row(r) for r in into],
        "placing": layout.sizes.placing,
        "strings_for_overlay_data": extra.get("strings", {}),
        "calls_through_address": layout.prog.indirect,
        "address_taken": sorted(layout.prog.address_taken),
        "address_taken_in": {
            u: sorted(s) for u, s in sorted(layout.prog.address_sites.items())
        },
        "calls_through_address_in": dict(sorted(layout.prog.indirect_sites.items())),
        "warnings": layout.warnings,
        "cold": sorted(layout.cold),
        "hot": sorted(layout.hot),
        "stays": extra.get("stays", []),
        "free_moves": [
            {"unit": u, "overlay": k, "bytes": layout.size[u]}
            for u, k in extra.get("free", [])
        ],
        "moves": [move(m) for m in extra.get("moves", [])],
        "relieved": [
            {"unit": u, "from": k, "overlay": j, "bytes": layout.size[u], "cost": cost}
            for u, k, j, cost in extra.get("relieved", [])
        ],
        "more": [move(m) for m in extra.get("more", [])],
        "suggested": (
            {
                "main": layout.usage()[0],
                "fits": extra.get("fits"),
                "overlays": layout.usage()[1],
                "overlay_lines": overlay_lines(layout),
            }
            if "moves" in extra
            else None
        ),
    }


def overlays(args):
    asm = args.asm
    mapfile = args.map or os.path.splitext(asm)[0] + ".p8map"
    if not os.path.exists(mapfile):
        sys.exit(f"{mapfile}: no map; build the program with -map (--map FILE)")
    sizes = Sizes(mapfile)
    if args.callbacks and sizes.placing is None:
        sys.exit(
            f"{mapfile}: --callbacks needs the map of p8c 0.12.2 or later: it says which "
            "subroutines are interrupt handlers or named by assembly, and those must stay"
        )
    prog = Program(asm, set(sizes.units), args.callbacks)
    layout = Layout(prog, sizes, args)
    # is the map the one of this assembly?
    if os.path.getmtime(mapfile) + 2 < os.path.getmtime(asm):
        layout.warnings.append(
            f"{mapfile} is older than the assembly: it is another build's, and what "
            "follows is wrong where the two differ (build again with -map)"
        )
    if sizes.overlay_bytes:
        elsewhere = sorted(
            u
            for u in prog.proc_units
            if u in sizes.units and prog.place.get(u, MAIN) != sizes.place.get(u, MAIN)
        )
        missing = sorted(u for u in prog.proc_units if u not in sizes.units and "." in u)
        if elsewhere:
            layout.warnings.append(
                f"the map has {len(elsewhere)} subroutines in another place than the "
                f"assembly ({', '.join(elsewhere[:3])}{', ...' if len(elsewhere) > 3 else ''}): "
                "it is not the map of this build"
            )
    before = dict(layout.place)
    if args.free is not None:
        args.suggest = True
    if args.json:
        out = sys.stdout
        sys.stdout = open(os.devnull, "w")
        extra = report(layout, args)
        sys.stdout = out
        json.dump(as_json(layout, before, extra), sys.stdout, indent=1)
        print()
    else:
        report(layout, args)


def number(text):
    return int(text.replace("$", "0x"), 0)


def main():
    ap = argparse.ArgumentParser(
        description=__doc__,
        formatter_class=argparse.RawDescriptionHelpFormatter,
        fromfile_prefix_chars="@",
    )
    sub = ap.add_subparsers(dest="analysis", required=True)
    ov = sub.add_parser(
        "overlays",
        help="the calls across overlays, and a layout that fits",
        description=__doc__,
        formatter_class=argparse.RawDescriptionHelpFormatter,
        fromfile_prefix_chars="@",
    )
    ov.add_argument(
        "asm", help="the program's assembly (name.asm), from a build with its overlays"
    )
    ov.add_argument(
        "--map",
        help="the map of the same build (default: name.p8map beside the assembly)",
    )
    ov.add_argument(
        "--suggest",
        action="store_true",
        help="also a layout that fits, as %%overlay lines",
    )
    ov.add_argument(
        "--free",
        type=int,
        metavar="N",
        help="a layout that leaves N bytes of main memory free (with --suggest's lines), "
        "also for a program that fits already; --margin does not count then",
    )
    ov.add_argument(
        "--cold",
        action="append",
        metavar="NAME",
        help="a block, a block.sub or a pattern (uilib.ask_*) that runs seldom: an error, "
        "a dialog.  It counts as never run, with what only it calls (can be repeated)",
    )
    ov.add_argument(
        "--hot",
        action="append",
        metavar="NAME",
        help="one that runs all the time whatever the calls look like: the key loop, a "
        "redraw (can be repeated)",
    )
    ov.add_argument(
        "--overlays",
        type=int,
        help="how many overlays the suggestion may use (default: as many as now)",
    )
    ov.add_argument(
        "--keep",
        action="append",
        metavar="NAME",
        help="a block or block.sub that stays in main memory (can be repeated)",
    )
    ov.add_argument(
        "--callbacks",
        action="store_true",
        help="subroutines whose address is taken may move too (interrupt handlers and "
        "what assembly names stay: the map says which)",
    )
    ov.add_argument(
        "--limit",
        type=number,
        help="where main memory ends ($a000), when the assembly does not say",
    )
    ov.add_argument(
        "--window",
        type=number,
        help="the bytes of an overlay's window, when the assembly does not say",
    )
    ov.add_argument(
        "--margin",
        type=int,
        default=256,
        help="bytes of main memory that a suggestion leaves free, for what the estimate "
        "does not see (default 256)",
    )
    ov.add_argument(
        "--overlay-margin",
        type=int,
        default=32,
        metavar="N",
        help="bytes that a move leaves free in an overlay (default 32): the sizes of a "
        "layout that is made up are an estimate",
    )
    ov.add_argument(
        "--top", type=int, default=20, help="rows of each list (default 20)"
    )
    ov.add_argument("--json", action="store_true", help="everything as JSON")
    ov.add_argument(
        "-v",
        "--verbose",
        action="store_true",
        help="also the subroutines whose address is taken, and how often the most used run",
    )
    args = ap.parse_args()
    if args.analysis == "overlays":
        overlays(args)


if __name__ == "__main__":
    main()
