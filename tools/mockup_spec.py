"""The annotated mockup pages of docs/specs/mockups/html/ (written by `python -X utf8 tools/make_mockups.py --spec`, rendered by
docs/specs/mockups/render.sh). They share the scenes and the building blocks of the design previews, so the two sets never
disagree: the previews show every case, these pages show the main screens with numbered callouts and a legend (the clean
copies, without callouts, are what the wiki and the READMEs embed: docs/specs/mockups/img/clean/). The design-system page shows the
tokens of the three themes and the pieces of the widget kit.
"""
from mockup_lib import *  # noqa: F401,F403
import mockup_lib as lib
import mockup_scenes as s1
import mockup_scenes2 as s2

SWATCH_TOKENS = ["bg", "surface-1", "surface-2", "surface-3", "raised", "text-1", "text-3", "accent", "secondary-container", "accent-2", "neon", "ok", "warn", "err"]


def design_system():
    def theme_card(th):
        tk = lib.THEMES[th]
        sw = "".join(f'<div style="width:40px"><div style="height:30px;border-radius:6px;background:{tk[k]};box-shadow:0 0 0 1px {tk["border"]}"></div>'
                     f'<div style="font:9px/1.2 var(--mono);color:var(--text-3);margin-top:3px;white-space:nowrap;overflow:hidden">{k.replace("surface", "surf")}</div></div>' for k in SWATCH_TOKENS)
        grad = f'<div style="height:6px;border-radius:3px;background:linear-gradient(120deg,{tk["grad"]});margin-top:10px"></div>'
        return card(f'<div style="display:flex;align-items:center;margin-bottom:10px"><h2 style="margin:0">{lib.THEME_NAME[th]}</h2><span class="grow"></span>'
                    f'<span class="muted small">{"light" if th == "aurora" else "dark"}{" · default" if th == "nebula" else ""}</span></div>'
                    f'<div style="display:flex;flex-wrap:wrap;gap:8px 6px;width:326px">{sw}</div>{grad}', "width:366px;padding:16px 20px;border-radius:14px")
    themes = "".join(theme_card(t) for t in lib.THEME_ORDER)
    classes = "".join(f'<span style="display:inline-block;width:104px">{badge(c)}<span class="cn small" style="color:{color_of(c)}">{class_name(c)}</span></span>' for c in CLASSES)
    slots = "".join(slot(i + 2, 1 + i * 9, q) for i, q in enumerate([1, 2, 3, 4, 1, 2, 3])) + slot()
    sample = table([("Name", 130), ("Lvl", 50), ("Rank", 120)], [[badge("MAGE") + name("Brynn", "MAGE"), "60", "Officer"], [badge("ROGUE") + name("Fenwick", "ROGUE"), "60", "Veteran"],
                                                                   [badge("PRIEST") + name("Cora", "PRIEST"), "58", "Officer"]], sort=0, sel=(1,))
    return f'''<div style="position:absolute;inset:0;padding:22px 30px;background:var(--bg)">
      <div style="display:flex;align-items:center;gap:14px">{logo(40)}<div><div style="font:700 18px/1 var(--display);letter-spacing:.12em;text-transform:uppercase;color:var(--accent-text);text-shadow:0 0 12px var(--glow)">Azeroth Accord</div>
        <div class="muted small" style="margin-top:6px">Design system: the three themes and the pieces of the widget kit (the family of Finland Dragon Credit Points)</div></div></div>
      <div style="display:flex;gap:16px;margin-top:16px">{themes}</div>
      <div style="display:flex;gap:30px;margin-top:20px">
        <div style="width:410px"><div class="eyebrow">Type</div>
          <div style="font:700 15px/1 var(--display);letter-spacing:.12em;text-transform:uppercase;margin-top:10px">Display · Orbitron</div>
          <div style="font:600 14px/1 var(--body);margin-top:10px">Titles · Outfit SemiBold</div><div style="margin-top:8px">Body text · Outfit 13</div>
          <div class="small muted" style="margin-top:6px">Small and secondary text</div><div class="mono small" style="margin-top:6px">Numbers and reports · JetBrains Mono</div>
          <div class="eyebrow" style="margin-top:18px">Buttons and pills</div>
          <div style="display:flex;gap:8px;align-items:center;flex-wrap:wrap;margin-top:10px">{btn("Filled", "filled", dense=True)}{btn("Tonal", dense=True)}{btn("Outlined", "outlined", dense=True)}{btn("Text", "text", dense=True)}</div>
          <div style="display:flex;gap:8px;align-items:center;margin-top:10px">{chip("Chip")}{chip("Selected", "sel")}{select("Select", 110)}{switch(True)}{switch(False)}</div>
          <div style="display:flex;gap:8px;align-items:center;margin-top:10px">{pill("accent", "accent")}{pill("ok", "ok")}{pill("warn", "warn")}{pill("3", "err")}{pill("neutral")}</div>
          <div style="margin-top:10px">{seg(["Segmented", "Buttons", "Row"], 1)}</div><div style="margin-top:10px">{search("search text", 190)} {edit("typed text", 150)}</div></div>
        <div style="width:380px"><div class="eyebrow">Class squares</div><div style="line-height:2;margin-top:6px">{classes}</div>
          <div class="eyebrow" style="margin-top:14px">Bank slots and coins</div><div style="display:flex;gap:4px;margin-top:8px">{slots}</div><div style="margin-top:8px">{coins(1284560)}</div>
          <div class="eyebrow" style="margin-top:16px">Table</div><div style="margin-top:8px">{sample}</div></div>
        <div style="position:relative;width:170px"><div class="eyebrow">Menu</div><div class="menu" style="position:static;width:170px;margin-top:10px">
          <div class="head">Class</div><div class="on">All classes</div><div>Mage</div><div>Rogue</div></div></div></div></div>'''


def _page(body, theme="nebula"):
    return f'''<!doctype html><html lang="en" data-theme="{theme}"><head><meta charset="utf-8"><title>Azeroth Accord mockup</title>
<link rel="stylesheet" href="accord.css"><script src="accord.js"></script></head>
<body><div class="stage">{body}</div>
<div class="dp"><b>DESIGN PREVIEW</b><span class="cap">Original drawing from the addon's layout and texts (see docs/specs/mockups/README.md)</span><span class="r">Not a screenshot: invented data</span></div></body></html>'''.replace("{ASSETS}", "../../../../assets")


def pages():
    out = {"00-design-system": _page(design_system())}
    out["01-accord-tab"] = _page(s1.s_accord_tab() + "".join([callout(1, 1100, 330), callout(2, 24, 124), callout(3, 136, 372), callout(4, 172, 110), callout(5, 273, 177),
                                                              callout(6, 1019, 307), callout(7, 905, 44), callout(8, 80, 672)]) +
                                 legend(["The Accord tab, under the game's four (the addon's logo)", "The navigation rail: one icon per destination, the open one in the accent; the name in a tooltip", "The menu of pages of the place, closed to icons here because the guild window is narrow: the name in a tooltip, the arrow before the name opens it over the page",
                                         "Filters: online, by account, class, role, rank, profession; then the column chooser and the export", "Sortable column titles; the sorted one is in the accent colour",
                                         "A click on a row opens the member card", "Search, refresh, help and Pop out (the same panel in a window of its own)", "The sync state: guildmates with the addon, last update"]))
    out["02-member-card"] = _page(s1.s_member_card() + "".join([callout(1, 764, 148), callout(2, 764, 277), callout(3, 764, 402), callout(4, 764, 493), callout(5, 764, 602), callout(6, 764, 642)]) +
                                  legend(["The member: role, name, level, class, badges (online, main, version of Accord), Whisper and Invite", "Details", "Professions and the source of each (the game or the member's addon)",
                                          "Every character of the same account", "Contacts: a click copies; Add BattleTag friend", "A long card scrolls with the mouse wheel: likes (one per player, irreversible) and the social index come after"], left=True))
    out["03-bank-requests"] = _page(s2.s_bank_requests() + "".join([callout(1, 296, 196), callout(2, 822, 128), callout(3, 762, 493), callout(4, 1150, 190), callout(5, 1150, 620), callout(6, 11, 357)]) +
                                    legend(["The menu of pages, with the Bank's modes under the open page: Tabs, Requests, Inbox (with the officers' waiting count), Log, Donations, Money", "New request: the panel empty, for gold or an item the bank does not hold",
                                            "Each item's row has its Request button (icon only while the panel is open here)", "The side panel: kind, the item of the row (it can be changed), how many, tip, reason",
                                            "Send request; the request then appears in the Inbox", "The count of requests waiting, on the Economy icon of the rail"], left=True))
    return out
