"""Colour-vision check of the theme overrides (docs/specs/ui-style.md §10). No network, standard library only.

The setting "Colour vision" (Settings -> Appearance) replaces the tokens that carry a meaning, in every theme, with colours
that stay apart for a red-green (deuteranopia, protanopia) or a blue-yellow (tritanopia) deficiency. This tool reads the
overrides from AzerothAccord/UI/Theme.lua (the visionSet lines of Theme.vision and the GRAPH_DARK_* lists), simulates the
deficiency with the matrices of Machado, Oliveira and Fernandes (2009, severity 1, in linear RGB) and checks that every
group of colours stays apart: the smallest CIEDE2000 difference between two colours of a group, seen with normal vision
and with each simulated deficiency of the mode, reaches the group's minimum (MIN_DE).

The WCAG contrast of the same colours on the theme's surfaces is Tests/test_theme.lua's ("colour vision" and "contrast").

  python -I -X utf8 tools/check_colour_vision.py        prints every group's smallest difference; exit 1 on a problem

Also called by tools/check_docs.py.
"""
import math
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
THEME = os.path.join(ROOT, "AzerothAccord", "UI", "Theme.lua")

# Machado, Oliveira, Fernandes 2009, severity 1.0, applied to linear RGB.
MACHADO = {
    "protan": ((0.152286, 1.052583, -0.204868), (0.114503, 0.786281, 0.099216), (-0.003882, -0.048116, 1.051998)),
    "deutan": ((0.367322, 0.860646, -0.227968), (0.280085, 0.672501, 0.047413), (-0.011820, 0.042940, 0.968881)),
    "tritan": ((1.255528, -0.076749, -0.178779), (-0.078411, 0.930809, 0.147602), (0.004733, -0.691367, 1.687316)),
}
MODE_SIMS = {"rg": ("protan", "deutan"), "by": ("tritan",)}

# The smallest CIEDE2000 difference a group must keep. 10 reads as clearly different; the scales on the light theme
# reach less (their steps are bound to a narrow band of lightness by 4.5:1 on its surfaces), and the views show their
# pips next to them in a colour-vision mode, so the colour is never the only cue (ui-style §10.3).
MIN_DE = {"states": 10.0, "quest": 7.0, "prof": 7.0, "graph": 10.0}


def hex2rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def gam(c):
    c = max(0.0, min(1.0, c))
    return c * 12.92 if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055


def simulate(c, kind):
    if kind is None:
        return c
    m, v = MACHADO[kind], [lin(x) for x in c]
    return tuple(gam(sum(m[i][j] * v[j] for j in range(3))) for i in range(3))


def lab(c):
    r, g, b = (lin(v) for v in c)
    x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
    y = 0.2126 * r + 0.7152 * g + 0.0722 * b
    z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883

    def f(t):
        return t ** (1 / 3) if t > 216 / 24389 else (24389 / 27 * t + 16) / 116
    fx, fy, fz = f(x), f(y), f(z)
    return 116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz)


def de2000(c1, c2):
    """CIEDE2000 (Sharma, Wu, Dalal 2005) between two sRGB colours."""
    L1, a1, b1 = lab(c1)
    L2, a2, b2 = lab(c2)
    cb = (math.hypot(a1, b1) + math.hypot(a2, b2)) / 2
    g = 0.5 * (1 - math.sqrt(cb ** 7 / (cb ** 7 + 25 ** 7)))
    a1p, a2p = (1 + g) * a1, (1 + g) * a2
    c1p, c2p = math.hypot(a1p, b1), math.hypot(a2p, b2)
    h1p = math.degrees(math.atan2(b1, a1p)) % 360
    h2p = math.degrees(math.atan2(b2, a2p)) % 360
    dlp, dcp = L2 - L1, c2p - c1p
    if c1p * c2p == 0:
        dhp = 0.0
    elif abs(h2p - h1p) <= 180:
        dhp = h2p - h1p
    elif h2p - h1p > 180:
        dhp = h2p - h1p - 360
    else:
        dhp = h2p - h1p + 360
    dHp = 2 * math.sqrt(c1p * c2p) * math.sin(math.radians(dhp / 2))
    lbp, cbp = (L1 + L2) / 2, (c1p + c2p) / 2
    if c1p * c2p == 0:
        hbp = h1p + h2p
    elif abs(h1p - h2p) <= 180:
        hbp = (h1p + h2p) / 2
    elif h1p + h2p < 360:
        hbp = (h1p + h2p + 360) / 2
    else:
        hbp = (h1p + h2p - 360) / 2
    t = (1 - 0.17 * math.cos(math.radians(hbp - 30)) + 0.24 * math.cos(math.radians(2 * hbp))
         + 0.32 * math.cos(math.radians(3 * hbp + 6)) - 0.20 * math.cos(math.radians(4 * hbp - 63)))
    dth = 30 * math.exp(-(((hbp - 275) / 25) ** 2))
    rc = 2 * math.sqrt(cbp ** 7 / (cbp ** 7 + 25 ** 7))
    sl = 1 + 0.015 * (lbp - 50) ** 2 / math.sqrt(20 + (lbp - 50) ** 2)
    sc = 1 + 0.045 * cbp
    sh = 1 + 0.015 * cbp * t
    rt = -math.sin(math.radians(2 * dth)) * rc
    return math.sqrt((dlp / sl) ** 2 + (dcp / sc) ** 2 + (dHp / sh) ** 2 + rt * (dcp / sc) * (dHp / sh))


def min_de(colours, mode):
    """The smallest difference between two of `colours`, seen with normal vision and with each deficiency of `mode`."""
    worst = math.inf
    for kind in (None,) + MODE_SIMS[mode]:
        seen = [simulate(c, kind) for c in colours]
        for i in range(len(seen)):
            for j in range(i + 1, len(seen)):
                worst = min(worst, de2000(seen[i], seen[j]))
    return worst


HEX = r'"(#[0-9A-Fa-f]{6})"'


def read_overrides(text):
    """{(theme, mode): {"states": [ok, warn, err], "quest": [5], "graph": [9]}} from Theme.lua's Theme.vision."""
    lists = {name: re.findall(HEX, body) for name, body in re.findall(r"local (GRAPH_DARK_\w+) = \{([^}]*)\}", text)}
    block = re.search(r"\nTheme\.vision = \{(.*?)\n\}", text, re.S)
    if not block:
        raise ValueError("Theme.vision not found in Theme.lua")
    out, theme = {}, None
    for line in block.group(1).splitlines():
        m = re.match(r"\s*(\w+) = \{\s*$", line)
        if m:
            theme = m.group(1)
            continue
        m = re.match(r"\s*(rg|by) = visionSet\((.*)\),\s*$", line)
        if not m:
            continue
        mode, args = m.groups()
        colours = re.findall(HEX, args)
        graph_name = re.search(r"(GRAPH_DARK_\w+)", args)
        if graph_name:
            colours += lists[graph_name.group(1)]
        if len(colours) != 3 + 5 + 9:
            raise ValueError(f"{theme}/{mode}: {len(colours)} colours, expected 17")
        out[(theme, mode)] = {"states": colours[:3], "quest": colours[3:8], "graph": colours[8:]}
    return out


def results(overrides):
    """[(theme, mode, group, smallest difference)] for every group of every override."""
    rows = []
    for (theme, mode), groups in sorted(overrides.items()):
        sets = dict(groups, prof=groups["quest"][:4])
        for group in ("states", "quest", "prof", "graph"):
            rows.append((theme, mode, group, min_de([hex2rgb(c) for c in sets[group]], mode)))
    return rows


def check(problems):
    """Adds a line to `problems` for every group that is not far enough apart (tools/check_docs.py)."""
    try:
        with open(THEME, encoding="utf-8") as f:
            overrides = read_overrides(f.read())
    except (OSError, ValueError) as e:
        problems.append(f"colour vision: {e}")
        return
    if len(overrides) != 6:
        problems.append(f"colour vision: {len(overrides)} theme/mode sets in Theme.vision, expected 6 (3 themes x 2 modes)")
    for theme, mode, group, de in results(overrides):
        if de < MIN_DE[group]:
            problems.append(f"colour vision: {theme}/{mode} {group} only {de:.1f} apart (minimum {MIN_DE[group]})")
    # a self-test of the simulation: pure red and green collapse for a deutan, stay apart for a tritan
    rg = de2000(simulate((1, 0, 0), "deutan"), simulate((0, 0.5, 0), "deutan"))
    if not (de2000((1, 0, 0), (0, 0.5, 0)) > 40 and rg < de2000(simulate((1, 0, 0), "tritan"), simulate((0, 0.5, 0), "tritan"))):
        problems.append("colour vision: the simulation self-test failed")


def main():
    with open(THEME, encoding="utf-8") as f:
        overrides = read_overrides(f.read())
    for theme, mode, group, de in results(overrides):
        flag = "" if de >= MIN_DE[group] else "  <- below " + str(MIN_DE[group])
        print(f"{theme:7} {mode}  {group:6} smallest difference {de:5.1f}{flag}")
    problems = []
    check(problems)
    for p in problems:
        print(p)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
