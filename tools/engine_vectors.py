"""A second implementation of the fingerprints of the new sync engine, and the vectors that both must give alike (M27.1).

Written from SPEC-29 §8 and the head of Engine/Revision.lua and Engine/Seal.lua, with Python's own numbers and hashlib. It
writes Tests/fixtures/engine_vectors.lua; the generator has a fixed seed.

Usage: python -I -X utf8 tools/engine_vectors.py            writes the file
       python -I -X utf8 tools/engine_vectors.py --check    fails when the file is not what it would write
"""
import base64
import hashlib
import math
import os
import random
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Tests", "fixtures", "engine_vectors.lua")


def text(b):
    return base64.b64encode(b).decode().rstrip("=")


def canonical(v):
    """Bytes. A table is a dict whose keys are numbers, bytes or booleans (bool before int: a bool is an int here)."""
    if isinstance(v, bool):
        return b"T" if v else b"F"
    if isinstance(v, (int, float)):
        if v == int(v) and abs(v) < 2 ** 53:
            return b"i%d;" % int(v)
        m, e = math.frexp(v)
        return b"d%d:%d;" % (int(m * 2 ** 53), e)
    if isinstance(v, bytes):
        return b"s%d:%s" % (len(v), v)
    numbers = sorted(k for k in v if isinstance(k, (int, float)) and not isinstance(k, bool))
    strings = sorted(k for k in v if isinstance(k, bytes))
    bools = sorted(k for k in v if isinstance(k, bool))
    return b"{" + b"".join(canonical(k) + canonical(v[k]) for k in numbers + strings + bools) + b"}"


def rev_text(r):
    names = sorted(r.get("r", []), key=lambda n: n.encode())
    return (b"AzAccord/rev/3\0" + b"".join(b"%d:%s" % (len(x), x) for x in (r["s"], r["i"], r["a"])) + r["w"].encode()
            + b"%d;%d;" % (r["t"], r["n"]) + b"%d;" % len(names) + "".join(names).encode()
            + b"%d;%d;" % (r.get("e", 0), r.get("k", 0)) + (canonical(r["b"]) if "b" in r else b"-"))


def leaf(r):
    return text(hashlib.sha256(rev_text(r)).digest()[:16])


def lua(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, int):
        return str(v)
    if isinstance(v, float):
        return repr(v)
    if isinstance(v, (bytes, str)):
        b = v.encode() if isinstance(v, str) else v
        return '"' + "".join(chr(c) if 32 <= c < 127 and c not in (34, 92) else "\\%03d" % c for c in b) + '"'
    if isinstance(v, list):
        return "{ " + ", ".join(lua(x) for x in v) + " }"
    return "{ " + ", ".join(f"[{lua(k)}] = {lua(x)}" for k, x in v.items()) + " }"


def guid(rnd):
    return b"Player-%d-%08X" % (rnd.randrange(1, 9999), rnd.randrange(2 ** 32))


def value(rnd, depth=0):
    kind = rnd.randrange(8 if depth < 4 else 6)
    if kind == 0:
        return rnd.random() < .5
    if kind == 1:
        return rnd.choice([0, 1, -1, 255, 2 ** 31, -2 ** 31, 2 ** 53 - 1, -(2 ** 53 - 1), rnd.randrange(10 ** 9)])
    if kind == 2:
        return rnd.choice([.1, -.5, 1 / 3, 1e-7, 1.5e300, -2.5e-300, 5e-324, 2.0 ** 60, 123456.789, rnd.random()])
    if kind in (3, 4, 5):
        return rnd.choice([b"", b"a", "Àéß 한국어 你好 Привет".encode(), b"line\nbreak \0 and | pipes", bytes(range(256)),
                           rnd.randbytes(rnd.randrange(40))])
    out = {}
    for i in range(rnd.randrange(7)):
        k = rnd.choice([i + 1, rnd.randrange(-50, 5000), rnd.randbytes(rnd.randrange(1, 6)), b"k%d" % i,
                        .5 + i, rnd.random() < .5])
        if k not in out or type(next(x for x in out if x == k)) is type(k):   # 1 and True are one key here, two in Lua
            out[k] = value(rnd, depth + 1)
    return out


def revisions():
    rnd = random.Random(271)
    out = []
    for i in range(60):
        r = {"s": rnd.choice([b"handbook", b"onotes", b"accounts", b"bank!", b"_bind"]), "i": rnd.choice([b"P:rules", b"1", guid(rnd), "ß".encode()]),
             "a": guid(rnd), "w": text(rnd.randbytes(9)), "t": rnd.choice([1, 2 ** 40 - 1, rnd.randrange(1, 2 ** 40)]),
             "n": rnd.choice([0, 2 ** 24 - 1, rnd.randrange(2 ** 24)])}
        names = [text(rnd.randbytes(9)) for _ in range(rnd.choice([0, 0, 1, 2, 5, 30]))]
        if names:
            r["r"] = sorted(names, key=lambda n: n.encode())
        if rnd.random() < .5:
            r["e"] = rnd.randrange(1, 2 ** 16)
        if names and i % 7 == 0:
            r["k"] = 1
        else:
            b = value(rnd)
            while not isinstance(b, dict) or len(canonical(b)) > 250:   # the smallest set takes 512 bytes
                b = value(rnd)
            r["b"] = b
        out.append((r, leaf(r)))
    return out


def contents():
    rnd = random.Random(27)
    return [(v, canonical(v)) for v in (value(rnd) for _ in range(160))]


def number(n, size):
    return int(n).to_bytes(size, "big")


def fast(s):
    h = 5381
    for c in s:
        h = (h * 33 + c) % 4294967291
    return h


def h256(*parts):
    return hashlib.sha256(b"".join(parts)).digest()


def seals():
    """Seals from their parts: the same entries must give the same pages, the same signed text and the same signature."""
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import ed25519_vectors as ed
    rnd = random.Random(272)
    codes = {m[1]: int(m[2]) for m in re.finditer(r"^\t(\w+) = \{ code = (\d+)", open(
        os.path.join(ROOT, "AzerothAccord", "Engine", "Sets.lua"), encoding="utf-8").read(), re.M)}
    out = []
    for size in (0, 1, 2, 16, 17, 40, 130):
        seed = rnd.randbytes(32)
        pk = ed.public(seed)
        writer = h256(pk)[:9]
        name, shelf = [("handbook", 2), ("accounts", 1), ("onotes", 3)][size % 3]
        stamp, session = rnd.randrange(10 ** 9, 2 ** 40), rnd.randrange(2 ** 24)
        entries = [dict(g=fast(name.encode() + b"\0" + b"id%d" % i), l=rnd.randbytes(16), t=rnd.randrange(1, stamp),
                        n=rnd.randrange(2 ** 24), e=rnd.choice([0, rnd.randrange(1, 2 ** 16)]), i="id%d" % i) for i in range(size)]
        k = 0
        while size > 16 * 2 ** k:
            k += 1
        pages = [[] for _ in range(2 ** k)]
        for e in entries:
            pages[(int.from_bytes(e["l"][:2], "big") >> 4) % 2 ** k].append(e)
        prints = b""
        for page in pages:
            page.sort(key=lambda e: e["l"])
            raw = b"".join(number(codes[name], 1) + number(e["g"], 4) + e["l"] + number(e["t"], 5) + number(e["n"], 3)
                           + number(e["e"], 2) for e in page)
            prints += h256(b"AzAccord/page/3\0", text(raw).encode())[:16]
        full = sorted(rnd.sample(range(2 ** 24), size % 5))
        part = {rnd.randrange(2 ** 24): rnd.randrange(2 ** 40) for _ in range(size % 4)}
        before = size * 1000
        known = h256(b"AzAccord/known/3\0", number(before, 5), number(len(full), 2), b"".join(number(s, 3) for s in full),
                     b"".join(number(s, 3) + number(part[s], 5) for s in sorted(part)))
        guild = h256(b"AzAccord/guild/3\0", b"Realm/Guild %d" % size)[:9]
        signed = (b"AzAccord/seal/3\0" + guild + number(shelf, 1) + writer + number(stamp, 5) + number(session, 3) + number(size, 3)
                  + number(k, 1) + h256(b"AzAccord/root/3\0", prints) + known)
        out.append(dict(seed=seed, set=name, shelf=shelf, stamp=stamp, session=session, guild="Realm/Guild %d" % size, floor=before, full=full,
                        part=part, signed=signed, sig=text(ed.sign(signed, seed)),
                        entries=[dict(g=e["g"], l=text(e["l"]), t=e["t"], n=e["n"], e=e["e"], i=e["i"]) for e in entries]))
    return out


def build():
    lines = ["-- Written by tools/engine_vectors.py: do not edit. A second implementation's fingerprints for the new sync engine.",
             "return {", "\tvalues = {"]
    lines += [f"\t\t{{ {lua(v)}, {lua(c)} }}," for v, c in contents()]
    lines += ["\t},", "\trevisions = {"]
    for r, want in revisions():
        fields = ", ".join(f"{k} = {lua(v)}" for k, v in r.items())
        lines.append(f'\t\t{{ leaf = "{want}", rev = {{ {fields} }} }},')
    lines += ["\t},", "\tseals = {"]
    lines += [f"\t\t{lua(s)}," for s in seals()]
    lines += ["\t},", "}"]
    return "\n".join(lines) + "\n"


def main():
    new = build()
    if "--check" in sys.argv:
        with open(OUT, encoding="utf-8") as f:
            same = f.read() == new
        print("the vectors are up to date" if same else "Tests/fixtures/engine_vectors.lua is not what this script writes")
        return 0 if same else 1
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(new)
    print(f"written: {len(new)} characters")
    return 0


if __name__ == "__main__":
    sys.exit(main())
