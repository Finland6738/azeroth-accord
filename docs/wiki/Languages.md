# Languages

Accord speaks **25 languages**. By default it uses the language of your game client; you can choose another one for
Accord only, and the game keeps its own.

> **Not verified in the game yet**, and most translations wait for a native speaker. Corrections are welcome:
> [Report a wrong translation](#report-a-wrong-translation).

## Choosing a language

- **Settings → General → Language**: *Automatic (the game's language)*, or one of the languages below, each written in
  its own language.
- **The globe button** in the title bar opens the same menu.

The change takes effect after a reload: press **Reload now**, or type `/reload`. The choice is saved for your account.

## The languages

| Language | Name in the menu | Game clients that get it by themselves |
|---|---|---|
| English | English | `enUS`, `enGB`, and every client without a translation |
| Italian | Italiano | `itIT` |
| French | Français | `frFR` |
| German | Deutsch | `deDE` |
| Spanish | Español | `esES`, `esMX` |
| Portuguese (Brazil) | Português (Brasil) | `ptBR`, `ptPT` |
| Russian | Русский | `ruRU` |
| Korean | 한국어 | `koKR` |
| Simplified Chinese | 简体中文 | `zhCN` |
| Traditional Chinese * | 繁體中文 | `zhTW` |
| Ukrainian * | Українська | none: choose it |
| Greek * | Ελληνικά | none: choose it |
| Vietnamese * | Tiếng Việt | none: choose it |
| Indonesian * | Bahasa Indonesia | none: choose it |
| Japanese * | 日本語 | none: choose it |
| Polish * | Polski | none: choose it |
| Czech * | Čeština | none: choose it |
| Romanian * | Română | none: choose it |
| Hungarian * | Magyar | none: choose it |
| Turkish * | Türkçe | none: choose it |
| Dutch * | Nederlands | none: choose it |
| Swedish * | Svenska | none: choose it |
| Danish * | Dansk | none: choose it |
| Norwegian (Bokmål) * | Norsk bokmål | none: choose it |
| Finnish * | Suomi | none: choose it |

\* **First translations.** They were written for Accord from the English text and the game's own terms, and **no native
speaker has read them yet**: expect awkward wording, a term the game does not use, and the odd text too long for its
box. The French, German, Spanish, Portuguese, Russian, Korean and Simplified Chinese texts are a first version too, not
yet reviewed by native speakers.

## What is translated, and what is not

| Text | Language |
|---|---|
| Accord's own texts | the one you chose |
| Classes, races, zones, items, recipes, ranks, factions, quests | the game's: the game writes them |
| Notes, messages, announcements, handbook pages | as their author wrote them |
| Commands and the `/accord debug` report | always English, so anyone can read a report |

Guild members can use different languages: what Accord sends never carries translated text, only codes. The ready-made
texts you copy or send by hand (a reply to an application, the recruitment text) are in your language, and you can edit
them first.

## Letters and fonts

- Languages with letters that Accord's own fonts lack (Russian, Korean, Chinese, Japanese, Ukrainian, Greek, Vietnamese,
  Polish, Czech, Romanian, Hungarian, Turkish) use the Noto fonts that come with Accord. **After installing or updating,
  close the game and start it again**: a `/reload` does not read new font files.
- **A language is offered only when it is complete and your client can draw its letters.** If yours cannot be used,
  Accord follows the game's language for that session, says so in the chat, and **keeps your choice** for when it can.
- **Names typed in another alphabet** (Cyrillic, Korean, common Chinese characters) are meant to be readable with any
  language. A rare character can still be a box, and Arabic, Hebrew, Thai and Hindi are not drawn. If you see boxes
  after a restart, run `/accord debug` and report the line that starts with `Alphabets:`.
- On a Russian, Korean or Chinese client every text of Accord uses the game's fonts, because the names that come from
  the game are in that alphabet.
- Searches ignore upper and lower case in every alphabet.

## Report a wrong translation

If a text reads wrong, sounds unnatural, is too long for its box or is not the term the game uses:

1. Open a [Translation report](https://github.com/Finland6738/azeroth-accord/issues/new?template=translation.yml) on
   GitHub.
2. Pick the language, say where you see the text, paste the text shown and the one you propose, and why.
3. Do not paste other players' names, whispers or paths from your computer.

A correction is a normal fix: it changes the text, and the language's glossary when it is a term. See also
[[Settings|Settings#language]].
