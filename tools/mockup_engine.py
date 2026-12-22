"""The design previews of what the player sees of the new sync engine (M30.4, M31.0, SPEC-29 §8.5, §10.3): two versions of a page, the
officers' page To review, the page Key of Settings and the dialog that takes a key back, the Guild Master's page Officers' keys, the
window of a copied file and the officers' page Bring over of the change-over (M31.1). Registered after the scenes of the Builds
destination. The engine is off in every published version, so none of this is in the addon yet: each caption says so. Texts from
the addon's locale tables; invented data."""
from mockup_lib import *  # noqa: F401,F403
from mockup_scenes import scene
from mockup_scenes2 import symbol

NOT_YET = "new sync engine, not active yet"


def _kind(kind, token):
    icon = {"conflict": "difference", "missing": "hourglass_top", "officer": "shield_person", "here": "database"}[kind]
    return f'<span style="color:var(--{token});display:inline-flex;vertical-align:middle">{symbol(icon, size=16)}</span>'


def strip(parts):
    """The line at the foot of a page (UI/RecordState.lua): what the sync knows of the records of this page."""
    text = " · ".join(T("STATE_COUNT", T("STATE_" + k.upper()), n) for k, n in parts)
    return (f'<div style="position:absolute;left:0;right:0;bottom:0;height:24px;border-top:1px solid var(--border-subtle);display:flex;align-items:center;gap:6px;'
            f'font-size:12px;color:var(--text-2)">{_kind(parts[0][0], "warn" if parts[0][0] in ("conflict", "missing") else "text-2")}<span>{esc(text)}</span></div>')


PAGES = [("Guild info", ""), ("Rules", "conflict"), ("FAQ", ""), ("Raid management", "missing"), ("Roster management", ""), ("Loot management", "")]


@scene("sync-two-versions", f"Guild handbook: two officers changed the same page at once, and another page waits for its newest text ({NOT_YET})")
def s_two_versions():
    rows = ""
    for title, kind in PAGES:
        on = title == "Rules"
        mark = f'<span class="small" style="color:var(--warn)">{esc(T("STATE_CONFLICT"))}</span>' if kind == "conflict" else ""
        rows += (f'<div style="display:flex;align-items:center;gap:6px;height:32px;padding:0 8px;border-radius:8px;{"background:var(--raised)" if on else ""}">'
                 f'<span style="flex:1;white-space:nowrap">{esc(title)}</span>{mark}</div>')
    text = "".join(f'<p style="margin:0 0 10px">{esc(p)}</p>' for p in (
        "Be kind. We are here to relax after work.", "Raids start at 21:00. Be at the stone ten minutes before.",
        "The bank is for everybody: ask in Requests, and an officer answers within a day.", "Questions? Whisper any officer."))
    reader = (f'<h1 style="margin:0">{esc("Rules")}</h1><div class="small muted" style="margin:6px 0 16px">{esc(T("HANDBOOK_META", "2026-12-14", "Orsola"))}'
              f'<span style="color:var(--warn)"> · {esc(T("STATE_CONFLICT"))}</span></div><div style="max-width:520px;line-height:1.5">{text}</div>')
    tip_text = f'<b>{esc(T("STATE_CONFLICT"))}</b><div class="small" style="color:var(--text-2);margin-top:4px">{esc(T("STATE_CONFLICT_TIP"))}</div>'
    body = (f'<div class="rel" style="height:100%"><div style="position:absolute;left:0;top:8px;width:230px">{rows}</div>'
            f'<div style="position:absolute;left:262px;top:0;right:0">{reader}</div>{strip([("conflict", 1), ("missing", 1)])}</div>')
    return full("handbook", body, peers=6) + tip(612, 520, tip_text, 300)


def version(title, who, lines, button, kind, extra=""):
    text = "".join(f'<div style="margin-bottom:6px;color:var(--{"text-1" if bright else "text-3"})">{esc(line)}</div>' for line, bright in lines)
    return (f'<div style="flex:1;display:flex;flex-direction:column"><h2 style="margin:0">{esc(title)}</h2><div class="small muted" style="margin:4px 0 14px">{esc(who)}</div>'
            f'<div style="flex:1;line-height:1.45">{text}</div><div style="display:flex;gap:8px">{btn(button, kind, dense=True)}{extra}</div></div>')


@scene("sync-to-review", f"Officers, To review: both texts side by side, what differs is bright, one click chooses ({NOT_YET})")
def s_review():
    items = [(T("REV_TITLE", T("VIEW_HANDBOOK"), "Rules"), "REV_KIND_CONFLICT", True), (T("REV_TITLE", T("VIEW_SCHEDULE"), "Molten Core"), "REV_KIND_CONFLICT", False),
             (T("REV_TITLE", T("VIEW_HANDBOOK"), "Loot management"), "REV_KIND_LATE", False)]
    rows = "".join(f'<div style="height:44px;padding:6px 8px;border-radius:8px;{"background:var(--raised)" if on else ""}"><div style="white-space:nowrap;overflow:hidden;text-overflow:ellipsis">{esc(t)}</div>'
                   f'<div class="small muted">{esc(T(k))}</div></div>' for t, k, on in items)
    same = [("Be kind. We are here to relax after work.", False)]
    left = version(T("REV_SHOWN"), T("REV_BY", "Orsola", "2026-12-14 21:42"), [(T("REV_FIELD", T("REVF_TITLE"), "Rules"), False)] + same + [
        ("Raids start at 21:00. Be at the stone ten minutes before.", True), ("The bank is for everybody: ask in Requests, and an officer answers within a day.", False),
        ("Questions? Whisper any officer.", True)], T("REV_KEEP"), "tonal", btn(T("REV_OPEN"), "text", dense=True))
    right = version(T("REV_OTHER"), T("REV_BY", "Fenwick", "2026-12-14 21:40"), [(T("REV_FIELD", T("REVF_TITLE"), "Rules"), False)] + same + [
        ("Raids start at 20:30. Bring your own potions.", True), ("The bank is for everybody: ask in Requests, and an officer answers within a day.", False)], T("REV_KEEP"), "tonal")
    body = (f'<div class="rel" style="height:100%"><div class="small" style="color:var(--text-2)">{esc(T("REV_HELP"))}</div>'
            f'<div style="position:absolute;left:0;top:44px;width:230px">{rows}</div>'
            f'<div style="position:absolute;left:246px;right:0;top:44px;bottom:30px;display:flex;gap:20px">{left}{right}</div>'
            f'<div class="small muted" style="position:absolute;left:0;bottom:2px">{esc(T("REV_COUNT", 3))}</div></div>')
    return full("officers:toreview", body, badge=1, tab_badge=None, searchable=False)


def keycard(inner):
    return card(inner, "margin-bottom:16px")


def own_card(making=None):
    """The card of this computer's key: ready (with Make a new key, for members and officers alike since M31.0), or being made, with
    the bar and the words of the mouse movement after Make it now."""
    if making is None:
        state = f'<div style="margin-top:10px">{esc(T("KEY_STATE_HERE", "K7PQ2M"))}</div>'
        tail = f'<div style="margin-top:10px">{btn(T("KEY_NEW"), "outlined", dense=True)}</div>'
    else:
        state = (f'<div style="margin-top:10px">{esc(T("KEY_STATE_MAKING", making))}</div><div class="bar" style="margin-top:8px;width:300px;height:6px;border-radius:3px">'
                 f'<i style="width:{making}%"></i></div><div class="small" style="margin-top:6px;color:var(--accent)">{esc(T("KEY_MOVE"))}</div>')
        tail = ""
    return keycard(f'<h2>{esc(T("KEY_TITLE"))}</h2><div style="margin-top:6px;color:var(--text-2)">{esc(T("KEY_WHAT"))}</div>'
                   f'{state}<div class="small muted" style="margin-top:10px">{esc(T("KEY_PLAIN"))}</div>{tail}')


def unknown_card():
    return keycard(f'<h2>{esc(T("KEY_KIND_UNKNOWN", "R4XWB9"))}</h2><div style="margin-top:6px;color:var(--text-2);line-height:1.5">{esc(T("KEY_UNKNOWN_WHAT"))}<br>{esc(T("KEY_SINCE", "2026-12-12"))}<br>'
                   f'{esc(T("KEY_BY", "Orsola"))}</div><div style="margin-top:12px">{btn(T("KEY_IS_MINE"), "tonal", dense=True)}</div><div style="margin-top:8px">{btn(T("KEY_NOT_MINE"), "outlined", dense=True)}</div>')


def key_page(left, right, intro="KEY_OTHER_INTRO", flex=1):
    return (f'<div class="rel"><div style="color:var(--text-2);margin-bottom:14px">{esc(T(intro))}</div>'
            f'<div style="display:flex;gap:16px;align-items:flex-start"><div style="flex:1">{left}</div><div style="flex:{flex}">{right}</div></div></div>')


@scene("sync-key", f"Settings, Key: a new key is being made while the mouse moves, and an unknown key that the player has to say something about ({NOT_YET})")
def s_key():
    return full("settings:key", key_page(own_card(making=64), unknown_card()), searchable=False)


@scene("sync-officer-key", f"Settings, Key, for an officer: the key that Accord makes counts for an officer too; one made outside the game is optional ({NOT_YET})")
def s_officer_key():
    steps = "<br>".join(esc(x) for x in T("KEY_OFFICER_STEPS").split("\n"))
    officer = keycard(f'<h2>{esc(T("KEY_OFFICER_TITLE"))}</h2><div style="margin-top:6px;color:var(--text-2)">{esc(T("KEY_OUTSIDE_OPTIONAL"))}</div>'
                      f'<div style="margin-top:10px;color:var(--text-2);line-height:1.5">{steps}</div><div style="margin-top:6px">{btn(T("KEY_ADDRESS"), "text", dense=True)}</div>'
                      f'<div style="margin-top:10px">{edit(T("KEY_PASTE_HINT"), 300, muted=True)}</div><div style="margin-top:8px">{btn(T("KEY_USE"), "filled", dense=True)}</div>'
                      f'<div class="small" style="margin-top:10px;color:var(--warn)">{esc(T("KEY_OFFICER_NEVER"))}</div>')
    return full("settings:key", key_page(own_card(), officer, intro="KEY_OTHER_NONE", flex=1.15), searchable=False)


@scene("sync-take-back", f"Taking a key back: the moment has to be before anybody else could have it, and what stays is said first ({NOT_YET})")
def s_take_back():
    choices = [T("KEY_BACK_DAY"), T("KEY_BACK_DAYS", 3), T("KEY_BACK_DAYS", 7), T("KEY_BACK_DAYS", 14), T("KEY_BACK_NEVER")]
    rows = "".join(f'<div style="height:30px;line-height:30px;padding:0 10px;border-radius:8px;{"background:var(--raised)" if i == 2 else ""}">{esc(c)}</div>' for i, c in enumerate(choices))
    dialog = (f'<div style="position:absolute;inset:0;background:rgba(0,0,0,.55)"></div><div style="position:absolute;left:370px;top:130px;width:460px;background:var(--surface-3);border-radius:28px;padding:24px;'
              f'box-sizing:border-box"><div style="font-size:20px;font-weight:600">{esc(T("KEY_BACK_TITLE", "K7PQ2M"))}</div><div style="margin:10px 0 14px;color:var(--text-2);line-height:1.45">{esc(T("KEY_BACK_TEXT"))}</div>'
              f'{rows}<div class="small" style="margin:12px 0 18px;color:var(--text-2)">{esc(T("KEY_BACK_STAYS", 41))}</div>'
              f'<div style="display:flex;justify-content:flex-end;gap:8px">{btn(T("COPY_CLOSE"), "text")}{btn(T("KEY_TAKE_BACK"), "filled")}</div></div>')
    return full("settings:key", key_page(own_card(), unknown_card()), searchable=False) + dialog


OFFICERS = [("Orsola", [T("OKEYS_CONFIRMED_TWO", "K7PQ2M", 2)], True, False),
            ("Bram", [T("OKEYS_CONFIRMED_GM", "B2XN7Q")], False, True),
            ("Cedric", [T("OKEYS_WAITING", "H4TT9C")], False, True),
            ("Dagny", [T("OKEYS_NONE")], False, False)]


@scene("sync-officer-keys", f"Settings, Officers' keys, for the Guild Master: who has a key, which are confirmed, who was not heard yet, and taking a key back ({NOT_YET})")
def s_officer_keys():
    cards = []
    for who, lines, me, back in OFFICERS:
        title = T("OKEYS_YOU", who) if me else who
        key = lines[0].split(":")[0].split(" ")[-1] if back else ""
        button = f'<div style="margin-top:10px">{btn(T("OKEYS_TAKE_BACK", key), "outlined", dense=True)}</div>' if back else ""
        cards.append(keycard(f'<h2>{esc(title)}</h2><div style="margin-top:6px;color:var(--text-2);line-height:1.5">{"<br>".join(esc(x) for x in lines)}</div>{button}'))
    intro = "".join(f'<p style="margin:0 0 10px;color:var(--text-2);line-height:1.45">{esc(x)}</p>' for x in (T("OKEYS_INTRO"), T("OKEYS_HONEST"), T("OKEYS_SUMMARY", 4, 2, 1, 1)))
    body = (f'<div class="rel">{intro}<div style="display:flex;gap:16px;align-items:flex-start;margin-top:6px"><div style="flex:1">{cards[0]}{cards[2]}</div>'
            f'<div style="flex:1">{cards[1]}{cards[3]}</div></div></div>')
    return full("settings:officerkeys", body, searchable=False)


@scene("sync-copied-file", f"A copied file: no tabs, only one window that says whose copy it is, and Start again after a confirmation ({NOT_YET})")
def s_copied():
    text = "".join(f'<p style="margin:0 0 10px">{esc(p)}</p>' for p in T("FOREIGN_TEXT").split("\n\n"))
    world = ('<div style="position:absolute;inset:0;background:radial-gradient(ellipse at 30% 40%,#2a3a4a 0%,#141c26 55%,#0b0f15 100%)"></div>'
             '<div style="position:absolute;inset:0;background:rgba(0,0,0,.5)"></div>')
    dialog = (f'<div style="position:absolute;left:340px;top:110px;width:520px;background:var(--surface-3);border-radius:28px;padding:24px;box-sizing:border-box">'
              f'<div style="font-size:20px;font-weight:600">{esc(T("FOREIGN_TITLE"))}</div><div style="margin:12px 0 10px;color:var(--text-2);line-height:1.45">{text}</div>'
              f'<div class="small" style="margin:4px 0 16px;color:var(--warn)">{esc(T("FOREIGN_SURE"))}</div>'
              f'<div style="display:flex;justify-content:flex-end;gap:8px">{btn(T("COPY_CLOSE"), "text")}{btn(T("CONFIRM_BUTTON"), "filled")}</div></div>')
    return f'<div style="position:relative;width:1200px;height:686px;overflow:hidden">{world}{dialog}</div>'


COPY_PAGES = [("Guild info", "new"), ("Raid nights", "new"), ("Loot rules", "new"), ("Welcome", "here")]
COPY_BLOCKS = [("Grumpy", "new"), ("Spammer", "new")]


def _rows(items):
    return "<br>".join(esc(T({"new": "CHG_ROW_NEW", "here": "CHG_ROW_HERE"}[st], label)) for label, st in items)


@scene("sync-bring-over", f"Settings, Bring over, for an officer on the day of the change-over: what would be written from the old data, then one click ({NOT_YET})")
def s_bring_over():
    pages = COPY_PAGES + [(T("CHG_DELETED", "FAQ"), "new")]
    new = sum(1 for _, st in pages + COPY_BLOCKS if st == "new") + 2
    top = keycard(f'<h2>{esc(T("CHG_TITLE"))}</h2><div style="margin-top:6px;color:var(--text-2)">{esc(T("CHG_SIGNED", "Orsola", "K7PQ2M"))}</div>'
                  f'<div style="margin-top:12px">{btn(T("CHG_BUTTON", new), "filled", dense=True)}</div>')
    book = keycard(f'<h2>{esc(T("CHG_HANDBOOK", len(COPY_PAGES)))}</h2><div style="margin-top:6px;color:var(--text-2);line-height:1.5">{_rows(pages)}</div>')
    guild = keycard(f'<h2>{esc(T("CHG_GUILDPAGE"))}</h2><div style="margin-top:6px;color:var(--text-2);line-height:1.5">'
                    f'{_rows([(T("CHG_PROFILE_ROW"), "new"), (T("CHG_LOGO_ROW"), "new")])}</div>')
    blocks = keycard(f'<h2>{esc(T("CHG_BLOCKS", len(COPY_BLOCKS)))}</h2><div style="margin-top:6px;color:var(--text-2);line-height:1.5">{_rows(COPY_BLOCKS)}</div>')
    nope = keycard(f'<h2>{esc(T("CHG_NOT_TITLE"))}</h2><div style="margin-top:6px;color:var(--text-2);line-height:1.45">{esc(T("CHG_NOT"))}</div>')
    intro = "".join(f'<p style="margin:0 0 10px;color:var(--text-2);line-height:1.45">{esc(x)}</p>' for x in (T("CHG_INTRO"), T("CHG_ONE")))
    body = (f'<div class="rel">{intro}<div style="display:flex;gap:16px;align-items:flex-start;margin-top:6px"><div style="flex:1">{top}{guild}{nope}</div>'
            f'<div style="flex:1">{book}{blocks}</div></div></div>')
    return full("settings:changeover", body, searchable=False)
