"""The design previews of the side menu of pages (issue #755, docs/specs/ui-style.md §9.11.1), as the addon draws it: the rows, their
order, their heights and what the row at the top says are those of `Shell:DrawMenu`. The menu takes the place of the row of tabs: open with
the names, as icons, and over the page in a small window; or the tabs are at the top, with their icon only. This file also holds the shell of
every other preview: the rail (icons, or icons and names, #845), the row at the top, the lists of pages as the addon ships them and the rows
under the open page (the views of the Bank, the professions of Recipes, the classes of Builds, #879). Registered after the scenes of the guild
events. Every name is read from the addon's locale tables. The card around every page (SPEC-10 Q303) is drawn around a page that has none of its own
while the menu is open (Shell.OWN_CARD). Invented data."""
import re

from mockup_lib import *  # noqa: F401,F403
import mockup_lib as lib
from mockup_scenes import MEMBERS, roster_body, roster_row, scene
from mockup_scenes2 import items_body, symbol

RAIL_W, OPEN_W, ICONS_W, PAD, GAP = 64, 208, 64, 16, 12   # ui-style §9.11.1
RAIL_WIDE, RAIL_HEAD, RAIL_TOP, RAIL_GAP = 176, 44, 8, 9   # the rail with the names; above the first item with its button, without it; the divider (Shell.lua)

RAIL = [("home", "home"), ("personal", "person"), ("guild", "groups"), ("groups", "calendar_month"), ("professions", "construction"), ("economy", "account_balance"),
        ("build", "build"), ("raid", "dragon"), ("community", "celebration"), ("officers", "shield_person"), ("settings", "settings")]

# a page: (id, locale key or ("=", text), icon); a row under the open page may also be a dict (see `child_row`)
PERSONAL = [("Characters", [("characters", "VIEW_MYCH", "person"), ("search", "VIEW_ISRCH", "inventory_2"), ("timers", "VIEW_TMR", "schedule"), ("progress", "VIEW_PRG", "trending_up"),
                            ("todo", "VIEW_TODO", "checklist"), ("collections", "VIEW_COLLECTIONS", "diamond")]),
            ("History", [("overtime", "VIEW_OVERTIME", "show_chart"), ("diary", "VIEW_DIARY", "history")]),
            ("Players", [("partners", "VIEW_PTN", "hub"), ("blacklist", "VIEW_BL", "block")])]
ECONOMY = [(None, [("bank", "VIEW_BANK", "account_balance"), ("market", "VIEW_MARKET", "storefront"), ("goals", "VIEW_GOALS", "flag")])]
PROFESSIONS = [(None, [("professions", "PAGE_RECIPES", "list_alt"), ("orders", "MARKET_MODE_ORDERS", "handyman"), ("shopping", "SHOP_TITLE", "shopping_cart"), ("levelling", "LVL_TITLE", "trending_up")])]
GUILD_PAGES = [(None, [("roster", "VIEW_ROSTER", "list"), ("reputation", "VIEW_REPUTATION", "favorite"), ("mentors", "REP_MODE_MENTORS", "school"), ("addons", "VIEW_ADDONS", "extension"),
                       ("gblacklist", "VIEW_GBL", "block"), ("profile", "VIEW_GPROFILE", "workspace_premium")])]
COMMUNITY = [("Guild life", [("handbook", "VIEW_HANDBOOK", "menu_book"), ("polls", "VIEW_POLLS", "ballot"), ("kudos", "VIEW_KUDOS", "volunteer_activism"), ("legacy", "VIEW_LEGACY", "crown"),
                             ("rares", "VIEW_RARES", "visibility")]),
             ("Games", [("bingo", "VIEW_BINGO", "grid_view"), ("quiz", "VIEW_QUIZ", "quiz"), ("santa", "VIEW_SANTA", "redeem")])]
OFFICERS = [("Open work", [("toreview", "OFF_PAGE_REVIEW", "difference"), ("queue", "OFF_PAGE_QUEUE", "pending_actions")]),
            ("Members", [("inactive", "OFF_PAGE_INACTIVE", "person_off"), ("timeline", "OFF_PAGE_TIMELINE", "timeline"), ("attendance", "OFF_PAGE_ATTENDANCE", "fact_check"),
                         ("warnings", "OFF_PAGE_WARNINGS", "warning"), ("security", "OFF_PAGE_SECURITY", "security"), ("accounts", "OFF_PAGE_ACCOUNTS", "link")]),
            ("Recruitment", [("applications", "OFF_PAGE_APPLICATIONS", "assignment"), ("trials", "OFF_PAGE_TRIALS", "hourglass_top"), ("profile", "OFF_PAGE_PROFILE", "workspace_premium")])]
BANK_VIEWS = [("tabs", "BANK_MODE_TABS", "grid_view"), ("requests", "BANK_MODE_REQUESTS", "assignment"), ("inbox", "BANK_MODE_INBOX", "inbox"), ("log", "BANK_MODE_LOG", "receipt_long"),
              ("donations", "BANK_MODE_DONATIONS", "send_money"), ("money", "BANK_MODE_MONEY", "paid")]
PROGRESS_VIEWS = [("reps", "PRG_MODE_REPS", "military_tech"), ("currencies", "PRG_MODE_CURR", "paid"), ("quests", "PRG_MODE_QUESTS", "assignment")]

CATEGORY = {"Characters": "MENU_CAT_CHARACTERS", "History": "MENU_CAT_HISTORY", "Players": "MENU_CAT_PLAYERS", "Guild life": "MENU_CAT_LIFE", "Games": "MENU_CAT_GAMES",
            "Open work": "MENU_CAT_WORK", "Members": "MENU_CAT_MEMBERS", "Recruitment": "MENU_CAT_RECRUITMENT"}


def label_of(key):
    return key[1] if isinstance(key, tuple) else T(key)


def count_badge(n, style=""):
    return (f'<span style="flex:none;min-width:16px;height:16px;padding:0 4px;border-radius:8px;background:var(--err);color:var(--on-error);font:500 10px/16px var(--body);'
            f'text-align:center;{style}">{n}</span>')


DOT = '<span style="flex:none;width:6px;height:6px;border-radius:50%;background:var(--accent)"></span>'


def icon_button(glyph, tone="text-2"):
    inner = glyph if glyph.startswith("<") else symbol(glyph, size=20)
    return f'<span style="flex:none;width:32px;height:32px;border-radius:16px;display:grid;place-items:center;color:var(--{tone})">{inner}</span>'


def real_rail(on, badges=None, officer=True, names=False, toggle=True, height=None):
    """The rail as the addon draws it: 64 wide with icons only, or 176 with the name beside each icon (`names`, #845); at the top the button that
    changes the form (`toggle`; the guild window has none). The open destination is filled and in the accent. `height`: of the rail, to lower
    the items of a small window (Shell.RailItemHeight)."""
    dests = [d for d in RAIL if officer or d[0] != "officers"]
    top = RAIL_HEAD if toggle else RAIL_TOP
    high = 46 if height is None else min(46, (height - top - RAIL_TOP - RAIL_GAP) // len(dests))
    width = RAIL_WIDE if names else RAIL_W
    out = ""
    if toggle:
        turn = "transform:scaleX(-1);" if names else ""
        out += f'<div style="position:absolute;left:{(RAIL_W - 32) // 2}px;top:{RAIL_TOP}px;width:32px;height:32px;display:grid;place-items:center;color:var(--text-2);{turn}">{symbol("chevron_right", size=20)}</div>'
    y = top
    for dest, glyph in dests:
        sel = dest == on
        place = f"bottom:{RAIL_TOP}px" if dest == "settings" else f"top:{y}px"
        n = (badges or {}).get(dest)
        mark = count_badge(n, f"position:absolute;left:34px;top:{max(0, high // 2 - 20)}px") if n else ""
        text = f'<span style="position:absolute;left:{RAIL_W}px;right:12px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;font:500 14px/1.3 var(--body)">{esc(T(NAV[dest][0]))}</span>' if names else ""
        out += (f'<div style="position:absolute;left:0;width:{width}px;height:{high}px;{place};display:flex;align-items:center;color:var(--{"accent-text" if sel else "text-2"})">'
                f'<span style="width:{RAIL_W}px;display:grid;place-items:center">{symbol(glyph, sel, 24)}</span>{text}{mark}</div>')
        y += high
    line = f'<div style="position:absolute;left:16px;right:16px;bottom:{RAIL_TOP + high + RAIL_GAP // 2}px;height:1px;background:var(--border)"></div>'
    return f'<div style="position:absolute;left:0;top:0;bottom:0;width:{width}px;border-right:1px solid var(--border-subtle)">{out}{line}</div>'


# The same pieces as Widgets.SideMenu (the Bank's menu): a surface-1 card of radius 12, rows of 40 with the icon at 24 and the name at 46, a
# pill of secondary-container, child rows of 28. The owner's colours (2026-12-20): what is open, the category that holds it and what
# the pointer is on are in accent-text, as the open icon of the rail.
PILL = "background:var(--secondary-container);"
HOVER = "background:color-mix(in srgb, var(--accent-text) 16%, transparent);"   # Widgets.SIDE_TINT


def row(text, glyph, state="", badge_n=None, new=False, child=False, hover=False, high=40, gap=6):
    """One row of the open menu. state: "pill" (what is on the screen) or "parent" (the open page, whose view has the pill)."""
    ink = "accent-text" if state or hover else "text-2"
    back = PILL if state == "pill" else HOVER if hover else ""
    size, high, font, left, between = (16, 28, "500 12px", 32, 8) if child else (20, high, "500 13px", 14, 12)
    end = count_badge(badge_n) if badge_n else DOT if new else ""
    return (f'<div style="display:flex;align-items:center;gap:{between}px;height:{high}px;margin-bottom:{2 if child else gap}px;padding:0 10px 0 {left}px;border-radius:{high // 2}px;'
            f'font:{font}/1 var(--body);{back}color:var(--{ink})">{symbol(glyph, state != "", size)}'
            f'<span style="flex:1;min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;line-height:1.3">{esc(text)}</span>{end}</div>')


def child_row(item, view):
    """A row under the open page: a view (id, key, icon), or a dict {id, text, picture, note, color, dim, line} for a section of the page (#879): a
    profession of Recipes or a class of Builds, with the game's picture in the game, its count and, when nothing is behind it, greyed and last."""
    if not isinstance(item, dict):
        v, key, glyph = item
        return row(label_of(key), glyph, "pill" if v == view else "", child=True)
    sel, dim = item["id"] == view, item.get("dim")
    ink = "var(--accent-text)" if sel else "var(--text-3)" if dim else item.get("color") or "var(--text-2)"
    line = '<div style="height:1px;margin:3px 6px 5px;background:var(--border)"></div>' if item.get("line") else ""
    return (f'{line}<div style="display:flex;align-items:center;gap:8px;height:28px;margin-bottom:2px;padding:0 10px 0 32px;border-radius:14px;font:500 12px/1 var(--body);{PILL if sel else ""}color:{ink}">'
            f'<span style="flex:none;display:inline-flex;{"opacity:.5;filter:grayscale(1)" if dim else ""}">{item["picture"]}</span>'
            f'<span style="flex:1;min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;line-height:1.3">{esc(item["text"])}</span>'
            f'<span style="font:400 11px/1 var(--body);color:var(--{"on-secondary-container" if sel else "text-3"})">{item.get("note", "")}</span></div>')


def head(text, is_open=True, badge_n=None, new=False, here=False, hover=False, first=True):
    """A category: the one that holds the open page is in the accent; a closed one is dim, its chevron points right."""
    ink = "accent-text" if here or hover else "text-2" if is_open else "text-3"
    end = count_badge(badge_n) if badge_n else DOT if new else ""
    return (f'<div style="display:flex;align-items:center;gap:6px;height:28px;margin:{0 if first else 8}px 0 2px;padding:0 10px 0 6px;border-radius:14px;{HOVER if hover else ""}color:var(--{ink});font:500 11px/1 var(--body);'
            f'letter-spacing:.08em;text-transform:uppercase">{symbol("expand_more" if is_open else "chevron_right", size=16)}<span style="flex:1">{esc(text)}</span>{end}</div>')


def open_menu(groups, on, views=None, view=None, badges=None, new=(), closed=(), hover=None, high=40, gap=6):
    """The rows of the menu with the names: the categories and their pages; the open page with the views it has inside (`views`),
    of which one is on the screen (`view`)."""
    badges = badges or {}
    out = ""
    for i, (name_of, pages) in enumerate(groups):
        shut = name_of in closed
        if name_of:
            hidden = [p[0] for p in pages if p[0] != on]
            total = sum(badges.get(p, 0) for p in hidden) if shut else 0
            out += head(T(CATEGORY[name_of]), not shut, total or None, shut and any(p in new for p in hidden), on in [p[0] for p in pages], hover == name_of, i == 0)
        for pid, key, glyph in pages:
            if shut and pid != on:
                continue
            inside = pid == on and views
            out += row(label_of(key), glyph, "parent" if inside else "pill" if pid == on else "", None if inside else badges.get(pid), pid in new, hover=pid == hover, high=high, gap=2 if inside else gap)
            if inside:
                out += "".join(child_row(v, view) if isinstance(v, dict) else row(label_of(v[1]), v[2], "pill" if v[0] == view else "", badges.get(v[0]), child=True, hover=v[0] == hover) for v in views)
                out += f'<div style="height:{gap}px"></div>'
    return out


def icon_menu(groups, on, views=None, view=None, badges=None, new=(), hover=None, high=40, gap=6):
    """The rows of the menu as icons (SideMenu:SetNarrow): a line between two categories, the views of the open page as smaller icons."""
    badges = badges or {}

    def cell(glyph, pid, state="", size=20, tall=high, space=gap):
        back = PILL if state == "pill" else HOVER if pid == hover else ""
        ink = "accent-text" if state or pid == hover else "text-2"
        mark = count_badge(badges[pid], "position:absolute;left:22px;top:0") if badges.get(pid) else ""
        if pid in new and not mark:
            mark = f'<span style="position:absolute;left:29px;top:5px">{DOT}</span>'.replace("flex:none;", "display:block;")
        return (f'<div style="position:relative;display:grid;place-items:center;height:{tall}px;margin-bottom:{space}px;border-radius:{tall // 2}px;{back}color:var(--{ink})">'
                f'{symbol(glyph, state != "", size)}{mark}</div>')

    def section_cell(item, view):
        return (f'<div style="display:grid;place-items:center;height:28px;margin-bottom:2px;border-radius:14px;{PILL if item["id"] == view else ""}">'
                f'<span style="display:inline-flex;{"opacity:.5;filter:grayscale(1)" if item.get("dim") else ""}">{item["picture"]}</span></div>')

    out = ""
    for i, (_, pages) in enumerate(groups):
        if i:
            out += f'<div style="height:1px;margin:{2 if gap > 2 else 1}px 6px 6px;background:var(--border)"></div>'
        for pid, _, glyph in pages:
            inside = pid == on and views
            out += cell(glyph, pid, "parent" if inside else "pill" if pid == on else "", space=2 if inside else gap)
            if inside:
                out += "".join(section_cell(v, view) if isinstance(v, dict) else cell(v[2], v[0], "pill" if v[0] == view else "", 16, 28, 2) for v in views) + f'<div style="height:{gap}px"></div>'
    return out


def menu_card(rows, width, extra=""):
    return f'<div class="card" style="position:absolute;left:0;top:0;bottom:0;width:{width}px;padding:8px;overflow:hidden;{extra}">{rows}</div>'


def page_bar(dest, title, is_open=True, searchable=True, width=200, before="", after="", text=""):
    """The row at the top as it is today, without the tabs: the button of the menu, the destination and the page, then search, refresh and help."""
    turn = "display:inline-flex;transform:scaleX(-1)" if is_open else "display:inline-flex"
    button = f'<span style="flex:none;width:32px;height:32px;margin-left:16px;border-radius:16px;display:grid;place-items:center;color:var(--text-2)"><span style="{turn}">{symbol("chevron_right", size=20)}</span></span>'
    return (f'<div style="height:48px;display:flex;align-items:center;border-bottom:1px solid var(--border)">{button}<span style="font:600 18px/1 var(--body);white-space:nowrap;margin:0 16px 0 6px">{esc(dest)}</span>'
            f'<span style="font:600 14px/1 var(--body);color:var(--text-2);white-space:nowrap;padding-top:2px">{esc(before + " · ") if before else ""}<span style="color:var(--{"text-2" if is_open else "accent-text"})">{esc(title)}</span></span>'
            f'<span style="flex:1"></span>{search(text, width) if searchable else ""}{icon_button("refresh")}{icon_button("help")}{after}</div>')


def title_bar(short=False):
    find = (f'<span class="btn outlined dense" style="height:32px;padding:0 14px;gap:6px">{symbol("search", size=18)}{esc(T("GSK_BUTTON"))}</span>' if not short else icon_button("search"))
    status = f'<span class="sub">{esc(status_text(31, 1))}</span>' if not short else ""
    return (f'<div class="tbar">{logo(30)}<span class="ttl">{esc(T("WINDOW_TITLE"))}</span>{status}<span class="grow"></span>'
            f'{find}{icon_button("language")}{icon_button("bug_report")}<span class="xbtn">{lib._X}</span></div>')


def window(width, height, dest, menu, bar, body, zoom=1, left=None, top=None, over="", officer=True, rail_badges=None, menu_w=OPEN_W, small=False, names=False):
    """The standalone window at its real size in points, drawn at `zoom`; `names`: the rail with the names beside the icons."""
    left = (1200 - width * zoom) / 2 if left is None else left
    top = (720 - height * zoom) / 2 if top is None else top
    rail_html = real_rail(dest, rail_badges, officer, names, height=height - 54)
    start = (RAIL_WIDE if names else RAIL_W) + PAD
    return (f'<div class="win" style="left:{left / zoom:.1f}px;top:{top / zoom:.1f}px;width:{width}px;height:{height}px;zoom:{zoom}">{title_bar(small)}'
            f'<div class="inner"><div class="pn">{rail_html}<div style="position:absolute;left:{start}px;right:{PAD}px;top:4px;bottom:{PAD}px">{bar}'
            f'<div style="position:absolute;left:0;right:0;top:60px;bottom:0">{menu_card(menu, menu_w)}<div style="position:absolute;left:{menu_w + GAP}px;right:0;top:0;bottom:0;overflow:hidden">{body}</div>{over}</div></div></div></div></div>')


def note(x, y, w, text, title=None):
    top = f'<b style="display:block;font:600 14px/1.3 var(--body);color:var(--text-1);margin-bottom:4px">{esc(title)}</b>' if title else ""
    return f'<div style="position:absolute;left:{x}px;top:{y}px;width:{w}px;font:400 13px/1.45 var(--body);color:var(--text-2)">{top}{text}</div>'


def light(html):
    """The same page with every icon written once, as a variable of the style sheet: five menus of icons were too much for the browser."""
    urls = {}
    html = re.sub(r"url\(data:image/png;base64,[A-Za-z0-9+/=]+\)", lambda m: f"var(--i{urls.setdefault(m.group(0), len(urls))})", html)
    return "<style>:root {" + "".join(f"--i{n}: {url};" for url, n in urls.items()) + "}</style>" + html


# =====================================================================================================================
# The shell of the other previews (issue #755, step 6): every preview that shows a page draws the menu at the side, as the addon does
# =====================================================================================================================
HOME = [(None, [("inbox", "ACT_PAGE_INBOX", "checklist"), ("notices", "NOTICE_PAGE", "notifications"), ("news", "VIEW_NEWS", "campaign"), ("motd", "VIEW_MOTD", "history")])]
EVENTS = [(None, [("schedule", "VIEW_SCHEDULE", "calendar_month"), ("list", "GRP_PAGE_LIST", "group_eye"), ("quests", "VIEW_QUESTS", "explore"), ("rallies", "EVENTS_PAGE_RALLIES", "location_on"), ("availability", "VIEW_AVAILABILITY", "schedule")])]
BUILDS = [(None, [("build", "VIEW_BK_BUILDS", "build"), ("talents", "VIEW_BK_TALENTS", "park"), ("gear", "VIEW_BK_GEAR", "apparel"), ("stats", "VIEW_BK_STATS", "analytics"),
                  ("guides", "VIEW_BK_GUIDES", "school")])]
RAID = [(None, [("season", "VIEW_SEASON", "emoji_events")])]
SETTINGS = [(None, [("settings", "SET_PAGE_GENERAL", "tune"), ("share", "SHARE_TAB", "share"), ("key", "SET_PAGE_KEY", "key"), ("officerkeys", "SET_PAGE_OFFICERKEYS", "key"),
                    ("changeover", "SET_PAGE_CHANGEOVER", "upload"), ("community", "SET_PAGE_COMMUNITY", "celebration"), ("info", "ABOUT_TAB", "info")])]
NAV = {"home": ("NAV_HOME", HOME), "personal": ("NAV_PERSONAL", PERSONAL), "guild": ("NAV_GUILD", GUILD_PAGES), "groups": ("NAV_GROUPS", EVENTS), "professions": ("NAV_PROFESSIONS", PROFESSIONS),
       "economy": ("NAV_ECONOMY", ECONOMY), "build": ("NAV_BUILD", BUILDS), "raid": ("NAV_RAID", RAID), "community": ("NAV_COMMUNITY", COMMUNITY), "officers": ("NAV_OFFICERS", OFFICERS),
       "settings": ("NAV_SETTINGS", SETTINGS)}
ONLY = ("officerkeys", "changeover")   # the Guild Master's page and the officers' page of the change-over: shown only by the previews that open one of them
REP_VIEWS = [("likes", "REP_MODE_LIKES", "favorite"), ("social", "REP_MODE_SOCIAL", "forum"), ("groups", "REP_MODE_GROUPS", "hub"), ("new", "REP_MODE_NEW", "person_search")]


def pages_of(dest, page):
    """The categories and pages that `dest` shows; the pages of ONLY are there only in the preview that opens one of them."""
    return [(name_of, [p for p in pages if p[0] not in ONLY or p[0] == page]) for name_of, pages in NAV[dest][1]]


def shell_inner(view, body, badges=None, rail_badges=None, search_text=None, searchable=True, popout=True, width=168, foot=None, officer=False, views=None, on=None):
    """The rail, the row at the top and the menu as icons, with the body at their right: a narrow panel (the guild window), where the menu is closed to icons.
    `view` is "view" or "view:page"; the page is the part after the colon. `views` and `on`: the rows under the open page and the open one."""
    dest, page = lib.dest_of(view)
    if dest == "groups" and page == "groups":
        page = "list"
    label, _ = NAV[dest]
    groups = pages_of(dest, page)
    title = next(label_of(k) for _, pages in groups for pid, k, _ in pages if pid == page) if any(pid == page for _, pages in groups for pid, _, _ in pages) else page
    bar = page_bar(T(label), title, False, searchable, width, after=icon_button("open_in_new") if popout else "", text=search_text or "")
    menu = menu_card(icon_menu(groups, page, views, on, badges=badges, high=36, gap=2), ICONS_W)
    low = 36 if foot is not None else 16
    return (f'{real_rail(dest, rail_badges, officer, toggle=False)}<div style="position:absolute;left:{RAIL_W + PAD}px;right:{PAD}px;top:4px;bottom:{low}px">{bar}'
            f'<div style="position:absolute;left:0;right:0;top:60px;bottom:0">{menu}<div style="position:absolute;left:{ICONS_W + GAP}px;right:0;top:0;bottom:0;overflow:hidden">{body}</div></div></div>'
            + (f'<div class="pfoot" style="left:{RAIL_W + PAD}px">{esc(foot)}</div>' if foot is not None else ""))


# =====================================================================================================================
# 1. Open: Personal, the fullest destination
# =====================================================================================================================
MINE = [("Fenwick", 60, "ROGUE", "Lantern Company", 3124500, "18/92", "Engineering 300, Mining 300", "-", "Now"), ("Cora", 60, "PRIEST", "Lantern Company", 1287300, "41/84", "Tailoring 300, Enchanting 290", "-", "2 h ago"),
        ("Hollis", 47, "SHAMAN", "Lantern Company", 412000, "12/64", "Leatherworking 225, Skinning 240", "84%", "1 d ago"), ("Wren", 38, "HUNTER", "Lantern Company", 96400, "7/58", "Skinning 190", "150%", "3 d ago"),
        ("Zephyr", 29, "DRUID", "Lantern Company", 31250, "22/44", "Herbalism 140, Alchemy 150", "150%", "6 d ago"), ("Ansel", 22, "PALADIN", "-", 12800, "3/40", "Mining 85", "150%", "12 d ago"),
        ("Sable", 14, "WARLOCK", "-", 4200, "9/34", "-", "150%", "31 d ago")]


def characters_body(part=1, in_card=True):
    rows = [[badge(c) + name(n, c), f'<span class="mono">{lv}</span>', esc(g), coins(gold), f'<span class="mono">{bags}</span>', f'<span style="color:var(--text-2)">{esc(p)}</span>', rest,
             f'<span class="{"green" if seen == "Now" else "muted"}">{esc(seen)}</span>'] for n, lv, c, g, gold, bags, p, rest, seen in MINE]
    cols = [(T("MYCH_COL_NAME"), 130), (T("MYCH_COL_LEVEL"), 78), (T("MYCH_COL_GUILD"), 150), (T("MYCH_COL_GOLD"), 170), (T("MYCH_COL_BAGS"), 74), (T("MYCH_COL_PROFS"), 250), (T("MYCH_COL_REST"), 74), (T("MYCH_COL_SEEN"), 90)]
    tbl = table([(text, round(width * part)) for text, width in cols], rows, sort=1, desc=True).replace('class="tbl"', 'class="tbl tall"')
    return f'<div class="card" style="position:absolute;inset:0;padding:14px;overflow:hidden">{tbl}</div>' if in_card else tbl   # SPEC-10 Q303


@scene("side-menu-personal", "The side menu, open, at 1380 x 720: Personal, ten pages in three categories")
def s_personal():
    menu = open_menu(PERSONAL, "characters", badges={"todo": 2}, new=("diary",), hover="timers")
    return window(1380, 720, "personal", menu, page_bar(T("NAV_PERSONAL"), T("VIEW_MYCH"), width=240), characters_body(), zoom=0.85, rail_badges={"home": 4, "economy": 3, "personal": 2})


@scene("side-menu-guild", "The default window, 1600 x 720: the six pages of Guild, without categories")
def s_guild():
    rows = [roster_row(m, i) for i, m in enumerate(MEMBERS[:14])]
    body = f'<div class="card" style="position:absolute;inset:0;padding:14px;overflow:hidden">{roster_body(rows, toolbar={"grouped": False}, sort=0)}</div>'   # the Roster has no card of its own: the shell's
    return window(1600, 720, "guild", open_menu(GUILD_PAGES, "roster", new=("gblacklist",), hover="reputation"), page_bar(T("NAV_GUILD"), T("VIEW_ROSTER"), width=240), body, zoom=0.74,
                  rail_badges={"home": 4, "economy": 3})


@scene("side-menu-rail-names", "The bar at the left with the names beside the icons: the button at its top, or the switch in Settings, changes the form")
def s_rail_names():
    menu = open_menu(PERSONAL, "characters", badges={"todo": 2}, new=("diary",))
    hinted = f'<div style="position:absolute;left:112px;top:92px;z-index:9">{hint(0, 0, T("RAIL_CLOSE"))}</div>'
    return window(1380, 720, "personal", menu, page_bar(T("NAV_PERSONAL"), T("VIEW_MYCH"), width=240), characters_body(0.9), zoom=0.85, rail_badges={"home": 4, "economy": 3, "personal": 2}, names=True) + hinted


# =====================================================================================================================
# 2. A short destination, and a page that has a menu of its own today: the Bank
# =====================================================================================================================
@scene("side-menu-bank", "Few pages, no categories; the views of the Bank are under its page: one menu, not two")
def s_bank():
    menu = open_menu(ECONOMY, "bank", BANK_VIEWS, "requests", badges={"inbox": 3}, new=("goals",))
    body = f'<div class="card" style="position:absolute;inset:0;padding:14px;overflow:hidden">{items_body()}</div>'
    return window(1160, 680, "economy", menu, page_bar(T("NAV_ECONOMY"), T("VIEW_BANK")), body, rail_badges={"home": 4, "economy": 3})


# =====================================================================================================================
# 3. The professions of Recipes: rows under the open page (#879)
# =====================================================================================================================
PROFS = [("Alchemy", 131, 0), ("Blacksmithing", 214, 1), ("Enchanting", 168, 2), ("Engineering", 152, 3), ("Leatherworking", 226, 4), ("Tailoring", 203, 5), ("Cooking", 84, 6), ("First Aid", 0, 7)]
RECIPES = [("Transmute: Iron to Gold", 4, 225, 2), ("Greater Healing Potion", 3, 215, 3), ("Elixir of the Mongoose", 4, 280, 1), ("Free Action Potion", 3, 150, 4),
           ("Major Healing Potion", 3, 275, 2), ("Elixir of Giants", 3, 245, 1), ("Mana Potion", 1, 160, 5), ("Shadow Protection Potion", 3, 210, 2), ("Swiftness Potion", 1, 60, 6),
           ("Oil of Immolation", 3, 205, 1), ("Elixir of Agility", 3, 185, 3)]
CRAFTERS = [("Brynn", "MAGE", 285, True, "RV_SRC_NATIVE"), ("Sable", "ROGUE", 300, False, None), ("Vesper", "PRIEST", 215, False, None)]


def small_pic(seed, size=16):
    """The picture of a row of the menu: the game's in the game, a tinted square here."""
    return pic(seed).replace('style="', f'style="width:{size}px;height:{size}px;margin:0;vertical-align:0;', 1)


def profession_rows():
    """The professions under the page Recipes, or Levelling: the number of recipes at the right, those with none greyed under a line."""
    return [{"id": n, "text": n, "picture": small_pic(seed), "note": str(total) if total else "", "dim": not total, "line": not total} for n, total, seed in PROFS]


def recipe_rows(open_at=1, name_w=300):
    """The catalogue of a profession: the recipe, the skill it asks for, who can craft it; a click opens the crafters under it."""
    rows = []
    add = f'<span style="display:grid;place-items:center;width:28px;height:28px;margin-left:auto;border-radius:14px;background:var(--secondary-container);color:var(--on-secondary-container)">{symbol("add_shopping_cart", size=16)}</span>'
    ask = add.replace(symbol("add_shopping_cart", size=16), symbol("handyman", size=16))
    for i, (n, q, skill, many) in enumerate(RECIPES):
        rows.append([f'{pic(i + 2, q)}<span style="color:var(--{"accent-text" if i == open_at else "text-1"})">{esc(n)}</span>', f'<span class="muted">{esc(T("CAT_LEVEL", skill))}</span>',
                     f'<span class="green" style="display:block;text-align:right">{esc(T("CR_CRAFTERS", many))}</span>', add])
        if i == open_at:
            for who, c, rank, on, _ in CRAFTERS:
                rows.append([f'<span style="padding-left:28px">{name(who, c)}</span>', f'<span class="muted">Alchemy {rank}/300</span>',
                             f'<span class="green" style="display:block;text-align:right">{esc(T("ONLINE")) if on else ""}</span>', ask if on else ""])
    return table([(T("RV_COL_RECIPE"), name_w), (T("RV_COL_DETAILS"), 230), (T("RV_COL_STATUS"), 130), ("", 50)], rows, sort=0).replace('class="tbl"', 'class="tbl tall"')


def catalogue(field="", narrow=False):
    """The page of the guild's recipes of one profession: its title (or the field that chooses it) and the shopping list, the source, the filters, the table."""
    shop = icon_button("shopping_cart") if narrow else f'<span class="btn tonal dense">{symbol("shopping_cart", size=18)}{esc(T("SHOP_TITLE"))}</span>'
    title = field or f'<b style="font:600 16px/1 var(--body)">{esc(T("CAT_TITLE_OF", "Alchemy"))}</b>'
    return (f'<div style="display:flex;align-items:center;justify-content:space-between;height:36px">{title}{shop}</div>'
            f'<div class="muted small" style="margin:6px 0 6px 2px">{esc(T("CAT_SRC_AGE", "Brynn", T("AGO_HOURS", 2)))}</div>'
            f'<div style="display:flex;align-items:center;gap:8px;height:40px;margin-bottom:4px">{select(T("CAT_F_CRAFTED"), 220 if narrow else 260, True)}{chip(T("CR_ONLINE_ONLY"))}<span class="grow"></span>'
            f'<span class="muted small">{esc(T("CAT_COUNT", 96, 131, 96))}</span></div>{recipe_rows(name_w=250 if narrow else 300)}')


@scene("side-menu-recipes", "The professions of Recipes are rows under the open page, with the number of recipes; a click on a recipe shows who can craft it")
def s_recipes():
    menu = open_menu(PROFESSIONS, "professions", profession_rows(), "Alchemy", badges={"orders": 1})
    body = f'<div class="card" style="position:absolute;inset:0;padding:14px;overflow:hidden">{catalogue()}</div>'
    return window(1160, 680, "professions", menu, page_bar(T("NAV_PROFESSIONS"), T("PAGE_RECIPES")), body, rail_badges={"home": 4, "professions": 1})


# =====================================================================================================================
# 4. As icons: a medium window
# =====================================================================================================================
REPS = [("Argent Dawn", "Cora", "Revered", 62, "ok"), ("Thorium Brotherhood", "Fenwick", "Honored", 31, "ok"), ("Zandalar Tribe", "Cora", "Friendly", 78, "accent"), ("Timbermaw Hold", "Hollis", "Unfriendly", 45, "warn"),
        ("Cenarion Circle", "Zephyr", "Neutral", 12, "accent"), ("Stormwind", "Fenwick", "Exalted", 100, "ok"), ("Ironforge", "Fenwick", "Revered", 88, "ok"), ("Darnassus", "Zephyr", "Honored", 54, "ok"),
        ("Booty Bay", "Fenwick", "Friendly", 23, "accent"), ("Hydraxian Waterlords", "Cora", "Honored", 70, "ok")]
OWNERS = {m[0]: m[2] for m in MINE}


def reps_body():
    rows = [[f'<b style="font-weight:500">{esc(f)}</b>', badge(OWNERS[n]) + name(n, OWNERS[n]), esc(state),
             f'<span style="display:flex;align-items:center;gap:8px"><span class="bar" style="width:120px"><i style="width:{part}%"></i></span><span class="mono small muted">{part}%</span></span>']
            for f, n, state, part, _ in REPS]
    tbl = table([(T("PRG_COL_FACTION"), 220), (T("PRG_COL_CHAR"), 130), (T("PRG_COL_STATE"), 110), ("", 190)], rows, sort=0).replace('class="tbl"', 'class="tbl tall"')
    return f'<div class="card" style="position:absolute;inset:0;padding:14px;overflow:hidden">{tbl}</div>'


def hint(x, y, text, under=None):
    more = f'<div class="small" style="color:var(--text-2);margin-top:3px">{esc(under)}</div>' if under else ""
    return (f'<div style="position:absolute;left:{x}px;top:{y}px;z-index:9;background:var(--surface-3);border-radius:8px;padding:8px 12px;box-shadow:0 12px 30px -8px rgba(0,0,0,.8);'
            f'font:500 13px/1.2 var(--body);white-space:nowrap">{esc(text)}{more}</div>')


@scene("side-menu-icons", "As icons, at 960 x 600: lines between categories, names in the tooltip")
def s_icons():
    menu = icon_menu(PERSONAL, "progress", PROGRESS_VIEWS, "reps", badges={"todo": 2}, new=("diary",), hover="overtime", high=36, gap=2)
    return window(960, 600, "personal", menu, page_bar(T("NAV_PERSONAL"), T("VIEW_PRG") + " · " + T("PRG_MODE_REPS"), False, before="Characters"), reps_body(), rail_badges={"home": 4, "economy": 3, "personal": 2},
                  menu_w=ICONS_W, over=hint(ICONS_W + 4, 290, T("VIEW_OVERTIME"), "History"))


# =====================================================================================================================
# 5. The smallest window: as icons, and opened over the page
# =====================================================================================================================
def small_roster():
    rows = [roster_row(m, i) for i, m in enumerate(MEMBERS[:9])]
    return roster_body(rows, toolbar={"grouped": False, "compact": True}, sort=0)


@scene("side-menu-smallest", "The smallest window, 796 x 460: as icons, and opened over the page")
def s_smallest():
    badges = {"home": 4, "economy": 3}
    closed = window(796, 460, "guild", icon_menu(GUILD_PAGES, "roster", new=("gblacklist",)), page_bar(T("NAV_GUILD"), T("VIEW_ROSTER"), False, width=168), small_roster(), left=12, top=76,
                    rail_badges=badges, menu_w=ICONS_W, small=True)
    shade = '<div style="position:absolute;left:-16px;right:-16px;top:-11px;bottom:-16px;background:var(--scrim);opacity:.6"></div>'
    over = shade + menu_card(open_menu(GUILD_PAGES, "roster", new=("gblacklist",), hover="mentors"), OPEN_W, "box-shadow:0 12px 30px -8px rgba(0,0,0,.9);")
    opened = window(796, 460, "guild", "", page_bar(T("NAV_GUILD"), T("VIEW_ROSTER"), width=168), small_roster(), left=0, top=0, rail_badges=badges, menu_w=ICONS_W, small=True, over=over)
    crop = f'<div style="position:absolute;left:824px;top:76px;width:364px;height:462px;overflow:hidden;border-radius:12px">{opened}</div>'
    return closed + crop + note(16, 552, 740, "The least width of the window is 796 points: 624 of them are the page.", "As icons") \
        + note(828, 552, 350, "One click on the arrow before the name. It closes when a page is chosen, with Esc, or with a click beside it.", "Opened over the page")


# =====================================================================================================================
# 6. The details: long words, closed categories, badges
# =====================================================================================================================
def in_lang(lang, fn):
    back = lib.LANG[0]
    lib.set_lang(lang)
    try:
        return fn()
    finally:
        lib.set_lang(back)


@scene("side-menu-details", "The menu in detail: Officers, closed categories, long German and Russian names")
def s_details():
    home = [(None, [("inbox", "ACT_PAGE_INBOX", "checklist"), ("notices", "NOTICE_PAGE", "notifications"), ("news", "VIEW_NEWS", "campaign"), ("motd", "VIEW_MOTD", "history")])]
    sheets = [
        (open_menu(OFFICERS, "queue", badges={"queue": 3, "toreview": 1}, new=("accounts",), high=36, gap=2), "Officers, eleven pages",
         "A count says how much is waiting; the dot marks a page not opened yet."),
        (open_menu(PERSONAL, "blacklist", badges={"todo": 2}, new=("diary",), closed=("Characters", "History", "Players")), "Closed categories",
         "The count and the dot of what is hidden go up to the category. The open page stays in sight."),
        (in_lang("deDE", lambda: open_menu(home, "motd", badges={"inbox": 4})), "German",
         "The longest name there is. It ends in dots and the tooltip has it whole."),
        (in_lang("deDE", lambda: open_menu(PERSONAL, "todo", [("tasks", "TODO_MODE_TASKS", "checklist"), ("reminders", "TODO_MODE_REMINDERS", "notifications")], "tasks", gap=2)),
         "German, a page with views", "The pill is on what is on the screen; its page and its category have the same colour."),
        (in_lang("ruRU", lambda: open_menu(COMMUNITY, "handbook", badges={"polls": 1}, closed=("Games",), hover="legacy")), "Russian", "One category open, one closed."),
    ]
    out = ""
    for i, (menu, title, text) in enumerate(sheets):
        x = 24 + i * 236
        out += f'<div style="position:absolute;left:{x}px;top:24px;width:{OPEN_W}px;height:572px">{menu_card(menu, OPEN_W)}</div>{note(x + 2, 604, 206, esc(text), title)}'
    return light(out)


# =====================================================================================================================
# 7. The player's choice: at the side or at the top
# =====================================================================================================================
def without_menu(html):
    """A window drawn with the tabs at the top: there is no menu, the page starts at the left edge."""
    empty = menu_card("", OPEN_W)
    assert empty in html
    return html.replace(empty, "").replace(f"left:{OPEN_W + GAP}px;right:0;top:0;bottom:0;overflow:hidden", "left:0;right:0;top:0;bottom:0;overflow:hidden")


def tabs_bar(dest, groups, on, badges=None, hover=None, width=200):
    """The tabs at the top: icons alone, the name in the tooltip (owner, 2026-12-20); the open page's name is written after them, so that they never move."""
    tabs, title = "", ""
    for _, pages in groups:
        for pid, key, glyph in pages:
            sel = pid == on
            title = label_of(key) if sel else title
            mark = count_badge(badges[pid], "position:absolute;left:27px;top:6px") if (badges or {}).get(pid) else ""
            line = '<span style="position:absolute;left:10px;right:10px;bottom:0;height:3px;border-radius:3px 3px 0 0;background:var(--accent)"></span>' if sel else ""
            back = "background:color-mix(in srgb, var(--accent-text) 8%, transparent);" if pid == hover else ""
            tabs += (f'<span style="position:relative;display:grid;place-items:center;width:48px;height:48px;{back}color:var(--{"accent-text" if sel or pid == hover else "text-2"})">'
                     f'{symbol(glyph, sel, 20)}{mark}{line}</span>')
    return (f'<div style="height:48px;display:flex;align-items:center;border-bottom:1px solid var(--border)"><span style="font:600 18px/1 var(--body);margin-right:16px">{esc(dest)}</span>{tabs}'
            f'<span style="font:600 14px/1 var(--body);color:var(--accent-text);margin-left:16px;white-space:nowrap">{esc(title)}</span>'
            f'<span style="flex:1"></span>{search("", width)}{icon_button("refresh")}{icon_button("help")}</div>')


@scene("side-menu-choice", "The player chooses in Settings, Appearance: the pages at the side, or at the top as icons")
def s_choice():
    badges = {"todo": 2}
    rails = {"home": 4, "economy": 3, "personal": 2}
    side = window(1160, 560, "personal", open_menu(PERSONAL, "characters", badges=badges, gap=2), page_bar(T("NAV_PERSONAL"), T("VIEW_MYCH")), characters_body(0.8), zoom=0.49, left=16, top=150, rail_badges=rails)
    # the tabs at their real size: a window of 1160 whose lower part is cut
    tip_at = hint(174, 46 - 60, T("VIEW_TMR"))
    top_form = window(1160, 680, "personal", "", tabs_bar(T("NAV_PERSONAL"), PERSONAL, "characters", badges, "timers"), characters_body(in_card=False), zoom=1, left=20, top=450, rail_badges=rails, over=tip_at)
    top_form = without_menu(top_form)
    setting = (f'<div class="card" style="position:absolute;left:20px;top:20px;width:564px;padding:16px 20px"><h3 style="margin-bottom:12px">{esc(T("VIEW_SETTINGS"))}, {esc(T("SET_LOOK_TITLE"))}</h3>'
               f'<div style="display:flex;align-items:center"><span style="flex:1">{esc(T("SET_LOOK_PAGES"))}</span>{seg([T("SET_LOOK_PAGES_SIDE"), T("SET_LOOK_PAGES_TOP")], 0)}</div></div>')
    return light(setting + side + top_form + note(620, 190, 540, "A menu with categories and names. It can be closed to icons.", "At the side")
                 + note(620, 330, 540, "Icons alone, the name in the tooltip. The name of the open page is written after them, so the icons never move. What does not fit goes behind More.", "At the top (below)"))


@scene("side-menu-narrow", "With the pages at the top, in a page under 700 points: the professions of Recipes are a field in the place of the title")
def s_narrow():
    listed = menu(14, 54, [(f"{n}  {total}" if total else n, i == 0, False) for i, (n, total, _) in enumerate(PROFS)], 240)
    body = f'<div class="card" style="position:absolute;inset:0;padding:14px;overflow:hidden">{catalogue(select("Alchemy  131", 240, value=True), True)}</div>'
    win = window(796, 560, "professions", "", tabs_bar(T("NAV_PROFESSIONS"), PROFESSIONS, "professions", {"orders": 1}, width=150), body, left=12, top=60, rail_badges={"home": 4, "professions": 1}, small=True, over=listed)
    return without_menu(win) + note(836, 70, 340, "The field says the open profession, with the number of its recipes; its list has them all, those with nothing shared last. With the pages at the side there is no field: the professions are rows of the menu.", "Pages at the top, a narrow page") \
        + note(836, 200, 340, "Levelling has the same field, the Diary the characters, and the public profile its steps. When the window gets wider the list is beside the page.", "The same in other pages")
