# 0039. Nine interface languages: the client's language or an account setting, English as fallback, the game's fonts for other scripts

- Status: Accepted
- Date: 2026-12-02 (M23.1; owner's decisions of 2026-11-30)
- Extends: [ADR 0015](0015-interface-and-documentation-languages.md)
- Amended by: [ADR 0045](0045-bundled-noto-fonts-for-cyrillic-hangul-and-han.md) (decision 5: Russian, Korean and Chinese use bundled Noto fonts)
- Amended by: [ADR 0054](0054-twenty-five-interface-languages-all-tables-complete.md) (M34: 25 languages instead of nine, `zhTW` with a table of its own, every table complete and every change in all 25, plural rules and font plan for the 16 new ones)

## Context

[ADR 0015](0015-interface-and-documentation-languages.md) put every visible string in an AceLocale key, with `Locale/enUS.lua` as the base (about 4,950 keys today) and `Locale/itIT.lua` as its twin, and said that other languages are one file each. On 2026-11-30 the owner asked for nine interface languages and answered the design questions ([docs/roadmap/M23-languages.md](../roadmap/M23-languages.md#owners-decisions-2026-11-30)). Three facts of the code make "one file each" not quite enough:

- **AceLocale keeps only the client's table.** `AceLocale:NewLocale` returns `nil` for any locale that is not the game's (`GetLocale()`, or the global `GAME_LOCALE` meant for translators), so a file for French is skipped on an English client. A choice in Accord's settings cannot work through `NewLocale` alone. The saved settings are also not readable while the locale files run: the game loads SavedVariables after the addon's files and before `ADDON_LOADED`.
- **Accord's own fonts are Latin only.** The faces in `Media/Fonts` (Outfit, Orbitron, JetBrains Mono, as shipped) have no Cyrillic, Hangul or Han letters; none has the German low quote `„`, and Orbitron has no `«` `»`.
- **The game names things in the client's language.** Class names come from `C_CreatureInfo.GetClassInfo`, zone names from `GetRealZoneText` and `C_Map.GetMapInfo`; items, recipes and ranks come from the game too.

## Decision

1. **Nine languages, English the default and the fallback.** `enUS`, `itIT`, `frFR`, `deDE`, `esES`, `ptBR`, `ruRU`, `koKR`, `zhCN`. A key missing in a table shows the English text. A table under 100% of the English keys is not offered and not used: until it is complete, its client sees English.
2. **One table per language; client locales share them.** `enGB` uses `enUS`, `esMX` uses `esES`, `ptPT` uses `ptBR`, `zhTW` uses `zhCN` (Simplified Chinese). Any other locale uses English.
3. **The client's language, or a choice per account.** *Settings → General → Language* offers *Automatic (the game's language)* and the languages the client can draw, each named in its own language. The choice is saved per account (`account.settings.language`) and takes effect after a reload, which the setting says and offers.
4. **Every table is registered by Accord, and one is chosen at `ADDON_LOADED`.** English stays the AceLocale default. Each other locale file registers its strings in the addon's namespace whatever the client's language; at `ADDON_LOADED`, with the settings read, Accord writes the chosen table into the one locale table `L` and drops the others. Accord never sets `GAME_LOCALE`, which would change other addons too. No text read from `L` while the files are loading may stay in English: until the choice `L` answers in English and records each key read, and the choice rewrites those texts in the registries that hold them (a view's name, a command's help, a column's title; M23.2, SPEC-10 Q244).
5. **Accord's fonts for Latin languages, the game's fonts for the others.** Russian, Korean and Chinese draw every face of Accord with the game's own fonts, which cover the script. A language whose sample letters the client cannot draw is not offered.
6. **What is never translated, as before:** the `/accord debug` report (English, for bug reports), the slash commands, what players type, and the names the game gives. The game's names follow the **client's** language, also when Accord is set to another one.
7. **What travels between clients is codes, never translated text.** A guild whose members use different languages sees the same data, each in their own language. Texts that a player sends by whisper or copies by hand (a ready-made reply, a recruitment text) are in that player's Accord language, and they can edit them.
8. **Translations are our own.** A first translation of every key, then a glossary per language that uses the game interface's own terms for the game's things (as `Locale/itIT.lua` does), and an issue template for native speakers who report a wrong translation. No text is copied from the game's files or from other addons.
9. **Only the addon.** Both READMEs stay in English and Italian, the wiki in English only (ADR 0015 rule 2, amended 2026-12-01), with one page on the languages and how to report a wrong translation.

The specification is [SPEC-27](../specs/SPEC-27-languages.md).

## Consequences

- Positive: players of the seven new languages get Accord in their language with no code change per language after M23.2; a player can keep Accord in English on a translated client, or the reverse; mixed-language guilds keep working because only codes travel.
- Negative: every locale file is read at login, so the memory of the unused tables is spent once and given back after `ADDON_LOADED` [verify the peak on Forever]; from M23 on every step writes its keys in nine tables; translations of a living interface drift unless the checks and the glossaries keep them in step.
- Negative: in Russian, Korean and Chinese Accord looks less like its own style (the game's fonts instead of Outfit and Orbitron), and longer German and Russian texts need boxes that wrap or shorten.
- The game's names stay in the client's language under a chosen Accord language: a French interface on an English client shows "Mage" and "Stormwind". This is accepted (SPEC-10 Q239).
