"""The design previews of the Auction house page (SPEC-32 §11, M35.6 and M35.7), built, and switched off until the owner turns it on: the own scan with a newer one
the guild has and the category tree with its counts, the board of a guildmate with a price that differs a lot and the menu of the source, and the list sorted by name in an
open category with the Filter menu, its chips and the favourites; one in each theme. A fourth shows the progress card of M35.8 over the page. The words of the addon are read from its locale tables, so the images show the texts of the code.
Registered after the scenes of the shared blacklist. Invented names, items and prices."""
from mockup_lib import *  # noqa: F401,F403
from mockup_news import tooltip
from mockup_scenes import scene
from mockup_scenes2 import symbol
from mockup_sidemenu import ECONOMY, light, open_menu, page_bar, window

BUILT = "built, switched off"
PAGE = T("VIEW_AUCTIONHOUSE")
MENU = [(None, ECONOMY[0][1][:2] + [("auctionhouse", ("=", PAGE), "gavel")] + ECONOMY[0][1][2:])]
QUALITY = {1: "#ffffff", 2: "#1eff00", 3: "#3f9bff", 4: "#c07cf5"}
# (name, price in copper, level, available, quality)
LIST = [("Coarse Thread", 12, 0, 1840, 1), ("Duskcap Spore", 85, 12, 604, 1), ("Moonpetal", 240, 20, 388, 1), ("Ashen Ore", 1190, 30, 212, 1),
        ("Silverweave Bolt", 3450, 35, 96, 1), ("Emberfall Band", 18200, 28, 3, 2), ("Greater Tide Potion", 25500, 45, 57, 1),
        ("Plans: Duskforged Vest", 44900, 45, 2, 3), ("Frostvein Core", 71000, 55, 11, 2), ("Wyrmscale Cloak", 152000, 52, 1, 3),
        ("Stonewarden Plate", 389500, 58, 1, 3), ("Vial of the Deep Dawn", 1250000, 60, 4, 4), ("Ancient Sigil Fragment", 0, 0, 6, 2)]


DAYS3, MIN25, MIN4 = T("AGO_DAYS", 3), T("AGO_MINUTES", 25), T("AGO_MINUTES", 4)


CLASSES = [(T("TLP_ALL"), 4812, None), ("Armor", 961, "class"), ("Consumable", 712, "class"), ("Container", 44, "class"),
           ("Recipe", 388, "class"), ("Trade Goods", 1503, "class"), ("Weapon", 1204, "class")]


# The board holds 2,500 of the house's items: its tree counts those.
BOARD_CLASSES = [(T("TLP_ALL"), 2500, None), ("Armor", 499, "class"), ("Consumable", 370, "class"), ("Container", 23, "class"),
                 ("Recipe", 202, "class"), ("Trade Goods", 781, "class"), ("Weapon", 625, "class")]


def chips(on, ages):
    names = [T("RECRUIT_ALLIANCE"), T("AHP_NEUTRAL"), T("RECRUIT_HORDE")]
    return seg([f"{n} · {a}" for n, a in zip(names, ages)], on)


def price(c, odd=False):
    mark = f'<span style="color:var(--warn);display:inline-flex;vertical-align:-3px;margin-right:6px">{symbol("warning", size=14)}</span>' if odd else ""
    return f'<span class="mono" style="display:block;text-align:right;color:var(--{"text-1" if c else "text-3"})">{mark}{coins(c) if c else "—"}</span>'


def item(i, text, quality, loaded=True):
    paint = f'class="tint" style="margin-left:8px;{tint(QUALITY[quality])}"' if loaded else 'style="margin-left:8px;color:var(--text-3)"'
    return f'{pic(i + 1, quality)}<span {paint}>{esc(text)}</span>'


def number(v):
    return f'<span class="mono" style="display:block;text-align:right">{v if v else "—"}</span>'


def star(on):
    return f'<span style="display:block;margin-left:-4px;color:var(--{"accent-text" if on else "text-3"})">{symbol("star", filled=on, size=18)}</span>'


def listed(rows, sort, desc=False, odd=(), unnamed=(), hover=(), fav=()):
    cols = [("", 44), (T("ORD_COL_PRICE"), 160), (T("COL_NAME"), 340), (T("QUESTS_COL_LEVEL"), 80), (T("AHP_COL_AVAILABLE"), 120)]
    cells = []
    for i, (n, p, l, q, ql) in enumerate(rows):
        shown = (str(4200 + i * 37), False) if i in unnamed else (n, True)
        cells.append([star(i in fav), price(p, i in odd), item(i, shown[0], ql, shown[1]), number(l), number(q)])
    return table(cols, cells, sort=sort + 1, desc=desc, hover=hover).replace('class="tbl"', 'class="tbl tall"')


def button(text, glyph):
    return f'<span class="btn tonal dense" style="padding:0 18px 0 14px">{symbol(glyph, size=18)}{esc(text)}</span>'


def lines(source, newer=None):
    out = (f'<div style="position:absolute;left:4px;right:60px;top:47px;color:var(--text-2)" class="small">{esc(source)}</div>'
           f'<span style="position:absolute;right:4px;top:38px;width:32px;height:32px;display:grid;place-items:center;color:var(--text-2)">{symbol("expand_more", size=20)}</span>'
           f'<span style="position:absolute;right:40px;top:38px;width:32px;height:32px;display:grid;place-items:center;color:var(--text-2)">{symbol("manage_search", size=20)}</span>')
    if newer:
        out += (f'<div style="position:absolute;left:4px;right:160px;top:84px;color:var(--text-1)" class="small">{esc(newer)}</div>'
                f'<div style="position:absolute;right:4px;top:74px">{button(T("AHP_GET"), "download")}</div>')
    return out


# The categories are the client's own words: invented here as the game would say them in English.
def tree(rows, chosen=0):
    cells = []
    for i, (name, count, kind) in enumerate(rows):
        mark = "" if kind is None else symbol("expand_more" if kind == "open" else "chevron_right", size=14) if kind != "sub" else ""
        pad = 22 if kind == "sub" else 0
        cells.append([f'<span style="padding-left:{pad}px">{mark} {esc(name)}</span>', number(count)])
    return table([(T("AHP_CATEGORY"), 130), ("", 56)], cells, sel=(chosen,))


def toolbar(typed=""):
    return (f'<div style="position:absolute;right:44px;top:0">{search(typed, 220)}</div>'
            f'<span style="position:absolute;right:4px;top:2px;width:32px;height:32px;display:grid;place-items:center;color:var(--text-2)">{symbol("filter_alt", size=20)}</span>')


def page(top, table_html, foot, table_top, categories, over="", typed=""):
    body = (f'<div style="position:absolute;left:4px;top:0">{top[0]}</div>{top[1]}{toolbar(typed)}'
            f'<div style="position:absolute;left:0;width:180px;top:{table_top}px;bottom:26px;overflow:hidden">{categories}</div>'
            f'<div style="position:absolute;left:188px;right:0;top:{table_top}px;bottom:26px;overflow:hidden">{table_html}</div>'
            f'<div class="small muted" style="position:absolute;left:4px;bottom:4px">{esc(foot)}</div>{over}')
    return light(window(1380, 720, "economy", open_menu(MENU, "auctionhouse"), page_bar(T("NAV_ECONOMY"), PAGE, searchable=False), f'<div style="position:absolute;inset:0">{body}</div>',
                        zoom=0.85, officer=False, rail_badges={"home": 4}))


@scene("auctions", f"Economy, {PAGE}: your scan, cheapest first, and the newer one the guild has, fetched only when asked ({BUILT})")
def s_auctions():
    top = chips(1, [DAYS3, MIN25, "—"]), lines(T("AHP_SRC_MINE", MIN25, 4812), T("AHP_NEWER", "Cora", MIN4, 31, 2))
    return page(top, listed(LIST, 0, fav=(2, 6)), T("AHP_COUNT", 4812), 108, tree(CLASSES))


@scene("auctions-aurora", f"A guildmate's list: an odd price is marked, and the menu chooses the list or hides its author ({BUILT})", theme="aurora")
def s_board():
    rows = list(LIST)
    rows[2] = ("Moonpetal", 12, 20, 388, 1)
    rows[1], rows[2] = rows[2], rows[1]
    top = chips(1, [DAYS3, MIN4, "—"]), lines(T("AHP_SRC_BOARD", "Cora", MIN4, 2500))
    menu_html = (f'<div class="menu" style="right:4px;left:auto;top:72px;width:300px"><div class="on">{esc(T("AHP_MENU_BOARD", "Cora", MIN4))}</div>'
                 f'<div>{esc(T("AHP_MENU_MINE", MIN25))}</div><div>{symbol("block", size=16)} {esc(T("AHP_HIDE", "Cora"))}</div></div>')
    tip_box = tooltip(T("AHP_DIFFERS"), "left:200px;top:176px")
    return page(top, listed(rows, 0, odd=(1,), hover=(1,)), T("AHP_COUNT", 2500), 80, tree(BOARD_CLASSES), menu_html + tip_box)


def check(text, on):
    box = ('<span style="width:16px;height:16px;display:grid;place-items:center;background:var(--control-active);color:var(--surface-1)">'
           f'{symbol("check", size=14)}</span>') if on else '<span style="width:12px;height:12px;border:2px solid var(--text-3)"></span>'
    colour = "control-active" if on else "text-2"
    return f'<div style="display:flex;align-items:center;gap:8px;height:30px;color:var(--{colour})" class="small">{box}{esc(text)}</div>'


def chip_row(texts):
    out = "".join(f'<span style="display:inline-flex;align-items:center;gap:6px;height:30px;padding:0 12px 0 8px;border:1px solid var(--outline);color:var(--text-2)" class="small">{symbol(g, size=16)}{esc(t)}</span>'
                  for t, g in texts)
    return f'<div style="position:absolute;left:4px;top:72px;display:flex;gap:8px">{out}</div>'


def filter_menu():
    boxes = "".join(check(n, n in ("Uncommon", "Rare")) for n in ("Poor", "Common", "Uncommon", "Rare", "Epic", "Legendary"))
    return ('<div style="position:absolute;right:4px;top:38px;width:204px;padding:10px 12px;background:var(--surface-2);box-shadow:0 8px 24px rgba(0,0,0,.45);z-index:5">'
            f'{boxes}<div class="small muted" style="margin:8px 0 6px">{esc(T("QUESTS_COL_LEVEL"))}</div>'
            f'<div style="display:flex;gap:12px">{edit("20", 92)}{edit(T("AHP_TO"), 92, muted=True)}</div>'
            f'<div style="margin-top:8px">{check(T("AHP_ONLY_FAV"), False)}</div></div>')


@scene("auctions-accord", f"An open category, sorted by name, narrowed by the Filter menu: a chip for each filter, and the favourite stars ({BUILT})", theme="accord")
def s_names():
    rows = sorted([r for r in LIST if r[4] in (2, 3) and r[2] >= 20])
    rows = [r for r in rows if r[0] in ("Emberfall Band", "Stonewarden Plate", "Wyrmscale Cloak")]
    top = chips(1, [DAYS3, MIN25, "—"]), lines(T("AHP_SRC_MINE", MIN25, 4812))
    over = chip_row([("Uncommon, Rare", "close"), (T("AHP_LEVEL_CHIP", "20+"), "close"), (T("NOTICE_CLEAR"), "delete_sweep")]) + filter_menu()
    armour = [(T("TLP_ALL"), 214, None), ("Armor", 96, "open"), ("Cloth", 31, "sub"), ("Leather", 38, "sub"), ("Plate", 27, "sub"),
              ("Consumable", 12, "class"), ("Trade Goods", 18, "class"), ("Weapon", 88, "class")]
    return page(top, listed(rows, 1, fav=(1,)), T("AHP_COUNT", 3), 120, tree(armour, 1), over)


def part(title, text, fraction, cancel):
    out = (f'<div class="small muted" style="margin-bottom:4px">{esc(T(title))}</div><div class="small">{esc(text)}</div>'
           f'<div style="height:4px;margin-top:6px;background:var(--surface-3)"><div style="height:4px;width:{int(fraction * 100)}%;background:var(--accent)"></div></div>')
    if cancel:
        out += f'<div class="small" style="text-align:right;margin-top:8px;color:var(--accent-text)">{esc(T("SHOP_CANCEL"))}</div>'
    return f'<div style="margin-top:12px">{out}</div>'


def card(parts):
    return ('<div style="position:absolute;right:8px;bottom:26px;width:276px;padding:12px;background:var(--surface-2);box-shadow:0 8px 24px rgba(0,0,0,.45);z-index:6">'
            f'<div style="display:flex;justify-content:space-between"><span class="small">{esc(PAGE)}</span><span style="color:var(--text-2)">{symbol("close", size=16)}</span></div>{"".join(parts)}</div>')


@scene("auctions-popup", f"The progress card: your scan read and announced, and being sent to a guildmate who asked for it ({BUILT})")
def s_popup():
    top = chips(1, [DAYS3, MIN4, "—"]), lines(T("AHP_SRC_MINE", MIN4, 4812))
    over = card([part("AHP_READ_TITLE", T("AHP_READ_DONE", T("AHP_NEUTRAL"), 4812, 31200, 14), 1, False),
                 part("AHP_SHARE_TITLE", T("AHP_SENDING", "Cora", 118, 146), 118 / 146, True)])
    return page(top, listed(LIST, 0, fav=(2, 6)), T("AHP_COUNT", 4812), 80, tree(CLASSES), over)

