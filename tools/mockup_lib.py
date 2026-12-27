"""HTML building blocks for tools/make_mockups.py: the design previews of the Azeroth Accord interface in the new look (M6.16).

Pure string helpers: no browser, no file access except reading the locale tables. The look is the one of the widget kit and of
UI/Theme.lua (docs/specs/ui-style.md): the tokens below are the three themes of the addon (Nebula, Aurora, Accord), `css()`
turns them into docs/specs/mockups/html/accord.css (written by `python -X utf8 tools/make_mockups.py --spec`), and the pieces
(`btn`, `chip`, `table`, `card`...) draw what the kit draws under Material 3 (docs/specs/ui-style.md §9): the four kinds of button,
filter chips, segmented buttons, a DataTable with capitals in its header, cards, switches. Every text of the interface is read from AzerothAccord/Locale/enUS.lua (or itIT.lua), so a preview never disagrees
with the addon; only the invented data (guild, characters, items) is written in the scenes.

Adapted from Finland Dragon Credit Points (tools/mockup_lib.py), same owner, GPL-3.0 (ADR 0021): the style sheet and the
components follow FDCP's, so the two addons look the same; the tokens are Accord's (UI/Theme.lua). Each preview draws what the
addon can build in game, not what a browser can do: no backdrop blur, glow only where an additive texture can put it.

Original art only: the class squares, guild emblem, tab icons and item pictures are drawn with CSS and inline SVG; the pictures
are the addon's own logo and the NEBULA logos of assets/. The fonts are the ones the addon ships (Outfit, JetBrains Mono,
Orbitron: SIL OFL 1.1, AzerothAccord/Media/Fonts/); nothing is loaded from the network. No Blizzard art.
"""
import base64
import functools
import os
import re
import struct
import zlib

import make_icons

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LOCALE_DIR = os.path.join(ROOT, "AzerothAccord", "Locale")
_LINE = re.compile(r'^L\["([A-Z0-9_]+)"\] = "((?:[^"\\]|\\.)*)"\s*$', re.M)
_cache = {}


def _load(lang):
    if lang not in _cache:
        with open(os.path.join(LOCALE_DIR, lang + ".lua"), encoding="utf-8") as f:
            _cache[lang] = {k: v.replace('\\"', '"').replace("\\n", "\n").replace("\\\\", "\\") for k, v in _LINE.findall(f.read())}
    return _cache[lang]


LANG = ["enUS"]


def set_lang(lang):
    LANG[0] = lang


def T(key, *args, lang=None):
    """The interface text of `key` in the current language, formatted like Lua's string.format (the same % codes)."""
    text = _load(lang or LANG[0])[key]
    return text % args if args else text


def esc(s):
    return str(s).replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


# ---- the three themes: the tokens of AzerothAccord/UI/Theme.lua (ui-style.md §4) -----------------------------------------------
THEME_ORDER = ["nebula", "aurora", "accord"]
THEMES = {
    "nebula": {
        "bg": "#0B0612", "surface-1": "#110A1A", "surface-2": "#170F22", "surface-3": "#1E142C", "raised": "#2A1D3B", "outline": "#6D637D",
        "border-subtle": "rgba(243,238,247,.08)", "border": "rgba(243,238,247,.14)", "border-strong": "rgba(243,238,247,.26)",
        "text-1": "#F3EEF7", "text-2": "#C3B8D1", "text-3": "#9A8FAB", "on-accent": "#1A0710",
        "accent": "#FC7E46", "accent-hover": "#FDA877", "accent-text": "#FC8C46", "accent-2": "#EE4662",
        "neon": "#C45BC4", "neon-core": "#9A2A9A", "ok": "#46C28F", "warn": "#F2B33D", "err": "#FF6369",
        "grad": "#FC8C46, #EE4662 38%, #9A2A9A 72%, #702AA8", "glow": "rgba(154,42,154,.55)", "glow-accent": "rgba(252,126,70,.35)",
        "highlight": "rgba(255,255,255,.06)", "scrim": "rgba(5,2,10,.72)",
        "secondary-container": "#3B2A52", "on-secondary-container": "#EBDDF8", "inverse-surface": "#E9E2F0",
        "toast-surface": "#251735", "toast-text": "#F8F2FC", "toast-accent": "#FC8C46", "toast-on-accent": "#1A0710",
        "inverse-on-surface": "#251B30", "on-error": "#3D0509", "control-active": "#2EC4A6",
    },
    "aurora": {
        "bg": "#F5F8FA", "surface-1": "#FFFFFF", "surface-2": "#EAF0F4", "surface-3": "#E1E9EF", "raised": "#FFFFFF", "outline": "#748493",
        "border-subtle": "rgba(11,27,43,.07)", "border": "rgba(11,27,43,.13)", "border-strong": "rgba(11,27,43,.24)",
        "text-1": "#0B1B2B", "text-2": "#3C4E60", "text-3": "#526476", "on-accent": "#FFFFFF",
        "accent": "#0054B6", "accent-hover": "#003F8A", "accent-text": "#0054B6", "accent-2": "#00766C",
        "neon": "#008F84", "neon-core": "#009A9A", "ok": "#176A46", "warn": "#835300", "err": "#B02329",
        "grad": "#0054B6, #007EA8 35%, #00A89A 65%, #70C446", "glow": "rgba(0,168,154,.25)", "glow-accent": "rgba(0,84,182,.18)",
        "highlight": "rgba(255,255,255,.6)", "scrim": "rgba(11,27,43,.45)",
        "secondary-container": "#C8DAF0", "on-secondary-container": "#0A2A4F", "inverse-surface": "#24303D",
        "toast-surface": "#182636", "toast-text": "#F2F7FB", "toast-accent": "#FF9A3D", "toast-on-accent": "#1F0E00",
        "inverse-on-surface": "#EEF3F7", "on-error": "#FFFFFF", "control-active": "#00695F",
    },
    "accord": {
        "bg": "#04171A", "surface-1": "#0A2327", "surface-2": "#102E31", "surface-3": "#16393B", "raised": "#1D4546", "outline": "#65867F",
        "border-subtle": "rgba(232,243,236,.08)", "border": "rgba(232,243,236,.14)", "border-strong": "rgba(232,243,236,.26)",
        "text-1": "#E8F3EC", "text-2": "#BFD6CB", "text-3": "#8FB0A3", "on-accent": "#261C00",
        "accent": "#D9B54E", "accent-hover": "#E8CB72", "accent-text": "#D9B54E", "accent-2": "#4FBF8E",
        "neon": "#7DE8B5", "neon-core": "#3FB07F", "ok": "#5CCB8D", "warn": "#F2B33D", "err": "#FF877C",
        "grad": "#D9B54E, #9FE3A8 33%, #4FBF8E 66%, #1F7A64", "glow": "rgba(63,176,127,.45)", "glow-accent": "rgba(217,181,78,.35)",
        "highlight": "rgba(255,255,255,.06)", "scrim": "rgba(1,10,12,.72)",
        "secondary-container": "#3D4426", "on-secondary-container": "#F1E7BE", "inverse-surface": "#DDEBE3",
        "toast-surface": "#12373A", "toast-text": "#F1FAF4", "toast-accent": "#FF9A3D", "toast-on-accent": "#231000",
        "inverse-on-surface": "#10292A", "on-error": "#3D0702", "control-active": "#3DD9BA",
    },
}
THEME_NAME = {"nebula": "Nebula", "aurora": "Aurora", "accord": "Accord"}
# the part of the stage behind the window (the game world: an original dark drawing; a light one for the light theme, as in FDCP)
STAGE = {
    "nebula": ("#05030A", "radial-gradient(circle at 25% 15%, #1A1030, #05030A 70%)"),
    "aurora": ("#C9D3DB", "radial-gradient(circle at 30% 20%, #DCE6EE, #B9C6D1)"),
    "accord": ("#020C0E", "radial-gradient(circle at 25% 15%, #0B3036, #020C0E 70%)"),
}

FONT_DISPLAY = "'Orbitron', 'Bahnschrift', 'Segoe UI', sans-serif"
FONT_BODY = "'Outfit', 'Segoe UI', system-ui, sans-serif"
FONT_MONO = "'JetBrains Mono', 'Cascadia Mono', 'Consolas', monospace"
FONTS = "../../../../AzerothAccord/Media/Fonts"   # from docs/specs/mockups/html/accord.css to the addon's own font files


def _tokens(theme):
    t = THEMES[theme]
    lines = [f"  --{k}: {v};" for k, v in t.items() if k != "grad"]
    lines.append(f"  --grad: linear-gradient(120deg, {t['grad']});")
    lines.append(f"  --stage: {STAGE[theme][1]}; --stage-bg: {STAGE[theme][0]};")
    return "\n".join(lines)


def css():
    """docs/specs/mockups/html/accord.css: the three themes as tokens and every piece of the kit drawn with them."""
    faces = "".join(
        f"@font-face {{ font-family: '{fam}'; font-weight: {w}; src: url('{FONTS}/{file}') format('truetype'); }}\n"
        for fam, w, file in [("Outfit", 400, "Outfit-Regular.ttf"), ("Outfit", 500, "Outfit-Medium.ttf"), ("Outfit", 600, "Outfit-SemiBold.ttf"),
                             ("JetBrains Mono", 400, "JetBrainsMono-Regular.ttf"), ("JetBrains Mono", 500, "JetBrainsMono-Medium.ttf"),
                             ("Orbitron", 700, "Orbitron-Bold.ttf")])
    themes = f":root {{\n{_tokens('nebula')}\n  --display: {FONT_DISPLAY}; --body: {FONT_BODY}; --mono: {FONT_MONO};\n}}\n"
    for th in ("aurora", "accord"):
        themes += f":root[data-theme=\"{th}\"] {{\n{_tokens(th)}\n}}\n"
    return HEADER + faces + themes + RULES


HEADER = """/* Azeroth Accord: the style sheet of the design previews. GENERATED by tools/mockup_lib.py (`python -X utf8 tools/make_mockups.py --spec`): do not edit.
   The three themes of the addon (Nebula, Aurora, Accord: AzerothAccord/UI/Theme.lua) as tokens, and the pieces of the widget kit drawn with them,
   after the style sheet of Finland Dragon Credit Points (same owner, GPL-3.0). The fonts are the addon's own (SIL OFL 1.1). Original drawing:
   no game art, nothing is loaded from the network. */
"""

RULES = """
* { box-sizing: border-box; margin: 0; padding: 0; }
html, body { margin: 0; padding: 0; }
body { background: var(--stage-bg); font: 400 13px/1.4 var(--body); color: var(--text-1); width: 1200px; }
.stage { position: relative; width: 1200px; height: 720px; overflow: hidden; background: var(--stage); }
.dp { height: 34px; display: flex; align-items: center; gap: 14px; padding: 0 16px; background: #000; color: #bbb; font: 12px/1 'Segoe UI', sans-serif; width: 1200px; }
.dp b { color: #fff; letter-spacing: .12em; white-space: nowrap; }
.dp span { white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.dp .r { margin-left: auto; color: #888; }
.mono { font-family: var(--mono); }
.muted, .grey { color: var(--text-3); }
.gold, .blue { color: var(--accent-text); }
.green { color: var(--ok); }
.red { color: var(--err); }
.small { font-size: 12px; }
.grow { flex: 1; }
h2 { font: 600 14px/1.2 var(--body); color: var(--text-1); margin-bottom: 4px; }
h3 { font: 600 14px/1.2 var(--body); color: var(--text-1); margin-bottom: 4px; }
p { margin: 0 0 8px; }
.eyebrow { font: 500 11px/1 var(--body); letter-spacing: .22em; text-transform: uppercase; color: var(--accent-text); }
.sep { height: 1px; background: var(--border-subtle); margin: 10px 0; }

/* ---- the guild window in the theme (M6.18: UI/GuildSkin.lua dresses the game's guild window while the Accord tab is open) --------- */
.gw { position: absolute; left: 36px; top: 20px; width: 1070px; height: 680px; background: var(--bg); border: 1px solid var(--border); border-radius: 12px;
  box-shadow: inset 0 1px 0 var(--highlight), 0 24px 60px -20px rgba(0,0,0,.75); }
.gw-title { position: absolute; left: 0; right: 0; top: 0; height: 44px; display: flex; align-items: center; gap: 10px; padding: 0 14px; margin: 0 12px; border-bottom: 1px solid var(--border-subtle); padding-left: 2px; }
.gw-title img { width: 24px; height: 24px; border-radius: 50%; }
.gw-title b { color: var(--text-1); font: 600 16px/1 var(--body); }
.gw-title .sub { color: var(--text-3); font-size: 12px; }
.gw-title .x { margin-left: auto; width: 24px; height: 24px; display: grid; place-items: center; color: var(--text-2); }
.gw-tabs { position: absolute; right: -52px; top: 62px; display: flex; flex-direction: column; gap: 14px; }
.gw-tab { position: relative; width: 44px; height: 44px; border-radius: 12px; background: var(--surface-2); border: 1px solid var(--border); display: grid; place-items: center; }
.gw-tab.on { background: var(--secondary-container); border-color: transparent; }
.gw-tab .badge { position: absolute; top: -4px; right: -4px; min-width: 16px; height: 16px; padding: 0 4px; border-radius: 8px; background: var(--err); color: var(--on-error);
  font: 500 10px/16px var(--body); text-align: center; }
.gw-tab svg { width: 26px; height: 26px; color: var(--text-2); }
.gw-tab img { width: 30px; height: 30px; border-radius: 50%; }
.inset { position: absolute; left: 0; right: 0; top: 44px; bottom: 0; background: var(--bg); border-radius: 0 0 12px 12px; overflow: hidden; }
.pn { position: absolute; inset: 0; background: var(--bg); color: var(--text-1); }
.pfoot { position: absolute; left: 80px; right: 16px; bottom: 0; height: 32px; display: flex; align-items: center; font: 400 11px/1 var(--mono); color: var(--text-3); }
.rel { position: relative; height: 100%; }

/* ---- the standalone window (/accord, Pop out): title bar, tabs, body; 920 x 600 --------------------------------------------------------- */
.win { position: absolute; left: 140px; top: 50px; width: 920px; height: 600px; background: var(--bg); border: 1px solid var(--border); border-radius: 12px;
  box-shadow: inset 0 1px 0 var(--highlight), 0 24px 60px -20px rgba(0,0,0,.75); overflow: hidden; }
.tbar { position: absolute; left: 0; right: 0; top: 0; height: 52px; display: flex; align-items: center; gap: 12px; padding: 0 16px 0 14px; background: var(--surface-1); border-bottom: 1px solid var(--border-subtle); }
.tbar img { width: 30px; height: 30px; border-radius: 50%; box-shadow: 0 0 12px var(--glow-accent); }
.tbar .ttl { font: 700 15px/1 var(--display); letter-spacing: .14em; text-transform: uppercase; text-shadow: 0 0 12px var(--glow); }
.tbar .sub { font: 12px/1 var(--mono); color: var(--text-3); }
.tbar .grow { flex: 1; }
.xbtn { width: 32px; height: 32px; border-radius: 16px; display: grid; place-items: center; color: var(--text-2); }
.win .inner { position: absolute; left: 0; right: 0; top: 52px; bottom: 0; }
.grip { position: absolute; right: 6px; bottom: 6px; width: 14px; height: 14px; opacity: .8; }

/* ---- buttons, chips, fields: Material 3 (docs/specs/ui-style.md §9.6) ----------------------------------------------------------------- */
.btn { display: inline-flex; align-items: center; justify-content: center; gap: 8px; height: 40px; padding: 0 24px; border-radius: 999px; font: 500 13px/1 var(--body); white-space: nowrap;
  background: var(--secondary-container); border: 1px solid transparent; color: var(--on-secondary-container); }
.btn.filled { background: var(--accent); color: var(--on-accent); box-shadow: 0 0 18px var(--glow-accent); }
:root[data-theme="aurora"] .btn.filled { box-shadow: none; }
.btn.outlined { background: transparent; border-color: var(--outline); color: var(--text-2); }
.btn.text { background: transparent; color: var(--accent-text); padding: 0 12px; }
.btn.dense { height: 36px; padding: 0 20px; }
.btn.dense.text { padding: 0 12px; }
.btn.sm { height: 32px; padding: 0 14px; }
.btn.icon { width: 32px; height: 32px; padding: 0; }
/* a yes/no filter: a square box and a label, no fill and no outline (#390); the box is filled and ticked while on */
.flt { display: inline-flex; align-items: center; gap: 6px; height: 32px; padding: 0 12px 0 8px; font: 500 13px/1 var(--body); white-space: nowrap; color: var(--text-2); }
.flt i { flex: none; display: grid; place-items: center; width: 18px; height: 18px; border: 2px solid var(--text-3); color: var(--surface-1); }
.flt.sel { color: var(--control-active); }
.flt.sel i { background: var(--control-active); border-color: var(--control-active); }
.flt.lock { opacity: .38; }
/* one choice among several: a flat box; the chosen one in the colour of the active controls, with a tick (#436, #437) */
.chip { display: inline-flex; align-items: center; justify-content: center; gap: 8px; height: 32px; padding: 0 16px; font: 500 13px/1 var(--body); white-space: nowrap;
  background: transparent; border: 1px solid var(--outline); color: var(--text-2); }
.chip.sel { background: var(--control-active); border-color: transparent; color: var(--surface-1); padding-left: 8px; }
.chip.pic { padding-left: 8px; }
.chip.sel:not(.pic)::before, .seg span.on::before { content: ""; flex: none; width: 10px; height: 5px; margin: -2px 3px 0 4px; border-left: 2px solid currentColor; border-bottom: 2px solid currentColor; transform: rotate(-45deg); }
.seg { display: inline-flex; height: 32px; border-radius: 16px; border: 1px solid var(--outline); overflow: hidden; }
.seg span { display: flex; align-items: center; justify-content: center; gap: 8px; padding: 0 14px; font: 500 13px/1 var(--body); color: var(--text-1); white-space: nowrap; }
.seg span + span { border-left: 1px solid var(--outline); }
.seg span.on { background: var(--control-active); color: var(--surface-1); }
.dd { display: inline-flex; align-items: center; justify-content: space-between; gap: 10px; height: 32px; padding: 0 12px; background: var(--surface-2); border: 1px solid var(--outline);
  font: 400 13px/1 var(--body); color: var(--text-1); white-space: nowrap; }
.dd span { overflow: hidden; text-overflow: ellipsis; line-height: 1.2; }
.dd i { flex: none; width: 7px; height: 7px; border-right: 1.5px solid var(--text-2); border-bottom: 1.5px solid var(--text-2); transform: translateY(-2px) rotate(45deg); }
.edit { display: inline-flex; align-items: center; height: 36px; padding: 0 12px; background: var(--surface-2); border: 1px solid var(--outline); color: var(--text-1); font: 400 13px/1 var(--body); white-space: nowrap; overflow: hidden; }
.edit.tall { height: 40px; }
.edit.muted { color: var(--text-3); }
.edit.url { font: 400 12px/1 var(--mono); color: var(--text-1); }
.search { display: inline-flex; align-items: center; gap: 8px; height: 36px; padding: 0 10px; background: var(--surface-2); border: 1px solid var(--outline); color: var(--text-3); font: 400 13px/1 var(--body); white-space: nowrap; overflow: hidden; }
.search.typed { color: var(--text-1); }
.sw { display: inline-block; flex: none; width: 40px; height: 20px; border-radius: 10px; background: var(--raised); border: 2px solid var(--outline); position: relative; }
.sw::after { content: ""; position: absolute; top: 2px; left: 2px; width: 12px; height: 12px; border-radius: 50%; background: var(--text-2); }
.sw.on { background: var(--control-active); border-color: var(--control-active); }
.sw.on::after { top: 1px; left: 21px; width: 14px; height: 14px; background: var(--surface-1); }
.pill { display: inline-flex; align-items: center; gap: 6px; height: 16px; padding: 0 8px; border-radius: 8px; font: 500 10px/1 var(--body); white-space: nowrap;
  background: color-mix(in srgb, var(--text-2) 16%, transparent); color: var(--text-2); }
.pill.accent { background: color-mix(in srgb, var(--accent) 16%, transparent); color: var(--accent-text); }
.pill.ok { background: color-mix(in srgb, var(--ok) 16%, var(--surface-1)); color: var(--ok); }
.pill.warn { background: color-mix(in srgb, var(--warn) 16%, var(--surface-1)); color: var(--warn); }
.pill.err { background: var(--err); color: var(--on-error); padding: 0 4px; min-width: 16px; justify-content: center; }
.menu { position: absolute; background: var(--surface-3); border: 1px solid var(--outline); z-index: 20; }
.menu div { height: 32px; line-height: 32px; padding: 0 12px; font-size: 13px; position: relative; color: var(--text-1); white-space: nowrap; }
.menu div.on { background: color-mix(in srgb, var(--control-active) 24%, transparent); }
.menu div.on::after { content: ""; position: absolute; right: 14px; top: 11px; width: 10px; height: 5px; border-left: 2px solid var(--control-active); border-bottom: 2px solid var(--control-active); transform: rotate(-45deg); }
.menu div.head { color: var(--text-3); font: 500 11px/32px var(--body); text-transform: uppercase; }
.tip { position: absolute; background: rgba(10, 10, 16, .96); color: #fff; padding: 8px 10px; border-radius: 4px; box-shadow: 0 0 0 1px #5a5a66, 0 8px 22px rgba(0,0,0,.6); z-index: 30; font: 400 13px/1.35 'Segoe UI', Arial, sans-serif; }
.tip .gold { color: #ffd100; } .tip .green { color: #1eff00; } .tip .muted { color: #9d9d9d; }
.tip.own { background: var(--surface-3); color: var(--text-1); border: 1px solid var(--border); border-radius: 8px; padding: 12px; box-shadow: 0 8px 22px rgba(0,0,0,.6); font: 400 13px/1.4 var(--body); }
.tip.own .gold { color: var(--text-1); font-weight: 500; } .tip.own .green { color: var(--text-1); } .tip.own .muted { color: var(--text-2); }

/* ---- cards: filled, radius 12, no outline ----------------------------------------------------------------------------------------------- */
.card { background: var(--surface-1); border-radius: 12px; padding: 16px; box-shadow: inset 0 1px 0 var(--highlight); }
:root[data-theme="aurora"] .card { box-shadow: 0 0 0 1px var(--border-subtle); }
.card.sm { padding: 10px 14px; }
.dialog { position: absolute; background: var(--surface-3); border-radius: 28px; padding: 24px; box-shadow: 0 24px 60px -20px rgba(0,0,0,.8); }
.bar { height: 4px; border-radius: 2px; background: var(--surface-3); overflow: hidden; }
.bar i { display: block; height: 100%; background: var(--accent); }
.tools { display: flex; align-items: center; gap: 8px; height: 40px; flex-wrap: nowrap; white-space: nowrap; margin-bottom: 4px; }
.tools .grow { flex: 1; }

/* ---- class square and name ------------------------------------------------------------------------------------------------------------- */
.sq { display: inline-block; width: 10px; height: 10px; border-radius: 3px; background: var(--c, #888); margin-right: 9px; vertical-align: -1px; flex: none; box-shadow: 0 0 8px color-mix(in srgb, var(--c, #888) 60%, transparent); }
:root[data-theme="aurora"] .sq { box-shadow: 0 0 0 1px rgba(11,27,43,.25); }
.sq.lg { width: 22px; height: 22px; border-radius: 6px; margin-right: 0; }
:root[data-theme="aurora"] .cn { color: var(--text-1) !important; }
.cn { font-weight: 500; }
.tint { color: var(--c); }   /* a mark or a name in a colour of the game: a darker shade on the light theme (Theme.Readable) */
:root[data-theme="aurora"] .tint { color: var(--cl); }

/* ---- the DataTable ---------------------------------------------------------------------------------------------------------------------- */
.tbl { width: 100%; border-collapse: separate; border-spacing: 0; table-layout: fixed; }
.tbl th { height: 32px; padding: 0 10px; text-align: left; font: 500 11px/1 var(--body); letter-spacing: .08em; text-transform: uppercase; color: var(--text-3); background: var(--surface-2); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.tbl th:first-child { border-radius: 8px 0 0 8px; } .tbl th:last-child { border-radius: 0 8px 8px 0; }
.tbl th.sorted { color: var(--accent-text); }
.tbl th.sorted::after { content: ""; display: inline-block; margin-left: 6px; border: 3.5px solid transparent; border-top: 5px solid var(--accent-text); border-bottom: 0; vertical-align: 2px; }
.tbl th.sorted.asc::after { border-top: 0; border-bottom: 5px solid var(--accent-text); }
.tbl td { height: 32px; padding: 0 10px; font: 400 13px/1 var(--body); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; border-top: 1px solid var(--border-subtle); color: var(--text-1); }
.tbl tr:first-child td { border-top: 0; }
.tbl tr.sel td { background: var(--secondary-container); color: var(--on-secondary-container); }
.tbl tr.sel td span:not(.cn):not(.sq):not(.tint):not(.tint *) { color: var(--on-secondary-container); }
.tbl tr.sel td:first-child { border-radius: 4px 0 0 4px; } .tbl tr.sel td:last-child { border-radius: 0 4px 4px 0; }
.tbl tr.alt td { color: var(--text-2); }
.tbl tr.hover td { background: color-mix(in srgb, var(--text-1) 8%, transparent); }
.tbl td.num { text-align: right; }
.tbl.tight th, .tbl.tight td { padding: 0 4px; }   /* many columns in the smallest window */
.tbl.tall td { height: 36px; }   /* a list whose rows hold a button */
.sb { position: absolute; right: 0; top: 40px; bottom: 0; width: 6px; border-radius: 3px; background: var(--border-subtle); }
.sb::after { content: ""; position: absolute; left: 0; right: 0; top: var(--t, 6px); height: var(--h, 70px); border-radius: 3px; background: var(--text-3); }

/* ---- bank ------------------------------------------------------------------------------------------------------------------------------- */
.slot { position: relative; width: 34px; height: 34px; border-radius: 6px; background: var(--surface-2); border: 1px solid var(--border-subtle); }
.slot i { position: absolute; inset: 3px; border-radius: 4px; background: linear-gradient(135deg, var(--a, #6a5a3a), var(--b, #2a2216)); box-shadow: inset 0 0 0 1px rgba(255, 255, 255, .12); }
.slot i::after { content: ""; position: absolute; left: 24%; top: 22%; width: 52%; height: 52%; border-radius: var(--r, 20%); background: rgba(255, 255, 255, .22); }
.slot.q2 { border-color: #1eff00; } .slot.q3 { border-color: #0070dd; } .slot.q4 { border-color: #a335ee; }
.slot b { position: absolute; right: 3px; bottom: 1px; font: 600 11px/1 var(--body); color: #fff; text-shadow: 0 0 2px #000, 1px 1px 1px #000; }
.slot.empty { background: var(--surface-1); }
.ico { display: inline-block; position: relative; width: 20px; height: 20px; border-radius: 5px; background: linear-gradient(135deg, var(--a, #6a5a3a), var(--b, #2a2216)); box-shadow: inset 0 0 0 1px rgba(255, 255, 255, .15); vertical-align: -5px; margin-right: 8px; flex: none; }
.ico.q2 { box-shadow: inset 0 0 0 1px #1eff00; } .ico.q3 { box-shadow: inset 0 0 0 1px #0070dd; } .ico.q4 { box-shadow: inset 0 0 0 1px #a335ee; }
.coin { display: inline-block; width: 11px; height: 11px; border-radius: 50%; margin: 0 3px 0 6px; vertical-align: -1px; box-shadow: inset 0 0 0 1px rgba(0, 0, 0, .45); }
.coin.g { background: radial-gradient(circle at 35% 30%, #fff1a0, #f4c430 60%, #9a6f0d); }
.coin.s { background: radial-gradient(circle at 35% 30%, #fff, #c8ccd2 60%, #6c7078); }
.coin.c { background: radial-gradient(circle at 35% 30%, #ffd9b5, #c77f4a 60%, #744022); }

/* ---- annotated pages: callouts and legend ------------------------------------------------------------------------------------------------ */
.co { position: absolute; width: 22px; height: 22px; border-radius: 50%; background: #e0245e; color: #fff; font: 700 12px/22px 'Segoe UI', Arial, sans-serif; text-align: center; box-shadow: 0 0 0 2px #fff, 0 2px 6px rgba(0,0,0,.6); z-index: 50; }
.legend { position: absolute; right: 18px; bottom: 18px; width: 380px; padding: 10px 12px; background: rgba(0,0,0,.88); color: #eee; border-radius: 8px; z-index: 50; font: 12px/1.35 'Segoe UI', Arial, sans-serif; }
.legend div { display: flex; gap: 8px; margin: 3px 0; } .legend b { flex: none; width: 18px; height: 18px; border-radius: 50%; background: #e0245e; color: #fff; text-align: center; line-height: 18px; font-size: 11px; }
.clean .co, .clean .legend { display: none; }
"""


# ---- classes (the game's class colours; the square is an original drawing) ------------------------------------------------------------
CLASSES = {
    "WARRIOR": ("#c69b6d", "Wa"), "PALADIN": ("#f48cba", "Pa"), "HUNTER": ("#aad372", "Hu"), "ROGUE": ("#fff468", "Ro"),
    "PRIEST": ("#ffffff", "Pr"), "SHAMAN": ("#0070dd", "Sh"), "MAGE": ("#3fc7eb", "Ma"), "WARLOCK": ("#8788ee", "Wl"),
    "DRUID": ("#ff7c0a", "Dr"),
}
CLASS_NAME = {"WARRIOR": "Warrior", "PALADIN": "Paladin", "HUNTER": "Hunter", "ROGUE": "Rogue", "PRIEST": "Priest",
              "SHAMAN": "Shaman", "MAGE": "Mage", "WARLOCK": "Warlock", "DRUID": "Druid"}
CLASS_NAME_IT = {"WARRIOR": "Guerriero", "PALADIN": "Paladino", "HUNTER": "Cacciatore", "ROGUE": "Ladro", "PRIEST": "Sacerdote",
                 "SHAMAN": "Sciamano", "MAGE": "Mago", "WARLOCK": "Stregone", "DRUID": "Druido"}


def class_name(c):
    return (CLASS_NAME_IT if LANG[0] == "itIT" else CLASS_NAME)[c]


def color_of(c):
    return CLASSES[c][0]


def tint(color, minimum=4.5):
    """The style of a `.tint` element: the game's colour, and the shade of it that is readable on Aurora's selection (Theme.Readable: `minimum` 3 for a mark)."""
    def lum(rgb):
        return sum(k * (v / 12.92 if v <= .03928 else ((v + .055) / 1.055) ** 2.4) for k, v in zip((.2126, .7152, .0722), rgb))
    def rgb_of(h):
        return [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    rgb = rgb_of(color)
    if minimum > 3 and min(rgb) >= .9:
        return f"--c:{color};--cl:var(--text-1)"
    k, limit = 1.0, (lum(rgb_of(THEMES["aurora"]["secondary-container"])) + .05) / minimum - .05
    while k > 0 and lum([v * k for v in rgb]) > limit:
        k -= .02
    return f"--c:{color};--cl:#" + "".join(f"{round(max(v * k, 0) * 255):02x}" for v in rgb)


def badge(c, big=False):
    """The class square that goes before a name (the Roster's ClassMark)."""
    return f'<span class="sq{" lg" if big else ""}" style="--c:{color_of(c)}"></span>'


def name(n, c, cls=""):
    """A character name in its class colour (on the light theme only the square is coloured, as in the addon)."""
    return f'<span class="cn {cls}" style="color:{color_of(c)}">{esc(n)}</span>'


# ---- small pieces -----------------------------------------------------------------------------------------------------------------------
@functools.lru_cache(maxsize=None)
def _atlas():
    with open(os.path.join(make_icons.MEDIA, make_icons.ATLAS_NAME), "rb") as f:
        return f.read()


@functools.lru_cache(maxsize=None)
def symbol(glyph, filled=False, size=20):
    """An icon of the addon's own atlas (Media/symbols.tga) in the colour of the text around it. Standard library only:
    tools/check_docs.py builds the scenes without Pillow."""
    filled = filled and glyph in make_icons.FILLED   # an icon without a filled form stays as it is, as in the addon
    index = len(make_icons.GLYPHS) + make_icons.FILLED.index(glyph) if filled else make_icons.GLYPHS.index(glyph)
    col, row, cell = index % make_icons.PER_ROW, index // make_icons.PER_ROW, make_icons.CELL
    data = _atlas()
    # an uncompressed 32-bit TGA: an 18-byte header, then BGRA rows, from the bottom unless bit 5 of the descriptor is set
    width, height, top_down = struct.unpack_from("<H", data, 12)[0], struct.unpack_from("<H", data, 14)[0], data[17] & 0x20
    lines = b""
    for y in range(row * cell, (row + 1) * cell):
        at = 18 + data[0] + ((y if top_down else height - 1 - y) * width + col * cell) * 4
        px = bytearray(data[at:at + cell * 4])
        px[0::4], px[2::4] = px[2::4], px[0::4]
        lines += b"\0" + bytes(px)

    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))

    png = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", cell, cell, 8, 6, 0, 0, 0))
           + chunk(b"IDAT", zlib.compress(lines)) + chunk(b"IEND", b""))
    url = "data:image/png;base64," + base64.b64encode(png).decode("ascii")
    mask = f"url({url}) center/contain no-repeat"
    return f'<span style="flex:none;display:inline-block;width:{size}px;height:{size}px;background:currentColor;-webkit-mask:{mask};mask:{mask}"></span>'


def btn(text, kind="tonal", small=False, extra="", dense=False, icon=None):
    """A button: `kind` "filled" (one per view or dialog), "tonal", "outlined" or "text"; 40 high, 36 with `dense` (toolbars
    and lines of a form), 32 with `small` (inside a row of a list); `icon` is the icon of its action."""
    size = " sm" if small else " dense" if dense else ""
    mark = symbol(icon, size=16 if small else 18) if icon else ""
    return f'<span class="btn {kind}{size}" {extra}>{mark}{esc(text)}</span>'


def icon_btn(icon, kind="tonal"):
    """A round button with an icon alone: 28 in a row of a list, `kind` "" without a fill (32, in a toolbar)."""
    if not kind:
        return f'<span style="flex:none;display:inline-grid;place-items:center;width:32px;height:32px;color:var(--text-2)">{symbol(icon)}</span>'
    return (f'<span style="flex:none;display:inline-grid;place-items:center;width:28px;height:28px;border-radius:14px;vertical-align:middle;'
            f'background:var(--secondary-container);color:var(--on-secondary-container)">{symbol(icon, size=16)}</span>')


def heart(small=True):
    """The tonal icon button of a like."""
    return ('<span class="btn icon"><svg width="14" height="14" viewBox="0 0 24 24" fill="currentColor"><path d="M12 21s-8-5.2-8-11a4.6 4.6 0 0 1 8-3 4.6 4.6 0 0 1 8 3'
            'c0 5.8-8 11-8 11z"/></svg></span>')


def chip(text, kind="", small=False, extra="", icon=None):
    """One choice of a row of choices: `kind` "sel" is the chosen one (a tick, or its own `icon` filled). 32 high (`small` is kept for the callers)."""
    mark = symbol(icon, "sel" in kind, 18) if icon else ""
    return f'<span class="chip {kind}{" pic" if icon else ""}" {extra}>{mark}{esc(text)}</span>'


def chk(text, on=False, off=False, icon=None):
    """A yes/no filter: a square box, its icon and its name; `off` is a choice that cannot be changed."""
    tick = symbol("check", size=14) if on else ""
    return f'<span class="flt{" sel" if on else ""}{" lock" if off else ""}"><i>{tick}</i>{symbol(icon, on, 18) if icon else ""}{esc(text)}</span>'


def seg(options, on, extra=""):
    return f'<span class="seg" {extra}>' + "".join(f'<span class="{"on" if i == on else ""}">{esc(o)}</span>' for i, o in enumerate(options)) + "</span>"


def select(text, width=128, value=False):
    return f'<span class="dd{" val" if value else ""}" style="width:{width}px"><span>{esc(text)}</span><i></i></span>'


def switch(on=True):
    return f'<span class="sw{" on" if on else ""}"></span>'


def pill(text, tone=""):
    return f'<span class="pill {tone}">{esc(text)}</span>'


def search(text="", width=190):
    return f'<span class="search{" typed" if text else ""}" style="width:{width}px">{symbol("search", size=18)}{esc(text or T("SEARCH_PLACEHOLDER"))}</span>'


def edit(text, width=180, muted=False, extra=""):
    return f'<span class="edit{" muted" if muted else ""}" style="width:{width}px;{extra}">{esc(text)}</span>'


def menu(x, y, items, width=190):
    """items: [(text, on, head)]; absolutely positioned inside the nearest positioned parent."""
    rows = "".join(f'<div class="{"on" if on else ""} {"head" if head else ""}">{esc(t)}</div>' for t, on, head in items)
    return f'<div class="menu" style="left:{x}px;top:{y}px;width:{width}px">{rows}</div>'


def tip(x, y, inner, width=260, own=False):
    """The game's own tooltip (GameTooltip, for items and spells: Blizzard's dark frame, not themed); `own` is the addon's (every other one)."""
    return f'<div class="tip{" own" if own else ""}" style="left:{x}px;top:{y}px;width:{width}px">{inner}</div>'


def coins(copper):
    g, s, c = copper // 10000, copper // 100 % 100, copper % 100
    out = []
    if g:
        out.append(f'{g:,}<span class="coin g"></span>')
    if s:
        out.append(f'{s}<span class="coin s"></span>')
    if c or not out:
        out.append(f'{c}<span class="coin c"></span>')
    return " ".join(out)


def card(inner, style="", cls=""):
    return f'<div class="card {cls}" style="{style}">{inner}</div>'


def callout(n, x, y):
    return f'<div class="co" style="left:{x}px;top:{y}px">{n}</div>'


def legend(items, left=False):
    style = ' style="left:18px;right:auto;bottom:18px"' if left else ""
    rows = "".join(f"<div><b>{i}</b><span>{esc(t)}</span></div>" for i, t in enumerate(items, 1))
    return f'<div class="legend"{style}>{rows}</div>'


def scrollbar(top=6, height=80):
    return f'<div class="sb" style="--t:{top}px;--h:{height}px"></div>'


# ---- item pictures (original: a tinted rounded square with a lighter shape) ---------------------------------------------------------------
_PALETTES = [("#8a6a3a", "#2e2312"), ("#6a8a4a", "#1c2a12"), ("#4a6a9a", "#121c2e"), ("#9a4a4a", "#2e1212"), ("#7a5a9a", "#201230"),
             ("#9a8a3a", "#2e2a12"), ("#4a9a8a", "#12302a"), ("#8a8a8a", "#222222")]


def pic(seed, q=1):
    """A small item picture (a list row): a tinted square, original art."""
    a, b = _PALETTES[seed % len(_PALETTES)]
    return f'<span class="ico {"q" + str(q) if q > 1 else ""}" style="--a:{a};--b:{b}"></span>'


def slot(seed=None, count=0, q=1):
    if seed is None:
        return '<div class="slot empty"></div>'
    a, b = _PALETTES[seed % len(_PALETTES)]
    r = ["20%", "50%", "8%"][seed % 3]
    cls = f"q{q}" if q > 1 else ""
    num = f"<b>{count}</b>" if count > 1 else ""
    return f'<div class="slot {cls}" style="--a:{a};--b:{b};--r:{r}"><i></i>{num}</div>'


# ---- guild emblem and tab icons (original SVG) --------------------------------------------------------------------------------------------
def emblem(w=26, h=30, bg="#26324d", fg="#e3b43d"):
    return (f'<svg class="emb" viewBox="0 0 26 30" width="{w}" height="{h}"><path d="M2 2h22v15c0 6-6 10-11 12C8 27 2 23 2 17z" fill="{bg}" stroke="#c9a227" stroke-width="1.6"/>'
            f'<path d="M13 7v3m-3 0h6m-5 0v8a3 3 0 0 0 4 0v-8" fill="none" stroke="{fg}" stroke-width="1.6" stroke-linecap="round"/>'
            f'<circle cx="13" cy="20" r="1.8" fill="{fg}"/></svg>')


_TAB_SVG = {
    "chat": '<path d="M5 6h18v12H13l-5 5v-5H5z" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round"/>',
    "roster": '<path d="M5 8h18M5 14h18M5 20h12" stroke="currentColor" stroke-width="2" stroke-linecap="round"/>',
    "benefits": '<path d="M14 4l3 7 7 .6-5.3 4.7 1.7 7.2L14 19.8 7.6 23.5l1.7-7.2L4 11.6 11 11z" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linejoin="round"/>',
    "info": '<circle cx="14" cy="14" r="10" fill="none" stroke="currentColor" stroke-width="1.8"/><path d="M14 12v8M14 8v2" stroke="currentColor" stroke-width="2" stroke-linecap="round"/>',
}
ASSETS = "{ASSETS}"   # replaced by the folder of assets/ (an absolute file URL, or a relative path in the pages of html/)


def logo(size=30, cls=""):
    return f'<img class="{cls}" src="{ASSETS}/logo-source.webp" alt="" width="{size}" height="{size}" style="border-radius:50%">'


def gtab(kind, on=False, badge=None):
    b = f'<span class="badge">{badge}</span>' if badge else ""
    inner = logo(30) if kind == "accord" else f'<svg viewBox="0 0 28 28">{_TAB_SVG[kind]}</svg>'
    return f'<div class="gw-tab{" on" if on else ""}">{inner}{b}</div>'


# ---- the window and the panel -------------------------------------------------------------------------------------------------------------
GUILD = "Lantern Company"
SUB = "Guild"


def guild_window(inner, active="accord", badge=None, title=None, sub=None):
    """The game's guild window while the Accord tab is open, dressed in the theme (UI/GuildSkin.lua): a themed frame, the guild's
    name, the cross and the five side tabs as tiles; `inner` fills the content area. (`sub` is kept for the callers, unused.)"""
    t = "".join(gtab(k, k == active, badge if k == "accord" else None) for k in ("chat", "roster", "benefits", "info", "accord"))
    return (f'<div class="gw"><div class="gw-title">{logo(24)}<b>{esc(title or GUILD)}</b><span class="x">{_X}</span></div>'
            f'<div class="gw-tabs">{t}</div><div class="inset">{inner}</div></div>')


def dest_of(view):
    """The destination and the page of `view` ("bank", or "settings:info" for a page of a view with pages): the lists of tools/mockup_sidemenu.py."""
    import mockup_sidemenu as sm   # at the call: the module needs this one loaded first
    page = view.split(":")[-1]
    page = "list" if page == "groups" else page
    for dest, (_, groups) in sm.NAV.items():
        if ":" in view and view.split(":")[0] != dest:
            continue
        if any(pid == page for _, pages in groups for pid, _, _ in pages):
            return dest, page
    return "guild", page


def status_text(peers=7, ago=2):
    return T("STATUS_PEERS", peers) + " · " + T("STATUS_UPDATED", T("AGO_MINUTES", ago))


def panel(view, body, badge=None, search_text=None, popout=True, peers=7, ago=2, searchable=True, views=None, on=None):
    """The Accord panel inside the guild window (a narrow panel, so the pages are the menu at the side closed to icons: SPEC-04 §10, issue #755):
    the rail at the left, the row on top with the menu under it, the body, the sync state in the footer. A bank count (`badge`) is on the Economy icon."""
    import mockup_sidemenu as sm   # at the call: the module needs this one loaded first
    badges = {"economy": badge} if badge else None
    return f'<div class="pn">{sm.shell_inner(view, body, rail_badges=badges, search_text=search_text, searchable=searchable, popout=popout, foot=status_text(peers, ago), officer=bool(badge), views=views, on=on)}</div>'


def full(view, body, active_tab="accord", badge=None, **kw):
    """A whole scene: the guild window with the Accord tab selected and the panel inside."""
    tab_badge = kw.pop("tab_badge", badge)
    return guild_window(panel(view, body, badge=badge, **kw), badge=tab_badge, active=active_tab)


_X = '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round"><path d="M18 6 6 18M6 6l12 12"/></svg>'


# ---- tables -------------------------------------------------------------------------------------------------------------------------------
def table(cols, rows, sort=None, desc=False, sel=(), alt=(), hover=(), tight=False):
    """cols: [(label, width)]; rows: [[cell html, ...]]; sort: the index of the sorted column."""
    total = sum(w for _, w in cols)   # shares, not points: when the columns do not fit, each gives up the same part (DataTable)
    head = "".join(f'<th class="{"sorted" if i == sort else ""}{" asc" if (i == sort and not desc) else ""}" style="width:{w * 100 / total:.3f}%">{l if l.startswith("<svg") else esc(l)}</th>' for i, (l, w) in enumerate(cols))
    body = ""
    for r, cells in enumerate(rows):
        cls = ("sel " if r in sel else "") + ("alt " if r in alt else "") + ("hover " if r in hover else "")
        body += f'<tr class="{cls}">' + "".join(f"<td>{c}</td>" for c in cells) + "</tr>"
    return f'<table class="tbl{" tight" if tight else ""}"><thead><tr>{head}</tr></thead><tbody>{body}</tbody></table>'


def tools(*items, right=""):
    return f'<div class="tools">{"".join(items)}<span class="grow"></span>{right}</div>'
