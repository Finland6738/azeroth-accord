# 0054. Twenty-five interface languages: every table complete, native names, plural rules, one font plan per script

- Status: Accepted (design, M34.1; the tables follow in M34.2 to M34.17)
- Date: 2026-12-22 (owner's decision of 2026-12-09 on issue #665, option (a))
- Amends: [ADR 0039](0039-nine-interface-languages-client-language-or-account-setting.md), decisions 1, 2, 3 and 5 (nine becomes 25; `zhTW` gets its own table), and consequences "from M23 every step writes its keys in nine tables"
- Extends: [ADR 0045](0045-bundled-noto-fonts-for-cyrillic-hangul-and-han.md) and [ADR 0050](0050-one-font-family-for-every-alphabet.md) to the scripts of the 16 new languages

## Context

[ADR 0039](0039-nine-interface-languages-client-language-or-account-setting.md) built the nine-language system: one table per language, registered lazily and written into AceLocale's table at `ADDON_LOADED` for the one chosen, a missing key falling back to English, a table offered only when complete and drawable. On 2026-12-09 the owner asked for **25 languages** (issue [#665](https://github.com/Finland6738/azeroth-accord/issues/665)): the nine, Traditional Chinese with a table of its own, and Ukrainian, Greek, Vietnamese, Indonesian, Japanese, Polish, Czech, Romanian, Hungarian, Turkish, Dutch, Swedish, Danish, Norwegian Bokmål and Finnish. The issue listed six points to decide before the work starts; this ADR settles the ones that are code or design and leaves the ones that need the game as open questions with a default ([SPEC-10 Q361 to Q367](../specs/SPEC-10-risks-open-questions.md)).

What the code and the bundled fonts say today (measured in M34.1, `Tests/test_fonts.lua`):

- the game reports 12 client locales; only `zhTW` of the 16 new languages is one of them, so 15 languages can only be chosen in the setting;
- `NotoSans-Regular.ttf`, bundled since ADR 0045 for Russian, has Latin Extended-A, the Romanian comma letters, Ukrainian `ї є ґ`, Greek with its accents, Vietnamese and the quotation marks; Outfit has Latin Extended-A except `Ţţ` and none of `ȘșȚț`, Orbitron has almost no Latin Extended-A and no `ø`;
- no bundled file draws Japanese (the Korean file has the kana, not the kanji) or Traditional Chinese (the Simplified file has the 6,763 characters of GB 2312);
- Polish, Czech, Ukrainian and Romanian have three plural forms; the code knew only the Russian rule.

## Decision

1. **25 languages, English the default and the fallback**, in the order of [SPEC-27 §2](../specs/SPEC-27-languages.md#2-the-tables-per-client-locale). The rules of ADR 0039 stay: one table per language, complete or not offered (LANG-03), a missing key shows English (LANG-02), only codes on the network (LANG-04), the game's names in the client's language.
2. **Option (a): every one of the 25 tables is kept complete, and every UI change writes its keys in all 25** (owner, 2026-12-09). It takes effect **when M34 ends**; until then the nine, and any new table that exists is kept up to date by the same step. The per-key fallback to English stays as the safety net, not as a way to ship less (options (b) and (c) of the issue were not chosen).
3. **Client locales: one new row, `zhTW`.** A `zhTW` client gets Traditional Chinese once that table is complete, and Simplified Chinese before (`CLIENT_FALLBACK`), so no player loses their Chinese while the table is written. The other 15 languages have no client locale: they are chosen in the setting or the globe button only, and *Automatic* on any other client is English.
4. **The table codes are `language` + `REGION`** (`ukUA`, `plPL`, `nbNO`), one pattern for the file, the setting and the tools. **Native names** in the menu, each in its own script. Norwegian is Bokmål only.
5. **Plural rules by language**, in code: two forms for most, three (`one`, `few`, `many`) for Russian and Ukrainian (East Slavic), Polish, Czech and Romanian. A table with three forms carries a `_FEW` key for each `_FEW` key the Russian table has; the tools count it as missing otherwise. The languages with one form write the same sentence twice.
6. **One font plan per script.** Cyrillic (Russian and Ukrainian), Greek, Vietnamese and Latin Extended (Polish, Czech, Romanian, Hungarian, Turkish) draw every face with the one bundled `NotoSans-Regular.ttf`; the basic Latin languages (the first six, Dutch, Swedish, Danish, Norwegian, Finnish, Indonesian) keep Outfit, Orbitron and JetBrains Mono. Japanese and Traditional Chinese name two font keys that **M34.2 and M34.7 add** as subsets of Noto Sans TC and JP from the pinned sources of ADR 0045 (about 2 MB each); until then the game's own font is used and the probe decides. `han` and `hant` are one font group, so a Chinese client's own file serves both. **The measurement in the real client stays with the owner**, after `v1.0.0` (the checklist of M34.18).
7. **The 16 new tables are first translations, to be reviewed by native speakers** (LANG-90), with a glossary per language. For the 15 languages with no game client the glossary follows what players say and records each choice; only `zhTW` follows an official client.
8. **The work is cut into one step per language**, each in its own session with the brief of the [M34 roadmap](../roadmap/M34-25-languages.md#the-brief-for-a-language-step), then a layout pass. **No release of its own**: M34 ends in `v1.0.0`.

## Consequences

- Positive: the framework (list, map, plural rules, font plan, tools, tests) exists before any translation, so a language step is only translation; a half-written table can be on `main` without showing; a `zhTW` client keeps Chinese all the way; `tools/locale_codes.py` makes the tools and the addon read one list.
- Negative: **every UI change from the end of M34 writes each new key in 25 tables, not nine**: 16 more translations per key, from a session that may not read the language. A new key in such a language is a first translation made with the glossary, not a reviewed one, and the step is heavier. The owner accepted this cost by choosing option (a).
- Negative: **memory at login**: all the language files are compiled at login and dropped at `Apply`, so the peak grows by the 16 new files (an estimate of 8 to 12 MB, SPEC-27 LANG-25, [Q364](../specs/SPEC-10-risks-open-questions.md)). Not measured in the game; the fallback is one load-on-demand addon per table, which changes no registration API.
- Negative: Polish, Czech, Romanian, Hungarian and Turkish do not show Accord's own look (Noto Sans in place of Outfit) until the owner decides otherwise ([Q363](../specs/SPEC-10-risks-open-questions.md)); Danish and Norwegian cannot draw `ø` in the title face, which only draws the addon's name.
- Negative: two font files of about 2 MB each are added to the package by M34.2 and M34.7 (Q362).
- Unverified: that the Forever client draws each script with the files named, how a missing letter looks, and the line heights (SPEC-27 §5.4, the list at its end).

The specification is [SPEC-27](../specs/SPEC-27-languages.md), the plan [M34](../roadmap/M34-25-languages.md).
