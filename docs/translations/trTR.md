# Turkish glossary (`Locale/trTR.lua`)

The first translation of Accord into Turkish (M34.12, [SPEC-27](../specs/SPEC-27-languages.md) §2 and §5.4, [ADR 0054](../adr/0054-twenty-five-interface-languages-all-tables-complete.md)). It is written for Accord: no text is copied from the game, from another addon or from a machine translation tool (LANG-05). It is a first translation, **not reviewed by a native speaker and not tried in the game** (LANG-90): report what is wrong through the translation issue template.

## Style

| Point | Rule |
|---|---|
| **Tone** | Informal, like the game's own style: the player is **sen** (*sen*, *seni*, *sana*, *-n* on a noun: *karakterlerin*), never *siz*. Buttons, menu entries and column titles are short nouns or bare imperatives (*Kaydet*, *Aç*, *Hepsini göster*); a sentence is plain and direct. One register for the whole table. |
| **Suffixes and placeholders (the rule that matters most)** | Turkish glues case endings and possessives to a word, and the vowel of the ending follows vowel harmony (*-in/-ın/-un/-ün*, *-de/-da/-te/-ta*, *-e/-a*, *-i/-ı/-u/-ü*). A placeholder holds a name or a number the table cannot see, so **never attach a suffix to `%s` or `%d`**, with or without an apostrophe (no `%s'in`, `%d'de`, `%s-i`). Rephrase with a colon or a neutral structure: `Oyuncu: %s`, `Sonuç: %d`, `"%s" adlı oyuncu`. A word that is not a placeholder takes its suffix normally. |
| **Quotes** | Plain double quotes `"…"` around a quoted text or a name inside a sentence (`"%s"`), as SPEC-27 LANG-93 says for Turkish. Commands, key names and codes (`QUIZ1`, `/accord debug`) stay as they are. |
| **Letters** | Turkish has the dotted and the dotless i, kept apart: **i / İ** and **ı / I**. Never write a plain `I` where `İ` is meant (*İstek*, *İptal*, *İtibar*), and never a dotted `i` where `ı` is meant (*Kapat*, *Sıralama*, *Açık*). The other special letters are **ğ ş ç ö ü** (and capitals Ğ Ş Ç Ö Ü). A check scans the table for words whose capital I or İ is wrong. |
| **Capitals** | Sentence case: a title, a button and a column start with a capital and the rest is lower case, except a proper name. Months and days of the week are lower case in running text but a label starts with a capital. No title case. Upper-casing follows Turkish rules (*i* → *İ*). |
| **Word order** | The order of the placeholders is that of English (LANG-64). Turkish puts the verb last: when a sentence needs another order, rewrite it so that the placeholders still come in the English order (a colon, a label or a list, never a numbered placeholder). |
| **Dash** | A long dash `—` (with spaces) between a name and an explanation; a hyphen `-` where English has one in `"%s - %s"`. |
| **Numbers** | `%d`, `%s` and the order of the placeholders are those of English. After a number the noun is **singular** (*3 üye*, *5 dakika*, not *3 üyeler*): so the `…_ONE` key and the plain key carry the same sentence. Where a sentence would need a suffix on the number, the count goes after a colon (`Yeni üyeler: %d`). |
| **Abbreviations** | `dk` minute, `sa` hour, `g` day, `ay` month, `yıl` year; `sv.` level in a column; `g` / `s` / `c` for gold / silver / copper, as in the game. Short forms only in a table, a column title or a tooltip. |
| **Dates** | `GG.AA.YYYY` is how a date is shown (`DATE_FORMAT` is `{d}.{m}.{y}`), the time is `SS:DD` (24-hour); where the player types a date or a file is written, the form is the ISO one of English (`YYYY-MM-DD`). Relative times: *şimdi*, *%d dk önce*, *%d sa önce*, *%d gün önce*, *%d ay önce*, *%d yıl önce*. The days: *Pazartesi, Salı, Çarşamba, Perşembe, Cuma, Cumartesi, Pazar*. |
| **Names of Accord** | *Azeroth Accord*, *Accord*, the themes *Nebula*, *Aurora*, `FDCP`, `MS1`, `MS2`, `OS`, `PvP`, `DKP`, `CSV`, `Discord`, `BattleTag`, `Battle.net`, `CurseForge`, `Raid-Helper`, `Wowhead`, `Ko-fi`, `NEBULA` and the build codes stay as they are (LANG-54). |
| **Length** | Turkish runs long: about 20–30% wider than English (LANG-60). The factor for buttons, chips, tabs, column titles and the rows of the side menu is **1.3** (LANG-60), and a short word is preferred to a long compound: *Kaydet* not *Ayarları kaydet*, *Seviye* not *Karakter seviyesi*. A shorter word, never a cut. |
| **Font** | `latinext`: `NotoSans-Regular.ttf` (the one bundled file, [`docs/third-party.md`](../third-party.md)) draws *ığşçöüİĞŞÇÖÜ* on any client (LANG-42c). No new font. |

## Plural forms (LANG-65)

Turkish has two forms, and the noun after a number is singular in both. The table has a `…_ONE` key for each `…_ONE` key English has and writes **the same sentence** in `…_ONE` and in the plain key (both keep the `%d` of English), and no `…_FEW`. Where English changes a verb or a pronoun with the number (*is* / *are*), the Turkish sentence is written so that it fits both.

| Form | For | Key | Example (`DIGEST_JOINED`) |
|---|---|---|---|
| one | 1 only | `…_ONE` | `1 yeni üye` |
| other | every other number | the plain key | `3 yeni üye` |

## Terms

| English | Turkish | Why |
|---|---|---|
| Guild | lonca | what Turkish players and the Turkish client say |
| Guild Master | Lonca Lideri (*LL* in a tooltip) | |
| Officer / officers | subay / subaylar | the game's word |
| Rank | rütbe | the guild rank |
| Roster | üye listesi (the view is *Liste*) | |
| Member | üye | |
| Guildmate | lonca arkadaşı | Accord's word for another member of the guild |
| Main / alt | main / alt | kept, as players say |
| Account | hesap | |
| Character | karakter | |
| Online / offline | çevrimiçi / çevrimdışı | |
| Level / item level | seviye / eşya seviyesi (`sv.` in a column) | |
| Class / race | sınıf / ırk | |
| Zone | bölge | |
| Whisper | fısıltı / fısılda | the button is *Fısılda* |
| Note / public note / officer note | not / herkese açık not / subay notu | |
| Professions / recipes | meslekler / tarifler | |
| Craft (verb) | üret; *üretim* is the act | |
| Skill | beceri | |
| Reputation | itibar | the standings: *Düşman, Soğuk, Tarafsız, Dost, Saygın, Muteber, Onurlu, Efsanevi* |
| Like / likes | beğeni | |
| Guild bank | lonca bankası | |
| Tab (of the bank) | sekme | |
| Deposit / withdrawal | yatırma / çekme | |
| Request (bank) | istek | |
| Loot | loot | players' word, kept |
| Raid | raid | players' word, kept |
| Dungeon | zindan | |
| Battleground | savaş alanı | |
| Quest | görev | |
| Talents / talent tree | yetenekler / yetenek ağacı | |
| Build | build | players' word, kept |
| Gear / equipment | ekipman | |
| Mail / mailbox | posta / posta kutusu | |
| Auction (house) | müzayede / müzayede evi | |
| Tank / healer / damage | tank / şifacı / hasar (DPS) | `tank` and `DPS` kept; *şifacı* for healer; *yakın dövüş* and *menzilli* for melee and ranged |
| Warrior, Paladin, Hunter, Rogue, Priest, Shaman, Mage, Warlock, Druid | Savaşçı, Paladin, Avcı, Düzenbaz, Rahip, Şaman, Büyücü, Warlock, Druid | Accord draws the classes from the game (LANG-53); the table writes them the same way |
| Alliance / Horde | İttifak / Horde | |
| Buff / debuff | buff / debuff | players' words, kept |
| Cooldown | bekleme süresi (*cooldown* where short) | |
| Mount / pet / toy | binek / evcil hayvan (*pet* where short) / oyuncak | |
| Season | sezon | |
| Declaration (season) | sezon bildirimi | |
| Action Center | Eylem Merkezi | |
| Notices | bildirimler | |
| Toast (the on-screen notice) | açılır bildirim | |
| Quiet hours | sessiz saatler | |
| Announcements | lonca duyuruları | |
| MOTD | günün mesajı | |
| Handbook | el kitabı | |
| Event | etkinlik | |
| Warning | uyarı | |
| Blacklist | kara liste | |
| Poll | anket | |
| Bingo / bounty | bingo / ödül avı | |
| Secret Santa | Gizli Noel Baba | |
| Rally | toplanma | |
| Sighting (rare) | görülme | |
| Legacy (guild) | miras | |
| Mentor | mentor | |
| Trial | deneme süresi | |
| Absence | yokluk | |
| Inactive | pasif | |
| Timeline | zaman çizelgesi | |
| Queue | kuyruk | |
| Public profile | herkese açık profil | |
| Application (to a guild) | başvuru | |
| Block / unblock | engelle / engeli kaldır | |
| Backup | yedek | |
| Demo | demo | |
| Settings | ayarlar | |
| Colour vision | renk görüşü | |
| Wishlist | istek listesi | |
| Shopping list | alışveriş listesi | |

## Not translated

The `/accord debug` report, the commands, what players type, the names the game gives (classes, races, zones, items, recipes), the names of Accord and its themes (see Style).

## How to check a change

```powershell
python -X utf8 tools/locale_status.py
python -X utf8 Tests/run_tests.py test_locales
```
