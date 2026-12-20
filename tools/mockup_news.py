"""The design previews of the news window (issue #753, docs/specs/SPEC-04-ui-guild-tab-shell.md §11): the window that opens by itself once after an
update, with the addon's logo faded behind the text and the news of each release on a page. Proposed, not built: nothing of it is in the addon
yet, and its texts are not in the locale tables (the English, German and Russian words of the pieces of news are drafts of this file; the
names of the pages, the title and the version line are read from the addon's tables). Registered after the scenes of the menu of pages.

The window is a `Widgets.Dialog` card (surface-3, radius 28, the scrim over the game); the logo is the addon's own (`assets/logo-source.webp`),
as a circle with a soft edge, at 10 % opacity. Every choice is an icon with a tooltip. Invented nothing but the words of the news.

    python -X utf8 tools/mockup_news.py --contrast     the measured contrast of the text over the logo, in the three themes (needs Pillow)
"""
import math
import os
import sys

from mockup_lib import *  # noqa: F401,F403
import mockup_lib as lib
from mockup_scenes import scene
from mockup_scenes2 import symbol, scard
from mockup_sidemenu import note, in_lang, light, icon_button, count_badge  # noqa: F401

PROPOSED = "proposed, not built"
CARD_W = 640
LOGO_ALPHA = 0.10        # the opacity of the logo behind the text (SPEC-04 §11.7)
LOGO_SIZE = 540          # its diameter in points; the card is 640 wide and about 470 tall
FEATHER = 0.78           # the logo is whole up to this part of its radius, then fades out to nothing at the edge

# One piece of news: the icon of what it talks about (docs/specs/ui-icons.md, nothing new), the page it opens (or None), and its words.
# title: at most 34 characters in English, text: at most 100 (SPEC-04 §11.2); the other languages are measured against 36 and 130.
ITEMS = {
    "0.31.0": [
        {"icon": "tune", "open": ("NAV_SETTINGS", "settings:settings"),
         "title": {"enUS": "Pages in a menu at the side", "deDE": "Seiten in einem Menü an der Seite", "ruRU": "Страницы в меню сбоку"},
         "text": {"enUS": "The pages of a section are now in a menu at the side. Prefer tabs? Settings > Appearance.",
                  "deDE": "Die Seiten eines Bereichs stehen jetzt in einem Menü an der Seite. Lieber Tabs? Einstellungen > Aussehen.",
                  "ruRU": "Страницы раздела теперь в меню сбоку. Нужны вкладки сверху? Настройки > Внешний вид."}},
        {"icon": "calendar_month", "open": ("NAV_GROUPS", "groups"),
         "title": {"enUS": "Groups is now Events", "deDE": "Aus Gruppen wird Events", "ruRU": "Группы теперь называются События"},
         "text": {"enUS": "Same place, new name and a calendar icon. Quests, Rallies and Availability are inside.",
                  "deDE": "Gleicher Ort, neuer Name und ein Kalendersymbol. Quests, Sammelrufe und Verfügbarkeit sind dabei.",
                  "ruRU": "То же место, новое название и значок календаря. Внутри: задания, сборы и доступность."}},
        {"icon": "schedule", "open": ("VIEW_AVAILABILITY", "groups:availability"),
         "title": {"enUS": "Availability has moved", "deDE": "Verfügbarkeit ist umgezogen", "ruRU": "Доступность переехала"},
         "text": {"enUS": "It is the last page of Events now. Raid keeps Season, Events and Raid.",
                  "deDE": "Sie ist jetzt die letzte Seite von Events. Raid behält Saison, Events und Raid.",
                  "ruRU": "Теперь это последняя страница раздела «События». В «Рейде» остались сезон, события и рейд."}},
        {"icon": "list_alt", "open": ("PAGE_RECIPES", "professions"),
         "title": {"enUS": "Lists in a narrow window", "deDE": "Listen in einem schmalen Fenster", "ruRU": "Списки в узком окне"},
         "text": {"enUS": "In a narrow window, lists become a field in the toolbar, and each page has its card.",
                  "deDE": "In einem schmalen Fenster werden Listen zu einem Feld in der Werkzeugleiste, und jede Seite hat ihre Karte.",
                  "ruRU": "В узком окне списки становятся полем в панели инструментов, а у каждой страницы есть своя карточка."}},
    ],
    # the real news of the release before (FirstRun.NEWS of v0.30.0); only the short titles are new
    "0.30.0": [
        {"icon": "fiber_manual_record", "open": ("VIEW_ROSTER", "guild:roster"),
         "title": {"enUS": "A dot in the Addon column"}, "text": {"enUS": "WHATSNEW_LINE_ADDONDOT"}},
        {"icon": "sports_esports", "open": ("VIEW_ROSTER", "guild:roster"),
         "title": {"enUS": "Controller or mouse"}, "text": {"enUS": "WHATSNEW_LINE_INPUT"}},
        {"icon": "info", "open": None,
         "title": {"enUS": "The new sync engine"}, "text": {"enUS": "WHATSNEW_LINE_ENGINE"}},
        {"icon": "groups", "open": None,
         "title": {"enUS": "One day, all together"}, "text": {"enUS": "WHATSNEW_LINE_NEXT"}},
    ],
}
OPEN_FORMAT = {"enUS": "Open %s", "deDE": "%s öffnen", "ruRU": "Открыть: %s"}
ARROW_TIPS = {"enUS": ("Back", "Next", "Done", "Close", "Show what is new"), "deDE": ("Zurück", "Weiter", "Fertig", "Schließen", "Neuerungen zeigen"),
              "ruRU": ("Назад", "Далее", "Готово", "Закрыть", "Показать, что нового")}


def words(item, field, lang):
    """The English word is a locale key for the real lines of v0.30.0, a text for the drafts."""
    text = item[field].get(lang) or item[field]["enUS"]
    return T(text, lang=lang) if text.startswith("WHATSNEW_") else text


def ibtn(glyph, size=40, tone="text-2", back="", filled=False, mirror=False, icon=22, extra=""):
    inner = symbol(glyph, filled, icon)
    if mirror:
        inner = f'<span style="display:inline-flex;transform:scaleX(-1)">{inner}</span>'
    return (f'<span style="flex:none;width:{size}px;height:{size}px;border-radius:{size // 2}px;display:grid;place-items:center;color:var(--{tone});{back}{extra}">{inner}</span>')


def tooltip(text, style):
    """An Accord tooltip (Widgets/Tooltip.lua): a raised pill under the control it names."""
    return (f'<div style="position:absolute;{style};z-index:9;background:var(--raised);border:1px solid var(--border-strong);border-radius:8px;padding:7px 11px;'
            f'box-shadow:0 12px 30px -8px rgba(0,0,0,.8);font:500 13px/1.2 var(--body);white-space:nowrap;color:var(--text-1)">{esc(text)}</div>')


def logo_layer(alpha=LOGO_ALPHA):
    """The addon's logo behind everything, a circle that fades out at its edge, clipped by the card."""
    edge = int(FEATHER * 100)
    mask = f"radial-gradient(circle closest-side, #000 {edge}%, transparent 100%)"
    return (f'<div style="position:absolute;inset:0;border-radius:28px;overflow:hidden;pointer-events:none"><div style="position:absolute;left:50%;top:50%;width:{LOGO_SIZE}px;height:{LOGO_SIZE}px;'
            f'margin:-{LOGO_SIZE // 2}px 0 0 -{LOGO_SIZE // 2}px;background:url({{ASSETS}}/logo-source.webp) center/cover;-webkit-mask-image:{mask};mask-image:{mask};opacity:{alpha}"></div></div>')


def row(item, lang, hover_open=False, last=False):
    title, text = words(item, "title", lang), words(item, "text", lang)
    opens = item["open"]
    go = ibtn("open_in_new", 32, "accent-text" if hover_open else "text-2", "background:color-mix(in srgb, var(--accent-text) 16%, transparent);" if hover_open else "", icon=18) if opens else '<span style="width:32px"></span>'
    line = "" if last else "border-bottom:1px solid var(--border-subtle);"
    badge = (f'<span style="flex:none;width:44px;height:44px;border-radius:22px;display:grid;place-items:center;background:var(--secondary-container);color:var(--accent-text)">'
             f'{symbol(item["icon"], True, 22)}</span>')
    return (f'<div style="display:flex;align-items:center;gap:16px;min-height:68px;padding:9px 0;{line}">{badge}<div style="flex:1;min-width:0">'
            f'<div style="font:600 16px/1.25 var(--body);color:var(--text-1)">{esc(title)}</div>'
            f'<div style="font:400 13.5px/1.4 var(--body);color:var(--text-2);margin-top:2px">{esc(text)}</div></div>{go}</div>')


def dots(count, on):
    out = ""
    for i in range(count):
        out += f'<span style="display:inline-flex;color:var(--{"accent-text" if i == on else "text-3"})">{symbol("fiber_manual_record", True, 12 if i == on else 10)}</span>'
    return f'<span style="display:flex;align-items:center;gap:4px">{out}</span>'


def news_card(versions, page=0, lang="enUS", zoom=1.0, open_tip=None, arrow_tip=None, hover_row=None, alpha=LOGO_ALPHA, title_key="ABOUT_WHATSNEW"):
    """The window: `versions` are the releases that are due, newest first, one page each; `page` the one on the screen (from 0)."""
    version = versions[page]
    back, nxt, done, close, _ = ARROW_TIPS.get(lang, ARROW_TIPS["enUS"])
    items = ITEMS[version]
    rows = "".join(row(item, lang, hover_row == i, i == len(items) - 1) for i, item in enumerate(items))
    pages = len(versions)
    first, last = page == 0, page == pages - 1
    arrows = ""
    if pages > 1:
        arrows += ibtn("chevron_right", 40, "text-3" if first else "text-1", mirror=True, back="background:var(--secondary-container);" if not first else "")
        if not last:
            arrows += ibtn("chevron_right", 40, "text-1", back="background:var(--secondary-container);")
    if last:
        arrows += ibtn("check", 44, "on-accent", "background:var(--accent);box-shadow:0 0 18px var(--glow-accent);", filled=False, icon=24)
    foot = f'<div style="display:flex;align-items:center;margin-top:20px;min-height:44px">{dots(pages, page) if pages > 1 else ""}<span style="flex:1"></span><span style="display:flex;align-items:center;gap:8px">{arrows}</span></div>'
    head = (f'<div style="display:flex;align-items:flex-start"><div style="flex:1"><div style="font:600 12px/1 var(--body);letter-spacing:.1em;text-transform:uppercase;color:var(--accent-text)">'
            f'{esc(T("ADDON_TITLE", lang=lang))} · {esc(version)}</div>'
            f'<div style="font:600 26px/1.1 var(--body);color:var(--text-1);margin-top:10px">{esc(T(title_key, lang=lang))}</div></div>'
            f'{ibtn("close", 36, "text-2", icon=20)}</div>')
    tips = ""
    if open_tip is not None:
        i, text = open_tip
        tips += tooltip(text, f"right:68px;top:{104 + 76 * i - 12}px;transform:translateX(0)")
    if arrow_tip:
        text, place = arrow_tip
        tips += tooltip(text, f"right:{place}px;bottom:76px")
    card = (f'<div style="position:relative;width:{CARD_W}px;background:var(--surface-3);border-radius:28px;padding:24px 24px 24px;box-shadow:0 30px 80px -10px rgba(0,0,0,.85), inset 0 1px 0 var(--highlight)">'
            f'{logo_layer(alpha)}<div style="position:relative">{head}<div style="margin-top:14px">{rows}</div>{foot}</div>{tips}</div>')
    return card


def game():
    """The game behind the scrim: a few dim shapes (a minimap, a chat frame, the bars). Original CSS shapes, no Blizzard art."""
    return ('<div style="position:absolute;right:28px;top:26px;width:150px;height:150px;border-radius:50%;background:rgba(10,18,16,.6);box-shadow:0 0 0 4px rgba(40,56,52,.5)"></div>'
            '<div style="position:absolute;left:24px;top:30px;width:230px;height:62px;border-radius:10px;background:rgba(20,26,38,.6);box-shadow:0 0 0 2px rgba(50,60,80,.5)"></div>'
            '<div style="position:absolute;left:24px;bottom:30px;width:360px;height:170px;border-radius:6px;background:rgba(10,12,18,.5);box-shadow:0 0 0 1px rgba(60,66,84,.5)"></div>'
            '<div style="position:absolute;left:50%;bottom:26px;margin-left:-250px;display:flex;gap:6px">'
            + "".join('<span style="width:38px;height:38px;border-radius:6px;background:rgba(26,31,43,.6);box-shadow:0 0 0 1px rgba(70,78,98,.5)"></span>' for _ in range(12)) + '</div>')


def over_game(card, zoom=1.0):
    """The card in the middle of the screen, with the game's veil (Widgets.Dialog: `scrim`)."""
    scrim = '<div style="position:absolute;inset:0;background:var(--scrim)"></div>'
    place = f'<div style="position:absolute;left:0;right:0;top:0;bottom:0;display:grid;place-items:center"><div style="zoom:{zoom}">{card}</div></div>'
    return game() + scrim + place


def pair(lang):
    return OPEN_FORMAT[lang]


@scene("news-window", f"The news window after an update, over the game: the logo faded behind the text, the news of 0.31.0 on its page, dots and an arrow for the release before ({PROPOSED})")
def s_window():
    return light(over_game(news_card(["0.31.0", "0.30.0"], 0, open_tip=(1, pair("enUS") % T("NAV_GROUPS")), hover_row=1)))


@scene("news-window-page-2", f"The second page: the news of the release before, 0.30.0, that this player skipped ({PROPOSED})")
def s_page2():
    return light(over_game(news_card(["0.31.0", "0.30.0"], 1, arrow_tip=("Back", 62))))


@scene("news-window-single", f"A player who updates one release at a time: one page, no dots, no arrows, one icon to finish ({PROPOSED})")
def s_single():
    return light(over_game(news_card(["0.31.0"], 0, arrow_tip=("Done", 14))))


@scene("news-window-aurora", f"The news window in the light theme Aurora: the logo at the same 10 %, the text keeps its contrast ({PROPOSED})", theme="aurora")
def s_aurora():
    return light(over_game(news_card(["0.31.0", "0.30.0"], 0)))


@scene("news-window-accord", f"The news window in the theme Accord ({PROPOSED})", theme="accord")
def s_accord():
    return light(over_game(news_card(["0.31.0", "0.30.0"], 0)))


@scene("news-window-german", f"The longest texts: the same page in German; every line fits in at most two lines ({PROPOSED})")
def s_german():
    return light(over_game(news_card(["0.31.0", "0.30.0"], 0, lang="deDE", open_tip=(1, pair("deDE") % T("NAV_GROUPS", lang="deDE")), hover_row=1)))


@scene("news-window-smallest", f"The smallest interface size, 80 %: Russian, the longest words in Cyrillic ({PROPOSED})")
def s_smallest():
    plate = ('<div style="position:absolute;left:16px;top:16px;width:520px;padding:12px 16px;border-radius:12px;background:var(--surface-1);font:400 13px/1.45 var(--body);color:var(--text-2)">'
             '<b style="display:block;font:600 14px/1.3 var(--body);color:var(--text-1);margin-bottom:4px">The smallest size</b>'
             'Interface size 80 % (Settings, Appearance): the card is 640 points wide and 0.8 of that on the screen. No text is drawn under 9 points.</div>')
    return light(over_game(news_card(["0.31.0", "0.30.0"], 0, lang="ruRU"), zoom=0.8) + plate)


def about_news(lang="enUS", tip=False):
    """The second card of the Info page: the titles of the running release, each with its icon, and one icon that opens the window."""
    items = ITEMS["0.31.0"]
    rows = "".join(f'<div style="display:flex;align-items:center;gap:12px;height:34px;color:var(--text-2)"><span style="color:var(--accent-text);display:inline-flex">{symbol(i["icon"], True, 20)}</span>'
                   f'<span style="flex:1;font:500 13px/1 var(--body)">{esc(words(i, "title", lang))}</span></div>' for i in items)
    button = ibtn("campaign", 32, "accent-text", "background:color-mix(in srgb, var(--accent-text) 16%, transparent);" if tip else "", icon=20)
    tipbox = tooltip(ARROW_TIPS[lang][4], "right:0;top:44px") if tip else ""
    head = (f'<div style="display:flex;align-items:center"><h2 style="flex:1;font-size:15px">{esc(T("ABOUT_WHATSNEW", lang=lang))}</h2>'
            f'<span class="small muted" style="margin-right:10px">{esc(T("ABOUT_VERSION", "0.31.0", lang=lang))}</span>{button}</div>')
    return scard(f'<div style="position:relative">{head}<div style="margin-top:10px">{rows}</div>{tipbox}</div>')


@scene("news-about", f"Settings, Info: the news of the running release as a short list of titles, and one icon that opens the window again ({PROPOSED})")
def s_about():
    cards = [c.replace("Version 0.12.0", "Version 0.31.0") for c in lib_about_cards()]
    page = (f'<div class="rel"><div style="position:absolute;left:0;top:0;bottom:0;overflow:hidden;width:520px">{cards[0]}{about_news(tip=True)}{cards[1]}</div></div>')
    return lib.full("settings:info", page, peers=9, searchable=False)


def lib_about_cards():
    from mockup_scenes2 import about_cards
    return about_cards("nebula")


# =====================================================================================================================
# The contrast of the text over the logo (SPEC-04 §11.7)
# =====================================================================================================================
def _lum(rgb):
    def f(v):
        v /= 255
        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
    return 0.2126 * f(rgb[0]) + 0.7152 * f(rgb[1]) + 0.0722 * f(rgb[2])


def _ratio(a, b):
    la, lb = sorted((_lum(a), _lum(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)


def _hex(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def contrast(alpha=LOGO_ALPHA, size=256):
    """For each theme and each colour of text: the worst ratio, over every pixel of the logo that the circle shows, between the text and the
    surface-3 of the card under the logo drawn at `alpha` (a plain blend of the colour values, as the game does). Returns
    { theme: { token: (plain, worst) } } and the least and greatest luminance of the pixels under the circle."""
    from PIL import Image
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    img = Image.open(os.path.join(root, "assets", "logo-source.webp")).convert("RGB").resize((size, size), Image.LANCZOS)
    pixels = list(img.get_flattened_data() if hasattr(img, "get_flattened_data") else img.getdata())
    cover = []
    for i in range(size * size):
        r = math.hypot(i % size - (size - 1) / 2, i // size - (size - 1) / 2) / (size / 2)
        t = 1.0 if r <= FEATHER else 0.0 if r >= 1 else (1 - r) / (1 - FEATHER)
        cover.append(t * t * (3 - 2 * t))
    shown = [(p, c) for p, c in zip(pixels, cover) if c > 0]
    whole = [(p, c) for p, c in zip(pixels, cover) if c >= 1]
    dark, bright = min(whole, key=lambda pc: _lum(pc[0]))[0], max(whole, key=lambda pc: _lum(pc[0]))[0]
    out = {}
    for theme in lib.THEME_ORDER:
        tokens = lib.THEMES[theme]
        surface = _hex(tokens["surface-3"])
        table = {}
        for token in ("text-1", "text-2", "text-3", "accent-text"):
            ink = _hex(tokens[token])
            worst = min(_ratio(ink, tuple(round(alpha * c * p[k] + (1 - alpha * c) * surface[k]) for k in range(3))) for p, c in shown)
            table[token] = (_ratio(ink, surface), worst)
        out[theme] = table
    return out, (min(_lum(p) for p, _ in shown), max(_lum(p) for p, _ in shown)), (dark, bright)


if __name__ == "__main__":
    if "--contrast" in sys.argv:
        for a in (0.08, 0.10, 0.12):
            table, (lo, hi), (dark, bright) = contrast(a)
            print(f"opacity {a:.2f}  (logo luminance {lo:.3f} to {hi:.3f}; darkest pixel {dark}, brightest {bright})")
            for theme, tokens in table.items():
                print("  " + f"{theme:7}" + "  ".join(f"{token} {plain:.2f} -> {worst:.2f}" for token, (plain, worst) in tokens.items()))
