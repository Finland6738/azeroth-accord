"""Every case of the interface as a design preview, part 2: Reputation (likes, social index, group map, someone new), the guild
bank, Settings, Info and diagnostics, the standalone window and the Italian interface, in the new look. Registered after the scenes
of part 1 (tools/mockup_scenes.py). The data is invented; every text is read from the addon's locale tables."""
import math

from mockup_lib import *  # noqa: F401,F403
import mockup_lib as lib
from mockup_scenes import (scene, MEMBERS, ranks, roster_body, roster_row, zone_of, loc_prof, PROF_IT)  # noqa: F401


# =====================================================================================================================
# Reputation
# =====================================================================================================================
# the badge of a number of likes (View.BADGES), here out of 40 players
REP_BADGES = ((0, "heart_broken"), (4, "kid_star"), (10, "military_tech"), (20, "workspace_premium"), (30, "emoji_events"), (10 ** 6, "crown"))


def rep_frame(on, inner, **kw):
    # the standalone window with the menu of pages at its side open (issue #755): the views of Reputation are under its page, and the card of the open one
    import mockup_sidemenu as sm
    menu = sm.open_menu(sm.GUILD_PAGES, "reputation", sm.REP_VIEWS, on)
    body = f'<div class="card" style="position:absolute;inset:0;padding:14px;overflow:hidden">{inner}</div>'
    bar = sm.page_bar(T("NAV_GUILD"), T("VIEW_REPUTATION"), searchable=kw.get("searchable", True), text=kw.get("search_text") or "")
    return sm.window(1160, 680, "guild", menu, bar, body, left=20, top=20)


def tinted(glyph, filled, color):
    return f'<span style="color:{color};display:inline-block;vertical-align:middle">{symbol(glyph, filled)}</span>'


def likes_body(limit=22, scroll=True):
    people = sorted([m for m in MEMBERS if m[9] > 0], key=lambda m: -m[9])[:limit - 2] + [m for m in MEMBERS if m[9] == 0][:2]
    hearts = {"Aldric": tinted("favorite", True, "var(--accent-text)"), "Cora": tinted("schedule", False, "var(--text-3)"),
              "Lyra": tinted("check", False, "var(--accent-text)"), "Fenwick": ""}
    rows = ""
    for i, m in enumerate(people):
        n, c, likes = m[0], m[2], m[9]
        icon = next(g for top, g in REP_BADGES if likes <= top)
        extra = ' <span class="muted">+2</span>' if n in ("Brynn", "Aldric", "Dunstan") else ""
        you = f' <span class="muted">{esc(T("REP_NAME_YOU", "").strip())}</span>' if n == "Fenwick" else ""
        tag = "" if i % 4 == 3 else f"{n}#{1000 + (i * 977) % 9000}"
        discord = "" if i % 3 == 1 else f"{n.lower()}.{c.lower()[:3]}"
        online = m[5]
        last = f'<span class="green">{esc(T("ONLINE"))}</span>' if online else f'<span class="muted">{esc(T("AGO_HOURS", 1 + i % 20))}</span>'
        rows += (f'<tr><td style="width:46px">{hearts.get(n, tinted("favorite", False, "var(--text-2)"))}</td>'
                 f'<td style="width:230px"><span style="display:inline-block;width:26px;vertical-align:middle">{tinted(icon, True, color_of(c))}</span>{name(n, c)}{extra}{you}</td>'
                 f'<td style="width:170px;color:var(--text-2)">{esc(tag)}</td><td style="width:150px;color:var(--text-2)">{esc(discord)}</td>'
                 f'<td style="width:110px">{last}</td><td class="mono" style="text-align:right;color:var(--accent-text)">{likes}</td></tr>')
    cols = [(46, "", ""), (230, "REP_COL_NAME", ""), (170, "REP_COL_BATTLETAG", ""), (150, "REP_COL_DISCORD", ""), (110, "COL_LAST_ONLINE", ""),
            (0, "REP_COL_LIKES", "sorted")]
    head = "".join(f'<th class="{k}" style="{f"width:{w}px;text-align:left" if w else "text-align:right"}">{esc(T(key)) if key else ""}</th>' for w, key, k in cols)
    return (f'<div class="muted small" style="margin:0 0 8px 2px">{esc(T("REP_LIKES_EXPLAIN"))}</div>'
            f'<div style="position:relative"><table class="tbl tall"><thead><tr>{head}</tr></thead><tbody>{rows}</tbody></table>{scrollbar(70, 90) if scroll else ""}</div>')


@scene("reputation-likes", "Reputation: its views under the open page; likes with a badge in the class colour, the shared contacts, and the heart")
def s_likes():
    return rep_frame("likes", likes_body(13), search_text="", peers=9)


@scene("reputation-social-index", "Reputation, Social: your own index, what it measures, and (officers) every player's index")
def s_social():
    own = card(f'<h2>{esc(T("SOC_YOURS"))}</h2><div style="font:600 28px/1.2 var(--mono);color:var(--accent-text)">68 <span class="muted" style="font-size:14px">/ 100</span></div>'
               f'<div class="bar" style="margin:6px 0 10px"><i style="width:68%"></i></div>'
               f'<div class="small" style="color:var(--text-2)">{esc(T("SOC_EFFECTIVE", 6.4, 38))}<br>{esc(T("SOC_DISTINCT", 17))}<br><span class="muted">{esc(T("SOC_MINUTES", T("SOC_HOURS", 14.2)))}</span></div>'
               f'<div class="small" style="margin-top:10px;color:var(--text-2)">{esc(T("SOC_TOP"))}<br>' + "".join(f'<span class="muted">{esc(T("SOC_TOP_LINE", n, p))}</span><br>' for n, p in (("Brynn", 24), ("Dunstan", 18), ("Lyra", 14), ("Fenwick", 11), ("Cora", 9))) + '</div>',
               "width:300px;padding:4px 6px;border:none;background:none;box-shadow:none")
    explain = card(f'<h2>{esc(T("SOC_TIP_TITLE"))}</h2><div class="small muted">{esc(T("SOC_TIP_1"))}<br><br>{esc(T("SOC_TIP_2"))}<br><br>{esc(T("SOC_TIP_3"))}</div>', "width:300px;margin-top:12px;padding:4px 6px;border:none;background:none;box-shadow:none")
    people = [("Lyra", "MAGE", 91, 9.8, 29), ("Brynn", "MAGE", 84, 8.6, 25), ("Dunstan", "PALADIN", 77, 7.5, 22), ("Fenwick", "ROGUE", 68, 6.4, 17), ("Aldric", "WARRIOR", 61, 5.8, 21),
              ("Cora", "PRIEST", 55, 5.1, 14), ("Hollis", "SHAMAN", 49, 4.4, 12), ("Ulric", "WARRIOR", 44, 3.9, 11), ("Zephyr", "DRUID", 38, 3.2, 9), ("Orrin", "PALADIN", 30, 2.6, 8),
              ("Wren", "HUNTER", 24, 2.0, 7), ("Quill", "WARLOCK", 0, 0, 0)]
    rows = ""
    for n, c, idx, eff, part in people:
        txt = f"{idx}  ·  {eff:.1f}  ·  {part}" if idx else "-"  # the table's columns: index, effective, partners
        rows += (f'<div style="height:28px;line-height:28px;border-top:1px solid var(--border-subtle);{"color:var(--text-3)" if not idx else ""}">{badge(c)}{name(n, c)}'
                 f'<span style="float:right" class="small muted">{esc(txt)}</span></div>')
    lst = card(f'<h2>{esc(T("SOC_LIST_TITLE"))}</h2><div class="muted small" style="margin-bottom:8px">{esc(T("SOC_LIST_NOTE"))}</div>{rows}', "flex:1;min-width:0;padding:4px 6px;border:none;background:none;box-shadow:none")
    body = f'<div style="display:flex;gap:16px;align-items:flex-start"><div>{own}{explain}</div>{lst}</div>'
    return rep_frame("social", body, peers=9)


# the graph's tokens of the dark themes (UI/Theme.lua, ui-style.md §9.14: Obsidian's graph view)
GRAPH_DARK = {"bg": "#1E1E1E", "line": "rgba(255,255,255,.13)", "dim": "rgba(255,255,255,.035)", "text": "#A0A0A0", "text-hi": "#EDEDED",
              "accent": "#9B7BF7", "series": ["#E0676B", "#D4A857", "#A6D46A", "#5CC45F", "#55D0AE", "#5AAEDB", "#7D74E6", "#A55DE0", "#DB5DA7"]}


def graph_layout(nodes, edges):
    """Data/GroupMap.lua's layout (Obsidian's forces: centre 0.52, repel 10, link 1, distance 250; then the collision pass)."""
    n = len(nodes)
    deg = [0] * n
    for a, b in edges:
        deg[a] += 1
        deg[b] += 1
    r = [6 + 5 * math.sqrt(d) for d in deg]
    gold = math.pi * (3 - math.sqrt(5))
    x = [10 * math.sqrt(0.5 + i) * math.cos(i * gold) for i in range(n)]
    y = [10 * math.sqrt(0.5 + i) * math.sin(i * gold) for i in range(n)]
    vx, vy = [0.0] * n, [0.0] * n
    links = [(a, b, 1 / min(deg[a], deg[b]), deg[a] / (deg[a] + deg[b])) for a, b in edges]
    alpha, decay = 1.0, 1 - 0.001 ** (1 / 300)
    for _ in range(300):
        alpha -= alpha * decay
        for a, b, k, bias in links:
            dx, dy = x[b] + vx[b] - x[a] - vx[a], y[b] + vy[b] - y[a] - vy[a]
            d = max(1e-6, math.hypot(dx, dy))
            f = (d - 250) / d * alpha * k
            dx, dy = dx * f, dy * f
            vx[b] -= dx * bias; vy[b] -= dy * bias; vx[a] += dx * (1 - bias); vy[a] += dy * (1 - bias)
        rep = -10 * 300 * alpha
        for i in range(n - 1):
            for j in range(i + 1, n):
                dx, dy = x[j] - x[i], y[j] - y[i]
                f = rep / max(25, dx * dx + dy * dy)
                vx[i] += dx * f; vy[i] += dy * f; vx[j] -= dx * f; vy[j] -= dy * f
        c = 0.52 * 0.12 * alpha
        for i in range(n):
            vx[i] = (vx[i] - x[i] * c) * 0.6
            vy[i] = (vy[i] - y[i] * c * 1.6) * 0.6
            x[i] += vx[i]; y[i] += vy[i]
    for _ in range(60):
        moved = False
        for i in range(n - 1):
            for j in range(i + 1, n):
                dx, dy = x[j] - x[i], y[j] - y[i]
                d = max(1e-6, math.hypot(dx, dy))
                need = r[i] + r[j] + 8
                if d < need:
                    p = (need - d) / d / 2
                    x[i] -= dx * p; y[i] -= dy * p; x[j] += dx * p; y[j] += dy * p
                    moved = True
        if not moved:
            break
    return x, y, r, deg


@scene("reputation-group-map", "Reputation, Groups (officers): how mixed the guild is, its players as a graph (the pointer on one), and the table of the groups")
def s_groups():
    groups = [["Aldric", "Brynn", "Dunstan", "Lyra", "Fenwick", "Cora", "Tamsin", "Bram", "Ilsa"], ["Hollis", "Ulric", "Wren", "Zephyr", "Orrin", "Quill", "Pell"],
              ["Elowen", "Garrick", "Isolde", "Sable", "Vesper"], ["Joren", "Kestrel", "Maren", "Nyx", "Rowan"]]
    names = [n for g in groups for n in g]
    comm = {n: i for i, g in enumerate(groups) for n in g}
    idx = {n: i for i, n in enumerate(names)}
    pairs = set()
    for g in groups:
        for k, n in enumerate(g[1:], 1):
            pairs.add((g[0], n))
            if k % 2 == 0:
                pairs.add((g[k - 1], n))
        if len(g) > 6:
            pairs.add((g[1], g[4])); pairs.add((g[1], g[5])); pairs.add((g[1], g[6]))
    pairs |= {("Aldric", "Hollis"), ("Brynn", "Elowen"), ("Ulric", "Joren"), ("Garrick", "Maren"), ("Dunstan", "Wren")}
    edges = sorted((min(idx[a], idx[b]), max(idx[a], idx[b])) for a, b in pairs)
    x, y, r, deg = graph_layout(names, edges)
    W, Hh, pad = 860, 300, 24
    x0, x1 = min(x[i] - r[i] for i in range(len(x))), max(x[i] + r[i] for i in range(len(x)))
    y0, y1 = min(y[i] - r[i] for i in range(len(y))), max(y[i] + r[i] for i in range(len(y)))
    sc = min((W - 2 * pad) / (x1 - x0), (Hh - 2 * pad) / (y1 - y0))
    sx = [W / 2 + (v - (x0 + x1) / 2) * sc for v in x]
    sy = [Hh / 2 + (v - (y0 + y1) / 2) * sc for v in y]
    gd = GRAPH_DARK
    hov = idx["Aldric"]
    near = {hov} | {b if a == hov else a for a, b in edges if hov in (a, b)}
    svg = ""
    for a, b in edges:
        on = hov in (a, b)
        svg += f'<line x1="{sx[a]:.1f}" y1="{sy[a]:.1f}" x2="{sx[b]:.1f}" y2="{sy[b]:.1f}" stroke="{gd["accent"] if on else gd["dim"]}" stroke-width="{1.5 if on else 1}"/>'
    for i, n in enumerate(names):
        col = gd["accent"] if i == hov else gd["series"][comm[n]]
        svg += f'<circle cx="{sx[i]:.1f}" cy="{sy[i]:.1f}" r="{max(1.2, r[i] * sc):.1f}" fill="{col}" opacity="{1 if i in near else 0.15}"/>'
    svg += (f'<text x="{sx[hov]:.1f}" y="{sy[hov] + r[hov] * sc + 15:.1f}" text-anchor="middle" fill="{gd["text-hi"]}" '
            f'style="font:500 13px var(--body)">Aldric</text>')
    partners = sorted([b if a == hov else a for a, b in edges if hov in (a, b)], key=lambda j: -deg[j])[:5]
    tip_lines = [T("MAP_NODE", 1, deg[hov], T("SOC_HOURS", 61.5))] + [
        (T("MAP_PARTNER_OTHER", names[j], comm[names[j]] + 1, T("SOC_HOURS", 14.5 - k)) if comm[names[j]] != 0 else T("MAP_PARTNER", names[j], T("SOC_HOURS", 14.5 - k)))
        for k, j in enumerate(partners)]
    left = sx[hov] < W / 2
    tip = (f'<div style="position:absolute;top:8px;{"right" if left else "left"}:8px;background:var(--surface-3);border-radius:12px;padding:12px 16px;'
           f'box-shadow:0 6px 18px rgba(0,0,0,.45);font-size:12px;min-width:200px"><div style="color:var(--accent-text);font-weight:500;margin-bottom:6px">Aldric</div>'
           + "".join(f'<div style="color:var(--text-1);line-height:18px">{esc(t)}</div>' for t in tip_lines) + "</div>")
    ctrl = (f'<div style="position:absolute;right:10px;bottom:8px;display:flex;gap:6px;align-items:center;color:{gd["text-hi"]}">'
            f'{symbol("remove", False)}{symbol("add", False)}<span style="color:var(--accent-text);font:500 13px var(--body);margin-left:6px">{esc(T("MAP_FIT"))}</span></div>'
            f'<div style="position:absolute;left:12px;bottom:10px;color:{gd["text"]};font-size:11px">{esc(T("MAP_HINT"))}</div>')
    canvas = (f'<div style="position:relative;height:{Hh}px;background:{gd["bg"]};border-radius:12px;overflow:hidden">'
              f'<svg width="100%" height="{Hh}" viewBox="0 0 {W} {Hh}" preserveAspectRatio="xMidYMid meet" style="display:block">{svg}</svg>{tip}{ctrl}</div>')
    lines = [(T("MAP_MIXING_MEDIUM", 0.41), "head"), (T("MAP_SUMMARY", 26, 4, T("SOC_HOURS", 211.3)), "muted")]
    rows = "".join(f'<div class="{"gold" if k == "head" else "muted"} {"small" if k == "muted" else ""}" style="height:20px;line-height:20px;{"font-weight:600;font-size:14px;" if k == "head" else ""}">{esc(t)}</div>' for t, k in lines)
    table_rows = [(1, 9, "Aldric, Brynn, Dunstan, Lyra, Fenwick, Cora" + T("MAP_MORE", 3), 74.5, 21.1), (2, 7, "Hollis, Ulric, Wren, Zephyr, Orrin, Quill" + T("MAP_MORE", 1), 38.0, 17.2),
                  (3, 5, "Elowen, Garrick, Isolde, Sable, Vesper", 12.6, 9.8), (4, 5, "Joren, Kestrel, Maren, Nyx, Rowan", 9.1, 14.0)]
    head = (f'<th style="text-align:right;width:40px">#</th><th style="text-align:right;width:80px">{esc(T("MAP_COL_PLAYERS"))}</th><th style="text-align:left">{esc(T("MAP_COL_WHO"))}</th>'
            f'<th style="text-align:right;width:140px">{esc(T("MAP_COL_INSIDE"))}</th><th style="text-align:right;width:120px">{esc(T("MAP_COL_OUTSIDE"))}</th>')
    trs = "".join(f'<tr><td class="mono" style="text-align:right;color:{gd["series"][n - 1]}">{n}</td><td class="mono" style="text-align:right">{size}</td><td>{esc(who)}</td>'
                  f'<td class="mono" style="text-align:right">{esc(T("SOC_HOURS", ins))}</td><td class="mono" style="text-align:right">{esc(T("SOC_HOURS", out))}</td></tr>'
                  for n, size, who, ins, out in table_rows)
    body = (f'{canvas}<div style="margin-top:10px">{rows}</div>'
            f'<table class="tbl" style="margin-top:6px"><thead><tr class="small muted">{head}</tr></thead><tbody>{trs}</tbody></table>')
    return rep_frame("groups", body, peers=9)


@scene("reputation-someone-new", "Reputation, Someone new: guildmates online you have played with least; Whisper and Invite are your clicks")
def s_new():
    data = [("Hollis", "SHAMAN", 60, 5, "Winterspring"), ("Quill", "WARLOCK", 60, 0, "Ironforge"), ("Orrin", "PALADIN", 59, 8, "Orgrimmar"), ("Wren", "HUNTER", 60, 12, "E. Plaguelands"),
            ("Zephyr", "DRUID", 60, 21, "Darnassus"), ("Ulric", "WARRIOR", 60, 27, "Burning Steppes")]
    data.sort(key=lambda d: d[3])
    rows = ""
    for n, c, lv, mins, z in data:
        together = T("NEW_NEVER") if mins == 0 else T("NEW_MINUTES", mins)
        rows += (f'<tr><td style="width:190px">{badge(c)}{name(n, c)}</td><td class="mono" style="width:60px;text-align:right">{lv}</td>'
                 f'<td class="muted">{esc(z)}</td><td class="muted" style="width:120px">{esc(together)}</td>'
                 f'<td style="text-align:right">{btn(T("NEW_WHISPER"), "outlined", small=True, icon="chat")} {btn(T("NEW_INVITE"), small=True, icon="person_check")}</td></tr>')
    head = (f'<th style="text-align:left">{esc(T("COL_NAME"))}</th><th style="text-align:right">{esc(T("COL_LEVEL"))}</th>'
            f'<th style="text-align:left">{esc(T("COL_ZONE"))}</th><th class="sorted asc" style="text-align:left">{esc(T("NEW_COL_TOGETHER"))}</th><th style="width:270px"></th>')
    body = (f'<div class="muted small" style="margin:0 0 8px 2px">{esc(T("NEW_EXPLAIN", 5, 30))}</div>'
            f'<table class="tbl tall"><thead><tr class="small muted">{head}</tr></thead><tbody>{rows}</tbody></table>')
    return rep_frame("new", body, peers=9)


# =====================================================================================================================
# Bank
# =====================================================================================================================
TABS = ["Consumables", "Materials", "Gear", "Recipes", "Officers"]
ITEMS = [("Linen Cloth", 1), ("Wool Cloth", 1), ("Silk Cloth", 2), ("Mageweave Cloth", 2), ("Runecloth", 2), ("Light Leather", 1), ("Iron Bar", 1), ("Mithril Bar", 2),
         ("Thorium Bar", 3), ("Peacebloom", 1), ("Firebloom", 2), ("Sungrass", 2), ("Mountain Silversage", 3), ("Heavy Leather", 1), ("Crystal Vial", 1), ("Greater Healing Potion", 2),
         ("Major Mana Potion", 3), ("Elixir of the Mongoose", 3), ("Flask of the Titans", 4), ("Black Lotus", 4), ("Arcane Crystal", 3), ("Righteous Orb", 3), ("Large Brilliant Shard", 3)]


# the icons of a request row's buttons (Assets.ACTIONS)
REQ_ICONS = {"BANKREQ_CANCEL": "cancel", "BANKREQ_APPROVE": "check", "BANKREQ_REJECT": "close", "BANKREQ_FULFILL": "done_all"}


def req_button(key):
    return (f'<span class="btn tonal sm" style="padding:0 8px;gap:4px;display:inline-flex;align-items:center;vertical-align:middle">'
            f'{symbol(REQ_ICONS[key], size=16)}{esc(T(key))}</span>')


def bank_frame(on, inner, badge_n=None, **kw):
    # the standalone window with the menu of pages open (issue #755): the views of the Bank are under its page, every one in one card
    import mockup_sidemenu as sm
    menu = sm.open_menu(sm.ECONOMY, "bank", sm.BANK_VIEWS, on, badges={"inbox": badge_n} if badge_n else None)
    body = f'<div class="card" style="position:absolute;inset:0;padding:14px;overflow:hidden">{inner}</div>'
    bar = sm.page_bar(T("NAV_ECONOMY"), T("VIEW_BANK"), searchable=kw.get("searchable", True), text=kw.get("search_text") or "")
    return sm.window(1160, 680, "economy", menu, bar, body, left=20, top=20, rail_badges={"economy": badge_n} if badge_n else None)


QUALITY_COLOR = {1: "#ffffff", 2: "#1eff00", 3: "#4a9bff", 4: "#c46bff"}


def bank_tabs_body(tabs_lang=None):
    grid = ""
    for r in range(7):
        row = ""
        for c in range(14):
            k = r * 14 + c
            if k < 78 and (k * 7) % 11 != 3:
                row += slot(k + 3, 1 + (k * 5) % 40 if k % 3 else 1, 2 if k % 9 == 0 else 3 if k % 17 == 0 else 4 if k == 31 else 1)
            else:
                row += slot()
        grid += f'<div style="display:flex;gap:4px;margin-bottom:4px">{row}</div>'
    tabbtns = "".join(chip(t, "sel" if i == 0 else "", small=True) + " " for i, t in enumerate(TABS[:4]))
    tipbox = tip(566, 150, '<div class="gold" style="font-size:14px">Flask of the Titans</div><div class="small" style="margin-top:2px">Binds when picked up</div>'
                 '<div class="green small" style="margin-top:4px">Use: Increases your maximum health for 2 hours.</div>'
                 f'<div class="muted small" style="margin-top:6px">{esc(T("BANK_TAB_COUNT", TABS[0], 4))}</div>', 230)
    return (f'<div style="display:flex;gap:8px;margin-bottom:10px">{tabbtns}</div>'
            f'<div style="margin-bottom:4px"><b>{esc(T("BANK_MONEY", "", T("BANK_SEEN_BY", T("AGO_HOURS", 3), "Brynn")).replace("  ", " "))}</b>'
            f'<span style="margin-left:6px">{coins(2845610)}</span></div>'
            f'<div class="muted small" style="margin-bottom:10px">{esc(T("BANK_TAB_SEEN", T("BANK_SEEN_BY", T("AGO_HOURS", 3), "Brynn"), 63))}</div>'
            f'<div class="card sm" style="width:570px;padding:10px;position:relative">{grid}</div>{tipbox}')


@scene("bank-tabs", "Bank, Tabs: the tab as the game draws it (14 x 7 slots), the guild money, and who read it and when")
def s_bank_tabs():
    return bank_frame("tabs", bank_tabs_body(), badge_n=3)


ITEMS_IT = ["Stoffa di lino", "Stoffa di lana", "Stoffa di seta", "Stoffa di magistrama", "Stoffa runica", "Cuoio leggero", "Barra di ferro", "Barra di mithril",
            "Barra di torio", "Fiore di pace", "Bocciolo di fuoco", "Erbasole", "Fogliargenta montana", "Cuoio pesante", "Fiala di cristallo", "Pozione di cura superiore",
            "Pozione di mana maggiore", "Elisir della mangusta", "Ampolla dei titani", "Loto nero", "Cristallo arcano", "Globo dei giusti", "Scheggia brillante grande"]


def items_body(panel=False, chosen=8):
    """The Requests page: every item of the bank with its Request button; with `panel`, the side panel open on one."""
    names = ITEMS_IT if lib.LANG[0] == "itIT" else [n for n, _ in ITEMS]
    rows = ""
    for i, (_, q) in enumerate(ITEMS[:15]):
        total = 8 + (i * 37) % 260
        where = ", ".join(f"{TABS[(i + k) % 4]} x{max(1, total // (k + 2))}" for k in range(1 + i % (1 if panel else 3)))
        ask = f'{symbol("assignment", size=16)}' + ("" if panel else esc(T("BANKREQ_ASK")))
        rows += (f'<tr class="{"sel" if panel and i == chosen else ""}" style="{"background:var(--secondary-container)" if panel and i == chosen else ""}">'
                 f'<td>{pic(i + 1, q)}</td><td><span class="tint" style="{tint(QUALITY_COLOR[q])}">{esc(names[i])}</span></td>'
                 f'<td class="mono" style="text-align:right;color:var(--accent-text)">{total}</td><td class="muted small">{esc(where)}</td>'
                 f'<td style="text-align:right"><span class="btn tonal sm" style="padding:0 8px;gap:4px;display:inline-flex;align-items:center">{ask}</span></td></tr>')
    new = f'<span class="btn tonal sm" style="display:inline-flex;align-items:center;gap:6px;white-space:nowrap">{symbol("add", size=16)}{esc(T("BANKREQ_NEW"))}</span>'
    head = (f'<th colspan="2" class="sorted asc" style="width:{42 if panel else 34}%">{esc(T("BANK_COL_ITEM"))}</th><th style="width:{17 if panel else 10}%;text-align:right">{esc(T("BANK_COL_TOTAL"))}</th>'
            f'<th>{esc(T("BANK_COL_WHERE"))}</th><th style="width:{64 if panel else 112}px"></th>')
    cols = f'<colgroup><col style="width:38px"><col style="width:{36 if panel else 29}%"><col style="width:{17 if panel else 10}%"><col><col style="width:{64 if panel else 112}px"></colgroup>'
    page = (f'<div style="display:flex;gap:12px;align-items:center;margin:0 0 8px 2px"><span class="muted small" style="flex:1">{esc(T("BANK_ITEMS_EXPLAIN"))}</span>{new}</div>'
            f'<div style="position:relative"><table class="tbl">{cols}<thead><tr>{head}</tr></thead><tbody>{rows}</tbody></table>{scrollbar(34, 120)}</div>')
    if not panel:
        return page
    return f'<div style="position:absolute;left:14px;right:326px;top:14px;bottom:14px;overflow:hidden">{page}</div>{request_panel(names[chosen])}'


def request_panel(item):
    """The side panel of a request (Widgets.SideSheet): the item of the row loaded, Send at the foot."""
    kinds = "".join(chip(T("BANKREQ_KIND_" + k), "sel" if k == "WITHDRAW" else "", small=True) + " " for k in ("WITHDRAW", "DEPOSIT", "DONATION"))

    def field(label, value, width):
        return f'<div style="margin-top:12px"><div class="small muted" style="margin-bottom:4px">{esc(label)}</div>{edit(value, width)}</div>'

    reason = "Per salire in Ingegneria" if lib.LANG[0] == "itIT" else "Engineering skill-up"
    return (f'<div class="card" style="position:absolute;right:0;top:0;bottom:0;width:314px;padding:16px;box-sizing:border-box;background:var(--surface-1);box-shadow:var(--shadow, 0 4px 18px rgba(0,0,0,.45))">'
            f'<div style="display:flex;align-items:center"><span style="font:600 18px/1 var(--body);flex:1">{esc(T("BANKREQ_NEW"))}</span>{symbol("close", size=18)}</div>'
            f'<div style="margin-top:14px;display:flex;gap:6px;flex-wrap:wrap">{kinds}</div><div class="muted small" style="margin-top:8px">{esc(T("BANKREQ_TIP_WITHDRAW"))}</div>'
            f'{field(T("BANKREQ_ITEM_BANK"), item, 280)}'
            f'<div class="small muted" style="margin-top:6px">{esc(T("BANKREQ_STOCK", 34))}<span class="mono" style="margin-left:12px">{esc(T("AGO_HOURS", 3))}</span></div>'
            f'<div style="display:flex;gap:8px">{field(T("BANKREQ_AMOUNT_ITEM"), "20", 136)}{field(T("BANKREQ_GIFT"), "2", 136)}</div>'
            f'{field(T("BANKREQ_REASON"), reason, 280)}'
            f'<div style="position:absolute;left:16px;right:16px;bottom:16px">{btn(T("BANKREQ_SEND"), "filled", dense=True, extra="style=width:100%")}</div></div>')


@scene("bank-requests-accord", "Bank, Requests in the Accord theme: every item once with its total, where it is and its Request button", theme="accord")
def s_bank_requests_accord():
    return bank_frame("requests", items_body(), badge_n=3, search_text="")


LOG = [("Brynn", "MAGE", "deposit", "Greater Healing Potion", 20, 1, "12 min"), ("Fenwick", "ROGUE", "withdraw", "Thorium Bar", 15, 2, "40 min"),
       ("Aldric", "WARRIOR", "deposit", "Mithril Bar", 60, 2, "2 h"), ("Cora", "PRIEST", "deposit", "", 150000, 0, "3 h"), ("Dunstan", "PALADIN", "withdraw", "Large Brilliant Shard", 4, 3, "5 h"),
       ("Lyra", "MAGE", "deposit", "Runecloth", 200, 2, "6 h"), ("Hollis", "SHAMAN", "move", "Heavy Leather", 40, 2, "9 h"), ("Ulric", "WARRIOR", "repair", "", 18400, 0, "1 d"),
       ("Brynn", "MAGE", "deposit", "Mountain Silversage", 30, 2, "1 d"), ("Wren", "HUNTER", "withdraw", "Light Leather", 25, 2, "1 d"), ("Zephyr", "DRUID", "deposit", "Sungrass", 45, 2, "2 d"),
       ("Aldric", "WARRIOR", "deposit", "", 500000, 0, "2 d"), ("Orrin", "PALADIN", "deposit", "Righteous Orb", 6, 3, "3 d"), ("Sable", "ROGUE", "withdraw", "Black Lotus", 2, 3, "3 d")]
KIND_COLOR = {"deposit": "green", "withdraw": "red", "move": "muted", "repair": "muted"}


@scene("bank-log", "Bank, Log: the game's short log merged over every visit of guildmates with the addon, without duplicates")
def s_bank_log():
    rows = ""
    for n, c, kind, item, cnt, tab, when in LOG:
        what = (esc(item) + f" x{cnt}") if item else coins(cnt)
        tabname = T("BANKLOG_MONEY") if tab == 0 else TABS[tab - 1]
        rows += (f'<tr><td class="muted mono small">{esc(when)}</td><td class="muted">{esc(tabname)}</td><td>{esc(n)}</td>'
                 f'<td class="{KIND_COLOR[kind]}">{esc(T("BANKLOG_KIND_" + kind.upper()))}</td><td>{what}</td><td class="mono muted" style="text-align:right">{1 + len(n) * 7 % 5}</td></tr>')
    head = (f'<th class="sorted" style="width:96px">{esc(T("BANKLOG_COL_WHEN"))}</th><th style="width:120px">{esc(T("BANKLOG_COL_TAB"))}</th><th style="width:150px">{esc(T("BANKLOG_COL_WHO"))}</th>'
            f'<th style="width:120px">{esc(T("BANKLOG_COL_WHAT"))}</th><th>{esc(T("BANKLOG_COL_DETAIL"))}</th><th style="width:56px;text-align:right">{symbol("visibility", size=16)}</th>')
    body = f'<div style="position:relative"><table class="tbl"><thead><tr>{head}</tr></thead><tbody>{rows}</tbody></table>{scrollbar(34, 150)}</div>'
    return bank_frame("log", body, badge_n=3, search_text="")


@scene("bank-donations", "Bank, Donations: deposits per player over 30 days, 365 days or all time, by gold or by items")
def s_bank_donations():
    data = [("Aldric", "WARRIOR", 1250000, 240), ("Lyra", "MAGE", 640000, 410), ("Brynn", "MAGE", 420000, 188), ("Cora", "PRIEST", 380000, 52), ("Dunstan", "PALADIN", 210000, 96),
            ("Hollis", "SHAMAN", 160000, 133), ("Zephyr", "DRUID", 95000, 120), ("Ulric", "WARRIOR", 60000, 41), ("Wren", "HUNTER", 42000, 77), ("Orrin", "PALADIN", 18000, 22)]
    rows = "".join(f'<tr><td class="muted mono" style="text-align:right">{i + 1}</td><td>{badge(c)}{name(n, c)}</td><td style="text-align:right">{coins(g)}</td>'
                   f'<td class="mono" style="text-align:right">{esc(T("BANKLOG_ITEMS_N", items))}</td><td class="muted" style="text-align:right">{esc(T("BANKLOG_DEPOSITS", items // 6))}</td></tr>'
                   for i, (n, c, g, items) in enumerate(data))
    bar = tools(chip(T("BANKLOG_D30"), "sel", True), chip(T("BANKLOG_D365"), "", True), chip(T("BANKLOG_ALL"), "", True))
    head = (f'<th style="width:40px;text-align:right">#</th><th>{esc(T("BANKLOG_COL_WHO"))}</th><th style="width:150px;text-align:right" class="sorted">{esc(T("BANKLOG_COL_GOLD"))}</th>'
            f'<th style="width:130px;text-align:right">{esc(T("BANKLOG_COL_ITEMS"))}</th><th style="width:150px;text-align:right">{esc(T("BANKLOG_COL_DEPOSITS"))}</th>')
    return bank_frame("donations", f'{bar}<table class="tbl"><thead><tr>{head}</tr></thead><tbody>{rows}</tbody></table>', badge_n=3)


@scene("bank-money", "Bank, Money: the guild's money over the last 30 days, from the money records that reached this client")
def s_bank_money():
    vals = [int(2400000 + 380000 * math.sin(i / 3.2) + i * 18000 + (i % 5) * 26000) for i in range(30)]
    lo, hi = min(vals), max(vals)
    bars = "".join(f'<div style="flex:1;margin:0 3px;background:var(--accent);height:{40 + (v - lo) * 270 // (hi - lo)}px;border-radius:3px 3px 0 0"></div>' for v in vals)
    inner = (f'<h2>{esc(T("BANKLOG_MONEY_TITLE", 30))}</h2>'
             f'<div style="display:flex;align-items:flex-end;height:310px;padding:8px 8px 0;margin-top:8px;background:var(--surface-2);border-radius:12px;box-shadow:inset 0 -1px 0 var(--border)">{bars}</div>'
             f'<div style="display:flex;justify-content:space-between;margin-top:10px" class="small"><span class="muted">{esc(T("BANKLOG_LOW", ""))}{coins(lo)}</span><span class="muted">{esc(T("BANKLOG_HIGH", ""))}{coins(hi)}</span></div>')
    body = f'{tools(chip("30", "sel", True), chip("90", "", True))}{card(inner, "width:716px;padding:20px 24px")}'
    return bank_frame("money", body, badge_n=3)


# the tips of the requests, in copper, by requester (a withdrawal of an item only)
GIFTS = {"Fenwick": 20000, "Cora": 50000}
# when each waiting request was made, as the officers' list writes it
DATES = {"Fenwick": "2026-11-25 18:12", "Cora": "2026-11-25 15:40", "Lyra": "2026-11-25 11:05"}


def money(copper):
    return T("BANK_GOLD", copper // 10000)


REQS = [("Fenwick", "ROGUE", "withdraw", "Thorium Bar x20", "open", "Engineering skill-up", "2 h"), ("Cora", "PRIEST", "withdraw", "Major Mana Potion x10", "approved", "Raid night", "5 h"),
        ("Lyra", "MAGE", "donation", "Runecloth x200", "open", "", "9 h"), ("Hollis", "SHAMAN", "deposit", "Heavy Leather x60", "fulfilled", "", "1 d"),
        ("Wren", "HUNTER", "withdraw", "500 gold", "rejected", "Not this week", "1 d"), ("Zephyr", "DRUID", "withdraw", "Sungrass x30", "fulfilled", "", "2 d"),
        ("Ulric", "WARRIOR", "withdraw", "Black Lotus x1", "cancelled", "", "3 d")]
STATUS_COLOR = {"open": "gold", "approved": "green", "fulfilled": "green", "rejected": "red", "cancelled": "muted"}


# the ranks of the requesters (BANK-28) as the previews show them: name -> icon, drawn in the class colour
RANK_OF = {"Lyra": "eco", "Cora": "back_hand", "Wren": "redeem", "Hollis": "savings", "Fenwick": "money_bag", "Zephyr": "back_hand",
           "Ulric": "eco"}


def requester(n, c, officer):
    """The requester's cell: officers see the rank's icon before the name."""
    if not officer:
        return name(n, c)
    return (f'<span style="display:inline-flex;align-items:center;gap:6px;vertical-align:middle;color:{color_of(c)}">'
            f'{symbol(RANK_OF[n], True, 18)}{name(n, c)}</span>')


@scene("bank-requests", "Bank, Requests: Request on an item's row opens the side panel with that item loaded")
def s_bank_requests():
    return bank_frame("requests", items_body(True), badge_n=3, search_text="")


@scene("bank-requests-aurora", "Bank, Requests in the light theme Aurora, with the request panel open", theme="aurora")
def s_bank_requests_aurora():
    return bank_frame("requests", items_body(True), badge_n=3, search_text="")


@scene("bank-inbox", "Bank, Inbox as an officer sees it: the requests, the buttons, the counters and a chat line per new request")
def s_bank_inbox():
    head = "".join(f'<th class="{kind}" style="{style}">{esc(T(key))}</th>' for key, kind, style in (
        ("BANKREQ_COL_DATE", "sorted asc", "width:124px;text-align:left"), ("BANKREQ_COL_WHO", "", "width:92px;text-align:left"),
        ("BANKREQ_COL_ITEM", "", "width:134px;text-align:left"), ("BANKREQ_COL_COUNT", "", "width:44px;text-align:right"),
        ("BANKREQ_COL_GIFT", "", "width:42px;text-align:right"), ("BANKREQ_COL_STATUS", "", "width:80px;text-align:left"),
        ("BANKREQ_COL_DETAIL", "", "text-align:left")))
    head += '<th style="width:200px"></th>'   # the buttons
    rows = ""
    waiting = [r for r in REQS if r[4] in ("open", "approved")]
    for n, c, kind, what, st, note, when in reversed(waiting):
        item, qty = what.rsplit(" x", 1)
        looks = esc(T("BANKREQ_KIND_" + kind.upper()) + (" - " + note if note else ""))
        cls = "muted"
        if st == "approved":
            cls = "green"
            looks = esc(T("BANKREQ_LOOKS_DONE", "Cora", what, T("AGO_MINUTES", 35))) + "&nbsp;&nbsp; " + esc(T("BANKREQ_LOOKS_PAID", "Cora", money(GIFTS["Cora"]), T("AGO_MINUTES", 20)))
        acts = (req_button("BANKREQ_APPROVE") + " " + req_button("BANKREQ_REJECT")) if st == "open" else req_button("BANKREQ_FULFILL")
        gift = money(GIFTS[n]) if n in GIFTS else "-"
        rows += (f'<tr><td class="muted mono small">{esc(DATES[n])}</td><td>{requester(n, c, True)}</td><td>{esc(item)}</td>'
                 f'<td class="mono" style="text-align:right">{esc(qty)}</td><td class="mono gold" style="text-align:right">{esc(gift)}</td>'
                 f'<td class="{STATUS_COLOR[st]} small">{esc(T("BANKREQ_STATUS_" + st.upper()))}</td><td class="{cls} small">{looks}</td>'
                 f'<td style="text-align:right;white-space:nowrap">{acts}</td></tr>')
    chat = ('<div style="position:absolute;left:46px;bottom:74px;width:520px;padding:8px 10px;background:rgba(0,0,0,.62);border-radius:4px;font:13px/1.5 \'Segoe UI\',Arial,sans-serif;color:#fff;z-index:40">'
            f'<div><span style="color:#d4af37">{esc(T("ADDON_TITLE"))}</span> {esc(T("BANKNOTE_NEW", "Fenwick", "Thorium Bar x20"))}</div>'
            f'<div><span style="color:#d4af37">{esc(T("ADDON_TITLE"))}</span> {esc(T("BANKNOTE_NEW", "Lyra", "Runecloth x200"))}</div></div>')
    body = (f'<div class="muted small" style="margin:0 0 8px 2px">{esc(T("BANKREQ_INBOX_EXPLAIN"))}</div>'
            f'<div style="display:flex;gap:8px;margin-bottom:10px">{chk(T("BANKREQ_ONLY_MINE"), icon="person")}{chk(T("BANKREQ_SHOW_CLOSED"), icon="inventory_2")}</div>'
            f'<style>.tbl td, .tbl th {{ padding-left: 5px !important; padding-right: 5px !important }}</style><table class="tbl"><thead><tr class="small muted">{head}</tr></thead><tbody>{rows}</tbody></table>')
    return bank_frame("inbox", body, badge_n=3) + chat


# =====================================================================================================================
# Settings and Info
# =====================================================================================================================
COLUMN = 524   # a column of the cards in the window of these previews: two of them (SettingsView.Grid: at least 420 each, up to three)


def srow(label, control):
    return f'<div style="display:flex;align-items:center;gap:12px;min-height:32px"><span style="flex:1">{esc(label)}</span>{control}</div>'


def scard(inner, title="", icon=None):
    """A card of the Settings and Info pages: padding 24, its title with the icon in the accent."""
    mark = f'<span style="color:var(--accent-text);display:inline-flex">{symbol(icon, False, 20)}</span>' if icon else ""
    top = f'<div style="display:flex;align-items:center;gap:8px;font:600 15px/1.2 var(--body);margin-bottom:8px">{mark}{esc(title)}</div>' if title else ""
    return card(top + inner, "padding:20px 24px;margin-bottom:16px")


def eyebrow(text):
    return f'<div style="margin:14px 0 4px;font:500 11px/1 var(--body);letter-spacing:.08em;text-transform:uppercase;color:var(--accent-text)">{esc(text)}</div>'


def quiet(text, tone="text-3"):
    return f'<div class="small" style="color:var(--{tone});margin-top:6px">{esc(text)}</div>'


def settings_cards():
    """The cards of Settings, General, in the order of UI/Settings.lua, by name."""
    language = {"enUS": "English", "itIT": "Italiano"}[lib.LANG[0]]
    out = {}
    out["look"] = scard(quiet(T("SET_LOOK_TEXT")) + '<div style="display:grid;gap:8px;margin-top:12px">'
                        + srow(T("SET_LANG"), select(T("SET_LANG_AUTO"), 250)) + quiet(T("SET_LANG_NOW", language, language) + " " + T("SET_LANG_NAMES"))
                        + srow(T("SET_LOOK_THEME"), seg([T("THEME_NEBULA"), T("THEME_AURORA"), T("THEME_ACCORD")], 0))
                        + srow(T("SET_LOOK_SCALE"), select(T("SET_LOOK_SCALE_VALUE", 100), 110)) + srow(T("SET_LOOK_VISION"), select(T("SET_LOOK_VISION_NORMAL"), 250))
                        + srow(T("SET_LOOK_EFFECTS"), switch(True)) + srow(T("SET_LOOK_ANIMATIONS"), switch(True))
                        + srow(T("SET_LOOK_PAGES"), seg([T("SET_LOOK_PAGES_SIDE"), T("SET_LOOK_PAGES_TOP")], 0))
                        + srow(T("SET_LOOK_RAIL_LABELS"), switch(False)) + srow(T("SET_LOOK_MINIMAP"), switch(True)) + srow(T("SET_LOOK_GUILD_PANEL"), switch(False))
                        + srow(T("SET_LOOK_LOGOS"), switch(True)) + srow(T("SET_LOOK_FONT"), seg([T("SET_LOOK_FONT_ADDON"), T("SET_LOOK_FONT_GAME")], 0))
                        + quiet(T("SET_LOOK_FONT_NOTE")) + f'<div>{btn(T("SET_RESTORE"), "text", dense=True, icon="refresh")}</div></div>', T("SET_LOOK_TITLE"), "palette")
    out["contacts"] = scard(f'<div style="color:var(--text-2)">{esc(T("SET_CONTACTS_TEXT"))}</div><div style="margin-top:12px;font-weight:500">{esc(T("SET_BATTLETAG", "Fenwick#6082"))}</div>'
                            f'{quiet(T("SET_DISCORD"))}<div style="display:flex;gap:10px;margin-top:6px">{edit("fenwick_clockwork", 240)}{btn(T("SET_SAVE"), dense=True, icon="save")}</div>'
                            f'{quiet(T("SET_DISCORD_NATIVE"))}', T("SET_CONTACTS"), "contacts")
    out["main"] = scard(f'<div style="color:var(--text-2)">{esc(T("SET_MAIN_TEXT"))}</div><div style="margin:12px 0 10px;font-weight:500">{esc(T("SET_MAIN_CURRENT", "Fenwick", 60))}</div>'
                        f'{btn(T("SET_MAIN_CHOOSE"), dense=True, icon="star")}', T("SET_MAIN_TITLE"), "star")
    out["absence"] = scard(f'<div style="color:var(--text-2)">{esc(T("SET_ABSENCE_TEXT"))}</div><div style="margin:12px 0 10px">{esc(T("ABS_NONE"))}</div>'
                           f'<div style="display:flex;gap:10px">{edit(T("ABS_DATE_HINT"), 150, muted=True)}{btn(T("ABS_SAVE"), dense=True, icon="save")}{btn(T("ABS_CLEAR"), "outlined", dense=True)}</div>', T("ABS_TITLE"), "event_busy")
    modules = [("NOTICE_MODULE_OFFICER", (True, True, False), []), ("ACT_PROVIDER_GROUPS", (True, True, True), ["SET_NOTICE_GROUPS_APPLICANT", "SET_NOTICE_GROUPS_ANSWER", "SET_NOTICE_GROUPS_MATCH"]),
               ("VIEW_SCHEDULE", (True, True, False), ["SET_NOTICE_EVT_NEW", "SET_NOTICE_EVT_CHANGED", "SET_NOTICE_EVT_PLACE", "SET_NOTICE_EVT_SOON"])]
    lines = ""
    for key, outs, kinds in modules:
        lines += eyebrow(T(key)) + "".join(srow(T("SET_NOTICE_" + o), switch(on)) for o, on in zip(("CHAT", "TOAST", "SOUND"), outs)) + "".join(srow(T(k), switch(True)) for k in kinds)
    lines += eyebrow(T("SET_QUIET")) + srow(T("SET_QUIET"), switch(False)) + srow(T("SET_QUIET_FROM"), select("22:00", 110)) + srow(T("SET_QUIET_TO"), select("08:00", 110)) + srow(T("SET_QUIET_INSTANCES"), switch(True))
    out["notices"] = scard(lines + quiet(T("SET_NOTIFY_NOTE_CENTRE")), T("SET_NOTIFY_TITLE"), "notifications")
    out["words"] = scard(f'<div style="color:var(--text-2)">{esc(T("CW_TEXT"))}</div><div style="margin:8px 0">{srow(T("CW_NAME"), switch(True))}</div>'
                         f'<div style="display:flex;gap:10px">{edit(T("CW_HINT"), 200, muted=True)}{btn(T("CW_ADD"), dense=True, icon="add")}</div>', T("CW_TITLE"), "forum")
    cols = [("COL_NAME", True, True), ("COL_LEVEL", True, False), ("COL_CLASS", True, False), ("COL_RANK", True, False), ("COL_ZONE", False, False), ("COL_LAST_ONLINE", True, False),
            ("COL_PROF1", True, False), ("COL_PROF2", True, False), ("COL_ADDON", True, False)]
    out["columns"] = scard(f'<div style="color:var(--text-2)">{esc(T("SET_COLUMNS_TEXT"))}</div><div style="display:flex;flex-wrap:wrap;gap:4px 8px;margin-top:10px">{"".join(chk(T(k), on, always) for k, on, always in cols)}</div>'
                           f'<div style="margin-top:8px">{btn(T("SET_RESTORE"), "text", dense=True, icon="refresh")}</div>', T("SET_COLUMNS_TITLE"), "view_column")
    sizes = [T("SET_DATA_ACCOUNT", "412.8 KB", 1), T("SET_DATA_CHAR", "1.9 KB"), T("SET_DATA_GUILD", "1.8 MB"),
             "   " + T("SET_DATA_PART_RECORDS", "coplay", "1.3 MB", 980), "   " + T("SET_DATA_PART_RECORDS", "likes", "212.4 KB", 790),
             "   " + T("SET_DATA_PART_RECORDS", "recipes", "176.0 KB", 312), "   " + T("SET_DATA_PART_RECORDS", "accounts", "88.2 KB", 164), "   " + T("SET_DATA_PART_RECORDS", "bank", "31.5 KB", 37)]
    out["data"] = scard(f'<div style="color:var(--text-2)">{esc(T("SET_DATA_TEXT"))}</div><div class="small mono" style="color:var(--text-2);line-height:1.6;white-space:pre;margin-top:10px">{esc(chr(10).join(sizes))}</div>'
                        f'{quiet(T("SET_SYNC_PAUSE_NOTE"))}', T("SET_DATA_TITLE"), "database")
    out["backup"] = scard(f'<div style="color:var(--text-2)">{esc(T("SET_BACKUP_TEXT"))}</div><div class="small" style="color:var(--warn);margin:10px 0">{esc(T("BACKUP_WARNING"))}</div>'
                          f'<div style="display:flex;gap:10px">{btn(T("SET_BACKUP_EXPORT"), dense=True, icon="file_export")}{btn(T("SET_BACKUP_IMPORT"), "outlined", dense=True)}</div>', T("SET_BACKUP_TITLE"), "backup")
    return out


def settings_window(page, left, right, offset=0):
    """The Settings destination in the window of its own, with the cards in two columns; `offset`: how far the page is scrolled."""
    import mockup_sidemenu as sm
    title = dict((pid, T(key)) for _, pages in sm.SETTINGS for pid, key, _ in pages)[page]
    cols = "".join(f'<div style="width:{COLUMN}px;margin-top:-{offset}px">{"".join(c)}</div>' for c in (left, right))
    return sm.light(sm.window(1380, 760, "settings", sm.open_menu(sm.pages_of("settings", page), page), sm.page_bar(T("NAV_SETTINGS"), title, searchable=False),
                              f'<div style="display:flex;gap:16px;align-items:flex-start">{cols}</div>', zoom=0.85))


def settings_top():
    c = settings_cards()
    return settings_window("settings", [c["look"], c["words"]], [c["contacts"], c["main"], c["absence"], c["notices"]])


@scene("settings", "Settings: the appearance (language, theme, size, colour vision, menu of pages), your contacts, your main and your absence")
def s_settings():
    return settings_top()


@scene("settings-saved-data", "Settings, lower part: the notices by subject and the quiet hours, the Roster columns, the saved data and the backup")
def s_settings_data():
    c = settings_cards()
    return settings_window("settings", [c["notices"]], [c["words"], c["columns"], c["data"], c["backup"]])


NEBULA_LOGO = {"nebula": "nebula-logo-dark.png", "accord": "nebula-logo-dark.png", "aurora": "nebula-logo-light.png"}


def about_cards(theme="nebula"):
    """The Info page: its cards, as UI/About.lua builds them (the logo of the guild follows the theme); the news of the release are the second
    one (mockup_news.about_news)."""
    logo_img = f'<img src="{lib.ASSETS}/logo-source.webp" alt="" width="72" height="72" style="border-radius:50%;box-shadow:0 0 18px var(--glow-accent)">'
    c1 = scard(f'<div style="display:flex;gap:16px;align-items:flex-start">{logo_img}<div><div style="font:700 15px/1 var(--display);letter-spacing:.1em;color:var(--accent-text);margin-top:10px;text-transform:uppercase">{esc(T("ADDON_TITLE"))}</div>'
               f'<div class="small muted" style="margin-top:8px">{esc(T("ABOUT_VERSION", "1.0.1"))}</div></div></div>'
               f'<div style="margin-top:16px;color:var(--text-2)">{esc(T("ABOUT_PURPOSE"))}</div><div style="margin-top:8px;color:var(--text-2)">{esc(T("ABOUT_PURPOSE2"))}</div>')
    nebula = f'<img src="{lib.ASSETS}/{NEBULA_LOGO[theme]}" alt="" width="64" height="64">'
    source = lambda text: f'<div style="margin-top:10px;color:var(--text-2)">{esc(text)}</div>'  # noqa: E731
    c2 = scard(f'<div style="margin-top:4px">{esc(T("ABOUT_MADE_BY", "Finland"))}</div>'
               f'<div style="display:flex;gap:16px;align-items:flex-start;margin-top:12px">{nebula}<div style="flex:1"><div style="margin-top:4px">{esc(T("ABOUT_GUILD", "NEBULA"))}</div>'
               f'<div class="small muted" style="margin-top:6px">{esc(T("ABOUT_PERMISSION", "NEBULA"))}</div></div></div>'
               + source(T("ABOUT_ICONS", "Apache-2.0", "github.com/google/material-design-icons")), T("ABOUT_CREDITS"))
    links = [("repo", "https://github.com/Finland6738/azeroth-accord"), ("issues", "https://github.com/Finland6738/azeroth-accord/issues"),
             ("kofi", "https://ko-fi.com/finland6738")]
    lb = "".join(f'<div style="margin-top:12px;color:var(--text-2)" class="small">{esc(T("ABOUT_LINK_" + k.upper()))}</div><div style="margin-top:4px">{edit(u, 476)}</div>' for k, u in links)
    c3 = scard(f'<div class="small muted">{esc(T("ABOUT_LINKS_HINT"))}</div>{lb}', T("ABOUT_LINKS"))
    c4 = scard(f'<div style="color:var(--text-2)">{esc(T("ABOUT_LICENSE", "GPL-3.0"))}</div>'
               f'<div style="margin-top:8px;color:var(--text-2)">{esc(T("ABOUT_THIRD"))}</div><div class="small muted" style="margin-top:12px">{esc(T("ABOUT_DISCLAIMER"))}</div>', T("ABOUT_LEGAL"))
    return [c1, c2, c3, c4]


def about_window(theme="nebula", tip=False):
    from mockup_news import about_news   # it imports this module, so only here
    c1, c2, c3, c4 = about_cards(theme)
    return settings_window("info", [c1, c2, c4], [about_news(lib.LANG[0], tip=tip), c3])


@scene("about", "Settings, Info: the version and what is new in it, who made the addon and with whom, the links to copy and the licence")
def s_about():
    return about_window()


@scene("about-aurora", "Settings, Info in the light theme Aurora, with the light NEBULA logo in the credits", theme="aurora")
def s_about_aurora():
    return about_window("aurora")


@scene("diagnostics-box", "/accord debug: the report in a box, already selected, to paste into a bug report (no names)")
def s_diag():
    lines = ["Azeroth Accord diagnostics", "addon: 1.0.1", "client: 1.60.1 (build 70170)", "interface: 16001", "project id: 99 (WoW Forever)", "locale: enUS", "role: officer", "guild size: 214", "",
             "== Sending ==", "sending: allowed", "", "== Last errors ==", "no addon errors recorded this session", "", "== Compat ==", "Client: 1.60.1 (build 70170), interface 16001, project id 99 (Forever)",
             "Features:", "  [available] guildTab - Blizzard layout recognised", "  [available] clubProfessions", "  [unknown] guildRecipesNative - not asked yet", "  [available] officerAddonChannel",
             "APIs: 78 available, 0 missing, 0 restricted, 0 error", "", "== Saved data ==", "AzerothAccordDB: schema found 2, current 2, about 1.8 MB", "AzerothAccordCharDB: schema found 2, current 2, about 1.9 KB",
             "Memory: about 18.4 MB in use by the addon (the game's figure)", "Saved data: no problems", "", "== Store ==", "Store: accounts 164, contacts 160, recipes 312, coplay 980, likes 790, bank 37, bankreq 24"]
    text = esc("\n".join(lines))
    box = (f'<div class="dialog" style="left:280px;top:40px;width:640px;height:610px">'
           f'<div style="display:flex;align-items:center"><span style="font:600 18px/1 var(--body)">{esc(T("DIAG_TITLE"))}</span></div>'
           f'<div class="small muted" style="margin:8px 0 10px">{esc(T("DIAG_HINT"))}</div>'
           f'<div class="edit" style="display:block;height:456px;padding:10px 12px;overflow:hidden"><pre class="mono" style="margin:0;font-size:11.5px;line-height:1.45;color:var(--text-1);background:color-mix(in srgb, var(--accent) 28%, transparent);display:inline-block;padding:0 3px;white-space:pre-wrap">{text}</pre></div>'
           f'<div style="position:absolute;left:24px;right:24px;bottom:24px;display:flex;align-items:center">{btn(T("DIAG_SELECT"), "outlined", icon="select_all")}<span class="grow" style="text-align:center"><span class="muted small">{esc(T("DIAG_SIZE", len(lines), len(chr(10).join(lines))))}</span></span>{btn(T("DIAG_CLOSE"), "filled", extra="style=width:110px")}</div></div>')
    return f'<div style="position:absolute;inset:0;background:var(--scrim)"></div>{box}'


@scene("window-standalone", "The window of its own (/accord, the minimap button, Pop out): you can move it and resize it, and it has a title bar")
def s_window():
    return rep_frame("likes", likes_body(14), peers=9)


# =====================================================================================================================
# Italian interface
# =====================================================================================================================
class it_guild:
    """The guild window of the Italian previews: the guild is Italian too."""
    def __enter__(self):
        lib.GUILD, lib.SUB = "Compagnia della Lanterna", "Gilda"

    def __exit__(self, *a):
        lib.GUILD, lib.SUB = "Lantern Company", "Guild"


@scene("it-roster", "Interfaccia italiana: il Roster nella scheda Accord della finestra di gilda", lang="itIT")
def s_it_roster():
    ms = sorted(MEMBERS, key=lambda m: -m[1])
    rows = [roster_row(m, i) for i, m in enumerate(ms)]
    with it_guild():
        return full("roster", roster_body(rows, sort=1, desc=True, sel=(2,)), peers=9, ago=1)


@scene("it-bank-requests", "Interfaccia italiana: la pagina Richieste della banca con il pannello aperto su un oggetto", lang="itIT")
def s_it_bank():
    with it_guild():
        return bank_frame("requests", items_body(True), badge_n=3, search_text="")


@scene("it-settings", "Interfaccia italiana: la pagina Impostazioni con la scheda Aspetto", lang="itIT")
def s_it_settings():
    with it_guild():
        return settings_top()


@scene("it-about", "Interfaccia italiana: la pagina Info con i crediti, i link da copiare e la licenza", lang="itIT")
def s_it_about():
    with it_guild():
        return about_window()
