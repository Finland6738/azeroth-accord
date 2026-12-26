"""The design previews of the Auction house page (SPEC-32 §11, M35.6), built and switched off until M35.9: the own scan with a newer one
the guild has, the board of a guildmate with a price that differs a lot and the menu of the source, and the list sorted by name while
the names arrive; one in each theme. The words of the addon are read from its locale tables, so the images show the texts of the code.
Registered after the scenes of the shared blacklist. Invented names, items and prices."""
from mockup_lib import *  # noqa: F401,F403
from mockup_news import tooltip
from mockup_scenes import scene
from mockup_scenes2 import symbol
from mockup_sidemenu import ECONOMY, light, open_menu, page_bar, window

BUILT = "built, off until M35.9"
PAGE = T("VIEW_AUCTIONHOUSE")
MENU = [(None, ECONOMY[0][1][:2] + [("auctionhouse", ("=", PAGE), "gavel")] + ECONOMY[0][1][2:])]
QUALITY = {1: "var(--text-1)", 2: "#1eff00", 3: "#3f9bff", 4: "#c07cf5"}
# (name, price in copper, level, available, quality)
LIST = [("Coarse Thread", 12, 0, 1840, 1), ("Duskcap Spore", 85, 12, 604, 1), ("Moonpetal", 240, 20, 388, 1), ("Ashen Ore", 1190, 30, 212, 1),
        ("Silverweave Bolt", 3450, 35, 96, 1), ("Emberfall Band", 18200, 28, 3, 2), ("Greater Tide Potion", 25500, 45, 57, 1),
        ("Plans: Duskforged Vest", 44900, 45, 2, 3), ("Frostvein Core", 71000, 55, 11, 2), ("Wyrmscale Cloak", 152000, 52, 1, 3),
        ("Stonewarden Plate", 389500, 58, 1, 3), ("Vial of the Deep Dawn", 1250000, 60, 4, 4), ("Ancient Sigil Fragment", 0, 0, 6, 2)]


DAYS3, MIN25, MIN4 = T("AGO_DAYS", 3), T("AGO_MINUTES", 25), T("AGO_MINUTES", 4)


def chips(on, ages):
    names = [T("RECRUIT_ALLIANCE"), T("AHP_NEUTRAL"), T("RECRUIT_HORDE")]
    return seg([f"{n} · {a}" for n, a in zip(names, ages)], on)


def price(c, odd=False):
    mark = f'<span style="color:var(--warn);display:inline-flex;vertical-align:-3px;margin-right:6px">{symbol("warning", size=14)}</span>' if odd else ""
    return f'<span class="mono" style="display:block;text-align:right;color:var(--{"text-1" if c else "text-3"})">{mark}{coins(c) if c else "—"}</span>'


def item(i, text, quality, loaded=True):
    colour = QUALITY[quality] if loaded else "var(--text-3)"
    return f'{pic(i + 1, quality)}<span style="margin-left:8px;color:{colour}">{esc(text)}</span>'


def number(v):
    return f'<span class="mono" style="display:block;text-align:right">{v if v else "—"}</span>'


def listed(rows, sort, desc=False, odd=(), unnamed=(), hover=()):
    cols = [(T("ORD_COL_PRICE"), 190), (T("COL_NAME"), 640), (T("QUESTS_COL_LEVEL"), 90), (T("AHP_COL_AVAILABLE"), 130)]
    cells = []
    for i, (n, p, l, q, ql) in enumerate(rows):
        shown = (str(4200 + i * 37), False) if i in unnamed else (n, True)
        cells.append([price(p, i in odd), item(i, shown[0], ql, shown[1]), number(l), number(q)])
    return table(cols, cells, sort=sort, desc=desc, hover=hover).replace('class="tbl"', 'class="tbl tall"')


def button(text, glyph):
    return f'<span class="btn tonal dense" style="padding:0 18px 0 14px">{symbol(glyph, size=18)}{esc(text)}</span>'


def lines(source, newer=None):
    out = (f'<div style="position:absolute;left:4px;right:60px;top:47px;color:var(--text-2)" class="small">{esc(source)}</div>'
           f'<span style="position:absolute;right:4px;top:38px;width:32px;height:32px;display:grid;place-items:center;color:var(--text-2)">{symbol("expand_more", size=20)}</span>')
    if newer:
        out += (f'<div style="position:absolute;left:4px;right:160px;top:84px;color:var(--text-1)" class="small">{esc(newer)}</div>'
                f'<div style="position:absolute;right:4px;top:74px">{button(T("AHP_GET"), "download")}</div>')
    return out


def page(top, table_html, foot, table_top, over=""):
    body = (f'<div style="position:absolute;left:4px;top:0">{top[0]}</div>{top[1]}'
            f'<div style="position:absolute;left:0;right:0;top:{table_top}px;bottom:26px;overflow:hidden">{table_html}</div>'
            f'<div class="small muted" style="position:absolute;left:4px;bottom:4px">{esc(foot)}</div>{over}')
    return light(window(1380, 720, "economy", open_menu(MENU, "auctionhouse"), page_bar(T("NAV_ECONOMY"), PAGE, searchable=False), f'<div style="position:absolute;inset:0">{body}</div>',
                        zoom=0.85, officer=False, rail_badges={"home": 4}))


@scene("auctions", f"Economy, {PAGE}: your scan, cheapest first, and the newer one the guild has, fetched only when asked ({BUILT})")
def s_auctions():
    top = chips(1, [DAYS3, MIN25, "—"]), lines(T("AHP_SRC_MINE", MIN25, 4812), T("AHP_NEWER", "Cora", MIN4, 31, 2))
    return page(top, listed(LIST, 0), T("AHP_COUNT", 4812), 108)


@scene("auctions-aurora", f"A guildmate's list: an odd price is marked, and the menu chooses the list or hides its author ({BUILT})", theme="aurora")
def s_board():
    rows = list(LIST)
    rows[2] = ("Moonpetal", 12, 20, 388, 1)
    rows[1], rows[2] = rows[2], rows[1]
    top = chips(1, [DAYS3, MIN4, "—"]), lines(T("AHP_SRC_BOARD", "Cora", MIN4, 2500))
    menu_html = (f'<div class="menu" style="right:4px;left:auto;top:72px;width:300px"><div class="on">{esc(T("AHP_MENU_BOARD", "Cora", MIN4))}</div>'
                 f'<div>{esc(T("AHP_MENU_MINE", MIN25))}</div><div>{symbol("block", size=16)} {esc(T("AHP_HIDE", "Cora"))}</div></div>')
    tip_box = tooltip(T("AHP_DIFFERS"), "left:200px;top:176px")
    return page(top, listed(rows, 0, odd=(1,), hover=(1,)), T("AHP_COUNT", 2500), 80, menu_html + tip_box)


@scene("auctions-accord", f"Sorted by name: names come a few at a time; the missing ones show the item's number, last ({BUILT})", theme="accord")
def s_names():
    named = sorted(LIST[:9])
    rows = named + LIST[9:]
    top = chips(1, [DAYS3, MIN25, "—"]), lines(T("AHP_SRC_MINE", MIN25, 4812))
    foot = " · ".join([T("AHP_COUNT", 4812), T("AHP_NAMES_LEFT", 3120)])
    return page(top, listed(rows, 1, unnamed=(9, 10, 11, 12)), foot, 80)
