# Dutch glossary (`Locale/nlNL.lua`)

The first translation of Accord into Dutch (M34.13, [SPEC-27](../specs/SPEC-27-languages.md) §2 and §5.4, [ADR 0054](../adr/0054-twenty-five-interface-languages-all-tables-complete.md)). It is written for Accord: no text is copied from the game, from another addon or from a translation service, and no native speaker has read it yet (LANG-90). There is no Dutch WoW client, so the terms are the ones Dutch-speaking players say; players keep many English gaming words, and so does the table. A wrong term is changed in one row here and in the table (LANG-95).

## Style

| Point | Rule |
|---|---|
| **Tone** | Informal, like the game's own style: the player is **je / jij** (*je personages*, *jouw gilde*), never *u*. Buttons, menu entries and column titles are short nouns or bare imperatives (*Opslaan*, *Openen*, *Alles tonen*); a sentence speaks to the player in the present tense (*Je hebt 3 nieuwe aanvragen*). |
| **Quotes** | Curly double quotes `“…”` around a quoted text or a name inside a sentence (`“%s”`), as SPEC-27 LANG-93 says for Dutch. Commands, key names and codes (`QUIZ1`, `/accord debug`) stay as they are. |
| **Capitals** | Sentence case: a title, a button and a column start with a capital and the rest is lower case, except a proper name. Days and months are lower case in running text (*maandag*) and start with a capital as a label. No title case. |
| **Word order** | The order of the placeholders is that of English (LANG-64). When a Dutch sentence would need another order (verb last in a subordinate clause), rewrite it so that the placeholders still come in the English order (a colon, a label or a list, never a numbered placeholder). |
| **Compounds** | Dutch writes compounds as one word (*gildebank*, *ledenlijst*, *actiecentrum*) and they get long. On a button, a chip, a tab and a column title prefer the short word (*Lijst*, *Bank*, *Rang*) to the compound. Never split a compound with a space (*gilde bank* is wrong), and use a hyphen only where Dutch needs one (*itemlevel-* before a vowel, *Raid-Helper*). |
| **Dash** | A long dash `—` (with spaces) between a name and an explanation; a hyphen `-` where English has one in `"%s - %s"`. |
| **Numbers** | `%d`, `%s` and the order of the placeholders are those of English. Dutch has two plural forms: *1 lid*, *3 leden*. The table has a `…_ONE` key for each `…_ONE` key English has (the form for 1) and the plain key carries the plural. Where a noun has no `…_ONE` key in English, write a wording that is right for any number (*Leden: %d*). |
| **Abbreviations** | `min` minute, `u` hour, `d` day, `mnd` month, `jr` year; `lvl` for level in a column; `g` / `z` / `b` for gold / silver / copper (*goud, zilver, brons*), as Dutch players write them. Short forms only in a table, a column title or a tooltip. |
| **Dates** | `DD-MM-YYYY` is how a date is shown (`DATE_FORMAT` is `{d}-{m}-{y}`), the time is `UU:MM` (24-hour); where the player types a date or a file is written, the form is the ISO one of English (`YYYY-MM-DD`). Relative times: *zojuist*, *%d min geleden*, *%d u geleden*, *%d d geleden*, *%d mnd geleden*, *%d jr geleden*. |
| **Sentences** | `SENTENCE_SEP` is a space and `SENTENCE_STOP` is `%s.`, as in English. |
| **Names of Accord** | *Azeroth Accord*, *Accord*, the themes *Nebula*, *Aurora*, `FDCP`, `MS1`, `MS2`, `OS`, `PvP`, `DKP`, `CSV`, `Discord`, `BattleTag`, `Battle.net`, `CurseForge`, `Raid-Helper`, `Wowhead`, `Ko-fi`, `NEBULA` and the build codes stay as they are. |
| **Length** | Dutch runs long: about 20–30% wider than English (LANG-60). The factor for buttons, chips, tabs, column titles and the rows of the side menu is **1.3**, and a short word is preferred to a long compound: *Opslaan* not *Instellingen opslaan*, *Lijst* not *Ledenlijst* where the header allows it. |
| **Font** | `latin`: the existing Noto Sans / Accord faces draw *éëïöüç* on any client. No new font, nothing to download. |

## Plural forms (LANG-65)

Dutch has two forms.

| Form | For | Key | Example (`DIGEST_JOINED`) |
|---|---|---|---|
| one | 1 only | `…_ONE` | `1 nieuw lid` |
| other | every other number (also 0) | the plain key | `3 nieuwe leden` |

## Terms

| English | Dutch | Why |
|---|---|---|
| Guild | gilde | what Dutch-speaking players say |
| Guild Master | gildemeester | the game's word (*GM* in a tooltip) |
| Officer / officers | officier / officieren | the game's word |
| Rank | rang | the guild rank |
| Roster | ledenlijst (the view is *Lijst*) | |
| Member | lid / leden | |
| Guildmate | gildegenoot | Accord's word for another member of the guild |
| Main / alt | main / alt | kept, as players say |
| Account | account | |
| Character | personage | |
| Online / offline | online / offline | kept |
| Level / item level | level / itemlevel (`lvl` in a column) | |
| Class / race | klasse / ras | |
| Zone | zone | |
| Whisper | fluisteren / fluisterbericht | the button is *Fluisteren* |
| Note / public note / officer note | notitie / openbare notitie / officiersnotitie | |
| Professions / recipes | beroepen / recepten | |
| Craft (verb) | maken; *vervaardigen* where longer | |
| Skill | vaardigheid | |
| Reputation | reputatie | the standings: *Gehaat, Vijandig, Onvriendelijk, Neutraal, Vriendelijk, Gerespecteerd, Geëerd, Verheerlijkt* |
| Like / likes | like / likes | kept |
| Guild bank | gildebank | |
| Tab (of the bank) | tabblad | |
| Deposit / withdrawal | storten / opnemen | |
| Request (bank) | aanvraag | |
| Loot | loot | players' word, kept |
| Raid | raid | players' word, kept |
| Dungeon | dungeon | players' word, kept |
| Battleground | slagveld | |
| Quest | quest | players' word, kept |
| Talents / talent tree | talenten / talentenboom | |
| Build | build | players' word, kept |
| Gear / equipment | uitrusting | |
| Mail / mailbox | post / brievenbus | |
| Auction (house) | veiling / veilinghuis | |
| Tank / healer / damage | tank / healer / damage (DPS) | all kept; *melee* and *ranged* kept |
| Warrior, Paladin, Hunter, Rogue, Priest, Shaman, Mage, Warlock, Druid | Krijger, Paladin, Jager, Schurk, Priester, Sjamaan, Magiër, Heksenmeester, Druïde | Accord draws the classes from the game (LANG-53); the table writes them the same way |
| Alliance / Horde | Alliantie / Horde | |
| Buff / debuff | buff / debuff | players' words, kept |
| Cooldown | cooldown | players' word, kept |
| Mount / pet / toy | mount / pet / speeltje | *mount* and *pet* kept; *speeltje* for toy |
| Season | seizoen | |
| Declaration (season) | seizoensverklaring | |
| Action Center | Actiecentrum | |
| Notices | meldingen | |
| Toast (the on-screen notice) | pop-upmelding | |
| Quiet hours | stille uren | |
| Announcements | gildemeldingen | |
| MOTD | bericht van de dag | |
| Handbook | handboek | |
| Event | evenement | |
| Warning | waarschuwing | |
| Blacklist | zwarte lijst | |
| Poll | peiling | |
| Bingo / bounty | bingo / premie | |
| Secret Santa | Sinterklaassurprise | the Dutch tradition |
| Rally | oproep | |
| Sighting (rare) | waarneming | |
| Legacy (guild) | nalatenschap | |
| Mentor | mentor | |
| Trial | proeftijd | |
| Absence | afwezigheid | |
| Inactive | inactief | |
| Timeline | tijdlijn | |
| Queue | wachtrij | |
| Public profile | openbaar profiel | |
| Application (to a guild) | sollicitatie | |
| Block / unblock | blokkeren / deblokkeren | |
| Backup | back-up | |
| Demo | demo | |
| Settings | instellingen | |
| Colour vision | kleurenzien | |
| Wishlist | verlanglijst | |
| Shopping list | boodschappenlijst | |

## Not translated

The `/accord debug` report, the commands, what players type, the names the game gives (classes, races, zones, items, recipes), the names of Accord and its themes (see Style).

## How to check a change

```powershell
python -X utf8 tools/locale_status.py
python -X utf8 Tests/run_tests.py test_locales
```
