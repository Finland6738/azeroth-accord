# Traditional Chinese glossary (`Locale/zhTW.lua`)

The first translation of Accord into Traditional Chinese, Taiwan usage (M34.2, [SPEC-27](../specs/SPEC-27-languages.md) §2 and §5.4, [ADR 0054](../adr/0054-twenty-five-interface-languages-all-tables-complete.md)). Until it was complete a `zhTW` client read the Simplified table; since M34.2 it has a table of its own, and a `zhTW` client and the language menu (*繁體中文*) use it (LANG-11).

**How it was made, and what is not verified.** It is written for Accord: no text is copied from the game, from other addons or from websites (LANG-05). It starts from Accord's own `zhCN` table and rewrites it into Taiwan usage in two steps: the Simplified characters become Traditional ones through a fixed character table, and about 250 words and phrases are replaced by the word Taiwan says (*軟體*, *資料*, *儲存*, *視窗*, *介面*, *幹部*, *地城*, *外袍* …, see the table below); the characters that have two Traditional forms (*發/髮*, *復/複/覆*, *裡/里*, *佈/布*, *籤/簽* …) are chosen by the word they stand in. The whole result was then read once from the first key to the last. It is **not** a character-by-character conversion, but it is a first draft: the game terms are the ones of the Taiwan client as the author knows them, **not checked against a running `zhTW` client** (none is available here; [SPEC-10 Q372](../specs/SPEC-10-risks-open-questions.md)), and **no native speaker has read it** (LANG-90). Native speakers are asked to read it and to report what is wrong with the *Translation report* issue template (`.github/ISSUE_TEMPLATE/translation.yml`); a correction changes the key, and this glossary when it is a term (LANG-95).

## Style

| Point | Rule |
|---|---|
| **Tone** | *你* (never *您*), as the game does. Buttons, columns and menu entries are short (*儲存*、*申請*、*顯示全部*); sentences end with a full-width full stop. |
| **Punctuation** | Full-width marks in Chinese sentences: `，` `。` `：` `；` `？` `！` `（）` `……`. A colon before a placeholder is full-width too (`備註：%s`). Latin names, numbers and codes keep their half-width marks (`%d/%d`, `1-60`, `/accord debug`). |
| **Quotes** | Corner quotes `「…」` around a quoted text or the name of a button (*按「確認」*), as SPEC-27 LANG-93 says for Traditional Chinese; the Noto Sans TC file draws them. Commands, key names and codes (`QUIZ1`, `YYYY-MM-DD`) stay as they are. |
| **Spaces** | No spaces between Chinese words. A space separates a number or a Latin name from the Chinese around it (*%d 天*, *使用 Accord 的成員*, *按 Enter 儲存*), as the client writes it. Lines break between any two characters (LANG-62, `Locales.NO_SPACES` has `hant`); the text helpers of `Core/Normalize.lua` never start a line with a closing mark nor end one with an opening mark. |
| **Numbers** | `%d`, `%s` and the order of the placeholders are those of English (LANG-64). One form for every number (LANG-65b): the `_ONE` keys say the same as the plain ones. |
| **Units** | *金幣*, and *金* / *銀* / *銅* for gold, silver and copper in the short amounts; *分鐘*, *小時*, *天*, *個月*, *年*; *位元組* for the byte counters (a Chinese character takes 3 bytes, and the hint of a note says so). |
| **Dates** | `YYYY-MM-DD` and `HH:MM` where the player types a date, the same as English; `DATE_FORMAT` is `{y}-{m}-{d}`; the days are *星期一 … 星期日*; the chart of gold uses *1月 … 12月*. `SENTENCE_SEP` is empty and `SENTENCE_STOP` is `%s。` (LANG-67). |
| **Names of Accord** | *Azeroth Accord*, *Accord*, the themes *Nebula*, *Aurora*, *Accord*, `FDCP`, `MS1`, `MS2`, `OS`, `PvP`, `DKP`, `CSV`, `Discord`, `Battle.net`, `CurseForge`, `Raid-Helper`, `Wowhead`, `Ko-fi`, `NEBULA` and the build codes stay in Latin letters (LANG-54). The spec names *Smiter* and *Shockadin* are the players' own words. *BattleTag* is *戰網暱稱*. |
| **Font** | `Assets.fonts.notoHant` (`NotoSansTC-Regular.ttf`, Big5 level 1 and Latin, Cyrillic and CJK punctuation, [`docs/third-party.md`](../third-party.md)) draws the table on any client; a `zhTW` client uses the game's own file for every face (LANG-42b, LANG-46). |

## Terms

The first part is where Taiwan says it differently from the Simplified table; the second is what is the same, in Traditional forms.

| English | Traditional Chinese | Note |
|---|---|---|
| officer | 幹部 | the client's word (*幹部頻道* = officer chat); not *官員* or *軍官* |
| rank | 階級 | not *會階* |
| dungeon | 地城 | *副本* for an instance, *團隊副本* for a raid |
| auction house | 拍賣場 | not *拍賣行* |
| mailbox | 信箱 | the page of received requests is *收件匣* |
| calendar | 行事曆 | |
| tabard | 外袍 | the guild tabard is *公會外袍*; the emblem is *徽記* |
| healer, damage | 治療者, 傷害輸出 | the client's role names; the short labels of the group finder use *治療*, *輸出* where a count follows (*%d 治療*) |
| critical strike, haste | 致命一擊, 加速 | the stat names of the client; the others (*力量*、*敏捷*、*耐力*、*智力*、*精神*、*命中*、*防禦*、*躲閃*、*招架*、*格擋*) are the same |
| Arcane (spec) | 秘法 | the other spec names are the client's: *武器*、*狂怒*、*防護*、*神聖*、*懲戒*、*野獸控制*、*射擊*、*生存*、*刺殺*、*戰鬥*、*敏銳*、*戒律*、*暗影*、*元素*、*增強*、*恢復*、*火焰*、*冰霜*、*痛苦*、*惡魔學識*、*毀滅*、*平衡*、*野性戰鬥*、*守護* |
| main, alt | 主角, 分身 | what Taiwan players say; *主角色* in the longer sentences |
| online, offline | 線上, 離線 | |
| queue | 佇列 | |
| like (Accord's *kudos*) | 按讚 | *點讚* is the Simplified form; *讚譽* for kudos |
| community | 社群 | |
| settings | 設定 | |
| save | 儲存 | |
| open, close | 開啟, 關閉 | |
| default | 預設 | |
| message (a text), information | 訊息, 資訊 | *訊息* for a chat message or the message of the day, *資訊* for information |
| window, menu, interface | 視窗, 選單, 介面 | |
| view (a page of Accord) | 檢視 | |
| data, file, memory | 資料, 檔案, 記憶體 | |
| icon, font | 圖示, 字型 | |
| link, address (URL) | 連結, 網址 | |
| search, find | 搜尋, 尋找 | |
| create, add | 建立, 新增 | |
| copy, paste | 複製, 貼上 | |
| import, export | 匯入, 匯出 | |
| key (signing key) | 金鑰 | the officer key of the new engine |
| token | 權杖 | the account token |
| interface (API) | 介面 | |
| reply, answer | 回覆, 答覆 | |
| block (a player) | 封鎖 | in the blacklist and the applications |
| match (a name to a member) | 配對 | the Discord names in the events |
| template | 範本 | |
| list | 清單 | *名單* for people (*成員名單*, *好友名單*, *替補名單*) |
| plan | 計畫 | |
| via | 透過 | *通過* only for *passed* (the trial result) |
| guild | 公會 | |
| Guild Master | 會長 | |
| member, guildmate | 成員, 公會成員 | |
| roster (view) | 成員名單 | |
| guild bank, vault | 公會銀行, 金庫 | |
| deposit, withdrawal | 存入, 取出 | |
| raid | 團隊副本 | a raid group: *團隊* |
| battleground | 戰場 | |
| group, party | 隊伍, 小隊 | the guild group finder: *隊伍尋找器* |
| leader (of a group) | 隊長 | a raid leader: *團長* |
| boss | 首領 | |
| loot | 拾取 | the loot council is *拾取委員會* |
| roll | 擲骰 | |
| tank | 坦克 | melee / ranged damage: *近戰輸出*, *遠程輸出* |
| spec, talent | 專精, 天賦 | |
| build (talent build) | 配置 | *天賦配置* where it is not clear |
| gear set | 裝備套裝 | |
| item level | 物品等級 | short column: *裝等* |
| profession, recipe | 專業技能, 配方 | |
| craft, crafter | 製作, 製作者 | |
| trainer | 訓練師 | |
| reputation (Accord's view) | 聲譽 | the game's faction reputation is *聲望*, with the standings *仇恨 … 崇拜* |
| quest, quest log | 任務, 任務日誌 | |
| whisper | 密語 | |
| cooldown, lockout | 冷卻, 副本鎖定 | |
| Alliance, Horde | 聯盟, 部落 | |
| faction, zone, capital | 陣營, 區域, 主城 | |
| realm | 伺服器 | |
| event | 活動 | sign up / tentative / decline: *報名 / 待定 / 不來* |
| season, season roster | 賽季, 賽季名單 | |
| line-up, bench | 陣容, 替補 | |
| Action Center | 行動中心 | |
| notices, announcements | 通知, 公告 | quiet hours: *免打擾時段* |
| message of the day | 今日訊息 | |
| handbook | 手冊 | the guild's handbook: *公會手冊* |
| polls | 投票 | |
| board (buy and sell) | 告示板 | WTS / WTB: *出售 / 求購* |
| orders, wishlist, shopping list | 訂單, 願望清單, 購物清單 | |
| goals, rallies, legacy | 目標, 集結, 公會傳承 | |
| bingo, bounty | 賓果, 懸賞 | |
| quiz | 問答 | decks: *題庫* |
| Secret Santa | 神秘聖誕老人 | |
| sightings (rares) | 目擊 | rare / rare elite / world boss: *稀有 / 稀有精英 / 世界首領* |
| mentors | 導師 | |
| trial | 試用期 | |
| inactive, absence | 不活躍, 缺席 | |
| timeline | 時間線 | |
| applications | 申請 | *入會申請* where it is not clear |
| public profile | 公開資料 | |
| discover (a guild) | 了解公會 | |
| blacklist | 黑名單 | |
| guild security, label | 安全, 標籤 | |
| reload | 重新載入 | |
| pop out | 彈出 | |
| demo mode | 演示模式 | |
| What I share | 我分享的內容 | |

## Not translated

The `/accord debug` report, the commands (`/accord` and the words after it), what players type, the names the game gives (classes, races, zones, items, recipes), the names of Accord and its themes (see Style).

## How to check a change

```powershell
python -X utf8 tools/locale_status.py
python -X utf8 Tests/run_tests.py test_locales
python -X utf8 Tests/run_tests.py test_fonts
```
