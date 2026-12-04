# M23 — Nine interface languages

**Goal:** Accord's interface speaks **nine languages**: English (the default), Italian, French, German, Spanish, Portuguese, Russian, Korean and Chinese. Accord follows the game client's language and can be set to another one in Settings.

The owner asked for it on 2026-11-30 and answered the design questions the same day (below). It was planned as M22; on 2026-12-01 the owner put guild security in as [M21](M21-guild-security.md), so applications became [M22](M22-guild-applications.md) and the languages M23, which ships as `v0.23.0`. It was the last planned milestone, and its last step was to run the full release check, with the full tests and CI green, and then the owner tags `v1.0.0` (owner, 2026-11-30: "la v1 la facciamo alla fine dopo tutte le milestone"). On 2026-12-04 the owner added [M24](M24-realm-guild-catalogue.md), the realm guild catalogue, before `v1.0.0`: the full release check and `v1.0.0` now close M24.

**What exists today ([ADR 0015](../adr/0015-interface-and-documentation-languages.md)):**
- every visible string is an AceLocale key;
- `Locale/enUS.lua` is the base (about 3,500 keys) and `Locale/itIT.lua` its Italian twin;
- the client's `GetLocale()` picks the table, and any other locale falls back to English;
- `Tests/test_locales.lua` and `tools/check_addon.py` check the two tables against each other.

So a new language is one more file with no code change. The work is in four other places:
- the language setting;
- the fonts for Cyrillic, Korean and Chinese;
- the checks for nine tables;
- the translations themselves.

**Exit criterion:**
- In game, a client in each of the nine languages opens every view in its language, with no missing glyph and no text running out of its box.
- On an English client, *Settings → Language* switches Accord to French and back after a reload.

## Owner's decisions (2026-11-30)

1. **English is the default.** Any key missing in a language shows the English text, as today.
2. **After the applications** (M22, M21 before the renumbering of 2026-12-01). Until M23, new strings are written in English and Italian only, as today. From M23 on, every step writes its keys in all nine languages.
3. **Only the addon.** Both READMEs stay in English and Italian, and the wiki stays in English only ([ADR 0015](../adr/0015-interface-and-documentation-languages.md) rule 2, amended 2026-12-01). The wiki gets one page saying which languages the addon has and how to report a wrong translation.
4. **The game's language, plus a choice.** By default Accord uses the client's language. *Settings → Language* offers *Automatic (the game's)* and the nine languages. A language whose letters the client's fonts cannot draw is not offered: Russian, Korean and Chinese are the ones at risk [verify on Forever].
5. **One variant per language:**
   - **Chinese** is Simplified (`zhCN`), also used by a `zhTW` client;
   - **Spanish** is one table (`esES`), also used by `esMX`;
   - **Portuguese** is Brazilian (`ptBR`), also used by a `ptPT` client.

## M23.1 — Specification
- Branch: `step/m23-1-spec`
- Scope:
  - a new ADR that extends ADR 0015 from two languages to nine, with the owner's decisions above;
  - a new section of SPEC-01 (or a SPEC of its own, in Italian) covering:
    - **The table per client locale,** including the shared variants of decision 5.
    - **The language setting.** It is saved per account. A change takes effect after a reload, because AceLocale reads the table once; the setting says so.
    - **The fonts.**
      - Accord's Outfit and Orbitron faces have Latin letters only [verify for each face]. In Russian, Korean and Chinese, every face falls back to the game's own font (`STANDARD_TEXT_FONT`, `UNIT_NAME_FONT`).
      - How Accord tells whether the client can draw a script [verify on Forever: which font files an English client ships].
    - **What is never translated**, as today:
      - the `/accord debug` report;
      - what players type;
      - the names the game gives.
      Class, race and zone names come from the game's own tables (for example `LOCALIZED_CLASS_NAMES_MALE`), so they match the client.
    - **Longer texts.** German and Russian run about 30% longer than English. Accord's boxes must wrap or shorten with a tooltip, never overflow.
    - **How translations are made:**
      - a first translation of every key;
      - a glossary per language that uses the client's own terms (the names of the game's interface, as `Locale/itIT.lua` does);
      - a way for native speakers to report a wrong translation (an issue template).
  - new SPEC-10 questions for what is still open, each with a proposed answer.
- Done when:
  - [x] The ADR and the spec are linked from their indexes; `tools/check_docs.py` passes.
- Done (2026-12-02): [SPEC-27](../specs/SPEC-27-languages.md) and [ADR 0039](../adr/0039-nine-interface-languages-client-language-or-account-setting.md); the issue template [translation.yml](../../.github/ISSUE_TEMPLATE/translation.yml) is added here rather than in M23.7 (SPEC-10 Q243); new questions Q238–Q243 and risks R57–R58. Two findings change the later steps: AceLocale keeps only the client's table, so every locale file registers itself with Accord and one is chosen at `ADDON_LOADED` (SPEC-27 §3, no code may read `L` while the files load); and Accord's fonts have no Cyrillic, Hangul or Han letters, nor the German `„` (SPEC-27 §5).

## M23.2 — Language setting, fonts and checks for nine tables
- Branch: `step/m23-2-framework`
- Spec: the M23.1 spec
- Scope:
  - **The language setting** in *Settings → General*: *Automatic* and the nine languages, each written in its own language. It uses AceLocale's per-locale tables. A language whose script the client cannot draw is not listed.
  - **Mapping the client locales**, as in decision 5.
  - **Font fallback** per script in `UI/Theme.lua` and `UI/Assets.lua`.
  - **`Tests/test_locales.lua` for any number of tables:**
    - every table has exactly the English keys;
    - placeholders and codes match English;
    - the rule "identical to English" applies per language, with its own short list;
    - every view and the Settings page are drawn under each locale.
  - **`tools/check_addon.py`** makes the same key check for every table.
  - **`tools/locale_status.py`:** a report of the keys missing or unchanged per language. A language under 100% is not shipped as selectable.
  - **A width check** in the tests: a string longer than its box in a drawn view is reported for each language.
  - Empty `frFR`, `deDE`, `esES`, `ptBR`, `ruRU`, `koKR` and `zhCN` files listed in the TOC, falling back to English.
- Done when:
  - [x] On a mock English client, choosing Italian in Settings shows Italian after a reload. The tests fail on a key missing from any table.
- Done (2026-12-02): `Core/Locales.lua` (the register, the map, `Pick`, `Apply`, the script probe); *Language* at the top of the Appearance card in *Settings → General*; the game's fonts for Cyrillic, Hangul and Han (`Assets.scriptFonts`, `Theme.SetupFonts`); seven empty tables in the TOC; `Tests/test_locales.lua` for nine tables, every view drawn under 13 client locales with a width report; `tools/check_addon.py` and the new `tools/locale_status.py`; the GitHub label `translation`. The texts read while the files load are rewritten after the choice instead of moving them into functions (SPEC-10 Q244). Moved on: the check of texts sent between clients (LANG-80) to M23.3, the language names in their script's font (LANG-34) to M23.5 and M23.6. Not verified in the game: the game's fonts and the script probe on Forever (Q240).

## M23.3 — French and German
- Branch: `step/m23-3-fr-de`
- Scope:
  - `Locale/frFR.lua` and `Locale/deDE.lua`, complete, with their glossaries (then `python -X utf8 tools/locale_status.py --write` and the two codes in `WIDTH_STRICT` of `Tests/test_locales.lua`);
  - the check of the texts sent between clients (SPEC-27 LANG-80, moved from M23.2): a notice that one client raises on another carries a code and its values, never a translated text;
  - every view drawn under each locale, with the width check clean.
- Done when:
  - [x] `tools/locale_status.py` shows both at 100%; `Tests/test_locales.lua` passes.
- Done (2026-12-02): `Locale/frFR.lua` and `Locale/deDE.lua` with all 4,959 keys, made from the French and German words of the game client's interface (names only, never its sentences), with `docs/translations/frFR.md` and `deDE.md`; both are in `WIDTH_STRICT` and offered in *Settings → Language*. They are **machine-made first translations** for native speakers to correct through the translation issue template. The check of LANG-80 (`texts sent between clients` in `Tests/test_locales.lua`): no send call takes a text out of `L`, a notice is posted with a key and its values, and the calendar event that Raid-Helper's import creates now has one English description for everyone (it was the officer's language). The width check, clean under both: a text the client cuts with dots now says itself whole in a tooltip (the Select field, the rows of the side menu, the cells of a table: `tipsWhenCut`), and the empty-bank text and the quiz privacy line wrap. Not verified in the game: how the two languages look in the real client's fonts, and the widths (the test measures with an estimate).

## M23.4 — Spanish and Portuguese
- Branch: `step/m23-4-es-pt`
- Scope:
  - `Locale/esES.lua` (also for `esMX`) and `Locale/ptBR.lua` (also for `ptPT`), complete, with their glossaries;
  - the same checks as M23.3.
- Done when:
  - [x] Both are at 100% and the tests pass.

## M23.5 — Russian
- Branch: `step/m23-5-ru`
- Scope:
  - `Locale/ruRU.lua`, complete, with its glossary;
  - the language names in the *Language* menu drawn in their script's game font (SPEC-27 LANG-34, moved from M23.2; Korean and Chinese in M23.6);
  - the Cyrillic font fallback checked under a `ruRU` mock client;
  - the width check: Russian is the longest of the nine.
- Done when:
  - [x] Russian is at 100%; no view overflows under `ruRU`.
- Done (2026-12-02): `Locale/ruRU.lua` with all 4,959 keys (first translation, to be read by native speakers through the *Translation report* template) plus the `_FEW` form of 16 counted keys, and the glossary [docs/translations/ruRU.md](../translations/ruRU.md); `ruRU` is in `WIDTH_STRICT` and the width check is clean. **Plurals** (LANG-65): `Locales.PluralForm`, `Plural` and `PluralKey` (one 1/21/…, few 2–4/22–24/…, many the rest); the digest, the likes notice, the recruitment text, the demand line and the poll days use them; a count after a colon needs no form. **LANG-34**: the Language menu draws each name with the game font of its script (`Theme.SetScriptFont`, a `script` on the choice taken from `Locales.LANGS`: Korean and Chinese in M23.6 need no code). Shortened or wrapped to fit: the bank and quiz notes now wrap (a long text in any language), and five Russian texts are shorter. Not verified in the game: the game's Cyrillic fonts on an English Forever client (Q240).

## M23.6 — Korean and Chinese
- Branch: `step/m23-6-ko-zh`
- Scope:
  - `Locale/koKR.lua` and `Locale/zhCN.lua` (also for `zhTW`), complete, with their glossaries;
  - the game-font fallback for both scripts;
  - line breaking for text without spaces, such as Chinese, in Accord's wrapping helpers;
  - sorting: lists sort by the game's order (`strcmputf8i` or the locale's rule), not by bytes [verify on Forever].
- Done when:
  - [x] Both are at 100%; Chinese text wraps inside its boxes in the tests.
- Done (2026-12-02): `Locale/koKR.lua` and `Locale/zhCN.lua` with all 4,959 keys each (machine-made first translations, to be read by native speakers through the *Translation report* template) and the glossaries [docs/translations/koKR.md](../translations/koKR.md) and [docs/translations/zhCN.md](../translations/zhCN.md); both tables are in `WIDTH_STRICT` and the width check is clean under `koKR`, `zhCN` and `zhTW`. **Fonts**: under a Korean or Chinese client every face is the client's own font file, on another client a game font object; the language menu draws *한국어* and *简体中文* in their script's font through the rows of `Locales.LANGS` (LANG-34, no new code). **Line breaking** (LANG-62, LANG-63): under Chinese every text Accord creates calls `SetNonSpaceWrap(true)` (`Locales.NonSpaceWrap`, `Theme.NewText`); `Core/Normalize.lua` gains `Cut` (whole characters and codes) and `WrapLines` (Chinese between characters with the closing and opening marks kept in place, Korean and English at the spaces, the colour carried to the next line); the recruitment text cuts a Chinese description between characters instead of dropping it, and the applications table cuts a message at a whole character. **Sorting** (LANG-70): `Normalize.Collate` and `Less` use the game's `strcmputf8i` (in the API dump) and fall back to the lower-case bytes; the data tables and the lists sorted by name (roster, reputation, bank, recipes, crafters, quests, addons, wishlist, demand, orders, trials, security, composition) use them. Not verified in the game: the order `strcmputf8i` gives on each client, `SetNonSpaceWrap` on Forever and the real widths of the Korean and Chinese texts.

## M23.6b — Language button in the title bar
- Branch: `chore/m23-language-button`
- Scope: owner's request of 2026-12-02: a globe button (`language`) in the title bar next to the bug-report button, in both hosts, opening the language menu (SPEC-27 LANG-30b).
- Done when:
  - [x] The button, the menu (only the offered languages, each in its own script, a check on the current one), the saved setting and the reload line; `LANGBTN_*` in nine tables; tests in `Tests/test_feedback.lua`.
- Done (2026-12-02): `Feedback.LanguageButton` reuses `SettingsModel.LanguageChoices/SetLanguage/LanguageAfterReload`; `Widgets.Menu` rows take a `script`; icon `language` added to the atlas. Not verified in the game: the new atlas (needs a full client restart) and the menu fonts.

## M23.7 — In-game check, `v0.23.0` and `v1.0.0`
- Branch: `step/m23-7-release`
- Scope:
  - `docs/checklists/M23.md`. It is checked with a client in each language where possible, and otherwise on an English client through *Settings → Language*;
  - the wiki page *Languages* (English only): the nine languages, the setting, and how to report a wrong translation;
  - the issue template for translations (added in M23.1), linked from the wiki page;
  - both READMEs list the nine languages;
  - `CLAUDE.md`: from now on every step writes its keys in all nine tables;
  - the full release check of `docs/checklists/release.md`, run again over everything, and the full test suite and CI green, including the traffic limits of the simulator that were red at `v0.18.0` (the M18 checklist lists them): reduce the traffic, or the owner raises a limit.
- Done when:
  - [x] The checklist exists: [docs/checklists/M23.md](../checklists/M23.md), with the wiki page *Languages*, the nine languages in both READMEs and the rule in `CLAUDE.md` (2026-12-02).
  - [ ] The in-game checks pass and the owner tags `v0.23.0`.
  - [ ] The full release check passes, CI is green, and the owner tags `v1.0.0`.
  - *Moved (2026-12-04):* the owner added [M24](M24-realm-guild-catalogue.md), the realm guild catalogue, before `v1.0.0`; the full release check and `v1.0.0` now close M24.7.
