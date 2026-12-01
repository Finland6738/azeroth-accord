"""The design previews of the Builds destination (M18 extra, SPEC-24 §14): the Talent trees and the Equipment pages, in the new
look. Registered after the scenes of part 2 (tools/mockup_scenes2.py). Original art (CSS gradients and inline SVG: in the game
the trees' background art, the talent, class and item icons and the tooltips come from the client at run time) and invented
data: the trees, the talents, the items and the guild. The texts the addon already has come from its locale tables; the texts
of the new pages (the tabs, the point bar, the slots) are the ones SPEC-24 proposes, written here until M18.8-M18.10 add
their locale keys."""
from mockup_lib import *  # noqa: F401,F403
import mockup_lib as lib
from mockup_scenes import scene
from mockup_scenes2 import symbol, QUALITY_COLOR

# A wrench of our own for the destination (the addon draws the Material Symbol `build`).
_WRENCH = ('<path d="M14.5 4a4.5 4.5 0 0 0-4.2 6.1L4.6 15.8a1.6 1.6 0 0 0 0 2.3l1.3 1.3a1.6 1.6 0 0 0 2.3 0l5.7-5.7A4.5 4.5 0 0 0 20 9.5'
           'l-2.6 2.6-2.8-.6-.6-2.8L16.6 6a4.5 4.5 0 0 0-2.1-2z" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linejoin="round"/>')
PAGES = [("build", "Builds"), ("talents", "Talent trees"), ("gear", "Equipment"), ("stats", "Stats"), ("guides", "Guides")]
CONTENTS = [("raid", T("BUILDS_CTX_RAID")), ("pvp", T("BUILDS_CTX_PVP")), ("level", "Questing")]


def rail_builds():
    """The rail with the tenth destination after Community (Personal stays off, as it ships)."""
    out, y = "", 8
    for d, _ in lib.DESTS:
        if d == "officers":
            continue
        if d == "settings":
            out += f'<div class="ri" style="bottom:8px"><svg viewBox="0 0 24 24">{lib._RAIL_SVG[d]}</svg></div>'
            continue
        out += f'<div class="ri" style="top:{y}px"><svg viewBox="0 0 24 24">{lib._RAIL_SVG[d]}</svg></div>'
        y += 56
        if d == "community":
            out += f'<div class="ri on" style="top:{y}px"><svg viewBox="0 0 24 24">{_WRENCH}</svg></div>'
            y += 56
    return f'<div class="rail">{out}</div>'


def builds_window(page, body):
    """The standalone window on a page of the Builds destination: the row has the destination's name and its five tabs."""
    tabs = '<div class="dest">Builds</div>' + "".join(f'<div class="tab{" on" if p == page else ""}">{esc(label)}</div>' for p, label in PAGES)
    top = (f'<div class="tbar">{logo(30)}<span class="ttl">{esc(T("WINDOW_TITLE"))}</span><span class="sub">{esc(status_text(9, 2))}</span><span class="grow"></span>'
           f'{btn(T("POP_IN"), "text", dense=True)}<span class="xbtn">{lib._X}</span></div>')
    wide = "<style>.win { left: 20px; top: 20px; width: 1160px; height: 680px; }</style>"
    return (f'{wide}<div class="win">{top}<div class="inner"><div class="pn">{rail_builds()}<div class="tabbar">{tabs}</div>'
            f'<div class="pbody" style="bottom:16px"><div class="rel">{body}</div></div></div></div></div>')


CLASS_COUNTS = {"WARRIOR": 7, "PALADIN": 5, "HUNTER": 3, "ROGUE": 4, "PRIEST": 6, "SHAMAN": 2, "MAGE": 5, "WARLOCK": 0, "DRUID": 6}


def class_menu(on):
    """The class list (Widgets.SideMenu, 188 wide): in the game the class icons come from the client; here a class square."""
    rows = ""
    for c in ["WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"]:
        sel, n = c == on, CLASS_COUNTS[c]
        paint = "background:var(--secondary-container)" if sel else ""
        label = color_of(c) if n else "var(--text-3)"
        icon = (f'<span style="flex:none;width:22px;height:22px;border-radius:50%;background:radial-gradient(circle at 35% 30%, {color_of(c)}, '
                f'color-mix(in srgb, {color_of(c)} 35%, #000));opacity:{1 if n else .4}"></span>')
        rows += (f'<div style="display:flex;align-items:center;gap:12px;height:40px;margin-bottom:6px;padding:0 12px 0 10px;border-radius:20px;'
                 f'font:500 14px/1 var(--body);{paint}">{icon}<span style="color:{label}">{esc(class_name(c))}</span>'
                 f'<span class="mono small" style="margin-left:auto;color:var(--text-3)">{n}</span></div>')
    return f'<div class="card" style="position:absolute;left:0;top:0;bottom:0;width:188px;padding:8px;box-sizing:border-box">{rows}</div>'


def chips(content, specs, spec_on):
    out = "".join(chip(label, "sel" if key == content else "") + " " for key, label in CONTENTS)
    out += '<span style="display:inline-block;width:1px;height:24px;background:var(--border);margin:0 10px;vertical-align:middle"></span>'
    out += "".join(chip(T("SPEC_" + s), "sel" if s == spec_on else "") + " " for s in specs)
    return f'<div style="display:flex;align-items:center;gap:6px;flex-wrap:nowrap">{out}</div>'


def card(inner):
    return f'<div class="card" style="position:absolute;left:200px;right:0;top:0;bottom:0;padding:14px 16px;overflow:hidden">{inner}</div>'


# =====================================================================================================================
# Talent trees
# =====================================================================================================================
# Three invented trees: (row, column, highest rank, rank in this build, the (row, column) it needs or None). 36 + 0 + 15 points.
TREES = [
    ("BALANCE", ("#2f5a3a", "#0e1d12"), [
        (1, 1, 5, 5, None), (1, 2, 5, 5, None), (1, 3, 3, 3, None),
        (2, 1, 2, 2, None), (2, 2, 3, 2, None), (2, 4, 2, 2, None),
        (3, 1, 1, 0, None), (3, 2, 1, 1, (2, 2)), (3, 3, 3, 1, None),
        (4, 2, 5, 5, (3, 2)), (4, 3, 3, 0, None),
        (5, 1, 2, 0, None), (5, 2, 1, 1, None), (5, 3, 3, 3, None),
        (6, 2, 5, 5, (5, 2)),
        (7, 2, 1, 1, (6, 2)),
    ]),
    ("FERAL", ("#5a3a22", "#1d120a"), [
        (1, 2, 5, 0, None), (1, 3, 5, 0, None),
        (2, 1, 3, 0, None), (2, 2, 2, 0, None), (2, 3, 3, 0, None),
        (3, 1, 2, 0, None), (3, 2, 3, 0, None), (3, 3, 1, 0, None), (3, 4, 2, 0, None),
        (4, 2, 3, 0, None), (4, 3, 2, 0, None),
        (5, 1, 2, 0, None), (5, 3, 3, 0, (4, 3)),
        (6, 2, 5, 0, None), (6, 3, 2, 0, None),
        (7, 2, 1, 0, (6, 2)),
    ]),
    ("RESTORATION", ("#1f4a52", "#0a1a1d"), [
        (1, 2, 5, 5, None), (1, 3, 5, 5, None),
        (2, 1, 3, 0, None), (2, 2, 3, 0, None), (2, 3, 1, 0, None),
        (3, 1, 3, 3, None), (3, 3, 2, 0, None), (3, 4, 2, 0, None),
        (4, 1, 3, 0, None), (4, 2, 3, 1, (3, 1)), (4, 3, 2, 1, None),
        (5, 2, 3, 0, None), (5, 3, 5, 0, None),
        (6, 2, 1, 0, None), (6, 3, 5, 0, None),
        (7, 2, 1, 0, (6, 2)),
    ]),
]
CELL, GAP_X, GAP_Y, TREE_W = 36, 20, 8, 254


def talent_icon(seed, on):
    a, b = lib._PALETTES[seed % len(lib._PALETTES)]
    shape = ["50%", "20%", "8%"][seed % 3]
    filt = "" if on else "filter:grayscale(1) brightness(.55);"
    return (f'<span style="position:absolute;inset:3px;border-radius:4px;background:linear-gradient(135deg,{a},{b});{filt}">'
            f'<span style="position:absolute;left:25%;top:22%;width:50%;height:50%;border-radius:{shape};background:rgba(255,255,255,.26)"></span></span>')


def tree_html(i, spec, colours, talents):
    spent = sum(t[3] for t in talents)
    left0 = (TREE_W - (4 * CELL + 3 * GAP_X)) // 2
    pos = {(r, c): (left0 + (c - 1) * (CELL + GAP_X), 30 + (r - 1) * (CELL + GAP_Y)) for r, c, *_ in talents}
    have = {(r, c): rank for r, c, _, rank, _ in talents}
    arrows = ""
    for r, c, _, rank, req in talents:
        if not req:
            continue
        (x1, y1), (x2, y2) = pos[req], pos[(r, c)]
        lit = have[req] and rank
        col = "var(--accent)" if lit else "rgba(255,255,255,.28)"
        cx = x1 + CELL / 2
        arrows += (f'<line x1="{cx}" y1="{y1 + CELL}" x2="{cx}" y2="{y2 - 5}" stroke="{col}" stroke-width="3"/>'
                   f'<path d="M{cx - 6} {y2 - 7}l6 6 6-6z" fill="{col}"/>')
    cells = ""
    for k, (r, c, top, rank, _) in enumerate(talents):
        x, y = pos[(r, c)]
        on, full = rank > 0, rank == top
        border = "var(--ok)" if full else "var(--accent)" if on else "rgba(255,255,255,.18)"
        num = "var(--ok)" if full else "var(--accent-text)" if on else "var(--text-3)"
        cells += (f'<div style="position:absolute;left:{x}px;top:{y}px;width:{CELL}px;height:{CELL}px;border-radius:6px;background:#0a0a10;'
                  f'box-shadow:0 0 0 2px {border}">{talent_icon(i * 17 + k, on)}'
                  f'<span class="mono" style="position:absolute;right:-8px;bottom:-8px;padding:1px 3px;border-radius:4px;background:#0a0a10;'
                  f'font:600 10px/1 var(--mono);color:{num};box-shadow:0 0 0 1px {border}">{rank}/{top}</span></div>')
    a, b = colours
    art = (f'<div style="position:absolute;inset:0;border-radius:10px;background:radial-gradient(120% 70% at 30% 20%, {a}, {b} 70%);opacity:.9"></div>'
           f'<div style="position:absolute;inset:0;border-radius:10px;background:repeating-linear-gradient(160deg, rgba(255,255,255,.035) 0 2px, transparent 2px 22px)"></div>')
    head = (f'<div style="position:absolute;left:12px;right:12px;top:8px;display:flex;font:600 13px/1 var(--body);color:#f3eef7">'
            f'<span>{esc(T("SPEC_" + spec))}</span><span class="mono" style="margin-left:auto;color:{"#ffb27a" if spent else "rgba(243,238,247,.55)"}">{spent}</span></div>')
    height = 30 + 7 * (CELL + GAP_Y) + 6
    return (f'<div style="position:relative;flex:none;width:{TREE_W}px;height:{height}px;border-radius:10px;box-shadow:0 0 0 1px var(--border)">{art}{head}'
            f'<svg style="position:absolute;inset:0" width="{TREE_W}" height="{height}">{arrows}</svg>{cells}</div>')


def point_bar(level, spent):
    avail = level - 9
    items = [("Level", level, "var(--text-1)"), ("Available", avail, "var(--text-1)"), ("Spent", spent, "var(--accent-text)"),
             ("Remaining", avail - spent, "var(--ok)" if avail == spent else "var(--warn)")]
    boxes = "".join(f'<div style="display:flex;align-items:baseline;gap:10px;padding:0 18px;border-left:{"0" if i == 0 else "1px solid var(--border)"}">'
                    f'<span class="small" style="color:var(--text-2)">{esc(k)}</span><span class="mono" style="font-size:18px;color:{c}">{v}</span></div>'
                    for i, (k, v, c) in enumerate(items))
    return f'<div style="display:flex;align-items:center;height:40px;border-radius:10px;background:var(--surface-2)">{boxes}</div>'


@scene("builds-talent-trees", "Builds, Talent trees: the officers' build drawn like the game's talent window, with the class list, the content and spec chips and the point bar")
def s_talent_trees():
    spent = sum(t[3] for _, _, ts in TREES for t in ts)
    head = (f'<div style="display:flex;align-items:center;gap:10px;margin-bottom:10px">'
            f'<div><div style="font:600 16px/1.2 var(--body);color:var(--text-1)">Night sky raid, first weeks</div>'
            f'<div class="small" style="color:var(--text-2);margin-top:3px">{esc(T("SPEC_BALANCE"))} · {esc(T("BUILDS_CTX_RAID"))} · by '
            f'{name("Zephyr", "DRUID")} · 2 d</div></div><span class="grow"></span>'
            f'{select("Night sky raid, first weeks", 230, value=True)}{btn(T("BUILDS_OPEN_CODE"), "text", dense=True)}{btn(T("BUILDS_COPY"), "filled", dense=True)}</div>')
    trees = "".join(tree_html(i, spec, colours, talents) for i, (spec, colours, talents) in enumerate(TREES))
    body = (f'{head}<div style="margin-bottom:12px">{chips("raid", ["BALANCE", "FERAL", "RESTORATION"], "BALANCE")}</div>'
            f'<div style="display:flex;gap:12px;margin-bottom:12px">{trees}</div>{point_bar(60, spent)}'
            f'<div class="small" style="color:var(--text-3);margin-top:8px">{esc(T("BUILDS_NEVER_APPLIED"))}</div>')
    tooltip = tip(478, 470, '<div style="font-size:14px">Quiet Moonlight</div><div class="muted small">Rank 3/5</div>'
                  '<div class="gold small" style="margin-top:4px">Your talent text, as the game writes it.</div>'
                  f'<div class="green small" style="margin-top:6px">In this build: rank 5/5</div>', 230)
    return builds_window("talents", class_menu("DRUID") + card(body)) + tooltip


# =====================================================================================================================
# Equipment
# =====================================================================================================================
# (slot name, item, quality, officer's note, alternatives (quality), you have it: "on" this character, "alt" another, "")
LEFT = [("Head", "Crown of the Ember Watch", 4, "Ember Halls", [3], "on"), ("Neck", "Pendant of Quiet Fury", 3, "Crafted", [], "on"),
        ("Shoulders", "Mantle of the Ember Watch", 4, "Ember Halls", [3], ""), ("Back", "Cloak of the Long Road", 3, "Quest", [3, 3], "on"),
        ("Chest", "Breastplate of the Ember Watch", 4, "Ember Halls", [], ""), ("Wrist", "Bracers of Iron Resolve", 3, "Dungeon", [3], "alt")]
RIGHT = [("Hands", "Gauntlets of the Ember Watch", 4, "Ember Halls", [], "on"), ("Waist", "Girdle of Hollow Stone", 3, "Crafted", [3], "on"),
         ("Legs", "Legplates of the Ember Watch", 4, "Ember Halls", [], ""), ("Feet", "Sabatons of the Rising Tide", 3, "Dungeon", [3], "on"),
         ("Finger", "Band of the Patient Blade", 4, "Ashen Spire", [3], ""), ("Finger", "Ring of Seven Sparks", 3, "Reputation", [], "on"),
         ("Trinket", "Sigil of the Burning Hour", 4, "Ember Halls", [3], ""), ("Trinket", "Emblem of the Steady Hand", 3, "Dungeon", [], "on")]
BOTTOM = [("Main Hand", "Edge of the Last Dawn", 4, "Ember Halls", [3, 3], ""), ("Off Hand", "Splitter of the Deep Halls", 3, "Dungeon", [3], "on"),
          ("Ranged", "Longbow of the Grey March", 3, "Quest", [], "")]


def gear_row(k, slot_name, item, q, note, alts, have):
    check = ""
    if have:
        col = "var(--ok)" if have == "on" else "var(--text-3)"
        check = f'<span style="position:absolute;right:-6px;bottom:-6px;color:{col};background:var(--surface-1);border-radius:50%;display:flex">{symbol("check_circle", size=16)}</span>'
    alt_icons = "".join(f'<span class="ico q{aq}" style="width:24px;height:24px;margin:0 0 0 6px;vertical-align:middle;'
                        f'--a:{lib._PALETTES[(k + j + 3) % 8][0]};--b:{lib._PALETTES[(k + j + 3) % 8][1]}"></span>' for j, aq in enumerate(alts))
    a, b = lib._PALETTES[k % len(lib._PALETTES)]
    icon = (f'<div class="slot q{q}" style="width:36px;height:36px;flex:none;--a:{a};--b:{b};--r:{["20%", "50%", "8%"][k % 3]}"><i></i>{check}</div>')
    return (f'<div style="display:flex;align-items:center;gap:10px;height:44px">{icon}'
            f'<div style="min-width:0;flex:1"><div style="font:500 14px/1.2 var(--body);color:{QUALITY_COLOR[q]};white-space:nowrap;overflow:hidden;text-overflow:ellipsis">{esc(item)}</div>'
            f'<div class="small" style="color:var(--text-3);margin-top:2px">{esc(slot_name)} · <span style="color:var(--text-2)">{esc(note)}</span></div></div>'
            f'<div style="flex:none">{alt_icons}</div></div>')


@scene("builds-equipment", "Builds, Equipment: the officers' gear set slot by slot like the character window, with the game's tooltips and a mark on what you have")
def s_equipment():
    rows = LEFT + RIGHT + BOTTOM
    have = sum(1 for r in rows if r[5] == "on")
    col = lambda part, base: "".join(gear_row(base + i, *r) for i, r in enumerate(part))  # noqa: E731
    head = (f'<div style="display:flex;align-items:center;gap:10px;margin-bottom:10px">'
            f'<div><div style="font:600 16px/1.2 var(--body);color:var(--text-1)">Ember Halls, first weeks</div>'
            f'<div class="small" style="color:var(--text-2);margin-top:3px">{esc(T("SPEC_FURY"))} · {esc(T("BUILDS_CTX_RAID"))} · by '
            f'{name("Aldric", "WARRIOR")} · 3 d</div></div><span class="grow"></span>'
            f'<span class="pill ok">You have {have} of {len(rows)}</span>{btn(T("BUILDS_EDIT"), "tonal", dense=True)}</div>')
    grid = (f'<div style="display:flex;gap:28px"><div style="flex:1;min-width:0">{col(LEFT, 0)}</div>'
            f'<div style="flex:1;min-width:0">{col(RIGHT, 6)}</div></div>'
            f'<div style="display:flex;gap:28px;margin-top:6px;padding-top:6px;border-top:1px solid var(--border-subtle)">'
            + "".join(f'<div style="flex:1;min-width:0">{gear_row(14 + i, *r)}</div>' for i, r in enumerate(BOTTOM)) + '</div>')
    body = (f'{head}<div style="margin-bottom:10px">{chips("raid", ["ARMS", "FURY", "PROTECTION"], "FURY")}</div>{grid}')
    tooltip = tip(470, 498, '<div style="font-size:14px;color:#a335ee">Sigil of the Burning Hour</div><div class="small">Binds when picked up</div>'
                  '<div class="small">Trinket</div><div class="green small" style="margin-top:4px">Equip: Increases your attack power by 40.</div>'
                  '<div class="muted small" style="margin-top:6px">Not on any of your characters</div>', 240)
    return builds_window("gear", class_menu("WARRIOR") + card(body)) + tooltip


# =====================================================================================================================
# The overview (M18.13, SPEC-24 §11)
# =====================================================================================================================
# One card per spec of the warrior in Raid, the player's spec (Fury) first: (spec, build, points, more, have, slots,
# stats, guides). The titles, items and guides are invented.
OVERVIEW = [
    ("FURY", "Ember Halls, first weeks", "17/34/0", 1, 9, 17, [("HIT", ">"), ("STR", "≥"), ("CRIT", "")], ["Your first raid night", "Raid etiquette"]),
    ("ARMS", "Ashen Spire, cleave", "31/20/0", 0, 4, 15, [("STR", ">"), ("CRIT", "="), ("HIT", "")], ["Raid etiquette"]),
    ("PROTECTION", None, None, 0, 0, 0, [], ["Holding the pull", "Raid etiquette"]),
]
STAT_WORDS = {"HIT": "Hit", "STR": "Strength", "CRIT": "Critical strike"}


def overview_row(icon, page, value, empty):
    colour = "var(--text-3)" if empty else "var(--text-1)"
    return (f'<div style="display:flex;align-items:center;gap:12px;height:48px;margin:0 -8px 8px;padding:0 8px;border-radius:8px">'
            f'<span style="color:var(--accent-text);display:flex">{symbol(icon)}</span>'
            f'<div style="min-width:0;flex:1"><div class="small" style="color:var(--text-2)">{esc(page)}</div>'
            f'<div style="font:400 14px/1.3 var(--body);color:{colour};white-space:nowrap;overflow:hidden;text-overflow:ellipsis">{value}</div></div>'
            f'<span style="color:var(--text-3);display:flex">{symbol("chevron_right")}</span></div>')


def overview_card(i, spec, build, points, more, have, slots, stats, guides):
    a, b = lib._PALETTES[(i * 3 + 1) % len(lib._PALETTES)]
    icon = f'<span style="flex:none;width:32px;height:32px;border-radius:6px;background:linear-gradient(135deg,{a},{b})"></span>'
    badge = f'<span class="small" style="color:var(--text-3)">{esc(T("BK_OV_YOURS"))}</span>' if i == 0 else ""
    head = (f'<div style="display:flex;align-items:center;gap:12px;height:40px;margin-bottom:16px">{icon}'
            f'<span style="font:600 16px/1 var(--body);color:var(--text-1)">{esc(T("SPEC_" + spec))}</span>{badge}</div>')
    talents = esc(T("BK_OV_NO_BUILD")) if not build else esc(T("BK_OV_BUILD", points, build)) + (f'  <span style="color:var(--text-2)">+{more}</span>' if more else "")
    gear = esc(T("BK_OV_NO_GEAR")) if not slots else esc(T("BK_HAVE_COUNT", have, slots))
    stat_text = esc(T("BK_OV_NO_STATS")) if not stats else esc(" ".join(f"{STAT_WORDS[k]} {r}".strip() for k, r in stats))
    guide_text = esc(T("BK_OV_NO_GUIDES")) if not guides else esc(", ".join(guides))
    rows = (overview_row("park", T("VIEW_BK_TALENTS"), talents, not build) + overview_row("apparel", T("VIEW_BK_GEAR"), gear, not slots)
            + overview_row("analytics", T("VIEW_BK_STATS"), stat_text, not stats) + overview_row("school", T("VIEW_BK_GUIDES"), guide_text, not guides))
    return f'<div class="card" style="flex:1;min-width:0;padding:16px">{head}{rows}</div>'


@scene("builds-overview", "Builds, the overview: one card per spec of the class and content chosen, with its build, gear set, first stats and guides, each opening its page")
def s_overview():
    contents = "".join(chip(label, "sel" if key == "raid" else "") + " " for key, label in CONTENTS)
    cards = "".join(overview_card(i, *row) for i, row in enumerate(OVERVIEW))
    body = (f'<div style="position:absolute;left:200px;right:0;top:0;bottom:0">'
            f'<div style="display:flex;align-items:center;gap:6px;margin-bottom:12px">{contents}</div>'
            f'<div style="display:flex;gap:12px">{cards}</div></div>')
    tooltip = tip(470, 300, f'<div style="font-size:14px">{esc(T("VIEW_BK_TALENTS"))}</div>'
                  f'<div class="small">{esc(T("BK_OV_OPEN", T("VIEW_BK_TALENTS")))}</div>', 230)
    return builds_window("build", class_menu("WARRIOR") + body) + tooltip


# =====================================================================================================================
# Guides (M18.12, SPEC-24 §10)
# =====================================================================================================================
GUIDE_LIST = [("Your first raid night", "FURY", "raid"), ("Cleaving the packs", "FURY", "raid"), ("Raid etiquette", None, "all")]


@scene("builds-guides", "Builds, Guides: the officers' guides of the class at the left, the reader at the right, no links")
def s_guides():
    rows = ""
    for k, (title, spec, ctx) in enumerate(GUIDE_LIST):
        sel = k == 0
        spec_name = T("BK_ALL_SPECS") if spec is None else T("SPEC_" + spec)
        ctx_name = T("BK_ALL_CONTENT") if ctx == "all" else T("BUILDS_CTX_RAID")
        paint = "background:var(--secondary-container);" if sel else ""
        tcol = "var(--on-secondary-container)" if sel else "var(--text-1)"
        rows += (f'<div style="height:48px;padding:6px 10px;box-sizing:border-box;border-radius:4px;margin-bottom:2px;{paint}">'
                 f'<div style="font:500 14px/1.2 var(--body);color:{tcol}">{esc(title)}</div>'
                 f'<div class="small" style="color:var(--text-2);margin-top:3px">{esc(spec_name)} · {esc(ctx_name)}</div></div>')
    lst = (f'<div class="card" style="position:absolute;left:0;top:0;bottom:0;width:240px;padding:12px;box-sizing:border-box">'
           f'<div style="margin-bottom:10px">{btn(T("BK_GUIDE_NEW"), "tonal", dense=True)}</div>{rows}</div>')
    text = ('<div style="font:600 18px/1.3 var(--body);color:var(--text-1);margin:14px 0 6px">Before the pull</div>'
            '<div style="color:var(--text-1);line-height:1.5">Bring your consumables and repair. Be at the meeting stone ten minutes early.</div>'
            '<div style="font:600 15px/1.3 var(--body);color:var(--text-1);margin:14px 0 6px">During the fight</div>'
            '<div style="color:var(--text-1);line-height:1.7">• Stay with your group<br>• Watch the raid leader\'s marks<br>• Say it in the raid chat when you die</div>'
            '<div style="font:600 15px/1.3 var(--body);color:var(--text-1);margin:14px 0 6px">After</div>'
            '<div style="color:var(--text-1);line-height:1.7">1. Listen<br>2. Help<br>3. Ask</div>')
    head = (f'<div style="display:flex;align-items:center;gap:10px"><div><div style="font:600 16px/1.2 var(--body);color:var(--text-1)">Your first raid night</div>'
            f'<div class="small" style="color:var(--text-2);margin-top:3px">{esc(T("SPEC_FURY"))} · {esc(T("BUILDS_CTX_RAID"))} · by '
            f'{name("Aldric", "WARRIOR")} · 3 d</div></div><span class="grow"></span>{btn(T("BUILDS_EDIT"), "outlined", dense=True)}'
            f'{btn(T("BUILDS_REMOVE"), "outlined", dense=True)}</div>')
    reader = f'<div class="card" style="position:absolute;left:252px;right:0;top:0;bottom:0;padding:16px">{head}{text}</div>'
    specs = "".join(chip(label, "sel" if key == "FURY" else "") + " " for key, label in
                    [("ALL", T("BK_ALL_SPECS")), ("ARMS", T("SPEC_ARMS")), ("FURY", T("SPEC_FURY")), ("PROTECTION", T("SPEC_PROTECTION"))])
    contents = "".join(chip(label, "sel" if key == "raid" else "") + " " for key, label in CONTENTS)
    body = (f'<div style="position:absolute;left:200px;right:0;top:0;bottom:0">'
            f'<div style="display:flex;align-items:center;gap:6px;margin-bottom:8px">{contents}</div>'
            f'<div style="display:flex;align-items:center;gap:6px;margin-bottom:12px">{specs}</div>'
            f'<div style="position:absolute;left:0;right:0;top:88px;bottom:0">{lst}{reader}</div></div>')
    return builds_window("guides", class_menu("WARRIOR") + body)
