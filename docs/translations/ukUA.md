# Ukrainian glossary (`Locale/ukUA.lua`)

The first translation of Accord into Ukrainian (M34.3, [SPEC-27](../specs/SPEC-27-languages.md) §2 and §5.4, [ADR 0054](../adr/0054-twenty-five-interface-languages-all-tables-complete.md)). It is written for Accord: no text is copied from the game, from other addons or from websites (LANG-05). **There is no official Ukrainian WoW client**, so the terms are the words Ukrainian-speaking players say, and an English loanword stays where that is what they say (*рейд*, *лут*, *танк*, *хілер*, *баф*, *кулдаун*, *квест*). The Russian glossary ([ruRU.md](ruRU.md)) was read only for the structure and for the plural handling; the Ukrainian is written as Ukrainian (*і*, *ї*, *є*, *ґ*, the apostrophe `'`, *-ся* verbs, *-ння* nouns), not converted from `ruRU.lua`. **No native speaker has read it** (LANG-90): report what is wrong with the *Translation report* issue template (`.github/ISSUE_TEMPLATE/translation.yml`); a correction changes the key, and this glossary when it is a term (LANG-95). The terms were **not checked** against any Ukrainian community source.

## Style

| Point | Rule |
|---|---|
| **Tone** | Informal, like the game's own style: *ти*, *твій*, never *ви* (no capital *Ви*). Buttons, menu entries and column titles are short nouns or infinitives (*Зберегти*, *Заявка*, *Показати все*); sentences are plain and direct. Where English addresses nobody, the sentence stays impersonal. |
| **Quotes** | Guillemets `«…»`, as SPEC-27 LANG-93 says for Ukrainian, around a quoted text or a name inside a sentence (`«%s»`). Commands, key names and codes (`QUIZ1`, `/accord debug`) stay as they are. |
| **Capitals** | Sentence case: a title, a button and a column start with a capital and the rest is lower case, except a proper name. No title case. The days and the months are capitalised only at the start of a text (the table writes the days with a capital, as the menu of days does in the other tables). |
| **Dash** | A long dash `—` (with spaces) between a name and an explanation; a hyphen `-` where English has one in `"%s - %s"`. |
| **Apostrophe** | The straight apostrophe `'` (U+0027), as in *п'ять*, *м'який*, *комп'ютер*: it is in every font of the bundle. In a Lua string `"…"` it needs no escape. |
| **Numbers** | `%d`, `%s` and the order of the placeholders are those of English (LANG-64). A count is written **after a colon** (`Нових учасників: %d`) when the noun would need a form for every number; where the number sits in a phrase (`%d новий учасник`), the key has the plural forms below. |
| **Abbreviations** | `рів.` level, `хв` minute, `год` hour, `дн.` day, `міс.` month, `р.` year, `з` / `с` / `м` gold / silver / copper, as in the game. Short forms only in a table, a column title or a tooltip. |
| **Dates** | `ДД.ММ.РРРР` is how a date is shown (`DATE_FORMAT` is `{d}.{m}.{y}`), the time is `ГГ:ХХ`; where the player types a date or a file is written, the form is the ISO one of English (`YYYY-MM-DD`, `HH:MM`). Relative times: *щойно*, *%d хв тому*, *%d год тому*, *%d дн. тому*, *%d міс. тому*, *%d р. тому*. `SENTENCE_SEP` is a space and `SENTENCE_STOP` is `%s.` (LANG-67). |
| **Names of Accord** | *Azeroth Accord*, *Accord*, the themes *Nebula*, *Aurora*, *Accord*, `FDCP`, `MS1`, `MS2`, `OS`, `PvP`, `DKP`, `CSV`, `Discord`, `BattleTag`, `Battle.net`, `CurseForge`, `Raid-Helper`, `Wowhead`, `Ko-fi`, `NEBULA` and the build codes stay in Latin letters (LANG-54). The names of the specs *Smiter* and *Shockadin* are the players' names, written in Latin letters too. |
| **Font** | `Assets.fonts.notoCyrillic` (`NotoSans-Regular.ttf`, [`docs/third-party.md`](../third-party.md)) draws the Cyrillic of the table on any client (LANG-42, §5.4). |

## Plural forms (LANG-65, LANG-65b)

Ukrainian has the East Slavic rule of Russian, three forms. `ns.Locales.PluralForm(n)` (`Core/Locales.lua`) decides, and the table carries a `_FEW` key for each of the 20 `_FEW` keys `ruRU.lua` has:

| Form | For | Key | Example (`DIGEST_JOINED`) |
|---|---|---|---|
| one | 1, 21, 31, … 101 (not 11) | `…_ONE` | `1 новий учасник` |
| few | 2–4, 22–24, … (not 12–14) | `…_FEW` | `3 нові учасники` |
| many | 0, 5–20, 25–30, … | the plain key | `5 нових учасників` |

A key where the number comes after a colon, or where the sentence does not change with the number, has no `_FEW` and writes the same text in the three forms.

## Terms

| English | Ukrainian | Why |
|---|---|---|
| Guild | гільдія | the word players use (*гільдія*, not *ґільдія*) |
| Guild Master | гільдмайстер | what players say; *ГМ* only in a tooltip |
| Officer / officers | офіцер / офіцери | as players say |
| Rank | ранг | the guild rank |
| Roster | склад гільдії | the view is *Склад гільдії*; a table of people is *список* |
| Member | учасник | |
| Guildmate | гільдієць | Accord's word for another member of the guild |
| Main / alt | основний / альт | the columns say *основний* and *альт*; *альт* is what players say |
| Account | акаунт | |
| Character | персонаж | |
| Online / offline | у мережі / не в мережі | |
| Level / item level | рівень / рівень предметів (`рів. пр.` in a column) | |
| Class | клас | |
| Race | раса | |
| Zone | зона | |
| Whisper (verb, noun) | шепнути / приватне повідомлення | the button is *Шепнути* |
| Note / public note / officer note | нотатка / публічна нотатка / нотатка офіцера | |
| Professions / recipes | професії / рецепти | |
| Craft (verb) | створити / виготовити; *виготовлення* is the act | |
| Skill | навичка | |
| Reputation | репутація | the standings: *Ворожість, Неприязнь, Недружелюбність, Нейтралітет, Дружелюбність, Пошана, Повага, Шанування* |
| Like / likes | лайк / лайки | |
| Guild bank | банк гільдії | |
| Tab (of the bank) | вкладка | |
| Deposit / withdrawal | внесок / зняття | |
| Request (bank) | запит | |
| Loot | лут | players' word, kept |
| Raid | рейд | kept |
| Dungeon | підземелля | |
| Battleground | поле бою | |
| Quest | квест | what players say |
| Talents / talent tree | таланти / дерево талантів | |
| Build | білд | players' word, kept |
| Gear / equipment | спорядження | |
| Mail / mailbox | пошта / поштова скринька | |
| Auction (house) | аукціон | |
| Tank / healer / damage | танк / хілер / ДПС | players' words; *боєць ближнього бою* and *боєць дальнього бою* for melee and ranged |
| Warrior, Paladin, Hunter, Rogue, Priest, Shaman, Mage, Warlock, Druid | воїн, паладин, мисливець, розбійник, жрець, шаман, маг, чорнокнижник, друїд | Accord draws the classes from the game (LANG-53); the glossary only fixes the words used inside sentences |
| Alliance / Horde | Альянс / Орда | |
| Buff / debuff | баф / дебаф | players' words |
| Cooldown | кулдаун | players' word |
| Mount / pet / toy | маунт / улюбленець / іграшка | |
| Season | сезон | |
| Declaration (season) | заявка на сезон | |
| Action Center | Центр дій | |
| Notices | сповіщення | |
| Toast (the on-screen notice) | спливаюче сповіщення | |
| Quiet hours | тихі години | |
| Announcements | оголошення | |
| MOTD | повідомлення дня | |
| Handbook | довідник | |
| Event | подія | |
| Warning | попередження | |
| Blacklist | чорний список | |
| Poll | опитування | |
| Bingo / bounty | бінго / нагорода | a bounty is *нагорода* |
| Secret Santa | Таємний Санта | |
| Rally | збір | |
| Sighting (rare) | помічено | |
| Legacy (guild) | спадщина | |
| Mentor | наставник | |
| Trial | випробування | a member on trial: *на випробувальному терміні* |
| Absence | відсутність | |
| Inactive | неактивні | |
| Timeline | хронологія | |
| Queue | черга | |
| Public profile | публічний профіль | |
| Discover (a guild) | дізнатися про гільдію / пошук | the destination is *Пошук* |
| Application (to a guild) | заявка | |
| Block / unblock | заблокувати / розблокувати | |
| Backup | резервна копія | |
| Demo | демо | |
| Settings | налаштування | |
| Colour vision | сприйняття кольорів | |
| Wishlist | список бажань | |
| Shopping list | список покупок | |

## Not translated

The `/accord debug` report, the commands, what players type, the names the game gives (classes, races, zones, items, recipes), the names of Accord and its themes (see Style).

## How to check a change

```powershell
python -X utf8 tools/locale_status.py
python -X utf8 Tests/run_tests.py test_locales
```
