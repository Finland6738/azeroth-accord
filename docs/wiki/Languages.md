# Languages

> **Nine languages came with `v0.23.0`, 16 more with `v1.0.0`**. Nothing on this page has been checked in the real game yet ([checklist of the nine](https://github.com/Finland6738/azeroth-accord/blob/main/docs/checklists/M23.md), [checklist of the 16](https://github.com/Finland6738/azeroth-accord/blob/main/docs/checklists/M34.md)).

Accord speaks **25 languages**. By default it uses the language of your game client; you can choose another one for Accord only, and the game keeps its own language. A game client in a language that Accord does not have (there is no client for most of the 16 new ones) reads English until you choose one in the setting.

| Language | Name in the menu | Client locales it serves |
|---|---|---|
| English | English | `enUS`, `enGB` |
| Italian | Italiano | `itIT` |
| French | Français | `frFR` |
| German | Deutsch | `deDE` |
| Spanish | Español | `esES`, `esMX` |
| Portuguese (Brazil) | Português (Brasil) | `ptBR`, `ptPT` |
| Russian | Русский | `ruRU` |
| Korean | 한국어 | `koKR` |
| Simplified Chinese | 简体中文 | `zhCN` |
| Traditional Chinese | 繁體中文 | `zhTW` |
| Ukrainian | Українська | none: chosen in the setting |
| Greek | Ελληνικά | none: chosen in the setting |
| Vietnamese | Tiếng Việt | none: chosen in the setting |
| Indonesian | Bahasa Indonesia | none: chosen in the setting |
| Japanese | 日本語 | none: chosen in the setting |
| Polish | Polski | none: chosen in the setting |
| Czech | Čeština | none: chosen in the setting |
| Romanian | Română | none: chosen in the setting |
| Hungarian | Magyar | none: chosen in the setting |
| Turkish | Türkçe | none: chosen in the setting |
| Dutch | Nederlands | none: chosen in the setting |
| Swedish | Svenska | none: chosen in the setting |
| Danish | Dansk | none: chosen in the setting |
| Norwegian (Bokmål) | Norsk bokmål | none: chosen in the setting |
| Finnish | Suomi | none: chosen in the setting |

**The 16 languages from Traditional Chinese down are first translations.** They were written for Accord from the English text and the game's own terms, and **no native speaker has read them yet**: expect awkward wording, a term the game does not use, and the odd text that is too long for its box. Your corrections are welcome (see *Report a wrong translation* below). A `zhTW` game client reads Traditional Chinese since `v1.0.0`; before, it read Simplified Chinese.

## Choosing a language

There are two ways, and they change the same setting:

- **Settings → General → Language**: *Automatic (the game's language)*, or one of the languages above, each written in its own language. The line *Game: … Accord: …* says which language your client has and which one Accord uses now.
- **The globe button** in the title bar, left of the bug (*Send feedback*) button, and in the same place of the guild window's row at the top. It opens the same menu without going to Settings, with a check on the current choice.

After a change, Accord asks for a reload: press **Reload now** in the globe menu, or type `/reload`.

## Good to know

- **A language is offered only when it is complete and your client can draw its letters.** Russian, Korean, Chinese (both forms), Japanese, Ukrainian, Greek, Vietnamese and the Latin languages with letters outside A–Z (Polish, Czech, Romanian, Hungarian, Turkish) are written with the Noto fonts that come with Accord. **After installing the version that adds them, close the game and start it again**: a `/reload` does not read new font files. If the language you chose cannot be used (your client cannot draw it, or a new version of Accord is missing some of its texts), Accord follows the game's language for that session and says so in the chat, but **keeps your choice**: it comes back by itself as soon as it can be used.
- **Other alphabets typed by players.** Names and texts that players typed in Cyrillic, Korean or Chinese are meant to be readable in Accord's window with any language and any game client, also inside a Latin sentence: every Accord font has a file for each of those alphabets (the Noto fonts, or your client's own on a client of that language). The common simplified Chinese characters are drawn, a rare or traditional one can still be a box, and Japanese kana, Arabic, Hebrew, Thai and Hindi are not. *From `v1.0.0`; not yet tried in the game: if you still see boxes, run `/accord debug` and report the line that starts with `Alphabets:`.* **After installing, close the game and start it again** (a `/reload` does not read new font files).
- **On a Russian, Korean or Chinese game client every text of Accord uses the game's fonts**, also when Accord is in English or another Latin language: the names that come from the game (players, classes, zones, items) are in your client's alphabet, and Accord's own fonts could not draw them.
- **Searches ignore upper and lower case in every alphabet** (Cyrillic and accented letters too), and column titles in capitals keep their accents.
- **Names that come from the game stay in the game's language**: classes, races, zones, items, recipes, ranks, factions and quests are written by the game, not by Accord.
- **Texts that players write are never translated**: notes, messages, announcements and handbook pages.
- **Guild members can use different languages.** What Accord sends between clients never carries translated text, only codes, and each player reads it in their own language. The ready-made texts you copy or send by hand (the reply to an application, the recruitment text, the Discord texts) are in your language and you can edit them before sending.
- **Commands** (`/accord` and the words after it) and the `/accord debug` report stay in English, so a report can be read by anyone.
- Numbers, dates and times keep one form in every language (`2026-12-02`, 24-hour clock).

## Report a wrong translation

The translations are **first versions**, written for Accord with the words of the game's own interface, and not yet reviewed by native speakers; the 16 added in `v1.0.0` are first translations in the full sense (nobody who speaks the language has read them). If a text reads wrong, sounds unnatural, is too long for its box or is not the term the game uses, please tell us:

1. Open a [Translation report](https://github.com/Finland6738/azeroth-accord/issues/new?template=translation.yml) on GitHub.
2. Pick the language (all 24 translated ones are in the list), say where you see the text (the view, button or notice), paste the text shown and the text you propose, and why.
3. Do not paste other players' names, whispers or paths from your computer.

A correction is a normal fix: it changes the text, and the language's glossary when it is a term. See also [Reporting bugs and feedback](Reporting-Bugs-and-Feedback) and [Settings](Settings#language).
