# Polish glossary (`Locale/plPL.lua`)

The first translation of Accord into Polish (M34.8, [SPEC-27](../specs/SPEC-27-languages.md) §2 and §5.4, [ADR 0054](../adr/0054-twenty-five-interface-languages-all-tables-complete.md)). It is written for Accord: no text is copied from the game, from other addons or from any other source. There is no official Polish WoW client: the terms are the ones Polish-speaking players say, as far as the author knows them, and they were **not checked** with a Polish speaker ([SPEC-10 Q382](../specs/SPEC-10-risks-open-questions.md)). Report what is wrong with the translation issue template.

## Style

| Point | Rule |
|---|---|
| **Tone** | Informal, like the game's own style: the player is **ty** (*ty*, *twój*, *ci*), never *Pan/Pani* or *Państwo*. Buttons, menu entries and column titles are short nouns or infinitives (*Zapisz*, *Zgłoszenie*, *Pokaż wszystko*); sentences are plain, in the second person singular (*Otwórz*, *Wpisz*, *Możesz*). One register for the whole table. |
| **Quotes** | Low-high quotes `„…”`, as SPEC-27 LANG-93 says for Polish, around a quoted text or a name inside a sentence (`„%s”`). Commands, key names and codes (`QUIZ1`, `/accord debug`) stay as they are. |
| **Capitals** | Sentence case: a title, a button and a column start with a capital and the rest is lower case, except a proper name. No title case. Days and months are lower case inside a sentence, as Polish writes them. |
| **Dash** | A long dash `—` (with spaces) between a name and an explanation; a hyphen `-` where English has one in `"%s - %s"`. |
| **Numbers** | `%d`, `%s` and the order of the placeholders are those of English (LANG-64). A count is written **after a colon** (`Nowi członkowie: %d`) where the noun would need a form for every number; where the number sits in a phrase (`%d nowych członków`) the plural keys carry the three forms. |
| **Abbreviations** | `poz.` level, `min` minute, `godz.` hour, `dn.` day, `mies.` month, `r.` year, `z` / `s` / `m` gold / silver / copper, as in the game. Short forms only in a table, a column title or a tooltip. |
| **Dates** | `DD.MM.RRRR` is how a date is shown (`DATE_FORMAT` is `{d}.{m}.{y}`), the time is `GG:MM`; where the player types a date or a file is written, the form is the ISO one of English (`YYYY-MM-DD`, `HH:MM`). Relative times: *przed chwilą*, *%d min temu*, *%d godz. temu*, *%d dn. temu*, *%d mies. temu*, *%d r. temu*. `SENTENCE_SEP` is a space and `SENTENCE_STOP` is `%s.` (LANG-67). |
| **Names of Accord** | *Azeroth Accord*, *Accord*, the themes *Nebula*, *Aurora*, `FDCP`, `MS1`, `MS2`, `OS`, `PvP`, `DKP`, `CSV`, `Discord`, `BattleTag`, `Battle.net`, `CurseForge`, `Raid-Helper`, `Wowhead`, `Ko-fi`, `NEBULA` and the build codes stay as they are. |
| **Length** | Buttons, chips, tabs and column titles: at most English × 1.3 (LANG-60). A shorter word, never a cut. |
| **Font** | `latinext`: `NotoSans-Regular.ttf` (`Assets.fonts.notoCyrillic`, the one bundled file, [`docs/third-party.md`](../third-party.md)) draws *ąćęłńóśźż* and `„ ”` on any client (LANG-42c). No new font. |

## Plural forms (LANG-65)

Polish has three forms. `ns.Locales.PluralForm(n)` (`Core/Locales.lua`, rule `polish`) decides, and the table carries a `_FEW` key for each of the 21 `_FEW` keys that `ruRU.lua` has:

| Form | For | Key | Example (`DIGEST_JOINED`) |
|---|---|---|---|
| one | 1 only | `…_ONE` | `1 nowy członek` |
| few | 2–4, 22–24, … (not 12–14) | `…_FEW` | `3 nowi członkowie` |
| many | 0, 5–21, 12–14, 25–31, … | the plain key | `5 nowych członków` |

A key where the number comes after a colon, or where the sentence does not change with the number, has no `_FEW` and writes the same text in the three forms.

## Terms

| English | Polish | Why |
|---|---|---|
| Guild | gildia | the word players use |
| Guild Master | mistrz gildii | what players say; *MG* only in a tooltip |
| Officer / officers | oficer / oficerowie | as players say |
| Rank | ranga | the guild rank |
| Roster | skład gildii | the view is *Skład gildii*; a table of people is *lista* |
| Member | członek | |
| Guildmate | gildyjniak | Accord's word for another member of the guild; informal and common |
| Main / alt | main / alt | what players say, kept |
| Account | konto | |
| Character | postać | |
| Online / offline | online / offline | kept, as players say |
| Level / item level | poziom / poziom przedmiotów (`poz. przedm.` in a column) | |
| Class | klasa | |
| Race | rasa | |
| Zone | kraina | the game's word for a zone is *kraina* |
| Whisper (verb, noun) | szepnąć / szept | the button is *Szepnij* |
| Note / public note / officer note | notatka / notatka publiczna / notatka oficera | |
| Professions / recipes | profesje / przepisy | |
| Craft (verb) | wytworzyć; *wytwarzanie* is the act | |
| Skill | umiejętność | |
| Reputation | reputacja | the standings: *Wrogi, Nieprzyjazny, Niechętny, Neutralny, Przyjazny, Szanowany, Honorowy, Wywyższony* |
| Like / likes | polubienie / polubienia | |
| Guild bank | bank gildii | |
| Tab (of the bank) | zakładka | |
| Deposit / withdrawal | wpłata / wypłata | |
| Request (bank) | prośba | |
| Loot | loot | players' word, kept |
| Raid | rajd | |
| Dungeon | instancja | what players say for a dungeon; *loch* is rare |
| Battleground | pole bitwy | |
| Quest | zadanie | the game's word |
| Talents / talent tree | talenty / drzewko talentów | |
| Build | build | players' word, kept |
| Gear / equipment | ekwipunek | |
| Mail / mailbox | poczta / skrzynka pocztowa | |
| Auction (house) | aukcja / dom aukcyjny | |
| Tank / healer / damage | tank / healer / DPS | players' words, kept; *walka wręcz* and *walka dystansowa* for melee and ranged |
| Warrior, Paladin, Hunter, Rogue, Priest, Shaman, Mage, Warlock, Druid | wojownik, paladyn, łowca, łotrzyk, kapłan, szaman, mag, czarnoksiężnik, druid | Accord draws the classes from the game (LANG-53); the table writes them only in sentences |
| Alliance / Horde | Przymierze / Horda | |
| Buff / debuff | buff / debuff | players' words, kept |
| Cooldown | cooldown | players' word, kept (*czas odnowienia* in a long sentence) |
| Mount / pet / toy | wierzchowiec / pupil / zabawka | |
| Season | sezon | |
| Declaration (season) | zgłoszenie na sezon | |
| Action Center | Centrum akcji | |
| Notices | powiadomienia | |
| Toast (the on-screen notice) | wyskakujące powiadomienie | |
| Quiet hours | godziny ciszy | |
| Announcements | ogłoszenia | |
| MOTD | wiadomość dnia | |
| Handbook | podręcznik | |
| Event | wydarzenie | |
| Warning | ostrzeżenie | |
| Blacklist | czarna lista | |
| Poll | ankieta | |
| Bingo / bounty | bingo / nagroda | a bounty is *nagroda za głowę* in a sentence, *nagroda* in a title |
| Secret Santa | Tajemniczy Mikołaj | |
| Rally | zbiórka | |
| Sighting (rare) | zauważono | |
| Legacy (guild) | dziedzictwo | |
| Mentor | mentor | |
| Trial | okres próbny | a member on trial: *na okresie próbnym* |
| Absence | nieobecność | |
| Inactive | nieaktywni | |
| Timeline | oś czasu | |
| Queue | kolejka | |
| Public profile | profil publiczny | |
| Discover (a guild) | poznaj gildię / wyszukiwanie | the destination is *Wyszukiwanie* |
| Application (to a guild) | podanie | |
| Block / unblock | zablokuj / odblokuj | |
| Backup | kopia zapasowa | |
| Demo | demo | |
| Settings | ustawienia | |
| Colour vision | widzenie kolorów | |
| Wishlist | lista życzeń | |
| Shopping list | lista zakupów | |

## Not translated

The `/accord debug` report, the commands, what players type, the names the game gives (classes, races, zones, items, recipes), the names of Accord and its themes (see Style).

## How to check a change

```powershell
python -X utf8 tools/locale_status.py
python -X utf8 Tests/run_tests.py test_locales
```
