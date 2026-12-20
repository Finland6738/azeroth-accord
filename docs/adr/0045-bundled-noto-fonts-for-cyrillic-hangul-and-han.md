# 0045. Bundled Noto fonts for Russian, Korean and Chinese

- Status: Accepted
- Date: 2026-12-04 (owner's decision on issue #605)
- Amends: [ADR 0039](0039-nine-interface-languages-client-language-or-account-setting.md), decision 5
- Amended by: [ADR 0050](0050-one-font-family-for-every-alphabet.md) (what is "not covered" below, for a Latin interface, is covered by a font family, to verify in the game)

## Context

ADR 0039 had Russian, Korean and Chinese drawn with the game's fonts, assuming that a game font object is a family with a file for every alphabet (SPEC-10 Q240, never verified). In the real client the three language names showed as empty boxes (issue #605): the assumption does not hold. The probe that should have hidden the languages did not.

## Decision

1. The addon ships three static fonts, one weight (Regular), under the SIL OFL 1.1, from the official `google/fonts` repository at a pinned commit: **Noto Sans** (Latin, Greek, Cyrillic), **Noto Sans KR** (adds every Hangul syllable and the Jamo) and **Noto Sans SC** (adds the 6763 hanzi of GB 2312). `tools/make_script_fonts.py` pins the variable sources at weight 400 and cuts them to these characters; their only Reserved Font Name is "Source", which the files do not use. Details in [third-party.md](../third-party.md).
2. Under a Russian, Korean or Chinese interface, and for those names in the language menus, Accord uses the file of the script with `SetFont`. A script the file draws is offered; the width probe is not used for it.
3. A client whose own language has the script keeps the game's file (`STANDARD_TEXT_FONT`), which also draws the names the game gives, as before.
4. If a Noto file does not load (a new file is read only after a restart of the game), the old path applies: a game font object, then the width probe.
5. The Latin interface keeps Outfit, Orbitron and JetBrains Mono.

## What is covered, and what is not

A WoW font is one file: there is no fallback from one file to another inside a text.

- Covered: the three interfaces and their language names; Latin and Cyrillic text typed by players under any of the three; Hangul under Korean; common simplified Chinese under Chinese.
- Not covered: **under a Latin interface on a Latin client**, names and texts of players or guilds in Cyrillic, Hangul or Han stay boxes in Accord's window; Hangul or Han under a Russian interface; Han under Korean and Hangul under Chinese; hanzi outside GB 2312 (some rare characters used in names), traditional characters, hanja, kana; the letter of a guild emblem's initial; the game's own chat and windows.

Possible later steps, not taken here: a per-alphabet font family (`CreateFontFamily`, its behaviour on Forever is unknown) for the Latin interface; the whole CJK block U+4E00–9FFF instead of GB 2312 (about 5 MB more, 3 MB in the download).

## Consequences

- Positive: the three languages draw on every client, whatever its fonts.
- Negative: the addon grows by about 4.9 MB (about 2.4 MB in the compressed download); under these languages there is one weight and one face for titles, text and numbers.
- Players must restart the game once after the update (a `/reload` does not read new font files).
