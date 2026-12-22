# Czech glossary (`Locale/csCZ.lua`)

The first translation of Accord into Czech (M34.9, [SPEC-27](../specs/SPEC-27-languages.md) §2 and §5.4, [ADR 0054](../adr/0054-twenty-five-interface-languages-all-tables-complete.md)). It is written for Accord: no text is copied from the game, from another addon or from a machine translation tool. It is a first translation, **not reviewed by a native speaker and not tried in the game** (LANG-90). There is no official Czech client: the terms are the words Czech-speaking players say, and the English loanword is kept where that is what they say.

## Style

| Point | Rule |
|---|---|
| **Tone** | Informal, like the game's own style: the player is **ty** (*tvůj*, *ti*, *tě*), never *vy* / *Vy*. Buttons, menu entries and column titles are short nouns or infinitives (*Uložit*, *Přihláška*, *Zobrazit vše*); sentences are plain. |
| **Quotes** | Low-high quotes `„…“`, as SPEC-27 LANG-93 says for Czech, around a quoted text or a name inside a sentence (`„%s“`). Commands, key names and codes (`QUIZ1`, `/accord debug`) stay as they are. |
| **Capitals** | Sentence case: a title, a button and a column start with a capital and the rest is lower case, except a proper name. Days and months are lower case inside a sentence. |
| **Dash** | A long dash `—` (with spaces) between a name and an explanation; a hyphen `-` where English has one in `"%s - %s"`. |
| **Numbers** | `%d`, `%s` and the order of the placeholders are those of English (LANG-64). A count is written **after a colon** (`Noví členové: %d`) where the noun would need a form for every number. |
| **Abbreviations** | `úr.` level, `min` minute, `hod.` hour, `d` day, `měs.` month, `r.` year, `g` / `s` / `m` gold / silver / copper, as in the game. Short forms only in a table, a column title or a tooltip. |
| **Dates** | `D. M. RRRR` is how a date is shown (`DATE_FORMAT` is `{d}.{m}.{y}`), the time is `HH:MM`; where the player types a date or a file is written, the form is the ISO one of English. |
| **Names of Accord** | *Azeroth Accord*, *Accord*, the themes *Nebula*, *Aurora*, `FDCP`, `MS1`, `MS2`, `OS`, `PvP`, `DKP`, `CSV`, `Discord`, `BattleTag`, `Battle.net`, `CurseForge`, `Raid-Helper`, `Wowhead`, `Ko-fi`, `NEBULA` and the build codes stay as they are. |
| **Length** | Buttons, chips, tabs and column titles: at most English × 1.3 (LANG-60). A shorter word, never a cut. |
| **Font** | `latinext`: `NotoSans-Regular.ttf` (the one bundled file, [`docs/third-party.md`](../third-party.md)) draws *áčďéěíňóřšťúůýž* and `„ “` on any client (LANG-42c). No new font. |

## Plural forms (LANG-65)

Czech has three forms. `ns.Locales.PluralForm(n)` (`Core/Locales.lua`, rule `czech`) decides, and the table carries a `_FEW` key for each `_FEW` key that `ruRU.lua` has:

| Form | For | Key | Example (`DIGEST_JOINED`) |
|---|---|---|---|
| one | 1 only | `…_ONE` | `1 nový člen` |
| few | 2–4 | `…_FEW` | `3 noví členové` |
| many | 0, 5 and more | the plain key | `5 nových členů` |

A key where the number comes after a colon, or where the sentence does not change with the number, has no `_FEW` and writes the same text in the three forms.

## Terms

| English | Czech | Why |
|---|---|---|
| Guild | guilda | the word players use |
| Guild Master | guildmaster | what players say; *GM* in a tooltip |
| Officer / officers | důstojník / důstojníci | the game's word and what players say |
| Rank | hodnost | the guild rank |
| Roster | soupiska guildy | the view is *Soupiska*; a table of people is *seznam* |
| Member | člen | |
| Guildmate | spoluhráč z guildy | Accord's word for another member of the guild |
| Main / alt | main / alt | kept, as players say |
| Account | účet | |
| Character | postava | |
| Online / offline | online / offline | kept |
| Level / item level | úroveň / úroveň předmětů (`úr. předm.` in a column) | |
| Class / race | povolání / rasa | the game's word for class is *povolání* |
| Zone | oblast | |
| Whisper | šeptat / šeptání | the button is *Šeptat* |
| Note / public note / officer note | poznámka / veřejná poznámka / poznámka důstojníků | |
| Professions / recipes | profese / recepty | |
| Craft (verb) | vyrobit; *výroba* is the act | |
| Skill | dovednost | |
| Reputation | reputace | the standings: *Nepřátelský, Nepřívětivý, Nedůvěřivý, Neutrální, Přátelský, Uctívaný, Ctěný, Vyvýšený* |
| Like / likes | líbí se mi / lajky | *lajk* is what players write |
| Guild bank | guildovní banka | |
| Tab (of the bank) | záložka | |
| Deposit / withdrawal | vklad / výběr | |
| Request (bank) | žádost | |
| Loot | loot | players' word, kept |
| Raid | raid | players' word, kept |
| Dungeon | dungeon | kept, as players say |
| Battleground | bojiště | |
| Quest | quest | kept, as players say |
| Talents / talent tree | talenty / talentový strom | |
| Build | build | players' word, kept |
| Gear / equipment | vybavení | |
| Mail / mailbox | pošta / poštovní schránka | |
| Auction (house) | aukce / aukční síň | |
| Tank / healer / damage | tank / healer / DPS | players' words, kept; *na blízko* and *na dálku* for melee and ranged |
| Warrior, Paladin, Hunter, Rogue, Priest, Shaman, Mage, Warlock, Druid | válečník, paladin, lovec, tulák, kněz, šaman, mág, černokněžník, druid | Accord draws the classes from the game (LANG-53); the table writes them the same way |
| Alliance / Horde | Aliance / Horda | |
| Buff / debuff | buff / debuff | players' words, kept |
| Cooldown | cooldown | players' word, kept |
| Mount / pet / toy | mount / mazlíček / hračka | *mount* is what players say |
| Season | sezóna | |
| Declaration (season) | přihláška do sezóny | |
| Action Center | Centrum akcí | |
| Notices | oznámení | |
| Toast (the on-screen notice) | vyskakovací oznámení | |
| Quiet hours | tiché hodiny | |
| Announcements | oznámení guildy | |
| MOTD | zpráva dne | |
| Handbook | příručka | |
| Event | událost | |
| Warning | varování | |
| Blacklist | černá listina | |
| Poll | anketa | |
| Bingo / bounty | bingo / odměna | |
| Secret Santa | Tajný Santa | |
| Rally | sraz | |
| Sighting (rare) | spatřen | |
| Legacy (guild) | odkaz | |
| Mentor | mentor | |
| Trial | zkušební doba | |
| Absence | nepřítomnost | |
| Inactive | neaktivní | |
| Timeline | časová osa | |
| Queue | fronta | |
| Public profile | veřejný profil | |
| Application (to a guild) | přihláška | |
| Block / unblock | zablokovat / odblokovat | |
| Backup | záloha | |
| Demo | demo | |
| Settings | nastavení | |
| Colour vision | vidění barev | |
| Wishlist | seznam přání | |
| Shopping list | nákupní seznam | |

## Not translated

The `/accord debug` report, the commands, what players type, the names the game gives (classes, races, zones, items, recipes), the names of Accord and its themes (see Style).

## How to check a change

```powershell
python -X utf8 tools/locale_status.py
python -X utf8 Tests/run_tests.py test_locales
```
