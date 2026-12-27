"""Generates the images of the CurseForge page of Azeroth Accord into docs/curseforge/: the project avatar, a wide header for the top of
the description and the gallery, with their index (README.md there: which file goes where, with which title and caption).

Every picture of the interface is a design preview (ADR 0019), drawn by the scenes of tools/make_mockups.py from the addon's own layout,
colours and texts, with invented data and original art only; each one says that it is not a screenshot, and so does its caption. Only the
avatar, the addon's own logo, carries no strip: it shows no interface. CurseForge takes PNG and JPEG, not WebP: the avatar is a PNG, the
rest are JPEG (quality 90, full colour resolution, so the small text stays sharp).
After the tool of the same name of Azeroth Threatwarden (same owner, GPL-3.0).

Usage:
    python -X utf8 tools/make_curseforge.py            all the files and the index
    python -X utf8 tools/make_curseforge.py --index    only the index (no browser needed)

Needs what tools/make_mockups.py needs (headless Chrome or Edge, Pillow). tools/check_docs.py calls check(), which needs neither: every
image of the list exists and the index is current. Uploading to CurseForge is the owner's job.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
ROOT = os.path.dirname(HERE)
OUT = os.path.join(ROOT, "docs", "curseforge")

FEATURE = (1920, 1080)    # 16:9, the size at which CurseForge shows a gallery image at its largest
HEADER = (1600, 400)      # a wide picture for the top of the description
AVATAR = 400              # the project avatar: square, at least 400 x 400
SCALE = 1.25              # a 1200 x 720 scene drawn at 1500 x 900, under its heading
HERO_SCALE = 1.6          # the overview, as wide as the image and without a heading
STRIP_TEXT = "Not a screenshot: drawn from the addon's own layout, colours and texts, with invented data."
CAPTION_TAIL = " Design preview, not a screenshot."

# (file, scene of tools/make_mockups.py, title on the image and on CurseForge, caption)
GALLERY = [
    ("01-overview.jpg", "side-menu-guild", "Your guild in one window",
     "The Roster with roles, ranks, professions and who runs Accord right now, the sections at the left and the pages of Guild beside them."),
    ("02-member-card.jpg", "member-card", "Every member on one card",
     "Professions, the other characters of the same account, contacts and likes: a click on a name in the Roster opens the card."),
    ("03-recipes.jpg", "side-menu-recipes", "Who can craft it?",
     "Every recipe the guild knows, by profession, with who can craft it, who is online, and a shopping list for the materials."),
    ("04-guild-bank.jpg", "bank-requests", "Ask the guild bank from anywhere",
     "What the bank holds, tab by tab, and a request to the officers in two clicks, without standing at the bank."),
    ("05-guild-events.jpg", "events-card", "Raids and runs with sign-ups",
     "Official events and runs of members: sign up with a role, see who comes, and let the officers make the line-up."),
    ("06-builds.jpg", "builds-talent-trees", "The builds your officers recommend",
     "Talent trees, equipment, stats and guides for each class, for raids, player versus player and levelling."),
    ("07-bonds.jpg", "reputation-group-map", "See who plays with whom",
     "Reputation shows how well the guild mixes: likes between players, a social index, and a map of who plays together."),
    ("08-characters.jpg", "side-menu-personal", "All your characters together",
     "Gold, bags, professions, timers, to-do lists and a diary of all your characters, on your own computer."),
]
HEADER_FILE, AVATAR_FILE = "00-header.jpg", "00-avatar.png"
HEADER_TITLE, HEADER_LINE = "Azeroth Accord", "Guild life on WoW Forever, in one window"
# the animated tour, made by tools/make_animation.py from the previews (listed here so that the index and check() know it)
TOUR_FILE, TOUR_TITLE = "09-tour.gif", "A tour of the interface"
TOUR_CAPTION = "The main pages one after the other: the Roster, a member card, recipes, the bank, events, builds, bonds, your characters and the themes."


def scenes():
    import make_mockups
    return {s[0]: s for s in make_mockups.all_scenes()}


def page(theme, size, body):
    w, h = size
    return (f'<!doctype html><html lang="en" data-theme="{theme}"><head><meta charset="utf-8"><title>CurseForge</title><link rel="stylesheet" href="{{CSS}}/accord.css"><style>'
            f'html, body {{ width: {w}px; height: {h}px; overflow: hidden; }} body {{ position: relative; background: var(--stage); }}'
            f'.stage {{ position: absolute; background: none; overflow: visible; transform-origin: 0 0; }}'
            f'.cfstrip {{ position: absolute; left: 0; right: 0; bottom: 0; height: 40px; display: flex; align-items: center; gap: 16px; padding: 0 28px; background: #000; '
            f'color: #bbb; font: 14px/1 "Segoe UI", sans-serif; }} .cfstrip b {{ color: #fff; letter-spacing: .14em; }}</style></head><body>{body}</body></html>')


def stage(scene, left, top, scale):
    import mockup_lib as lib
    _, _, build, lang, _ = scene
    lib.set_lang(lang)
    try:
        inner = build()
    finally:
        lib.set_lang("enUS")
    return f'<div class="stage" style="left:{left}px;top:{top}px;transform:scale({scale})">{inner}</div>'


def feature_html(scene, title, caption, hero=False):
    import mockup_lib as lib
    w, h = FEATURE
    strip = f'<div class="cfstrip"><b>DESIGN PREVIEW</b><span>{lib.esc(STRIP_TEXT)}</span></div>'
    if hero:   # the window has the addon's name in its title bar: no heading, drawn as wide as the image
        return page(scene[4], FEATURE, stage(scene, round((w - 1200 * HERO_SCALE) / 2), round((h - 40 - 720 * HERO_SCALE) / 2), HERO_SCALE) + strip)
    left = round((w - 1200 * SCALE) / 2)
    head = (f'<div style="position:absolute;left:{left}px;right:{left}px;top:32px;display:flex;align-items:flex-start;gap:24px;z-index:2">'
            f'<img src="{{ASSETS}}/logo-source.webp" alt="" style="width:60px;height:60px;border-radius:50%;flex:none"><div style="flex:1">'
            f'<div style="font:600 38px/1.1 var(--body)">{lib.esc(title)}</div><div style="margin-top:8px;font:400 20px/1.3 var(--body);color:var(--text-2)">{lib.esc(caption)}</div></div>'
            f'<div style="flex:none;font:700 15px/1 var(--display);letter-spacing:.12em;text-transform:uppercase;color:var(--text-2);padding-top:10px">{lib.esc(HEADER_TITLE)}</div></div>')
    return page(scene[4], FEATURE, stage(scene, left, h - 40 - 900, SCALE) + head + strip)


def header_html(scene):
    import mockup_lib as lib
    body = (stage(scene, 700, -60, 1.15) +
            '<div style="position:absolute;inset:0;background:linear-gradient(90deg, var(--bg) 40%, transparent 62%)"></div>'
            '<div style="position:absolute;left:64px;top:0;bottom:0;display:flex;align-items:center;gap:34px">'
            '<img src="{ASSETS}/logo-source.webp" alt="" style="width:170px;height:170px;border-radius:50%;box-shadow:0 0 60px var(--glow)"><div>'
            f'<div style="font:700 40px/1.15 var(--display);letter-spacing:.08em;text-transform:uppercase;color:var(--accent-text)">{lib.esc(HEADER_TITLE).replace(" ", "<br>")}</div>'
            f'<div style="margin-top:14px;font:400 21px/1.3 var(--body);color:var(--text-1);width:400px">{lib.esc(HEADER_LINE)}</div></div></div>'
            '<div style="position:absolute;right:0;bottom:0;padding:7px 14px;background:#000;font:600 11px/1 \'Segoe UI\',sans-serif;letter-spacing:.14em;color:#ddd">DESIGN PREVIEW · NOT A SCREENSHOT</div>')
    return page("nebula", HEADER, body)


def index_text():
    lines = ["# CurseForge images", "",
             "The images of the CurseForge page of Azeroth Accord, made by `python -X utf8 tools/make_curseforge.py` from the design previews of "
             "[`docs/specs/mockups/`](../specs/mockups/README.md): do not edit this file.", "",
             "> **Design previews, not screenshots** ([ADR 0019](../adr/0019-design-previews-original-art-invented-data.md)). They are drawn from the addon's own layout, colours and "
             "texts, with invented players, guild and items and original art only. Every image of the interface says so in its bottom strip, and every caption below ends with "
             "*Design preview, not a screenshot.* Keep that sentence when you paste the captions.", "",
             "The owner uploads them by hand in the project's settings on CurseForge ([RELEASING](../RELEASING.md#setting-up-curseforge-once)); the order of the files is the order of the gallery.", "",
             "| File | Where on CurseForge | Size | Title | Caption |", "|---|---|---|---|---|",
             f"| [{AVATAR_FILE}]({AVATAR_FILE}) | Project avatar (logo) | {AVATAR} × {AVATAR} PNG | — | — |",
             f"| [{HEADER_FILE}]({HEADER_FILE}) | Top of the description (an image in the text) | {HEADER[0]} × {HEADER[1]} JPEG | {HEADER_TITLE} | {HEADER_LINE}.{CAPTION_TAIL} |"]
    lines += [f"| [{file}]({file}) | Images (gallery) | {FEATURE[0]} × {FEATURE[1]} JPEG | {title} | {caption}{CAPTION_TAIL} |" for file, _, title, caption in GALLERY]
    lines += [f"| [{TOUR_FILE}]({TOUR_FILE}) | Images (gallery), or in the description | 960 × 643 GIF, animated | {TOUR_TITLE} | {TOUR_CAPTION}{CAPTION_TAIL} |", ""]
    return "\n".join(lines)


def files():
    return [AVATAR_FILE, HEADER_FILE] + [g[0] for g in GALLERY] + [TOUR_FILE]


def check(problems):
    """Called by tools/check_docs.py (no browser, no Pillow)."""
    try:
        known = scenes()
        for file, scene, _, _ in GALLERY:
            if scene not in known:
                problems.append(f"tools/make_curseforge.py: {file} uses the scene {scene}, which does not exist")
        for f in files():
            path = os.path.join(OUT, f)
            if not os.path.isfile(path) or os.path.getsize(path) == 0:
                problems.append(f"docs/curseforge/{f} is missing: run python -X utf8 tools/make_{'animation' if f == TOUR_FILE else 'curseforge'}.py")
        for f in sorted(os.listdir(OUT)) if os.path.isdir(OUT) else []:
            if f not in files() + ["README.md"]:
                problems.append(f"docs/curseforge/{f} is not made by tools/make_curseforge.py: delete it")
        readme = os.path.join(OUT, "README.md")
        if not os.path.isfile(readme) or open(readme, encoding="utf-8", newline="").read() != index_text():
            problems.append("docs/curseforge/README.md is out of date: run python -X utf8 tools/make_curseforge.py --index")
    except Exception as e:  # noqa: BLE001 - a broken generator is a problem to report, not a crash
        problems.append(f"tools/make_curseforge.py: the gallery does not build: {type(e).__name__}: {e}")


def main():
    os.makedirs(OUT, exist_ok=True)
    if "--index" not in sys.argv[1:]:
        import make_mockups as mm
        from concurrent.futures import ThreadPoolExecutor
        from PIL import Image
        known, chrome = scenes(), mm.find_browser()
        mm.write_css()
        with Image.open(os.path.join(ROOT, "assets", "logo-source.webp")) as logo:
            logo.convert("RGB").resize((AVATAR, AVATAR), Image.LANCZOS).save(os.path.join(OUT, AVATAR_FILE), "PNG", optimize=True)
        jobs = [([HEADER_FILE], [header_html(known["side-menu-guild"])], HEADER)]
        pages = [(g[0], feature_html(known[g[1]], g[2], g[3], hero=i == 0)) for i, g in enumerate(GALLERY)]
        for i in range(0, len(pages), 4):
            jobs.append(([p[0] for p in pages[i:i + 4]], [p[1] for p in pages[i:i + 4]], FEATURE))

        def draw(job):
            names, htmls, size = job
            for name, picture in zip(names, mm.shoot(chrome, htmls, *size)):
                picture.save(os.path.join(OUT, name), "JPEG", quality=90, subsampling=0, optimize=True, progressive=True)

        with ThreadPoolExecutor(mm.BROWSERS) as pool:
            list(pool.map(draw, jobs))
        for f in files():
            if os.path.isfile(os.path.join(OUT, f)):
                print(f"{f}  {os.path.getsize(os.path.join(OUT, f)) // 1024} KB")
    with open(os.path.join(OUT, "README.md"), "w", encoding="utf-8", newline="\n") as f:
        f.write(index_text())
    print(f"{len(files())} files, index written to docs/curseforge/README.md")


if __name__ == "__main__":
    main()
