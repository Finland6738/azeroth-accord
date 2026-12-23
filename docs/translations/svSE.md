# Swedish glossary (`Locale/svSE.lua`)

The first translation of Accord into Swedish (M34.14, [SPEC-27](../specs/SPEC-27-languages.md) §2 and §5.4, [ADR 0054](../adr/0054-twenty-five-interface-languages-all-tables-complete.md)). It is written for Accord: no text is copied from the game, from another addon or from a translation service. There is no official Swedish WoW client: the words are the ones Swedish-speaking players say, and the gaming loanwords (guild, raid, loot, tank, healer, build) stay unchanged. It is a first translation (LANG-90): nobody has reviewed it yet, and a wrong term is changed in one row here and in the table.

## Style

| Point | Rule |
|---|---|
| **Tone** | Informal, like the game's own style and like Swedish software: the player is **du** (*dina karaktärer*, *din guild*), never *ni*. Buttons, menu entries and column titles are short nouns or bare imperatives (*Spara*, *Öppna*, *Visa alla*); a sentence speaks to the player in the present tense (*Du har 3 nya meddelanden*). |
| **Quotes** | Right double quotes on both sides `”…”` around a quoted text or a name inside a sentence (`”%s”`), as SPEC-27 LANG-93 says for Swedish. Commands, key names and codes (`QUIZ1`, `/accord debug`) stay as they are. |
| **Capitals** | Sentence case: a title, a button and a column start with a capital and the rest is lower case, except a proper name. Days, months, languages and nationalities are lower case in running text (*måndag*, *svenska*) and start with a capital as a label. No title case. |
| **Word order** | The order of the placeholders is that of English (LANG-64). When a Swedish sentence would need another order, rewrite it so that the placeholders still come in the English order (a colon, a label or a list, never a numbered placeholder). |
| **Compounds** | Swedish writes compounds as one word (*guildbank*, *medlemslista*, *åtgärdscentral*) and they get long. On a button, a chip, a tab and a column title prefer the short word (*Lista*, *Bank*, *Rang*) to the compound. Never split a compound with a space (*guild bank* is wrong), and use a hyphen only where the spelling needs one (*Accord-fliken*, *PvP-läge*). |
| **Dash** | A long dash `—` (with spaces) between a name and an explanation; a hyphen `-` where English has one in `"%s - %s"`. |
| **Numbers** | `%d`, `%s` and the order of the placeholders are those of English. Swedish has two plural forms: *1 medlem*, *3 medlemmar*. The table has a `…_ONE` key for each `…_ONE` key English has (the form for 1) and the plain key carries the plural. There is no `…_FEW` key. |
| **Abbreviations** | `min` minute, `tim` hour, `d` day, `mån` month, `år` year; `nivå` or `lvl` for level in a column; `g` / `s` / `k` for gold / silver / copper (*guld, silver, koppar*). Short forms only in a table, a column title or a tooltip. |
| **Dates** | `YYYY-MM-DD` is how a date is shown, the ISO form that Swedes use in everyday life (`DATE_FORMAT` is `{y}-{m}-{d}`, as English); the time is 24-hour. Relative times: *nyss*, *%d min sedan*, *%d tim sedan*, *%d d sedan*, *%d mån sedan*, *%d år sedan*. |
| **Sentences** | `SENTENCE_SEP` is a space and `SENTENCE_STOP` is `%s.`, as in English. |
| **Names of Accord** | *Azeroth Accord*, *Accord*, the themes *Nebula*, *Aurora*, `FDCP`, `MS1`, `MS2`, `OS`, `PvP`, `DKP`, `CSV`, `Discord`, `BattleTag`, `Battle.net`, `CurseForge`, `Raid-Helper`, `Wowhead`, `Ko-fi`, `NEBULA` and the build codes stay as they are. |
| **Length** | Swedish compounds run long: the factor for buttons, chips, tabs, column titles and the rows of the side menu is **1.3** (LANG-60), and a short word is preferred to a long compound: *Spara* not *Spara inställningar*, *Lista* not *Medlemslista* where the header is narrow. |
| **Font** | `latin`: the existing Noto Sans / Accord faces draw *åäö* on any client. No new font, nothing to download. |

## Plural forms (LANG-65)

Swedish has two forms.

| Form | For | Key | Example (`DIGEST_JOINED`) |
|---|---|---|---|
| one | 1 only | `…_ONE` | `1 ny medlem` |
| other | every other number (also 0) | the plain key | `3 nya medlemmar` |

## Terms

| English | Swedish | Why |
|---|---|---|
| Guild | guild | what Swedish-speaking players say (*gille* is not used) |
| Guild Master | guildmästare | the usual word (*GM* in a tooltip) |
| Officer / officers | officer / officerare | the game's word; plural *officerare* |
| Rank | rang | the guild rank |
| Roster | medlemslista (the view is *Lista*) | |
| Member | medlem / medlemmar | |
| Guildmate | guildmedlem | Accord's word for another member of the guild |
| Main / alt | main / alt | kept, as players say |
| Account | konto | |
| Character | karaktär | |
| Online / offline | online / offline | kept |
| Level / item level | nivå / föremålsnivå (`lvl` in a column) | |
| Class / race | klass / ras | |
| Zone | zon | |
| Whisper | viska / viskning | the button is *Viska* |
| Note / public note / officer note | anteckning / offentlig anteckning / officersanteckning | |
| Professions / recipes | yrken / recept | |
| Craft (verb) | tillverka | |
| Skill | färdighet | |
| Reputation | rykte | the standings: *Hatad, Fientlig, Ovänlig, Neutral, Vänlig, Respekterad, Vördad, Upphöjd* |
| Like / likes | gilla / gillanden | |
| Guild bank | guildbank | |
| Tab (of the bank) | flik | |
| Deposit / withdrawal | sätta in / ta ut | |
| Request (bank) | förfrågan | |
| Loot | loot | players' word, kept |
| Raid | raid | players' word, kept |
| Dungeon | dungeon | players' word, kept |
| Battleground | slagfält | |
| Quest | uppdrag | |
| Talents / talent tree | talanger / talangträd | |
| Build | build | players' word, kept |
| Gear / equipment | utrustning | |
| Mail / mailbox | post / brevlåda | |
| Auction (house) | auktion / auktionshus | |
| Tank / healer / damage | tank / healer / damage (DPS) | all kept; *melee* and *ranged* kept |
| Warrior, Paladin, Hunter, Rogue, Priest, Shaman, Mage, Warlock, Druid | Krigare, Paladin, Jägare, Skurk, Präst, Shaman, Magiker, Häxmästare, Druid | Accord draws the classes from the game (LANG-53); the table writes them the same way |
| Alliance / Horde | Alliansen / Hordet | |
| Buff / debuff | buff / debuff | players' words, kept |
| Cooldown | cooldown | players' word, kept |
| Mount / pet / toy | mount / pet / leksak | *mount* and *pet* kept; *leksak* for toy |
| Season | säsong | |
| Declaration (season) | säsongsanmälan | |
| Action Center | Åtgärdscentral | |
| Notices | aviseringar | |
| Toast (the on-screen notice) | popup-avisering | |
| Quiet hours | tysta timmar | |
| Announcements | guildmeddelanden | |
| MOTD | dagens meddelande | |
| Handbook | handbok | |
| Event | evenemang | |
| Warning | varning | |
| Blacklist | svartlista | |
| Poll | omröstning | |
| Bingo / bounty | bingo / belöning | |
| Secret Santa | hemlig tomte | the Swedish *Secret Santa* |
| Rally | samling | |
| Sighting (rare) | observation | |
| Legacy (guild) | arv | |
| Mentor | mentor | |
| Trial | provperiod | |
| Absence | frånvaro | |
| Inactive | inaktiv | |
| Timeline | tidslinje | |
| Queue | kö | |
| Public profile | offentlig profil | |
| Application (to a guild) | ansökan | |
| Block / unblock | blockera / avblockera | |
| Backup | säkerhetskopia | |
| Demo | demo | |
| Settings | inställningar | |
| Colour vision | färgseende | |
| Wishlist | önskelista | |
| Shopping list | inköpslista | |

## Not translated

The `/accord debug` report, the commands, what players type, the names the game gives (classes, races, zones, items, recipes), the names of Accord and its themes (see Style).

## How to check a change

```powershell
python -X utf8 tools/locale_status.py
python -X utf8 Tests/run_tests.py test_locales
```
