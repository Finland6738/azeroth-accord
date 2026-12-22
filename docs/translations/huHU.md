# Hungarian glossary (`Locale/huHU.lua`)

The first translation of Accord into Hungarian (M34.11, [SPEC-27](../specs/SPEC-27-languages.md) §2 and §5.4, [ADR 0054](../adr/0054-twenty-five-interface-languages-all-tables-complete.md)). It is written for Accord: no text is copied from the game, from another addon or from a machine translation tool (LANG-05). It is a first translation, **not reviewed by a native speaker and not tried in the game** (LANG-90). There is no official Hungarian client: the terms are the words Hungarian-speaking players say, and the English loanword is kept where that is what they say.

## Style

| Point | Rule |
|---|---|
| **Tone** | Informal, like the game's own style: the player is **te** (*te*, *téged*, *neked*, *-d* on a noun: *karaktereid*), never *Ön* or *Önök*. Buttons, menu entries and column titles are short nouns or bare imperatives (*Mentés*, *Megnyitás*, *Mutasd mindet*); a sentence is plain and direct. One register for the whole table. |
| **Suffixes and placeholders (the rule that matters most)** | Hungarian glues case endings to a word, and the vowel of the ending depends on the word (*-nak/-nek*, *-ban/-ben*, *-ra/-re*, *-val/-vel*, *-t*). A placeholder holds a name or a number the table cannot see, so **never attach a suffix to `%s` or `%d`** (no `%s-nak`, `%s-ban`, `%d-val`). Rephrase with a colon or a neutral structure: `Játékos: %s`, `Guild: %s`, `Találatok: %d`, `Küldő: %s`. Where the sentence needs a case, put the placeholder after a label or in quotes, or pick a verb that takes the nominative. A check scans the table for `%s-`, `%d-` and `%s'`. |
| **Quotes** | Low-high quotes `„…”` (U+201E and U+201D), as SPEC-27 LANG-93 says for Hungarian, around a quoted text or a name inside a sentence (`„%s”`). Commands, key names and codes (`QUIZ1`, `/accord debug`) stay as they are. |
| **Letters** | Hungarian has the double-acute letters **ő ű** (U+0151, U+0171) and **Ő Ű** (U+0150, U+0170), never the look-alikes õ û (U+00F5, U+00FB) or ô ũ. The others are *á é í ó ö ú ü*. A check scans the table for õ and û. |
| **Capitals** | Sentence case: a title, a button and a column start with a capital and the rest is lower case, except a proper name. Months, days of the week and nationalities are **lower case** in Hungarian (*hétfő*, *január*, *magyar*), also at the start of a label only the first letter is a capital. No title case. |
| **Word order** | The order of the placeholders is that of English (LANG-64). Hungarian is flexible: when a sentence needs another order, rewrite it so that the placeholders still come in the English order (a colon or a list, never a numbered placeholder). |
| **Dash** | A long dash `—` (with spaces) between a name and an explanation; a hyphen `-` where English has one in `"%s - %s"`. |
| **Numbers** | `%d`, `%s` and the order of the placeholders are those of English. After a number the noun is **singular** (*3 tag*, *5 perce*, not *3 tagok*): so the `…_ONE` key and the plain key carry the same sentence. Where a sentence would need a suffix on the number, the count goes after a colon (`Új tagok: %d`). |
| **Abbreviations** | `p` / `perc` minute, `ó` hour, `n` day, `hó` month, `év` year; `szint` level (`sz.` in a column); `g` / `s` / `c` for gold / silver / copper, as in the game. Short forms only in a table, a column title or a tooltip. |
| **Dates** | `YYYY. MM. DD.` is how a date is shown (`DATE_FORMAT` is `{y}. {m}. {d}.`), the time is `HH:MM` (24-hour); where the player types a date or a file is written, the form is the ISO one of English (`YYYY-MM-DD`). Relative times: *épp most*, *%d perce*, *%d órája*, *%d napja*, *%d hónapja*, *%d éve*. The days: *hétfő, kedd, szerda, csütörtök, péntek, szombat, vasárnap*. |
| **Names of Accord** | *Azeroth Accord*, *Accord*, the themes *Nebula*, *Aurora*, `FDCP`, `MS1`, `MS2`, `OS`, `PvP`, `DKP`, `CSV`, `Discord`, `BattleTag`, `Battle.net`, `CurseForge`, `Raid-Helper`, `Wowhead`, `Ko-fi`, `NEBULA` and the build codes stay as they are (LANG-54). |
| **Length** | Hungarian runs long: about 30–40% wider than English (LANG-60). The factor for buttons, chips, tabs, column titles and the rows of the side menu is **1.4** (LANG-60), and a short word is preferred to a long compound: *Mentés* not *Beállítások mentése*, *Szint* not *Karakterszint*. A shorter word, never a cut. |
| **Font** | `latinext`: `NotoSans-Regular.ttf` (the one bundled file, [`docs/third-party.md`](../third-party.md)) draws *áéíóöőúüű* on any client (LANG-42c). No new font. |

## Plural forms (LANG-65)

Hungarian has two forms, and the noun after a number is singular in both. The table has a `…_ONE` key for each `…_ONE` key English has and writes **the same sentence** in `…_ONE` and in the plain key (both keep the `%d` of English), and no `…_FEW`. Where English changes a verb or a pronoun with the number (*is* / *are*), the Hungarian sentence is written so that it fits both.

| Form | For | Key | Example (`DIGEST_JOINED`) |
|---|---|---|---|
| one | 1 only | `…_ONE` | `1 új tag` |
| other | every other number | the plain key | `3 új tag` |

## Terms

| English | Hungarian | Why |
|---|---|---|
| Guild | guild | what players say; *céh* is the dictionary word and is not used |
| Guild Master | Guild Master (*GM* in a tooltip) | what players say |
| Officer / officers | tiszt / tisztek | the game's word and what players say |
| Rank | rang | the guild rank |
| Roster | tagsági lista (the view is *Lista*) | a table of people is *lista* |
| Member | tag | |
| Guildmate | guildtárs | Accord's word for another member of the guild |
| Main / alt | main / alt | kept, as players say |
| Account | fiók | |
| Character | karakter | |
| Online / offline | online / offline | kept |
| Level / item level | szint / tárgyszint (`tsz.` in a column) | |
| Class / race | kaszt / faj | *kaszt* is what Hungarian players say for the class |
| Zone | zóna | |
| Whisper | suttogás / suttog | the button is *Suttogás* |
| Note / public note / officer note | jegyzet / nyilvános jegyzet / tiszti jegyzet | |
| Professions / recipes | szakmák / receptek | |
| Craft (verb) | elkészít; *készítés* is the act | |
| Skill | képzettség | |
| Reputation | hírnév | the standings: *Ellenséges, Barátságtalan, Semleges, Barátságos, Tisztelt, Köztiszteletben álló, Tisztelet övezte, Magasztos* |
| Like / likes | tetszik / kedvelés | |
| Guild bank | guildbank | what players say |
| Tab (of the bank) | fül | |
| Deposit / withdrawal | betét / kivét | |
| Request (bank) | kérés | |
| Loot | loot | players' word, kept |
| Raid | raid | players' word, kept |
| Dungeon | dungeon | kept, as players say |
| Battleground | csatatér | |
| Quest | quest | kept, as players say |
| Talents / talent tree | talentumok / talentumfa | |
| Build | build | players' word, kept |
| Gear / equipment | felszerelés | |
| Mail / mailbox | posta / postaláda | |
| Auction (house) | aukció / aukciósház | |
| Tank / healer / damage | tank / healer / DPS | players' words, kept; *közelharci* and *távolsági* for melee and ranged |
| Warrior, Paladin, Hunter, Rogue, Priest, Shaman, Mage, Warlock, Druid | harcos, paladin, vadász, zsivány, pap, sámán, varázsló, boszorkánymester, druida | Accord draws the classes from the game (LANG-53); the table writes them the same way |
| Alliance / Horde | Szövetség / Horda | |
| Buff / debuff | buff / debuff | players' words, kept |
| Cooldown | cooldown | players' word, kept |
| Mount / pet / toy | mount / pet / játék | *mount* and *pet* are what players say |
| Season | szezon | |
| Declaration (season) | szezonjelentkezés | |
| Action Center | Akcióközpont | |
| Notices | értesítések | |
| Toast (the on-screen notice) | felugró értesítés | |
| Quiet hours | csendes órák | |
| Announcements | guildközlemények | |
| MOTD | a nap üzenete | |
| Handbook | kézikönyv | |
| Event | esemény | |
| Warning | figyelmeztetés | |
| Blacklist | feketelista | |
| Poll | szavazás | |
| Bingo / bounty | bingó / fejvadászdíj | |
| Secret Santa | Titkos Mikulás | |
| Rally | gyülekező | |
| Sighting (rare) | észlelés | |
| Legacy (guild) | örökség | |
| Mentor | mentor | |
| Trial | próbaidő | |
| Absence | távollét | |
| Inactive | inaktív | |
| Timeline | idővonal | |
| Queue | sor | |
| Public profile | nyilvános profil | |
| Application (to a guild) | jelentkezés | |
| Block / unblock | letiltás / feloldás | |
| Backup | biztonsági mentés | |
| Demo | demó | |
| Settings | beállítások | |
| Colour vision | színlátás | |
| Wishlist | kívánságlista | |
| Shopping list | bevásárlólista | |

## Not translated

The `/accord debug` report, the commands, what players type, the names the game gives (classes, races, zones, items, recipes), the names of Accord and its themes (see Style).

## How to check a change

```powershell
python -X utf8 tools/locale_status.py
python -X utf8 Tests/run_tests.py test_locales
```
