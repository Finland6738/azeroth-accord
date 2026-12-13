"""A second implementation of the signatures of Core/Ed25519.lua, and the vectors that both must answer alike (M26.5).

Written from RFC 8032 with Python's whole numbers and hashlib: nothing of it is shared with the Lua code. It writes
Tests/fixtures/ed25519_vectors.lua: valid signatures (the examples of RFC 8032 §7.1 and generated ones), the same with a
changed bit, and the malformed ones that the strict profile refuses (SPEC-29 §10.5). The answers are always the same: the
generator has a fixed seed.

Usage: python -I -X utf8 tools/ed25519_vectors.py            writes the file
       python -I -X utf8 tools/ed25519_vectors.py --check    fails when the file is not what it would write
       python -I -X utf8 tools/ed25519_vectors.py --openssl  asks an installed OpenSSL (3.0 or later) about the valid and
                                                             the changed ones: a third implementation
"""
import hashlib
import os
import random
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Tests", "fixtures", "ed25519_vectors.lua")
p = 2 ** 255 - 19
L = 2 ** 252 + 27742317777372353535851937790883648493
d = -121665 * pow(121666, p - 2, p) % p
I = pow(2, (p - 1) // 4, p)


def add(P, Q):   # affine, complete on this curve
    (x1, y1), (x2, y2) = P, Q
    t = d * x1 * x2 * y1 * y2 % p
    return ((x1 * y2 + x2 * y1) * pow(1 + t, p - 2, p) % p, (y1 * y2 + x1 * x2) * pow(1 - t, p - 2, p) % p)


def times(n, P):
    R = (0, 1)
    while n:
        if n & 1:
            R = add(R, P)
        P = add(P, P)
        n >>= 1
    return R


def encode(P):
    return (P[1] | (P[0] & 1) << 255).to_bytes(32, "little")


def decode(b):
    n = int.from_bytes(b, "little")
    y, sign = n & (2 ** 255 - 1), n >> 255
    if y >= p:
        return None
    u, v = (y * y - 1) % p, (d * y * y + 1) % p
    x = pow(u * pow(v, p - 2, p), (p + 3) // 8, p)
    if (v * x * x - u) % p:
        x = x * I % p
    if (v * x * x - u) % p or (x == 0 and sign):
        return None
    return (p - x if x & 1 != sign else x, y)


B = decode(bytes.fromhex("58" + "66" * 31))


def h512(*parts):
    return int.from_bytes(hashlib.sha512(b"".join(parts)).digest(), "little")


def expand(seed):
    h = hashlib.sha512(seed).digest()
    a = int.from_bytes(h[:32], "little") & (2 ** 254 - 8) | 2 ** 254
    return a, h[32:]


def public(seed):
    return encode(times(expand(seed)[0], B))


def sign(msg, seed):
    a, prefix = expand(seed)
    pk = encode(times(a, B))
    r = h512(prefix, msg) % L
    R = encode(times(r, B))
    return R + ((h512(R, pk, msg) % L * a + r) % L).to_bytes(32, "little")


def small(P):
    return times(8, P) == (0, 1)


def verify(sig, msg, pk):   # the strict profile
    S = int.from_bytes(sig[32:], "little")
    A, R = decode(pk), decode(sig[:32])
    if S >= L or A is None or R is None or small(A) or small(R):
        return False
    return times(S, B) == add(R, times(h512(sig[:32], pk, msg) % L, A))


def key_ok(pk):
    A = decode(pk)
    return A is not None and not small(A) and times(L, A) == (0, 1)


def order8():
    n = 2
    while True:   # a point of order 8: L times any point that has the whole torsion
        P = decode(n.to_bytes(32, "little"))
        if P and times(4, times(L, P)) != (0, 1):
            return times(L, P)
        n += 1


def flip(b, bit):
    return b[:bit // 8] + bytes([b[bit // 8] ^ 1 << bit % 8]) + b[bit // 8 + 1:]


def cases():
    rnd = random.Random(20261213)
    out, keys = [], []
    rfc = [("9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60", ""),
           ("4ccd089b28ff96da9db6c346ec114e0f5b8a319f35aba624da8cf6ed4fb8a6fb", "72"),
           ("c5aa8df43f9f837bedb7442f31dcb7b166d38535076f094b85ce3a2e0b4458f7", "af82"),
           ("833fe62409237b9d62ec77587520911e9a759cec1d19755b7da901b96dca3d42", hashlib.sha512(b"abc").hexdigest())]
    valid = [(f"RFC 8032 {i + 1}", bytes.fromhex(s), bytes.fromhex(m)) for i, (s, m) in enumerate(rfc)]
    for n in (1, 31, 47, 48, 63, 64, 79, 80, 111, 112, 127, 128, 200, 750, 1500):   # the edges of the padding
        valid.append((f"{n} bytes", rnd.randbytes(32), rnd.randbytes(n)))
    for name, seed, msg in valid:
        out.append((name, seed, public(seed), msg, sign(msg, seed), True))
    for name, seed, msg in valid[1:12]:
        pk, sig = public(seed), sign(msg, seed)
        for what, args in (("R", (flip(sig, rnd.randrange(256)), msg, pk)), ("S", (flip(sig, 256 + rnd.randrange(250)), msg, pk)),
                           ("message", (sig, flip(msg, rnd.randrange(len(msg) * 8)), pk)), ("key", (sig, msg, flip(pk, rnd.randrange(255)))),
                           ("another's key", (sig, msg, public(rnd.randbytes(32))))):
            out.append((f"{name}, changed {what}", None, args[2], args[1], args[0], verify(*args)))
    _, seed, msg = valid[12]
    pk, sig = public(seed), sign(msg, seed)
    a, prefix = expand(seed)
    S = int.from_bytes(sig[32:], "little")
    out.append(("S + L", None, pk, msg, sig[:32] + (S + L).to_bytes(32, "little"), False))
    out.append(("S = L", None, pk, msg, sig[:32] + L.to_bytes(32, "little"), False))
    out.append(("S = 2^256 - 1", None, pk, msg, sig[:32] + b"\xff" * 32, False))
    T8 = order8()
    torsion = [times(i, T8) for i in range(8)]
    for i, T in enumerate(torsion):
        # a signature that holds without the profile: A of small order, R = [S]B - [k]A
        s = rnd.randrange(L)
        for tries in range(400):
            m = b"anything %d" % tries
            R = encode(times(s, B))
            if times(h512(R, encode(T), m) % L, T) == (0, 1):
                break
        out.append((f"key of small order {i}", None, encode(T), m, R + s.to_bytes(32, "little"), False))
        keys.append((f"small order {i}", encode(T)))
        Rt = encode(T)
        k = h512(Rt, pk, msg) % L
        out.append((f"R of small order {i}", None, pk, msg, Rt + (k * a % L).to_bytes(32, "little"), False))
    for y in (0, 1, 2, 5, 18):   # y + p still fits in 255 bits: another way to write the same point
        out.append((f"key y = p + {y}", None, (p + y).to_bytes(32, "little"), msg, sig, False))
        keys.append((f"y = p + {y}", (p + y).to_bytes(32, "little")))
        out.append((f"R y = p + {y}", None, pk, msg, (p + y).to_bytes(32, "little") + sig[32:], False))
    out.append(("identity with the sign bit", None, (1 | 1 << 255).to_bytes(32, "little"), msg, sig, False))
    off = next(n for n in range(2, 99) if decode(n.to_bytes(32, "little")) is None).to_bytes(32, "little")
    out.append(("key not on the curve", None, off, msg, sig, False))
    keys.append(("not on the curve", off))
    for i in range(1, 8):   # a good key plus a point of small order: only CheckKey sees it every time
        mixed = encode(add(decode(pk), torsion[i]))
        keys.append((f"mixed order {i}", mixed))
        out.append((f"key of mixed order {i}", None, mixed, msg, sig, verify(sig, msg, mixed)))
    for name, s, _ in valid[:8]:
        keys.append((name, public(s)))
    return out, [(n, k, key_ok(k)) for n, k in keys]


def text():
    sigs, keys = cases()
    lines = ["-- Written by tools/ed25519_vectors.py: do not edit. A second implementation's answers for Core/Ed25519.lua (M26.5).",
             "return {", "\tsignatures = {"]
    for name, seed, pk, msg, sig, ok in sigs:
        s = f'seed = "{seed.hex()}", ' if seed else ""
        lines.append(f'\t\t{{ name = "{name}", {s}pk = "{pk.hex()}", msg = "{msg.hex()}", sig = "{sig.hex()}", ok = {str(ok).lower()} }},')
    lines += ["\t},", "\tkeys = {"]
    lines += [f'\t\t{{ name = "{n}", pk = "{k.hex()}", ok = {str(ok).lower()} }},' for n, k, ok in keys]
    lines += ["\t},", "\tsha512 = {"]
    rnd = random.Random(512)
    for n in (0, 1, 55, 111, 112, 119, 120, 127, 128, 239, 240, 300):
        m = rnd.randbytes(n)
        lines.append(f'\t\t{{ msg = "{m.hex()}", digest = "{hashlib.sha512(m).hexdigest()}" }},')
    lines += ["\t},", "}"]
    return "\n".join(lines) + "\n"


def openssl():
    sigs, _ = cases()
    asked = wrong = 0
    with tempfile.TemporaryDirectory() as t:
        path = {k: os.path.join(t, k) for k in ("pk", "msg", "sig")}
        for name, _, pk, msg, sig, ok in sigs:
            if not msg or not (name.startswith("RFC") or "bytes" in name):
                continue   # no strict profile there, and its command refuses an empty file
            for k, v in (("pk", bytes.fromhex("302a300506032b6570032100") + pk), ("msg", msg), ("sig", sig)):
                with open(path[k], "wb") as f:
                    f.write(v)
            r = subprocess.run(["openssl", "pkeyutl", "-verify", "-pubin", "-keyform", "DER", "-inkey", path["pk"], "-rawin",
                                "-in", path["msg"], "-sigfile", path["sig"]], capture_output=True)
            asked += 1
            if (r.returncode == 0) != ok:
                wrong += 1
                print("differs:", name)
    print(f"OpenSSL: {asked} signatures asked, {wrong} different answer(s).")
    return wrong


def main():
    if "--openssl" in sys.argv:
        return 1 if openssl() else 0
    new = text()
    if "--check" in sys.argv:
        with open(OUT, encoding="utf-8") as f:
            same = f.read() == new
        print("the vectors are up to date" if same else "Tests/fixtures/ed25519_vectors.lua is not what this script writes")
        return 0 if same else 1
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(new)
    print(f"written: {len(new)} characters")
    return 0


if __name__ == "__main__":
    sys.exit(main())
