# M34 — 25 interface languages

> **Owner's decision of 2026-12-09 on issue [#665](https://github.com/Finland6738/azeroth-accord/issues/665): option (a).** All 25 locale tables are kept complete, and every UI change writes its keys in all 25, the same rule as today's nine, extended. **Scheduling:** the very last piece of work, after every other milestone and issue. **No release of its own**: the milestone ends in `v1.0.0`, which is tagged after it ([M31.6](M31-engine-changeover.md), the release check).

**Goal:** the interface and every message of Accord in **25 languages**, selectable in *Settings → Language* and in the globe button of the title bar: the nine of [M23](M23-languages.md) and 16 new ones, 15 of which have no game client and are chosen only in the setting. `zhTW` gets a table of its own instead of the fallback to `zhCN`.

Specification: [SPEC-27](../specs/SPEC-27-languages.md) (§2, §5.4, §7, §10.5 and §13 are M34's). Decision: [ADR 0054](../adr/0054-twenty-five-interface-languages-all-tables-complete.md), which amends [ADR 0039](../adr/0039-nine-interface-languages-client-language-or-account-setting.md). Open choices: [SPEC-10 Q361 to Q367](../specs/SPEC-10-risks-open-questions.md), each with the answer that applies meanwhile.

**Exit criterion:** every one of the 25 tables is complete (6,111 keys today, one per English key, the `_ONE` and `_FEW` plural forms included) and passes the checks of [SPEC-27 §11](../specs/SPEC-27-languages.md#11-checks-and-tests-m232); the layout pass found no text out of its box under any language **in the offline width check**. **What the offline tests cannot tell** and the owner checks in the game after `v1.0.0`: that every script draws (no empty boxes, [#605](https://github.com/Finland6738/azeroth-accord/issues/605)), how a missing letter looks, the line heights, the memory at login, and that a native speaker finds the text natural. Nothing here is tried in the game.

## How the work is cut

| | |
|---|---|
| **M34.1** | the plan and the framework (this file, SPEC-27, ADR 0054, the code and tests): **no table is translated in it** |
| **M34.2 to M34.17** | one step, one session, one pull request **for each new language**, in the order below |
| **M34.18** | the layout pass over the 25 languages, the wiki, the checklist, the rule of 25 tables |

- **One language, one session, one at a time, in the same folder** (the owner's rule for every milestone). A language step touches its own files only (`Locale/<code>.lua`, the TOC line, `docs/translations/<code>.md`, its block of `Tests/fixtures/locale_same.lua`, `CHANGELOG.md`): two steps never touch the same file except the TOC and the changelog, so they merge without conflict if the order is kept.
- **Every file is about 6,100 keys** (`enUS.lua` is 344 KB; a table is 250 to 450 KB). A session cannot write one in a single message: it writes the file in **chunks of about 500 keys in the order of `enUS.lua`**, with `complete = false` in the `Register` line, runs `python -X utf8 tools/locale_status.py --keys` to see what is left, and flips the flag with `--write` only when the count is 100%. The table is not offered until then (LANG-03), so a half-written file can be on `main` without showing.
- **The gate is the same for every language:** `python -X utf8 tools/locale_status.py` says *complete*, `python -I -X utf8 tools/check_addon.py` is clean, and `python -X utf8 Tests/run_tests.py test_locales` and `… test_fonts` are green (read the `FAIL` lines first; never chain a test with `ship_step.py`). `Tests/test_locales.lua` already takes a new file by itself: it draws the Settings page and every view with the language chosen.
- **The 25-table rule takes effect when M34 ends** (M34.18, written in `CLAUDE.md` as the target now): from then every UI change writes its keys in all 25 tables. Until then new keys are written in the nine, and a table of M34 that already exists gets them too, so that it never falls behind (a table missing a key is not complete and drops out of the menu until it is brought up to date).
- Models and effort are the suggestion for the session that starts the step; the owner may change them.

## The 16 new languages

| Step | Language | Code | Branch | Script | Plural rule | Model, effort | Also in this step |
|---|---|---|---|---|---|---|---|
| M34.2 | Traditional Chinese | `zhTW` | `step/m34-2-zhtw` | `hant` | one form | Sonnet, high | the Traditional font file (below); the client locale `zhTW` starts to use it |
| M34.3 | Ukrainian | `ukUA` | `step/m34-3-uk` | `cyrillic` | East Slavic, 3 forms | Sonnet, high | `_FEW` keys |
| M34.4 | Greek | `elGR` | `step/m34-4-el` | `greek` | 2 forms | Sonnet, high | |
| M34.5 | Vietnamese | `viVN` | `step/m34-5-vi` | `vietnamese` | one form | Sonnet, high | |
| M34.6 | Indonesian | `idID` | `step/m34-6-id` | `latin` | one form | Sonnet, medium | |
| M34.7 | Japanese | `jaJP` | `step/m34-7-ja` | `japanese` | one form | Sonnet, high | the Japanese font file (below) |
| M34.8 | Polish | `plPL` | `step/m34-8-pl` | `latinext` | Polish, 3 forms | Sonnet, medium | `_FEW` keys |
| M34.9 | Czech | `csCZ` | `step/m34-9-cs` | `latinext` | Czech, 3 forms | Sonnet, medium | `_FEW` keys |
| M34.10 | Romanian | `roRO` | `step/m34-10-ro` | `latinext` | Romanian, 3 forms | Sonnet, medium | `_FEW` keys |
| M34.11 | Hungarian | `huHU` | `step/m34-11-hu` | `latinext` | 2 forms | Sonnet, medium | |
| M34.12 | Turkish | `trTR` | `step/m34-12-tr` | `latinext` | 2 forms | Sonnet, medium | |
| M34.13 | Dutch | `nlNL` | `step/m34-13-nl` | `latin` | 2 forms | Sonnet, medium | |
| M34.14 | Swedish | `svSE` | `step/m34-14-sv` | `latin` | 2 forms | Sonnet, medium | |
| M34.15 | Danish | `daDK` | `step/m34-15-da` | `latin` | 2 forms | Sonnet, medium | |
| M34.16 | Norwegian Bokmål | `nbNO` | `step/m34-16-nb` | `latin` | 2 forms | Sonnet, medium | |
| M34.17 | Finnish | `fiFI` | `step/m34-17-fi` | `latin` | 2 forms | Sonnet, medium | |

The order is the issue's: the one that replaces a fallback first, then the scripts at most risk of a missing letter while the framework is fresh, then the rest. **Sonnet high** for `ja`, `zhTW`, `el`, `uk` and `vi` (a script that needs care with the game's terms, particles and stacked diacritics); **Sonnet medium** for the Latin-script languages. A language step may run on a cheaper model if the previous one of its kind went clean.

**The two font files** ([SPEC-27 §5.4](../specs/SPEC-27-languages.md#54-the-fonts-for-the-16-new-languages), [Q362](../specs/SPEC-10-risks-open-questions.md)): the bundled files draw everything but Japanese and Traditional Chinese (checked letter by letter in M34.1, `Tests/test_fonts.lua`). The step of each of those two languages adds its file with `tools/make_script_fonts.py`: a subset of Noto Sans JP (kana, the 2,136 jōyō kanji, JIS levels 1 and 2, punctuation, Latin and Cyrillic) as `NotoSansJP-Regular.ttf`, and of Noto Sans TC (the 4,808 and 6,329 common characters of Big5, punctuation, Latin and Cyrillic) as `NotoSansTC-Regular.ttf`, from the same pinned `google/fonts` commit and checksum as the three files of [#605](https://github.com/Finland6738/azeroth-accord/issues/605), with their `OFL.txt`; the two keys `notoJapanese` and `notoHant` already named in `UI/Assets.lua` get their `Assets.fonts` row; `Tests/test_fonts.lua` then checks the table of the language against the file. The files weigh about 2 MB each. **Fetching the pinned sources is the one download of the milestone**, the same one the tool already does for the other three.

## The brief for a language step

Copy this block into the prompt of the session and fill the row of the table above. It is the whole brief: the session reads [CLAUDE.md](../../CLAUDE.md), [SPEC-27](../specs/SPEC-27-languages.md) and the glossary of a finished language of the same family (the Russian one for `uk`, the German one for `nl`, `sv`, `da`, `nb`, `fi`, the Chinese one for `zhTW`, the Spanish one for the Romance `ro`) and nothing else.

```text
Language step M34.<k>: <language> (<code>), branch step/m34-<k>-<name> from an up-to-date origin/main.

Write AzerothAccord/Locale/<code>.lua: every key of enUS.lua (6,111 today, plus the _ONE keys that exist and, for
the languages with three plural forms, a _FEW key for each _FEW key ruRU has), in this file layout:
    local ADDON_NAME, ns = ...
    ns.Locales.Register("<code>", { complete = false }, function(L)
        L["KEY"] = "..."
    end)
Write it in chunks of about 500 keys in the order of enUS.lua. Add Locale\<code>.lua to the TOC after the previous
language (order of Locales.LANGS) and a ## Notes-<code> line. When tools/locale_status.py says 100%, run it with --write.

1. GLOSSARY. First write docs/translations/<code>.md (English, a table: English term | translation | why), then the
   table. Terms: the game's things (Guild Bank, Raid, Officer, Loot, Tank, Healer, Reputation, ranks, professions, the
   zones' kinds) and Accord's own (Accord, Season roster, Action center, Handbook, Event, Warning, Blacklist).
   - Game terms: <zhTW: the official zhTW client's terms. Every other language: there is no official WoW client. Use
     the word that players of that language say; keep the English loanword when that is what they say (Raid, Loot,
     Tank, Healer, Buff, Cooldown are often kept). One line of reason per term.> Terms only, never sentences (LANG-05).
   - Register: <informal address like the game's own style, except ja: polite です/ます; vi: "bạn"; tr: "sen" unless the
     glossary says otherwise>. One register for the whole table.
   - Quotation marks: <from SPEC-27 LANG-93>. Punctuation, capitalisation of titles, the plural rule (SPEC-27 LANG-65).
2. PLACEHOLDERS. %s %d %.1f and %% stay exactly as in English, in the same order and number (Accord uses no numbered
   placeholders: rewrite the sentence if the order must change). Colour codes |cffRRGGBB ... |r, textures |T...|t, links
   |H...|h...|h, and line breaks \n stay as they are. No empty string, no trailing space. No ≈ ≤ ≥ (use ~ <= >=).
3. NEVER TRANSLATE: Azeroth Accord, Accord, the theme names (Nebula, Aurora), build codes (ACB1), the slash commands
   (/accord, /acc and the words after them) inside help texts, the names of sets and fields, keybinding keys, URLs, the
   /accord debug report (English). Texts players write and the names the game gives are not in the table at all.
4. LENGTH. Buttons, chips, tabs, column titles and the rows of the side menu: no longer than English x <factor> (the
   width check names the keys that overflow; shorten with a shorter word, never with a cut). Sentences may be longer;
   they wrap. <factor>: <1.3 Latin; 1.0 CJK; 1.4 el, fi, hu>.
5. SAME AS ENGLISH. A string identical to English is allowed only for a name or loanword and must be listed in the
   block of Tests/fixtures/locale_same.lua for this language, with the key: keep the list short and justified.
6. SENTENCE_SEP, SENTENCE_STOP, DATE_FORMAT, the AGO_* and AVAIL_DAY_* keys and the plural keys follow the language's
   own rules (SPEC-27 LANG-67, LANG-72, LANG-65), not English's.
7. LANG-90: this is a first translation. Say so in the pull request, add the language to the list on the wiki page
   Languages only in M34.18, and do not claim it was reviewed.
8. GATE (one at a time, read the FAIL lines): python -X utf8 tools/locale_status.py ; python -I -X utf8
   tools/check_addon.py ; python -I -X utf8 tools/check_docs.py ; python -X utf8 Tests/run_tests.py test_locales ;
   ... test_fonts. Add the language to WIDTH_STRICT in Tests/test_locales.lua only when its views are clean.
   Ship with tools/ship_step.py --skip-tests as CLAUDE.md says; tick the step in docs/roadmap/M34-25-languages.md.
```

## Owner's decisions

1. **2026-12-09: option (a).** Every one of the 25 tables complete; every UI change writes its keys in all 25; scheduled last. (b) and (c) of the issue, a fall back per key to English with a coverage percentage, were not chosen: the per-key fallback stays in the code as the safety net (LANG-02) but no published table relies on it (LANG-03).
2. **2026-12-22 (this plan; recommended answers, for the owner to confirm when they see the pull request of M34.1):** the answers of [Q361 to Q367](../specs/SPEC-10-risks-open-questions.md) apply until the owner says otherwise.

## M34.1 — Plan and framework
- Branch: `step/m34-1-framework`. Size: medium. Suggested: Sonnet, high.
- Scope: this file and the row in `ROADMAP.md`; [SPEC-27](../specs/SPEC-27-languages.md) extended to 25 languages (client map and `zhTW`, the 15 without a client, native names, plural rules, fonts per script, longer strings, the glossary per language, LANG-90); [ADR 0054](../adr/0054-twenty-five-interface-languages-all-tables-complete.md); Q361 to Q367; the framework: the 16 codes in `Locales.LANGS` with their native names and scripts, `CLIENT_MAP` with `zhTW` and `CLIENT_FALLBACK`, plural rules for `ukUA`, `plPL`, `csCZ`, `roRO` next to `ruRU`, the font plan per script (`Assets.scriptFonts`, font groups, `Locales.SAMPLES`), `tools/locale_codes.py` for `locale_status.py` and `check_addon.py`, tests for the list, the map, the menu, the plurals and the fonts; `CLAUDE.md` says the 25-table rule is the target.
- Done when: [x] `test_locales` and `test_fonts` are green; [x] `check_addon.py` and `check_docs.py` are clean. Nothing is translated: no menu changes for the player yet (no new table is complete, so none is offered), except that a `zhTW` client is told apart from a `zhCN` one in the code (it still reads Simplified Chinese).
- From the game: nothing.

## M34.2 to M34.17 — The languages
Each is the brief above with its row of the table. Done when: [ ] the table is complete and in the TOC; [ ] the glossary is in `docs/translations/`; [ ] `test_locales` and `test_fonts` are green; [ ] the step is ticked here.

- [x] M34.2 `zhTW` (and the Traditional Chinese font file): `Locale/zhTW.lua` (6,113 keys, Taiwan usage, `「…」`), [glossary](../translations/zhTW.md), `NotoSansTC-Regular.ttf` and the `notoHant` row, `zhTW` in `WIDTH_STRICT`; a `zhTW` client now reads it
- [x] M34.3 `ukUA`: `Locale/ukUA.lua` (6,133 keys: the 20 `_FEW` forms of the East Slavic rule, informal *ти*, `«…»`), [glossary](../translations/ukUA.md); `ukUA` in `WIDTH_STRICT` only if its views are clean
- [x] M34.4 `elGR`: `Locale/elGR.lua` (6,113 keys, no `_FEW`: two plural forms, informal *εσύ*, `«…»`, Latin loanwords unchanged), [glossary](../translations/elGR.md); `elGR` in `WIDTH_STRICT`
- [x] M34.5 `viVN`: `Locale/viVN.lua` (6,113 keys, no `_FEW`: one plural form, informal *bạn*, `“…”`, full diacritics, numbers before the unit, English loanwords unchanged), [glossary](../translations/viVN.md); `viVN` in `WIDTH_STRICT`
- [x] M34.6 `idID`: `Locale/idID.lua` (6,113 keys, no `_FEW`: one plural form, informal *kamu*, `“…”`, standard words, English loanwords unchanged), [glossary](../translations/idID.md); `idID` in `WIDTH_STRICT`
- [x] M34.7 `jaJP` (and the Japanese font file): `Locale/jaJP.lua` (6,113 keys, no `_FEW`: one plural form, polite です・ます, `「…」`, no spaces between Japanese and Latin letters, katakana game terms), [glossary](../translations/jaJP.md), `NotoSansJP-Regular.ttf` (2.3 MB) and the `notoJapanese` row; `jaJP` in `WIDTH_STRICT` only if its views are clean
- [x] M34.8 `plPL`: `Locale/plPL.lua` (6,113 keys and the 21 `_FEW` keys, informal *ty*, `„…”`, gaming loanwords kept), [glossary](../translations/plPL.md); `plPL` in `WIDTH_STRICT`
- [x] M34.9 `csCZ`: `Locale/csCZ.lua` (6,113 keys and the 20 `_FEW` keys, informal *ty*, `„…“`, gaming loanwords kept), [glossary](../translations/csCZ.md); `csCZ` in `WIDTH_STRICT`
- [x] M34.10 `roRO`: `Locale/roRO.lua` (6,113 keys and the 20 `_FEW` keys, informal *tu*, `„…”`, comma-below ș ț, gaming loanwords kept), [glossary](../translations/roRO.md); `roRO` in `WIDTH_STRICT`
- [x] M34.11 `huHU`: `Locale/huHU.lua` (6,113 keys, no `_FEW`: two forms, the noun stays singular after a number; informal *te*, `„…”`, ő ű, no suffix glued to a placeholder, gaming loanwords kept), [glossary](../translations/huHU.md); `huHU` in `WIDTH_STRICT` (factor 1.4)
- [x] M34.12 `trTR`: `Locale/trTR.lua` (6,113 keys, no `_FEW`: two forms, the noun stays singular after a number; informal *sen*, `"…"`, i/İ ı/I kept apart, no suffix or apostrophe glued to a placeholder, gaming loanwords kept), [glossary](../translations/trTR.md); `trTR` in `WIDTH_STRICT` (factor 1.3)
- [x] M34.13 `nlNL`: `Locale/nlNL.lua` (6,113 keys, no `_FEW`: two forms, `_ONE` for 1; informal *je/jij*, `“…”`, `DD-MM-YYYY`, short words on buttons, gaming loanwords kept), [glossary](../translations/nlNL.md); `nlNL` in `WIDTH_STRICT` (factor 1.3)
- [x] M34.14 `svSE`: `Locale/svSE.lua` (6,113 keys, no `_FEW`: two forms, `_ONE` for 1; informal *du*, `”…”`, `YYYY-MM-DD`, short words on buttons, gaming loanwords kept), [glossary](../translations/svSE.md); `svSE` in `WIDTH_STRICT` (factor 1.3)
- [x] M34.15 `daDK`: `Locale/daDK.lua` (6,113 keys, no `_FEW`: two forms, `_ONE` for 1; informal *du*, `»…«`, `DD-MM-YYYY`, æ ø å, short words on buttons, gaming loanwords kept), [glossary](../translations/daDK.md); `daDK` in `WIDTH_STRICT` (factor 1.3)
- [x] M34.16 `nbNO`: `Locale/nbNO.lua` (6,113 keys, no `_FEW`: two forms, `_ONE` for 1; informal *du*, `«…»`, `DD.MM.YYYY`, æ ø å, Bokmål not Nynorsk, short words on buttons, gaming loanwords kept), [glossary](../translations/nbNO.md); `nbNO` in `WIDTH_STRICT` (factor 1.3)
- [x] M34.17 `fiFI`: `Locale/fiFI.lua` (6,113 keys, no `_FEW`: two forms, `_ONE` for 1; informal *sinä*, `”…”`, `D.M.YYYY`, ä ö, no case suffix on a placeholder, short words on buttons and column titles, gaming loanwords kept), [glossary](../translations/fiFI.md); `fiFI` in `WIDTH_STRICT` (factor 1.4); all 25 tables are registered now

## M34.18 — Layout pass, wiki and checklist
- Branch: `step/m34-18-layout`. Size: medium. Suggested: Sonnet, high.
- Scope:
  - **Layout.** The width check ([SPEC-27 LANG-61](../specs/SPEC-27-languages.md)) under all 25 languages; every key it names is shortened in its table (never cut in the code); `WIDTH_STRICT` holds all 25. The line height under Vietnamese and under Japanese and Chinese, and the space of the wide buttons, decided from the numbers the mock measures. Pages that do not fit get a wrapping or shortening fix (LANG-60).
  - **Memory.** The offline heap after loading all 25 files and after `Apply` is measured and written into [SPEC-27 LANG-25](../specs/SPEC-27-languages.md); if the peak is above the limit written there, the languages become secondary load-on-demand addons ([Q364](../specs/SPEC-10-risks-open-questions.md)) **(decided 2026-12-23 by the autonomous run: not built in this step, an open question with a default, [Q398](../specs/SPEC-10-risks-open-questions.md); the owner decides after `v1.0.0`)**.
  - **Wiki and checklist.** The page *Languages* lists the 25 and says the 16 new ones are first translations and how to report an error; the issue template `translation.yml` offers the 24 translated languages; `docs/checklists/M34.md` for the owner's game check after `v1.0.0` (every script drawn, the menu of 25 rows, a client in each of the 12 locales, the line heights, the memory at login, one native speaker per language where there is one).
  - **The rule.** `locale_codes.REQUIRE_ALL = True` (every tool now requires all 25 files), `CLAUDE.md` says the 25-table rule applies, the README and SPEC-00 say 25 languages.
- Done when: [x] `locale_status.py` shows 24 tables at 100%; [x] `check_addon.py` requires all 24; [x] the width check is strict for all 25; [x] the checklist and the wiki are written.
- Result (M34.18, 2026-12-23): the width check now draws the pages that only a switch shows under all 25 languages (not only the nine) and found one text too wide (`WRN_WHY_HINT` in Dutch, shortened in its table); `WIDTH_STRICT` holds all 25. The mock measured the widths against English (French and Greek 1.25, Spanish 1.23, German 1.18, Chinese 0.72) and 7 points of room above a line in the smallest row: **no line height, button or row was changed** (Q399, `Tests/test_locales_layout.lua`). **Memory: 16.2 MB held after loading the 24 files, 0.7 MB after `Apply`** (`Tests/test_locales_memory.lua`), above the 8 to 12 MB of LANG-25: the load-on-demand addons are **not built**, they are Q398 with a default, for the owner to decide after `v1.0.0`. The wiki page *Languages*, `translation.yml`, [`docs/checklists/M34.md`](../checklists/M34.md), the README, SPEC-00 and `REQUIRE_ALL = True` are in; `CLAUDE.md`: see the step's pull request.
- From the game: the checklist.

## After M34

[M31.6](M31-engine-changeover.md) (the release check) and then the tag `v1.0.0`. M34 has no tag and no `CHANGELOG` section of its own: its entries are in `[Unreleased]` and go out with `v1.0.0`.
