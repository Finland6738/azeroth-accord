# Japanese glossary (`Locale/jaJP.lua`)

The first translation of Accord into Japanese (M34.7, [SPEC-27](../specs/SPEC-27-languages.md) §2 and §5.4, [ADR 0054](../adr/0054-twenty-five-interface-languages-all-tables-complete.md)). It is written for Accord: no text is copied from the game, from other addons or from websites (LANG-05), and it is not converted word for word from English or from the Chinese tables. There is no official Japanese WoW client, so the terms are the words Japanese-speaking players say (katakana loanwords for the game's things), written from the author's general knowledge of the community and **not checked** with a native speaker ([SPEC-10 Q380](../specs/SPEC-10-risks-open-questions.md)).

## Style

| Point | Rule |
|---|---|
| **Tone** | The polite form です・ます for sentences (*保存できませんでした*, *メンバーを選んでください*); buttons, tabs, column titles and menu rows are short nouns or dictionary forms (*保存*, *開く*, *すべて表示*) with no sentence ending. Never the plain form だ・である in a message, never keigo of the very formal kind (*いたします*, *ご確認ください* only where *確認してください* would be rude). The player is not named: Japanese leaves the pronoun out (*あなた* only when a sentence would be unclear without it). |
| **Quotes** | Corner quotes `「…」` around a quoted text or the name of a button or a page inside a sentence (*「確認」を押してください*), as SPEC-27 LANG-93 says for Japanese; `『…』` only inside `「…」`. Commands, key names and codes (`QUIZ1`, `/accord debug`) stay as they are, with no quotes added. |
| **Punctuation** | Full-width marks in Japanese sentences: `、` `。` `！` `？` `：` `（）` `…`. A colon after a label is full-width (`メモ：%s`). Latin names, numbers and codes keep their half-width marks (`%d/%d`, `1-60`, `(%s)` around a name that is not Japanese). A list is separated by `、`, two words by the middle dot `・` (*レイド・ダンジョン*). Three dots in English (`...`) are one `…`. No dash `—`: the sentence is rewritten with `：` or `。`. No `≈ ≤ ≥`. |
| **Spaces** | No spaces between Japanese words. A number or a Latin name written next to Japanese takes **no** space either (*%d人*, *Accordを使うメンバー*, *Enterで保存*); the name *Azeroth Accord* keeps its own space. Lines break between any two characters (LANG-62, `Locales.NO_SPACES` has `japanese`); the text helpers of `Core/Normalize.lua` never start a line with a closing mark nor end one with an opening mark. |
| **Scripts** | Hiragana for the grammar, kanji for the common words (only the jōyō kanji, the 2,136 of the daily list, and no rare ones: the bundled font file has them all), katakana for loanwords and the game's terms. Numbers are Arabic digits. |
| **Numbers and counters** | `%d`, `%s` and the order of the placeholders are those of English (LANG-64). The counters: *%d人* (people, members), *%d件* (items, entries, results), *%d個* (things), *%d回* (times), *%d日*, *%d時間*, *%d分*, *%dか月*, *%d年*. One form for every number (LANG-65b): the `_ONE` keys say the same as the plain ones. |
| **Units** | *ゴールド* (`g`), *シルバー* (`s`), *カッパー* (`c`); *バイト* for the byte counters (a Japanese character takes 3 bytes, and the hint of a note says so). |
| **Dates** | `YYYY-MM-DD` and `HH:MM` where the player types a date, the same as English; `DATE_FORMAT` is `{y}/{m}/{d}`; the days are *月曜日 … 日曜日* (*月 火 水 木 金 土 日* in a column); a month is *1月 … 12月*. Relative times: *たった今*, *%d分前*, *%d時間前*, *%d日前*, *%dか月前*, *%d年前*. `SENTENCE_SEP` is empty and `SENTENCE_STOP` is `%s。` (LANG-67). |
| **Names of Accord** | *Azeroth Accord*, *Accord*, the themes *Nebula*, *Aurora*, *Accord*, `FDCP`, `MS1`, `MS2`, `OS`, `PvP`, `DKP`, `CSV`, `Discord`, `BattleTag`, `Battle.net`, `CurseForge`, `Raid-Helper`, `Wowhead`, `Ko-fi`, `NEBULA` and the build codes stay in Latin letters (LANG-54). The spec names *Smiter* and *Shockadin* are the players' own words. |
| **Font** | `Assets.fonts.notoJapanese` (`NotoSansJP-Regular.ttf`, [`docs/third-party.md`](../third-party.md)): the kana, the kanji of JIS X 0208 levels 1 and 2 (6,355, which hold the 2,136 jōyō kanji but three that the tool adds: *頰*, *𠮟*, *剝*) and Latin, Cyrillic and CJK punctuation. It draws the table on any client; the probe sample is `日本` (LANG-42f) and `Tests/test_fonts.lua` checks every kana and the symbols against the file. |
| **Length** | Japanese is 30–50% shorter in width than English but a line is about 20% taller (LANG-60). Buttons, chips, tabs, column titles and the rows of the side menu have **no more characters than the English text** (factor 1.0), so a katakana loanword that is longer than the English word is replaced by a shorter kanji word where one exists (*設定*, *一覧*). |

## Plural forms (LANG-65, LANG-65b)

Japanese has one form: a noun does not change with the number. The table has a `…_ONE` key for each `…_ONE` key English has and writes **the same sentence** in `…_ONE` and in the plain key (both keep the `%d` of English), and no `…_FEW`.

| Form | For | Key | Example (`DIGEST_JOINED`) |
|---|---|---|---|
| one | every number | `…_ONE` and the plain key, the same text | `新メンバー%d人` |

## Terms

| English | Japanese | Why |
|---|---|---|
| Guild | ギルド | players' word |
| Guild Master | ギルドマスター | *GM* only in a tooltip |
| Officer / officers | オフィサー | players' word; *役員* reads as a company director |
| Rank | ランク | the guild rank |
| Roster | メンバー一覧 | a page title; *ロスター* only as a technical word in a hint |
| Member | メンバー | |
| Guildmate | ギルドメンバー | Accord's word for another member of the guild |
| Main / alt | メイン / サブ | what players say (*サブキャラ* where a sentence needs it); *アルト* is understood but rare |
| Account | アカウント | |
| Character | キャラクター | *キャラ* in a short label and in a chip |
| Online / offline | オンライン / オフライン | |
| Level / item level | レベル / アイテムレベル (`iLvl` in a column) | |
| Class / race / spec | クラス / 種族 / スペック | |
| Profession | 専門技能 | the word the game's own Japanese-language material uses |
| Reputation | 評判 | the standings: *憎悪*, *敵対*, *非友好*, *中立*, *友好*, *尊敬*, *崇敬*, *崇拝* |
| Faction (game) / faction (reputation) | 陣営 / 勢力 | *陣営* for Alliance and Horde, *勢力* for the groups of the reputation tab |
| Alliance / Horde | アライアンス / ホード | |
| Guild Bank | ギルドバンク | |
| Bank tab | バンクタブ | |
| Withdraw / deposit | 引き出し / 預け入れ | |
| Gold / silver / copper | ゴールド / シルバー / カッパー (`g` `s` `c`) | |
| Loot | ルート | players' word; *戦利品* only in a long sentence |
| Raid | レイド | |
| Dungeon | ダンジョン | |
| Battleground | 戦場 | |
| Quest | クエスト | |
| Talents / talent tree | タレント / タレントツリー | |
| Build | ビルド | |
| Gear / equipment | 装備 | |
| Mail / mailbox | メール / メールボックス | |
| Auction (house) | オークション / オークションハウス | |
| Tank / healer / damage | タンク / ヒーラー / DPS | players' words; *近接* and *遠隔* for melee and ranged |
| Buff / debuff | バフ / デバフ | |
| Cooldown | クールダウン | |
| Mount / pet / toy | マウント / ペット / おもちゃ | |
| Season | シーズン | |
| Declaration (season) | シーズン宣言 | |
| Action Center | アクションセンター | |
| Notices | お知らせ | |
| Toast (the on-screen notice) | ポップアップ通知 | |
| Quiet hours | 通知オフの時間帯 | |
| Announcements | 告知 | |
| MOTD | 今日のメッセージ | |
| Handbook | ハンドブック | |
| Event | イベント | an event of the guild's schedule |
| Warning | 警告 | |
| Blacklist | ブラックリスト | |
| Poll | 投票 | |
| Bingo / bounty | ビンゴ / 懸賞 | |
| Secret Santa | シークレットサンタ | |
| Rally | 集合 | |
| Sighting (rare) | 目撃情報 | |
| Legacy (guild) | レガシー | |
| Mentor | メンター | |
| Trial | お試し期間 | a member on trial: *お試し期間中* |
| Absence | 不在 | |
| Inactive | 非アクティブ | |
| Timeline | タイムライン | |
| Queue | 待機列 | |
| Public profile | 公開プロフィール | |
| Discover (a guild) | ギルドを探す | the destination is *探す* |
| Application (to a guild) | 加入申請 | the button is *申請を送る* |
| Block / unblock | ブロック / ブロック解除 | |
| Backup | バックアップ | |
| Demo | デモ | |
| Settings | 設定 | |
| Colour vision | 色覚 | |
| Wishlist | ウィッシュリスト | |
| Shopping list | 買い物リスト | |
| Kudos | 称賛 | |
| Quiz | クイズ | |
| Sign-up / line-up / reserve | 参加登録 / 編成 / 控え | event sign-ups (M32) |
| Attendance | 出欠 | |
| Excused | 欠席連絡済み | |
| Template / repeat | テンプレート / 繰り返し | |
| Prime time | 主な活動時間帯 | |
| Order (crafting) / market | 製作依頼 / 相場 | |
| Pin (an addon) | ピン留め | |
| Tier (inactivity), talent rank | 段階 | *ランク* stays the guild rank |
| Raid lockout | レイドロックアウト | |
| Key (signing key) / revoke | キー / 無効化 | |
| Whisper | ウィスパー | |
| Search | 検索 | |
| Friends | フレンド | |
| Invite | 招待 | |
| Realm | サーバー | |
| Tabard, boss, pull, instance, check-in, addon | タバード, ボス, プル, インスタンス, チェックイン, アドオン | loanwords |

## Not translated

The `/accord debug` report, the commands, what players type, the names the game gives (classes, races, zones, items, recipes), the names of Accord and its themes (see Style).

## How to check a change

```powershell
python -X utf8 tools/locale_status.py
python -X utf8 Tests/run_tests.py test_locales
```
