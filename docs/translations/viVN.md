# Vietnamese glossary (`Locale/viVN.lua`)

The first translation of Accord into Vietnamese (M34.5, [SPEC-27](../specs/SPEC-27-languages.md) §2 and §5.4, [ADR 0054](../adr/0054-twenty-five-interface-languages-all-tables-complete.md)). It is written for Accord: no text is copied from the game, from other addons or from websites (LANG-05). **There is no official Vietnamese WoW client**, so the terms are the words Vietnamese-speaking players say, and an English loanword stays, in Latin letters and unchanged, where that is what they say (*guild*, *raid*, *loot*, *tank*, *healer*, *DPS*, *buff*, *cooldown*, *build*, *main*, *alt*, *dungeon*, *boss*, *addon*). Vietnamese has no inflection, so a loanword needs no ending and the sentence reads naturally around it. **No native speaker has read it** (LANG-90): report what is wrong with the *Translation report* issue template (`.github/ISSUE_TEMPLATE/translation.yml`); a correction changes the key, and this glossary when it is a term (LANG-95). The terms were **not checked** against any Vietnamese community source (SPEC-10 Q376).

## Style

| Point | Rule |
|---|---|
| **Tone** | Informal and friendly, like the game's own style: the player is **bạn** (*you*) and what belongs to them is *của bạn*; the sentence leaves the pronoun out wherever it reads naturally without it (*Lưu*, *Mở cài đặt*). Never *quý khách*, *ngài* or *anh/chị* (too formal, or they pick a gender), never the intimate *mày/tao*. Buttons, tabs and menu entries are short verbs or nouns (*Lưu*, *Gửi đơn*, *Hiện tất cả*); sentences are plain and direct, with *hãy* only where a request would otherwise sound like an order. Where English addresses nobody, the sentence stays impersonal. |
| **Quotes** | Curly double quotes `“…”`, as SPEC-27 LANG-93 says for Vietnamese, around a quoted text or a name inside a sentence (`“%s”`). Commands, key names and codes (`QUIZ1`, `/accord debug`) stay as they are. |
| **Diacritics** | Every vowel carries its tone mark and its modifier (*được*, *thành viên*, *nhắn riêng*); never a text written without diacritics. The tone mark sits on the vowel the modern rule gives (*hoà* is written *hòa*, *thuý* is written *thúy*). Precomposed letters (NFC) only, never a base letter followed by a combining mark. |
| **Capitals** | Sentence case: a title, a button and a column start with a capital and the rest is lower case, except a proper name (*Azeroth Accord*, *Discord*) and the names of the two factions (*Liên Minh*, *Bộ Lạc*). No title case. |
| **Spaces** | Vietnamese is written with a space between every syllable; there is no non-space wrapping (`Locales.NonSpaceWrap("viVN")` is false), so a long sentence wraps at any syllable. |
| **Dash** | A long dash `—` (with spaces) between a name and an explanation; a hyphen `-` where English has one in `"%s - %s"`. |
| **Numbers** | `%d`, `%s` and the order of the placeholders are those of English (LANG-64). **The number comes before the unit and the noun** (*3 thành viên*, *5 phút trước*), with a classifier only where the sentence would be wrong without one. A count may also come after a colon (`Thành viên mới: %d`). |
| **Abbreviations** | `phút`, `giờ`, `ngày`, `tháng`, `năm` in a relative time (see below), written in full where there is room and `ph`, `g`, `ng` only in a column; `g` / `s` / `c` for gold / silver / copper, as in the game. |
| **Dates** | `DD/MM/YYYY` is how a date is shown (`DATE_FORMAT` is `{d}/{m}/{y}`), the time is `HH:MM` (24-hour); where the player types a date or a file is written, the form is the ISO one of English (`YYYY-MM-DD`, `HH:MM`). Relative times: *vừa xong*, *%d phút trước*, *%d giờ trước*, *%d ngày trước*, *%d tháng trước*, *%d năm trước*. The days of the week are *Thứ Hai* … *Thứ Bảy* and *Chủ Nhật*. `SENTENCE_SEP` is a space and `SENTENCE_STOP` is `%s.` (LANG-67). |
| **Names of Accord** | *Azeroth Accord*, *Accord*, the themes *Nebula*, *Aurora*, *Accord*, `FDCP`, `MS1`, `MS2`, `OS`, `PvP`, `DKP`, `CSV`, `Discord`, `BattleTag`, `Battle.net`, `CurseForge`, `Raid-Helper`, `Wowhead`, `Ko-fi`, `NEBULA` and the build codes stay as they are (LANG-54). The names of the specs *Smiter* and *Shockadin* are the players' names. |
| **Font** | `Assets.fonts.notoCyrillic` (`NotoSans-Regular.ttf`, [`docs/third-party.md`](../third-party.md)) draws the Vietnamese of the table on any client (LANG-42c, §5.4): it has the stacked diacritics `ệ ở ữ ẵ ầ`, the horned letters `Ơ ơ Ư ư`, `Đ đ` and the curly quotes (`Tests/test_fonts.lua` checks them letter by letter). The line height of the stacked marks is decided in M34.18 and in the owner's check in the game. |
| **Length** | Vietnamese runs about 10% wider than English in letters (LANG-60), and the text is taller because of the stacked marks. Buttons, chips, tabs, column titles and the rows of the side menu are written with a short word first and never longer than English × 1.3. |

## Plural forms (LANG-65, LANG-65b)

Vietnamese has one form: a noun does not change with the number. The table has a `…_ONE` key for each `…_ONE` key English has and writes **the same sentence** in `…_ONE` and in the plain key (both keep the `%d` of English), and no `…_FEW`.

| Form | For | Key | Example (`DIGEST_JOINED`) |
|---|---|---|---|
| one | every number | `…_ONE` and the plain key, the same text | `%d thành viên mới` |

## Terms

| English | Vietnamese | Why |
|---|---|---|
| Guild | guild | players' word, kept and unchanged; *bang hội* is the word of the games that came from China and is not what players of WoW say |
| Guild Master | Guild Master | kept; *GM* only in a tooltip |
| Officer / officers | officer | as players say; *sĩ quan* reads as an army officer |
| Rank | cấp bậc | the guild rank |
| Roster | danh sách thành viên (*Thành viên* as a title) | |
| Member | thành viên | |
| Guildmate | người cùng guild | Accord's word for another member of the guild |
| Main / alt | main / alt | the columns say *main* and *alt*; players keep both (*nhân vật chính / phụ* where a sentence needs it) |
| Account | tài khoản | |
| Character | nhân vật | |
| Online / offline | online / offline | players' words, kept (*trực tuyến* in a long sentence) |
| Level / item level | cấp / cấp vật phẩm (`iLvl` in a column) | |
| Class | lớp | *lớp nhân vật* where it is not clear |
| Race | chủng tộc | |
| Zone | khu vực | |
| Whisper (verb, noun) | nhắn riêng / tin nhắn riêng | the button is *Nhắn riêng* |
| Note / public note / officer note | ghi chú / ghi chú công khai / ghi chú officer | |
| Professions / recipes | nghề / công thức | |
| Craft (verb) | chế tạo | |
| Skill | kỹ năng | |
| Reputation | danh tiếng | the standings: *Căm ghét, Thù địch, Không thân thiện, Trung lập, Thân thiện, Kính trọng, Tôn kính, Tôn vinh* |
| Like / likes | thích / lượt thích | the count is *lượt thích* |
| Guild bank | ngân hàng guild | |
| Tab (of the bank) | tab | |
| Deposit / withdrawal | gửi vào / rút ra | |
| Request (bank) | yêu cầu | |
| Loot | loot | players' word, kept |
| Raid | raid | kept |
| Dungeon | dungeon | players' word, kept |
| Battleground | chiến trường | |
| Quest | nhiệm vụ | |
| Talents / talent tree | talent / cây talent | players' word, kept |
| Build | build | players' word, kept |
| Gear / equipment | trang bị | |
| Mail / mailbox | thư / hòm thư | |
| Auction (house) | đấu giá / nhà đấu giá | |
| Tank / healer / damage | tank / healer / DPS | players' words; *cận chiến* and *tầm xa* for melee and ranged |
| Warrior, Paladin, Hunter, Rogue, Priest, Shaman, Mage, Warlock, Druid | Chiến binh, Paladin, Thợ săn, Sát thủ, Linh mục, Shaman, Pháp sư, Warlock, Druid | Accord draws the classes from the game (LANG-53); the glossary only fixes the words used inside sentences |
| Alliance / Horde | Liên Minh / Bộ Lạc | |
| Buff / debuff | buff / debuff | players' words |
| Cooldown | cooldown | players' word |
| Mount / pet / toy | mount / pet / đồ chơi | |
| Season | mùa | |
| Declaration (season) | khai báo mùa | |
| Action Center | Trung tâm hành động | |
| Notices | thông báo | |
| Toast (the on-screen notice) | thông báo nổi | |
| Quiet hours | giờ yên tĩnh | |
| Announcements | thông cáo | |
| MOTD | thông điệp trong ngày | |
| Handbook | cẩm nang | |
| Event | sự kiện | an event of the guild's schedule |
| Warning | cảnh báo | |
| Blacklist | danh sách đen | |
| Poll | bình chọn | |
| Bingo / bounty | bingo / tiền thưởng | |
| Secret Santa | Ông già Noel bí mật | |
| Rally | buổi tập hợp | |
| Sighting (rare) | lần phát hiện | |
| Legacy (guild) | di sản | |
| Mentor | người hướng dẫn | |
| Trial | thử việc | a member on trial: *đang thử việc* |
| Absence | vắng mặt | |
| Inactive | không hoạt động | |
| Timeline | dòng thời gian | |
| Queue | hàng chờ | |
| Public profile | hồ sơ công khai | |
| Discover (a guild) | khám phá guild | the destination is *Khám phá* |
| Application (to a guild) | đơn xin gia nhập | the button is *Gửi đơn* |
| Block / unblock | chặn / bỏ chặn | |
| Backup | sao lưu | |
| Demo | demo | |
| Settings | cài đặt | |
| Colour vision | thị giác màu sắc | |
| Wishlist | danh sách mong muốn | |
| Shopping list | danh sách mua sắm | |
| Kudos | lời khen | |
| Quiz | đố vui | |
| Sign-up / line-up / reserve | đăng ký / đội hình / dự bị | event sign-ups (M32) |
| Attendance | điểm danh | |
| Excused | có phép | |
| Template / repeat | mẫu / lặp lại | |
| Prime time | giờ vàng | |
| Faction (game) / faction (reputation) | phe / tổ chức | the two words are kept apart on purpose |
| Order (crafting) / market | đơn hàng / chợ | |
| Pin (an addon) | ghim | |
| Tier (inactivity), talent rank | bậc | *cấp bậc* stays the guild rank |
| Raid lockout | khóa raid | |
| Key (signing key) / revoke | khóa / thu hồi | |
| Tabard, boss, spec, realm, pull, instance, check-in, addon | tabard, boss, spec, realm, pull, instance, check-in, addon | loanwords kept unchanged |

## Not translated

The `/accord debug` report, the commands, what players type, the names the game gives (classes, races, zones, items, recipes), the names of Accord and its themes (see Style).

## How to check a change

```powershell
python -X utf8 tools/locale_status.py
python -X utf8 Tests/run_tests.py test_locales
```
