# Romanian glossary (`Locale/roRO.lua`)

The first translation of Accord into Romanian (M34.10, [SPEC-27](../specs/SPEC-27-languages.md) §2 and §5.4, [ADR 0054](../adr/0054-twenty-five-interface-languages-all-tables-complete.md)). It is written for Accord: no text is copied from the game, from another addon or from a machine translation tool. It is a first translation, **not reviewed by a native speaker and not tried in the game** (LANG-90). There is no official Romanian client: the terms are the words Romanian-speaking players say, and the English loanword is kept where that is what they say.

## Style

| Point | Rule |
|---|---|
| **Tone** | Informal, like the game's own style: the player is **tu** (*tău*, *tine*, *îți*, *te*), never *dumneavoastră*. Buttons, menu entries and column titles are short nouns or infinitives (*Salvează* as an imperative for a button is allowed, *Aplicare*, *Arată tot*); sentences are plain. Commands to the player use the singular imperative (*Deschide*, *Alege*). |
| **Quotes** | Low-high quotes `„…”` (U+201E and U+201D), as SPEC-27 LANG-93 says for Romanian, around a quoted text or a name inside a sentence (`„%s”`). Commands, key names and codes (`QUIZ1`, `/accord debug`) stay as they are. |
| **Letters** | Always the comma-below letters **ș ț** (U+0219, U+021B) and **Ș Ț**, never the cedilla forms ş ţ (U+015F, U+0163). The others are *ă â î*. A check greps the table for the cedilla forms. |
| **Gender rule (one rule for the whole table)** | A word that refers to a player in the past or as an adjective takes the **masculine** form (the generic one in Romanian: *membru*, *conectat*, *adăugat*, *invitat*, *blocat*), or, better, the sentence is rewritten as a noun phrase or in the impersonal form so that no gender shows (*Cerere trimisă*, *Ai fost acceptat* is written *Cererea ta a fost acceptată*). The plural is the masculine (*membri*, *jucători*, *noi*). Never *(ă)*, *-ă/-ul* pairs or slashes. The same rule is used in every block. |
| **Capitals** | Sentence case: a title, a button and a column start with a capital and the rest is lower case, except a proper name. Days and months are lower case inside a sentence. |
| **Dash** | A long dash `—` (with spaces) between a name and an explanation; a hyphen `-` where English has one in `"%s - %s"`. |
| **Numbers** | `%d`, `%s` and the order of the placeholders are those of English (LANG-64). Where the noun would need a form for every number, the count is written **after a colon** (`Membri noi: %d`). |
| **Abbreviations** | `niv.` level, `min` minute, `h` hour, `z` day, `l` month, `a` year, `g` / `s` / `c` gold / silver / copper as in the game. Short forms only in a table, a column title or a tooltip. |
| **Dates** | `DD.MM.YYYY` is how a date is shown (`DATE_FORMAT` is `{d}.{m}.{y}`), the time is `HH:MM`; where the player types a date or a file is written, the form is the ISO one of English. |
| **Names of Accord** | *Azeroth Accord*, *Accord*, the themes *Nebula*, *Aurora*, `FDCP`, `MS1`, `MS2`, `OS`, `PvP`, `DKP`, `CSV`, `Discord`, `BattleTag`, `Battle.net`, `CurseForge`, `Raid-Helper`, `Wowhead`, `Ko-fi`, `NEBULA` and the build codes stay as they are. |
| **Length** | Buttons, chips, tabs and column titles: at most English × 1.3 (LANG-60). A shorter word, never a cut. |
| **Font** | `latinext`: `NotoSans-Regular.ttf` (the one bundled file, [`docs/third-party.md`](../third-party.md)) draws *ăâîșț* on any client (LANG-42c). No new font. |

## Plural forms (LANG-65)

Romanian has three forms. `ns.Locales.PluralForm(n)` (`Core/Locales.lua`, rule `romanian`) decides, and the table carries a `_FEW` key for each `_FEW` key that `ruRU.lua` has:

| Form | For | Key | Example (`DIGEST_JOINED`) |
|---|---|---|---|
| one | 1 only | `…_ONE` | `1 membru nou` |
| few | 0, and numbers ending in 02–19 (2, 3, …, 19, 102, …) | `…_FEW` | `3 membri noi` |
| other | 20 and above, except 100+02…19 (20, 21, 100, 101, …) | the plain key | `20 de membri noi` |

The plain key uses the `de` linking word (`%d de membri noi`); the `_FEW` key does not (`%d membri noi`). A key where the number comes after a colon, or where the sentence does not change with the number, has no `_FEW` and writes the same text in the three forms.

## Terms

| English | Romanian | Why |
|---|---|---|
| Guild | breaslă is the dictionary word, **guildă** is what players say | the word players use |
| Guild Master | Guild Master (*GM* in a tooltip) | what players say |
| Officer / officers | ofițer / ofițeri | the game's word and what players say |
| Rank | rang | the guild rank |
| Roster | listă (the view is *Lista guildei*) | a table of people is *listă* |
| Member | membru | |
| Guildmate | coleg de guildă | Accord's word for another member of the guild |
| Main / alt | main / alt | kept, as players say |
| Account | cont | |
| Character | personaj | |
| Online / offline | online / offline | kept |
| Level / item level | nivel / nivelul obiectelor (`niv. obiecte` in a column) | |
| Class / race | clasă / rasă | |
| Zone | zonă | |
| Whisper | șoptește / șoaptă | the button is *Șoptește* |
| Note / public note / officer note | notă / notă publică / notă pentru ofițeri | |
| Professions / recipes | profesii / rețete | |
| Craft (verb) | a crea; *creare* is the act | |
| Skill | abilitate | |
| Reputation | reputație | the standings: *Ostil, Neprietenos, Neutru, Prietenos, Onorat, Respectat, Venerat, Exaltat* |
| Like / likes | apreciere / aprecieri | |
| Guild bank | banca guildei | |
| Tab (of the bank) | filă | |
| Deposit / withdrawal | depunere / retragere | |
| Request (bank) | cerere | |
| Loot | loot | players' word, kept |
| Raid | raid | players' word, kept |
| Dungeon | dungeon | kept, as players say |
| Battleground | câmp de luptă | |
| Quest | quest | kept, as players say |
| Talents / talent tree | talente / arbore de talente | |
| Build | build | players' word, kept |
| Gear / equipment | echipament | |
| Mail / mailbox | poștă / cutie poștală | |
| Auction (house) | licitație / casa de licitații | |
| Tank / healer / damage | tank / healer / DPS | players' words, kept; *melee* and *ranged* for close and distance damage |
| Warrior, Paladin, Hunter, Rogue, Priest, Shaman, Mage, Warlock, Druid | războinic, paladin, vânător, pungaș, preot, șaman, mag, vrăjitor, druid | Accord draws the classes from the game (LANG-53); the table writes them the same way |
| Alliance / Horde | Alianța / Hoarda | |
| Buff / debuff | buff / debuff | players' words, kept |
| Cooldown | cooldown | players' word, kept |
| Mount / pet / toy | mount / companion / jucărie | *mount* is what players say |
| Season | sezon | |
| Declaration (season) | înscriere în sezon | |
| Action Center | Centrul de acțiuni | |
| Notices | notificări | |
| Toast (the on-screen notice) | notificare pop-up | |
| Quiet hours | ore de liniște | |
| Announcements | anunțurile guildei | |
| MOTD | mesajul zilei | |
| Handbook | manual | |
| Event | eveniment | |
| Warning | avertisment | |
| Blacklist | listă neagră | |
| Poll | sondaj | |
| Bingo / bounty | bingo / recompensă | |
| Secret Santa | Moș Crăciun Secret | |
| Rally | adunare | |
| Sighting (rare) | observat | |
| Legacy (guild) | moștenire | |
| Mentor | mentor | |
| Trial | perioadă de probă | |
| Absence | absență | |
| Inactive | inactiv | |
| Timeline | cronologie | |
| Queue | coadă | |
| Public profile | profil public | |
| Application (to a guild) | cerere de înscriere | |
| Block / unblock | blochează / deblochează | |
| Backup | copie de siguranță | |
| Demo | demo | |
| Settings | setări | |
| Colour vision | vederea culorilor | |
| Wishlist | listă de dorințe | |
| Shopping list | listă de cumpărături | |

## Not translated

The `/accord debug` report, the commands, what players type, the names the game gives (classes, races, zones, items, recipes), the names of Accord and its themes (see Style).

## How to check a change

```powershell
python -X utf8 tools/locale_status.py
python -X utf8 Tests/run_tests.py test_locales
```
