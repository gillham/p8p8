#!/usr/bin/env python3
"""Analyses of a Prog8 program built by p8c, to find what could be smaller or faster.

Experimental: the reports and their options may still change.

    p8analyze overlays PROG.asm              # the calls that cross overlays (PROG.p8map beside it)
    p8analyze overlays PROG.asm --suggest    # and a layout that fits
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
      * the calls from main memory into an overlay that run in a loop
      * the subroutines in main memory that only one overlay calls: they can
        go into that overlay and cost nothing in calls
      * with --suggest, %overlay lines for a layout that fits, moving first
        what costs nothing and then what runs least for its bytes; each move
        shows the calls it makes cross and how often the subroutine runs

    How often a call runs is estimated, for one run of the program's start: a
    loop (the branches back to one label in a subroutine) counts 8 times for
    each call inside it, and a subroutine runs as often as all the calls to it
    together, so a call inside a loop of a subroutine that a loop calls counts
    64.  Subroutines that call each other in a circle count as one.  -v lists
    the subroutines that run the most.  Calls through an address (callbacks,
    vectors) are not seen: a subroutine whose address the program takes stays
    in main memory, and counts as run once.  --callbacks lets those move too.
    That is safe (the address of a subroutine in an overlay is its way in's,
    and the map says which ones are interrupt handlers or named by assembly:
    those stay); what is not known is how often they are called, so each
    place that takes the address counts as one call from there.

    What cannot go into an overlay is the compiler's to say, and the map has
    it (p8c -map since 0.12.2: "stays" and "apart" lines, with the reason): the
    blocks its own code calls, a subroutine that assembly elsewhere names, an
    interrupt handler, assembly that keeps variables in its own code where an
    overlay is copied in afresh.  With an older map the tool guesses, and what
    it suggests has to be tried.

    Strings: p8c keeps a string in main memory unless the block that uses it
    has %option overlay_data.  The report says how many bytes of strings only
    one overlay's code names, and in which blocks the option would move them.

    What a subroutine does with memory is not seen either: one that works on
    data in the overlays' window, or memory that the program wants free below
    it (a text buffer from sys.progend() up), needs --keep or --margin.

    A map without overlays (an older p8c, or -nooverlays) still gives the
    sizes; the places are then read from the assembly, and the loader is not
    counted.
"""

import argparse
import json
import os
import re
import sys
from collections import Counter, defaultdict

MAIN = 0  # the place of what is not in an overlay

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
                    if block == "p8_overlay" or name.startswith(
                        ("p8ovt_", "p8_overlay")
                    ):
                        # (the ways in and the loader: ways_in and shared count them)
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
                current = m.group(1) if m.group(1).startswith("p8ovt_") else None
                continue
            if current is None:
                continue
            if PEND.match(raw):
                current = None
                continue
            m = re.match(r"\s+(?:\.word|jsr|jmp)\s+([A-Za-z_][\w.]*)", raw)
            if m and m.group(1) in procs and not m.group(1).startswith(("p8_overlay", "p8ov")):
                self.thunks.setdefault(current, unit_of(unprefix(m.group(1))))
        place = MAIN
        stack = []  # (proc name, unit)
        labels = {}  # (proc, label) -> line
        minus = {}  # proc -> line of the last '-'
        backward = defaultdict(list)  # proc -> [(from line, to line)]
        calls = []  # (line, proc, caller, callee)
        in_thunks = False
        thunk_sizes = []
        thunk = None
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
                elif label != "+":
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
            if in_thunks or proc.startswith("p8ovt_"):
                continue
            if op in ("jsr", "jmp") and operand.startswith("("):
                self.indirect += 1
            elif (op == "jsr" or op in BRANCHES) and operand:
                # (a jmp or a branch to another subroutine is a call too: a tail call)
                callee = self.resolve(operand.split()[0], proc, procs)
                if callee is not None and callee != unit:
                    calls.append((i, proc, unit, callee))
            if op in BRANCHES and operand:
                target = operand.split()[0]
                if target == "-" and proc in minus:
                    backward[proc].append((minus[proc], i))
                elif (proc, target) in labels:
                    backward[proc].append((labels[(proc, target)], i))
            for m in STRING.finditer(operand):
                self.string_users[m.group(1)].add(unit)
            for a, b in ADDRESS_OF.findall(operand):
                name = a or b
                if self.thunk_target(name):
                    # (the address of a subroutine in an overlay is its way in's: calls
                    # through it are seen as calls from here, once)
                    calls.append((i, proc, unit, self.thunk_target(name)))
                elif name in procs and not name.startswith(("p8ov", "prog8_interned")):
                    taken = unit_of(unprefix(name))
                    self.address_taken.add(taken)
                    if self.callbacks and taken != unit:
                        calls.append((i, proc, unit, taken))
        # one loop for each label that branches go back to (a when's cases that each
        # jump back to the top of a repeat are one loop): from it to the last of them
        loops = defaultdict(dict)
        for proc, ranges in backward.items():
            for a, b in ranges:
                loops[proc][a] = max(b, loops[proc].get(a, b))
        for line, proc, caller, callee in calls:
            depth = min(
                MAX_LOOPS, sum(1 for a, b in loops[proc].items() if a <= line <= b)
            )
            self.calls[caller][callee] += WEIGHT_PER_LOOP**depth
            self.sites[caller][callee] += 1
            self.loops[caller][callee] = max(self.loops[caller][callee], depth)
        if thunk_sizes:
            self.thunk_bytes = max(thunk_sizes)

    def thunk_target(self, name):
        if not name.startswith("p8ovt_"):
            return None
        return self.thunks.get(name) or thunk_target(name)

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


def frequencies(calls, roots):
    """how often each subroutine runs, for one run of the program's start: the sum over
    its callers of how often the caller runs times the weight of its calls (8 for each
    loop around one).  A subroutine that nothing is seen to call (the start, a callback,
    an interrupt) runs once.  Subroutines that call each other in a circle are taken
    together: each runs as often as calls come in from outside the circle."""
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
        runs = min(runs, MAX_RUNS)
        for n in group:
            freq[n] = runs
        for n in group:
            for callee, w in calls.get(n, {}).items():
                j = group_of[callee]
                if j != i:
                    called[j] = min(called[j] + runs * w, MAX_RUNS)
    return freq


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
        self.across_cost = (
            COST_ACROSS_BANKED if sizes.placing in ("banked", "rom") else COST_ACROSS
        )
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
        self.freq = frequencies(
            prog.calls,
            {"main.start"} | (set() if args.callbacks else prog.address_taken),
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
        if thunks and "ways_in" in sizes.costs:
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
        return waiting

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
            + thunks * self.thunk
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
                row = (
                    w,
                    caller,
                    a,
                    callee,
                    b,
                    self.prog.sites[caller][callee],
                    self.prog.loops[caller][callee],
                )
                if a != MAIN:
                    across.append(row)
                else:
                    into.append(row)
                    for j in sorted(self.waiting.get(caller, ())):
                        if j != b:
                            across.append((w, caller, -j, callee, b) + row[5:])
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
        """how often calls would cross an overlay's border, more (or less) with u in k"""
        before = after = 0
        for caller in self.callers[u]:
            w = self.runs(caller, u)
            before += self.edge(caller, self.where(caller), self.where(u)) * w
            after += self.edge(caller, self.where(caller), k) * w
        for callee in self.prog.calls.get(u, {}):
            if callee in self.size:
                w = self.runs(u, callee)
                b = self.where(callee)
                before += self.edge(u, self.where(u), b) * w
                after += self.edge(u, k, b) * w
        return after - before

    def edge(self, caller, a, b):
        if b == MAIN or a == b:
            return 0
        if a == MAIN:
            # (another overlay may be waiting for the caller: then it comes back after)
            if self.waiting.get(caller, set()) - {b}:
                return self.across_cost
            return COST_INTO
        return self.across_cost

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
                if self.window and self.overlay_bytes(k) + self.size[u] > self.window:
                    continue
                self.place[u] = k
                moves.append((u, k))
                changed = True
        return moves

    def greedy(self, room):
        """move what is called least for its bytes until main memory fits"""
        moves = []
        while True:
            self.find_waiting()
            main, used, _ = self.usage()
            if room is None or main <= room:
                return moves, True
            best = None
            for u in self.size:
                if not self.movable(u):
                    continue
                for k in range(1, self.overlays + 1):
                    if self.window and used.get(k, 0) + self.size[u] > self.window:
                        continue
                    cost = max(0, self.cost_of_move(u, k))
                    score = (cost + 0.01) / self.size[u]
                    if best is None or score < best[0]:
                        best = (score, cost, u, k)
            if best is None:
                return moves, False
            _, cost, u, k = best
            self.place[u] = k
            moves.append((u, k, cost))


def strings_hint(layout):
    """the strings in main memory that only one overlay's code names: overlay -> (bytes,
    how many, the blocks of that code).  They go with the code when those blocks have
    %option overlay_data."""
    found = {}
    for name, size in layout.sizes.strings.items():
        users = layout.prog.string_users.get(name)
        if not users:
            continue
        places = {layout.where(u) for u in users}
        if len(places) != 1 or MAIN in places:
            continue
        k = places.pop()
        n, count, blocks = found.get(k, (0, 0, set()))
        found[k] = (n + size, count + 1, blocks | {u.split(".")[0] for u in users})
    return found


def overlay_lines(layout):
    """%overlay lines: whole blocks where every subroutine of one is in the overlay"""
    out = []
    for k in range(1, layout.overlays + 1):
        names = sorted(u for u in layout.size if layout.where(u) == k)
        blocks = defaultdict(list)
        for u in names:
            blocks[u.split(".")[0]].append(u)
        items = []
        for block, members in sorted(blocks.items()):
            # (a block's name moves its own code and, with %option overlay_data, its tables
            # too, which the estimate did not move: only where the block is there already)
            whole = [u for u in layout.size if u.split(".")[0] == block]
            if len(members) == len(whole) and layout.prog.place.get(block) == k:
                items.append(block)
            else:
                items.extend(members)
        if items:
            out.append(f"%overlay {k}, " + ", ".join(items))
    return out


def where_name(p):
    return "main" if p == MAIN else f"overlay {p}"


def runs_text(n):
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
        print(
            line
            + f"  ({thunks} ways into overlays, ~{layout.thunk} bytes each"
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
        for w, caller, a, callee, b, sites, depth in items[:top]:
            loop = (
                f", in {'a loop' if depth == 1 else f'{depth} loops'}" if depth else ""
            )
            here = where_name(a) if a >= 0 else f"main, overlay {-a} waits"
            print(
                f"  {runs_text(w):>6}  {caller} ({here}) -> {callee} ({where_name(b)})  {sites} call{'s' if sites > 1 else ''}{loop}"
            )
        if len(items) > top:
            print(f"          ({len(items) - top} more)")

    print(
        "(how often a call runs, for one run of the start; a loop around it counts 8, here or in a caller)"
    )
    banked = sizes.placing in ("banked", "rom")
    rows(
        "calls from one overlay into another "
        + ("(two changes of bank each):" if banked else "(two copies each):"),
        across,
        args.top,
    )
    if not layout.verdicts:
        print(
            "the map does not say what cannot go into an overlay (an older p8c): "
            "what is suggested here is a guess from the blocks' names, try it"
        )
    rows(
        "calls from main memory into an overlay that run in a loop (here or in a caller):",
        [r for r in into if r[0] >= WEIGHT_PER_LOOP],
        args.top,
    )
    if prog.indirect or prog.address_taken:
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
        if args.verbose:
            for u in taken:
                print(f"    {u}")
    if args.verbose:
        often = sorted(
            (u for u in layout.size if u in prog.proc_units),
            key=lambda u: (-layout.freq.get(u, 0), u),
        )
        print("how often these run, the most first:")
        for u in often[: args.top]:
            print(
                f"  {runs_text(layout.freq.get(u, 0)):>6}  {u} ({where_name(layout.where(u))})"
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
                "(%option overlay_data in the blocks puts them there):"
            )
            for k, (n, count, blocks) in sorted(hint.items()):
                print(
                    f"  {n:6d}  overlay {k}: {count} strings, named in {', '.join(sorted(blocks))}"
                )
        return {str(k): {"bytes": n, "strings": c, "blocks": sorted(b)} for k, (n, c, b) in hint.items()}

    if not args.suggest:
        if free:
            memory("with those moved:")
        return {"free": free, "strings": strings()}
    moves, fits = layout.greedy(None if room is None else room - args.margin)
    if moves:
        print("then, the fewest calls for the bytes:")
        for u, k, cost in moves:
            print(
                f"  {layout.size[u]:6d}  {u} -> overlay {k}  (calls across {cost:+d}, runs {runs_text(layout.freq.get(u, 0))})"
            )
    memory(
        "suggested (an estimate):" if fits else "the best found, and it does not fit:"
    )
    across, into = layout.crossings()
    rows("calls from one overlay into another then:", across, args.top)
    print("the overlay lines:")
    for line in overlay_lines(layout):
        print("  " + line)
    return {"free": free, "moves": moves, "fits": fits, "strings": strings()}


def as_json(layout, before, extra):
    """the program as it is, and the moves (with --suggest, what that layout leaves)"""
    after = dict(layout.place)
    layout.place = before
    main, used, thunks = layout.usage()
    across, into = layout.crossings()
    layout.place = after

    def row(r):
        w, caller, a, callee, b, sites, depth = r
        return {
            "runs": w,
            "caller": caller,
            "caller_in": a,
            "callee": callee,
            "callee_in": b,
            "calls": sites,
            "loops": depth,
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
        "free_moves": [
            {"unit": u, "overlay": k, "bytes": layout.size[u]}
            for u, k in extra.get("free", [])
        ],
        "moves": [
            {"unit": u, "overlay": k, "bytes": layout.size[u], "calls_across": c}
            for u, k, c in extra.get("moves", [])
        ],
        "suggested": (
            {
                "main": layout.usage()[0],
                "fits": extra.get("fits"),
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
    before = dict(layout.place)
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
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    sub = ap.add_subparsers(dest="analysis", required=True)
    ov = sub.add_parser(
        "overlays",
        help="the calls across overlays, and a layout that fits",
        description=__doc__,
        formatter_class=argparse.RawDescriptionHelpFormatter,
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
