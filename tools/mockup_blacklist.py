"""The design previews of the shared blacklist (SPEC-31, issue #751, milestone M33): proposed to the owner, nothing of it is built. The guild's
page with the combined list and an open entry, the personal page with the form that asks who may read the note, the box on the screen when
a listed player is in the group, and what an officer sees. Registered after the scenes of the news window. The words that the addon has
are read from its locale tables; the new ones are written here, because a key is added only with the code. Invented names."""
from mockup_lib import *  # noqa: F401,F403
from mockup_events import ico
from mockup_news import game, tooltip
from mockup_scenes import scene
from mockup_scenes2 import symbol
from mockup_sidemenu import GUILD_PAGES, PERSONAL, icon_button, light, open_menu, page_bar, window

PROPOSED = "proposed, not built"
PAGE = "Guild blacklist"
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
    cols = [("Player", w[0]), ("Notes", w[1]), ("Newest note", w[2]), ("Written", w[3])]
    cells = [[f'<b style="font-weight:500">{esc(n)}</b>{extra}', count(c), f'<span style="color:var(--text-2)">{esc(text)}</span>', day(d)] for n, c, text, d, extra in rows]
    return tall(table(cols, cells, sort=3, desc=True, sel=(sel,)))


def foot(text):
    return f'<div class="small muted" style="position:absolute;left:14px;right:14px;bottom:12px;line-height:1.45">{text}</div>'


def a_note(n, d, text, icons="", mine=False, last=False):
    line = "" if last else "border-bottom:1px solid var(--border-subtle);"
    own = f' {pill("You")}' if mine else ""
    return (f'<div style="padding:12px 0;{line}"><div style="display:flex;align-items:center;gap:8px;height:24px">{who(n)}{own}<span class="grow"></span>{day(d)}{icons}</div>'
            f'<div style="margin-top:6px;line-height:1.5;color:var(--text-1)">{esc(text)}</div></div>')


def small(glyph, tone="text-2", lit=False):
    back = "background:color-mix(in srgb, var(--accent-text) 16%, transparent);" if lit else ""
    return f'<span style="flex:none;width:28px;height:28px;border-radius:14px;display:grid;place-items:center;color:var(--{"accent-text" if lit else tone});{back}">{symbol(glyph, size=18)}</span>'


def guild_window(body, officer=False):
    return light(window(1380, 720, "guild", open_menu(GUILD, "gblacklist"), page_bar(T("NAV_GUILD"), PAGE, width=240), body, zoom=0.85, officer=officer, rail_badges={"home": 4, "economy": 3}))


@scene("blacklist-guild", f"Guild, Guild blacklist: the notes of all the members in one list, and the open player with three notes ({PROPOSED})")
def s_guild():
    top = tools(f'<span style="color:var(--text-2)">Notes by guildmates about players outside the guild.</span>', right=button(T("BL_NEW"), "add"))
    left = panel(0, 664, top + listed([r + ("",) for r in LISTED], 0) + foot("9 players, 13 notes. A note goes by itself 180 days after it was written."))
    icons = small("edit") + small("delete")
    head = (f'<div style="display:flex;align-items:center;gap:10px;height:40px"><b style="font:600 18px/1.2 var(--body)">Grimtusk Bloodaxe</b><span class="grow"></span>{pill("3 notes")}</div>')
    notes = "".join(a_note(n, d, text, icons if n == "Fenwick" else "", n == "Fenwick", i == 2) for i, (n, d, text) in enumerate(NOTES))
    add = f'<div style="margin-top:6px;color:var(--text-2)" class="small">Your note is here already: change it or take it back.</div>'
    right = panel(676, None, head + notes + add + foot("Nobody checked these notes. They say what one player saw."))
    return guild_window(left + right)


MINE = [("Grimtusk Bloodaxe", "Rolled need on a staff he could not use, then vendored it.", "2026-12-06", "Joined your group · 2 h ago", True),
        ("Thessaly Moonbrook", "Whispers me for gold every evening.", "2026-11-29", "Whispered you · 1 d ago", False),
        ("Branoc Frostbeard", "Away from the keyboard for half of Stratholme.", "2026-11-27", "-", True),
        ("Orla", "Never again as a tank for my runs.", "2026-10-04", "-", False)]


@scene("blacklist-share", f"Personal, Blacklist: the form asks every time who may read the note, and each row says whether it is shared ({PROPOSED})")
def s_share():
    text = "Took 40 gold for an enchant and logged out."
    field = "height:36px;width:auto;display:flex"
    form = (f'<div class="card" style="position:absolute;left:0;right:0;top:0;height:222px;padding:16px"><b style="font:600 14px/1 var(--body)">{esc(T("BL_FORM_NEW"))}</b>'
            f'<div style="display:flex;gap:8px;margin-top:14px">{edit("Lirael Duskwhisper", 260)}{btn(T("BL_USE_TARGET"), "outlined", dense=True)}</div>'
            f'<div style="display:flex;align-items:center;gap:10px;margin-top:8px"><div style="flex:1">{edit(text, 100, extra=field)}</div><span class="small muted mono">{len(text)}/120</span></div>'
            f'<div style="display:flex;gap:8px;align-items:center;margin-top:12px;color:var(--text-2)">{ico("info", "accent-text", 18)}<span>The whole guild reads a shared note, with your name. Write what happened, not what you think of the player.</span></div>'
            f'<div style="display:flex;gap:8px;margin-top:14px">{button("Share with the guild", "share", "filled")}{button("Only for me", "lock")}{btn(T("BL_CANCEL"), "text", dense=True)}</div></div>')

    def state(shared, hover=False):
        return small("share", "accent-text") if shared else small("lock", "text-3", hover)

    rows = [[f'<b style="font-weight:500">{esc(n)}</b>', f'<span style="color:var(--text-2)">{esc(why)}</span>', day(d), f'<span style="color:var(--text-2)">{esc(last)}</span>', state(shared, i == 1)]
            for i, (n, why, d, last, shared) in enumerate(MINE)]
    cols = [(T("BL_COL_PLAYER"), 180), (T("BL_COL_REASON"), 400), (T("BL_COL_ADDED"), 110), (T("BL_COL_LAST"), 220), ("Shared", 90)]
    tip_box = tooltip("Only you see this. Click to read it again and share it.", "right:14px;top:157px")
    lst = (f'<div class="card" style="position:absolute;left:0;right:0;top:234px;bottom:0;padding:14px">{tall(table(cols, rows, sort=2, desc=True))}{tip_box}'
           f'{foot("4 players, 2 of them shared. What you wrote before this version stays only yours until you share it.")}</div>')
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
    rest = f'<span style="font:400 12px/1 var(--body);color:var(--toast-text);opacity:.78">and {more} more</span>' if more else '<span style="font:400 12px/1 var(--body);color:var(--toast-text);opacity:.78">Nobody checked these notes.</span>'
    return (f'<div style="width:420px;padding:14px 14px 14px 12px;border-radius:16px;background:var(--toast-surface);border:2px solid var(--toast-accent);box-shadow:0 0 26px -2px color-mix(in srgb, var(--toast-accent) 45%, transparent)">'
            f'<div style="display:flex;gap:12px"><span style="flex:none;width:40px;height:40px;border-radius:20px;display:grid;place-items:center;background:var(--toast-accent);color:var(--toast-on-accent)">{symbol("block", size=22)}</span>'
            f'<div style="flex:1;min-width:0"><div style="display:flex;align-items:center;height:18px"><span style="flex:1;font:500 12px/1 var(--body);color:var(--toast-accent)">{PAGE}</span>'
            f'<span style="color:var(--toast-text);opacity:.8;display:inline-flex">{symbol("close", size=18)}</span></div>'
            f'<div style="font:600 15px/1.3 var(--body);color:var(--toast-text);margin-top:2px">{esc(title)}</div>{rows}'
            f'<div style="display:flex;align-items:center;margin-top:12px">{rest}<span class="grow"></span><span class="btn sm" style="height:30px;background:color-mix(in srgb, var(--toast-accent) 20%, transparent);color:var(--toast-accent)">View</span></div></div></div></div>')


@scene("blacklist-popup", f"A listed player is in the group: one box with the notes of the guild, outside combat and instances. It only informs ({PROPOSED})")
def s_popup():
    main = box("Grimtusk Bloodaxe is in your group", [("Cora", "2026-12-19", NOTES[0][2]), ("You", "2026-12-06", NOTES[1][2]), ("Aldric", "2026-11-15", NOTES[2][2])])

    def line(title, text):
        return f'<b style="display:block;font:600 14px/1.3 var(--body);color:var(--text-1);margin:14px 0 2px">{title}</b><span>{text}</span>'

    plate = ('<div style="position:absolute;right:40px;top:186px;width:400px;padding:4px 22px 20px;border-radius:12px;background:var(--surface-1);font:400 13px/1.5 var(--body);color:var(--text-2)">'
             + line("When", "The player joins your group, or you join theirs. Once for each player and group.")
             + line("When not", "In combat or inside an instance: it waits until you are out, and comes only if the player is still with you.")
             + line("Where", "With the other notices: above the chat, or where you dragged them.")
             + line("What it does", "Nothing by itself. It stays until you close it. You decide whether to play.") + "</div>")
    return light(game() + party() + f'<div style="position:absolute;left:230px;top:122px"><div style="zoom:1.2">{main}</div></div>' + plate)


@scene("blacklist-officers", f"The same page for an officer: take one note off with a reason, and see who was listed and is now in the guild ({PROPOSED})")
def s_officers():
    rows = [r + ("",) for r in LISTED]
    rows.append(("Tamsin Brightwater", 1, "Left our raid without a word, twice.", "2026-10-21", f' <span style="margin-left:4px">{ico("groups", "warn", 16)}</span>'))
    top = tools(chip("All (10)", "sel"), chip("In the guild now (1)"), chip("Taken off (2)"), right=button(T("BL_NEW"), "add"))
    left = panel(0, 664, top + listed(rows, 2) + tooltip("In the guild now: only officers see this entry", "left:60px;top:454px")
                 + foot("10 players, 14 notes. Members do not see who is in the guild now, nor what was taken off."))
    head = f'<div style="display:flex;align-items:center;gap:10px;height:40px"><b style="font:600 18px/1.2 var(--body)">Orgrund Ironmantle</b><span class="grow"></span>{pill("2 notes")}</div>'
    first = a_note("Garrick", "2026-12-14", "Rolled need on every item in Scholomance.", small("delete"))
    second = a_note("Maren", "2026-12-09", "Stupid player, I am sure he cheats.", small("delete", lit=True), last=True)
    reason = (f'<div style="border-radius:12px;background:var(--surface-2);padding:14px;margin-top:2px"><b style="font:600 13px/1.3 var(--body)">Take off the note of Maren?</b>'
              f'<div class="small" style="color:var(--text-2);margin:4px 0 10px;line-height:1.45">Nobody in the guild sees it any more. Maren reads your reason and your name.</div>'
              f'{edit("An insult, not something that happened.", 100, extra="display:flex;width:auto")}'
              f'<div style="display:flex;gap:8px;margin-top:12px">{button("Take off", "delete", "filled")}{btn(T("BL_CANCEL"), "text", dense=True)}</div></div>')
    right = panel(676, None, head + first + second + reason + foot("Blocked players, who may not apply to the guild, are another list: Officers, Applications."))
    return guild_window(left + right, officer=True)
