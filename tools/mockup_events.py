"""The design previews of the guild events (SPEC-30, issue #710, milestone M32). The list of events and the card of an event with the
sign-ups by role are built and switched off until M32.7 (M32.4), and so is the form (M32.5): their texts are read from the locale tables, and they
are drawn as the addon draws them. The line-up, the attendance and the warnings are approved and not built: their texts are written here, because a
key is added only with the code. Registered after the scenes of the new sync engine. Original layout in Accord's own pieces; invented data."""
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
    def row(*items):
        return f'<div style="display:flex;gap:12px;margin-bottom:10px">{"".join(f"<div>{label(a)}{b}</div>" for a, b in items)}</div>'

    back = (f'<div style="position:absolute;left:0;top:0;height:36px;display:flex;align-items:center;gap:8px;padding:0 12px;font:500 14px/1 var(--body);color:var(--accent-text)">'
            f'{ico("arrow_back", "accent-text", 20)}{esc(T("EVT_BACK"))}</div>'
            f'<div style="position:absolute;left:150px;top:0;height:36px;display:flex;align-items:center;font:600 20px/1 var(--body)">{esc(T("EVTF_NEW_O"))}</div>')
    what = (f'<div class="card" style="position:absolute;left:0;top:44px;width:506px;height:292px"><b style="font:600 14px/1 var(--body)">{esc(T("EVTF_WHAT"))}</b><div style="height:10px"></div>'
            + row((T("EVTF_TITLE"), edit("Molten Core, first half", 300, extra="height:32px")), (T("EVTF_TYPE"), select(T("EVT_OFFICIAL"), 150, True)))
            + row((T("GRP_COL_ACTIVITY"), select(T("GRP_KIND_RAID"), 120, True)), (T("RALLY_COL_WHERE"), select("Molten Core", 166, True)),
                  (T("EVTF_PAGES"), btn(T("EVTF_PAGES_N", 2), "outlined", dense=True)))
            + label(T("EVTF_DESC")) + '<div style="height:70px;border:1px solid var(--outline);background:var(--surface-2);padding:8px 12px;line-height:1.45">'
            'We start at the entrance and stop before the last boss. Bring fire resistance and two flasks. Be at the stone ten minutes before.</div>'
            f'<div class="small muted" style="text-align:right;margin-top:4px">126/700</div></div>')
    when = (f'<div class="card" style="position:absolute;left:0;top:346px;width:506px;bottom:68px"><b style="font:600 14px/1 var(--body)">{esc(T("EVTF_WHEN"))}</b><div style="height:10px"></div>'
            + row((T("EVTF_DAY"), edit("2026-12-24", 104, extra="height:32px")), (T("EVTF_START"), edit("20:30", 104, extra="height:32px")), (T("EVTF_LASTS"), select(T("EVTF_H", 3), 90, True)),
                  (T("EVTF_CLOSES"), select(T("EVTF_BEFORE", 2), 118, True)))
            + f'<div class="small muted" style="line-height:1.45">{esc(T("EVTF_START_HINT", 30, 60))}</div></div>')

    def limit(role, title, n):
        return (f'<div style="display:flex;align-items:center;gap:6px;height:38px">{ico(ROLE_ICON[role], "text-1", 18, True)}<span style="flex:1">{esc(title)}</span>'
                f'{edit(str(n), 56, extra="height:32px")}</div>')

    people = (f'<div class="card" style="position:absolute;left:518px;right:0;top:44px;bottom:68px"><b style="font:600 14px/1 var(--body)">{esc(T("EVTF_WHO"))}</b><div style="height:10px"></div>'
              + row((T("GRPF_COL_SLOTS"), select("40", 90, True)), (T("GRP_COL_LEVEL"), edit("60", 70, extra="height:32px")), (T("EVTF_WHO_CAN"), select(T("EVTF_EVERYBODY"), 180, True)))
              + '<div style="display:flex;gap:24px"><div style="flex:1">' + label(T("EVTF_ROLES"))
              + "".join(limit(r, T("SEASON_FIELD_" + r.upper()), n) for r, n in (("tank", 4), ("healer", 8), ("melee", 14), ("ranged", 14)))
              + '</div><div style="flex:1">' + label(T("EVTF_WHEN_FULL"))
              + f'<div>{chip(T("EVTF_RESERVE_LIST"), "sel")} {chip(T("EVTF_CLOSE_FULL"))}</div>'
              + label(T("EVTF_PREVIEW")).replace("margin-bottom:6px", "margin:16px 0 6px")
              + f'<div style="border:1px solid var(--border);border-radius:8px;padding:10px 12px;line-height:1.6">{kind(True)}<br><b style="font-weight:600">Molten Core, first half</b><br>'
              f'<span style="color:var(--text-2)">2026-12-24 20:30 · {esc(T("EVTF_H", 3))}<br>{esc(T("EVT_PLACES", 40))} · {esc(T("EVT_FROM_LEVEL", 60))}</span></div></div></div></div>')
    foot = (f'<div class="card" style="position:absolute;left:0;right:0;bottom:0;height:56px;display:flex;align-items:center;gap:8px;padding:0 16px"><span class="small muted" style="flex:1;line-height:1.4">'
            f'{esc(T("EVTF_HINT_NEW"))}</span>{btn(T("EVTF_CANCEL"), "outlined", dense=True)}{btn(T("EVTF_PUBLISH"), "filled", dense=True)}</div>')
    return schedule_window(back + what + when + people + foot, searchable=False)


# =====================================================================================================================
# The line-up
# =====================================================================================================================
GROUPS = [["Aldric", "Cora", "Fenwick", "Nyx", "Joren"], ["Dunstan", "Maren", "Ulric", "Bram", "Hollis"], ["Zephyr", "Vesper", "Sable", "Ansel", None],
          ["Brynn", "Orrin", "Lyra", "Quill", "Isolde"], ["Wren", "Elowen", "Cedric", None, None], ["Rowan", None, None, None, None], [None] * 5, [None] * 5]
ROLE_OF = {"Aldric": "tank", "Dunstan": "tank", "Zephyr": "tank", "Cora": "healer", "Maren": "healer", "Vesper": "healer", "Orrin": "healer", "Elowen": "healer", "Rowan": "healer", "Hollis": "healer"}


@scene("events-lineup", f"Guild events, the line-up for officers: who is not placed, the eight groups, the reserve and the roles that are short ({NOT_BUILT})")
def s_lineup():
    free = [("Garrick", "late"), ("Kestrel", "maybe"), ("Perrin", "maybe")]
    rows = "".join(f'<div style="display:flex;align-items:center;height:30px">{who(n)}<span style="margin-left:auto">{ico(MINE[k][0], MINE[k][1])}</span></div>' for n, k in free)
    left = (f'<div class="card" style="position:absolute;left:0;top:44px;bottom:52px;width:220px"><h2>Not placed (3)</h2>{rows}<div class="sep"></div><h2>No answer (1)</h2>'
            f'<div style="line-height:1.9">{who("Yorick")}</div><div class="small muted" style="margin:4px 0 12px">Season members who said nothing.</div><h2>Away that day (1)</h2><div style="line-height:1.9">{who("Tamsin")}</div>'
            f'<div class="small muted" style="position:absolute;left:16px;right:16px;bottom:62px;line-height:1.45">For a member without Accord, or one who told you by voice.</div>'
            f'<div style="position:absolute;left:16px;bottom:14px">{btn("Add a member", "outlined", dense=True)}</div></div>')
    grid = ""
    for i, group in enumerate(GROUPS):
        cells = ""
        for n in group:
            inner = f'{who(n)}<span style="margin-left:auto">{ico(ROLE_ICON[ROLE_OF.get(n, "ranged")], "text-3", 14, True)}</span>' if n else '<span class="small muted">free</span>'
            cells += f'<div style="display:flex;align-items:center;gap:6px;height:30px;padding:0 8px;border-radius:6px;background:var(--surface-2);margin-bottom:4px">{inner}</div>'
        grid += f'<div><div style="font:500 12px/1 var(--body);color:var(--text-2);margin-bottom:6px">Group {i + 1}</div>{cells}</div>'
    middle = f'<div class="card" style="position:absolute;left:232px;width:602px;top:44px;bottom:52px;display:grid;grid-template-columns:repeat(4,1fr);gap:16px 12px;align-content:start">{grid}</div>'

    def need(role, title, n, of):
        return (f'<div style="display:flex;align-items:center;gap:8px;height:30px">{ico(ROLE_ICON[role], "text-1", 16, True)}<span style="flex:1">{title}</span>'
                f'<span class="mono" style="font-size:12px;color:var(--{"warn" if n < of else "ok"})">{n} of {of}</span></div>')

    right = (f'<div class="card" style="position:absolute;left:846px;right:0;top:44px;bottom:52px"><h2>Roles</h2>{need("tank", "Tanks", 3, 4)}{need("healer", "Healers", 7, 8)}{need("melee", "Melee", 7, 14)}'
             f'{need("ranged", "Ranged", 6, 14)}<div class="sep"></div><h2>Can also tank</h2><div style="line-height:1.9">{who("Joren")}<br>{who("Ulric")}</div>'
             f'<div class="small muted" style="margin:4px 0">Their MS2 of this season.</div><div class="sep"></div><h2>Reserve (0)</h2><div class="small muted">Drag a name here, or choose Reserve in its menu.</div></div>')
    top = tools(head("Molten Core, first half"), seg(["Sign-ups", "Line-up", "Attendance"], 1), right='<span class="small" style="color:var(--warn)">3 changes not saved</span>')
    foot = (f'<div style="position:absolute;left:0;right:0;bottom:0;display:flex;align-items:center;gap:8px"><span class="small muted" style="flex:1">Last saved by Cora, 2026-12-22 22:10. '
            f'Everybody sees the line-up after you save it.</span>{btn("Fill by role", "tonal", dense=True)}{btn("Undo", "outlined", dense=True)}{btn("Save line-up", "filled", dense=True)}</div>')
    return events_window("Schedule", top + left + middle + right + foot, searchable=False)


# =====================================================================================================================
# The attendance and the warnings (officers)
# =====================================================================================================================
# icon and colour of each state; "Stood in" has no icon in the atlas yet (SPEC-30 §9.6): drawn here, two arrows of our own
_SWAP = ('<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">'
         '<path d="M4 8h14M15 4l4 4-4 4M20 16H6M9 12l-4 4 4 4"/></svg>')
STATUS = [("Present", "check", "ok"), ("Late", "schedule", "warn"), ("Stood in", None, "text-1"), ("Excused", "event_busy", "text-1"), ("Did not come", "close", "err")]


def state_icon(i, on=True):
    _, glyph, token = STATUS[i]
    drawn = symbol(glyph, size=18) if glyph else _SWAP
    return f'<span style="display:inline-flex;vertical-align:-4px;color:var(--{token if on else "text-3"})">{drawn}</span>'


def states(chosen):
    """One choice for each row: five icons, the meaning in the tooltip (the owner, 2026-12-20: no row of long buttons)."""
    cells = "".join(f'<span style="display:grid;place-items:center;width:34px;height:28px;border-radius:14px;{"background:var(--secondary-container)" if i == chosen else ""}">{state_icon(i, i == chosen)}</span>'
                    for i in range(len(STATUS)))
    return f'<span style="display:inline-flex;gap:4px;vertical-align:middle">{cells}</span>'


ATTEND = [("Aldric", "yes", "Group 1", 0, True), ("Cora", "yes", "Group 1", 0, True), ("Fenwick", "yes", "Group 1", 0, True), ("Garrick", "late", "Reserve", 1, True),
          ("Joren", "yes", "Group 1", 4, False), ("Kestrel", "maybe", "Reserve", 2, True), ("Maren", "yes", "Group 2", 0, True), ("Nyx", "yes", "Group 1", 3, False),
          ("Quill", "yes", "Group 4", 0, True), ("Tamsin", "no", "", 3, False)]


@scene("events-attendance", f"Officers, Attendance: the list that Accord prepares after a raid, corrected by hand and then confirmed ({NOT_BUILT})")
def s_attendance():
    rows = []
    for n, said, place, st, there in ATTEND:
        glyph, token, text = MINE[said]
        group = f'{ico("check", "ok")} <span class="small">yes</span>' if there else '<span class="small muted">no</span>'
        rows.append([who(n), f'{ico(glyph, token)} {esc(text)}', f'<span style="color:var(--text-2)">{place or "not placed"}</span>', group, states(st)])
    cols = [("Player", 160), ("Had said", 160), ("Line-up", 140), ("In your raid", 130), ("Attendance", 246)]
    left = f'<div style="position:absolute;left:0;top:44px;width:836px">{tall(table(cols, rows))}<div class="small muted" style="margin-top:8px">10 of 32 players. Scroll for the others.</div></div>'

    def count(i, n):
        return (f'<div style="display:flex;height:28px;align-items:center;gap:10px">{state_icon(i)}<span style="flex:1;color:var(--text-2)">{STATUS[i][0]}</span><b class="mono">{n}</b></div>')

    right = (f'<div class="card" style="position:absolute;left:848px;right:0;top:44px;bottom:52px"><h2>This evening</h2>{"".join(count(i, n) for i, n in enumerate((26, 1, 2, 2, 1)))}'
             f'<div class="sep"></div><div class="small" style="color:var(--text-2);line-height:1.5">Accord looks at who is in your raid only when you press the button. '
             'Check the list before you confirm. You can change it later.</div><div class="sep"></div>'
             f'<h2>Did not come</h2>{who("Joren")}<div style="margin-top:10px">{btn("Give a warning", "outlined", dense=True)}</div><div class="small muted" style="margin-top:8px;line-height:1.45">Never by itself: an officer decides.</div></div>')
    hint = ('<div style="position:absolute;left:760px;top:262px;z-index:5;background:var(--surface-1);border:1px solid var(--border-strong);border-radius:8px;padding:8px 12px;box-shadow:0 12px 30px -8px rgba(0,0,0,.8)">'
            '<b style="font-weight:600;color:var(--accent-text)">Did not come</b><div class="small" style="color:var(--text-2);margin-top:3px">Had a place and was not in the raid.</div></div>')
    top = tools(select("2026-12-24 Molten Core, first half", 270, True), pill("Not confirmed yet", "warn"), right=btn("Read my raid", "tonal", dense=True))
    foot = (f'<div style="position:absolute;left:0;right:0;bottom:0;display:flex;align-items:center;gap:8px"><span class="small muted" style="flex:1">Only officers see this page.</span>'
            f'{btn("Export", "text", dense=True)}{btn("Confirm the attendance", "filled", dense=True)}</div>')
    return officers_window("Attendance", top + left + right + hint + foot, searchable=False)


WARNINGS = [("Joren", "Did not come", "Molten Core, 2026-12-24", "Cora", "2027-03-24"), ("Joren", "Late without a word", "Zul'Gurub, 2026-12-12", "Aldric", "2027-03-12"),
            ("Sable", "Behaviour", "Onyxia, 2026-12-09", "Aldric", "2027-03-09"), ("Kestrel", "Did not come", "Molten Core, 2026-12-03", "Brynn", "")]


@scene("events-warnings", f"Officers, Warnings: the register that only officers read, and the only thing everybody else sees, a number ({NOT_BUILT})")
def s_warnings():
    cells = []
    for n, what, event, by, until in WARNINGS:
        state = f'<span class="mono" style="font-size:12px">{until}</span>' if until else pill("Taken back")
        cells.append([who(n), esc(what), f'<span style="color:var(--text-2)">{esc(event)}</span>', who(by), state])
    cols = [("Player", 104), ("What", 150), ("Event", 190), ("Officer", 100), ("Counts until", 116)]
    top = f'<div style="width:660px">{tools(seg(["Counting (3)", "Taken back (1)", "All (4)"], 2), right=btn("Give a warning", "filled", dense=True))}</div>'
    tbl = f'<div style="position:absolute;left:0;top:44px;width:660px">{tall(table(cols, cells, sel=(0,)))}</div>'
    detail = (f'<div class="card" style="position:absolute;left:0;top:240px;width:660px;height:176px"><div style="display:flex;align-items:center"><h2 style="margin:0">{who("Joren")} '
              f'<span style="color:var(--text-2);font-weight:400">did not come, Molten Core</span></h2><span class="grow"></span><span class="small muted">Cora, 2026-12-24 23:52</span></div>'
              '<div style="margin:12px 0;color:var(--text-2);line-height:1.5">Signed up and placed in group 1, did not come. No whisper, not online all evening. We started forty minutes late.</div>'
              f'<div style="display:flex;gap:8px;position:absolute;left:16px;bottom:14px">{btn("Take it back", "outlined", dense=True)}{btn("Whisper", "text", dense=True)}</div></div>')
    note = ('<div class="small" style="position:absolute;left:0;top:430px;width:660px;color:var(--text-2);line-height:1.5">A warning is never deleted by hand: an officer takes it back and writes why. '
            'It counts for 90 days and stays in this register for 180.</div>')
    warrior = color_of("WARRIOR")
    member = (f'<div class="card" style="position:absolute;left:684px;right:0;top:0;height:230px"><div class="eyebrow" style="margin-bottom:14px;letter-spacing:.12em">What every member sees</div>'
              f'<div style="display:flex;align-items:center;gap:10px"><span class="sq lg" style="--c:{warrior}"></span><div><b style="font:600 16px/1.2 var(--body);color:{warrior}">Joren</b>'
              '<div class="small" style="color:var(--text-2)">Warrior 60, Member</div></div></div><div class="sep" style="margin:14px 0"></div>'
              f'<div style="display:flex;align-items:center;gap:8px">{ico("warning", "warn", 18)}<span style="flex:1">Warnings</span><b style="font:600 18px/1 var(--mono)">2</b></div>'
              '<div class="small muted" style="margin-top:12px;line-height:1.45">One number for each player, over all their characters. No reason, no event, no officer.</div></div>')
    own = (f'<div class="card" style="position:absolute;left:684px;right:0;top:242px;height:186px;"><div class="eyebrow" style="margin-bottom:14px;letter-spacing:.12em">What Joren also sees</div>'
           '<div style="line-height:1.6"><b style="font-weight:600">Did not come</b>, Molten Core, 2026-12-24<br><span style="color:var(--text-2)">Signed up and placed in group 1, did not come. No whisper, not online all evening.</span></div>'
           '<div class="small muted" style="margin-top:10px">Sent by whisper from an officer\'s computer. Counts until 2027-03-24.</div></div>')
    return officers_window("Warnings", top + tbl + detail + note + member + own, searchable=False)
