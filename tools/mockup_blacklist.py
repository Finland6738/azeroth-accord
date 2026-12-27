"""The design previews of the shared blacklist (SPEC-31, issue #751, milestone M33), built, and on since M33.4: the guild's page
with the combined list and an open player, the personal page with the form that asks who may read the note (M33.2), the box on the screen
when a listed player is in the group, and what an officer sees (M33.3). The words of the addon are read from its locale tables, so the images
show the texts of the code; only the explanations beside the box are written here. Registered after the scenes of the news window. Invented
names."""
from mockup_lib import *  # noqa: F401,F403
from mockup_events import ico
from mockup_news import game, tooltip
from mockup_scenes import scene
from mockup_scenes2 import symbol
from mockup_sidemenu import GUILD_PAGES, PERSONAL, icon_button, light, open_menu, page_bar, window

BUILT = "built, not tried in the game yet"
PAGE = T("VIEW_GBL")
GUILD = [(None, GUILD_PAGES[0][1][:4] + [("gblacklist", ("=", PAGE), "block")] + GUILD_PAGES[0][1][4:])]
CLASS_OF = {"Fenwick": "ROGUE", "Cora": "PRIEST", "Aldric": "WARRIOR", "Wren": "HUNTER", "Brynn": "MAGE", "Hollis": "SHAMAN", "Garrick": "HUNTER", "Maren": "PRIEST"}

# (player, how many notes, the newest note, its day, in the guild now)
LISTED = [("Grimtusk Bloodaxe", 3, "Left after the second boss and took the key with him.", "2026-12-19"),
          ("Lirael Duskwhisper", 1, "Took 40 gold for an enchant and logged out.", "2026-12-18"),
          ("Orgrund Ironmantle", 2, "Rolled need on every item in Scholomance.", "2026-12-14"),
          ("Morvane Ashvale", 1, "Sold a lockbox run, took the gold, never came.", "2026-12-11"),
          ("Sylwen Nightbloom", 1, "Pulled the next pack on purpose after a lost roll.", "2026-12-02"),
          ("Branoc Frostbeard", 2, "Away from the keyboard for half of Stratholme.", "2026-11-27"),
          ("Velmara Windrider", 1, "Insulted our healer in party chat for an hour.", "2026-11-20"),
          ("Dorrik Stonebrow", 1, "Asked for a tip, then left without the portal.", "2026-11-08"),
          ("Kaelis Emberfall", 1, "Changed the loot rule before the last boss.", "2026-10-30")]
NOTES = [("Cora", "2026-12-19", "Left after the second boss and took the key with him."), ("Fenwick", "2026-12-06", "Rolled need on a staff he could not use, then vendored it."),
         ("Aldric", "2026-11-15", "Joined as a tank, came without a shield. Two wipes, then he left.")]


def who(n):
    return f'<span style="white-space:nowrap">{badge(CLASS_OF[n])}{name(n, CLASS_OF[n])}</span>'


def day(text):
    return f'<span class="mono" style="font-size:12px;color:var(--text-2)">{text}</span>'


def count(n):
    return f'<span class="mono" style="font-size:12px">{n}</span>'


def button(text, glyph, kind="tonal"):
    return f'<span class="btn {kind} dense" style="padding:0 18px 0 14px">{symbol(glyph, size=18)}{esc(text)}</span>'


def tall(html):
    return html.replace('class="tbl"', 'class="tbl tall"')


def panel(x, w, inner):
    place = f"left:{x}px;width:{w}px" if w else f"left:{x}px;right:0"
    return f'<div class="card" style="position:absolute;{place};top:0;bottom:0;padding:14px">{inner}</div>'


def listed(rows, sel, w=(176, 62, 296, 100)):
    cols = [(T("BL_COL_PLAYER"), w[0]), (T("GBL_COL_NOTES"), w[1]), (T("GBL_COL_NEWEST"), w[2]), (T("GBL_COL_DAY"), w[3])]
    cells = [[f'<b style="font-weight:500">{esc(n)}</b>{extra}', count(c), f'<span style="color:var(--text-2)">{esc(text)}</span>', day(d)] for n, c, text, d, extra in rows]
    return tall(table(cols, cells, sort=3, desc=True, sel=(sel,)))


def foot(text):
    return f'<div class="small muted" style="position:absolute;left:14px;right:14px;bottom:12px;line-height:1.45">{text}</div>'


def a_note(n, d, text, icons="", mine=False, last=False):
    line = "" if last else "border-bottom:1px solid var(--border-subtle);"
    own = f' {pill(T("GBL_YOU"))}' if mine else ""
    return (f'<div style="padding:12px 0;{line}"><div style="display:flex;align-items:center;gap:8px;height:24px">{who(n)}{own}<span class="grow"></span>{day(d)}{icons}</div>'
            f'<div style="margin-top:6px;line-height:1.5;color:var(--text-1)">{esc(text)}</div></div>')


def small(glyph, tone="text-2", lit=False):
    back = "background:color-mix(in srgb, var(--accent-text) 16%, transparent);" if lit else ""
    return f'<span style="flex:none;width:28px;height:28px;border-radius:14px;display:grid;place-items:center;color:var(--{"accent-text" if lit else tone});{back}">{symbol(glyph, size=18)}</span>'


def guild_window(body, officer=False):
    return light(window(1380, 720, "guild", open_menu(GUILD, "gblacklist"), page_bar(T("NAV_GUILD"), PAGE, width=240), body, zoom=0.85, officer=officer, rail_badges={"home": 4, "economy": 3}))


@scene("blacklist-guild", f"Guild, {PAGE}: the notes of all the members in one list, and the open player with three notes ({BUILT})")
def s_guild():
    top = tools(f'<span style="color:var(--text-2)">{esc(T("GBL_INTRO"))}</span>', right=button(T("BL_NEW"), "add"))
    chips = f'<div style="display:flex;gap:8px;margin:2px 0 8px">{chip(T("GBL_CHIP_ALL"), "sel")}{chip(T("GBL_CHIP_MINE", 1))}</div>'
    left = panel(0, 664, top + chips + listed([r + ("",) for r in LISTED], 0) + foot(T("GBL_FOOT", 9, 13, 180)))
    icons = small("edit") + small("cancel")
    head = (f'<div style="display:flex;align-items:center;gap:10px;height:40px"><b style="font:600 18px/1.2 var(--body)">Grimtusk Bloodaxe</b><span class="grow"></span>{pill(T("GBL_NOTES", 3))}</div>')
    notes = "".join(a_note(n, d, text, icons if n == "Fenwick" else "", n == "Fenwick", i == 2) for i, (n, d, text) in enumerate(NOTES))
    right = panel(676, None, head + notes + foot(T("GBL_NOBODY")))
    return guild_window(left + right)


MINE = [("Grimtusk Bloodaxe", "Rolled need on a staff he could not use, then vendored it.", "2026-12-06", "Joined your group · 2 h ago", True),
        ("Thessaly Moonbrook", "Whispers me for gold every evening.", "2026-11-29", "Whispered you · 1 d ago", False),
        ("Branoc Frostbeard", "Away from the keyboard for half of Stratholme.", "2026-11-27", "-", True),
        ("Orla", "Never again as a tank for my runs.", "2026-10-04", "-", False)]


@scene("blacklist-share", f"Personal, Blacklist: the form asks every time who may read the note, and each row says whether it is shared ({BUILT})")
def s_share():
    text = "Took 40 gold for an enchant and logged out."
    field = "height:36px;width:auto;display:flex"
    form = (f'<div style="position:absolute;left:4px;right:150px;top:8px;color:var(--text-2)">{esc(T("BL_PRIVATE_SHARED"))}</div><div style="position:absolute;right:0;top:0">{button(T("BL_NEW"), "add")}</div>'
            f'<div class="card" style="position:absolute;left:0;right:0;top:48px;height:222px;padding:16px"><b style="font:600 14px/1 var(--body)">{esc(T("BL_FORM_NEW"))}</b>'
            f'<div style="display:flex;gap:8px;margin-top:14px">{edit("Lirael Duskwhisper", 260)}{btn(T("BL_USE_TARGET"), "outlined", dense=True)}<div style="width:260px;height:32px;box-sizing:border-box;border:1px solid var(--outline);background:var(--surface-2);display:flex;align-items:center;padding:0 8px 0 12px;color:var(--text-3)"><span style="flex:1">{esc(T("BL_PICK"))}</span>{symbol("expand_more", size=18)}</div></div>'
            f'<div style="display:flex;align-items:center;gap:10px;margin-top:8px"><div style="flex:1">{edit(text, 100, extra=field)}</div><span class="small muted mono">{len(text)}/120</span></div>'
            f'<div style="display:flex;gap:8px;align-items:center;margin-top:12px;color:var(--text-2)">{ico("info", "accent-text", 18)}<span>{esc(T("BL_SHARE_WARN"))}</span></div>'
            f'<div style="display:flex;gap:8px;margin-top:14px">{button(T("BL_SHARE"), "share", "filled")}{button(T("BL_ONLY_ME"), "lock")}{btn(T("BL_CANCEL"), "text", dense=True)}</div></div>')

    def state(shared, hover=False):
        return small("share", "accent-text") if shared else small("lock", "text-3", hover)

    rows = [[f'<b style="font-weight:500">{esc(n)}</b>', f'<span style="color:var(--text-2)">{esc(why)}</span>', day(d), f'<span style="color:var(--text-2)">{esc(last)}</span>', state(shared, i == 1)]
            for i, (n, why, d, last, shared) in enumerate(MINE)]
    cols = [(T("BL_COL_PLAYER"), 180), (T("BL_COL_REASON"), 400), (T("BL_COL_ADDED"), 110), (T("BL_COL_LAST"), 220), (T("BL_COL_SHARED"), 90)]
    tip_box = tooltip(T("BL_PRIVATE_TIP"), "right:14px;top:120px")
    lst = (f'<div class="card" style="position:absolute;left:0;right:0;top:282px;bottom:0;padding:14px">{tall(table(cols, rows, sort=2, desc=True))}{tip_box}'
           f'{foot(T("BL_FOOT", 4))}</div>')
    bar = page_bar(T("NAV_PERSONAL"), T("VIEW_BL"), width=240)
    return light(window(1380, 720, "personal", open_menu(PERSONAL, "blacklist"), bar, form + lst, zoom=0.85, officer=False, rail_badges={"home": 4, "economy": 3}))


def party():
    """The frames of a group, in plain shapes of our own."""
    out = ""
    for i, (n, hp) in enumerate([("Cora", 92), ("Wren", 100), ("Maren", 100), ("Grimtusk", 100)]):
        ring = "box-shadow:0 0 0 2px rgba(252,140,70,.75);" if n == "Grimtusk" else "box-shadow:0 0 0 1px rgba(70,78,98,.6);"
        out += (f'<div style="position:absolute;left:24px;top:{122 + i * 50}px;width:176px;height:38px;border-radius:8px;background:rgba(20,26,38,.75);{ring}">'
                f'<span style="position:absolute;left:10px;top:6px;font:500 12px/1 var(--body);color:#cfd3de">{n}</span><span style="position:absolute;left:10px;right:10px;bottom:7px;height:8px;border-radius:4px;background:#17301f">'
                f'<i style="display:block;width:{hp}%;height:100%;border-radius:4px;background:#2f7a46"></i></span></div>')
    return out


def box(title, notes, more=0):
    """A notice of UI/Toast.lua, wider (420) and taller: its surface, its ring of 2 and the circle with the icon."""
    rows = "".join(f'<div style="padding:10px 0 0"><div style="display:flex;justify-content:space-between;align-items:center;font:500 12px/1.2 var(--body);color:var(--toast-text);opacity:.78"><span>{esc(by)}</span>'
                   f'<span class="mono">{d}</span></div><div style="margin-top:4px;font:400 14px/1.45 var(--body);color:var(--toast-text)">{esc(text)}</div></div>' for by, d, text in notes)
    rest = f'<div style="margin-top:10px;font:400 12px/1.3 var(--body);color:var(--toast-text);opacity:.78">{esc((T("GBL_MORE", more) + " · " if more else "") + T("GBL_NOBODY"))}</div>'
    return (f'<div style="width:420px;padding:14px 14px 14px 12px;border-radius:16px;background:var(--toast-surface);border:2px solid var(--toast-accent);box-shadow:0 0 26px -2px color-mix(in srgb, var(--toast-accent) 45%, transparent)">'
            f'<div style="display:flex;gap:12px"><span style="flex:none;width:40px;height:40px;border-radius:20px;display:grid;place-items:center;background:var(--toast-accent);color:var(--toast-on-accent)">{symbol("block", size=22)}</span>'
            f'<div style="flex:1;min-width:0"><div style="display:flex;align-items:center;height:18px"><span style="flex:1;font:500 12px/1 var(--body);color:var(--toast-accent)">{PAGE}</span>'
            f'<span style="color:var(--toast-text);opacity:.8;display:inline-flex">{symbol("close", size=18)}</span></div>'
            f'<div style="font:600 15px/1.3 var(--body);color:var(--toast-text);margin-top:2px">{esc(title)}</div>{rows}{rest}'
            f'<div style="display:flex;align-items:center;margin-top:8px"><span class="grow"></span><span class="btn sm" style="height:30px;background:color-mix(in srgb, var(--toast-accent) 20%, transparent);color:var(--toast-accent)">{esc(T("NOTICE_TOAST_VIEW"))}</span></div></div></div></div>')


@scene("blacklist-popup", f"A listed player is in the group: one box with the notes of the guild, outside combat and instances. It only informs ({BUILT})")
def s_popup():
    main = box(T("GBL_IN_GROUP", "Grimtusk Bloodaxe"), [("Cora", "2026-12-19", NOTES[0][2]), (T("GBL_YOU"), "2026-12-06", NOTES[1][2]), ("Aldric", "2026-11-15", NOTES[2][2])], 1)

    def line(title, text):
        return f'<b style="display:block;font:600 14px/1.3 var(--body);color:var(--text-1);margin:14px 0 2px">{title}</b><span>{text}</span>'

    plate = ('<div style="position:absolute;right:40px;top:186px;width:400px;padding:4px 22px 20px;border-radius:12px;background:var(--surface-1);font:400 13px/1.5 var(--body);color:var(--text-2)">'
             + line("When", "The player joins your group, or you join theirs. Once for each player and group.")
             + line("When not", "In combat or inside an instance: it waits until you are out, and comes only if the player is still with you.")
             + line("Where", "With the other notices: above the chat, or where you dragged them.")
             + line("What it does", "Nothing by itself. It stays until you close it. You decide whether to play.") + "</div>")
    return light(game() + party() + f'<div style="position:absolute;left:230px;top:122px"><div style="zoom:1.2">{main}</div></div>' + plate)


@scene("blacklist-officers", f"The same page for an officer: take one note off with a reason, and see who was listed and is now in the guild ({BUILT})")
def s_officers():
    rows = [r + ("",) for r in LISTED]
    rows.append(("Tamsin Brightwater", 1, "Left our raid without a word, twice.", "2026-10-21", f' <span style="margin-left:4px">{ico("groups", "warn", 16)}</span>'))
    top = tools(f'<span style="color:var(--text-2)">{esc(T("GBL_INTRO"))}</span>', right=button(T("BL_NEW"), "add"))
    chips = (f'<div style="display:flex;gap:8px;margin:2px 0 8px">{chip(T("GBL_CHIP_ALL"), "sel")}{chip(T("GBL_CHIP_MINE", 1))}{chip(T("GBL_CHIP_JOINED", 1))}{chip(T("GBL_CHIP_OFF", 2))}</div>')
    left = panel(0, 664, top + chips + listed(rows, 2) + tooltip(T("GBL_JOINED_TIP"), "left:200px;bottom:62px") + foot(T("GBL_FOOT", 10, 14, 180)))
    head = f'<div style="display:flex;align-items:center;gap:10px;height:40px"><b style="font:600 18px/1.2 var(--body)">Orgrund Ironmantle</b><span class="grow"></span>{pill(T("GBL_NOTES", 2))}</div>'
    first = a_note("Garrick", "2026-12-14", "Rolled need on every item in Scholomance.", small("delete"))
    second = a_note("Maren", "2026-12-09", "Stupid player, I am sure he cheats.", small("delete", lit=True), last=True)
    why = "An insult, not something that happened."
    reason = (f'<div style="position:absolute;left:12px;right:12px;bottom:66px;border-radius:12px;background:var(--surface-2);padding:12px"><b style="font:600 13px/1.3 var(--body)">{esc(T("GBL_TAKE_OFF_ASK", "Maren"))}</b>'
              f'<div class="small" style="color:var(--text-2);margin:4px 0 10px;line-height:1.45">{esc(T("GBL_TAKE_OFF_HELP", "Maren"))}</div>'
              f'<div style="display:flex;align-items:center;gap:8px"><div style="flex:1;min-width:0">{edit(why, 100, extra="display:flex;width:auto;height:36px")}</div><span class="small muted mono">{len(why)}/120</span></div>'
              f'<div style="display:flex;gap:8px;margin-top:12px">{button(T("GBL_TAKE_OFF"), "delete", "filled")}{btn(T("BL_CANCEL"), "text", dense=True)}</div></div>')
    right = panel(676, None, head + first + second + reason + foot(T("GBL_NOBODY") + " " + T("GBL_NOT_BLOCKED")))
    return guild_window(left + right, officer=True)
