# SPEC-27: Interface languages

Specification of milestone M23 ([roadmap](../roadmap/M23-languages.md)): the Accord interface speaks **nine languages**: English (default), Italian, French, German, Spanish, Portuguese, Russian, Korean and Chinese. Accord follows the client's language and can be set to another one. The decision is [ADR 0039](../adr/0039-nine-interface-languages-client-language-or-account-setting.md), which extends [ADR 0015](../adr/0015-interface-and-documentation-languages.md).

**M34 extends it to 25 languages** (issue [#665](https://github.com/Finland6738/azeroth-accord/issues/665), [roadmap](../roadmap/M34-25-languages.md), [ADR 0054](../adr/0054-twenty-five-interface-languages-all-tables-complete.md), owner's decision of 2026-12-09, option (a)): the nine above, **Traditional Chinese** (its own table), Ukrainian, Greek, Vietnamese, Indonesian, Japanese, Polish, Czech, Romanian, Hungarian, Turkish, Dutch, Swedish, Danish, Norwegian Bokmål and Finnish. Where this document says *nine* about the tables that exist today it says so; what M34 adds is marked **(M34)**. Until the last step of M34 ships, the 16 new tables are written one by one and a table that is not complete is not offered (LANG-03), so the player sees the nine.

**The owner's decisions of 2026-11-30** are in the [roadmap](../roadmap/M23-languages.md#owners-decisions-2026-11-30) and are not changed here:

1. English is the default, and a key that is missing in a language shows the English text;
2. after the applications (M22): until M23 new keys are written in English and Italian; from M23 every step writes them in the nine languages;
3. addon only: the two READMEs stay in English and Italian, the wiki in English only, with a page about the languages and how to report a wrong translation;
4. the game's language, plus a choice: *Settings → Language* offers *Automatic* and the nine languages; a language the client's fonts cannot draw is not offered (Russian, Korean and Chinese are the ones at risk);
5. one variant per language: Chinese is simplified (`zhCN`, also for `zhTW`), Spanish is one table (`esES`, also for `esMX`), Portuguese is Brazilian (`ptBR`, also for `ptPT`). **(M34) amended:** `zhTW` gets a table of its own, Traditional Chinese; a `zhTW` client reads Simplified Chinese until it is complete (LANG-11). Spanish and Portuguese stay as they are.

**Exit criterion** (M23.7, in the game): a client in each of the nine languages opens every view in its language, without missing letters and without texts that leave their box; on an English client *Settings → Language* switches Accord to French and back after a reload.

**Switch.** None: languages are not a feature to turn on (ADR 0031). A language under 100% of the keys simply is not there (LANG-03), so steps M23.2 to M23.6 can ship on `main` without showing half-done tables.

Code names, fields and interface texts are in English. APIs that do not appear in the Forever dump (`../WoW-Addons/docs/api.json`, build 70170, Interface 16001) or whose behaviour has not been observed are marked **[verify on Forever]**. The choices still open are in [SPEC-10](SPEC-10-risks-open-questions.md) (Q238–Q244, risks R57–R58), each with a proposal that applies pending the answer.

## 1. Principles

- **LANG-01 One key, one text per language.** Every visible text stays a key of `L` (ADR 0015). `Locale/enUS.lua` is the base: a new key is born there. From M23 every step that adds or changes a key writes it in the nine tables in the same PR (`CLAUDE.md` says so since M23.7). **(M34)** When the last step of M34 ships the rule is for **all 25** tables (LANG-97); a new table that already exists before then is kept up to date by the same step, so that it never drops out of the menu.
- **LANG-02 English is the fallback.** A key missing in a table shows the English text, as today. The tests do not allow this to happen in a published version (§11).
- **LANG-03 Complete tables only.** A table under 100% of the English keys is **not offered** in the setting and is **not used** with *Automatic*: its client sees English. This way no player sees a half-mixed interface. The count is done by `tools/locale_status.py` (§10.4) and written in the file itself (§3.2).
- **LANG-04 Only codes on the network.** Between clients travel codes, numbers and texts written by players, **never** a text translated by Accord (§9). A guild with members in different languages sees the same data, each in their own language.
- **LANG-05 Our own translations.** Translations are written for Accord. No text is copied from the game's files (`GlobalStrings` and the like), from other addons or from websites; from the game only the **terms** of its objects are taken, as names (*Guild Bank*, *Raid*, *Officer*), for the glossary (§10.2).

## 2. The tables per client locale

`GetLocale()` (in the dump, system `Locale`) says the client's language. The 25 tables, in the order of the menu (LANG-30), and what chooses each:

| Table | Language | Name in the list (in its language) | Script | Client locale that uses it |
|---|---|---|---|---|
| `enUS` | English | English | `latin` | `enUS`, `enGB` |
| `itIT` | Italian | Italiano | `latin` | `itIT` |
| `frFR` | French | Français | `latin` | `frFR` |
| `deDE` | German | Deutsch | `latin` | `deDE` |
| `esES` | Spanish | Español | `latin` | `esES`, `esMX` |
| `ptBR` | Portuguese | Português (Brasil) | `latin` | `ptBR`, `ptPT` |
| `ruRU` | Russian | Русский | `cyrillic` | `ruRU` |
| `koKR` | Korean | 한국어 | `hangul` | `koKR` |
| `zhCN` | Simplified Chinese | 简体中文 | `han` | `zhCN`, and `zhTW` until `zhTW` is complete |
| `zhTW` **(M34)** | Traditional Chinese | 繁體中文 | `hant` | `zhTW` |
| `ukUA` **(M34)** | Ukrainian | Українська | `cyrillic` | none |
| `elGR` **(M34)** | Greek | Ελληνικά | `greek` | none |
| `viVN` **(M34)** | Vietnamese | Tiếng Việt | `vietnamese` | none |
| `idID` **(M34)** | Indonesian | Bahasa Indonesia | `latin` | none |
| `jaJP` **(M34)** | Japanese | 日本語 | `japanese` | none |
| `plPL` **(M34)** | Polish | Polski | `latinext` | none |
| `csCZ` **(M34)** | Czech | Čeština | `latinext` | none |
| `roRO` **(M34)** | Romanian | Română | `latinext` | none |
| `huHU` **(M34)** | Hungarian | Magyar | `latinext` | none |
| `trTR` **(M34)** | Turkish | Türkçe | `latinext` | none |
| `nlNL` **(M34)** | Dutch | Nederlands | `latin` | none |
| `svSE` **(M34)** | Swedish | Svenska | `latin` | none |
| `daDK` **(M34)** | Danish | Dansk | `latin` | none |
| `nbNO` **(M34)** | Norwegian Bokmål | Norsk bokmål | `latin` | none |
| `fiFI` **(M34)** | Finnish | Suomi | `latin` | none |
| any other client locale | | | | `enUS` |

- **LANG-10** The map is **one** table in code (`ns.Locales.CLIENT_MAP`), read by the setting, by loading and by the tests. The 25 languages are **one** list (`ns.Locales.LANGS`: code, native name, script), also the source of the Python tools (`tools/locale_codes.py`). **(M34)** The map has exactly one new row, `zhTW`; no other new code is a client locale.
- **LANG-11 (M34, revised)** A `zhTW` client reads **Traditional** Chinese (`zhTW`) once that table is complete. Until then `ns.Locales.CLIENT_FALLBACK = { zhTW = "zhCN" }` serves it Simplified Chinese, as before M34, so a table that is being written never takes a player's Chinese away; the list says `简体中文` or `繁體中文` as the table in use. `Locales.ClientPick(client)` follows the chain (own table, then the fallback, then English, only through tables that are offered); `Pick("auto", client)` uses it, an explicit choice never falls to another language but English.
- **LANG-12** Which locales a Forever client really has is not known: `GetAvailableLocales` and `GetAvailableLocaleInfo` are in the dump (system `Locale`) and M23.2 writes them in the `/accord debug` report **[verify on Forever]**. The map holds anyway for any locale the client says.
- **LANG-13 (M34) The 15 languages with no client locale.** The game has no client in Ukrainian, Greek, Vietnamese, Indonesian, Japanese, Polish, Czech, Romanian, Hungarian, Turkish, Dutch, Swedish, Danish, Norwegian or Finnish, so no `GetLocale()` value maps to them: they are chosen only in the *Language* setting or the globe button (LANG-30, LANG-30b). *Automatic* on any other client is English (LANG-10). A player on an English client who chooses one of them keeps the game's names in English (LANG-53).
- **LANG-14 (M34) Native names.** Every language is listed under its own name in its own script (the table above), also when Accord is in another language (LANG-34): a reader looks for *Polski*, *日本語* or *Ελληνικά*, never for *Polish*. The name is a field of `Locales.LANGS`, not a key of `L`. Norwegian is **Bokmål** only; no Nynorsk table is planned ([SPEC-10 Q361](SPEC-10-risks-open-questions.md)).
- **LANG-15 (M34) The codes of the new tables** are `language` + `REGION` in the style of the game's own (`ukUA`, `plPL`, `nbNO`): one pattern for the file name, the code and the setting ([SPEC-10 Q361](SPEC-10-risks-open-questions.md)). They are never read from the client.

## 3. Loading and choice of the table

### 3.1 The problem

AceLocale-3.0 (included, ADR 0011) keeps **only** the client's table: `AceLocale:NewLocale(app, locale)` returns `nil` for every locale that is not `GetLocale()` (or the global `GAME_LOCALE`, meant for translators), except the default one. Today `Locale/itIT.lua` exits at once on an English client. In addition the game loads the SavedVariables **after** the addon's files and before `ADDON_LOADED`: while the language files run, the setting cannot be read yet.

### 3.2 Loading

- **LANG-20** `Locale/enUS.lua` stays as it is: `NewLocale(ADDON_NAME, "enUS", true)`, AceLocale's default table, always loaded.
- **LANG-21** Every other language file does **not** go through `NewLocale`. It registers its strings in the addon's namespace, whatever the client's language: `ns.Locales.Register("frFR", function(L) L["KEY"] = "…" … end, meta)`. The function does not run until the language is chosen. `meta` says the completeness written by `tools/locale_status.py` (`complete = true` only at 100%). The name in the language (§2) and the script (`latin`, `cyrillic`, `hangul`, `han`) are in the single table `ns.Locales.LANGS` of `Core/Locales.lua`, not in the files (M23.2: a single source for menu, test and tests).
- **LANG-22** At `ADDON_LOADED` (after `Config` and before every view) `ns.Locales.Apply()` chooses the table (§4.2), runs **only** its function writing the strings into AceLocale's `L` table (with `rawset`, over the English), and **drops** all the other functions (`ns.Locales.pending = nil`), so Lua's collector frees their strings.
- **LANG-23** Accord **never** sets `GAME_LOCALE`: it is a game global read by every addon with AceLocale, and changing it would change the language of the other addons.
- **LANG-24 Reads of `L` at file load.** A file that reads `L["…"]` while it runs gets English, because the choice arrives only at `ADDON_LOADED`. In M23.2 there were about 150 such reads, almost all in registrations (the name of a view, a page, a mode, a destination, a command's help, a column title and, since #458, its `tip`). Instead of rewriting them all (SPEC-10 Q244): until `Apply` the `L` table answers from English and **marks every key read** (`ns.Locales.loadReads`); `Apply`, once the table is chosen, rewrites in the chosen language the fields `label`, `pageLabel`, `help` and `title` of the tables reachable from `ns` (up to five levels, breadth-first, without the saved data, the frames and the sections of the `/accord debug` report) whose text is the English of a key read, plus the key globals (`BINDING_*`). A read held in a local variable or in a closure is not seen: it must be made reachable (like the columns of `UI/BankLog.lua`) or moved into a function. The test chooses Italian on an English client, reloads, searches `ns` and every drawn view for an English text of a key read at load, and fails on each one.
- **LANG-25 Memory.** All the tables are read at login, but one remains. **(M34)** With 25 files the compiled files of the 24 others (about 6,100 strings each, 250 to 450 KB of source) are in memory until `Apply` drops them, an estimated peak of 8 to 12 MB at login above today's. **Measured in M34.18** (`Tests/test_locales_memory.lua`, the offline Lua 5.1 heap after a full collection, the 24 files read, compiled and kept by `Register` the way the client does, 9.1 MB of source in all): **16.2 MB held after loading all 24 files, 0.7 MB after `Apply`** (the chosen table's 6,133 keys kept, the 23 other files and the English copy dropped; running one table into the addon's table costs 0.3 MB, its strings being the constants of its file). **The peak is above the 12 MB written here.** M34.18 does **not** build the load-on-demand addons: the question is open with a default ([SPEC-10 Q398](SPEC-10-risks-open-questions.md), with Q364), and the owner decides after `v1.0.0` from the real figure, which the game measures (`/accord debug`, *Memory*, [M34 checklist](../checklists/M34.md) step 6). If it is too high the languages move to secondary load-on-demand addons, one per table, loaded by `Apply` once the setting is read ([SPEC-10 Q364](SPEC-10-risks-open-questions.md)); the registration API does not change. The memory peak at login and the memory after a collector cycle are measured in M23.7 with `UpdateAddOnMemoryUsage` and `GetAddOnMemoryUsage` (in the dump) [the measurement only in the game]. If the peak is too high, the languages become secondary *LoadOnDemand* addons (SPEC-10 Q238).

### 3.3 The TOC

- **LANG-26** The files are in the TOC after `Locale/enUS.lua`, in the order of the table in §2; **(M34)** a new file is added by its own language step (no stub file is shipped: a missing file is simply not registered, `tools/locale_codes.py` and `Tests/test_locales.lua` take the files that exist, and the last step of M34 requires all of them). The `## Notes-<locale>` lines of the TOC (the description in the game's addon list) are written for every language [verify on Forever that the client reads them].

## 4. The *Language* setting

### 4.1 Where and what

- **LANG-30** In *Settings → General* a *Language* row with a menu: *Automatic (the game's language)* first, then the offered languages (LANG-32), each **with its own name in its language** (§2), in the order of §2. **(M34)** With all tables the menu has 26 rows; it already scrolls (five rows show at a time), and the order of §2 is kept: the nine of M23 first, the new ones after ([SPEC-10 Q365](SPEC-10-risks-open-questions.md)). Under the menu a row says the client's language and the one in use: `Game: Deutsch. Accord: English.`
- **LANG-30b** (M23.6b, 2026-12-02) The language can also be chosen from the **globe button** (`language`) in the title bar, to the left of *Send feedback* (and at the same point of the tab row in the Guild window): the same menu as LANG-30, the same value as LANG-31, and after the choice a chat line says a reload is needed (LANG-33).
- **LANG-31** It is saved **per account**: `account.settings.language`, `"auto"` (default) or a table code. An unknown value (a removed language, a damaged file) counts as `"auto"`. The data schema does not change version: a new field with its default.
- **LANG-32 Which languages are offered.** A language is offered if its table is complete (LANG-03) **and** the client can draw it (§5.3). The chosen language that cannot be used at a load (a changed client that does not draw it, or a version in which a key is missing from its table) counts as *Automatic* **for that load**, with a chat line (`LANG_KEPT`); the saved value is **not rewritten** (revision 2026-12-02, L10N-05): as soon as the language is usable again, it comes back by itself. `ns.Locales.Resolve(choice, client)` gives the table and the retained choice.
- **LANG-33 After a reload.** The choice holds from the next interface load: the texts already drawn and those read by other modules cannot all be changed safely. After the change the row says `Accord switches to Français after a reload.` with a *Reload now* button (`ReloadUI`, in the dump). Out of combat only: in combat the button is off with the reason in the tooltip.
- **LANG-34** The language names in the menu are drawn with the font of their script (§5), even if Accord is in English: whoever looks for *한국어* must be able to read it. It is done in M23.5 and M23.6, when Russian, Korean and Chinese enter the menu (in M23.2 the menu has only Latin languages). **Done in M23.5**: every menu entry carries its `script` (from `Locales.LANGS`) and `Theme.SetScriptFont` draws the name with the font of that script (since issue #605 the addon's Noto file, §5.2), or renders Accord's single-row reused face; for Korean and Chinese (M23.6) the table row is enough.

### 4.2 The choice of the table

```
choice = account.settings.language
if choice == "auto": table = CLIENT_MAP[GetLocale()] or "enUS"
otherwise:           table = choice
if the table is not complete or cannot be drawn: table = "enUS"
```

The rule is written once (`ns.Locales.Pick`) and used by `Apply`, by the row of LANG-30 and by the tests.

## 5. Fonts

### 5.1 What Accord's fonts have

Checked on the files of `AzerothAccord/Media/Fonts` (the `cmap` table):

| Font | Latin with accents (fr, de, es, pt, it) | Cyrillic | Hangul | Han |
|---|---|---|---|---|
| Outfit (Regular, Medium, SemiBold) | yes, except `„` | no | no | no |
| Orbitron Bold (title) | yes, except `„`, `«`, `»` | no | no | no |
| JetBrains Mono (Regular, Medium), as included | yes, except `„` | no | no | no |

- **LANG-40** The Latin languages (`enUS`, `itIT`, `frFR`, `deDE`, `esES`, `ptBR`) use Accord's fonts as today. German does **not** use `„…“`: the glossary chooses `»…«` (§10.2). The title in Orbitron has no quotation marks.
- **LANG-41** Under Russian, Korean and Chinese **every** Accord face (text, title, numbers) uses **a single file** of the script (§5.2, [ADR 0045](../adr/0045-bundled-noto-fonts-for-cyrillic-hangul-and-han.md)), whatever the *Font* choice. The M3 role sizes stay.

### 5.2 Which font

- Today the fallback is `STANDARD_TEXT_FONT` and `UNIT_NAME_FONT` (`UI/Theme.lua`): two globals with the path of a file, written by the game's `Fonts.xml`. **They are not in the dump** (the dump lists functions and tables, not constants) **[verify on Forever]**.
- On a `ruRU`, `koKR` or `zhCN` client these paths point to a file of its script, and the fallback is enough.
- On a client **of another language** (an English one that chooses Russian) it had been assumed that the game's fonts were families with one file per alphabet. In the real client this is not so: the language names appeared as empty boxes (issue #605).
- **LANG-42** On a client of another script Accord uses with `SetFont` the files included in `Media/Fonts` ([ADR 0045](../adr/0045-bundled-noto-fonts-for-cyrillic-hangul-and-han.md), SIL OFL 1.1, one weight): `NotoSans-Regular.ttf` (Latin, Greek, Cyrillic), `NotoSansKR-Regular.ttf` (all Hangul syllables), `NotoSansSC-Regular.ttf` (the 6763 ideographs of GB 2312); all have Latin and Cyrillic. If the file does not load (a new file is read only by restarting the game), the fallback on a game font object stays.
- **LANG-48** A *font object* holds a single file, so a text drawn with a plain file has the letters of that file only; `Tests/test_fonts.lua` checks that every character of the three tables and the ranges above are in the files. Outside the families of LANG-49: hanzi outside GB 2312, traditional characters that GB 2312 lacks, hanja, kana and any other alphabet stay boxes.
- **LANG-49 One font family for every alphabet** (issue #605, [ADR 0050](../adr/0050-one-font-family-for-every-alphabet.md)). Every Accord font object inherits (`SetFontObject`) from a family made in `Theme.SetupFonts` with `CreateFontFamily`: members `roman` (the file the object has always had), `russian` (`NotoSans-Regular.ttf`), `korean` (`NotoSansKR-Regular.ttf`), `simplifiedchinese` and `traditionalchinese` (`NotoSansSC-Regular.ttf`), all at the object's height, no flags; on a client of one of those scripts the member of its alphabet is the game's file (LANG-46). So names and texts typed by players in Cyrillic, Hangul or Han are drawn with any interface language and client, in every place that uses an Accord font object (roster, member card, notes, posts, requests, events, auctions, search, toasts, tooltips drawn by Accord, edit boxes), also in the same line as Latin text. The Latin look is unchanged: same file, size and flags, checked by measuring a Latin line in the family and in the plain file. The value of `alphabet` is a value of `Enum.FontAlphabet` when the client has that table, else the name as a string. Without `CreateFontFamily`, or when it raises an error, the objects keep their single file and no error is shown. **Whether the Forever client picks the member letter by letter is not verified**: `/accord debug` says it (line `Alphabets:`), [checklist](../checklists/issue-605-alphabets.md).

### 5.3 The script check

- **LANG-43** At login, after the fonts, Accord tests every non-Latin script: a hidden `FontString` with the font chosen for that script (§5.2) receives three sample letters (`Жж` for Cyrillic, `한글` for Hangul, `中文` for Han) and Accord reads their width (`GetStringWidth`, in the dump). A zero width, or equal to that of three non-existent characters (`U+E000`, private area), means the client does not draw them [verify on Forever how the game shows a missing character: empty or a box]. The width test holds only for the game's fonts: if the script's Noto file loads, the script is drawable (issue #605).
- **LANG-44** The result (`ns.Locales.scripts = { cyrillic = true, … }`) decides which languages are offered (LANG-32) and goes into the `/accord debug` report. The Latin languages are always offered.
- **LANG-45** With *Automatic* on a `ruRU`, `koKR` or `zhCN` client the test is done anyway: if it fails (it should not), Accord uses English and says so once in chat.
- **LANG-46 The client decides the font, not only Accord's language** (revision 2026-12-02, L10N-01). The names that come from the game (players, guilds, classes, zones, items, recipes, ranks, quests: LANG-53) are in the **client's** script even when Accord is in a Latin language. On a `ruRU`, `koKR`, `zhCN` or `zhTW` client therefore **every face** of Accord uses the game's fonts (LANG-41, `UI/Theme.lua` `SetupFonts`: the script is that of Accord's language, and if it is Latin that of the client), which also have Latin. Choice: the fallback on the game's fonts (they are those of its script), **not** adding glyphs to the files of `Media/Fonts` (Outfit, JetBrains Mono, Orbitron, OFL): the Latin files stay the published ones, with their licence. On a Latin client nothing changes.
- **LANG-47 Signs that the embedded fonts do not have** (revision 2026-12-02, L10N-02). The `cmap` of the six `.ttf` files has no `≈` (U+2248), `≤` (U+2264) and `≥` (U+2265): the texts and the code write `~`, `<=` and `>=` (for example `~12 g`, `<= 87`, the `>=` relation of the stat priority). `Tests/test_locales.lua` checks that none of the nine tables uses them. Same choice as LANG-46: the fonts are not modified.

### 5.4 The fonts for the 16 new languages

**(M34, [ADR 0054](../adr/0054-twenty-five-interface-languages-all-tables-complete.md); issue #665 point 2.)** Checked letter by letter on the files of `Media/Fonts` (the `cmap` table, `Tests/test_fonts.lua`, written out so that a reader sees what is covered):

| Script (`Locales.LANGS`) | Languages | Letters that matter | Outfit (text) | Orbitron (title) | JetBrains Mono | **Noto Sans** (bundled) | Noto Sans KR / SC |
|---|---|---|---|---|---|---|---|
| `latin` | it fr de es pt nl sv da nb fi id | Latin-1: `åäöæøéèêëïüÿß`… | yes | yes, **no `ø` `Ø`** | yes | yes | yes |
| `latinext` | pl cs ro hu tr | Latin Extended-A: `ąćęłńśźż`, `čďěňřšťůž`, `ăâîșț`, `őű`, `ğışİ` | all but `Ţţ` and **no `ȘșȚț`** (Romanian comma letters) | most missing | all but `ȘșȚț` | **yes, all** | partly |
| `cyrillic` | ru uk | Ukrainian `ї є ґ і` | no | no | no | **yes** | no (`ї є ґ` missing) |
| `greek` | el | `ά έ ή ί ό ύ ώ ϊ ϋ ΐ ΰ`, capitals | no | no | no | **yes** | no (SC lacks tonos) |
| `vietnamese` | vi | stacked diacritics `ệ ở ữ ẵ ầ` and `Ơ ơ Ư ư` | no | no | no | **yes** | no |
| `hangul`, `han` | ko, zhCN | as in §5.1 | no | no | no | no | KR, SC |
| `hant` | zhTW | traditional-only forms `說 權 廣 檢 選 單` | no | no | no | no | **no** (SC is the 6,763 of GB 2312) |
| `japanese` | ja | kana, jōyō kanji `説 駅 辻 検` | no | no | no | no | **no** (KR has the kana but not the kanji; SC has neither the shinjitai nor `ー`) |

- **LANG-42b (M34) One game font for both Chinese forms.** The game's file on a `zhTW` or `zhCN` client draws Simplified and Traditional, so *the client is of this script* compares **font groups** (`Locales.FontGroup`: `han` and `hant` are the group `chinese`, any other script its own). A `zhTW` client with Accord in Simplified Chinese still draws every face and the family members `simplifiedchinese` and `traditionalchinese` with the game's file.
- **LANG-42c (M34) Latin Extended, Greek, Vietnamese and Ukrainian use `NotoSans-Regular.ttf`.** One file, already bundled (ADR 0045), has all of them and the quotation marks `„ “ ” « » ‹ ›` that Outfit lacks in part. In these four scripts every face of Accord (text, title, numbers) is that file, exactly as under Russian (LANG-41): `Assets.scriptFonts` maps `latinext`, `greek` and `vietnamese` to the key `notoCyrillic`, and `Theme.SetupFonts` and the language probe take them like any non-Latin script. **The cost is the look:** Polish, Czech, Romanian, Hungarian and Turkish do not show Outfit and Orbitron. The alternative, Outfit for `pl cs hu tr` and Noto Sans only for Romanian and the title, was not chosen because three of the four faces still miss letters (Orbitron has no Latin Extended-A at all) and one rule is easier to test ([SPEC-10 Q363](SPEC-10-risks-open-questions.md)).
- **LANG-42d (M34) Danish and Norwegian keep Accord's fonts** with one known gap: Orbitron has no `ø` or `Ø`. Orbitron draws only the name *Azeroth Accord* (LANG-54) and the watermark of a class name from the game, never a text of a table; `Tests/test_fonts.lua` says so, and a table text drawn with the title face would be a bug.
- **LANG-42e (M34) Japanese and Traditional Chinese need their own files.** No bundled file draws them (the last two rows). `Assets.scriptFonts` already names `notoJapanese` and `notoHant`; the steps of `zhTW` (M34.2) and `jaJP` (M34.7) add `NotoSansTC-Regular.ttf` and `NotoSansJP-Regular.ttf`, subsets made by `tools/make_script_fonts.py` from the same pinned sources as the three of ADR 0045 (SIL OFL 1.1, about 2 MB each; [SPEC-10 Q362](SPEC-10-risks-open-questions.md)). **M34.2 added `NotoSansTC-Regular.ttf` (`notoHant`, 1.9 MB: the 5,401 hanzi of Big5 level 1, two of level 2 that the table writes, Latin, Cyrillic, CJK punctuation), so Traditional Chinese is drawable on any client**; **M34.7 added `NotoSansJP-Regular.ttf` (`notoJapanese`, 2.3 MB: hiragana, katakana, the 6,355 kanji of JIS X 0208 levels 1 and 2 with the 2,136 jōyō kanji, three jōyō kanji outside that set, Latin, Cyrillic, CJK punctuation), so Japanese is drawable on any client.** A `zhTW` client still draws every face with the game's file (LANG-42b, LANG-46); the family member `traditionalchinese` uses `notoHant` on the other clients.
- **LANG-42f (M34) The probe has a sample per script** (`Locales.SAMPLES`): `Łő` for `latinext`, `Ωλ` for `greek`, `ệở` for `vietnamese`, `體繁` for `hant`, `日本` for `japanese` (the kana are checked in `Tests/test_fonts.lua` against `NotoSansJP-Regular.ttf` since M34.7), next to the three of LANG-43. A script drawn with a bundled file is drawable without the width test, as in LANG-43. The `/accord debug` line lists all of them.
- **What the owner's game check after `v1.0.0` settles** (nothing is measured in the real client here): that each of the files named above is picked up by the Forever client (a new file needs a restart, not a `/reload`), that a missing letter shows as a box and not as nothing, whether Noto Sans in place of Outfit looks acceptable for the five `latinext` languages, the line height of Vietnamese (taller stacks) and of Japanese and Chinese (LANG-60), and the family's behaviour letter by letter (ADR 0050).

## 6. What is not translated

- **LANG-50** The `/accord debug` report stays in **English** (it is pasted into reports, ADR 0015 rule 2), with one more line: client language, chosen language, table in use, drawable scripts.
- **LANG-51** The **commands** (`/accord`, `/acc` and the words that follow) stay in English; the help that explains them is translated.
- **LANG-52** **Texts written by players** (notes, messages, reasons, handbook pages, announcements) are never translated (ADR 0015 rule 4).
- **LANG-53** The **names that the game gives** are not in `L`: classes (`C_CreatureInfo.GetClassInfo`, in the dump; today `Compat.Classes` and `Roster.ClassName`), races (`C_CreatureInfo.GetRaceInfo`, in the dump), zones (`GetRealZoneText`, `C_Map.GetMapInfo`, in the dump), items, recipes, ranks, factions, quests and spells. They arrive in the **client's** language, even when Accord is set to another one (SPEC-10 Q239). `LOCALIZED_CLASS_NAMES_MALE` and `LOCALIZED_CLASS_NAMES_FEMALE` **are not in the dump** [verify on Forever]; there is instead `LocalizedClassList(isFemale)` (system `Localization`), which M23.2 can use for the feminine form where a language wants it (French, German, Spanish, Portuguese, Russian).
- **LANG-54** Accord's proper names stay: *Azeroth Accord*, *Accord*, the theme names (*Nebula*, *Aurora*), the build codes (`ACB1`), the names of sets and fields.
- **LANG-55** The English quest titles taken from the generated table of M16 (SPEC-20, Q79) stay in English on a client that is neither English nor Italian: the table is English only, and the client gives the title in its language when the quest is in the log.

## 7. Longer texts, wrapping and UTF-8

- **LANG-60 Longer.** German and Russian are about 30% longer than English, French and Spanish 15–20%. **(M34, measured in M34.18 by `Tests/test_locales_layout.lua`, the sum of the mock's estimate over the texts of 36 pages, English 1.00)**: French 1.25, Greek 1.25, Spanish 1.23, German 1.18, Italian 1.16, Romanian 1.16, Portuguese 1.15, Dutch 1.15, Polish 1.13, Finnish 1.11, Indonesian 1.09, Russian 1.09, Turkish 1.09, Danish 1.08, Hungarian 1.08, Vietnamese 1.06, Czech 1.06, Swedish 1.06, Norwegian 1.06, Ukrainian 1.05, Japanese 1.04, Korean 0.91, both Chinese forms 0.72 (the estimate counts a kana or a Han letter as 12 and a Hangul letter as 12, a Latin letter as 6). The guess made before it, kept for the record (typical widths against English): Finnish, Hungarian and Greek 30–40% longer; Ukrainian as Russian (about 30%); Polish, Czech, Romanian, Turkish, Dutch and Indonesian 15–25%; Swedish, Danish and Norwegian 5–15%; Vietnamese about 10% in width but taller (stacked diacritics need about two more points of line height); Japanese and both Chinese forms 30–50% shorter in width, with a line height about 20% greater. The strict width check (LANG-61) takes each language into `WIDTH_STRICT` when its views are clean; M34.18 does the layout pass over all 25. **Line height (decided in M34.18 from the same test):** the smallest row of Accord (a frame under 60 points high) has **7 points of room** between the size of its font and its height, under every one of the 25 languages. Vietnamese needs about 2 and Japanese and Chinese about 3 (a line 20% taller on a 13-point font), so **no row, spacing or font size is changed in the code**; the test fails if a row ever has less than 4 points. What the real client draws (a mark cut at the top, a line touching the next) is checked in the game ([M34 checklist](../checklists/M34.md) step 4). **The wide buttons:** a button grows with its label and its width is only a minimum (`Widgets.Button`, UI-11), so no extra space was added; the width check measures every box that does not grow and is clean for all 25. Every Accord box with a translated text **wraps** or **shortens with the three dots and the whole text in the tooltip**; a text never leaves its box and does not overlap another. Buttons grow with the text up to a maximum, then shorten.
- **LANG-61 The width check.** M23.2 adds a check to the tests: every view is drawn under every locale, and a one-line `FontString` whose text is wider than its box, without the whole-text tooltip, is reported by language, view and key. The mock measures the width with an estimate per character (the wide CJK letters count double) [the real measurement only in the game]. The box is the `FontString`'s own width or the space between a left and a right anchor on the same frame (the mock does no layout). In M23.2 the check **reports** (one line per locale in the test result); it fails only for the tables in the test's `WIDTH_STRICT` list, where every language enters when it is translated and clean (M23.3–M23.6). A text that the client cuts with dots **and** that says itself whole in a tooltip carries the field `tipsWhenCut` and the check skips it (the field of a dropdown, the rows of the side menu, the cells of a table); the other one-line texts wrap or shorten (M23.3).
- **LANG-62 Wrapping without spaces.** Chinese has no spaces between words. Multi-line `FontString`s call `SetNonSpaceWrap(true)` (in the dump, `SimpleFontStringAPI`) under `zhCN`; Accord's helpers that split a text by hand (tooltip rows, previews) split by character when they find no spaces. Korean uses spaces and does not change.
  - *Done in M23.6:* `Locales.NonSpaceWrap()` (true for the Han script, table `Locales.NO_SPACES`) makes every `FontString` created by `Theme.NewText` call `SetNonSpaceWrap(true)`. In `Core/Normalize.lua`: `Cut(s, byte, tail)` cuts at a whole piece (UTF-8 character, colour code, `|T…|t` icon, `|H…|h…|h` link) and closes a colour left open; `WrapLines(text, columns)` splits at spaces, between two characters when one is Han (without starting a line with `，。：！？）”` nor ending it with `（“`) and inside a word longer than the row, and reopens the colour on the next line. The recruitment text uses them (`Recruit.CutWords`: a Chinese description is cut between two characters instead of disappearing) and so does the applications table.
- **LANG-63 Whole characters.** Every cut of a text (previews, byte limits of the fields on the network, the dots) cuts at a whole UTF-8 character, never in the middle (`strlenutf8` is in the dump; today the SEC reasons and the applications' messages already do it). The field limits stay **in bytes** (a Chinese or Russian character weighs 2 or 3): the counters in text boxes count bytes and say so with the same phrase in every language. A limit written **in characters** (an application's message, Q224) is counted in characters (`Normalize.Utf8Len`). Revision 2026-12-02 (UI-05, UI-06): the shared text box has the option `maxBytes`, which stops the text at the data's byte limit at a whole character (`Normalize.Cut`), instead of `SetMaxLetters` which counts letters; it is used by the fields whose data is checked with `#text` (build titles, poll question and choices, kudos note, news title and reason, security reason, group-request message). The cuts of data (diary, bank reasons, profession names) use `Normalize.Cut`.
- **LANG-66 Upper and lower case beyond ASCII** (revision 2026-12-02, L10N-03, L10N-04). `string.upper` and `string.lower` change only `A`–`Z`. `Normalize.Upper` and `Normalize.Fold` also change Latin-1, Latin Extended-A and Cyrillic (accents stay: `É` → `é`). Column titles, badges and upper-case headings use `Upper` (`ATTIVITÀ`, `ИМЯ`); every case-insensitive search uses `Fold` on the text and on the search (the Roster and the other about 50 searches and filters of the views and data). Sorting stays LANG-70.
- **LANG-64 Placeholders.** Placeholders (`%s`, `%d`) stay in the English order (already checked by `Tests/test_locales.lua`). A language that wants another order rewrites the sentence; Accord does not use numbered placeholders (`%1$s`), which Lua 5.1 does not know.
- **LANG-67 Joined sentences** (#485, 2026-12-04). Two fully translated sentences are joined only with `ns.Locales.Sentences(…)`, never with a space written in the code: it uses the key `SENTENCE_SEP` (a space; empty in Chinese, which puts no space after `。`; in Korean the space stays). Where the code closes with a full stop a text that does not have one, it uses `SENTENCE_STOP` (`%s.`; `%s。` in Chinese). Name and title, number and unit, notes in brackets keep their space.
- **LANG-65 Plurals.** Today where needed a key has a form for one (`…_ONE`, 29 keys, for example `DIGEST_JOINED_ONE`) next to the one for more. Russian has three forms (1, 2–4, 5+) and Chinese and Korean one. The existing keys stay; for Russian M23.5 adds a helper `ns.Locales.Plural(n, one, few, many)` and the `_FEW` forms only in the keys that count objects, and the rule is written in the Russian glossary. The other languages use the form as always. **Done in M23.5**: `Locales.PluralForm(n)`, `Locales.Plural(n, one, few, many)` and `Locales.PluralKey(n, oneKey, manyKey)` (the `…_FEW` key is looked up only in the table in use; without it, the form for "many" applies). The `_FEW` keys are allowed by the checks (`tools/locale_status.py`, `tools/check_addon.py`, `Tests/test_locales.lua`) when English has the corresponding `…_ONE`; where the number comes after the colon (`Events: %d`) the sentence does not change with the number and no form is needed. Sixteen keys have the `_FEW` form in Russian.

- **LANG-65b (M34) Plural rules of the 25 languages.** The code knows two rules: *two forms* (`one` for 1, the plain key for any other number) and *three forms* (`one`, `few`, `many`: `Locales.PLURAL_RULES`). The rule of each language (CLDR, integers; counts in Accord are whole numbers):

  | Rule | Languages | `one` | `few` | `many` (the plain key) |
  |---|---|---|---|---|
  | East Slavic | `ruRU`, `ukUA` | 1, 21, 31… (not 11) | 2–4, 22–24… (not 12–14) | the rest, 0, 5–20, 11–14 |
  | Polish | `plPL` | 1 only | 2–4, 22–24… (not 12–14) | the rest, 0, 5–21, 12–14 |
  | Czech | `csCZ` | 1 only | 2–4 | the rest, 0 |
  | Romanian | `roRO` | 1 only | 0 and 2–19, 102–119… | 20–101 and the like |
  | two forms | `enUS itIT frFR deDE esES ptBR nlNL svSE daDK nbNO fiFI huHU trTR elGR` | 1 | – | the rest |
  | one form | `koKR zhCN zhTW jaJP viVN idID` | the same sentence in `…_ONE` and in the plain key | – | |

  The languages with one form fill both keys with the same wording (both keep the `%d` of English, as `koKR` does for `DIGEST_JOINED_ONE` and `DIGEST_JOINED`); the checks still ask for both keys. French and Portuguese treat 0 as singular in CLDR; Accord keeps *one for 1 only* for both, as their tables were written ([SPEC-10 Q366](SPEC-10-risks-open-questions.md)). A table with three forms carries a `_FEW` key for **each** `_FEW` key the Russian table has (16 today); `tools/locale_status.py`, `tools/check_addon.py` and `Tests/test_locales.lua` count it as missing otherwise, and allow a `_FEW` key only next to an English `_ONE` (LANG-65). Where the number comes after a colon (`Events: %d`) the sentence does not change and no form is needed. The helpers `Locales.PluralForm(n, code)`, `Plural` and `PluralKey` are as in M23.5 and now read the rule of the table in use.

## 8. Sorting, numbers, dates

- **LANG-70 Sorting.** Lists sorted by name use `strcmputf8i` (global in the dump) instead of the byte comparison, so `É`, `Ж` and Han characters sort as in the game. A client without the function goes back to the `lower` comparison [verify on Forever that it sorts according to the client's language].
  - *Done in M23.6:* `Normalize.Collate(a, b)` (negative, zero, positive) and `Normalize.Less` (with bytes for ties) call `strcmputf8i` when it exists; the tables (`Widgets.Sorted`, the `DataTable`s), the roster and the lists sorted by name that before compared `lower` use them (reputation, bank, recipes, crafters, quests, guild addons, wishes, demand, orders, trials, security, composition). The lists that sort by byte to be equal on every client (keys, network, notary) do not change.
- **LANG-71 Numbers.** Today Accord writes numbers without a thousands separator and with the decimal point of the formats (`%.1f`); it stays so in every language (no number is ambiguous without separators, and a number equal for everyone compares better in a mixed guild). Gold stays in the game's form (`g`, `s`, `c` with the coin icons).
- **LANG-72 Dates and times** (revised with #489, full rule in [ui-style §9.18](ui-style.md#918-dates-and-times-issue-489-review-u-10-2026-12-03)). The day shown follows the language's order (key `DATE_FORMAT`), the time is always `HH:MM` 24-hour; fields to write and exports stay in the ISO form `YYYY-MM-DD`, the same in every language. Everything goes through `Core/Dates.lua`, never through `date()` in a view. Day names are Accord keys (`AVAIL_DAY_MON`…), never `date("%A")`, which depends on the operating system; relative times (`AGO_DAYS`, `AGO_MONTHS`) are translated sentences.

## 9. Network and sent texts

- **LANG-80** No addon message carries a translated text (LANG-04). A notice that one client makes arise on another (a toast, a notification-centre row) carries a code and its values, and the receiver writes it in **its own** language. M23.2 checks the existing modules and fixes those that send an already-made text.
- **LANG-81** The texts that a player **sends or copies by hand** are in that player's Accord language, and can be changed before sending: the ready answer to applications (Q236), the recruitment text (SPEC-16), the texts for Discord (SPEC-12), ready whispers. The recipient sees them as they were sent (SPEC-10 Q242).
- **LANG-82** The *language* fields of the guild data (the language of the public profile of M20, the language of an application of M22) stay codes and are shown with the name of the language in the language of the reader.

## 10. How translations are made

### 10.1 The first translation

- **LANG-90** Every language is born in one step (M23.3–M23.6) with **all** the keys translated, written for Accord (LANG-05), with the glossary of §10.2 alongside. The wiki says it is a **first translation** and asks speakers of the language to report errors (SPEC-10 Q241). **(M34)** The 16 new languages are the same: **a first translation, to be reviewed by native speakers**, one step each, with the same glossary and the same report. Nothing in the menu marks them (SPEC-10 Q367); the wiki page *Languages* lists them as first translations and the translation issue template asks for errors in them like in the first nine. None of the authors of M34 is a native speaker of all 16, and no table is claimed to be reviewed until a speaker says so in an issue.
- **LANG-91** A sentence identical to English (a name, a loanword like *Raid* or *Loot*) is allowed only if it is in the short list of that language in `Tests/test_locales.lua` (today a single list for Italian).

### 10.2 The glossary per language

- **LANG-92** `docs/translations/<locale>.md` (in English, like the rest of the public documentation): Accord's terms and their translation, one row per term. For game things it uses the **terms** of the game's interface in that language (as `Locale/itIT.lua` says *Banca di gilda*), taken as single names and never as copied sentences (LANG-05). For Accord's things (*Accord*, *Season roster*, *Action center*, *Handbook*) it chooses one word and keeps it.
- **LANG-92b (M34) Game terms where the game has no client.** The game's own interface exists in ten of the 25 tables (the nine of M23 and `zhTW`). For those the glossary takes the terms of that client. For the other 15 there is **no official client to follow**: the glossary uses the word players of that language say, keeps the English loanword where that is what they say (*Raid*, *Loot*, *Tank*, *Healer*, *Buff* are often kept), and records each choice in one line with its reason, so a reviewer can change one row and the table with it (LANG-95).
- **LANG-93** The glossary also says: the tone (informal or formal: informal where the game uses informal), the quotation marks (French `« … »` with spaces, German `»…«`, Spanish and Portuguese `"…"`, Russian `«…»`, Korean and Chinese those of the game), the punctuation (full-width full stops and commas in Chinese), the capitalisation of titles, the plural form (§7). **(M34)** The quotation marks of the new languages, chosen so that the face in use draws them (§5.4): Ukrainian `«…»`, Greek `«…»`, Polish `„…”`, Czech `„…“`, Romanian `„…”`, Hungarian `„…”`, Turkish `"…"`, Dutch `“…”`, Swedish `”…”`, Danish `»…«`, Norwegian `«…»`, Finnish `”…”`, Vietnamese and Indonesian `“…”`, Japanese and Traditional Chinese `「…」`; the German low quote `„` stays out of the Latin faces (LANG-40), and the five `latinext` languages that need it draw with Noto Sans. Japanese is written in the polite form (です・ます) and without spaces between words; Chinese full-width punctuation as in Simplified; Vietnamese keeps the diacritics on every vowel and writes numbers before the unit; the other new languages use the informal *you* of the game's style unless the glossary says why not. `SENTENCE_SEP` is empty in Japanese and Traditional Chinese (LANG-67), and both break lines between characters (`Locales.NO_SPACES`: `han`, `hant`, `japanese`).

### 10.3 Reports

- **LANG-94** An issue template `.github/ISSUE_TEMPLATE/translation.yml` (in English, added in M23.1) asks: the language (a menu with the eight translated languages), where it is seen (view, button or notice), the text shown, the proposed text, why (wrong, unnatural, too long, not the game's term), the Accord version. It reminds not to paste other players' names. The label is `translation` (created on GitHub in M23.2), with `needs-triage`.
- **LANG-95** A reported correction enters as a normal `fix/`: it changes the key, and the glossary if it is a term.

### 10.4 Language status

- **LANG-96** `tools/locale_status.py` (M23.2) writes for every language: keys present, keys missing, keys equal to English outside the LANG-91 list, percentage. With `--write` it updates `complete` in the `Register` row of every file (LANG-21). `tools/check_addon.py` fails if a file says `complete = true` and it is not. It also fails if an English key is never read by the code (written in full, or composed with a literal prefix or suffix), except those kept on purpose in `KEPT_UNREAD` (#478).

### 10.5 The rule of 25 tables (M34)

- **LANG-97** From the last step of M34 (the layout pass, M34.18) every step that adds, changes or removes a key does it in **all 25 tables** in the same PR; `CLAUDE.md` says so as the target now and as the rule then. **Until M34 ends** new keys are written in the nine, and a new table that already exists is brought up to date by the same step (a table missing a key stops being complete and leaves the menu, LANG-03). A new key in a language the author does not read is written as a careful first translation with the glossary open, never copied from English: a string identical to English fails the test unless it is on the language's list (LANG-91).
- **LANG-98** `tools/locale_codes.py` is the one list of the languages for the Python tools (read from `Locales.LANGS`). Until M34 ends it requires the eight tables of M23 and checks each new one once its file exists; the layout step sets `REQUIRE_ALL = True` and all 24 tables besides English are required, by `tools/check_addon.py`, by `tools/locale_status.py` and by `Tests/test_locales.lua`.
- **LANG-99** Every language step follows the brief in the [M34 roadmap](../roadmap/M34-25-languages.md#the-brief-for-a-language-step): glossary first, chunks of about 500 keys, `complete = false` until 100%, the gate of §11, one language per session and per pull request.

## 11. Checks and tests (M23.2)

`Tests/test_locales.lua` goes from two tables to **n** (nine since M23, up to 25 with M34: it takes each table whose file is in the TOC):

- every table has **exactly** the English keys (none extra; the missing ones only while `complete` is false);
- placeholders and colour, texture and link codes as in English (today's rules for Italian);
- no empty string or one ending with a space;
- the "equal to English" rule per language, with its short list (LANG-91);
- every view and the settings page are drawn under every client locale of the table of §2 without Lua errors;
- the choice: on a mock English client, `account.settings.language = "itIT"` gives Italian after a mock reload; `"auto"` on `esMX` gives `esES`, on `zhTW` gives `zhTW` once it is complete and `zhCN` before, on `nlNL`, `jaJP` or `plPL` gives English (**M34:** none of the 15 languages without a client is a client locale);
- **(M34)** the 25 codes of §2 in order, native names unique, one font plan and one probe sample per script, the plural rules of LANG-65b on a table of examples, a `_FEW` key for each of Russian's in every three-form table, the menu offering a new table only when it is complete and its script drawable, every non-Latin letter of a table in the file its script uses (`Tests/test_fonts.lua`), and every view drawn with each new table chosen on an English client;
- no read of `L` at file load (LANG-24);
- the width check (LANG-61).

`tools/check_addon.py` does the same key check for every table at packaging time.

## 12. APIs used

| API | In the dump | Use |
|---|---|---|
| `GetLocale()` | yes (`Locale`) | the client's language (§2) |
| `GetAvailableLocales`, `GetAvailableLocaleInfo` | yes (`Locale`) | which locales the client has, in the debug report (LANG-12) |
| `C_CreatureInfo.GetClassInfo`, `C_CreatureInfo.GetRaceInfo` | yes | class and race names from the client (LANG-53) |
| `LocalizedClassList(isFemale)` | yes (`Localization`) | feminine form of classes (LANG-53) |
| `LOCALIZED_CLASS_NAMES_MALE` / `_FEMALE` | **no** | [verify on Forever]; not needed if `LocalizedClassList` answers |
| `GetRealZoneText`, `C_Map.GetMapInfo` | yes | zone names from the client (LANG-53) |
| `CreateFont`, `FontString:SetFont`, `GetFont` | yes | Accord's fonts (§5) |
| `CreateFontFamily`, `CreateFontFamilyMemberInfo`, `Enum.FontAlphabet` | function and structure yes; the values of `FontAlphabet` **are not in the dump** | one family per font object, one member per alphabet (LANG-49, [ADR 0050](../adr/0050-one-font-family-for-every-alphabet.md)); the value is read from `Enum.FontAlphabet` at run time, else the name as a string [verify on Forever] |
| `STANDARD_TEXT_FONT`, `UNIT_NAME_FONT` | **no** (constants) | today's fallback (§5.2) [verify on Forever] |
| `FontString:GetStringWidth` | yes | script test (LANG-43) |
| `FontString:SetNonSpaceWrap`, `IsTruncated` | yes (`SimpleFontStringAPI`) | Chinese wrapping, cut texts (LANG-60, LANG-62) |
| `strcmputf8i`, `strlenutf8` | yes (globals) | sorting and cuts at whole characters (LANG-63, LANG-70) |
| `ReloadUI` | yes | *Reload now* (LANG-33) |
| `UpdateAddOnMemoryUsage`, `GetAddOnMemoryUsage` | yes (globals) | memory after the choice (LANG-25) |
| `GAME_LOCALE` | no (AceLocale global) | **never** set by Accord (LANG-23) |

## 13. Steps

| Step | What |
|---|---|
| M23.1 | this specification, [ADR 0039](../adr/0039-nine-interface-languages-client-language-or-account-setting.md), the issue template `translation.yml`, Q238–Q243 |
| M23.2 | `ns.Locales` (registry, map, `Pick`, `Apply`), the *Language* setting, fonts per script and the test, the empty files of the seven languages in the TOC, the tests for *n* tables, `tools/locale_status.py`, `check_addon.py`, the width check, the reads of `L` at load rewritten (Q244). The check of network texts (LANG-80) moves to M23.3 |
| M23.3 | `frFR`, `deDE` complete, with the glossaries; the check of network texts (LANG-80) |
| M23.4 | `esES`, `ptBR` complete, with the glossaries |
| M23.5 | `ruRU` complete, the glossary, the Russian plurals, the Cyrillic font under a mock `ruRU` client |
| M23.6 | `koKR`, `zhCN` complete, the glossaries, wrapping without spaces, sorting |
| M23.7 | the checklist `docs/checklists/M23.md`, the wiki page *Languages*, the READMEs, `CLAUDE.md`, memory (LANG-25), `v0.23.0`, then the full release check and `v1.0.0` |
| **M34** | **25 languages** (issue #665, [roadmap](../roadmap/M34-25-languages.md)): M34.1 this extension of the specification, ADR 0054, the framework (the list, the map and `zhTW`, plural rules, fonts per script, the Python tools, the tests); M34.2–M34.17 one language each (`zhTW`, `ukUA`, `elGR`, `viVN`, `idID`, `jaJP`, `plPL`, `csCZ`, `roRO`, `huHU`, `trTR`, `nlNL`, `svSE`, `daDK`, `nbNO`, `fiFI`), the two font files with `zhTW` and `jaJP`; M34.18 layout pass, wiki, checklist, the rule of 25 tables. No release of its own: it ends in `v1.0.0` |
