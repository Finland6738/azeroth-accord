# Danish glossary (`Locale/daDK.lua`)

The first translation of Accord into Danish (M34.15, [SPEC-27](../specs/SPEC-27-languages.md) §2 and §5.4, [ADR 0054](../adr/0054-twenty-five-interface-languages-all-tables-complete.md)). It is written for Accord: no text is copied from the game, from another addon or from a translation service. There is no official Danish WoW client: the words are the ones Danish-speaking players say, and the gaming loanwords (guild, raid, loot, tank, healer, build, quest) stay unchanged. It is a first translation (LANG-90): nobody has reviewed it yet, and a wrong term is changed in one row here and in the table.

## Style

| Point | Rule |
|---|---|
| **Tone** | Informal, like the game's own style and like Danish software: the player is **du** (*dine karakterer*, *din guild*), never *De*. Buttons, menu entries and column titles are short nouns or bare imperatives (*Gem*, *Åbn*, *Vis alle*); a sentence speaks to the player in the present tense (*Du har 3 nye beskeder*). |
| **Quotes** | `»…«` around a quoted text or a name inside a sentence (`»%s«`), as SPEC-27 LANG-93 says. Commands, key names and codes (`QUIZ1`, `/accord debug`) stay as they are. |
| **Capitals** | Sentence case: a title, a button and a column start with a capital and the rest is lower case, except a proper name. Days, months, languages and nationalities are lower case, also as a label (Danish spelling). No title case. |
| **Letters** | `æ`, `ø`, `å` are always written (never *ae*, *oe*, *aa*). The existing Noto Sans draws them. |
| **Word order** | The order of the placeholders is that of English (LANG-64). When a Danish sentence would need another order, rewrite it so that the placeholders still come in the English order (a colon, a label or a list, never a numbered placeholder). |
| **Compounds** | Danish writes compounds as one word (*guildbank*, *medlemsliste*, *handlingscenter*) and they get long. On a button, a chip, a tab and a column title prefer the short word (*Liste*, *Bank*, *Rang*) to the compound. Never split a compound with a space (*guild bank* is wrong), and use a hyphen only where the spelling needs one (*Accord-fanen*, *PvP-tilstand*). |
| **Dash** | A long dash `—` (with spaces) between a name and an explanation; a hyphen `-` where English has one in `"%s - %s"`. |
| **Numbers** | `%d`, `%s` and the order of the placeholders are those of English. Danish has two plural forms: *1 medlem*, *3 medlemmer*. The table has a `…_ONE` key for each `…_ONE` key English has (the form for 1) and the plain key carries the plural. There is no `…_FEW` key. |
| **Abbreviations** | `min` minute, `t` hour, `d` day, `md` month, `år` year; `niv.` or `lvl` for level in a column; `g` / `s` / `k` for gold / silver / copper (*guld, sølv, kobber*). Short forms only in a table, a column title or a tooltip. |
| **Dates** | `DD-MM-YYYY` is how a date is shown (`DATE_FORMAT` is `{d}-{m}-{y}`); the time is 24-hour. Relative times: *lige nu*, *for %d min siden*, *for %d t siden*, *for %d d siden*, *for %d md siden*, *for %d år siden*. |
| **Sentences** | `SENTENCE_SEP` is a space and `SENTENCE_STOP` is `%s.`, as in English. |
| **Names of Accord** | *Azeroth Accord*, *Accord*, the themes *Nebula*, *Aurora*, `FDCP`, `MS1`, `MS2`, `OS`, `PvP`, `DKP`, `CSV`, `Discord`, `BattleTag`, `Battle.net`, `CurseForge`, `Raid-Helper`, `Wowhead`, `Ko-fi`, `NEBULA` and the build codes stay as they are. |
| **Length** | Danish compounds run long: the factor for buttons, chips, tabs, column titles and the rows of the side menu is **1.3** (LANG-60), and a short word is preferred to a long compound: *Gem* not *Gem indstillinger*, *Liste* not *Medlemsliste* where the header is narrow. |
| **Font** | `latin`: the existing Noto Sans / Accord faces draw *æøå* on any client. No new font, nothing to download. |

## Plural forms (LANG-65)

Danish has two forms.

| Form | For | Key | Example (`DIGEST_JOINED`) |
|---|---|---|---|
| one | 1 only | `…_ONE` | `1 nyt medlem` |
| other | every other number (also 0) | the plain key | `3 nye medlemmer` |

## Terms

| English | Danish | Why |
|---|---|---|
| Guild | guild | what Danish-speaking players say (*lav* is not used) |
| Guild Master | guildmester | the usual word (*GM* in a tooltip) |
| Officer / officers | officer / officerer | the game's word |
| Rank | rang | the guild rank |
| Roster | medlemsliste (the view is *Liste*) | |
| Member | medlem / medlemmer | |
| Guildmate | guildmedlem | Accord's word for another member of the guild |
| Main / alt | main / alt | kept, as players say |
| Account | konto | |
| Character | karakter / karakterer | |
| Online / offline | online / offline | kept |
| Level / item level | niveau / genstandsniveau (`lvl` in a column) | |
| Class / race | klasse / race | |
| Zone | zone | |
| Whisper | hviske / hvisken | the button is *Hvisk* |
| Note / public note / officer note | note / offentlig note / officersnote | |
| Professions / recipes | professioner / opskrifter | |
| Craft (verb) | fremstille | |
| Skill | færdighed | |
| Reputation | omdømme | the standings: *Hadet, Fjendtlig, Uvenlig, Neutral, Venlig, Respekteret, Æret, Ophøjet* |
| Like / likes | like / likes | players' word, kept |
| Guild bank | guildbank | |
| Tab (of the bank) | fane | |
| Deposit / withdrawal | indsætte / hæve | |
| Request (bank) | anmodning | |
| Loot | loot | players' word, kept |
| Raid | raid | players' word, kept |
| Dungeon | dungeon | players' word, kept |
| Battleground | slagmark | |
| Quest | quest | players' word, kept |
| Talents / talent tree | talenter / talenttræ | |
| Build | build | players' word, kept |
| Gear / equipment | udstyr | |
| Mail / mailbox | post / postkasse | |
| Auction (house) | auktion / auktionshus | |
| Tank / healer / damage | tank / healer / damage (DPS) | all kept; *melee* and *ranged* kept |
| Warrior, Paladin, Hunter, Rogue, Priest, Shaman, Mage, Warlock, Druid | Kriger, Paladin, Jæger, Slyngel, Præst, Shaman, Magiker, Heksemester, Druide | Accord draws the classes from the game (LANG-53); the table writes them the same way |
| Alliance / Horde | Alliancen / Hordet | |
| Buff / debuff | buff / debuff | players' words, kept |
| Cooldown | cooldown | players' word, kept |
| Mount / pet / toy | mount / pet / legetøj | *mount* and *pet* kept; *legetøj* for toy |
| Season | sæson | |
| Declaration (season) | sæsontilmelding | |
| Action Center | Handlingscenter | |
| Notices | notifikationer | |
| Toast (the on-screen notice) | pop-up | |
| Quiet hours | stille timer | |
| Announcements | guildmeddelelser | |
| MOTD | dagens besked | |
| Handbook | håndbog | |
| Event | begivenhed | |
| Warning | advarsel | |
| Blacklist | sortliste | |
| Poll | afstemning | |
| Bingo / bounty | bingo / dusør | |
| Secret Santa | hemmelig julemand | |
| Rally | samling | |
| Sighting (rare) | observation | |
| Legacy (guild) | arv | |
| Mentor | mentor | |
| Trial | prøveperiode | |
| Absence | fravær | |
| Inactive | inaktiv | |
| Timeline | tidslinje | |
| Queue | kø | |
| Public profile | offentlig profil | |
| Application (to a guild) | ansøgning | |
| Block / unblock | blokér / fjern blokering | |
| Backup | sikkerhedskopi | |
| Demo | demo | |
| Settings | indstillinger | |
| Colour vision | farvesyn | |
| Wishlist | ønskeliste | |
| Shopping list | indkøbsliste | |

## Not translated

The `/accord debug` report, the commands, what players type, the names the game gives (classes, races, zones, items, recipes), the names of Accord and its themes (see Style).

## How to check a change

```powershell
python -X utf8 tools/locale_status.py
python -X utf8 Tests/run_tests.py test_locales
```
