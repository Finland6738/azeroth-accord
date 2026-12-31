"""Builds the icon atlas of AzerothAccord/Media/ from Google's Material Symbols Rounded (M13.6, ui-style section 9.10)
and from the few glyphs of our own (OWN_GLYPHS), where Material Symbols has none.

Source: the official repository github.com/google/material-design-icons, licence Apache 2.0, at the one commit named
below (COMMIT). The tool downloads the variable font, its list of code points and the licence text into
tools/.cache/material-symbols/<commit>/ (git-ignored, never part of the addon) and refuses a file whose SHA-256 is not
the recorded one. The font is not shipped: only the glyphs the addon uses, rendered into the atlas.

Output, both committed and shipped:
  AzerothAccord/Media/symbols.tga          1024x1024, 32-bit uncompressed TGA, 48 px cells, 21 per row. White glyphs on a
                                           transparent ground: the theme tints them. The outlined cells come first
                                           (FILL 0), then the filled ones (FILL 1) of the icons that show an active state.
  AzerothAccord/Media/symbols-LICENSE.txt  the Apache 2.0 text of the source, which travels with the pictures

The lists below are the one place to add an icon: add its Material Symbols name to GLYPHS (and to FILLED when it shows
an active state), run the tool and mirror the lists in AzerothAccord/UI/Assets.lua. tools/check_addon.py compares the
two; it imports this file, so the top level needs nothing outside the standard library.

Our own glyphs (OWN_GLYPHS, GPL-3.0 as the rest of the addon; the owner's exception of 2026-11-30) are polygons on the
24-unit grid of the symbols. Their names go in GLYPHS and FILLED like any other.

Rendering: weight 400, grade 0, optical size 24 (the size the addon shows them at), drawn at 4x and reduced.

Usage: python -X utf8 tools/make_icons.py   (needs Pillow; a network only for the first run)
"""
import hashlib
import os
import sys
import urllib.parse
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MEDIA = os.path.join(ROOT, "AzerothAccord", "Media")
ATLAS_NAME, LICENSE_NAME = "symbols.tga", "symbols-LICENSE.txt"

REPOSITORY = "google/material-design-icons"
COMMIT = "10ecc14790612ca8fd164e3f4ffe9c16fc50d5b7"   # 2026-10-23
CACHE = os.path.join(ROOT, "tools", ".cache", "material-symbols", COMMIT)
FONT = "MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf"
CODEPOINTS = "MaterialSymbolsRounded[FILL,GRAD,opsz,wght].codepoints"
# cache name -> (path in the repository, SHA-256)
SOURCES = {
    FONT: ("variablefont/" + FONT, "7e74e36533ccee12c2b81e75bfcf3ccf123d3bb7e7e46d65d94445f23db0c97c"),
    CODEPOINTS: ("variablefont/" + CODEPOINTS, "a7404d9e5a1b63f496cf05ace45d386075886b5a7f123fba9f29527cb6006fde"),
    "LICENSE": ("LICENSE", "58d1e17ffe5109a7ae296caafcadfdbe6a7d176f0bc4ab01e12a689b0499d8bd"),
}

CELL, ATLAS_WIDTH, ATLAS_HEIGHT, SUPERSAMPLE = 48, 1024, 1024, 4
PER_ROW, ROWS = ATLAS_WIDTH // CELL, ATLAS_HEIGHT // CELL
WEIGHT, GRADE, OPTICAL_SIZE = 400, 0, 24

GRID = 24                 # the units of a glyph's square, as in Material Symbols
OUTLINE = 1.6             # the stroke of an outlined glyph of our own, in grid units (inside the shape)

# Our own glyphs: "shape" is the silhouette, "holes" are cut out of the filled one and stay solid in the outlined one. A
# glyph of "lines" is strokes with round ends, { points, width }: the same drawing filled and outlined.
OWN_GLYPHS = {
    # a dragon's head in profile, facing right: it stands for raids (owner, 2026-11-30)
    "dragon": {
        "shape": [(3.0, 21.5), (4.6, 16.2), (3.2, 13.8), (5.6, 13.2), (4.4, 10.2), (7.0, 10.0), (2.4, 3.2), (8.2, 6.2),
                  (9.0, 2.0), (11.6, 6.4), (14.4, 6.6), (17.2, 8.6), (21.6, 10.0), (22.2, 12.2), (20.2, 13.2),
                  (19.0, 12.4), (18.0, 13.8), (16.8, 12.6), (14.2, 13.2), (16.6, 15.6), (20.6, 15.2), (19.0, 17.8),
                  (14.6, 18.2), (11.8, 17.4), (11.0, 21.5)],
        "holes": [[(11.2, 9.0), (14.4, 9.4), (12.4, 10.8)]],
    },
    # a bow with an arrow on its string, aimed up to the right: ranged damage by the talents (owner, 2026-12-31)
    "bow": {
        "lines": [
            ([(5.0, 4.0), (7.6, 3.4), (10.2, 3.5), (12.8, 4.0), (15.1, 5.2), (17.2, 6.8), (18.8, 8.9), (20.0, 11.2),
              (20.5, 13.8), (20.6, 16.4), (20.0, 19.0)], 3.0),
            ([(5.0, 4.0), (20.0, 19.0)], 1.4),
            ([(3.4, 20.6), (21.2, 2.8)], 2.2),
            ([(16.8, 2.4), (21.6, 2.4), (21.6, 7.2)], 2.2),
        ],
    },
}

# Material Symbols names and the names of OWN_GLYPHS, in the order of the cells.
GLYPHS = [
    "chevron_right", "check", "close", "south_east", "skull", "shield", "swords", "star",
    "settings", "arrow_upward", "arrow_downward", "lock", "visibility", "fiber_manual_record", "add",
    "info", "warning", "search", "filter_alt", "content_copy", "delete", "edit", "calendar_month", "schedule", "person",
    "group", "crown", "paid", "refresh", "download", "upload",
    "notifications", "flag", "remove", "diamond", "shopping_bag", "menu_book", "link", "arrow_back",
    "favorite",
    # the destinations of the navigation rail (ui-style section 9.11, M13.7); swords and settings are above
    # (construction is also the Professions icon)
    "home", "groups", "group_add", "construction", "account_balance", "celebration", "shield_person",
    # the healer role (tank is shield, damage is swords), and the name "heal"
    "medical_services",
    # the Roster's column chooser
    "view_column",
    # the announcements (M14.2): a pinned one, and the empty page
    "push_pin", "campaign",
    # the MOTD history (M14.3): the empty page
    "history",
    # the polls (M14.4): the empty page
    "how_to_vote",
    # the guild builds (M15.7): the empty page and a talent the client gives no icon for
    "account_tree",
    # the group finder's "Fits my level" chip
    "person_check",
    # the on-screen notices (ui-style section 9.12): craft orders, auctions, the board, polls, bingo, quiz, Secret Santa
    "handyman", "gavel", "storefront", "ballot", "grid_view", "quiz", "redeem",
    # the usability and accessibility pass (2026-11-30): the rail and the rallies, the buttons, the page tabs, the
    # filter chips, the states, the card titles and the size setting
    "person_search", "location_on", "calendar_add_on", "save", "file_export", "upload_file", "select_all",
    "share", "chat", "person_add", "event_available", "help", "event_busy", "done_all",
    "delete_sweep", "manage_search", "open_in_new", "close_fullscreen", "checklist", "list", "school",
    "extension", "emoji_events", "add_circle", "explore", "list_alt", "shopping_cart", "trending_up",
    "volunteer_activism", "person_off", "pending_actions", "timeline", "hourglass_top", "tune", "sensors",
    "switch_account", "inventory_2", "error", "check_circle", "palette", "contacts", "database", "backup",
    "forum", "format_size", "expand_more",
    # the group finder, the owner's choice (2026-11-30): the finder, a group removed, a request refused
    "group_eye", "group_remove", "person_cancel",
    # the feedback button of the window and of the panel (owner, 2026-11-30)
    "bug_report",
    # the language button next to it (owner, 2026-12-02, M23.6b)
    "language",
    # the button of a notice that switches its kind off (SPEC-22 section 8)
    "notifications_off",
    # the badges of the likes (owner, 2026-11-30); the trophy and the crown are above
    "kid_star", "military_tech", "workspace_premium", "heart_broken",
    # the shopping list (owner, 2026-11-30): add to it, take out of it, empty it
    "add_shopping_cart", "remove_shopping_cart", "shopping_cart_off",
    # the raids: the rail's destination, the loot page and the boss kills of the Legacy (our own drawing)
    "dragon",
    # the playstyle Relaxed of Create group (owner, 2026-11-30); Learning and Competitive are school and emoji_events
    "local_cafe",
    # the Bank's side menu (owner, 2026-11-30): the officers' inbox, the requests and the log
    "inbox", "assignment", "receipt_long",
    # cancelling a bank request
    "cancel",
    # the Reputation's side menu (owner, 2026-11-30): the groups; likes, social and someone new are above
    "hub",
    # the ranks of the bank's requesters (owner, 2026-11-30)
    "eco", "back_hand", "savings", "money_bag",
    # the Builds destination (owner, 2026-11-30; SPEC-24 section 2.2): the rail and the pages Builds, Talent trees,
    # Equipment and Stats (Guides is school, above)
    "build", "park", "apparel", "analytics",
    # the bank's Donations (owner, 2026-12-01: the hand with the heart is the kudos')
    "send_money",
    # the Personal page Blacklist (M19.10, SPEC-10 Q181)
    "block",
    # the Personal page Over time (M19.11, SPEC-10 Q181)
    "show_chart",
    # the Security page and its lights (M21.5, SPEC-26 section 5.3): the page, red (octagon), malicious, not enough data
    "security", "report", "dangerous", "radio_button_unchecked",
    # the officers' Timeline (#376): a rank change and a public note change (joined, left and level reuse icons above)
    "swap_vert", "edit_note",
    # the profession tracker's lock (#419): unlocked, it can be dragged (locked is `lock`, above)
    "lock_open",
    # the new sync engine (M30.4): two versions of one record, the key of this computer
    "difference", "key",
    # what a member plays with, in the Roster's Addon column
    "sports_esports", "mouse",
    # the attendance of the guild events (M32.8, SPEC-30 §9.6): the officers' page, and who stood in
    "fact_check", "swap_horiz",
    # the templates and repeats of the guild events (M32.10, SPEC-30 §9.6): a repeat, and a template
    "event_repeat", "bookmark",
    # the month of the guild events (back one month) and the raid groups of a line-up (M32.12a)
    "chevron_left", "view_kanban",
    # the Roster's Addon column: up to date, not running now (#882)
    "power_settings_new",
    # the role icons by the talents (M40.1): the caster's wand, and the bow (our own drawing)
    "wand_stars", "bow",
]
# Also drawn filled (ui-style section 9.10: the chosen view, the switch that is on, the chosen filter): the rail's
# destinations, the icons of the view tabs, the heart, the dot, the three roles and the icons of the Groups pages
# (the kinds of a group, the marks of a quest).
FILLED = [
    "home", "groups", "swords", "group_add", "construction", "account_balance", "celebration", "shield_person",
    "settings",
    "notifications", "group", "favorite", "paid", "flag", "calendar_month", "schedule", "skull",
    "menu_book", "diamond", "crown", "star", "fiber_manual_record",
    "shield", "medical_services", "person_check",
    "shopping_bag", "info", "refresh",
    # the usability and accessibility pass (2026-11-30): the rail, the page tabs and the filter chips
    "person_search", "location_on", "campaign", "history", "checklist", "list", "school", "extension",
    "emoji_events", "add_circle", "explore", "list_alt", "handyman", "shopping_cart", "trending_up",
    "storefront", "account_tree", "ballot", "volunteer_activism", "grid_view", "quiz", "redeem", "visibility",
    "person_off", "pending_actions", "timeline", "hourglass_top", "tune", "share", "sensors", "switch_account",
    "inventory_2", "person",
    "group_eye", "group_remove", "person_cancel",
    # the badges of the likes
    "kid_star", "military_tech", "workspace_premium",
    # the raids
    "dragon",
    "local_cafe",
    # the Bank's side menu
    "inbox", "assignment", "receipt_long",
    # the Reputation's side menu, and the broken heart: every badge of the likes is filled
    "forum", "hub", "heart_broken",
    # the ranks of the bank's requesters (owner, 2026-11-30)
    "eco", "back_hand", "savings", "money_bag",
    # the Builds destination
    "build", "park", "apparel", "analytics",
    # the bank's Donations (owner, 2026-12-01: the hand with the heart is the kudos')
    "send_money",
    # the Personal page Blacklist (M19.10, SPEC-10 Q181)
    "block",
    # the Personal page Over time (M19.11, SPEC-10 Q181)
    "show_chart",
    # the Security page
    "security",
    # the officers' page To review and the page Key of Settings (M30.4)
    "difference", "key",
    # what a member plays with, in the Roster's Addon column
    "sports_esports", "mouse",
    # the officers' page Attendance (M32.8)
    "fact_check",
    # the role icons by the talents (M40.1)
    "wand_stars", "bow",
]
# What the code calls an icon -> the glyph that draws it (mirrored in UI/Assets.lua). A glyph's own name works too.
NAMES = {
    "chevron": "chevron_right", "check": "check", "cross": "close", "dashed": "south_east", "skull": "skull",
    "shield": "shield", "heal": "medical_services", "sword": "swords", "star": "star", "gear": "settings",
    "arrow_up": "arrow_upward", "arrow_down": "arrow_downward", "lock": "lock", "eye": "visibility",
    "dot": "fiber_manual_record", "plus": "add", "info": "info", "warn": "warning", "search": "search",
    "filter": "filter_alt", "copy": "content_copy", "trash": "delete", "edit": "edit", "calendar": "calendar_month",
    "clock": "schedule", "user": "person", "users": "group", "crown": "crown", "coin": "paid", "refresh": "refresh",
    "download": "download", "upload": "upload", "bell": "notifications", "flag": "flag", "minus": "remove",
    "gem": "diamond", "bag": "shopping_bag", "book": "menu_book", "link": "link", "arrow_left": "arrow_back",
    "heart": "favorite", "hammer": "construction",
    # the roles of a group member
    "role_tank": "shield", "role_damage": "swords", "role_healer": "medical_services",
    # two more by the talents, in the Roster and on the member card (M40.1)
    "role_caster": "wand_stars", "role_ranged": "bow",
    "columns": "view_column",
}


def cells():
    """[(glyph, filled)] in the order of the cells of the atlas."""
    return [(g, False) for g in GLYPHS] + [(g, True) for g in FILLED]


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def fetch(name):
    """The bytes of a source file, from the cache or from the repository at COMMIT; the SHA-256 must be the recorded one."""
    path_in_repo, want = SOURCES[name]
    cached = os.path.join(CACHE, name)
    if os.path.isfile(cached):
        with open(cached, "rb") as f:
            data = f.read()
        if sha256(data) == want:
            return data
    url = f"https://raw.githubusercontent.com/{REPOSITORY}/{COMMIT}/{urllib.parse.quote(path_in_repo)}"
    print(f"downloading {url}")
    request = urllib.request.Request(url, headers={"User-Agent": "make-icons"})
    with urllib.request.urlopen(request, timeout=300) as response:
        data = response.read()
    if sha256(data) != want:
        raise SystemExit(f"{name}: SHA-256 {sha256(data)} is not the recorded {want or '(none)'}")
    os.makedirs(CACHE, exist_ok=True)
    with open(cached, "wb") as f:
        f.write(data)
    return data


def code_points(text):
    return {name: int(code, 16) for name, code in (line.split() for line in text.splitlines() if line.strip())}


def load_font(path, size, filled):
    from PIL import ImageFont

    font = ImageFont.truetype(path, size)
    wanted = {b"Fill": 1 if filled else 0, b"Grade": GRADE, b"Optical Size": OPTICAL_SIZE, b"Weight": WEIGHT}
    names = [axis["name"] for axis in font.get_variation_axes()]
    unknown = [n for n in names if n not in wanted]
    if unknown:
        raise SystemExit(f"the font has axes the tool does not know: {unknown}")
    font.set_variation_by_axes([wanted[n] for n in names])
    return font


def draw_glyph(font, char):
    """One cell: the glyph's em square fills the cell (the 24-unit grid of the symbols, with its own margin)."""
    from PIL import Image, ImageDraw

    side = CELL * SUPERSAMPLE
    mask = Image.new("L", (side, side), 0)
    ImageDraw.Draw(mask).text((0, side), char, font=font, fill=255, anchor="ls")   # the em square sits on the baseline
    return mask.resize((CELL, CELL), Image.LANCZOS)


def draw_own(glyph, filled):
    """One cell of a glyph of OWN_GLYPHS: its lines, or the silhouette with its holes, or a stroke along its inside edge."""
    from PIL import Image, ImageChops, ImageDraw

    side = CELL * SUPERSAMPLE
    scale = side / GRID

    def scaled(polygon):
        return [(x * scale, y * scale) for x, y in polygon]

    if "lines" in OWN_GLYPHS[glyph]:
        mask = Image.new("L", (side, side), 0)
        pen = ImageDraw.Draw(mask)
        for points, width in OWN_GLYPHS[glyph]["lines"]:
            line, r = scaled(points), width * scale / 2
            pen.line(line, fill=255, width=round(2 * r))
            for x, y in line:
                pen.ellipse((x - r, y - r, x + r, y + r), fill=255)
        return mask.resize((CELL, CELL), Image.LANCZOS)
    shape = scaled(OWN_GLYPHS[glyph]["shape"])
    holes = [scaled(h) for h in OWN_GLYPHS[glyph]["holes"]]
    mask = Image.new("L", (side, side), 0)
    ImageDraw.Draw(mask).polygon(shape, fill=255)
    if not filled:
        # twice the stroke centred on the edge, with round joints, and of it only what lies inside the shape
        stroke = Image.new("L", (side, side), 0)
        pen = ImageDraw.Draw(stroke)
        r = OUTLINE * scale
        pen.line(shape + shape[:1], fill=255, width=round(2 * r))
        for x, y in shape:
            pen.ellipse((x - r, y - r, x + r, y + r), fill=255)
        mask = ImageChops.multiply(mask, stroke)
    for hole in holes:
        ImageDraw.Draw(mask).polygon(hole, fill=0 if filled else 255)
    return mask.resize((CELL, CELL), Image.LANCZOS)


def build(font_path, points):
    from PIL import Image

    todo = cells()
    if len(todo) > PER_ROW * ROWS:
        raise SystemExit(f"{len(todo)} cells do not fit a {ATLAS_WIDTH}x{ATLAS_HEIGHT} atlas of {CELL} px cells")
    missing = [g for g, _ in todo if g not in points and g not in OWN_GLYPHS]
    if missing:
        raise SystemExit(f"unknown Material Symbols names: {missing}")
    fonts = {filled: load_font(font_path, CELL * SUPERSAMPLE, filled) for filled in (False, True)}
    sheet = Image.new("L", (ATLAS_WIDTH, ATLAS_HEIGHT), 0)
    for i, (glyph, filled) in enumerate(todo):
        if glyph in OWN_GLYPHS:
            mask = draw_own(glyph, filled)
        else:
            mask = draw_glyph(fonts[filled], chr(points[glyph]))
        if not mask.getbbox():
            raise SystemExit(f"{glyph}: nothing was drawn")
        sheet.paste(mask, ((i % PER_ROW) * CELL, (i // PER_ROW) * CELL))
    atlas = Image.new("RGBA", sheet.size, (255, 255, 255, 0))
    atlas.putalpha(sheet)
    return atlas


def main():
    unknown = [g for g in FILLED if g not in GLYPHS] + [g for g in NAMES.values() if g not in GLYPHS]
    if unknown:
        raise SystemExit(f"FILLED or NAMES use glyphs that are not in GLYPHS: {unknown}")
    fetch(FONT)
    points = code_points(fetch(CODEPOINTS).decode("utf-8"))
    licence = fetch("LICENSE").decode("utf-8").replace("\r\n", "\n")
    os.makedirs(MEDIA, exist_ok=True)
    atlas_path = os.path.join(MEDIA, ATLAS_NAME)
    build(os.path.join(CACHE, FONT), points).save(atlas_path, compression=None)   # uncompressed 32-bit
    with open(os.path.join(MEDIA, LICENSE_NAME), "w", encoding="utf-8", newline="\n") as f:
        f.write(licence)
    print(f"{os.path.relpath(atlas_path, ROOT)}: {os.path.getsize(atlas_path)} bytes, "
          f"{len(GLYPHS)} outlined and {len(FILLED)} filled glyphs")
    return 0


if __name__ == "__main__":
    sys.exit(main())
