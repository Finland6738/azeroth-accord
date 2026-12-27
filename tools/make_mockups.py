"""Generates the design-preview images of the whole interface into docs/specs/mockups/previews/ (one image per case).

Adapted from Azeroth Guild Finder (tools/make_mockups.py), same owner, GPL-3.0 (ADR 0018), and, for the look (M6.16), from the
mockup tools of Finland Dragon Credit Points (ADR 0021). Every image is drawn from the addon's own layout and texts (UI/*.lua,
Locale/enUS.lua and itIT.lua) in the new look of the widget kit (docs/specs/ui-style.md; the style sheet is
docs/specs/mockups/html/accord.css, written from tools/mockup_lib.py): Nebula for most, a few in Aurora and Accord. Original art
only (CSS shapes and inline SVG; the pictures are the addon's logo and the NEBULA logos of assets/; the fonts are the addon's
own; nothing loaded from the network) and invented characters, guild and items. They are not taken from the game, so each image carries
a "Design preview" strip at the bottom. The images of the CurseForge page and the animation are made from them: tools/make_curseforge.py
and tools/make_animation.py.

Usage:
    python -X utf8 tools/make_mockups.py              all images
    python -X utf8 tools/make_mockups.py bank         only the images whose name contains the text
    python -X utf8 tools/make_mockups.py --index      only rewrite docs/specs/mockups/previews/README.md (no browser needed)
    python -X utf8 tools/make_mockups.py --html       write the pages next to the images (for looking at them in a browser)
    python -X utf8 tools/make_mockups.py --spec       write the style sheet and the annotated pages of docs/specs/mockups/html/ (then bash docs/specs/mockups/render.sh)

Needs headless Chrome or Edge (the CHROME environment variable overrides the search) and Pillow (it writes the WebP files).
The scenes are in tools/mockup_scenes.py, tools/mockup_scenes2.py, tools/mockup_builds.py, tools/mockup_engine.py, tools/mockup_events.py, tools/mockup_sidemenu.py, tools/mockup_news.py, tools/mockup_blacklist.py and tools/mockup_auctions.py, the building blocks in tools/mockup_lib.py.
"""
import base64
import hashlib
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import zlib
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
ROOT = os.path.dirname(HERE)
CSS_DIR = os.path.join(ROOT, "docs", "specs", "mockups", "html")
OUT = os.path.join(ROOT, "docs", "specs", "mockups", "previews")
W, H, STRIP = 1200, 720, 34
BROWSERS, SHEET = 3, 6   # how many browsers draw at the same time, and how many pages each one draws in one start

STRIPS = {
    "enUS": ("DESIGN PREVIEW", "Not a screenshot: invented data"),
    "itIT": ("ANTEPRIMA DI PROGETTO", "Non è uno screenshot: dati inventati"),
}


def page(name, caption, body, lang="enUS", theme="nebula"):
    label, note = STRIPS[lang]
    return f"""<!doctype html><html lang="{lang[:2]}" data-theme="{theme}"><head><meta charset="utf-8"><title>{name}</title>
<link rel="stylesheet" href="{{CSS}}/accord.css"></head>
<body><div class="stage">{body}</div>
<div class="dp"><b>{label}</b><span class="cap">{caption}</span><span class="r">{note}</span></div></body></html>"""


ASSETS_URL = "file:///" + os.path.join(ROOT, "assets").replace("\\", "/")


def find_browser():
    pf, pf86 = os.environ.get("ProgramFiles", ""), os.environ.get("ProgramFiles(x86)", "")
    for p in [os.environ.get("CHROME", ""), os.path.join(pf, "Google", "Chrome", "Application", "chrome.exe"),
              os.path.join(pf86, "Google", "Chrome", "Application", "chrome.exe"), os.path.join(pf86, "Microsoft", "Edge", "Application", "msedge.exe"),
              os.path.join(pf, "Microsoft", "Edge", "Application", "msedge.exe"), "/usr/bin/google-chrome", "/usr/bin/chromium", "/usr/bin/chromium-browser",
              "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"]:
        if p and os.path.exists(p):
            return p
    for n in ("google-chrome", "chromium", "chrome", "msedge"):
        if shutil.which(n):
            return shutil.which(n)
    sys.exit("No Chrome or Edge found: set the CHROME environment variable to its path.")


def all_scenes():
    """Every scene, in the order of the index: each file registers its own when it is read."""
    import mockup_scenes2  # noqa: F401  (after those of part 1, which it reads)
    import mockup_builds  # noqa: F401  (the Builds destination, SPEC-24 §14)
    import mockup_engine  # noqa: F401  (the new sync engine: SPEC-29, M30.4)
    import mockup_events  # noqa: F401  (the guild events: SPEC-30, M32)
    import mockup_sidemenu  # noqa: F401  (the menu of pages: ui-style §9.11.1, issue #755)
    import mockup_news  # noqa: F401  (the news window: SPEC-04 §11, issue #753)
    import mockup_blacklist  # noqa: F401  (the shared blacklist: SPEC-31, issue #751)
    import mockup_auctions  # noqa: F401  (the Auction house page: SPEC-32 §11, M35.6)
    from mockup_scenes import SCENES
    return SCENES


def shoot(chrome, pages, width=W, height=H + STRIP):
    """Draws `pages` (HTML documents of one size) in one start of a headless browser, one under the other, and returns them as pictures. The
    browser has a profile of its own, so several can run at the same time."""
    from PIL import Image
    folder = tempfile.mkdtemp(prefix="accord-shot-")
    try:
        frames = ""
        for i, html in enumerate(pages):
            with open(os.path.join(folder, f"{i}.html"), "w", encoding="utf-8", newline="\n") as f:
                f.write(html.replace("{CSS}", "file:///" + CSS_DIR.replace("\\", "/")).replace("{ASSETS}", ASSETS_URL))
            frames += f'<iframe src="{i}.html" scrolling="no" style="display:block;border:0;width:{width}px;height:{height}px"></iframe>'
        with open(os.path.join(folder, "sheet.html"), "w", encoding="utf-8", newline="\n") as f:
            f.write(f'<!doctype html><meta charset="utf-8"><body style="margin:0">{frames}')
        png = os.path.join(folder, "sheet.png")
        subprocess.run([chrome, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1", "--allow-file-access-from-files", "--no-first-run",
                        "--user-data-dir=" + os.path.join(folder, "profile"), f"--window-size={width},{height * len(pages)}", "--virtual-time-budget=4000", f"--screenshot={png}",
                        "file:///" + os.path.join(folder, "sheet.html").replace("\\", "/")], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=True, timeout=120)
        with Image.open(png) as sheet:
            return [sheet.convert("RGB").crop((0, i * height, width, (i + 1) * height)) for i in range(len(pages))]
    finally:
        shutil.rmtree(folder, ignore_errors=True)


GROUP_ORDER = ["The Accord tab", "Roster and member card", "Professions", "Reputation", "Guild bank", "Builds", "New sync engine", "Guild events", "The menu of pages", "The news window", "Shared blacklist", "Auction house (off until it is switched on)", "Settings, Info and diagnostics", "Other themes", "Italian interface"]


def group_of(name):
    if name.endswith(("-aurora", "-accord")):
        return "Other themes"
    for pre, g in [("accord-", "The Accord tab"), ("window-", "The Accord tab"), ("roster", "Roster and member card"), ("member-", "Roster and member card"),
                   ("professions", "Professions"), ("recipes", "Professions"), ("reputation", "Reputation"), ("bank", "Guild bank"), ("builds-", "Builds"), ("sync-", "New sync engine"), ("events-", "Guild events"), ("side-menu-", "The menu of pages"), ("news-", "The news window"), ("blacklist-", "Shared blacklist"), ("auctions", "Auction house (off until it is switched on)"),
                   ("settings", "Settings, Info and diagnostics"), ("about", "Settings, Info and diagnostics"), ("diagnostics", "Settings, Info and diagnostics"), ("notices", "Guild bank"),
                   ("it-", "Italian interface")]:
        if name.startswith(pre):
            return g
    return "Other"


def write_index(rows):
    lines = ["# Interface previews", "",
             "One image for each main view of the Azeroth Accord interface, so you can see what the addon looks like before you install it.", "",
             "> **Design previews, not screenshots.** They are drawn from the addon's own layout and texts (`UI/*.lua`, `Locale/enUS.lua`, `Locale/itIT.lua`) "
             "in the new look of the interface (the widget kit and the theme: Nebula, the default, and a few in Aurora and Accord), with original art "
             "(CSS shapes, the addon's logo and the fonts it ships: no game screenshot, icon or texture is used) and invented "
             "characters, guild and items. They are not taken from the game, so the real window may differ in small details "
             "(fonts, textures, exact spacing). Every image says so in its bottom strip.", "",
             "The images are generated by `tools/make_mockups.py` (`python -X utf8 tools/make_mockups.py`): rerun it after a change of the interface. "
             "The scenes are in `tools/mockup_scenes.py`, `tools/mockup_scenes2.py`, `tools/mockup_builds.py`, `tools/mockup_engine.py`, `tools/mockup_events.py` (the guild events), `tools/mockup_sidemenu.py` (the menu of pages), `tools/mockup_news.py` (the news window), `tools/mockup_blacklist.py` (the shared blacklist) and `tools/mockup_auctions.py` (the Auction house page); the design system and the annotated screens are in "
             "[`../html/`](../html/) and [`../img/`](../img/); [`../compare/`](../compare/README.md) puts them beside the previews of Finland Dragon Credit Points.", ""]
    groups = {}
    for name, cap in rows:
        groups.setdefault(group_of(name), []).append((name, cap))
    for title in GROUP_ORDER:
        items = groups.get(title)
        if not items:
            continue
        lines += [f"## {title}", "", "| Preview | What it shows |", "|---|---|"]
        for name, cap in items:
            lines.append(f"| [![{cap}]({name}.webp)]({name}.webp) | **{name}**<br>{cap} |")
        lines.append("")
    with open(os.path.join(OUT, "README.md"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))


def render_scene(scene):
    import mockup_lib
    name, caption, fn, lang, theme = scene
    mockup_lib.set_lang(lang)
    try:
        return page(name, caption, fn(), lang, theme)
    finally:
        mockup_lib.set_lang("enUS")


def write_css():
    """The style sheet every page reads: written before anything is drawn, so a picture never comes from an old one."""
    import mockup_lib
    with open(os.path.join(CSS_DIR, "accord.css"), "w", encoding="utf-8", newline="\n") as f:
        f.write(mockup_lib.css())


def write_spec_pages():
    import mockup_spec
    folder = os.path.join(ROOT, "docs", "specs", "mockups", "html")
    for name, html in mockup_spec.pages().items():
        with open(os.path.join(folder, name + ".html"), "w", encoding="utf-8", newline="\n") as f:
            f.write(html)
        print(f"{name}.html")


def comparable(html):
    """The page with every embedded PNG replaced by a hash of its header and pixels: the compressed bytes differ between
    zlib and zlib-ng (the Python of Windows from 3.14, the Python of CI), the picture does not."""
    def pixels(match):
        data, at, head, body = base64.b64decode(match.group(1)), 8, b"", b""
        while at < len(data):
            size, kind = struct.unpack_from(">I4s", data, at)
            if kind == b"IHDR":
                head = data[at + 8:at + 8 + size]
            elif kind == b"IDAT":
                body += data[at + 8:at + 8 + size]
            at += 12 + size
        return "data:image/png;pixels," + hashlib.sha256(head + zlib.decompress(body)).hexdigest()

    return re.sub(r"data:image/png;base64,([A-Za-z0-9+/=]+)", pixels, html)


def check(problems):
    """Called by tools/check_docs.py (no browser): every scene builds from the addon's locale tables (a key that was renamed
    or removed breaks the preview that uses it) and has its image, and the annotated pages build too."""
    try:
        SCENES = all_scenes()
        import mockup_spec
        import mockup_lib
        names = [s[0] for s in SCENES]
        if len(names) != len(set(names)):
            problems.append("tools/make_mockups.py: two scenes have the same name")
        css_file = os.path.join(CSS_DIR, "accord.css")
        if not os.path.isfile(css_file) or open(css_file, encoding="utf-8", newline="").read() != mockup_lib.css():
            problems.append("docs/specs/mockups/html/accord.css is out of date: run python -X utf8 tools/make_mockups.py --spec")
        known = {s[0] + ".webp" for s in SCENES} | {"README.md"}
        for f in sorted(os.listdir(OUT)):
            if f not in known:
                problems.append(f"docs/specs/mockups/previews/{f} is not made by tools/make_mockups.py (an obsolete file: delete it)")
        for scene in SCENES:
            html = render_scene(scene)
            if len(html) < 2000:
                problems.append(f"tools/make_mockups.py: the scene {scene[0]} is almost empty")
            if not os.path.isfile(os.path.join(OUT, scene[0] + ".webp")):
                problems.append(f"docs/specs/mockups/previews/{scene[0]}.webp is missing: run python -X utf8 tools/make_mockups.py")
        if not os.path.isfile(os.path.join(ROOT, "docs", "specs", "mockups", "compare", "accord-vs-fdcp.webp")):
            problems.append("docs/specs/mockups/compare/accord-vs-fdcp.webp is missing: run python tools/make_compare.py (it needs ../finland-dragon-credit-points)")
        for name, html in mockup_spec.pages().items():
            on_disk = os.path.join(CSS_DIR, name + ".html")
            if not os.path.isfile(on_disk) or comparable(open(on_disk, encoding="utf-8", newline="").read()) != comparable(html):
                problems.append(f"docs/specs/mockups/html/{name}.html is out of date: run python -X utf8 tools/make_mockups.py --spec")
            if not os.path.isfile(os.path.join(ROOT, "docs", "specs", "mockups", "img", name + ".webp")):
                problems.append(f"docs/specs/mockups/img/{name}.webp is missing: run bash docs/specs/mockups/render.sh")
    except Exception as e:  # noqa: BLE001 - a broken generator is a problem to report, not a crash
        problems.append(f"tools/make_mockups.py: the scenes do not build: {type(e).__name__}: {e}")


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    scenes = all_scenes()
    write_css()
    if "--spec" in sys.argv:
        write_spec_pages()
        return
    names = [s[0] for s in scenes]
    assert len(names) == len(set(names)), "duplicate scene names"
    os.makedirs(OUT, exist_ok=True)
    only = args[0] if args else ""
    chosen = [] if "--index" in sys.argv else [s for s in scenes if only in s[0]]
    # the pages one after the other (the language of the texts is one for the whole program), then the browsers side by side
    pages = [(s[0], render_scene(s)) for s in chosen]
    if "--html" in sys.argv:
        for name, html in pages:
            with open(os.path.join(OUT, name + ".html"), "w", encoding="utf-8", newline="\n") as f:
                f.write(html.replace("{CSS}", "../html").replace("{ASSETS}", "../../../../assets"))
            print(f"{name}.html")
    elif pages:
        chrome = find_browser()

        def draw(sheet):
            for (name, _), picture in zip(sheet, shoot(chrome, [html for _, html in sheet])):
                webp = os.path.join(OUT, name + ".webp")
                picture.save(webp, "WEBP", quality=80, method=6)   # lossy: flat dark panels and text stay sharp at a few tens of KB
                print(f"{name}.webp  {os.path.getsize(webp) // 1024} KB", flush=True)

        with ThreadPoolExecutor(BROWSERS) as pool:
            list(pool.map(draw, [pages[i:i + SHEET] for i in range(0, len(pages), SHEET)]))
    write_index([(n, c) for n, c, _, _, _ in scenes])
    print(f"{len(scenes)} scenes, index written to docs/specs/mockups/previews/README.md")


if __name__ == "__main__":
    main()
