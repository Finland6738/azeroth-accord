"""Generates the animated tour of the interface, docs/specs/mockups/tour.gif: the design previews of the main pages one after the other,
each under a title bar with its name and its place in the tour. Hard cuts: a cross-fade makes every frame different and the file several
times heavier. docs/curseforge/ gets the same file. After the tool of the same name of Azeroth Threatwarden (same owner, GPL-3.0).

Built only from the previews that tools/make_mockups.py writes (no browser), with Pillow and the fonts of the addon. Every frame keeps
the preview's own strip: design preview, not a screenshot (ADR 0019).

Usage:
    python -X utf8 tools/make_animation.py      after tools/make_mockups.py

tools/check_docs.py calls check(): every page of the tour has its preview, and the two GIFs exist.
"""
import os
import shutil

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PREVIEWS = os.path.join(ROOT, "docs", "specs", "mockups", "previews")
OUT = os.path.join(ROOT, "docs", "specs", "mockups", "tour.gif")
COPY = os.path.join(ROOT, "docs", "curseforge", "09-tour.gif")
FONT = os.path.join(ROOT, "AzerothAccord", "Media", "Fonts", "Outfit-SemiBold.ttf")

SCALE = 0.8          # a 1200 x 754 preview drawn at 960 x 603
BAR = 40             # the title bar above each preview
HOLD = 2600          # ms a page stays

# (preview, title in the bar)
TOUR = [
    ("side-menu-guild", "The Roster: your guild at a glance"),
    ("member-card", "The card of a member"),
    ("side-menu-recipes", "Recipes: who can craft it"),
    ("bank-requests", "Ask the guild bank for an item"),
    ("events-list", "The events of the guild"),
    ("events-lineup", "The line-up of a raid"),
    ("builds-talent-trees", "The builds your officers recommend"),
    ("reputation-group-map", "Who plays with whom"),
    ("side-menu-personal", "All your characters together"),
    ("roster-aurora", "The light theme, Aurora"),
    ("bank-requests-accord", "The theme Accord, in the colours of the logo"),
]
INK, DIM, BACK, ACCENT = (243, 238, 247), (154, 143, 171), (11, 6, 18), (252, 140, 70)


def frame(name, title, index):
    from PIL import Image, ImageDraw, ImageFont
    with Image.open(os.path.join(PREVIEWS, name + ".webp")) as shot:
        w, h = round(shot.width * SCALE), round(shot.height * SCALE)
        out = Image.new("RGB", (w, h + BAR), BACK)
        out.paste(shot.convert("RGB").resize((w, h), Image.LANCZOS), (0, BAR))
    draw = ImageDraw.Draw(out)
    draw.text((16, BAR // 2), title, font=ImageFont.truetype(FONT, 18), fill=INK, anchor="lm")
    for i in range(len(TOUR)):   # the place in the tour: a dot for each page, the current one in the accent
        x, r = w - 16 - (len(TOUR) - 1 - i) * 14, 4 if i == index else 3
        draw.ellipse((x - r, BAR // 2 - r, x + r, BAR // 2 + r), fill=ACCENT if i == index else DIM)
    return out


def check(problems):
    """Called by tools/check_docs.py (no Pillow needed)."""
    for name, _ in TOUR:
        if not os.path.isfile(os.path.join(PREVIEWS, name + ".webp")):
            problems.append(f"tools/make_animation.py: the tour shows {name}, which has no preview")
    for path in (OUT, COPY):
        if not os.path.isfile(path) or os.path.getsize(path) == 0:
            problems.append(f"{os.path.relpath(path, ROOT).replace(os.sep, '/')} is missing: run python -X utf8 tools/make_animation.py")


def main():
    from PIL import Image
    frames = [frame(name, title, i).quantize(colors=256, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE) for i, (name, title) in enumerate(TOUR)]
    os.makedirs(os.path.dirname(COPY), exist_ok=True)
    frames[0].save(OUT, save_all=True, append_images=frames[1:], duration=HOLD, loop=0, optimize=True, disposal=1)
    shutil.copyfile(OUT, COPY)
    print(f"tour.gif  {len(frames)} pages, {os.path.getsize(OUT) // 1024} KB")


if __name__ == "__main__":
    main()
