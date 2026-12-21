"""The design previews of the guild events (SPEC-30, issue #710, milestone M32). The list of events and the card of an event with the
sign-ups by role are built and switched off until M32.7 (M32.4), and so are the form (M32.5) and the line-up (M32.6): their texts are read from the
locale tables, and they are drawn as the addon draws them. The attendance (M32.8) and the warnings (M32.9) are built
and switched off too, and read their texts the same way. Registered after the scenes of the new sync engine. Original layout in Accord's own pieces; invented data."""
from mockup_lib import *  # noqa: F401,F403
import mockup_lib as lib
from mockup_scenes import scene
from mockup_scenes2 import symbol

NOT_BUILT = "approved, not built yet"
BUILT = "built, off until M32.7"
WIDE = "<style>.win { left: 20px; top: 20px; width: 1160px; height: 680px; }</style>"   # the standalone window, near its default size
EVENTS_TABS = ["Schedule", "Group finder", "Quests", "Rallies", "Availability"]
OFFICER_TABS = ["Inactive", "Queue", "Timeline", "Trials", "Attendance", "Warnings"]

CLASS_OF = {"Aldric": "WARRIOR", "Brynn": "MAGE", "Cora": "PRIEST", "Dunstan": "PALADIN", "Elowen": "DRUID", "Fenwick": "ROGUE", "Garrick": "HUNTER", "Hollis": "SHAMAN",
            "Isolde": "WARLOCK", "Joren": "WARRIOR", "Kestrel": "HUNTER", "Lyra": "MAGE", "Maren": "PRIEST", "Nyx": "ROGUE", "Orrin": "PALADIN", "Perrin": "DRUID", "Quill": "WARLOCK",
            "Rowan": "SHAMAN", "Sable": "ROGUE", "Tamsin": "MAGE", "Ulric": "WARRIOR", "Vesper": "PRIEST", "Wren": "HUNTER", "Yorick": "WARLOCK", "Zephyr": "DRUID", "Ansel": "PALADIN",
            "Bram": "WARRIOR", "Cedric": "MAGE"}
ROLE_ICON = {"tank": "shield", "healer": "medical_services", "melee": "swords", "ranged": "swords"}


def ico(glyph, token="text-2", size=16, filled=False):
    return f'<span style="color:var(--{token});display:inline-flex;vertical-align:-3px">{symbol(glyph, filled, size)}</span>'


def who(n, extra=""):
    c = CLASS_OF[n]
    return f'<span style="white-space:nowrap">{badge(c)}{name(n, c)}{extra}</span>'


def label(text):
    return f'<div style="font:500 12px/1 var(--body);color:var(--text-2);margin-bottom:6px">{esc(text)}</div>'


def head(text):
    return f'<b style="font:600 16px/1 var(--body)">{esc(text)}</b>'


def window(view, dest, tabs, on, body, searchable=True, officer=False, badge_n=None):
    """The standalone window with the pages this feature proposes (SPEC-30 §9.1, Q298): the row of tabs of today, whose pages would be
    the entries of the side menu of issue #755."""
    row = "".join(f'<div class="tab{" on" if t == on else ""}">{esc(t)}</div>' for t in tabs)
    right = search("", 200) if searchable else ""
    bar = f'<div class="tabbar"><div class="dest">{esc(dest)}</div>{row}<div class="right">{right}</div></div>'
    top = (f'<div class="tbar">{logo(30)}<span class="ttl">{esc(T("WINDOW_TITLE"))}</span><span class="sub">{esc(status_text(31, 1))}</span><span class="grow"></span>'
           f'<span class="xbtn">{lib._X}</span></div>')
    badges = {"groups": badge_n} if badge_n else None
    return WIDE + (f'<div class="win">{top}<div class="inner"><div class="pn">{rail(view, badges, officer=officer)}{bar}'
                   f'<div class="pbody" style="bottom:16px"><div class="rel">{body}</div></div></div></div></div>')


def events_window(on, body, **kw):
    return window("rallies", "Events", EVENTS_TABS, on, body, **kw)


def officers_window(on, body, **kw):
    return window("inactive", "Officers", OFFICER_TABS, on, body, officer=True, **kw)


def fill(n, of):
    part = min(100, round(n * 100 / of)) if of else 0
    return (f'<span style="display:inline-flex;align-items:center;gap:8px"><span class="mono" style="font-size:12px;min-width:38px">{n}/{of}</span>'
            f'<span class="bar" style="width:44px;display:inline-block"><i style="width:{part}%"></i></span></span>')


def kind(official):
    if official:
        return f'{ico("shield_person", "accent-text")} <b style="font-weight:600">Official</b>'
    return f'{ico("group", "text-3")} <span style="color:var(--text-2)">Member run</span>'


MINE = {"yes": ("event_available", "ok", "Coming"), "late": ("schedule", "warn", "Late"), "maybe": ("help", "warn", "Tentative"),
        "bench": ("hourglass_top", "text-2", "Reserve 2"), "no": ("event_busy", "text-3", "Not coming"), None: (None, "accent-text", "No answer yet")}


def mine(k):
    glyph, token, text = MINE[k]
    return (ico(glyph, token) + " " if glyph else "") + f'<span style="color:var(--{token})">{esc(text)}</span>'


def tall(html):
    return html.replace('class="tbl"', 'class="tbl tall"')


# =====================================================================================================================
# The list
# =====================================================================================================================
EVENTS = [
    (True, "Molten Core, first half", "Molten Core", "2026-12-24 20:30", "Aldric", 29, 40, "yes", "Open"),
    (False, "Scholomance, two quick runs", "Scholomance", "2026-12-25 15:00", "Wren", 5, 5, "bench", "Full"),
    (True, "Zul'Gurub", "Zul'Gurub", "2026-12-26 20:30", "Cora", 18, 20, "late", "Open"),
    (False, "Warsong Gulch evening", "Warsong Gulch", "2026-12-27 21:00", "Fenwick", 7, 10, None, "Open"),
    (True, "Molten Core, second half", "Molten Core", "2026-12-28 20:30", "Aldric", 12, 40, None, "Open"),
    (False, "Alts in Stratholme", "Stratholme", "2026-12-29 18:00", "Hollis", 3, 5, "no", "Open"),
    (True, "Onyxia", "Onyxia's Lair", "2026-12-30 20:30", "Brynn", 4, 40, None, "Closed"),
    (False, "Fishing contest", "Stranglethorn Vale", "2027-01-03 14:00", "Zephyr", 9, 0, "maybe", "Open"),
]


def schedule_window(body, searchable=True):
    """The page Schedule in the standalone window at its default size, with the menu of pages at the side (M32.4)."""
    from mockup_sidemenu import EVENTS as PAGES, light, open_menu, page_bar, window as real_window   # here: that file reads this one's neighbours first
    pages = [(None, [("schedule", "VIEW_SCHEDULE", "calendar_month")] + PAGES[0][1])]
    bar = page_bar(T("NAV_GROUPS"), T("VIEW_SCHEDULE"), searchable=searchable, width=240)
    return light(real_window(1380, 720, "groups", open_menu(pages, "schedule"), bar, body, zoom=0.85, officer=False, rail_badges={"home": 2}))


def official(yes):
    if yes:
        return f'<span style="color:var(--accent-text);white-space:nowrap">{ico("shield_person", "accent-text", filled=True)} {esc(T("EVT_OFFICIAL"))}</span>'
    return f'<span style="color:var(--text-2);white-space:nowrap">{ico("group", filled=True)} {esc(T("EVT_RUN"))}</span>'


ANSWER = {"yes": ("event_available", "ok", "EVT_COMING"), "late": ("schedule", "warn", "EVT_LATE"), "maybe": ("help", "warn", "EVT_TENTATIVE"), "no": ("event_busy", "text-3", "EVT_ABSENT")}


def answered(k):
    if k is None:
        return f'<span style="color:var(--accent-text)">{esc(T("EVENTS_ANSWER_NONE"))}</span>'
    glyph, token, text = ("hourglass_top", "text-2", T("EVT_RESERVE_N", 2)) if k == "bench" else ANSWER[k][:2] + (T(ANSWER[k][2]),)
    return f'<span style="color:var(--{token});white-space:nowrap">{ico(glyph, token, filled=True)} {esc(text)}</span>'


STATE = {"Open": ("EVT_ST_OPEN", "ok"), "Full": ("EVT_ST_FULL", "warn"), "Closed": ("EVT_ST_CLOSED", "")}


@scene("events-list", f"Guild events, the page Schedule: official events and runs of members in one table, with the own answer ({BUILT})")
def s_list():
    rows = []
    for off, title, where, when, by, n, of, me, state in EVENTS:
        key, tone = STATE[state]
        count = fill(n, of) if of else f'<span class="mono" style="font-size:12px">{n}</span>'
        rows.append([official(off), esc(title), f'<span style="color:var(--text-2)">{esc(where)}</span>', f'<span class="mono" style="font-size:12px">{when}</span>', name(by, CLASS_OF[by]), count,
                     answered(me), pill(T(key), tone)])
    cols = [(T("RALLY_COL_KIND"), 122), (T("EVENTS_COL_TITLE"), 204), (T("RALLY_COL_WHERE"), 130), (T("EVENTS_COL_WHEN"), 144), (T("EVT_COL_BY"), 104), (T("EVENTS_COL_SIGNED"), 112), (T("EVT_COL_YOU"), 130),
            (T("RALLY_COL_STATE"), 80)]
    sub = " · ".join(["2026-12-24 20:30", T("RALLY_STATE_SOON", T("TMR_DAYS", 2, 3)), T("EVENTS_NAME_ROLE", "Dunstan", T("SEASON_ROLE_TANK")), T("EVT_COMING")])
    nextup = (f'<div class="card" style="position:absolute;left:0;right:0;top:0;height:56px;padding:0 16px;display:flex;align-items:center;gap:12px">{ico("event_available", "ok", 20, True)}'
              f'<div style="flex:1"><div style="font-weight:500">{esc(T("EVT_NEXT", "Molten Core, first half"))}</div><div class="small" style="color:var(--text-2);margin-top:5px">{esc(sub)}</div></div>'
              f'{btn(T("EVT_OPEN"), "tonal", dense=True)}</div>')
    bar = f'<div style="display:flex;gap:8px;margin-bottom:10px">{seg([T("EVT_ALL"), T("EVT_OFFICIAL"), T("EVT_RUNS")], 0)}{seg([T("EVT_UPCOMING"), T("EVT_PAST")], 0)}{chip(T("EVT_MINE"))}</div>'
    foot = f'<div class="small muted" style="position:absolute;left:16px;bottom:12px">{esc(T("EVT_FOOT", len(EVENTS)))}</div>'
    return schedule_window(nextup + f'<div class="card" style="position:absolute;left:0;right:0;top:68px;bottom:0;padding:16px">{bar}{tall(table(cols, rows, sort=3, hover=(3,)))}{foot}</div>')


# =====================================================================================================================
# The card of an event
# =====================================================================================================================
SIGNED = {   # role -> the places of the role, the people as (name, the locale key of the tree, late)
    "tank": (4, [("Aldric", "PROTECTION"), ("Dunstan", "PROTECTION"), ("Zephyr", "FERAL")]),
    "healer": (8, [("Cora", "HOLY"), ("Maren", "DISCIPLINE"), ("Vesper", "HOLY"), ("Hollis", "RESTORATION"), ("Orrin", "HOLY"), ("Elowen", "RESTORATION"), ("Rowan", "RESTORATION")]),
    "melee": (14, [("Fenwick", "COMBAT"), ("Nyx", "ASSASSINATION"), ("Sable", "COMBAT"), ("Joren", "FURY"), ("Ulric", "ARMS"), ("Bram", "FURY"), ("Ansel", "RETRIBUTION")]),
    "ranged": (14, [("Brynn", "FROST"), ("Lyra", "ARCANE"), ("Cedric", "FROST"), ("Quill", "DESTRUCTION"), ("Isolde", "AFFLICTION"), ("Wren", "MARKSMANSHIP"), ("Garrick", "SURVIVAL", True)]),
}


def role_column(role):
    of, people = SIGNED[role]
    rows = ""
    for n, spec, *late in people:
        clock = ico("schedule", "warn", 14, True) + " " if late else ""
        tone = "warn" if late else "text-3"
        rows += (f'<div style="display:flex;align-items:center;justify-content:space-between;gap:6px;height:24px">{who(n)}<span class="small" style="font-size:12px;color:var(--{tone});overflow:hidden;'
                 f'text-overflow:ellipsis;white-space:nowrap">{clock}{esc(T("SPEC_" + spec))}</span></div>')
    return (f'<div style="flex:1;min-width:0"><div style="display:flex;align-items:center;gap:6px;height:24px;font-weight:500">{ico(ROLE_ICON[role], "text-1", 16, True)}{esc(T("SEASON_FIELD_" + role.upper()))}'
            f'<span class="mono" style="margin-left:auto;font-size:12px;color:var(--text-2)">{len(people)}/{of}</span></div>{rows}</div>')


def people_list(glyph, token, key, people):
    rows = "".join(f'<div style="width:calc(50% - 8px);display:flex;align-items:center;height:24px"><span style="width:44%">{who(n)}</span><span class="small" style="color:var(--text-3)">{esc(text)}</span></div>' for n, text in people)
    return (f'<div style="display:flex;align-items:center;gap:6px;height:26px;font-weight:500">{ico(glyph, token, filled=True)}{esc(T(key))} ({len(people)})</div>'
            f'<div style="display:flex;flex-wrap:wrap;column-gap:16px;margin-bottom:6px">{rows}</div>')


@scene("events-card", f"Guild events, the card of an event: what it is at the left, the sign-ups by role at the right, the own answer below ({BUILT})")
def s_card():
    def fact(glyph, text):
        return f'<div style="display:flex;gap:8px;align-items:center;height:24px">{ico(glyph)}<span>{esc(text)}</span></div>'

    low = 190
    back = f'<div style="position:absolute;left:0;top:0;height:36px;display:flex;align-items:center;gap:8px;padding:0 12px;font:500 14px/1 var(--body);color:var(--accent-text)">{ico("arrow_back", "accent-text", 20)}{esc(T("EVT_BACK"))}</div>'
    left = (f'<div class="card" style="position:absolute;left:0;top:40px;bottom:{low}px;width:318px;padding:16px;overflow:hidden"><div style="font:600 18px/1.25 var(--body);margin-bottom:8px">Molten Core, first half</div>'
            f'<div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:8px">{official(True)}{pill(T("EVT_ST_OPEN"), "ok")}</div>'
            + fact("calendar_month", "2026-12-24 20:30-23:30") + fact("schedule", T("RALLY_STATE_SOON", T("TMR_DAYS", 2, 3))) + fact("location_on", "Molten Core · " + T("EVT_PLACES", 40))
            + fact("lock_open", T("EVT_CLOSES", T("TMR_DAYS", 2, 1))) + fact("person", T("EVT_BY", "Aldric")) + fact("info", T("EVT_FROM_LEVEL", 60)) + '<div class="sep" style="margin:8px 0"></div>'
            '<div style="color:var(--text-2);line-height:1.4">We start at the entrance and stop before the last boss. Bring fire resistance and two flasks. Be at the stone ten minutes before.</div></div>')
    roles = "".join(role_column(r) for r in ("tank", "healer", "melee", "ranged"))
    right = (f'<div class="card" style="position:absolute;left:330px;right:0;top:40px;bottom:{low}px;padding:16px;overflow:hidden"><div style="display:flex;align-items:center;height:20px;margin-bottom:12px"><b style="font:600 16px/1 var(--body)">'
             f'{esc(T("EVT_SIGNUPS"))}</b><span style="margin-left:auto">{fill(24, 40)}</span></div><div style="display:flex;gap:16px">{roles}</div><div class="sep" style="margin:10px 0 6px"></div>'
             + people_list("schedule", "warn", "EVT_LATE", [("Garrick", "21:00, after work")]) + people_list("help", "warn", "EVT_TENTATIVE", [("Kestrel", ""), ("Perrin", "I know on Tuesday")])
             + people_list("event_busy", "text-3", "EVT_S_ABSENT", [("Yorick", T("EVT_WITHDRAWN")), ("Tamsin", "On holiday")]) + '</div>')

    def field(key, control, wide):
        return f'<div style="{wide}">{label(T(key))}{control}</div>'

    chips = ""
    for i, k in enumerate(("yes", "late", "maybe", "bench", "no")):
        glyph, text = ("hourglass_top", T("EVT_RESERVE")) if k == "bench" else (ANSWER[k][0], T(ANSWER[k][2]))
        ink = "background:var(--control-active);color:var(--surface-1);border-color:transparent" if i == 0 else "color:var(--text-2)"
        chips += (f'<span style="display:inline-flex;align-items:center;gap:8px;height:32px;box-sizing:border-box;padding:0 16px 0 8px;border:1px solid var(--outline);font:500 14px/1 var(--body);{ink}">'
                  f'{ico(glyph, "surface-1" if i == 0 else "text-2", 18, i == 0)}{esc(text)}</span>')
    spec = T("SPEC_PROTECTION") + ", " + T("SEASON_ROLE_TANK")
    note = f'<div style="height:32px;box-sizing:border-box;border:1px solid var(--outline);background:var(--surface-2);display:flex;align-items:center;padding:0 12px;color:var(--text-3)">{esc(T("GPED_ITEM_OPTIONAL"))}</div>'
    me = (f'<div class="card" style="position:absolute;left:0;right:0;bottom:0;height:{low - 12}px;padding:12px 16px">'
          f'<div style="font-weight:500;color:var(--ok);height:24px">{ico("event_available", "ok", filled=True)} Dunstan: {esc(T("EVT_PLACE"))}</div>'
          f'<div style="display:flex;gap:12px;margin-top:4px">{field("EVT_WITH", select("Dunstan, Paladin 60", 220, True), "width:220px")}{field("EVT_AS", select(spec, 220, True), "width:220px")}{field("EVT_NOTE", note, "flex:1")}</div>'
          f'<div style="display:flex;gap:8px;margin-top:12px;align-items:center">{chips}<span class="grow"></span><span class="btn filled dense" style="padding:0 24px 0 16px;opacity:.38">{symbol("save", size=20)}{esc(T("EVT_SAVE"))}</span></div>'
          f'<div class="small" style="margin-top:8px;color:var(--ok)">{ico("check_circle", "ok", 14, True)} {esc(T("EVT_SAVED"))}</div></div>')
    return schedule_window(back + left + right + me)


# =====================================================================================================================
# The form
# =====================================================================================================================
@scene("events-create", f"Guild events, the form: what, when and who on one page, for an official event or a member run ({BUILT})")
def s_create():
    """The form of M32.5, from the addon's texts (UI/ScheduleForm.lua). Templates and repeats are the second release's: not here."""
    def row(*items):   # the controls share the width of the card, as in the addon
        cells = "".join(f'<div style="flex:{w};min-width:0">{label(t) if t else ""}{b}</div>' for t, b, w in items)
        return f'<div style="display:flex;gap:12px;margin-bottom:10px">{cells}</div>'

    def box(text, extra=""):
        return f'<div style="height:32px;box-sizing:border-box;border:1px solid var(--outline);background:var(--surface-2);display:flex;align-items:center;padding:0 12px;{extra}">{esc(text)}</div>'

    def menu(text):
        return box(text, "justify-content:space-between").replace("</div>", f'{ico("expand_more", "text-2", 18)}</div>')

    def title(key):
        return f'<b style="font:500 14px/1 var(--body)">{esc(T(key))}</b><div style="height:10px"></div>'

    back = (f'<div style="position:absolute;left:0;top:0;height:36px;display:flex;align-items:center;gap:8px;padding:0 12px;font:500 14px/1 var(--body);color:var(--accent-text)">'
            f'{ico("arrow_back", "accent-text", 20)}{esc(T("EVT_BACK"))}</div>'
            f'<div style="position:absolute;left:150px;top:0;height:36px;display:flex;align-items:center;font:600 20px/1 var(--body)">{esc(T("EVTF_NEW_O"))}</div>')
    what = (f'<div class="card" style="position:absolute;left:0;top:40px;width:calc(50% - 6px);height:396px;padding:12px 16px">{title("EVTF_WHAT")}'
            + row((T("EVTF_TITLE"), box("Molten Core, first half"), 1))
            + row((T("EVTF_TYPE"), menu(T("EVT_OFFICIAL")), 1), (T("GRP_COL_ACTIVITY"), menu(T("GRP_KIND_RAID")), 1))
            + row((T("RALLY_COL_WHERE"), menu("Molten Core"), 1))
            + row((T("EVTF_PAGES"), btn(T("EVTF_PAGES_N", 2), "outlined", dense=True), 1))
            + label(T("EVTF_DESC")) + '<div style="height:64px;box-sizing:border-box;border:1px solid var(--outline);background:var(--surface-2);padding:6px 12px;line-height:1.35;overflow:hidden">'
            'We start at the entrance and stop before the last boss. Bring fire resistance and two flasks.</div>'
            '<div class="small muted" style="text-align:right;margin-top:3px">93/700</div></div>')
    when = (f'<div class="card" style="position:absolute;left:0;top:448px;width:calc(50% - 6px);bottom:68px;padding:12px 16px;overflow:hidden">{title("EVTF_WHEN")}'
            + row((T("EVTF_DAY"), box("2026-12-24"), 1), (T("EVTF_START"), box("20:30"), 1)) + row((T("EVTF_LASTS"), menu(T("EVTF_H", 3)), 1), (T("EVTF_CLOSES"), menu(T("EVTF_BEFORE", 2)), 1)) + '</div>')

    def limit(role, n):
        words = f'<div class="small" style="display:flex;align-items:center;gap:4px;color:var(--text-2);margin-bottom:4px;height:16px">{ico(ROLE_ICON[role], "text-1", 14, True)}{esc(T("SEASON_FIELD_" + role.upper()))}</div>'
        return f'<div style="flex:1;min-width:0">{words}{box(str(n))}</div>'

    see = (f'<b style="font-weight:500">Molten Core, first half</b><br><span style="color:var(--text-2)">2026-12-24 20:30 · {esc(T("EVTF_H", 3))}<br>'
           f'{esc(T("EVT_PLACES", 40))} · {esc(T("EVT_FROM_LEVEL", 60))}</span>')
    people = (f'<div class="card" style="position:absolute;left:calc(50% + 6px);right:0;top:40px;height:352px;padding:12px 16px">{title("EVTF_WHO")}'
              + row((T("GRPF_COL_SLOTS"), menu("40"), 1.2), (T("GRP_COL_LEVEL"), box("60"), 1), (T("EVTF_WHO_CAN"), menu(T("EVTF_EVERYBODY")), 1.6))
              + label(T("EVTF_ROLES")) + f'<div style="display:flex;gap:12px;margin-bottom:12px">{"".join(limit(r, n) for r, n in (("tank", 4), ("healer", 8), ("melee", 14), ("ranged", 14)))}</div>'
              + label(T("EVTF_WHEN_FULL")) + seg([T("EVTF_RESERVE_LIST"), T("EVTF_CLOSE_FULL")], 0)
              + label(T("EVTF_PREVIEW")).replace("margin-bottom:6px", "margin:16px 0 6px") + f'<div style="line-height:1.5">{see}</div></div>')
    foot = (f'<div class="card" style="position:absolute;left:0;right:0;bottom:0;height:56px;display:flex;align-items:center;gap:8px;padding:0 16px"><span class="small muted" style="flex:1;line-height:1.4">'
            f'{esc(T("EVTF_HINT_NEW"))}</span>{btn(T("EVTF_CANCEL"), "outlined", dense=True)}{btn(T("EVTF_PUBLISH"), "filled", dense=True)}</div>')
    return schedule_window(back + what + when + people + foot, searchable=False)


# =====================================================================================================================
# The line-up
# =====================================================================================================================
GROUPS = [["Aldric", "Cora", "Fenwick", "Nyx", "Joren"], ["Dunstan", "Maren", "Ulric", "Bram", "Hollis"], ["Zephyr", "Vesper", "Sable", "Ansel", None],
          ["Brynn", "Orrin", "Lyra", "Quill", "Isolde"], ["Wren", "Elowen", "Cedric", None, None], ["Rowan", None, None, None, None], [None] * 5, [None] * 5]
ROLE_OF = {"Aldric": "tank", "Dunstan": "tank", "Zephyr": "tank", "Cora": "healer", "Maren": "healer", "Vesper": "healer", "Orrin": "healer", "Elowen": "healer", "Rowan": "healer", "Hollis": "healer"}


@scene("events-lineup", f"Guild events, the line-up for who makes it: who is not placed, the groups and the reserve, the roles that are short ({BUILT})")
def s_lineup():
    """The page of M32.6 (UI/ScheduleLineup.lua), from the addon's texts, arranged as the addon does."""
    left_w, right_w, foot_h, top_h = 214, 190, 56, 80

    def person(n, x=None, sign=None, number="", chosen=False):   # one place: class, name, a mark, the role
        back = "background:var(--secondary-container);" if chosen else "background:var(--surface-2);" if x else ""
        if n is None:
            return f'<div style="height:24px;margin-bottom:2px;box-sizing:border-box;padding:0 8px;display:flex;align-items:center;{back}color:var(--text-3)">{esc(T("EVL_FREE"))}</div>'
        mark = ico(sign[0], sign[1], 14, True) if sign else ""
        return (f'<div style="height:24px;margin-bottom:2px;box-sizing:border-box;padding:0 5px;display:flex;align-items:center;gap:4px;{back}"><span style="flex:1;white-space:nowrap;overflow:hidden">{number}{who(n)}</span>'
                f'{mark}{ico(ROLE_ICON[ROLE_OF.get(n, "ranged")], "text-2", 14, True)}</div>')

    def words(text):
        return f'<div style="font:500 14px/20px var(--body);height:22px;white-space:nowrap;overflow:hidden">{esc(text)}</div>'

    head_ = (f'<div style="position:absolute;left:0;top:0;height:36px;display:flex;align-items:center;gap:8px;padding:0 12px;font:500 14px/1 var(--body);color:var(--accent-text)">'
             f'{ico("arrow_back", "accent-text", 20)}{esc(T("EVL_BACK"))}<span style="font:600 16px/1 var(--body);color:var(--text-1);margin-left:16px">{esc(T("EVL_TITLE"))} · Molten Core, first half</span></div>'
             '<span class="mono" style="position:absolute;right:0;top:10px">24/40</span>')
    field = ('<div style="position:absolute;left:0;top:40px;width:240px;height:32px;box-sizing:border-box;border:2px solid var(--control-active);background:var(--surface-2);display:flex;align-items:center;padding:0 12px">garr 3</div>'
             f'<span class="small" style="position:absolute;left:252px;top:49px">Garrick: {esc(T("REVF_GROUP", 3))}</span>')
    late, maybe = ("schedule", "warn"), ("help", "text-3")
    free = [("Garrick", late), ("Kestrel", maybe), ("Perrin", maybe)]
    left = (f'<div class="card" style="position:absolute;left:0;top:{top_h}px;bottom:{foot_h + 12}px;width:{left_w}px;padding:16px;overflow:hidden">{words(T("EVL_NOT_PLACED") + " (3)")}'
            + "".join(person(n, sign=k) for n, k in free) + f'<div style="height:6px"></div>{words(T("EVL_SILENT") + " (1)")}{person("Yorick")}'
            f'<div class="small muted" style="margin:2px 0 10px;line-height:1.4">{esc(T("EVL_SILENT_NOTE"))}</div>{words(T("EVL_AWAY") + " (1)")}{person("Tamsin")}</div>')
    grid = "".join(f'<div>{words(T("REVF_GROUP", i + 1))}{"".join(person(n, True, ("person_add", "text-3") if n == "Rowan" else None) for n in group)}</div>' for i, group in enumerate(GROUPS))
    middle = (f'<div class="card" style="position:absolute;left:{left_w + 12}px;right:{right_w + 12}px;top:{top_h}px;bottom:{foot_h + 12}px;padding:16px;overflow:hidden">'
              f'<div style="display:grid;grid-template-columns:repeat(4,1fr);gap:8px 12px">{grid}</div><div style="height:8px"></div>{words(T("REVF_RESERVE") + " (0)")}'
              f'<div style="width:calc(25% - 9px)">{person(None, True)}</div></div>')

    def need(role, n, of):
        return (f'<div style="display:flex;align-items:center;gap:6px;height:26px">{ico(ROLE_ICON[role], "text-1", 16, True)}<span style="flex:1;font-weight:500">{esc(T("SEASON_FIELD_" + role.upper()))}</span>'
                f'<span class="mono" style="font-size:12px;color:var(--{"warn" if n < of else "ok"})">{n}/{of}</span></div>')

    right = (f'<div class="card" style="position:absolute;right:0;width:{right_w}px;top:{top_h}px;bottom:{foot_h + 12}px;padding:16px;overflow:hidden">{words(T("EVL_ROLES"))}'
             + need("tank", 3, 4) + need("healer", 7, 8) + need("melee", 7, 14) + need("ranged", 7, 14)
             + f'<div style="height:8px"></div>{words(T("EVL_ALSO", T("SEASON_ROLE_TANK")))}{person("Joren")}{person("Ulric")}<div class="small muted" style="margin-top:4px">{esc(T("EVL_ALSO_NOTE"))}</div></div>')
    foot = (f'<div class="card" style="position:absolute;left:0;right:0;bottom:0;height:{foot_h}px;display:flex;align-items:center;gap:8px;padding:0 16px"><span class="small" style="flex:1;color:var(--warn);line-height:1.4">'
            f'{ico("warning", "warn", 14, True)} {esc(T("EVL_UNSAVED", 3))}</span><span style="padding:0 6px">{ico("delete_sweep", "text-2", 20)}</span><span style="padding:0 6px">{ico("refresh", "text-2", 20)}</span>'
            f'{btn(T("EVL_UNDO"), "outlined", dense=True)}{btn(T("EVL_FILL"), "tonal", dense=True)}<span class="btn filled dense" style="padding:0 24px 0 16px">{symbol("save", size=20)}{esc(T("EVL_SAVE"))}</span></div>')
    return schedule_window(head_ + field + left + middle + right + foot, searchable=False)


# =====================================================================================================================
# The attendance and the warnings (officers)
# =====================================================================================================================
def attendance_window(body):
    """The page Attendance in the standalone window at its default size, with the menu of pages at the side (M32.8)."""
    from mockup_sidemenu import light, open_menu, page_bar, window as real_window
    pages = [("Open work", [("toreview", "OFF_PAGE_REVIEW", "difference"), ("queue", "OFF_PAGE_QUEUE", "pending_actions")]),
             ("Members", [("inactive", "OFF_PAGE_INACTIVE", "person_off"), ("timeline", "OFF_PAGE_TIMELINE", "timeline"), ("attendance", "OFF_PAGE_ATTENDANCE", "fact_check"),
                                   ("security", "OFF_PAGE_SECURITY", "security"), ("accounts", "OFF_PAGE_ACCOUNTS", "link")]),
             ("Recruitment", [("applications", "OFF_PAGE_APPLICATIONS", "assignment"), ("trials", "OFF_PAGE_TRIALS", "hourglass_top"), ("profile", "OFF_PAGE_PROFILE", "workspace_premium")])]
    bar = page_bar(T("NAV_OFFICERS"), T("OFF_PAGE_ATTENDANCE"), width=240)
    channel = f'<div class="small muted" style="position:absolute;right:0;top:0">{esc(T("TL_CHANNEL_OK"))}</div>'
    return light(real_window(1380, 720, "officers", open_menu(pages, "attendance"), bar, f'{channel}<div style="position:absolute;left:0;right:0;top:24px;bottom:0">{body}</div>', zoom=0.85, officer=True))


ATTEND = [("Aldric", "yes", 1, "p", True), ("Cora", "yes", 1, "p", True), ("Fenwick", "yes", 1, "p", True), ("Garrick", "late", 0, "l", True),
          ("Joren", "yes", 1, "n", False), ("Kestrel", "maybe", None, "s", True), ("Maren", "yes", 2, "p", True), ("Nyx", "yes", 1, "e", False),
          ("Quill", "yes", 4, "p", True), ("Tamsin", "no", None, "e", False)]
FIVE = [("p", "check", "ok", "EVA_PRESENT"), ("l", "schedule", "warn", "EVA_LATE"), ("s", "swap_horiz", "text-1", "EVA_STOOD"), ("e", "event_busy", "text-1", "EVA_EXCUSED"),
        ("n", "close", "err", "EVA_MISSING")]


@scene("events-attendance", f"Officers, Attendance: the list that Accord prepares after a raid, corrected by hand and then confirmed (built, off until the second release of M32)")
def s_attendance():
    def five(chosen):
        """One choice for each row: five icons, the meaning in the tooltip (EVT-53)."""
        cells = "".join(f'<span style="display:grid;place-items:center;width:28px;height:28px;border-radius:12px;{"background:var(--secondary-container)" if i == chosen else ""}">'
                        f'{ico(glyph, token if i == chosen else "text-3", 20)}</span>' for i, glyph, token, _ in FIVE)
        return f'<span style="display:inline-flex;gap:4px;vertical-align:middle">{cells}</span>'

    rows = []
    for n, said, group, st, there in ATTEND:
        token, glyph, word = ANSWER[said][1], ANSWER[said][0], T(ANSWER[said][2])
        place = T("REVF_GROUP", group) if group else T("EVT_RESERVE") if group == 0 else T("EVL_NOT_PLACED")
        read = f'<span style="color:var(--ok)">{ico("check", "ok")} {esc(T("REVF_YES"))}</span>' if there else f'<span class="muted">{esc(T("REVF_NO"))}</span>'
        rows.append([name(n, CLASS_OF[n]) + (" " + ico("warning", "warn", 14, True) if st == "n" else ""), f'<span style="color:var(--{token})">{ico(glyph, token, filled=True)} {esc(word)}</span>',
                     f'<span style="color:var(--text-2)">{esc(place)}</span>', read, five(st)])
    cols = [(T("COL_NAME"), 176), (T("EVA_COL_SAID"), 150), (T("EVL_TITLE"), 116), (T("EVA_COL_RAID"), 104), (T("OFF_PAGE_ATTENDANCE"), 178)]
    bar = (f'<div style="display:flex;gap:8px;align-items:center;height:32px">{seg([T("EVA_EVENING"), T("EVL_PLAYERS")], 0)}{select("2026-12-24 20:30 Molten Core", 250, True)}'
           f'{pill(T("EVA_NOT_CONFIRMED"), "warn")}{btn(T("EVA_READ"), "tonal", dense=True)}</div>')
    field = (f'<div style="display:flex;gap:12px;align-items:center;margin:8px 0"><div style="width:220px;height:32px;box-sizing:border-box;border:1px solid var(--outline);background:var(--surface-2);'
             f'display:flex;align-items:center;padding:0 12px;color:var(--text-3)">{esc(T("EVA_FIELD"))}</div><span class="small muted">{esc(T("EVA_FIELD_HINT"))}</span></div>')
    foot = (f'<div style="position:absolute;left:16px;right:16px;bottom:8px;height:36px;display:flex;align-items:center;gap:8px"><span class="small" style="flex:1;color:var(--warn)">'
            f'{ico("warning", "warn", 14, True)} {esc(T("EVA_UNSAVED"))}</span>{ico("refresh", "text-2", 20)}&nbsp;{btn(T("EXPORT_BUTTON"), "outlined", dense=True)}{btn(T("EVA_CONFIRM"), "filled", dense=True)}</div>')
    main = f'<div class="card" style="position:absolute;left:0;right:226px;top:0;bottom:0;padding:16px">{bar}{field}{tall(table(cols, rows))}{foot}</div>'
    numbers = {"p": 24, "l": 1, "s": 2, "e": 2, "n": 1}
    legend = "".join(f'<div style="display:flex;height:28px;align-items:center;gap:10px">{ico(glyph, token, 18)}<span style="flex:1;color:var(--text-2)">{esc(T(key))}</span>'
                     f'<b class="mono">{numbers[i]}</b></div>' for i, glyph, token, key in FIVE)
    side = (f'<div class="card" style="position:absolute;right:0;width:214px;box-sizing:border-box;top:0;bottom:0;padding:16px"><h2 style="margin:0 0 6px">{esc(T("EVA_THIS"))}</h2>{legend}<div class="sep"></div>'
            f'<div class="small" style="color:var(--text-2);line-height:1.5">{esc(T("EVA_SIDE"))}</div><div class="sep"></div><b style="font-weight:500">{esc(T("EVA_MISSING"))}</b>'
            '<div style="margin-top:8px">Joren</div></div>')
    hint = ('<div style="position:absolute;right:214px;top:330px;z-index:5;background:var(--surface-3, var(--surface-1));border:1px solid var(--border-strong);border-radius:8px;padding:8px 12px;'
            f'box-shadow:0 12px 30px rgba(0,0,0,.5)"><b style="font-weight:600">{esc(T("EVA_MISSING"))}</b><div class="small" style="color:var(--text-2);margin-top:3px">{esc(T("EVA_MISSING_TIP"))}</div></div>')
    return attendance_window(main + side + hint)


WARNINGS = [("Joren", "WRN_KIND_N", "Molten Core, 2026-12-24", "Cora", "2027-03-24"), ("Joren", "WRN_KIND_L", "Zul'Gurub, 2026-12-12", "Aldric", "2027-03-12"),
            ("Sable", "WRN_KIND_B", "Onyxia, 2026-12-09", "Aldric", "2027-03-09"), ("Kestrel", "WRN_KIND_N", "Molten Core, 2026-12-03", "Brynn", "")]


def warnings_window(body):
    """The page Warnings in the standalone window at its default size, with the menu of pages at the side (M32.9)."""
    from mockup_sidemenu import light, open_menu, page_bar, window as real_window
    pages = [("Open work", [("toreview", "OFF_PAGE_REVIEW", "difference"), ("queue", "OFF_PAGE_QUEUE", "pending_actions")]),
             ("Members", [("inactive", "OFF_PAGE_INACTIVE", "person_off"), ("timeline", "OFF_PAGE_TIMELINE", "timeline"), ("attendance", "OFF_PAGE_ATTENDANCE", "fact_check"),
                          ("warnings", "OFF_PAGE_WARNINGS", "warning"), ("security", "OFF_PAGE_SECURITY", "security"), ("accounts", "OFF_PAGE_ACCOUNTS", "link")]),
             ("Recruitment", [("applications", "OFF_PAGE_APPLICATIONS", "assignment"), ("trials", "OFF_PAGE_TRIALS", "hourglass_top"), ("profile", "OFF_PAGE_PROFILE", "workspace_premium")])]
    bar = page_bar(T("NAV_OFFICERS"), T("OFF_PAGE_WARNINGS"), width=240)
    channel = f'<div class="small muted" style="position:absolute;right:0;top:0">{esc(T("TL_CHANNEL_OK"))}</div>'
    return light(real_window(1380, 720, "officers", open_menu(pages, "warnings"), bar, f'{channel}<div style="position:absolute;left:0;right:0;top:24px;bottom:0">{body}</div>', zoom=0.85, officer=True))


@scene("events-warnings", "Officers, Warnings: the register that only officers read, and the only thing everybody else sees, a number (built, off until the second release of M32)")
def s_warnings():
    cells = []
    for n, what, event, by, until in WARNINGS:
        state = f'<span class="mono" style="font-size:12px">{until}</span>' if until else f'<span class="muted">{esc(T("WRN_TAKEN_BACK"))}</span>'
        cells.append([who(n), esc(T(what)), f'<span style="color:var(--text-2)">{esc(event)}</span>', f'<span style="color:var(--text-2)">{esc(by)}</span>', state])
    cols = [(T("WRN_COL_PLAYER"), 110), (T("WRN_COL_WHAT"), 160), (T("WRN_COL_EVENT"), 200), (T("WRN_COL_OFFICER"), 100), (T("WRN_COL_UNTIL"), 118)]
    top = (f'<div style="display:flex;gap:8px;align-items:center;height:32px">{seg([T("WRN_COUNTING", 3), T("WRN_BACK_FILTER", 1), T("WRN_ALL", 4)], 0)}'
           f'{btn(T("WRN_GIVE"), "filled", dense=True)}</div>')
    tbl = f'<div style="margin-top:8px">{tall(table(cols, cells, sel=(0,)))}</div>'
    text = "Signed up and placed in group 1, did not come. No whisper, not online all evening."
    why = (f'<div style="width:260px;height:32px;box-sizing:border-box;border:1px solid var(--outline);background:var(--surface-2);display:flex;align-items:center;padding:0 12px;'
           f'color:var(--text-3)">{esc(T("WRN_WHY_HINT"))}</div>')
    detail = (f'<div style="position:absolute;left:16px;right:16px;bottom:56px"><b style="font-weight:500">Joren · {esc(T("WRN_KIND_N"))}, Molten Core, 2026-12-24</b>'
              f'<div class="small muted" style="margin:4px 0 6px">{esc(T("WRN_BY", "Cora", "2026-12-24 23:52"))}</div><div style="line-height:1.5">{esc(text)}</div>'
              f'<div style="display:flex;gap:8px;align-items:center;margin-top:10px">{why}{btn(T("WRN_TAKE_BACK"), "outlined", dense=True)}</div></div>')
    foot = (f'<div class="small" style="position:absolute;left:16px;right:16px;bottom:10px;height:36px;display:flex;align-items:center;color:var(--text-3);line-height:1.4">'
            f'{esc(T("WRN_FOOT", 90, 180))}</div>')
    main = f'<div class="card" style="position:absolute;left:0;right:262px;top:0;bottom:0;padding:16px">{top}{tbl}{detail}{foot}</div>'
    warrior = color_of("WARRIOR")
    side = (f'<div class="card" style="position:absolute;right:0;width:250px;box-sizing:border-box;top:0;bottom:0;padding:16px">'
            f'<div class="eyebrow" style="margin-bottom:10px;letter-spacing:.12em;color:var(--accent-text)">{esc(T("WRN_SIDE_ALL"))}</div>'
            f'<b style="font:600 16px/1.2 var(--body);color:{warrior}">Joren</b><div style="margin:10px 0 8px">{esc(T("WRN_CARD_COUNT", 2))}</div>'
            f'<div class="small" style="color:var(--text-2);line-height:1.45">{esc(T("WRN_SIDE_ALL_TEXT"))}</div><div class="sep" style="margin:14px 0"></div>'
            f'<div class="eyebrow" style="margin-bottom:10px;letter-spacing:.12em;color:var(--accent-text)">{esc(T("WRN_SIDE_ONE", "Joren"))}</div>'
            f'<b style="font-weight:500">{esc(T("WRN_KIND_N"))}, Molten Core, 2026-12-24 · 2026-12-24</b><div style="margin:6px 0 8px;line-height:1.5">{esc(text)}</div>'
            f'<div class="small" style="color:var(--text-2);line-height:1.45">{esc(T("WRN_SIDE_ONE_TEXT", "2027-03-24"))}</div></div>')
    return warnings_window(main + side)
