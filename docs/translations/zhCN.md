# Simplified Chinese glossary (`Locale/zhCN.lua`, also for `zhTW`)

The first translation of Accord into Simplified Chinese (M23.6, [SPEC-27](../specs/SPEC-27-languages.md) §10.2, [ADR 0039](../adr/0039-nine-interface-languages-client-language-or-account-setting.md)). A Traditional Chinese (`zhTW`) client uses this table too (SPEC-27 decision 5). It is written for Accord: no text is copied from the game, from other addons or from websites (LANG-05). For the things of the game it uses the **terms** of the Simplified Chinese game client, taken as single names. It is a machine-made first draft: **native speakers are asked to read it and to report what is wrong** with the *Translation report* issue template (`.github/ISSUE_TEMPLATE/translation.yml`); a correction changes the key, and this glossary when it is a term (LANG-95).

## Style

| Point | Rule |
|---|---|
| **Tone** | *你* (never *您*), as the game does. Buttons, columns and menu entries are short (*保存*、*申请*、*显示全部*); sentences end with a full-width full stop. |
| **Punctuation** | Full-width marks in Chinese sentences: `，` `。` `：` `；` `？` `！` `（）` `……`. A colon before a placeholder is full-width too (`备注：%s`). Latin names, numbers and codes keep their half-width marks (`%d/%d`, `1-60`, `/accord debug`). |
| **Quotes** | Chinese quotes `“…”` around a quoted text or the name of a button (*按“确认”*). Commands, key names and codes (`QUIZ1`, `YYYY-MM-DD`) stay as they are. |
| **Spaces** | No spaces between Chinese words. A space separates a number or a Latin name from the Chinese around it (*%d 天*, *使用 Accord 的成员*), as the client writes it. Lines break between any two characters (SPEC-27 LANG-62): the texts of Accord that wrap call `SetNonSpaceWrap(true)` under this table, and the text helpers of `Core/Normalize.lua` never start a line with a closing mark (`，。：！？）”`) nor end one with an opening mark (`（“`). |
| **Numbers** | `%d`, `%s` and the order of the placeholders are those of English (LANG-64): where Chinese wants another order, the sentence is rewritten around them. One form for every number: the `_ONE` keys say the same as the plain ones. |
| **Units** | *金币*, and *金* / *银* / *铜* for gold, silver and copper in the short amounts; *分钟*, *小时*, *天*, *个月*, *年*; *字节* for the byte counters (a Chinese character takes 3 bytes, and the hint of a note says so). |
| **Dates** | `YYYY-MM-DD` and `HH:MM` where the player types a date, the same as English. The chart of gold uses *1月 … 12月*; its date label stays `%d %s` (day, then month) because the order of its two values is fixed [to review]. |
| **Names of Accord** | *Azeroth Accord*, *Accord*, the themes *Nebula*, *Aurora*, *Accord*, `FDCP`, `MS1`, `MS2`, `OS`, `PvP`, `DKP`, `CSV`, `Discord`, `Battle.net`, `CurseForge`, `Raid-Helper`, `Wowhead`, `Ko-fi`, `NEBULA` and the build codes stay in Latin letters (LANG-54). The spec names *Smiter* and *Shockadin* are the players' own words and stay in Latin letters. *BattleTag* is *战网昵称*. |
| **Font** | Chinese is drawn with the game's own font (SPEC-27 §5, LANG-41): Accord's Outfit, Orbitron and JetBrains Mono have no Han characters. |

## Terms

| English | Chinese | Note |
|---|---|---|
| Accord, Azeroth Accord | Accord, Azeroth Accord | name, never translated |
| guild | 公会 | |
| Guild Master | 会长 | |
| officer | 官员 | |
| rank | 会阶 | |
| member, guildmate | 成员, 公会成员 | |
| roster (view) | 成员名单 | |
| main, alt | 主角色 / 大号, 小号 | *大号* in short labels |
| guild bank, vault | 公会银行, 金库 | |
| deposit, withdrawal | 存入, 取出 | |
| raid | 团队副本 | a raid group: *团队* |
| dungeon, instance | 地下城, 副本 | |
| battleground | 战场 | |
| group, party | 队伍, 小队 | the guild group finder: *队伍查找器* |
| leader (of a group) | 队长 | |
| boss | 首领 | |
| loot | 拾取 | |
| loot council | 拾取委员会 | |
| roll | 掷骰 | |
| tank, healer, dps | 坦克, 治疗, 输出 | melee / ranged: *近战输出*, *远程输出* |
| spec | 专精 | the spec names are the client's (*武器*、*神圣*、*冰霜* …) |
| talent, talent tree | 天赋, 天赋树 | |
| build (talent build) | 配置 | *天赋配置* where it is not clear |
| gear set | 装备套装 | |
| stat priority | 属性优先级 | stats: the client's names (*力量*、*敏捷*、*爆击* …) |
| item level | 物品等级 | short column: *装等* |
| profession, recipe | 专业技能, 配方 | |
| skill (profession level) | 技能 | |
| craft, crafter | 制作, 制作者 | |
| trainer | 训练师 | |
| reputation (Accord's view) | 声誉 | the game's faction reputation is *声望*, with the standings *仇恨 … 崇拜* |
| like, kudos | 点赞, 赞誉 | |
| social index | 社交指数 | |
| quest, quest log | 任务, 任务日志 | |
| whisper | 密语 | |
| online, offline | 在线, 离线 | |
| cooldown, lockout | 冷却, 副本锁定 | |
| auction house, auction, bid | 拍卖行, 拍卖, 出价 | |
| mailbox, mail | 邮箱, 邮件 | |
| Alliance, Horde | 联盟, 部落 | |
| faction | 阵营 | |
| zone, capital | 区域, 主城 | |
| realm | 服务器 | |
| calendar, event | 日历, 活动 | sign up / tentative / decline: *报名 / 待定 / 拒绝* |
| season, season roster | 赛季, 赛季名单 | |
| line-up, bench | 阵容, 替补 | |
| Action Center | 行动中心 | |
| notices | 通知 | quiet hours: *免打扰时段* |
| announcements | 公告 | |
| message of the day | 今日信息 | |
| handbook | 手册 | the guild's handbook: *公会手册* |
| polls | 投票 | |
| board (buy and sell) | 告示板 | WTS / WTB: *出售 / 求购* |
| orders, wishlist, demand, shopping list | 订单, 心愿单, 需求, 购物清单 | |
| goals | 目标 | |
| rallies | 集结 | |
| legacy | 公会传承 | |
| bingo, bounty | 宾果, 悬赏 | |
| quiz | 问答 | decks: *题库* |
| Secret Santa | 神秘圣诞老人 | |
| sightings (rares) | 目击 | rare / rare elite / world boss: *稀有 / 稀有精英 / 世界首领* |
| mentors | 导师 | |
| trial | 试用期 | |
| inactive, absence | 不活跃, 缺席 | |
| timeline | 时间线 | |
| officer note | 官员备注 | |
| applications | 申请 | *入会申请* where it is not clear |
| public profile | 公开资料 | |
| discover (a guild) | 了解公会 | |
| blacklist | 黑名单 | |
| guild security, label | 安全, 标签 | |
| emblem, tabard | 徽记, 战袍 | |
| settings | 设置 | |
| language | 语言 | |
| reload | 重新载入 | |
| pop out | 弹出 | |
| demo mode | 演示模式 | |
| What I share | 我分享的内容 | |
