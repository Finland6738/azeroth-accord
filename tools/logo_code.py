"""The custom guild logo code (issue #401, SPEC-25 section 3.8): the reference encoder and decoder.

The web converter (the tool wow-guild-logo of the author's site, repository Finland6738.github.io,
src/scripts/guild-logo.ts; its `npm run logo:check` compares it with this script's fixtures) and this script run the
same algorithm, step by step, with the same numbers;
the addon only decodes (AzerothAccord/Data/GuildLogo.lua). The Lua tests decode codes this script wrote
(Tests/fixtures/logo_codes.lua).

  The grid       48 x 56 cells over the shield of Media/emblem_field.tga (its box x 21..107, y 8..124 of 128), so a
                 cell is a little taller than wide. INSET[y] is the shield's shape: row y holds the cells
                 INSET[y] .. 47 - INSET[y]; every other cell is empty (index 0).
  Sampling       the image is fitted into the box (cover: it fills the box and is cut; contain: it fits whole), and each
                 cell averages SAMPLES x SAMPLES points, each the nearest pixel laid over the chosen background (black
                 or white), so transparent areas take that colour.
  Colours        median cut to at most `colors` (32 at most); every cell takes the nearest palette colour; the palette
                 keeps only the colours used, in the order they first appear (left to right, top to bottom).
  Textures       the addon draws a logo with one texture per rectangle: the runs of one colour in a row, joined with the
                 same run of the rows below (rects()). A logo with more than MAX_RECTS rectangles is simplified: single
                 stray cells take their neighbours' colour, then the colours go down one at a time.
  The payload    version, width, height, palette size n, n x (r, g, b), then (index, length 1..255) runs over the 2688
                 cells in reading order (index 0 = empty, 1..n = palette), then the Adler-32 of everything before it (4
                 bytes, big-endian). zlib (RFC 1950), Base64, and the prefix PREFIX: the code.

Usage (Python 3, no packages needed except Pillow to read an image file):
  python -X utf8 tools/logo_code.py encode <image> [--fit cover|contain] [--bg black|white] [--colors 32]
  python -X utf8 tools/logo_code.py decode <code | file with the code>
  python -X utf8 tools/logo_code.py fixtures      rewrites Tests/fixtures/logo_codes.lua from the built-in samples
  python -X utf8 tools/logo_code.py site-assets <folder>   writes the converter's shield pictures (PNG) from
                                                          Media/emblem_*.tga into <folder>
  python -X utf8 tools/logo_code.py mask          prints the shield rows measured on Media/emblem_field.tga
"""
import base64
import math
import os
import sys
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VERSION = 1
W, H = 48, 56
MAX_COLORS = 32
MAX_RECTS = 640
MAX_CODE = 4000
MAX_PAYLOAD = 4 + 3 * MAX_COLORS + 2 * W * H + 4
PREFIX = "ACL1:"
SAMPLES = 6
BOX_W, BOX_H = 86.0, 116.0          # the shield box in the 128 px field texture
BOX = (21, 8, 86, 116)
CELL_W, CELL_H = BOX_W / W, BOX_H / H
BACKGROUNDS = {"black": (0, 0, 0), "white": (255, 255, 255)}
INSET = [24, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 2, 2, 2, 2, 2, 2, 2, 3, 3, 3,
         4, 4, 4, 5, 6, 7, 8, 8, 9, 11, 11, 13, 14, 16, 17, 19, 21, 23, 24]
assert len(INSET) == H


def inside(x, y):
    return INSET[y] <= x <= W - 1 - INSET[y]


# ---------------------------------------------------------------------------------------------------------------------
# Sampling: an RGBA image (a flat list of (r, g, b, a) rows by rows) into the cells
# ---------------------------------------------------------------------------------------------------------------------
def sample(pixels, iw, ih, fit="cover", bg="black"):
    """Returns grid[y][x] = (r, g, b) inside the shield, None outside."""
    br, bgc, bb = BACKGROUNDS[bg]
    k = max(BOX_W / iw, BOX_H / ih) if fit == "cover" else min(BOX_W / iw, BOX_H / ih)
    ox, oy = (BOX_W - iw * k) / 2, (BOX_H - ih * k) / 2
    n = SAMPLES * SAMPLES
    grid = []
    for cy in range(H):
        row = []
        for cx in range(W):
            if not inside(cx, cy):
                row.append(None)
                continue
            sr = sg = sb = 0.0
            for j in range(SAMPLES):
                py = (cy + (j + 0.5) / SAMPLES) * CELL_H
                sy = math.floor((py - oy) / k)
                for i in range(SAMPLES):
                    px = (cx + (i + 0.5) / SAMPLES) * CELL_W
                    sx = math.floor((px - ox) / k)
                    if 0 <= sx < iw and 0 <= sy < ih:
                        r, g, b, a = pixels[sy * iw + sx]
                        sr += (r * a + br * (255 - a)) / 255
                        sg += (g * a + bgc * (255 - a)) / 255
                        sb += (b * a + bb * (255 - a)) / 255
                    else:
                        sr, sg, sb = sr + br, sg + bgc, sb + bb
            row.append((math.floor(sr / n + 0.5), math.floor(sg / n + 0.5), math.floor(sb / n + 0.5)))
        grid.append(row)
    return grid


# ---------------------------------------------------------------------------------------------------------------------
# Colours: median cut, nearest colour, the palette in order of first use
# ---------------------------------------------------------------------------------------------------------------------
def _range(box):
    lo = [min(c[i] for c in box) for i in range(3)]
    hi = [max(c[i] for c in box) for i in range(3)]
    return [hi[i] - lo[i] for i in range(3)]


def median_cut(colors, k):
    """colors: the cells' colours (with repeats). Returns at most k colours."""
    boxes = [sorted(colors)]
    while len(boxes) < k:
        best, best_span = -1, 0
        for i, box in enumerate(boxes):
            span = max(_range(box))
            if span > best_span:
                best, best_span = i, span
        if best < 0:
            break
        box = boxes[best]
        spans = _range(box)
        ch = spans.index(max(spans))
        box = sorted(box, key=lambda c: (c[ch], c[0], c[1], c[2]))
        mid = len(box) // 2
        boxes[best:best + 1] = [box[:mid], box[mid:]]
    out = []
    for box in boxes:
        m = len(box)
        out.append(tuple(math.floor(sum(c[i] for c in box) / m + 0.5) for i in range(3)))
    return out


def quantize(grid, k):
    """Returns (idx grid with 0 outside and 1..n inside, palette list of n colours)."""
    colors = [c for row in grid for c in row if c is not None]
    pal = median_cut(colors, k)
    order, palette, idx = {}, [], []
    for row in grid:
        out = []
        for c in row:
            if c is None:
                out.append(0)
                continue
            best, bd = 0, None
            for i, p in enumerate(pal):
                d = (c[0] - p[0]) ** 2 + (c[1] - p[1]) ** 2 + (c[2] - p[2]) ** 2
                if bd is None or d < bd:
                    best, bd = i, d
            if best not in order:
                palette.append(pal[best])
                order[best] = len(palette)
            out.append(order[best])
        idx.append(out)
    return idx, palette


def despeckle(idx):
    out = [row[:] for row in idx]
    for y in range(H):
        row = idx[y]
        for x in range(1, W - 1):
            if row[x] != 0 and row[x - 1] != 0 and row[x - 1] == row[x + 1] and row[x] != row[x - 1]:
                out[y][x] = row[x - 1]
    return out


def compact(idx, palette):
    """The palette with only the colours used, in order of first use (and idx renumbered)."""
    order, pal, out = {}, [], []
    for row in idx:
        r = []
        for v in row:
            if v == 0:
                r.append(0)
                continue
            if v not in order:
                pal.append(palette[v - 1])
                order[v] = len(pal)
            r.append(order[v])
        out.append(r)
    return out, pal


def rects(idx):
    """The rectangles the addon draws: [x, y, w, h, index] (runs of a row joined with the same run below)."""
    out, open_ = [], {}
    for y in range(H):
        row, now, x = idx[y], {}, 0
        while x < W:
            v = row[x]
            if v == 0:
                x += 1
                continue
            x1 = x
            while x1 + 1 < W and row[x1 + 1] == v:
                x1 += 1
            key = (x, x1, v)
            r = open_.get(key)
            if r is not None:
                r[3] += 1
            else:
                r = [x, y, x1 - x + 1, 1, v]
                out.append(r)
            now[key] = r
            x = x1 + 1
        open_ = now
    return out


def edge(idx):
    """The index the field takes under a logo (Data/GuildLogo.lua): the one most used by the first and last cell of each
    row (the lowest on a tie); 0 when there is none."""
    count = {}
    for y in range(H):
        if INSET[y] > W - 1 - INSET[y]:
            continue
        for v in (idx[y][INSET[y]], idx[y][W - 1 - INSET[y]]):
            if v:
                count[v] = count.get(v, 0) + 1
    best, most = 0, 0
    for v in sorted(count):
        if count[v] > most:
            best, most = v, count[v]
    return best


def convert(grid, colors=MAX_COLORS):
    """Returns (idx, palette, info) within MAX_RECTS: info = { colors, simplified }."""
    colors = max(2, min(MAX_COLORS, int(colors)))
    for k in range(colors, 1, -1):
        idx, pal = quantize(grid, k)
        if len(rects(idx)) <= MAX_RECTS:
            return idx, pal, {"colors": len(pal), "simplified": k < colors, "asked": colors}
        idx2, pal2 = compact(despeckle(idx), pal)
        if len(rects(idx2)) <= MAX_RECTS:
            return idx2, pal2, {"colors": len(pal2), "simplified": True, "asked": colors}
    raise ValueError("too detailed: more than %d textures even with 2 colours" % MAX_RECTS)


# ---------------------------------------------------------------------------------------------------------------------
# The code
# ---------------------------------------------------------------------------------------------------------------------
def adler32(data):
    a, b = 1, 0
    for byte in data:
        a = (a + byte) % 65521
        b = (b + a) % 65521
    return b * 65536 + a


def payload(idx, palette):
    out = bytearray([VERSION, W, H, len(palette)])
    for r, g, b in palette:
        out += bytes([r, g, b])
    flat = [v for row in idx for v in row]
    i = 0
    while i < len(flat):
        v, n = flat[i], 1
        while i + n < len(flat) and flat[i + n] == v and n < 255:
            n += 1
        out += bytes([v, n])
        i += n
    s = adler32(out)
    out += bytes([(s >> 24) & 255, (s >> 16) & 255, (s >> 8) & 255, s & 255])
    return bytes(out)


def encode(idx, palette):
    code = PREFIX + base64.b64encode(zlib.compress(payload(idx, palette), 9)).decode("ascii")
    if len(code) > MAX_CODE:
        raise ValueError("code too long: %d characters" % len(code))
    return code


def decode(code):
    """The same checks as Data/GuildLogo.lua: returns (idx, palette) or raises ValueError(why)."""
    if not isinstance(code, str):
        raise ValueError("type")
    code = "".join(code.split())
    if len(code) > MAX_CODE:
        raise ValueError("long")
    if not code.startswith(PREFIX):
        raise ValueError("prefix")
    try:
        raw = zlib.decompress(base64.b64decode(code[len(PREFIX):], validate=True))
    except Exception:
        raise ValueError("encoding")
    if len(raw) > MAX_PAYLOAD or len(raw) < 8:
        raise ValueError("size")
    body, s = raw[:-4], raw[-4:]
    if adler32(body) != int.from_bytes(s, "big"):
        raise ValueError("checksum")
    if body[0] != VERSION:
        raise ValueError("version")
    if body[1] != W or body[2] != H:
        raise ValueError("size")
    n = body[3]
    if not 1 <= n <= MAX_COLORS or len(body) < 4 + 3 * n:
        raise ValueError("palette")
    pal = [tuple(body[4 + 3 * i:7 + 3 * i]) for i in range(n)]
    runs, flat = body[4 + 3 * n:], []
    if len(runs) % 2:
        raise ValueError("runs")
    for i in range(0, len(runs), 2):
        v, m = runs[i], runs[i + 1]
        if v > n:
            raise ValueError("index")
        if m == 0:
            raise ValueError("runs")
        flat += [v] * m
        if len(flat) > W * H:
            raise ValueError("runs")
    if len(flat) != W * H:
        raise ValueError("runs")
    idx = [flat[y * W:(y + 1) * W] for y in range(H)]
    for y in range(H):
        for x in range(W):
            if idx[y][x] != 0 and not inside(x, y):
                raise ValueError("outside")
    if len(rects(idx)) > MAX_RECTS:
        raise ValueError("textures")
    return idx, pal


def convert_image(pixels, iw, ih, fit="cover", bg="black", colors=MAX_COLORS):
    idx, pal, info = convert(sample(pixels, iw, ih, fit, bg), colors)
    code = encode(idx, pal)
    info.update(rects=len(rects(idx)), length=len(code))
    return code, idx, pal, info


# ---------------------------------------------------------------------------------------------------------------------
# Built-in samples (no files: the fixtures are the same on every computer)
# ---------------------------------------------------------------------------------------------------------------------
def sample_star(size=128):
    """A gold five-point star with a dark ring, on a transparent background."""
    px = []
    c = size / 2
    pts = []
    for i in range(10):
        ang = -math.pi / 2 + i * math.pi / 5
        rad = size * (0.42 if i % 2 == 0 else 0.17)
        pts.append((c + rad * math.cos(ang), c + rad * math.sin(ang)))
    for y in range(size):
        for x in range(size):
            X, Y = x + 0.5, y + 0.5
            inside_poly = False
            j = len(pts) - 1
            for i in range(len(pts)):
                xi, yi = pts[i]
                xj, yj = pts[j]
                if (yi > Y) != (yj > Y) and X < (xj - xi) * (Y - yi) / (yj - yi) + xi:
                    inside_poly = not inside_poly
                j = i
            d = math.hypot(X - c, Y - c)
            if inside_poly:
                px.append((236, 184, 52, 255))
            elif size * 0.44 <= d <= size * 0.48:
                px.append((40, 52, 120, 255))
            else:
                px.append((0, 0, 0, 0))
    return px, size, size


def sample_photo(w=160, h=120):
    """An opaque picture with soft gradients and rings: many colours, like a photo."""
    px = []
    for y in range(h):
        for x in range(w):
            r = int(127 + 127 * math.sin(x / 9.0) * math.cos(y / 13.0))
            g = int(127 + 127 * math.sin((x + y) / 17.0))
            b = int(127 + 127 * math.cos(math.hypot(x - w / 2, y - h / 2) / 6.0))
            px.append((r, g, b, 255))
    return px, w, h


def lua_string(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def write_fixtures():
    out = ["-- Codes written by tools/logo_code.py (fixtures): do not edit by hand, run the script again.",
           "-- Each entry: the code, the palette (0xRRGGBB), the cells as one string (a character per cell, \"0\" empty,",
           "-- then \"1\"..\"9\", \"a\"..\"w\" for indices 1..32), the rectangles the addon draws, and the options used.",
           "return {"]
    alphabet = "0123456789abcdefghijklmnopqrstuvw"
    samples = [("star_black", sample_star(), "contain", "black", 32), ("star_white", sample_star(), "contain", "white", 32),
               ("photo", sample_photo(), "cover", "black", 32), ("photo_few", sample_photo(), "cover", "white", 6)]
    for name, (px, iw, ih), fit, bg, colors in samples:
        code, idx, pal, info = convert_image(px, iw, ih, fit, bg, colors)
        didx, dpal = decode(code)
        assert didx == idx and dpal == pal
        cells = "".join(alphabet[v] for row in idx for v in row)
        out.append("\t%s = { code = %s," % (name, lua_string(code)))
        out.append("\t\tpalette = { %s }," % ", ".join("0x%02X%02X%02X" % c for c in pal))
        out.append("\t\tcells = %s," % lua_string(cells))
        out.append("\t\trects = %d, edge = %d, fit = %s, bg = %s, colors = %d, simplified = %s }," % (
            info["rects"], edge(idx), lua_string(fit), lua_string(bg), info["colors"], "true" if info["simplified"] else "false"))
        print("%-10s %4d chars, %2d colours, %3d textures%s" % (name, info["length"], info["colors"], info["rects"],
                                                              ", simplified" if info["simplified"] else ""))
    out.append("}")
    path = os.path.join(ROOT, "Tests", "fixtures", "logo_codes.lua")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out) + "\n")
    print("wrote", os.path.relpath(path, ROOT))


def load_image(path):
    from PIL import Image   # only to read a file
    im = Image.open(path).convert("RGBA")
    raw = im.tobytes()
    return [tuple(raw[i:i + 4]) for i in range(0, len(raw), 4)], im.size[0], im.size[1]


def site_assets(out):
    from PIL import Image
    media = os.path.join(ROOT, "AzerothAccord", "Media")
    os.makedirs(out, exist_ok=True)
    for name in ("emblem_frame", "emblem_gloss", "emblem_field"):
        Image.open(os.path.join(media, name + ".tga")).convert("RGBA").save(os.path.join(out, name + ".png"), optimize=True)
        print("wrote %s.png" % name)


def measure_mask():
    from PIL import Image
    a = Image.open(os.path.join(ROOT, "AzerothAccord", "Media", "emblem_field.tga")).convert("RGBA").split()[-1]
    x0, y0, bw, bh = BOX
    out = []
    for cy in range(H):
        ty = int(y0 + (cy + 0.5) * bh / H)
        xs = [cx for cx in range(W) if a.getpixel((int(x0 + (cx + 0.5) * bw / W), ty)) > 127]
        out.append(24 if not xs else max(xs[0], W - 1 - xs[-1]))
    print(out)
    print("same as INSET:", out == INSET)


def main(argv):
    if not argv or argv[0] in ("-h", "--help"):
        print(__doc__)
        return 0
    cmd, rest = argv[0], argv[1:]
    if cmd == "encode":
        opts = {"fit": "cover", "bg": "black", "colors": MAX_COLORS}
        path = None
        i = 0
        while i < len(rest):
            if rest[i].startswith("--"):
                opts[rest[i][2:]] = rest[i + 1]
                i += 2
            else:
                path = rest[i]
                i += 1
        px, iw, ih = load_image(path)
        code, _, _, info = convert_image(px, iw, ih, opts["fit"], opts["bg"], int(opts["colors"]))
        print(code)
        sys.stderr.write("%d characters, %d colours, %d textures%s\n" % (info["length"], info["colors"], info["rects"],
                                                                         ", simplified" if info["simplified"] else ""))
        return 0
    if cmd == "decode":
        text = rest[0]
        if os.path.isfile(text):
            with open(text, encoding="utf-8") as f:
                text = f.read()
        idx, pal = decode(text)
        print("valid: %d colours, %d textures" % (len(pal), len(rects(idx))))
        return 0
    if cmd == "fixtures":
        write_fixtures()
        return 0
    if cmd == "site-assets":
        if not rest:
            print("site-assets needs the folder to write into")
            return 2
        site_assets(rest[0])
        return 0
    if cmd == "mask":
        measure_mask()
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
