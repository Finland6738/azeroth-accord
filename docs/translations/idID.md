# Indonesian glossary (`Locale/idID.lua`)

The first translation of Accord into Indonesian (M34.6, [SPEC-27](../specs/SPEC-27-languages.md) §2 and §5.4, [ADR 0054](../adr/0054-twenty-five-interface-languages-all-tables-complete.md)). It is written for Accord: no text is copied from the game, from other addons or from websites (LANG-05). There is no official Indonesian WoW client, so the terms are the words Indonesian-speaking players say, written from the author's general knowledge of the community and **not checked** with a native speaker ([SPEC-10 Q378](../specs/SPEC-10-risks-open-questions.md)).

## Style

| Point | Rule |
|---|---|
| **Tone** | Informal and friendly, like the game's own style: the player is **kamu** (*you*) and what belongs to them is *milikmu* or *-mu* (*karaktermu*); the sentence leaves the pronoun out wherever it reads naturally without it (*Simpan*, *Buka pengaturan*). Never *Anda*, *Bapak/Ibu* or *Saudara* (too formal for a game), and never *lo/gue* or other slang. Prefer the standard word to a colloquial contraction (*tidak*, not *nggak*; *sudah*, not *udah*), because a button must read the same to every region. |
| **Quotes** | Curly double quotes `“…”`, as SPEC-27 LANG-93 says for Indonesian, around a quoted text or a name inside a sentence (`“%s”`). Commands, key names and codes (`QUIZ1`, `/accord debug`) stay as they are. |
| **Capitals** | Sentence case: a title, a button and a column start with a capital and the rest is lower case, except a proper name (*Azeroth Accord*, *Discord*) and the names of the two factions (*Aliansi*, *Horde*). No title case. |
| **Spaces and wrapping** | Latin script with spaces; `Locales.NonSpaceWrap("idID")` is false. |
| **Dash** | A long dash `—` (with spaces) between a name and an explanation; a hyphen `-` where English has one in `"%s - %s"`. |
| **Numbers** | `%d`, `%s` and the order of the placeholders are those of English (LANG-64). The number comes before the noun (*3 anggota*, *5 menit lalu*); a plural is never written by doubling the noun (*anggota*, not *anggota-anggota*), because the number or the sentence already says it. Decimal comma and thousands point are the game's own; Accord formats numbers with the game's functions. |
| **Abbreviations** | `menit`, `jam`, `hari`, `bulan`, `tahun` in a relative time; `j`, `h` only in a column; `g` / `s` / `c` for gold / silver / copper, as in the game. |
| **Dates** | `DD/MM/YYYY` is how a date is shown (`DATE_FORMAT` is `{d}/{m}/{y}`), the time is `HH:MM` (24-hour); where the player types a date or a file is written, the form is the ISO one of English (`YYYY-MM-DD`, `HH:MM`). Relative times: *baru saja*, *%d menit lalu*, *%d jam lalu*, *%d hari lalu*, *%d bulan lalu*, *%d tahun lalu*. The days of the week are *Senin*, *Selasa*, *Rabu*, *Kamis*, *Jumat*, *Sabtu*, *Minggu*. `SENTENCE_SEP` is a space and `SENTENCE_STOP` is `%s.` (LANG-67). |
| **Names of Accord** | *Azeroth Accord*, *Accord*, the themes *Nebula*, *Aurora*, *Accord*, `FDCP`, `MS1`, `MS2`, `OS`, `PvP`, `DKP`, `CSV`, `Discord`, `BattleTag`, `Battle.net`, `CurseForge`, `Raid-Helper`, `Wowhead`, `Ko-fi`, `NEBULA` and the build codes stay as they are (LANG-54). |
| **Font** | Latin script: the bundled `NotoSans-Regular.ttf` draws it on any client (LANG-42c); no new font. |
| **Length** | Indonesian runs about 10–25% wider than English (LANG-60). Buttons, chips, tabs, column titles and the rows of the side menu are written with a short word first and never longer than English × 1.3. |

## Plural forms (LANG-65, LANG-65b)

Indonesian has one form: a noun does not change with the number. The table has a `…_ONE` key for each `…_ONE` key English has and writes **the same sentence** in `…_ONE` and in the plain key (both keep the `%d` of English), and no `…_FEW`.

| Form | For | Key | Example (`DIGEST_JOINED`) |
|---|---|---|---|
| one | every number | `…_ONE` and the plain key, the same text | `%d anggota baru` |

## Terms

| English | Indonesian | Why |
|---|---|---|
| Guild | guild | players' word, kept and unchanged |
| Guild Master | Guild Master | kept; *GM* only in a tooltip |
| Officer / officers | officer | as players say; *perwira* reads as an army officer |
| Rank | peringkat | the guild rank |
| Roster | daftar anggota (*Anggota* as a title) | |
| Member | anggota | |
| Guildmate | rekan guild | Accord's word for another member of the guild |
| Main / alt | main / alt | the columns say *main* and *alt*; players keep both (*karakter utama / cadangan* where a sentence needs it) |
| Account | akun | |
| Character | karakter | |
| Online / offline | online / offline | players' words, kept |
| Level / item level | level / item level (`iLvl` in a column) | |
| Class / race / spec | kelas / ras / spec | *spec* kept |
| Profession | profesi | |
| Reputation | reputasi | the standings follow the game's English-derived words: *Benci*, *Bermusuhan*, *Tidak bersahabat*, *Netral*, *Bersahabat*, *Dihormati*, *Disegani*, *Dimuliakan* |
| Guild Bank | bank guild | |
| Bank tab | tab bank | |
| Withdraw / deposit | ambil / setor | |
| Gold / silver / copper | gold / silver / copper (`g` `s` `c`) | |
| Loot | loot | players' word, kept |
| Raid | raid | kept |
| Dungeon | dungeon | players' word, kept |
| Battleground | battleground | players' word, kept; *medan perang* only in a long sentence |
| Quest | quest | players' word, kept |
| Talents / talent tree | talent / pohon talent | players' word, kept |
| Build | build | players' word, kept |
| Gear / equipment | gear / perlengkapan | *gear* in a short label |
| Mail / mailbox | surat / kotak surat | |
| Auction (house) | lelang / balai lelang | |
| Tank / healer / damage | tank / healer / DPS | players' words; *jarak dekat* and *jarak jauh* for melee and ranged |
| Warrior, Paladin, Hunter, Rogue, Priest, Shaman, Mage, Warlock, Druid | Warrior, Paladin, Hunter, Rogue, Priest, Shaman, Mage, Warlock, Druid | Accord draws the classes from the game (LANG-53); the glossary only fixes the words used in a sentence: they stay in English |
| Alliance / Horde | Aliansi / Horde | |
| Buff / debuff | buff / debuff | players' words |
| Cooldown | cooldown | players' word |
| Mount / pet / toy | mount / pet / mainan | |
| Season | musim | |
| Declaration (season) | pernyataan musim | |
| Action Center | Pusat aksi | |
| Notices | pemberitahuan | |
| Toast (the on-screen notice) | notifikasi popup | |
| Quiet hours | jam tenang | |
| Announcements | pengumuman | |
| MOTD | pesan hari ini | |
| Handbook | buku panduan | |
| Event | acara | an event of the guild's schedule |
| Warning | peringatan | |
| Blacklist | daftar hitam | |
| Poll | polling | |
| Bingo / bounty | bingo / hadiah buruan | |
| Secret Santa | Secret Santa | kept |
| Rally | kumpul bareng | |
| Sighting (rare) | penampakan | |
| Legacy (guild) | warisan | |
| Mentor | mentor | |
| Trial | masa percobaan | a member on trial: *sedang masa percobaan* |
| Absence | absen | |
| Inactive | tidak aktif | |
| Timeline | lini masa | |
| Queue | antrean | |
| Public profile | profil publik | |
| Discover (a guild) | temukan guild | the destination is *Temukan* |
| Application (to a guild) | lamaran | the button is *Kirim lamaran* |
| Block / unblock | blokir / buka blokir | |
| Backup | cadangan | |
| Demo | demo | |
| Settings | pengaturan | |
| Colour vision | penglihatan warna | |
| Wishlist | daftar keinginan | |
| Shopping list | daftar belanja | |
| Kudos | apresiasi | |
| Quiz | kuis | |
| Sign-up / line-up / reserve | pendaftaran / susunan tim / cadangan | event sign-ups (M32) |
| Attendance | kehadiran | |
| Excused | izin | |
| Template / repeat | templat / ulangi | |
| Prime time | jam utama | |
| Faction (game) / faction (reputation) | faksi / faksi | the same word; the sentence tells them apart |
| Order (crafting) / market | pesanan / pasar | |
| Pin (an addon) | sematkan | |
| Tier (inactivity), talent rank | tingkat | *peringkat* stays the guild rank |
| Raid lockout | lockout raid | |
| Key (signing key) / revoke | kunci / cabut | |
| Tabard, boss, spec, realm, pull, instance, check-in, addon | tabard, boss, spec, realm, pull, instance, check-in, addon | loanwords kept unchanged |

## Not translated

The `/accord debug` report, the commands, what players type, the names the game gives (classes, races, zones, items, recipes), the names of Accord and its themes (see Style).

## How to check a change

```powershell
python -X utf8 tools/locale_status.py
python -X utf8 Tests/run_tests.py test_locales
```
