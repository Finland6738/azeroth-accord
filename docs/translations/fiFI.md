# Finnish glossary (`Locale/fiFI.lua`)

The first translation of Accord into Finnish (M34.17, [SPEC-27](../specs/SPEC-27-languages.md) §2 and §5.4, [ADR 0054](../adr/0054-twenty-five-interface-languages-all-tables-complete.md)). It is written for Accord: no text is copied from the game, from another addon or from a translation service. It is written from the English table. A native speaker should correct it through the translation issue template.

## Style

| Point | Rule |
|---|---|
| **Tone** | Informal, like the game's own style: the player is **sinä** (*sinun hahmosi*, *killtasi*), never *te* or *Te*. Buttons, menu entries and column titles are short nouns or bare imperatives (*Tallenna*, *Avaa*, *Näytä kaikki*); a sentence is plain and direct, in the present tense. |
| **Suffixes and placeholders (the rule that matters most)** | Finnish adds case endings to words (*-ssa/-ssä*, *-lle*, *-sta/-stä*, *-n*, *-ksi*), and the form of the stem changes (consonant gradation). A placeholder holds a name or a number the table cannot see, so **never attach a suffix to `%s` or `%d`**, with or without a colon (no `%s:lle`, `%s:ssä`, `%d:ssä`, `%s-niminen`). Rephrase with a colon or a neutral structure: `Pelaaja: %s`, `Kilta: %s`, `Osumia: %d`, `Lähettäjä: %s`. Where the sentence needs a case, put the placeholder after a label or in quotes, or pick a verb that takes the nominative. A check scans the table for `%s:` and `%d:` followed by a letter, and for `%s-` and `%d-`. |
| **Quotes** | `”…”` (U+201D on both sides), as SPEC-27 LANG-93 says for Finnish, around a quoted text or a name inside a sentence (`”%s”`). Commands, key names and codes (`QUIZ1`, `/accord debug`) stay as they are. |
| **Letters** | `ä` and `ö` (and `å` in the few names that have it) are always written, never *a*/*o*. The existing Noto Sans draws them. |
| **Capitals** | Sentence case: a title, a button and a column start with a capital and the rest is lower case, except a proper name. Days, months, languages and nationalities are lower case (Finnish spelling). No title case. |
| **Compounds** | Finnish writes compounds as one word (*killan pankki*, *jäsenluettelo*, *toimintakeskus*) and they get long. On a button, a chip, a tab and a column title prefer the short word (*Lista*, *Pankki*, *Arvo*) to the compound. Never split a compound with a space. |
| **Dash** | A long dash `—` (with spaces) between a name and an explanation; a hyphen `-` where English has one in `"%s - %s"`. |
| **Numbers** | `%d`, `%s` and the order of the placeholders are those of English. Finnish has two plural forms, and after a number the noun is **singular partitive** (*3 jäsentä*, *5 minuuttia*, *1 jäsen*). The table has a `…_ONE` key for each `…_ONE` key English has (the form for 1: nominative) and the plain key carries the plural (partitive). There is no `…_FEW` key. Where a sentence would need a case on the number, the count goes after a colon (`Uudet jäsenet: %d`). |
| **Abbreviations** | `min` minute, `t` hour (*tunti*), `pv` day, `kk` month, `v` year; `taso` or `lvl` for level in a column; `g` / `h` / `k` for gold / silver / copper only where English has `g` / `s` / `c` (*kulta, hopea, kupari*). Short forms only in a table, a column title or a tooltip. |
| **Dates** | `D.M.YYYY` with dots is how a date is shown (`DATE_FORMAT` is `{d}.{m}.{y}`); the time is 24-hour. Relative times: *juuri nyt*, *%d min sitten*, *%d t sitten*, *%d pv sitten*, *%d kk sitten*, *%d v sitten*. |
| **Sentences** | `SENTENCE_SEP` is a space and `SENTENCE_STOP` is `%s.`, as in English. |
| **Names of Accord** | *Azeroth Accord*, *Accord*, the themes *Nebula*, *Aurora*, `FDCP`, `MS1`, `MS2`, `OS`, `PvP`, `DKP`, `CSV`, `Discord`, `BattleTag`, `Battle.net`, `CurseForge`, `Raid-Helper`, `Wowhead`, `Ko-fi`, `NEBULA` and the build codes stay as they are. |
| **Length** | Finnish runs long: the factor for buttons, chips, tabs, column titles and the rows of the side menu is **1.4** (LANG-60). Prefer a short word to a long compound: *Tallenna* not *Tallenna asetukset*, *Lista* not *Jäsenluettelo* where the header is narrow. |
| **Font** | `latin`: the existing Noto Sans / Accord faces draw *ä ö å* on any client. No new font, nothing to download. |

## Plural forms (LANG-65)

Finnish has two forms.

| Form | For | Key | Example (`DIGEST_JOINED`) |
|---|---|---|---|
| one | 1 only | `…_ONE` | `1 uusi jäsen` |
| other | every other number (also 0) | the plain key | `3 uutta jäsentä` |

## Terms

| English | Finnish | Why |
|---|---|---|
| Guild | kilta | the word Finnish players say (*guild* also appears; the table uses *kilta*, and *kilta-* in compounds) |
| Guild Master | killan johtaja | the usual word (*GM* in a tooltip) |
| Officer / officers | upseeri / upseerit | the word players use |
| Rank | arvo | the guild rank |
| Roster | lista (the view is *Lista*) | |
| Member | jäsen / jäsenet | |
| Guildmate | kiltalainen | another member of the guild |
| Main / alt | main / alt | kept, as players say |
| Addon | lisäosa | the usual word |
| Account | tili | |
| Character | hahmo / hahmot | |
| Online / offline | paikalla / poissa in a sentence, *online* / *offline* as a label | players write both |
| Level / item level | taso / esinetaso (`lvl` in a column) | |
| Class / race | luokka / rotu | |
| Zone | alue | |
| Whisper | kuiskata / kuiskaus | the button is *Kuiskaa* |
| Note / public note / officer note | muistiinpano / julkinen muistiinpano / upseerin muistiinpano | |
| Professions / recipes | ammatit / reseptit | |
| Craft (verb) | valmistaa | |
| Skill | taito | |
| Reputation | maine | the standings: *Vihattu, Vihamielinen, Epäystävällinen, Neutraali, Ystävällinen, Kunnioitettu, Ihailtu, Ylevöitetty* |
| Like / likes | tykkäys / tykkäykset | |
| Guild bank | killan pankki (the view is *Pankki*) | |
| Tab (of the bank) | välilehti | |
| Deposit / withdrawal | tallettaa / nostaa | |
| Request (bank) | pyyntö | |
| Loot | loot | players' word, kept |
| Raid | raid | players' word, kept |
| Dungeon | dungeon | players' word, kept |
| Battleground | taistelukenttä | |
| Quest | tehtävä | |
| Talents / talent tree | kyvyt / kykypuu | |
| Build | build | players' word, kept |
| Gear / equipment | varusteet | |
| Mail / mailbox | posti / postilaatikko | |
| Auction (house) | huutokauppa / huutokauppatalo | |
| Tank / healer / damage | tankki / parantaja / vahinko (DPS) | *tank*, *healer* and *DPS* kept as role names on chips; *melee* and *ranged* are *lähitaistelu* and *etätaistelu* |
| Warrior, Paladin, Hunter, Rogue, Priest, Shaman, Mage, Warlock, Druid | Soturi, Paladiini, Metsästäjä, Rosvo, Pappi, Šamaani, Velho, Noita, Druidi | Accord draws the classes from the game (LANG-53); the table writes them the same way |
| Alliance / Horde | Allianssi / Horde | |
| Buff / debuff | buffi / debuffi | players' words |
| Cooldown | cooldown | players' word, kept |
| Mount / pet / toy | ratsu / lemmikki / lelu | |
| Season | kausi | |
| Declaration (season) | kausi-ilmoittautuminen | |
| Action Center | Toimintakeskus | |
| Notices | ilmoitukset | |
| Toast (the on-screen notice) | ponnahdusilmoitus | |
| Quiet hours | hiljaiset tunnit | |
| Announcements | kiltatiedotteet | |
| MOTD | päivän viesti | |
| Handbook | käsikirja | |
| Event | tapahtuma | |
| Warning | varoitus | |
| Blacklist | mustalista | |
| Poll | äänestys | |
| Bingo / bounty | bingo / palkkio | |
| Secret Santa | salainen joulupukki | |
| Rally | kokoontuminen | |
| Sighting (rare) | havainto | |
| Legacy (guild) | perintö | |
| Mentor | mentori | |
| Trial | koeaika | |
| Absence | poissaolo | |
| Inactive | passiivinen | |
| Timeline | aikajana | |
| Queue | jono | |
| Public profile | julkinen profiili | |
| Application (to a guild) | hakemus | |
| Block / unblock | estä / poista esto | |
| Backup | varmuuskopio | |
| Demo | demo | |
| Settings | asetukset | |
| Colour vision | värinäkö | |
| Wishlist | toivelista | |
| Shopping list | ostoslista | |

## Not translated

The `/accord debug` report, the commands, what players type, the names the game gives (classes, races, zones, items, recipes), the names of Accord and its themes (see Style).

## How to check a change

```powershell
python -X utf8 tools/locale_status.py
python -X utf8 Tests/run_tests.py test_locales
```
