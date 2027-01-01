#!/usr/bin/env python3
"""Makes the tests of Slate's runtime library in ROM: tests/slate/rt_<group>.p8 and the
output each must give, rt_<group>.out.

    tools/slatertgen.py tests/slate

A test is a Prog8 program that calls entries through rt.entry and prints what came
back.  What must come back is worked out here, from the description of the entries
(Slate's docs/RUNTIME.md and include/runtime.inc), not taken from the ROM.

A case is (entry, A, X, Y, r0-r7, what to print).  An argument is a number, or
"=text": the address of that text in a buffer of the program's (a fresh copy for each
case; up to 4 of them, 96 bytes each).  "@n" is the address of buffer n as it is.
What to print, one letter each:
    a A unsigned     s A signed      y Y unsigned     t Y signed     x X unsigned
    c carry          L A,Y as 8 hex digits            R r0,r1 the same
    Q r0-r3 as 16 hex digits         u r0 unsigned    0-3: that buffer as text
    d A as an index into buffer 0 (an address the library returned)
"""
import pathlib, sys

M16, M32, M64 = 0xFFFF, 0xFFFFFFFF, 0xFFFFFFFFFFFFFFFF

def s16(v): return v - 0x10000 if v & 0x8000 else v
def s32(v): return v - (1 << 32) if v & 0x80000000 else v
def trunc_div(a, b):
    q = abs(a) // abs(b)
    if (a < 0) != (b < 0): q = -q
    return q, a - q * b
def isqrt(v):
    n = int(v ** 0.5)
    while n * n > v: n -= 1
    while (n + 1) * (n + 1) <= v: n += 1
    return n

class Case:
    def __init__(self, entry, a=0, x=0, y=0, r=(), show="a", want=None):
        self.entry, self.a, self.x, self.y, self.r, self.show, self.want = entry, a, x, y, tuple(r), show, want

def digits(v, base, upper=False):
    s = ""
    while True:
        s = "0123456789abcdefghijklmnopqrstuvwxyz"[v % base] + s
        v //= base
        if not v: break
    return s.upper() if upper else s

def fixed(v, n, base, upper=False):
    s = digits(v, base, upper)
    return s[-n:].rjust(n, "0"), len(s) > n

def parse(text, base, signed=False, prefix="", bits=16):
    """-> value, used, overflow"""
    i, neg = 0, False
    if signed and text[:1] in ("+", "-"):
        neg, i = text[0] == "-", 1
    elif prefix and text[:len(prefix)].lower() == prefix:
        i = len(prefix)
    start, v = i, 0
    while i < len(text) and text[i].lower() in "0123456789abcdefghijklmnopqrstuvwxyz"[:base]:
        v = v * base + int(text[i], 36); i += 1
    if i == start: return 0, 0, False
    limit = 1 << bits
    over = v >= limit if not signed else (v > limit // 2 if neg else v >= limit // 2)
    if neg: v = -v
    return v & (limit - 1), i, over

def field(text, width, pad):
    if len(text) >= width: return text
    if pad == "0" and text.startswith("-"): return "-" + text[1:].rjust(width - 1, "0")
    return text.rjust(width, pad)

def match(s, p):
    if not p: return not s
    if p[0] == "*": return any(match(s[i:], p[1:]) for i in range(len(s) + 1))
    return bool(s) and (p[0] == "?" or p[0] == s[0]) and match(s[1:], p[1:])

def cmp(a, b): return 0 if a == b else (1 if a > b else M16)

GROUPS = {}
def group(name):
    GROUPS[name] = []
    return GROUPS[name].append

# ---- group 1: 16-bit arithmetic ----
add = group("1")
for a, y in ((50000, 3), (0x8000, 0xFFFF), (0, 1234), (255, 255), (65535, 65535), (1, 1)):
    p = a * y
    add(Case("MUL16", a, y=y, show="ayc", want=dict(a=p & M16, y=p >> 16, c=p > M16)))
for a, y in ((-7, 3), (300, 300), (-32768, -1), (-181, 181), (100, -100), (0, -5)):
    p = a * y
    add(Case("SMUL16", a & M16, y=y & M16, show="sc", want=dict(s=s16(p & M16), c=not -32768 <= p <= 32767)))
for a, y in ((50000, 7), (5, 9), (65535, 1), (65535, 65535), (0, 3), (50000, 0), (0, 0)):
    q, r = (a // y, a % y) if y else (M16, 0)
    add(Case("UDIV16", a, y=y, show="ayc", want=dict(a=q, y=r, c=y == 0)))
for a, y in ((-7, 2), (7, -2), (-7, -2), (7, 2), (-32768, -1), (-32768, 1), (32767, -1), (5, 0), (-5, 0)):
    if y == 0: q, r = -1, 0
    elif (a, y) == (-32768, -1): q, r = -32768, 0
    else: q, r = trunc_div(a, y)
    add(Case("SDIV16", a & M16, y=y & M16, show="stc", want=dict(s=q, t=r, c=y == 0)))
for v, x in ((100000, 7), (0xFFFFFFFF, 0xFFFF), (0xFFFFFFFF, 1), (65536, 256), (5, 9), (1234567, 0)):
    q, r = (v // x, v % x) if x else (M32, 0)
    add(Case("UDIV32_16", v & M16, x=x, y=v >> 16, show="Lxc", want=dict(L=q, x=r, c=x == 0)))
for a, y, x in ((1000, 1000, 100), (50000, 50000, 60000), (65535, 65535, 65535), (7, 9, 4), (60000, 60000, 2), (5, 5, 0)):
    p = a * y
    if x == 0 or p // x > M16: want = dict(a=M16, y=0, c=True)
    else: want = dict(a=p // x, y=p % x, c=False)
    add(Case("MULDIV16", a, x=x, y=y, show="ayc", want=want))
for v in (0, 1, 3, 4, 15, 16, 255, 256, 32768, 65535):
    add(Case("SQRT16", v, show="a", want=dict(a=isqrt(v))))

# ---- group 2: 32-bit arithmetic ----
add = group("2")
def l(v): return v & M16, (v >> 16) & M16
for a, b in ((100000, 100000), (0xFFFFFFFF, 0xFFFFFFFF), (0, 12345), (-7 & M32, 3), (0x10000, 0x10000), (123456, 789)):
    add(Case("MUL32", l(a)[0], y=l(a)[1], r=l(b), show="L", want=dict(L=(a * b) & M32)))
for a, b in ((0xFFFFFFFF, 0xFFFFFFFF), (100000, 100000), (0, 5), (0x12345678, 0x9ABCDEF0)):
    add(Case("UMUL64", l(a)[0], y=l(a)[1], r=l(b), show="Q", want=dict(Q=a * b)))
for a, b in ((100000, 7), (0xFFFFFFFF, 1), (0xFFFFFFFF, 0xFFFFFFFF), (5, 100000), (4000000000, 65537), (77, 0)):
    q, r = (a // b, a % b) if b else (M32, 0)
    add(Case("UDIV32", l(a)[0], y=l(a)[1], r=l(b), show="LRc", want=dict(L=q, R=r, c=b == 0)))
for a, b in ((-7, 2), (7, -2), (-7, -2), (-2147483648, -1), (2147483647, -1), (-100000, 7), (9, 0)):
    if b == 0: q, r = -1, 0
    elif (a, b) == (-2147483648, -1): q, r = a, 0
    else: q, r = trunc_div(a, b)
    add(Case("SDIV32", l(a)[0], y=l(a)[1], r=l(b), show="LRc", want=dict(L=q & M32, R=r & M32, c=b == 0)))
for a, b in ((10 ** 18, 1000000007), (M64, 1), (M64, 0xFFFFFFFF), (5, 7), (0x0123456789ABCDEF, 0x10000)):
    add(Case("UDIV64", l(b)[0], y=l(b)[1], r=[(a >> s) & M16 for s in (0, 16, 32, 48)], show="QL", want=dict(Q=a // b, L=a % b)))
for name, f in (("SHL32", lambda v, n: (v << n) & M32 if n < 32 else 0), ("SHR32", lambda v, n: v >> n if n < 32 else 0),
                ("SAR32", lambda v, n: (s32(v) >> min(n, 31)) & M32)):
    for v, n in ((0x80000001, 0), (0x80000001, 1), (0x12345678, 4), (0x80000001, 16), (0xF0000000, 31), (0xF0000000, 32), (0x12345678, 40), (0x80000000, 300)):
        add(Case(name, l(v)[0], x=n, y=l(v)[1], show="L", want=dict(L=f(v, n))))
for v in (0, 1, 1000000, 0xFFFFFFFF, 0x10000, 0xFFFE0001, 0xFFFE0000):
    add(Case("SQRT32", l(v)[0], y=l(v)[1], show="a", want=dict(a=isqrt(v))))

# ---- group 3: numbers to text (X = buffer 0) ----
add = group("3")
def text_case(entry, a, y=0, r=(), text="", c=False, length=None):
    add(Case(entry, a, x="@0", y=y, r=r, show="0ac", want={"0": text, "a": len(text) if length is None else length, "c": c}))
for v in (0, 7, 1000, 65535, 32768): text_case("U16_DEC", v, text=str(v))
for v in (0, -1, -32768, 32767, 100): text_case("S16_DEC", v & M16, text=str(v))
for v in (0, 100000, 0xFFFFFFFF, 65536): text_case("U32_DEC", l(v)[0], y=l(v)[1], text=str(v))
for v in (0, -1, -2147483648, 2147483647, -100000): text_case("S32_DEC", l(v & M32)[0], y=l(v & M32)[1], text=str(v))
for v, n in ((7, 3), (42, 5), (1234, 2), (65535, 5), (0, 1)):
    t, over = fixed(v, n, 10); text_case("U16_DEC0", v, y=n, text=t, c=over)
for n in (0, 6): add(Case("U16_DEC0", 5, x="@0=unchanged", y=n, show="0ac", want={"0": "unchanged", "a": 0, "c": True}))
for v, n in ((123, 10), (4000000000, 10), (123456, 3), (0, 1)):
    t, over = fixed(v, n, 10); text_case("U32_DEC0", l(v)[0], y=l(v)[1], r=[n], text=t, c=over)
for v, n, up in ((0x0ABC, 4, False), (0x000F, 2, False), (0x1234, 2, False), (0xBEEF, 4, True), (0xA, 1, True)):
    t, over = fixed(v, n, 16, up); text_case("U16_HEX", v, y=n | (0x8000 if up else 0), text=t, c=over)
for v, n, up in ((0xDEADBEEF, 8, False), (0xDEADBEEF, 8, True), (0x1F, 6, False), (0x12345678, 3, False)):
    t, over = fixed(v, n, 16, up); text_case("U32_HEX", l(v)[0], y=l(v)[1], r=[n | (0x8000 if up else 0)], text=t, c=over)
for v, n in ((5, 8), (0xFFFF, 16), (0x8001, 16), (6, 2)):
    t, over = fixed(v, n, 2); text_case("U16_BIN", v, y=n, text=t, c=over)
for v, base, up in ((255, 2, False), (0xFFFFFFFF, 36, False), (0xFFFFFFFF, 36, True), (0, 7, False), (1295, 36, True), (100, 10, False)):
    text_case("U32_BASE", l(v)[0], y=l(v)[1], r=[base | (0x8000 if up else 0)], text=digits(v, base, up))
for base in (1, 37): add(Case("U32_BASE", 5, x="@0", r=[base], show="ac", want=dict(a=0, c=True)))

# ---- group 4: text to numbers (A = the text, in buffer 0) ----
add = group("4")
for t in ("12345xyz", "99999", "", "x1", "65535", "65536", "007"):
    v, used, over = parse(t, 10); add(Case("DEC_U16", "=" + t, show="ayc", want=dict(a=v, y=used, c=over)))
for t in ("-32768", "+17", "-", "32767", "32768", "-32769", "-0", "12-3"):
    v, used, over = parse(t, 10, signed=True)
    if used == 1 and t[:1] in "+-" and len(t) >= 1 and not t[1:2].isdigit(): v, used, over = 0, 0, False
    add(Case("DEC_S16", "=" + t, show="ayc", want=dict(a=v, y=used, c=over)))
for t in ("4294967295", "4294967296", "100000", "", "12ab"):
    v, used, over = parse(t, 10, bits=32); add(Case("DEC_U32", "=" + t, show="Luc", want=dict(L=v, u=used, c=over)))
for t in ("-2147483648", "2147483647", "2147483648", "-5", "+", "-2147483649"):
    v, used, over = parse(t, 10, signed=True, bits=32)
    if t in ("+", "-"): v, used, over = 0, 0, False
    add(Case("DEC_S32", "=" + t, show="Luc", want=dict(L=v, u=used, c=over)))
for t in ("1aBc", "$ff", "12345", "g", "$", "FFFF", "0"):
    v, used, over = parse(t, 16, prefix="$")
    if t == "$": v, used, over = 0, 0, False
    add(Case("HEX_U16", "=" + t, show="ayc", want=dict(a=v, y=used, c=over)))
for t in ("DEADbeef", "$123456789", "$0", "xyz"):
    v, used, over = parse(t, 16, prefix="$", bits=32); add(Case("HEX_U32", "=" + t, show="Luc", want=dict(L=v, u=used, c=over)))
for t in ("%101x", "1111111111111111", "11111111111111111", "2", "%"):
    v, used, over = parse(t, 2, prefix="%")
    if t == "%": v, used, over = 0, 0, False
    add(Case("BIN_U16", "=" + t, show="ayc", want=dict(a=v, y=used, c=over)))
for t, base in (("zz", 36), ("ZZ9", 36), ("777", 8), ("789", 8), ("1z141z3", 36), ("1z141z4", 36)):
    v, used, over = parse(t, base, bits=32); add(Case("BASE_U32", "=" + t, x=base, show="Luc", want=dict(L=v, u=used, c=over)))
for base in (1, 37): add(Case("BASE_U32", "=11", x=base, show="uc", want=dict(u=0, c=True)))
for t, want in (("$1F", (31, 3)), ("0x1f", (31, 4)), ("%101", (5, 4)), ("123", (123, 3)), ("0", (0, 1)), ("", (0, 0))):
    add(Case("ANY_U32", "=" + t, show="Lu", want=dict(L=want[0], u=want[1])))

# ---- groups 5, 6, 7: memory and strings ----
add = group("5")
add(Case("MEM_COPY", "@0=1234567", x="@0+2", y=5, show="0", want={"0": "1212345"}))
add(Case("MEM_COPY", "@0+2=1234567", x="@0", y=5, show="0", want={"0": "3456767"}))
add(Case("MEM_COPY", "@0=abcdef", x="@1=......", y=3, show="1", want={"1": "abc..."}))
add(Case("MEM_COPY", "@0=abcdef", x="@1=......", y=0, show="1", want={"1": "......"}))
add(Case("MEM_FILL", ord("*"), x="@0=abcdef", y=4, show="0", want={"0": "****ef"}))
add(Case("MEM_FILL", ord("*") + 0x1200, x="@0=abcdef", y=0, show="0", want={"0": "abcdef"}))
add(Case("MEM_FILL_WORD", ord("x") + ord("y") * 256, x="@0=abcdefg", y=3, show="0", want={"0": "xyxyxyg"}))
for a, b, n in (("abc", "abd", 3), ("abc", "abd", 2), ("abd", "abc", 3), ("abc", "abc", 0), ("\x80", "\x7f", 1)):
    add(Case("MEM_COMPARE", "@0=" + a, x="@1=" + b, y=n, show="a", want=dict(a=cmp(a[:n], b[:n]))))
for t, ch in (("hello", "l"), ("hello", "z"), ("hello", "h")):
    i = t.find(ch); add(Case("MEM_FIND", "@0=" + t, x=len(t), y=ord(ch), show="ac", want=dict(a=i if i >= 0 else len(t), c=i < 0)))
add(Case("MEM_SWAP", "@0=abcdef", x="@1=UVWXYZ", y=4, show="01", want={"0": "UVWXef", "1": "abcdYZ"}))
add(Case("MEM_REVERSE", "@0=abcdef", y=5, show="0", want={"0": "edcbaf"}))
add(Case("MEM_REVERSE", "@0=abcdef", y=1, show="0", want={"0": "abcdef"}))

add = group("6")
for t in ("", "hello", "a" * 90): add(Case("STR_LENGTH", "=" + t, show="a", want=dict(a=len(t))))
add(Case("STR_COPY", "@0=hello", x="@1=..........", show="1a", want={"1": "hello", "a": 5}))
add(Case("STR_COPY", "@0=", x="@1=..........", show="1a", want={"1": "", "a": 0}))
for t, n in (("hello", 3), ("hi", 0), ("hi", 2), ("hi", 9)):
    add(Case("STR_COPY_MAX", "@0=" + t, x="@1=..........", y=n, show="1ac", want={"1": t[:n], "a": min(len(t), n), "c": len(t) > n}))
add(Case("STR_APPEND", "@0=ab", x="@1=cde", show="0a", want={"0": "abcde", "a": 5}))
add(Case("STR_APPEND", "@0=", x="@1=", show="0a", want={"0": "", "a": 0}))
for a, b, n in (("ab", "cde", 4), ("ab", "cde", 5), ("ab", "cde", 2), ("abcd", "e", 3)):
    whole = a + b; cut = whole[:max(n, len(a))]
    add(Case("STR_APPEND_MAX", "@0=" + a, x="@1=" + b, y=n, show="0ac", want={"0": cut, "a": len(cut), "c": len(whole) > len(cut)}))
for a, b in (("abc", "abd"), ("abc", "abc"), ("b", "abc"), ("", "a"), ("ab", "a"), ("", "")):
    add(Case("STR_COMPARE", "@0=" + a, x="@1=" + b, show="a", want=dict(a=cmp(a, b))))
for a, b, n in (("abc", "abd", 2), ("abc", "abd", 3), ("ab", "abc", 2), ("x", "y", 0)):
    add(Case("STR_COMPARE_MAX", "@0=" + a, x="@1=" + b, y=n, show="a", want=dict(a=cmp(a[:n], b[:n]))))
for a, b in (("Hello", "hELLO"), ("abc", "ABD"), ("B", "a"), ("a1", "A2")):
    add(Case("STR_COMPARE_CASE", "@0=" + a, x="@1=" + b, show="a", want=dict(a=cmp(a.upper(), b.upper()))))
for t, ch, last in (("hello", "l", False), ("hello", "l", True), ("hello", "z", False), ("hello", "z", True), ("", "a", False)):
    i = t.rfind(ch) if last else t.find(ch)
    add(Case("STR_FIND_LAST" if last else "STR_FIND", "@0=" + t, y=ord(ch), show="ac", want=dict(a=i if i >= 0 else len(t), c=i < 0)))
add(Case("STR_FIND", "@0=hello", y=0, show="ac", want=dict(a=5, c=True)))
for t, chars in (("hello world", " ,"), ("hello", "xyz"), ("hello", "ol"), ("", "a")):
    i = next((k for k, ch in enumerate(t) if ch in chars), -1)
    add(Case("STR_FIND_ANY", "@0=" + t, x="@1=" + chars, show="ac", want=dict(a=i if i >= 0 else len(t), c=i < 0)))
for t, chars in (("   hello", " "), ("aaa", "a"), ("hello", "xyz")):
    i = next((k for k, ch in enumerate(t) if ch not in chars), -1)
    add(Case("STR_FIND_OTHER", "@0=" + t, x="@1=" + chars, show="ac", want=dict(a=i if i >= 0 else len(t), c=i < 0)))
for t, w in (("hello", "llo"), ("hello", "lol"), ("hello", ""), ("hello", "hello!"), ("aaab", "aab")):
    i = t.find(w); add(Case("STR_FIND_STR", "@0=" + t, x="@1=" + w, show="ac", want=dict(a=i if i >= 0 else len(t), c=i < 0)))

add = group("7")
for t in ("Hi, you 2!", "", "ABCxyz[]{}@`"):
    add(Case("STR_LOWER", "@0=" + t, show="0a", want={"0": "".join(c.lower() if "A" <= c <= "Z" else c for c in t), "a": len(t)}))
    add(Case("STR_UPPER", "@0=" + t, show="0a", want={"0": "".join(c.upper() if "a" <= c <= "z" else c for c in t), "a": len(t)}))
for t in ("  hello  ", "hello", "   ", "", " a b "):
    add(Case("STR_TRIM", "@0=" + t, show="0a", want={"0": t.strip(" "), "a": len(t.strip(" "))}))
for t, ch, w in (("42", "0", 5), ("hello", "*", 3), ("", "-", 4), ("ab", " ", 2)):
    add(Case("STR_PAD_LEFT", "@0=" + t, x=ord(ch), y=w, show="0a", want={"0": t.rjust(w, ch), "a": max(len(t), w)}))
    add(Case("STR_PAD_RIGHT", "@0=" + t, x=ord(ch), y=w, show="0a", want={"0": t.ljust(w, ch), "a": max(len(t), w)}))
for t, seps in (("one two", " "), ("  one", " "), (",,a,b", ","), ("   ", " "), ("", " "), ("word", " ,")):
    rest = t.lstrip(seps)
    if not rest: add(Case("STR_TOKEN", "@0=" + t, x="@1=" + seps, show="c", want=dict(c=True)))
    else:
        n = next((k for k, ch in enumerate(rest) if ch in seps), len(rest))
        add(Case("STR_TOKEN", "@0=" + t, x="@1=" + seps, show="dyc", want=dict(d=len(t) - len(rest), y=n, c=False)))
for t, p in (("hello.txt", "*.txt"), ("hello.txt", "h?llo.*"), ("hello.txt", "*.bin"), ("", "*"), ("", "?"), ("abc", "abc"),
             ("abc", "ab"), ("aXbXc", "a*b*c"), ("abc", "***"), ("abc", "a*d"), ("mississippi", "m*iss*ppi")):
    add(Case("STR_MATCH", "@0=" + t, x="@1=" + p, show="c", want=dict(c=not match(t, p))))

# ---- group 9: numbers in fields (the output block has a test of its own) ----
add = group("9")
for v, w, pad in ((42, 6, " "), (42, 6, "0"), (65535, 3, " "), (0, 1, " "), (7, 2, "*")):
    t = field(str(v), w, pad); add(Case("U16_FIELD", v, x="@0", r=[w, ord(pad)], show="0a", want={"0": t, "a": len(t)}))
for v, w, pad in ((-42, 6, " "), (-42, 6, "0"), (-32768, 3, "0"), (5, 4, "0"), (-1, 2, "0")):
    t = field(str(v), w, pad); add(Case("S16_FIELD", v & M16, x="@0", r=[w, ord(pad)], show="0a", want={"0": t, "a": len(t)}))
for v, w, pad in ((100000, 10, " "), (4294967295, 4, "0"), (0, 3, "0")):
    t = field(str(v), w, pad); add(Case("U32_FIELD", l(v)[0], x="@0", y=l(v)[1], r=[w, ord(pad)], show="0a", want={"0": t, "a": len(t)}))
for v, w, pad in ((-100000, 10, "0"), (-2147483648, 12, " "), (2147483647, 11, "0")):
    t = field(str(v), w, pad); add(Case("S32_FIELD", l(v & M32)[0], x="@0", y=l(v & M32)[1], r=[w, ord(pad)], show="0a", want={"0": t, "a": len(t)}))

HEAD = """; Slate's runtime library in ROM, group %s: MADE BY tools/slatertgen.py, with what it
; must print in the .out file beside it.  Do not change it by hand.
%%import textio
%%import slate_rt

slateapp {
    %%option force_output
    %%asm {{
system = 6
    }}
}

main {
    ubyte[96] b0
    ubyte[96] b1
    ubyte[96] b2
    ubyte[96] b3
    bool c
    uword a

    sub put(uword buffer, str text) {
        ubyte i = 0
        repeat {
            @(buffer + i) = text[i]
            if text[i] == 0
                break
            i++
        }
    }
    sub show_text(uword buffer) {
        txt.print(" [")
        txt.print(buffer)
        txt.chrout(']')
    }
    sub show_u(str label, uword v) {
        txt.print(label)
        txt.print_uw(v)
    }
    sub show_s(str label, word v) {
        txt.print(label)
        txt.print_w(v)
    }
    sub show_long(str label, uword high, uword low) {
        txt.print(label)
        txt.print_uwhex(high, false)
        txt.print_uwhex(low, false)
    }
    sub show_carry() {
        txt.print(" c=")
        txt.chrout('0' + (c as ubyte))
    }

    sub start() {
        if not rt.ready() {
            txt.print("the runtime library is not the one this was built for\\n")
            return
        }
"""

def quote(t):
    out = ""
    for ch in t:
        if ch in '"\\': out += "\\" + ch
        elif 32 <= ord(ch) < 127: out += ch
        else: out += "\\x%02x" % ord(ch)
    return '"' + out + '"'

def operand(v, lines):
    """-> the expression; puts the text into its buffer first"""
    if isinstance(v, int): return str(v)
    if v.startswith("="):
        lines.append(f"        put(&b0, {quote(v[1:])})"); return "&b0"
    text = None
    if "=" in v: v, text = v.split("=", 1)
    n, offset = v[1], v[2:]
    if text is not None: lines.append(f"        put(&b{n}, {quote(text)})")
    return f"&b{n}{offset}"

def build(name, cases):
    lines, out = [HEAD % name], []
    for k in cases:
        a = operand(k.a, lines)
        lines.append(f"        cx16.r10 = {operand(k.x, lines)}")
        lines.append(f"        cx16.r11 = {operand(k.y, lines)}")
        for i, v in enumerate(k.r): lines.append(f"        cx16.r{i} = {operand(v, lines)}")
        lines.append(f"        c, a = rt.entry(rt.{k.entry}, {a})")
        lines.append(f'        txt.print("{k.entry}")')
        text = k.entry
        for s in k.show:
            w = k.want[s]
            if s in "0123": lines.append(f"        show_text(&b{s})"); text += f" [{w}]"
            elif s == "a": lines.append('        show_u(" a=", a)'); text += f" a={w}"
            elif s == "s": lines.append('        show_s(" a=", a as word)'); text += f" a={w}"
            elif s == "y": lines.append('        show_u(" y=", cx16.r11)'); text += f" y={w}"
            elif s == "t": lines.append('        show_s(" y=", cx16.r11 as word)'); text += f" y={w}"
            elif s == "x": lines.append('        show_u(" x=", cx16.r10)'); text += f" x={w}"
            elif s == "u": lines.append('        show_u(" r0=", cx16.r0)'); text += f" r0={w}"
            elif s == "d": lines.append('        show_u(" at=", a - &b0)'); text += f" at={w}"
            elif s == "c": lines.append("        show_carry()"); text += f" c={int(bool(w))}"
            elif s == "L": lines.append('        show_long(" ay=", cx16.r11, a)'); text += f" ay={w & M32:08x}"
            elif s == "R": lines.append('        show_long(" r=", cx16.r1, cx16.r0)'); text += f" r={w & M32:08x}"
            elif s == "Q":
                lines.append('        show_long(" q=", cx16.r3, cx16.r2)'); lines.append('        show_long("", cx16.r1, cx16.r0)'); text += f" q={w & M64:016x}"
        lines.append("        txt.nl()")
        out.append(text)
    lines.append("    }\n}")
    return "\n".join(lines) + "\n", "\n".join(out) + "\n"

if __name__ == "__main__":
    target = pathlib.Path(sys.argv[1])
    parts = {}
    for name, cases in GROUPS.items():
        # (a program is one bank of 8 KB: a long group is two programs)
        if len(cases) > 40:
            half = (len(cases) + 1) // 2
            parts[name + "a"], parts[name + "b"] = cases[:half], cases[half:]
        else:
            parts[name] = cases
    for name, cases in parts.items():
        source, output = build(name, cases)
        (target / f"rt_{name}.p8").write_text(source)
        (target / f"rt_{name}.out").write_bytes(output.encode("latin-1"))
        print(f"rt_{name}: {len(cases)} cases")
