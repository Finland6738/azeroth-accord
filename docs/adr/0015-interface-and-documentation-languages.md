# 0015. Interface in English and Italian; documentation languages

- Status: Accepted (documentation languages amended by [ADR 0047](0047-documentation-in-english-only.md))
- Date: 2026-11-18

## Context

The first guild using the addon is Italian, and the owner speaks Italian; the addon is published for every WoW Forever player.

## Decision

1. Every visible string is an AceLocale key: `enUS` is the base, `itIT` ships with `v0.6.0` (milestone M6). Other languages are one file each, with no code change.
2. **Public documentation in English**: README, ADRs, CONTRIBUTING, CHANGELOG, issues and pull requests. `README.it.md` is the Italian front page. **The user manual (the wiki) is in English only** (amended 2026-12-01, see below; from M6.17 to then it had an Italian twin of every page).
3. The internal specification in `docs/specs/` is written in **Italian**, with code names, APIs and interface texts in English.
4. Texts written by players (notes, requests, Discord handles) are never translated.

## Consequences

- Positive: usable in Italian from the first release, reachable by every player.
- Negative: two README files and two locale files to keep in step (a test checks that every key exists in both).
- Since the 2026-12-01 amendment the wiki is no longer kept twice: an Italian player reads the English manual, and the addon itself stays in Italian.

## Implementation note (M6.2)

`Locale/enUS.lua` is the base and `Locale/itIT.lua` has the same keys, translated; the client's locale picks one (`GetLocale()`), other locales fall back to English, and a key missing in Italian would show the English text. `Tests/test_locales.lua` reads both tables and fails when: a key exists in one table only; a string is empty or ends with a space; the placeholders (`%s`, `%d`, `%.1f`...) differ in kind or order, which would raise at run time; the colour, texture or link codes differ; a string is identical in both languages without being on the short list of intended ones (names, loanwords, `%s: %s`); a key read in the code (`L["KEY"]`) is not in the English table; or a family of keys built from a value (`BANKREQ_STATUS_*`, `BANKNOTE_*`, `MAP_MIXING_*`, the Roster column labels) lacks a member. It also runs an Italian client through every view and the Settings page. `tools/check_addon.py` makes the same key check at the package step. Not translated, on purpose: the `/accord debug` report (it is pasted into English bug reports, [ADR 0015](0015-interface-and-documentation-languages.md) rule 2), the texts players type, and the names the game gives (items, recipes, zones, ranks).

## Implementation note (M6.17)

The Italian pages use the names of the game's Italian interface (`Locale/itIT.lua`) for tabs, buttons and options; commands, code and file names stay as they are. `tools/check_docs.py` fails when a wiki page has no twin, when the two show different sets of images, or when an Italian page links to an English page other than through its language link. The wiki is still published by the `Wiki sync` workflow, which copies every page and image of `docs/wiki/`.

## Amendment (2026-12-01): the wiki in English only

The owner decided to simplify: the user manual is written in English only. The 33 Italian twins `docs/wiki/<Page>-it.md` were removed, with the language line under each title, the Italian half of `_Sidebar.md` and the Italian sentence of `_Footer.md`; every link to an Italian page (both READMEs, roadmap, changelog) now points to the English page. `tools/check_docs.py` no longer checks the twins; it fails instead when a `-it` page appears in `docs/wiki/`. The `Wiki sync` workflow (`tools/sync_wiki.py`) removes from the GitHub wiki every page no longer in `docs/wiki/`, so the Italian pages disappear there at the first sync after the merge. Unchanged: the interface in English and Italian (rule 1, and the nine languages planned in M22, M23 since 2026-12-01), `README.it.md`, the specification in Italian (rule 3). The M6.17 implementation note above describes the wiki as it was until this amendment.

## Extended (2026-12-02): nine languages

[ADR 0039](0039-nine-interface-languages-client-language-or-account-setting.md) extends rule 1 from two interface languages to nine (M23), with the client's language or a choice per account, English as fallback, and the game's fonts for Russian, Korean and Chinese. Rules 2 to 4 are unchanged.

## Amendment (2026-12-09): English only

[ADR 0047](0047-documentation-in-english-only.md) removes `README.it.md`: repository documentation is English only. Rule 2 above no longer lists an Italian front page.
