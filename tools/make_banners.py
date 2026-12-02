"""Draws the guild page banners of AzerothAccord/Media/ (M20.7, SPEC-25 section 9.2).

Ported from Azeroth Guild Finder's mockup art generator (docs/specs/mockups/html/agf.js: THEMES, ridge, structure, art),
same owner, GPL-3.0 (ADR 0018), drawn the way its tools/make_media.py draws its media (its ADR 0020): our own art, made by
this script, never the game's. The six themes keep Guild Finder's colours (owner, 2026-12-02: the banner pictures stay
as they are); the page around them takes Accord's theme.

  banner_1 .. banner_6   512x128  emerald, ember, frost, dusk, gold, storm (the order of agf.js THEMES), seed 7

The art is drawn in agf.js's 600x160 view box, 4x supersampled, then scaled to 512x128 (a power of two); the page crops it
as the mockup does (aligned right, the height kept). 32-bit uncompressed TGA, opaque.
Usage: python -X utf8 tools/make_banners.py   (needs Pillow; rewrites the files; the committed result is what ships)
UI/Assets.lua lists the files (Assets.banners), tools/check_addon.py compares the list with the folder.
"""
import math
import os
import sys

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "AzerothAccord", "Media")
VW, VH = 600, 160          # agf.js view box
SIZE = (512, 128)
SS = 4
SEED = 7                   # agf.js's default seed

THEMES = [
    ("emerald", dict(sky=["#071a17", "#1d5546", "#4f9f7f"], glow="#9bffd6", m=["#2c6656", "#1b4639", "#0f2a22"], s="#08150f", p="#b6ffe1", kind="spires")),
    ("ember", dict(sky=["#1f0904", "#7a2a0e", "#e07a2c"], glow="#ffd27a", m=["#7a3416", "#4d1e0c", "#290e05"], s="#160603", p="#ffcf70", kind="castle")),
    ("frost", dict(sky=["#0b1626", "#3d6390", "#a9cbea"], glow="#f2fbff", m=["#6a8db3", "#3e5f85", "#1d3350"], s="#0d1a2b", p="#ffffff", kind="castle")),
    ("dusk", dict(sky=["#140a24", "#5a2e66", "#d07a8a"], glow="#ffc2d6", m=["#5a3a6e", "#38234a", "#1d1028"], s="#0f0717", p="#ffd6e6", kind="tree")),
    ("gold", dict(sky=["#2a1806", "#9a6420", "#f0c46a"], glow="#fff3c4", m=["#b07a34", "#7a5020", "#43290c"], s="#24160a", p="#fff0b8", kind="ruins")),
    ("storm", dict(sky=["#0b0d10", "#2f3a46", "#7f93a6"], glow="#cfe3ff", m=["#4a5866", "#2d3640", "#161b21"], s="#0a0c0f", p="#d8e8ff", kind="spires")),
]


def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


class Rng:
    """agf.js rng(seed): s = (s * 16807) % 2147483647, returns s / 2147483647."""

    def __init__(self, seed):
        self.s = seed or 7

    def __call__(self):
        self.s = (self.s * 16807) % 2147483647
        return self.s / 2147483647


def ridge(r, y0, amp, step, w):
    pts = [(0, 160), (0, y0)]
    x = 0.0
    while x < w:
        x += step * (0.6 + r())
        pts.append((round(x), round(y0 - amp * r())))
    pts.append((w, 160))
    return pts


class Canvas:
    """An RGB float canvas in view-box units, drawn at W x H pixels."""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.k = w / VW, h / VH
        self.img = Image.new("RGB", (w, h))

    def px(self, pts):
        return [(x * self.k[0], y * self.k[1]) for x, y in pts]

    def layer(self, color, alpha, draw):
        """Paints `color` at `alpha` through the mask that `draw(ImageDraw, canvas)` fills with 255."""
        mask = Image.new("L", (self.w, self.h), 0)
        draw(ImageDraw.Draw(mask), self)
        if alpha < 1:
            mask = mask.point(lambda v: int(v * alpha + 0.5))
        self.img.paste(Image.new("RGB", (self.w, self.h), color), (0, 0), mask)

    def gradient(self, fn):
        """Composites fn(u, v) -> (r, g, b, a 0..1) per pixel (u, v in 0..1 of the box)."""
        over = Image.new("RGBA", (self.w, self.h))
        data = []
        for y in range(self.h):
            v = (y + 0.5) / self.h
            for x in range(self.w):
                c = fn((x + 0.5) / self.w, v)
                data.append((int(c[0] + 0.5), int(c[1] + 0.5), int(c[2] + 0.5), int(255 * max(0.0, min(1.0, c[3])) + 0.5)))
        over.putdata(data)
        base = self.img.convert("RGBA")
        base.alpha_composite(over)
        self.img = base.convert("RGB")


def stops(t, table):
    """Linear interpolation of [(offset, value)] like an SVG gradient (clamped at the ends)."""
    if t <= table[0][0]:
        return table[0][1]
    for (o0, v0), (o1, v1) in zip(table, table[1:]):
        if t <= o1:
            f = (t - o0) / (o1 - o0) if o1 > o0 else 0
            if isinstance(v0, tuple):
                return mix(v0, v1, f)
            return v0 + (v1 - v0) * f
    return table[-1][1]


def structure(c, kind, color):
    s = rgb(color)

    def poly(points):
        c.layer(s, 1, lambda d, cv: d.polygon(cv.px(points), fill=255))

    def rect(x, y, w, h, col=None, alpha=1):
        c.layer(col or s, alpha, lambda d, cv: d.rectangle(cv.px([(x, y), (x + w, y + h)]), fill=255))

    if kind == "castle":
        for r_ in ((380, 70, 120, 70), (370, 50, 22, 90), (488, 44, 24, 96), (430, 30, 26, 110), (520, 86, 60, 54), (560, 60, 18, 80)):
            rect(*r_)
        for p in ([(368, 50), (381, 34), (394, 50)], [(486, 44), (500, 26), (514, 44)], [(428, 30), (443, 8), (458, 30)],
                  [(558, 60), (569, 46), (580, 60)]):
            poly(p)
        for r_ in ((438, 56, 4, 7), (496, 70, 4, 7), (378, 80, 4, 6)):
            rect(*r_, col=rgb("#ffcf70"), alpha=0.8)
    elif kind == "spires":
        for p in ([(420, 140), (432, 20), (444, 140)], [(455, 140), (464, 50), (473, 140)], [(392, 140), (399, 80), (406, 140)],
                  [(490, 140), (500, 70), (510, 140)], [(520, 140), (526, 100), (532, 140)]):
            poly(p)
        rect(380, 118, 170, 22)
    elif kind == "tree":
        poly(tree_outline())
    else:   # ruins
        for r_ in ((400, 60, 16, 80), (480, 50, 16, 90), (400, 60, 96, 14), (530, 90, 14, 50)):
            rect(*r_)
        poly([(380, 140), (390, 120), (420, 120), (426, 140)])


def bezier(p0, p1, p2, p3, n=16):
    out = []
    for i in range(1, n + 1):
        t = i / n
        a = (1 - t) ** 3
        b = 3 * (1 - t) ** 2 * t
        c = 3 * (1 - t) * t * t
        d = t ** 3
        out.append((a * p0[0] + b * p1[0] + c * p2[0] + d * p3[0], a * p0[1] + b * p1[1] + c * p2[1] + d * p3[1]))
    return out


def tree_outline():
    """agf.js 'tree': M470 140 c-4-30 2-50 0-70 ... z (relative cubic curves)."""
    curves = [(-4, -30, 2, -50, 0, -70), (-16, -2, -40, -10, -48, -26), (18, 6, 34, 6, 46, 0), (-10, -12, -12, -26, -6, -38),
              (8, 14, 16, 22, 24, 26), (6, -14, 18, -22, 34, -24), (-8, 10, -12, 22, -12, 34), (16, -4, 30, 0, 40, 10),
              (-16, 0, -28, 4, -36, 12), (4, 20, 2, 48, -6, 76)]
    x, y = 470.0, 140.0
    pts = [(x, y)]
    for c1x, c1y, c2x, c2y, ex, ey in curves:
        pts += bezier((x, y), (x + c1x, y + c1y), (x + c2x, y + c2y), (x + ex, y + ey))
        x, y = x + ex, y + ey
    return pts


def art(theme):
    w, h = SIZE[0] * SS, SIZE[1] * SS
    c = Canvas(w, h)
    r = Rng(SEED)
    sky = [rgb(x) for x in theme["sky"]]
    glow, pcol = rgb(theme["glow"]), rgb(theme["p"])
    parts = []
    for _ in range(26):
        parts.append(((330 + r() * 270), (10 + r() * 130), (0.6 + r() * 1.6), (0.3 + r() * 0.6)))
    # sky, then the glow (radial, objectBoundingBox: an ellipse 0.45 of the box at .72, .55)
    c.gradient(lambda u, v: (*stops(v, [(0, sky[0]), (0.6, sky[1]), (1, sky[2])]), 1))

    def glow_at(u, v):
        d = math.hypot((u - 0.72) / 0.45, (v - 0.55) / 0.45)
        return (*glow, stops(d, [(0, 0.85), (0.4, 0.25), (1, 0.0)]))
    c.gradient(glow_at)
    far = ridge(r, 92, 46, 34, 600)
    c.layer(rgb(theme["m"][0]), 0.85, lambda d, cv: d.polygon(cv.px(far), fill=255))
    structure(c, theme["kind"], theme["s"])
    mid = ridge(r, 122, 26, 46, 600)
    c.layer(rgb(theme["m"][1]), 1, lambda d, cv: d.polygon(cv.px(mid), fill=255))
    c.gradient(lambda u, v: (*sky[2], stops(v, [(0.55, 0.0), (1, 0.45)])))
    near = ridge(r, 148, 16, 60, 600)
    c.layer(rgb(theme["m"][2]), 1, lambda d, cv: d.polygon(cv.px(near), fill=255))
    for x, y, rad, op in parts:
        c.layer(pcol, op, lambda d, cv, x=x, y=y, rad=rad: d.ellipse(cv.px([(x - rad, y - rad), (x + rad, y + rad)]), fill=255))
    return c.img.resize(SIZE, Image.LANCZOS).convert("RGBA")


def main():
    os.makedirs(OUT, exist_ok=True)
    for i, (name, theme) in enumerate(THEMES, start=1):
        path = os.path.join(OUT, f"banner_{i}.tga")
        art(theme).save(path, compression=None)
        print(f"{os.path.relpath(path, ROOT)} ({name}): {os.path.getsize(path)} bytes")
    return 0


if __name__ == "__main__":
    sys.exit(main())
