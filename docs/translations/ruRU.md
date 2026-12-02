# Russian glossary (`Locale/ruRU.lua`)

The first translation of Accord into Russian (M23.5, [SPEC-27](../specs/SPEC-27-languages.md) §10.2, [ADR 0039](../adr/0039-nine-interface-languages-client-language-or-account-setting.md)). It is written for Accord: no text is copied from the game, from other addons or from websites (LANG-05). For the things of the game it uses the **terms** of the Russian game client, taken as single names. **Native speakers are asked to read it and to report what is wrong** with the *Translation report* issue template (`.github/ISSUE_TEMPLATE/translation.yml`); a correction changes the key, and this glossary when it is a term (LANG-95).

## Style

| Point | Rule |
|---|---|
| **Tone** | *Вы* (formal, capital letter never used) in every text Accord shows to the player, as the Russian client does. The texts Accord writes for the player to send to a **guildmate** (the whisper asking for a craft, the wishlist whisper, the addon request) use *ты*, the way guildmates talk. The reply to an applicant uses *вы*. |
| **Quotes** | Guillemets `«…»`, never `"…"`: a name inside a sentence is written `«%s»`. Commands, key names and codes (`QUIZ1`, `/accord debug`) stay as they are. |
| **Capitals** | Sentence case: a title, a button and a column start with a capital and the rest is lower case, except a proper name. No title case. |
| **Dash** | A long dash `—` between a name and an explanation, a hyphen `-` where English has one in `"%s - %s"` (a name plus a part). |
| **Numbers** | `%d`, `%s` and the order of the placeholders are those of English (LANG-64). A count is written **after a colon** (`Новых участников: %d`) when the noun would need a form for every number; where the number sits in a phrase (`%d танка`), the key has a plural form. |
| **Abbreviations** | `ур.` level, `мин.` minute, `ч` hour, `д` / `дн.` day, `мес.` month, `г.` year, `з` / `с` / `м` gold / silver / copper (the game's), `ТТ` is not used. Short ones are used only in a table, a column title or a tooltip. |
| **Dates** | `ГГГГ-ММ-ДД` and `ЧЧ:ММ` where the player types a date; the saved format is the same as English. |
| **Names of Accord** | *Azeroth Accord*, *Accord*, the themes *Nebula*, *Aurora*, *Accord*, `FDCP`, `MS1`, `MS2`, `OS`, `PvP`, `Discord`, `BattleTag`, `Battle.net`, `CurseForge`, `Raid-Helper`, `Wowhead`, `Ko-fi`, `NEBULA` and the build codes stay in Latin letters (LANG-54). The names of the specs *Smiter* and *Shockadin* are the players' names, written in Latin letters too. |

## Plural forms (LANG-65)

Russian has three forms. `ns.Locales.PluralForm(n)` (`Core/Locales.lua`) decides:

| Form | For | Key | Example (`DIGEST_JOINED`) |
|---|---|---|---|
| one | 1, 21, 31, … 101 (not 11) | `…_ONE` | `1 новый участник` |
| few | 2–4, 22–24, … (not 12–14) | `…_FEW` | `3 новых участника` |
| many | 0, 5–20, 25–30, … | the plain key (`…_MANY`, `…_N`) | `5 новых участников` |

The `_FEW` keys exist only in this table; `tools/locale_status.py`, `tools/check_addon.py` and `Tests/test_locales.lua` accept a `_FEW` key when English has the matching `_ONE` key. The keys that carry a count use `ns.Locales.PluralKey(n, oneKey, manyKey)`: the digest and the likes notice, the recruitment text, the demand line and the poll days. A key where the number comes after a colon has no `_FEW` and writes the same text in the three forms.

## Terms

The game's terms (Russian client) are in *italics*; the others are Accord's own and are kept.

| English | Russian | Note |
|---|---|---|
| Guild | гильдия | |
| Guild Master | глава гильдии | |
| Officer / officers | офицер / офицеры | |
| Rank | звание | the game's word for a guild rank |
| Roster | список гильдии | the view is *Список гильдии*; a table of people is *список* |
| Member | участник | |
| Guildmate | соигровец | Accord's word for another member of the guild; not *согильдиец* |
| Main / alt | основной персонаж / альт | the column says *основной* and *альт* |
| Account | аккаунт | |
| Character | персонаж | |
| Online / offline | в сети / не в сети | |
| Level / item level | уровень / уровень предметов (`ур. пр.` in a column) | |
| Class | класс | |
| Race | раса | |
| Zone | зона | |
| Whisper (verb, noun) | шепнуть / личное сообщение | the button is *Шепнуть* |
| Note / public note / officer note | заметка / публичная заметка / заметка офицера | |
| Professions / recipes | профессии / рецепты | |
| Craft (verb) | создать / изготовить; *изготовление* is the act | |
| Skill | навык | |
| Reputation | репутация | the standings: *Ненависть, Враждебность, Недружелюбие, Равнодушие, Дружелюбие, Уважение, Почтение, Превознесение* |
| Like / likes | лайк / лайки | |
| Guild bank | банк гильдии | |
| Tab (of the bank) | вкладка | |
| Deposit / withdrawal | вклад / снятие | |
| Request (bank) | запрос | |
| Loot | добыча | |
| Raid | рейд | |
| Dungeon | подземелье | |
| Battleground | поле боя | |
| Quest | задание | |
| Talents / talent tree | таланты / дерево талантов | |
| Build | билд | players' word, kept |
| Gear / equipment | экипировка | |
| Mail / mailbox | почта / почтовый ящик | |
| Auction (house) | аукцион | |
| Tank / healer / damage | танк / лекарь / боец | the game's role names; `боец ближнего боя`, `боец дальнего боя` for melee and ranged |
| Warrior, Paladin, Hunter, Rogue, Priest, Shaman, Mage, Warlock, Druid | воин, паладин, охотник, разбойник, жрец, шаман, маг, чернокнижник, друид | Accord draws them from the game (LANG-53); the glossary only fixes the words used inside sentences |
| Alliance / Horde | Альянс / Орда | |
| Season | сезон | |
| Declaration (season) | заявка на сезон | |
| Action Center | Центр действий | |
| Notices | уведомления | |
| Toast (the on-screen notice) | уведомление на экране | |
| Quiet hours | тихие часы | |
| Announcements | объявления | |
| MOTD | сообщение дня | |
| Handbook | справочник | |
| Poll | опрос | |
| Bingo / bounty | бинго / награда | a bounty is *награда*, a prize only of recognition |
| Secret Santa | Тайный Санта | |
| Rally | сбор | |
| Sighting (rare) | наблюдение | |
| Legacy (guild) | наследие | |
| Mentor | наставник | |
| Trial | испытание | a member on trial: *на испытательном сроке* |
| Absence | отсутствие | |
| Inactive | неактивные | |
| Timeline | хроника | |
| Queue | очередь | |
| Public profile | публичный профиль | |
| Discover (a guild) | узнать о гильдии / поиск | the destination is *Поиск* |
| Application (to a guild) | заявка | |
| Block / unblock | заблокировать / разблокировать | |
| Backup | резервная копия | |
| Demo | демо | |
| Settings | настройки | |
| Colour vision | цветовосприятие | |

## Not translated

The `/accord debug` report, the commands, what players type, the names the game gives (classes, races, zones, items, recipes), the names of Accord and its themes (see Style).

## How to check a change

```powershell
python -X utf8 tools/locale_status.py
python -X utf8 Tests/run_tests.py test_locales
```
