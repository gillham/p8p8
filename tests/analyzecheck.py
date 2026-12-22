#!/usr/bin/env python3
"""make analyzecheck: p8analyze (tools/p8analyze.py) on tests/analyze/shop.p8, built for
a machine that copies its overlays (the C64) and one that has them in banks (the X16).
Checked is what the tool has to find, not its numbers: those change with the code.

Usage: tests/analyzecheck.py p8c      (needs 64tass)
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile

here = os.path.dirname(os.path.abspath(__file__))
tool = os.path.join(here, "..", "tools", "p8analyze.py")
source = os.path.join(here, "analyze", "shop.p8")
p8c = sys.argv[1]
wrong = 0


def check(what, good):
    global wrong
    if not good:
        wrong += 1
        print(f"WRONG: {what}")


def analyze(asm, *options):
    out = subprocess.run(
        [sys.executable, tool, "overlays", asm, "--json", *options],
        capture_output=True,
        text=True,
    )
    if out.returncode != 0:
        print(out.stderr)
        sys.exit(1)
    return json.loads(out.stdout)


def has(rows, caller, callee):
    return [r for r in rows if r["caller"] == caller and r["callee"] == callee]


with tempfile.TemporaryDirectory() as work:
    for target in ("c64", "cx16"):
        out = os.path.join(work, target)
        os.mkdir(out)
        built = subprocess.run(
            [p8c, "-target", target, "-map", "-out", out, source],
            capture_output=True,
            text=True,
        )
        if built.returncode != 0:
            print(built.stdout + built.stderr)
            sys.exit(1)
        asm = os.path.join(out, "shop.asm")
        d = analyze(asm)
        t = f"{target}: "
        # the calls that cross
        check(t + "stock.list -> ledger.line crosses", has(d["across"], "stock.list", "ledger.line"))
        row = has(d["across"], "main.price", "ledger.lookup")
        check(
            t + "main.price -> ledger.lookup with overlay 1 waiting, two subroutines down",
            row and row[0]["caller_in"] == 0 and row[0]["waiting"] == [1],
        )
        check(t + "... and in the calls from main memory too", has(d["into"], "main.price", "ledger.lookup"))
        check(t + "main.start -> stock.list has nothing waiting", has(d["into"], "main.start", "stock.list")[0]["waiting"] == [])
        # a dispatcher's calls share its runs; an error's way out is no arm
        row = has(d["into"], "main.menu", "stock.list")[0]
        check(t + "main.menu is a dispatcher of five", row["one_of"] == 5 and row["runs"] < 8)
        check(t + "... that uses both overlays: each call may bring one in", row["counted"] == row["runs"] > 0)
        cold = analyze(asm, "--cold", "ledger.fail")
        check(t + "... of four with the error's call cold", has(cold["into"], "main.menu", "stock.list")[0]["one_of"] == 4)
        # a call from main memory back into the overlay that waits brings nothing in
        row = has(d["into"], "main.again", "stock.tally")[0]
        check(t + "main.again -> stock.tally: overlay 1 is there", row["counted"] == 0 and row["waiting"] == [])
        check(t + "... and it is no call across", not has(d["across"], "main.again", "stock.tally"))
        # with an overlay waiting, only the runs that come by way of it count
        row = has(d["across"], "main.price", "ledger.lookup")[0]
        check(t + "main.price -> ledger.lookup: all its runs come by way of overlay 1", row["counted"] == row["runs"] > 0)
        # room left in the overlays
        check(t + "--overlay-margin: nothing moves into an overlay that would be too full",
              not analyze(asm, "--overlay-margin", str(d["window"]))["free_moves"])
        check(t + "no warning for a map of this build", d["warnings"] == [])
        old = os.path.join(out, "old")
        os.mkdir(old)
        shutil.copy(asm, old)
        shutil.copy(os.path.join(out, "shop.p8map"), old)
        os.utime(os.path.join(old, "shop.p8map"), (1, 1))
        check(t + "a map older than the assembly: a warning", analyze(os.path.join(old, "shop.asm"))["warnings"])
        # the ways in and out are what the map has
        with open(os.path.join(out, "shop.p8map")) as f:
            stubs = [line.split() for line in f if " p8ov" in line and line.startswith("code")]
        in_map = sum(int(s[2]) for s in stubs if s[4].startswith(("p8ovt_", "p8ovx_", "p8ovr_")))
        check(t + f"the ways in and out: {d['ways_bytes']} bytes, the map has {in_map}", d["ways_bytes"] == in_map)
        check(t + "a way out only where overlays are banks", (d["way_out_bytes"] is not None) == (target == "cx16"))
        # what could move
        check(t + "main.report and main.total go into overlay 1 for nothing",
              {(m["unit"], m["overlay"]) for m in d["free_moves"]} >= {("main.report", 1), ("main.total", 1)})
        check(t + "main.start stays", d["units"]["main.start"]["keep"] is not None)
        check(t + "main.tick's address is taken in main.start", d["address_taken_in"].get("main.tick") == ["main.start"])
        check(t + "the call through an address is in main.start", "main.start" in d["calls_through_address_in"])
        # strings
        s = d["strings_for_overlay_data"]["1"]["blocks"]["stock"]
        check(t + "one of stock's two strings is handed on to main.note",
              s["strings"] == 2 and 0 < s["handed_on_bytes"] < s["bytes"] and s["handed_on_to"] == ["main.note"])
        check(t + "ledger's string is used where it is",
              d["strings_for_overlay_data"]["2"]["blocks"]["ledger"]["handed_on_bytes"] == 0)
        # a program that fits: what could go next, and a goal
        d = analyze(asm, "--suggest")
        check(t + "it fits, and says what could leave next", d["suggested"]["fits"] and d["more"] and not d["moves"])
        check(t + "each of those frees bytes", all(m["freed"] > 0 for m in d["more"]))
        check(t + "the largest that stay", any(r["unit"] == "main.start" for r in d["stays"]))
        want = d["room"] - d["suggested"]["main"] + 20
        d = analyze(asm, "--free", str(want))
        check(t + f"--free {want}: moves until that much is free",
              d["moves"] and d["suggested"]["fits"] and d["room"] - d["suggested"]["main"] >= want)
        d = analyze(asm, "--free", "60000")
        check(t + "--free with more than there is: says that it does not get there", not d["suggested"]["fits"])
        # an overlay that is too big as it is built: some of it into the others
        tight = d["overlays"]["1"] - 1
        d = analyze(asm, "--suggest", "--window", str(tight), "--overlays", "3")
        check(t + "an overlay that is too big: subroutines of it go to the others",
              d["relieved"] and all(m["from"] == 1 and m["overlay"] != 1 for m in d["relieved"]))
        check(t + "... and then every overlay fits",
              all(n <= tight for n in d["suggested"]["overlays"].values()))
        # cold and hot
        d = analyze(asm, "--cold", "ledger.fail", "--hot", "main.tick")
        check(t + "--cold and --hot", d["units"]["ledger.fail"]["runs"] == 0 and d["units"]["main.tick"]["runs"] >= 4096)
        d = analyze(asm, "--cold", "stock.li*")
        check(t + "--cold with a pattern: the call from it never runs", has(d["across"], "stock.list", "ledger.line")[0]["runs"] == 0)
        # the report as text, with everything on
        text = subprocess.run(
            [sys.executable, tool, "overlays", asm, "--suggest", "-v", "--callbacks", "--cold", "ledger"],
            capture_output=True, text=True,
        )
        check(t + "the report as text", text.returncode == 0 and "the overlay lines:" in text.stdout)

    # what the compiler says must stay: a routine whose assembly installs a handler that
    # is in its own code (the library's keyboard device)
    hook = os.path.join(work, "hook.p8")
    with open(hook, "w") as f:
        f.write('%import keyboard\nmain {\n    sub start() {\n        keyboard.on()\n    }\n}\n')
    for target in ("c64", "cx16"):
        out = os.path.join(work, "hook_" + target)
        os.mkdir(out)
        built = subprocess.run([p8c, "-target", target, "-map", "-out", out, hook], capture_output=True, text=True)
        with open(os.path.join(out, "hook.p8map")) as f:
            stays = [line for line in f if line.startswith("stays kdev hook ")]
        check(f"{target}: the map says that kdev.hook stays (it installs a handler of its own code)",
              built.returncode == 0 and stays and "address of its own code" in stays[0])

    # a block with %option overlay_data: its strings and arrays are in the overlay, and
    # the suggested lines name subroutines and blocks only
    data = os.path.join(work, "data.p8")
    with open(data, "w") as f:
        f.write(
            "%import textio\n%overlay 1, words.show\n"
            "main {\n    sub start() {\n        words.show(2)\n        words.other()\n    }\n}\n"
            "words {\n    %option overlay_data\n    ubyte[] sizes = [3, 5, 7, 9]\n"
            "    sub show(ubyte n) {\n        txt.print(\"a text of the overlay\")\n        txt.print_ub(sizes[n])\n    }\n"
            "    sub other() {\n        txt.print(\"another text\")\n    }\n}\n"
        )
    for target in ("c64", "cx16"):
        out = os.path.join(work, "data_" + target)
        os.mkdir(out)
        built = subprocess.run([p8c, "-target", target, "-map", "-out", out, data], capture_output=True, text=True)
        if built.returncode != 0:
            print(built.stdout + built.stderr)
            sys.exit(1)
        d = analyze(os.path.join(out, "data.asm"), "--free", "60000")
        named = [n.strip() for line in d["suggested"]["overlay_lines"] for n in line.split(",")[1:]]
        check(f"{target}: the lines name subroutines and blocks, no strings or arrays ({' '.join(named)})",
              "words.show" in named and not [n for n in named if "string_" in n or n.endswith(".sizes")])

print("p8analyze: as expected" if wrong == 0 else f"p8analyze: {wrong} wrong")
sys.exit(1 if wrong else 0)
