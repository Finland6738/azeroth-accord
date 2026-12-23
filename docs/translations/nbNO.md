# Norwegian Bokmål glossary (`Locale/nbNO.lua`)

The first translation of Accord into Norwegian Bokmål (M34.16, [SPEC-27](../specs/SPEC-27-languages.md) §2 and §5.4, [ADR 0054](../adr/0054-twenty-five-interface-languages-all-tables-complete.md)). It is written for Accord: no text is copied from the game, from another addon or from a translation service. The table is Bokmål, never Nynorsk, and it is written from the English table, not converted from the Danish one, although the two languages are close. A native speaker should correct it through the translation issue template.

## Style

| Point | Rule |
|---|---|
| **Tone** | Informal, like the game's own style and like Norwegian software: the player is **du** (*karakterene dine*, *guilden din*), never *De*. Buttons, menu entries and column titles are short nouns or bare imperatives (*Lagre*, *Åpne*, *Vis alle*); a sentence speaks to the player in the present tense. |
| **Quotes** | `«…»` around a quoted text or a name inside a sentence (`«%s»`), as SPEC-27 LANG-93 says. Commands, key names and codes (`QUIZ1`, `/accord debug`) stay as they are. |
| **Capitals** | Sentence case: a title, a button and a column start with a capital and the rest is lower case, except a proper name. Days, months, languages and nationalities are lower case, also as a label (Norwegian spelling). No title case. |
| **Letters** | `æ`, `ø`, `å` are always written (never *ae*, *oe*, *aa*). The existing Noto Sans draws them. |
| **Bokmål** | Bokmål forms (*ikke*, *noen*, *hvordan*, *å gjøre*, *jeg*), never Nynorsk (*ikkje*, *nokon*, *korleis*). Definite forms with the suffix (*guilden*, *listen*); feminine nouns take the common-gender forms (*-en*, as Bokmål allows), never the Nynorsk *-a*/*-i* endings. |
| **Word order** | The order of the placeholders is that of English (LANG-64). When a Norwegian sentence would need another order, rewrite it so that the placeholders still come in the English order (a colon, a label or a list, never a numbered placeholder). |
| **Compounds** | Norwegian writes compounds as one word (*guildbank*, *medlemsliste*, *handlingssenter*) and they get long. On a button, a chip, a tab and a column title prefer the short word (*Liste*, *Bank*, *Rang*) to the compound. Never split a compound with a space (*guild bank* is wrong). |
| **Dash** | A long dash `—` (with spaces) between a name and an explanation; a hyphen `-` where English has one in `"%s - %s"`. |
| **Numbers** | `%d`, `%s` and the order of the placeholders are those of English. Norwegian has two plural forms: *1 medlem*, *3 medlemmer*. The table has a `…_ONE` key for each `…_ONE` key English has (the form for 1) and the plain key carries the plural. There is no `…_FEW` key. |
| **Abbreviations** | `min` minute, `t` hour, `d` day, `mnd` month, `år` year; `nivå` or `lvl` for level in a column; `g` / `s` / `k` for gold / silver / copper (*gull, sølv, kobber*). Short forms only in a table, a column title or a tooltip. |
| **Dates** | `DD.MM.YYYY` is how a date is shown (`DATE_FORMAT` is `{d}.{m}.{y}`); the time is 24-hour. Relative times: *akkurat nå*, *for %d min siden*, *for %d t siden*, *for %d d siden*, *for %d mnd siden*, *for %d år siden*. |
| **Sentences** | `SENTENCE_SEP` is a space and `SENTENCE_STOP` is `%s.`, as in English. |
| **Names of Accord** | *Azeroth Accord*, *Accord*, the themes *Nebula*, *Aurora*, `FDCP`, `MS1`, `MS2`, `OS`, `PvP`, `DKP`, `CSV`, `Discord`, `BattleTag`, `Battle.net`, `CurseForge`, `Raid-Helper`, `Wowhead`, `Ko-fi`, `NEBULA` and the build codes stay as they are. |
| **Length** | Norwegian compounds run long: the factor for buttons, chips, tabs, column titles and the rows of the side menu is **1.3** (LANG-60), and a short word is preferred to a long compound: *Lagre* not *Lagre innstillinger*, *Liste* not *Medlemsliste* where the header is narrow. |
| **Font** | `latin`: the existing Noto Sans / Accord faces draw *æøå* on any client. No new font, nothing to download. |

## Plural forms (LANG-65)

Norwegian has two forms.

| Form | For | Key | Example (`DIGEST_JOINED`) |
|---|---|---|---|
| one | 1 only | `…_ONE` | `1 nytt medlem` |
| other | every other number (also 0) | the plain key | `3 nye medlemmer` |

## Terms

| English | Norwegian | Why |
|---|---|---|
| Guild | guild | what Norwegian-speaking players say (*gilde* is not used) |
| Guild Master | guildmester | the usual word (*GM* in a tooltip) |
| Officer / officers | offiser / offiserer | the game's word |
| Rank | rang | the guild rank |
| Roster | medlemsliste (the view is *Liste*) | |
| Member | medlem / medlemmer | |
| Guildmate | guildmedlem | Accord's word for another member of the guild |
| Main / alt | main / alt | kept, as players say |
| Addon | addon | players' word, kept (*tillegg* is not used) |
| Account | konto | |
| Character | karakter / karakterer | |
| Online / offline | pålogget / frakoblet in a sentence, *online* / *offline* as a label | players write both; the short English form is kept on a chip |
| Level / item level | nivå / gjenstandsnivå (`lvl` in a column) | |
| Class / race | klasse / rase | |
| Zone | sone | |
| Whisper | hviske / hvisking | the button is *Hvisk* |
| Note / public note / officer note | notat / offentlig notat / offisersnotat | |
| Professions / recipes | yrker / oppskrifter | |
| Craft (verb) | lage | |
| Skill | ferdighet | |
| Reputation | omdømme | the standings: *Hatet, Fiendtlig, Uvennlig, Nøytral, Vennlig, Respektert, Æret, Opphøyd* |
| Like / likes | like / likes | players' word, kept |
| Guild bank | guildbank | |
| Tab (of the bank) | fane | |
| Deposit / withdrawal | sette inn / ta ut | |
| Request (bank) | forespørsel | |
| Loot | loot | players' word, kept |
| Raid | raid | players' word, kept |
| Dungeon | dungeon | players' word, kept |
| Battleground | slagmark | |
| Quest | quest | players' word, kept |
| Talents / talent tree | talenter / talenttre | |
| Build | build | players' word, kept |
| Gear / equipment | utstyr | |
| Mail / mailbox | post / postkasse | |
| Auction (house) | auksjon / auksjonshus | |
| Tank / healer / damage | tank / healer / damage (DPS) | all kept; *melee* and *ranged* kept |
| Warrior, Paladin, Hunter, Rogue, Priest, Shaman, Mage, Warlock, Druid | Kriger, Paladin, Jeger, Slyngel, Prest, Sjaman, Magiker, Heksemester, Druide | Accord draws the classes from the game (LANG-53); the table writes them the same way |
| Alliance / Horde | Alliansen / Hordene | |
| Buff / debuff | buff / debuff | players' words, kept |
| Cooldown | cooldown | players' word, kept |
| Mount / pet / toy | mount / pet / leketøy | *mount* and *pet* kept; *leketøy* for toy |
| Season | sesong | |
| Declaration (season) | sesongpåmelding | |
| Action Center | Handlingssenter | |
| Notices | varsler | |
| Toast (the on-screen notice) | hurtigvarsel | |
| Quiet hours | stille timer | |
| Announcements | guildmeldinger | |
| MOTD | dagens melding | |
| Handbook | håndbok | |
| Event | hendelse | |
| Warning | advarsel | |
| Blacklist | svarteliste | |
| Poll | avstemning | |
| Bingo / bounty | bingo / dusør | |
| Secret Santa | hemmelig julenisse | |
| Rally | samling | |
| Sighting (rare) | observasjon | |
| Legacy (guild) | arv | |
| Mentor | mentor | |
| Trial | prøveperiode | |
| Absence | fravær | |
| Inactive | inaktiv | |
| Timeline | tidslinje | |
| Queue | kø | |
| Public profile | offentlig profil | |
| Application (to a guild) | søknad | |
| Block / unblock | blokker / fjern blokkering | |
| Backup | sikkerhetskopi | |
| Demo | demo | |
| Settings | innstillinger | |
| Colour vision | fargesyn | |
| Wishlist | ønskeliste | |
| Shopping list | handleliste | |

## Not translated

The `/accord debug` report, the commands, what players type, the names the game gives (classes, races, zones, items, recipes), the names of Accord and its themes (see Style).

## How to check a change

```powershell
python -X utf8 tools/locale_status.py
python -X utf8 Tests/run_tests.py test_locales
```
