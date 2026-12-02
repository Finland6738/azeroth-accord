"""The custom guild logo code (issue #401, SPEC-25 section 3.8): the reference encoder and decoder, format 2 (ACL2).

The web converter (the tool "Create guild emblem" of the author's site, repository Finland6738.github.io,
src/scripts/guild-logo.ts; its `npm run logo:check` compares it with this script's fixtures) and this script run the
same algorithm, step by step, with the same numbers; the addon only decodes and draws (AzerothAccord/Data/GuildLogo.lua).
The Lua tests decode codes this script wrote (Tests/fixtures/logo_codes.lua).

  The grid       scalable: W x height(W) cells over the shield box of Media/emblem_field.tga (x 21..107, y 8..124 of
                 128), W from MIN_W to MAX_W, height(W) = floor(W * 116 / 86 + 0.5), so the cells are square
                 (192 x 259 at most). The shield's shape is ROWS: for each of the 116 pixel rows of the box, the pixels
                 cut on each side. Cell (x, y) is inside when its centre's pixel row keeps its centre's column
                 (inside()); every other cell is empty (index 0).
  Sampling       the image is fitted into the box (cover: it fills the box and is cut; contain: it fits whole; center:
                 it fits whole in a box INNER of the shield's, lifted by LIFT of its height), and each cell averages
                 SAMPLES x SAMPLES points, each the nearest pixel laid over the chosen background (black or white).
  Colours        median cut to at most `colors` (MAX_COLORS = 255 at most); every cell takes the nearest palette colour;
                 the palette keeps only the colours used, in the order they first appear.
  The payload    version (2), W, n, n x (r, g, b), then (index, length 1..255) runs over the W x height(W) cells in
                 reading order (index 0 = empty, 1..n = palette), then the Adler-32 of everything before it (4 bytes,
                 big-endian). zlib (RFC 1950), Base64, and the prefix PREFIX: the code, at most MAX_CODE characters.
  Fitting        a code longer than MAX_CODE is made again with fewer colours (x 3/4, down to 16), then a narrower grid
                 (W - 16 each time) with the colours asked again, until it fits (convert()).
  Drawing        the addon draws one texture per rectangle (runs of one colour in a row joined with the same run below)
                 and never more cells than the screen has pixels: levels() and placed() are the same walk as the addon.

Usage (Python 3; Pillow only to read an image file):
  python -X utf8 tools/logo_code.py encode <image> [--fit contain|cover|center] [--bg black|white] [--width 192]
                                           [--colors 255]
  python -X utf8 tools/logo_code.py decode <code | file with the code>
  python -X utf8 tools/logo_code.py fixtures                 rewrites Tests/fixtures/logo_codes.lua from built-in samples
  python -X utf8 tools/logo_code.py site-assets <folder>     writes the converter's shield pictures (PNG) from
                                                             Media/emblem_*.tga into <folder>
  python -X utf8 tools/logo_code.py mask                     prints ROWS measured on Media/emblem_field.tga
"""
import base64
import math
import os
import sys
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VERSION = 2
PREFIX = "ACL2:"
MIN_W, MAX_W = 16, 192
MAX_COLORS = 255
MIN_COLORS = 16                    # convert() takes colours away down to this before it narrows the grid
MAX_CODE = 15000                   # characters (a REC or a whisper of Accord holds 16384 bytes, Net/Codec.lua)
SAMPLES = 4
BOX_W, BOX_H = 86, 116             # the shield box in the 128 px field texture
BOX = (21, 8, 86, 116)
INNER, LIFT = 0.72, 0.05           # the box of the fit "center"
MAX_DRAW = 3000                    # textures the addon draws for one logo at most (levels())
MIN_DRAW = 8                       # the narrowest grid the addon draws
BACKGROUNDS = {"black": (0, 0, 0), "white": (255, 255, 255)}
# For each pixel row of the box (0..115), the pixels cut on each side (44: the whole row is outside).
ROWS = [44, 44, 44, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2,
        2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 3, 2, 3, 3, 3, 3, 3, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 6, 6,
        6, 7, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 13, 14, 14, 15, 16, 17, 18, 19, 19, 20, 22, 23, 24, 25, 26, 28, 29, 30,
        32, 34, 35, 37, 39, 41, 44, 44, 44]
assert len(ROWS) == BOX_H


def height(w):
    return math.floor(w * BOX_H / BOX_W + 0.5)


def inside(x, y, w, h):
    """Whether cell (x, y) of a w x h grid is inside the shield."""
    cut = ROWS[math.floor((y + 0.5) * BOX_H / h)]
    tx = (x + 0.5) * BOX_W / w
    return cut <= tx <= BOX_W - cut


# ---------------------------------------------------------------------------------------------------------------------
# Sampling: an RGBA image (a flat list of (r, g, b, a) rows by rows) into the cells
# ---------------------------------------------------------------------------------------------------------------------
def sample(pixels, iw, ih, w, fit="contain", bg="black"):
    """Returns grid[y][x] = (r, g, b) inside the shield, None outside, for a grid w cells wide."""
    h = height(w)
    cell_w, cell_h = BOX_W / w, BOX_H / h
    br, bgc, bb = BACKGROUNDS[bg]
    if fit == "cover":
        k = max(BOX_W / iw, BOX_H / ih)
    elif fit == "center":
        k = min(BOX_W * INNER / iw, BOX_H * INNER / ih)
    else:
        k = min(BOX_W / iw, BOX_H / ih)
    ox, oy = (BOX_W - iw * k) / 2, (BOX_H - ih * k) / 2 - (BOX_H * LIFT if fit == "center" else 0)
    n = SAMPLES * SAMPLES
    grid = []
    for cy in range(h):
        row = []
        for cx in range(w):
            if not inside(cx, cy, w, h):
                row.append(None)
                continue
            sr = sg = sb = 0.0
            for j in range(SAMPLES):
                sy = math.floor(((cy + (j + 0.5) / SAMPLES) * cell_h - oy) / k)
                for i in range(SAMPLES):
                    sx = math.floor(((cx + (i + 0.5) / SAMPLES) * cell_w - ox) / k)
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
    spans = [max(_range(boxes[0]))]
    while len(boxes) < k:
        best, best_span = -1, 0
        for i, span in enumerate(spans):
            if span > best_span:
                best, best_span = i, span
        if best < 0:
            break
        rng = _range(boxes[best])
        ch = rng.index(max(rng))
        box = sorted(boxes[best], key=lambda c: (c[ch], c))
        mid = len(box) // 2
        boxes[best:best + 1] = [box[:mid], box[mid:]]
        spans[best:best + 1] = [max(_range(box[:mid])), max(_range(box[mid:]))]
    out = []
    for box in boxes:
        m = len(box)
        out.append(tuple(math.floor(sum(c[i] for c in box) / m + 0.5) for i in range(3)))
    return out


def quantize(grid, k):
    """Returns (idx grid with 0 outside and 1..n inside, palette list of n colours)."""
    colors = [c for row in grid for c in row if c is not None]
    pal = median_cut(colors, k)
    order, palette, idx, near = {}, [], [], {}
    for row in grid:
        out = []
        for c in row:
            if c is None:
                out.append(0)
                continue
            best = near.get(c)
            if best is None:
                best, bd = 0, None
                for i, p in enumerate(pal):
                    d = (c[0] - p[0]) ** 2 + (c[1] - p[1]) ** 2 + (c[2] - p[2]) ** 2
                    if bd is None or d < bd:
                        best, bd = i, d
                near[c] = best
            if best not in order:
                palette.append(pal[best])
                order[best] = len(palette)
            out.append(order[best])
        idx.append(out)
    return idx, palette


def rects(idx):
    """The rectangles of a grid: [x, y, w, h, index] (runs of a row joined with the same run below)."""
    out, open_ = [], {}
    w = len(idx[0])
    for y, row in enumerate(idx):
        now, x = {}, 0
        while x < w:
            v = row[x]
            if v == 0:
                x += 1
                continue
            x1 = x
            while x1 + 1 < w and row[x1 + 1] == v:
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
    """The index the field takes under a logo: the one most used by the first and last cell inside the shield of each
    row (the lowest on a tie); 0 when there is none."""
    h, w = len(idx), len(idx[0])
    count = {}
    for y in range(h):
        xs = [x for x in range(w) if inside(x, y, w, h)]
        if not xs:
            continue
        for v in {xs[0]: idx[y][xs[0]], xs[-1]: idx[y][xs[-1]]}.values():
            if v:
                count[v] = count.get(v, 0) + 1
    best, most = 0, 0
    for v in sorted(count):
        if count[v] > most:
            best, most = v, count[v]
    return best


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
    out = bytearray([VERSION, len(idx[0]), len(palette)])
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
    """The code, whatever its length (convert() keeps it within MAX_CODE)."""
    return PREFIX + base64.b64encode(zlib.compress(payload(idx, palette), 9)).decode("ascii")


def max_payload(w):
    return 3 + 3 * MAX_COLORS + 2 * w * height(w) + 4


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
    if len(raw) < 7 or len(raw) > max_payload(MAX_W):
        raise ValueError("size")
    body, s = raw[:-4], raw[-4:]
    if adler32(body) != int.from_bytes(s, "big"):
        raise ValueError("checksum")
    if body[0] != VERSION:
        raise ValueError("version")
    w = body[1]
    if not MIN_W <= w <= MAX_W:
        raise ValueError("size")
    h = height(w)
    n = body[2]
    if not 1 <= n <= MAX_COLORS or len(body) < 3 + 3 * n:
        raise ValueError("palette")
    pal = [tuple(body[3 + 3 * i:6 + 3 * i]) for i in range(n)]
    runs, flat = body[3 + 3 * n:], []
    if len(runs) % 2:
        raise ValueError("runs")
    for i in range(0, len(runs), 2):
        v, m = runs[i], runs[i + 1]
        if v > n:
            raise ValueError("index")
        if m == 0:
            raise ValueError("runs")
        flat += [v] * m
        if len(flat) > w * h:
            raise ValueError("runs")
    if len(flat) != w * h:
        raise ValueError("runs")
    idx = [flat[y * w:(y + 1) * w] for y in range(h)]
    for y in range(h):
        for x in range(w):
            if idx[y][x] != 0 and not inside(x, y, w, h):
                raise ValueError("outside")
    return idx, pal


def convert(pixels, iw, ih, fit="contain", bg="black", w=MAX_W, colors=MAX_COLORS):
    """The logo within MAX_CODE: returns (code, idx, palette, info); info = { width, colors, asked, simplified }."""
    w = max(MIN_W, min(MAX_W, int(w)))
    asked = max(2, min(MAX_COLORS, int(colors)))
    width = w
    while width >= MIN_W:
        grid = sample(pixels, iw, ih, width, fit, bg)
        k = asked
        while True:
            idx, pal = quantize(grid, k)
            code = encode(idx, pal)
            if len(code) <= MAX_CODE:
                return code, idx, pal, {"width": width, "colors": len(pal), "asked": asked,
                                        "simplified": width < w or k < asked}
            if k <= MIN_COLORS:
                break
            k = max(MIN_COLORS, k * 3 // 4)
        width -= 16
    raise ValueError("too detailed even at %d cells and %d colours" % (MIN_W, MIN_COLORS))


# ---------------------------------------------------------------------------------------------------------------------
# Drawing: the same walk as Data/GuildLogo.lua (Levels, Placed)
# ---------------------------------------------------------------------------------------------------------------------
def resample(idx, tw):
    """The grid tw cells wide drawn from idx: each cell takes the cell under its centre."""
    h, w = len(idx), len(idx[0])
    if tw >= w:
        return idx
    th = height(tw)
    return [[idx[math.floor((y + 0.5) * h / th)][math.floor((x + 0.5) * w / tw)] for x in range(tw)] for y in range(th)]


def level(idx, shield_px):
    """The grid the addon draws for a shield shield_px physical pixels wide: at most one cell a pixel, at most
    MAX_DRAW rectangles (15% narrower each time)."""
    w = len(idx[0])
    tw = max(MIN_DRAW, min(w, math.floor(shield_px)))
    while True:
        grid = resample(idx, tw)
        rs = rects(grid)
        if len(rs) <= MAX_DRAW or tw <= MIN_DRAW:
            return grid, rs
        tw = max(MIN_DRAW, math.floor(tw * 0.85))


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


# name, sample, fit, background, width asked, colours asked
SAMPLES_LIST = [("star_black", "star", "contain", "black", 64, 32), ("star_white", "star", "contain", "white", 64, 32),
                ("photo", "photo", "cover", "black", 96, 64), ("photo_few", "photo", "cover", "white", 48, 6),
                ("star_center", "star", "center", "black", 192, 255), ("photo_max", "photo", "cover", "black", 192, 255)]


def cells_sum(idx):
    return adler32(bytes(v for row in idx for v in row))


def write_fixtures():
    out = ["-- Codes written by tools/logo_code.py (fixtures): do not edit by hand, run the script again.",
           "-- Each entry: the code, the options asked (fit, bg, asked width and colours), what came out (width, colours,",
           "-- simplified), the palette (0xRRGGBB), the Adler-32 of the cells (one byte a cell, reading order), the",
           "-- rectangles of the whole grid, and the field colour.",
           "return {"]
    made = {"star": sample_star(), "photo": sample_photo()}
    for name, which, fit, bg, w, colors in SAMPLES_LIST:
        px, iw, ih = made[which]
        code, idx, pal, info = convert(px, iw, ih, fit, bg, w, colors)
        didx, dpal = decode(code)
        assert didx == idx and dpal == pal
        out.append("\t%s = { code = %s," % (name, lua_string(code)))
        out.append("\t\tfit = %s, bg = %s, ask = %d, askColors = %d, width = %d, colors = %d, simplified = %s," % (
            lua_string(fit), lua_string(bg), w, colors, info["width"], info["colors"],
            "true" if info["simplified"] else "false"))
        out.append("\t\tpalette = { %s }," % ", ".join("0x%02X%02X%02X" % c for c in pal))
        out.append("\t\tcells = %d, rects = %d, edge = %d }," % (cells_sum(idx), len(rects(idx)), edge(idx)))
        print("%-12s %3d x %-3d %5d chars, %3d colours, %4d textures%s" % (
            name, info["width"], height(info["width"]), len(code), info["colors"], len(rects(idx)),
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
    for ty in range(bh):
        xs = [px for px in range(bw) if a.getpixel((x0 + px, y0 + ty)) > 127]
        out.append(bw // 2 + 1 if not xs else max(xs[0], bw - 1 - xs[-1]))
    print(out)
    print("same as ROWS:", out == ROWS)


def main(argv):
    if not argv or argv[0] in ("-h", "--help"):
        print(__doc__)
        return 0
    cmd, rest = argv[0], argv[1:]
    if cmd == "encode":
        opts = {"fit": "contain", "bg": "black", "width": MAX_W, "colors": MAX_COLORS}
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
        code, idx, pal, info = convert(px, iw, ih, opts["fit"], opts["bg"], int(opts["width"]), int(opts["colors"]))
        print(code)
        sys.stderr.write("%d x %d cells, %d characters, %d colours, %d textures%s\n" % (
            info["width"], height(info["width"]), len(code), info["colors"], len(rects(idx)),
            ", simplified" if info["simplified"] else ""))
        return 0
    if cmd == "decode":
        text = rest[0]
        if os.path.isfile(text):
            with open(text, encoding="utf-8") as f:
                text = f.read()
        idx, pal = decode(text)
        print("valid: %d x %d cells, %d colours, %d textures" % (len(idx[0]), len(idx), len(pal), len(rects(idx))))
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
