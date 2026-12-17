#!/usr/bin/env python3
"""make analyzecheck: p8analyze (tools/p8analyze.py) on tests/analyze/shop.p8, built for
a machine that copies its overlays (the C64) and one that has them in banks (the X16).
Checked is what the tool has to find, not its numbers: those change with the code.

Usage: tests/analyzecheck.py p8c      (needs 64tass)
"""
import json
import os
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

print("p8analyze: as expected" if wrong == 0 else f"p8analyze: {wrong} wrong")
sys.exit(1 if wrong else 0)
