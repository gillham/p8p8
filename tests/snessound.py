#!/usr/bin/env python3
"""Says what is heard in a recording of MAME's (-wavwrite), in the order in which it
comes: "silence", "tone N Hz" (to the nearest 10) or "noise", a line for each that lasts
three tenths of a second or more.

    python3 tests/snessound.py [--center] out.wav

--center takes a recording's constant level away first (a chip that plays around a
level that is not zero: the F256's sound generators in MAME).

A tone's frequency is counted from where the wave crosses zero upwards; where those
crossings come at uneven distances it is noise.
"""
import sys
import wave


def main():
    center = "--center" in sys.argv[1:]
    w = wave.open([a for a in sys.argv[1:] if a != "--center"][0])
    rate, channels, width = w.getframerate(), w.getnchannels(), w.getsampwidth()
    raw = w.readframes(w.getnframes())
    step = channels * width
    samples = [int.from_bytes(raw[at:at + width], "little", signed=True) for at in range(0, len(raw), step)]
    part = rate // 10
    heard = []
    for at in range(0, len(samples) - part + 1, part):
        seg = samples[at:at + part]
        if center:
            level = sum(seg) // len(seg)
            seg = [s - level for s in seg]
        loud = max(abs(s) for s in seg)
        if loud < 200:
            what = "silence"
        else:
            ups = [n for n in range(1, len(seg)) if seg[n - 1] < 0 <= seg[n]]
            gaps = [b - a for a, b in zip(ups, ups[1:])]
            if len(gaps) < 4:
                what = "silence"
            else:
                mean = sum(gaps) / len(gaps)
                spread = (sum((g - mean) ** 2 for g in gaps) / len(gaps)) ** 0.5
                if spread > mean / 8:
                    what = "noise"
                else:
                    what = "tone %d Hz" % (round(rate / mean / 10) * 10)
        heard.append(what)
    # (a tenth in which one thing ends and the next begins is neither: only what lasts counts)
    at = 0
    last = None
    while at < len(heard):
        end = at
        while end < len(heard) and heard[end] == heard[at]:
            end += 1
        if end - at >= 3 and heard[at] != last:
            last = heard[at]
            print(last)
        at = end


main()
