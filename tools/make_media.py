"""Generates the textures of AzerothAccord/Media/ (M6.9, docs/specs/ui-style.md sections 3 and 7).

Adapted from FinlandDragonCreditPoints (tools/make_media.py), same owner, GPL-3.0 (ADR 0021).

Every shape is WHITE with an alpha channel: the addon tints it with the colour of a theme token (SetVertexColor), so no
file belongs to a theme. All files are 32-bit uncompressed TGA with power-of-two sizes.

  rr_fill_4/8/12/16/18/28  64x64  filled rounded rectangle, 9-slice (margin = radius); 4, 16 and 28 are the M3 shape
                                   scale of docs/specs/ui-style.md section 9.3 (M12.6)
  rr_ring_4/8/12/16/18/28  64x64  1 px ring of the same shape, 9-slice
  rr_fill_20, rr_ring_20    64x64  the full shape of a 40 pt control (ui-style.md section 9.6, M12.7)
  rr_ring2_4, rr_ring2_16   64x64  2 px rings: the focused field (M12.7), the on-screen notice
  shadow            128x128  blurred rounded rectangle for the soft shadow under windows and cards, 9-slice
  glow_s, glow_l    128x128  blurred rounded rectangle for the neon / amber glow (ADD blend), 9-slice
  pill              64x32    pill (half-circle ends), 9-slice on the left and right
  circle            64x64    filled circle
  circle_ring_32/40 64x64    ring of that circle, 1 point wide at 32 / 40 high: the ends of a segmented button (#440)
  blob_radial       128x128  radial fall-off for generated covers and soft spots
  logo_256, logo_64          the addon logo drawn for small sizes, from assets/logo-icon.jpg, without its margin
  logo_news_256              the same logo for the news window (issue #753, SPEC-04 section 11.9): the drawing opaque, and in the alpha
                             channel a circle that is whole up to 78 % of its radius and fades to nothing at its edge (a smoothstep),
                             so the window can draw it at 10 % behind the text, 540 points wide, with no square edge
  guild_finder_128, guild_finder_64
                             the Guild Finder artwork (assets/guild-finder-icon.webp, supplied by the owner, issue #529):
                             a tower with three banners, cut to a circle (soft edge) so that it reads at small sizes
  nebula_dark_256, nebula_light_256
                             the NEBULA guild logos for the credits (assets/nebula-logo-dark.png / -light.png, used with
                             the guild's permission): 256 wide, aspect ratio kept by padding with transparency

Usage: python -X utf8 tools/make_media.py [name ...]   (needs Pillow; rewrites the files, or only the named ones: `logo_news_256`;
the committed result is what ships)
The list of files and their slice margins is mirrored in AzerothAccord/UI/Assets.lua (M6.10), which
tools/check_addon.py compares with the folder. The icons are not made here: tools/make_icons.py builds their atlas from
Material Symbols (M13.6).
"""
import math
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "AzerothAccord", "Media")
SS = 4   # supersampling
# The square of assets/logo-icon.jpg (left, top, right, bottom) that the logo textures show: the picture without its empty
# margin, wide enough that a round mask cuts nothing that matters.
LOGO_CROP = (80, 27, 960, 907)


def white(mask):
    img = Image.new("RGBA", mask.size, (255, 255, 255, 0))
    img.putalpha(mask)
    return img


def rounded(size, radius, inset=0.0, ring=0.0):
    w, h = size
    big = Image.new("L", (w * SS, h * SS), 0)
    d = ImageDraw.Draw(big)
    box = [inset * SS, inset * SS, (w - inset) * SS - 1, (h - inset) * SS - 1]
    d.rounded_rectangle(box, radius=radius * SS, fill=255)
    if ring:
        inner = Image.new("L", big.size, 0)
        di = ImageDraw.Draw(inner)
        k = ring * SS
        di.rounded_rectangle([box[0] + k, box[1] + k, box[2] - k, box[3] - k], radius=max(0, (radius - ring)) * SS, fill=255)
        big = ImageChops.subtract(big, inner)
    return big.resize(size, Image.LANCZOS)


def blurred(size, radius, inset, blur):
    mask = rounded(size, radius, inset)
    return mask.filter(ImageFilter.GaussianBlur(blur))


def circle(size):
    big = Image.new("L", (size * SS, size * SS), 0)
    ImageDraw.Draw(big).ellipse([0, 0, size * SS - 1, size * SS - 1], fill=255)
    return big.resize((size, size), Image.LANCZOS)


def radial(size):
    img = Image.new("L", (size, size), 0)
    c = (size - 1) / 2
    px = img.load()
    for y in range(size):
        for x in range(size):
            d = (((x - c) ** 2 + (y - c) ** 2) ** 0.5) / c
            v = max(0.0, 1.0 - d)
            px[x, y] = int(255 * v * v * (3 - 2 * v))   # smoothstep
    return img


def round_cut(img, size):
    """`img` scaled to `size` and cut to a circle with a soft (supersampled) edge."""
    img = img.convert("RGBA").resize((size, size), Image.LANCZOS)
    big = size * SS
    mask = Image.new("L", (big, big), 0)
    ImageDraw.Draw(mask).ellipse((SS, SS, big - SS - 1, big - SS - 1), fill=255)
    mask = mask.resize((size, size), Image.LANCZOS)
    img.putalpha(ImageChops.multiply(img.getchannel("A"), mask))
    return img


NEWS_FEATHER = 0.78   # the part of the radius that stays whole: tools/mockup_news.py FEATHER, which measured the contrast with it


def news_logo(logo, size=256, feather=NEWS_FEATHER):
    """`logo` scaled to `size`, with a circle and its soft edge in the alpha channel: whole up to `feather` of the radius, then a
    smoothstep down to nothing at the edge. The same function as the contrast of tools/mockup_news.py (docs/specs/ui-style.md 9.20)."""
    img = logo.convert("RGBA").resize((size, size), Image.LANCZOS)
    alpha = Image.new("L", (size, size), 0)
    px = alpha.load()
    c = (size - 1) / 2
    for y in range(size):
        for x in range(size):
            r = math.hypot(x - c, y - c) / (size / 2)
            t = 1.0 if r <= feather else 0.0 if r >= 1 else (1 - r) / (1 - feather)
            px[x, y] = round(255 * t * t * (3 - 2 * t))
    img.putalpha(ImageChops.multiply(img.getchannel("A"), alpha))
    return img


def save(img, name):
    path = os.path.join(OUT, name + ".tga")
    img.save(path, compression=None)   # uncompressed 32-bit
    return path


def fit_width(img, width):
    """Scales to `width`, keeps the aspect ratio and pads with transparency up to the next power of two in height."""
    img = img.convert("RGBA")
    h = max(1, round(img.height * width / img.width))
    img = img.resize((width, h), Image.LANCZOS)
    tall = 1
    while tall < h:
        tall *= 2
    out = Image.new("RGBA", (width, tall), (0, 0, 0, 0))
    out.paste(img, (0, (tall - h) // 2))
    return out


def main(only=()):
    os.makedirs(OUT, exist_ok=True)
    made = []
    if only:
        logo = Image.open(os.path.join(ROOT, "assets", "logo-icon.jpg")).convert("RGBA")
        known = {"logo_news_256": lambda: news_logo(logo)}
        for name in only:
            if name not in known:
                print(f"Only {', '.join(known)} can be made on its own, not {name}.")
                return 1
            made.append(save(known[name](), name))
        for p in made:
            print(f"{os.path.relpath(p, ROOT)}: {os.path.getsize(p)} bytes")
        return 0
    for r in (4, 8, 12, 16, 18, 28):
        made.append(save(white(rounded((64, 64), r)), f"rr_fill_{r}"))
        made.append(save(white(rounded((64, 64), r, ring=1.0)), f"rr_ring_{r}"))
    made.append(save(white(rounded((64, 64), 20)), "rr_fill_20"))
    made.append(save(white(rounded((64, 64), 20, ring=1.0)), "rr_ring_20"))
    for r in (4, 16):
        made.append(save(white(rounded((64, 64), r, ring=2.0)), f"rr_ring2_{r}"))
    made.append(save(white(blurred((128, 128), 18, 40, 9)), "shadow"))
    made.append(save(white(blurred((128, 128), 14, 46, 5)), "glow_s"))
    made.append(save(white(blurred((128, 128), 20, 34, 12)), "glow_l"))
    made.append(save(white(rounded((64, 32), 16)), "pill"))
    made.append(save(white(circle(64)), "circle"))
    for h in (32, 40):   # a ring of 1 point on a control h points high
        made.append(save(white(rounded((64, 64), 32, ring=64 / h)), f"circle_ring_{h}"))
    made.append(save(white(radial(128)), "blob_radial"))
    logo = Image.open(os.path.join(ROOT, "assets", "logo-icon.jpg")).convert("RGBA")
    for size in (256, 64):
        made.append(save(logo.crop(LOGO_CROP).resize((size, size), Image.LANCZOS), f"logo_{size}"))
    made.append(save(news_logo(logo), "logo_news_256"))
    art = Image.open(os.path.join(ROOT, "assets", "guild-finder-icon.webp"))
    for size in (128, 64):
        made.append(save(round_cut(art, size), f"guild_finder_{size}"))
    for theme in ("dark", "light"):
        made.append(save(fit_width(Image.open(os.path.join(ROOT, "assets", f"nebula-logo-{theme}.png")), 256),
                         f"nebula_{theme}_256"))
    total = 0
    for p in made:
        n = os.path.getsize(p)
        total += n
        print(f"{os.path.relpath(p, ROOT)}: {n} bytes")
    print(f"total {total} bytes")
    return 0


if __name__ == "__main__":
    sys.exit(main(tuple(sys.argv[1:])))
