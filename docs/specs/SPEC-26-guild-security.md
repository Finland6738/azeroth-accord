# SPEC-26: Guild security

Specification of milestone M21 ([roadmap](../roadmap/M21-guild-security.md)): the GM and the officers receive a **passive analysis of behaviour** of the guild's characters. It serves to tell a player with little time from an alt or from a spy of a rival guild. Officers see **objective facts** and a **risk indicator**, and with these they clean the roster **by hand**. Accord **observes and suggests, never acts** ([ADR 0023](../adr/0023-officer-tools-observe-and-suggest-officer-data-stays-among-officers.md), [ADR 0037](../adr/0037-guild-security-officers-observe-compact-aggregates-never-chat-text.md)).

**The owner's decisions of 2026-12-01** are in the [roadmap](../roadmap/M21-guild-security.md#owners-decisions-2026-12-01) and are not changed here:

- only for officers, in a page of the *Officers* destination and in a column of the roster's officer view;
- a score from 0 to 100 with a green, yellow or red light, a neutral signal and the facts in a tooltip;
- the **seven signals**: sessions, stalled levels per online hour, zones, time in a group and account, number of guild chat messages (**never the text**), alternation with a member, presence during a guild raid outside the group; bank withdrawals do not count;
- retention **forever**, but only as a **compact index**, never every raw event;
- **only the officers' clients** observe and save;
- four **manual labels**: *Suspected*, *Verified*, *Legitimate*, *Malicious*;
- **transparency**: members know what officers see;
- **no trust filter**: Accord does not hide its data from new or unverified ranks;
- above all easy to use, with an accessibility review for every new view.

**Switch.** All of M21 sits behind the new `security` switch of `AzerothAccord/Core/Features.lua`, **on** from M21.6 (until M21.5 it was off). Off: the module does not start, nothing is observed or saved, the `secwatch` and `seclabel` sets are neither written nor synchronised, the page and the column are not there. M21 ships as `v0.21.0` ([ADR 0020](../adr/0020-one-version-per-milestone.md)).

**Exit criterion** (M21.6, in the game): an officer opens the *Security* page and sees, for every guild character, a score of 0–100 with its light and the facts that explain it. A character who logs in many times a week for two minutes, does not level and never leaves the capital is red. A member who raids, plays in a group with the guild and writes in chat is green. An alt declared by a member with Accord shows the link. A character marked *Verified* or *Legitimate* by an officer no longer gives the signal. A member's client saves nothing of this data, and the member can read in Accord and in the wiki what officers see.

Code names, fields and interface texts are in English (with the Italian translation in `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). Times are server times in seconds (`Compat.ServerTime()`). The choices still open are in [SPEC-10](SPEC-10-risks-open-questions.md) (Q203–Q220, risks R52–R55), each with a proposal that applies pending the answer.

## 1. Principles and limits

- **SEC-01 Observes and suggests.** The score and the labels do nothing by themselves: no expulsion, no rank or note change, no message to the character, no entry added by itself to the action queue of [SPEC-12 §4](SPEC-12-officer-tools.md#4-guided-review-and-manual-action-queue-m84). OPS-01 holds here too and its static test covers the new files.
- **SEC-02 Only the officers' clients observe.** The module starts only when the switch is on and the connected character is an officer (`Role:IsOfficer()`, [SPEC-12 §1.1](SPEC-12-officer-tools.md#11-roles)), outside the demo. A member's client records no events, keeps no sessions, counts no messages and rejects the records of the M21 sets (OFF-01). A test checks that a member's client, after a simulated week of logins, zones and chat, has nothing of M21 in the SavedVariables.
- **SEC-03 Never the chat text.** Of `CHAT_MSG_GUILD` only the sender is read (GUID, otherwise name). The text is not read, not compared, not saved and not sent. A test searches the simulated SavedVariables for the text of the messages sent.
- **SEC-04 Aggregates only.** Only counters per character and week are saved (§4), never a list of logins with the time, never the position, never the names of the zones visited (only the minutes per zone class and the index of the most frequent known zone, §3.5).
- **SEC-05 A hint, not proof.** The score says *how unusual the observed activity is*, not *who is a spy*. The texts never use *spy*, *traitor*, *cheater* or the like; the strongest wording is *Unusual activity* / *Attività insolita* (§5.3). Every tooltip ends with `A hint, not proof: check before acting.` / `Un indizio, non una prova: controlla prima di agire.`
- **SEC-06 Honest coverage.** Accord sees only what happens while at least one officer with Accord is online (§3.4). With too little observed the score is not there (grey light, §5.3), and the coverage is always shown beside the facts.
- **SEC-07 No trust filter** (decision 10). M21 does not change what a new or probationary rank receives from the other sets.
- **SEC-08 Transparency** (decision 9, changed on 2026-12-02, #417). The wiki ([Guild security](../wiki/Guild-Security.md)) tells every member what officers observe (§9); the "What I share" panel no longer has the "What officers observe" entry nor, for officers, "Guild security". The score, the facts and the labels stay officers' only.

## 2. Modules and steps

| File | Content | Step |
|---|---|---|
| `Data/SecurityZones.lua` | the zone classes built at start from the client's names (§3.5) | M21.2 |
| `Data/Security.lua` | observation: sessions, zones, levels, chat count, coverage, weekly aggregates, fold into the all-time totals (§3, §4) | M21.2 |
| `Data/SecurityCross.lua` | time in a group from the social index, account link, alternation, raid time (§3.8) | M21.3 |
| `Data/SecurityScore.lua` | score, lights, neutral case, text of the facts; labels; sets and merge of the copies (§5, §6, §7) | M21.4 |
| `UI/Security.lua` | *Security* page, roster column, member card section, tooltip (§8) | M21.5 |

The module starts at the first `ROLE_CHANGED` to officer or at an officer's login, and stops on the change to member. The events are registered only while it runs: a member's client does not even register `CHAT_MSG_GUILD` for M21.

## 3. Observation

### 3.1 Who observes and when

- Every client of a connected **officer** (or the GM) observes, with the switch on, outside the demo: an **observer**. Several officers online observe the same things: their copies are merged (§6.3).
- **All** the roster's characters are observed, officers and the GM included (Q215). A character of the same account as the observer is observed like the others.
- The observer reads the roster by itself, without depending on an open view (like the history, TL-01): it asks `C_GuildInfo.GuildRoster()` every **60 s** (`Security.POLL`, always within the 15 s limit of ROS-03) and reads at every `GUILD_ROSTER_UPDATE`, with a 2 s wait and at most one read every 20 s. An incomplete read (TL-01) changes nothing. The cost of reading 1000 rows with 300 online is about 5 ms in the M21.2 tests (to verify in the game): the interval stays 60 s, and the observation does not stop in combat (Q217).
- **What a read allocates** (#684, 2026-12-12): a read that finds nothing new builds nothing new. The rows come from `Compat.Guild.Roster()`, which gives back the unchanged ones ([SPEC-05](SPEC-05-roster-alts-contacts.md)); the index of the names is kept while the same GUIDs have the same names; the weekly rows stay decoded in memory and become strings only when somebody reads the saved ones (`Security:Peek`), at a fold, when the module stops and at `PLAYER_LOGOUT`, the only moment the game saves them. Offline, 73 members of whom 17 online (`Tests/test_roster_reads.lua`): 169 KB per read before, 14 KB after, 24 KB with three members changed. Not measured in the real client (there 273 KB per read before).

### 3.2 The sources

| Signal | Source | API | In the dump (`api.json`, build 70170) |
|---|---|---|---|
| Sessions | the roster: online or not at every read | `GetGuildRosterInfo` (field `online`), fallback `C_Club.GetMemberInfo` (`presence`) | yes (global `GetGuildRosterInfo`; `ClubMemberInfo.presence`, `ClubMemberPresence` Online = 1, Offline = 3) |
| Sessions, instantly | the system lines "has come online", "has gone offline" | `CHAT_MSG_SYSTEM` (`text`, `playerName`, `guid`) with the patterns `ERR_FRIEND_ONLINE_SS`, `ERR_FRIEND_OFFLINE_S` | the event yes; **the global strings no: [to verify]** that they exist on Forever and that the server sends the lines for guild members |
| Sessions, instantly | the presence change of a member of the guild club | `CLUB_MEMBER_PRESENCE_UPDATED` (`clubId`, `memberId`, `presence`), `C_Club.GetGuildClubId` | yes; **[to verify]** that it arrives for the guild club on Forever |
| Levels | the roster: level at every read | `GetGuildRosterInfo` (field `level`); maximum level from `GetMaxPlayerLevel` | yes |
| Zones | the roster: the zone of online characters | `GetGuildRosterInfo` (field `zone`), `ClubMemberInfo.zone` | yes; **[to verify]** what it says for a character in an instance (the instance name or the zone outside) |
| Zone classes | the client's names | `C_Map.GetMapInfo(uiMapID).name`, `GetRealZoneText(mapID)`, `GetInstanceInfo` | yes; **[to verify]** the `uiMapID` of the capitals and starting zones on Forever (§3.5) and the names of `C_Map.GetMapChildrenInfo` (its `UIMapType` enum is not in the dump) |
| Guild chat | the sender of every message | `CHAT_MSG_GUILD` (`playerName`, `guid`; the `text` is not read) | yes |
| Time in a group | the social index ([SPEC-07 §3](SPEC-07-reputation-social.md#3-social-index)) | the `coplay` records already in the archive | — (Accord data) |
| Account | Accord accounts ([ADR 0006](../adr/0006-account-token-and-always-shared-character-list.md)) and the `main:`/`alt:` notes (ACC-05) | `Accounts:GroupOf`, `Accounts:AccountKey` | — (Accord data) |
| Alternation | the starts and ends of the sessions above | — | — |
| Guild raid | the observer's raid group; the game calendar and Accord events (M10, [SPEC-14 §5](SPEC-14-calendar-raids-season.md#5-events-and-sign-ups-on-the-games-calendar-m105)) | `IsInRaid`, `GetNumGroupMembers`, `GetRaidRosterInfo`, `UnitIsInMyGuild`; `C_Calendar.GetNumDayEvents`, `GetDayEvent` (`calendarType`, `eventType`) | yes (globals `IsInRaid`, `GetRaidRosterInfo`, `UnitIsInMyGuild`; `CalendarDayEvent` has `calendarType` and `eventType`) |

`GetGuildRosterLastOnline` (in the dump, [to verify] the precision, R11) is not needed by the sessions: it gives hours, not minutes. The functions are called through `Compat`, as always.

### 3.3 The sessions

A **session** is an online period of a character. It exists as an **open** session only while the character is online (§4.1); when it closes it becomes only counters of the week.

- **SEC-10 Start.** The time of the "has come online" system line or of the presence change to *Online*, if it arrives; otherwise the first read that sees them online, minus half the interval between that read and the previous one.
- **SEC-11 End.** The time of the "has gone offline" line or of the change to *Offline*; otherwise the first read that sees them offline, minus half the interval.
- **SEC-12 Cut sessions.** A session is **cut** (`cut`) when the observer did not see one end of it: the character was already online at the observer's first read, the observer leaves while the character is online, or between the two reads around the end more than **180 s** passed (for example a long loading screen) without a system line. A cut session counts as a session and its minutes count, but its duration **does not enter** the duration histogram: a session seen for 2 minutes whose start is unknown is not a "short session". So the short-sessions signal can only underestimate, never invent.
- **SEC-13 Histogram** of the durations of complete sessions, five bins: under 2 minutes, 2–5, 5–30, 30–120, 120 and over. *Short* = under 5 minutes (the first two), *long* = 30 minutes and over.
- **A system line** counts only for a name that is in the roster: the same line arrives for a friend outside the guild, who is ignored. The pattern is built at start from the client's global string (the `%s` become a capture, the rest is escaped), never from an English text written in the code; without the global string this source switches off and the roster and the club presence remain.
- **Without system lines or club presence**, a session shorter than the read interval (60 s) may not be seen: the short-sessions signal counts fewer sessions than the real ones (never more), and the page says so (`Short logins may be missed: the game does not announce them.` / `Gli accessi brevi possono sfuggire: il gioco non li annuncia.`).
- **A `/reload` or a character change** of the observer does not close the open sessions if the next read arrives within 180 s (§4.1).

### 3.4 Coverage

The **coverage** of an observer is the number of minutes in which its module really observed: with a complete read of the roster in the last 180 s. It is counted per week (`cov` of the record, §4.2).

- What happens while **no officer** is online is not seen: logins, zones, levels, chat. A player who logs in only at night, when the officers sleep, has few observed sessions and a grey light, not green and not red.
- **SEC-14 Guild coverage** in a week = the maximum among the copies of that week (§6.3); in the score window (§5) it is the sum of the weeks. The page always says it: `Observed 31 h of the last 4 weeks (5%)` / `Osservate 31 h delle ultime 4 settimane (5%)`.
- Coverage does **not** say for how long the character was observed: for this the neutral case also looks at the sessions and observed minutes of the character (§5.3).
- The bias is declared ([SPEC-10 R54](SPEC-10-risks-open-questions.md#1-risks)): whoever plays at the same hours as the officers has more facts, whoever does not has fewer.

### 3.5 The zone classes

Four classes, built at start from the **names given by the client** (so it works in every language and no external table of names is needed):

| Class | Code | How it is recognised |
|---|---|---|
| Capital | `c` | the name of one of the six capitals: `C_Map.GetMapInfo(id).name` for the `uiMapID` of `SecurityZones.CAPITALS` (Stormwind City 1453, Ironforge 1455, Darnassus 1457, Orgrimmar 1454, Thunder Bluff 1456, Undercity 1458) |
| Starting zone | `n` | the name of one of the six starting zones: `SecurityZones.STARTING` (Dun Morogh 1426, Elwynn Forest 1429, Teldrassil 1438, Durotar 1411, Mulgore 1412, Tirisfal Glades 1420) |
| Instance | `i` | the name of an instance: `GetRealZoneText(mapID)` for every row of `GroupActivities.BASE` (dungeons and raids, M9.6, already in the code), plus the name from `GetInstanceInfo` when the observer itself is in an instance and the names of the saved instances (`GetSavedInstanceInfo`, M19) |
| Open world | `w` | every other name, and an empty name |

- The `uiMapID` are a list of **ours** of twelve numbers, not a copied table, and are **[to verify]** on Forever (M21.6): an id that does not answer is skipped and the page counts it in `/accord debug`. A fallback: if `C_Map.GetMapInfo` does not answer, `GetRealZoneText` with the ids of the maps of the same cities (Q212).
- The comparison is on the whole text of the name, after trimming the spaces at the ends. A roster name never seen is classified at first sight and remembered for the session.
- **Instances count as real play** (decision 5.3). If the roster gives the zone outside the instance instead of its name ([to verify]), those minutes end up in the open world: the zones signal underestimates, never overestimates.
- **Most frequent known zone**: for every character and week the index (1–12) of the capital or starting zone with the most minutes is kept, `0` if none; the tooltip names it with the client's name (`always in Orgrimmar`). No other zone name is saved (SEC-04).
- **Sampling**: at every complete read (every 60 s, Q217), for every online character, the minutes elapsed since the previous read or since the start of the session (at most 3) go to the class of their zone; the minutes between the last read and the end of the session go to the last class read.
- **Most frequent known zone**, computation: a majority vote on the minutes (`zt` with the weight `zq`, Q218), exact when a zone has more than half of the minutes in capital and starting zone.

### 3.6 The level bands

The **stalled levels** signal is measured **per online hour**, not per calendar day: a character who never logs in is not stalled, it is inactive, and M8 already counts that ([SPEC-12 §3](SPEC-12-officer-tools.md#3-inactivity-per-account-m83)). The hours per level are an **estimate of ours** of the pace of a normal player; no experience table is copied.

| Band | Expected online hours per level (`h`) |
|---|---|
| 1–9 | 0.25 |
| 10–19 | 0.6 |
| 20–29 | 1.2 |
| 30–39 | 2 |
| 40–49 | 3 |
| 50 – maximum − 1 | 4.5 |
| maximum level (`GetMaxPlayerLevel`, fallback 60) | signal off; its weight goes to the zones (§5.1) |

Expected levels in the window `E = H / h` (`H` = online hours observed, `h` of the band of the level at the start of the window); levels gained `G` = level at the end minus level at the start. The signal is `max(0, 1 − G / E)` only with `E ≥ 1` (enough hours to expect at least one level), otherwise 0. The bands are tuned in M21.4 with the test profiles (§5.5) and stay in one place only (`Security.BANDS`, M21.2, with `Security.Stagnation` and `Security.LevelsPerHour`; Q211).

### 3.7 Guild chat

- **SEC-15** At every `CHAT_MSG_GUILD` the sender's counter for the week grows by one. The sender is the `guid` of the message; without a GUID, the whole name looked up in the roster; if not found, the message is not counted. The event handler does not read the first argument (`text`), and the test proves it (SEC-03).
- The observer counts only what it receives while online: chat has the same coverage as the sessions (§3.4). The observer's own messages are counted like the others.
- Messages written by a character of a member with Accord are also counted: there is no difference between whoever uses the addon and whoever does not.

### 3.8 The crossed signals (M21.3)

- **Time in a group.** The minutes in a group with members of **other accounts**, from the social index window (`coplay` records, the maximum among the observers, NET-13). They are **read** when the score is computed and not recorded a second time (decision 5.4). When a week is folded (§4.4) the minutes of that week enter the all-time totals, as long as the `coplay` records exist (90 days). Time in a group exists only for members with Accord and their group companions: a member without Accord who plays only with others without Accord has 0 minutes, and the weight of this signal goes only downward (§5.1), so it does not penalise them. M21.3 counts it **per character** (the pairs of the character with characters of another account, not the whole account: a bank alt does not take the minutes of its main), with the days of the window's realm taken as UTC days (`SecurityCross:GroupWindow`, `GroupWeek`; Q219).
- **Account.** The character is in the same **proven** account (reciprocal list, ADR 0006) as another guild character: it is an alt declared by a member with Accord. A union only from a public `main:`/`alt:` note (ACC-05) counts less, because nobody verifies it (§5.1). A proven account whose other characters are all outside the guild gives no link (`SecurityCross:AccountLink`, Q219).
- **Alternation** (decision 5.6). An **alternation** is: a character A leaves and a character B enters within **120 s** (or the reverse). Every observer keeps, per character, at most **3 candidate companions** with the number of alternations and the days on which they happened. A candidate is **discarded** when the two characters are seen **online together** in a read (they cannot be the same game account), or when they are already in the same proven account. A candidate becomes a **suggestion** with at least **3 alternations on at least 2 different days** in the score window. The suggestion **lowers** the score and tells officers `Probably an alt of <Name>` / `Probabilmente un alt di <Nome>`. M21.3 confirmed the numbers (Q213) and fixed the rest (Q219): only a **seen** start and end count (never a cut end, SEC-12); a start may be up to 30 s before the other end (they are estimates at the middle of the interval); an alternation is written for **both** characters; with 3 full candidates it makes room, in order, a candidate with no alternations in the window, one seen together, one with a single alternation in the window, otherwise the new alternation is lost (`dropped`). The candidates are kept **per character, not per week** (§4.2).
- **Raid time** (decision 5.7). A **guild raid** is the time in which the observer is in a raid group with at least **10 guild members** (or at least half the group, if the group is smaller). In that time, at every read, every online guild character goes to `ri` (minutes inside the raid) if in the group, to `ro` (minutes online outside the raid) if not. A game calendar event of the guild (`calendarType` `GUILD_EVENT` with raid `eventType`) or an Accord event (`raidev`) in progress **without** an observer in the raid gives nothing: nobody sees the group (coverage, Q214). A calendar event does **not** widen the definition (Q219): with an observer in the raid the group is enough, with nobody in the raid nothing is known, and a member with no officer role reports nothing (SEC-02). The group is read from the names of the raid roster (`GetRaidRosterInfo`) and from the group read of [SPEC-07 §3.1](SPEC-07-reputation-social.md#3-social-index) (`CoPlay:GuildMembersInGroup`); if a raid slot cannot be read (a secret value, S7), in that read no minute goes to `ro`: the signal underestimates, it does not invent an absence.

## 4. The compact index

### 4.1 The open session

An open session exists only while the character is online: `{ g = GUID, b = start, cut = true if the start was not seen, z = minutes per class so far, l0 = level at the start }`, in memory. To avoid losing sessions on a `/reload`, the list of open ones is also saved in `GuildKey:Data().officer.secOpen` with the time of the last read: at start, if that time is less than 180 s ago, the sessions continue; otherwise they close as cut at that time. At closing the session becomes counters of its week (§4.2) and disappears.

### 4.2 The weekly aggregates

For every week the observer keeps a **record of its own** (set `secwatch`, §6.1) with an aggregate for every character it saw online in that week. Characters never seen online have no row.

| Field | Content |
|---|---|
| `c` | cut sessions |
| `h1`–`h5` | complete sessions by duration: under 2 min, 2–5, 5–30, 30–120, 120 and over |
| `m` | online minutes observed |
| `zc`, `zn`, `zw`, `zi` | minutes in a capital, in a starting zone, in the open world, in an instance |
| `zt` | index of the capital or starting zone with the most minutes (`0` none) |
| `g` | guild chat messages |
| `l0`, `l1` | level at the first and at the last read of the week |
| `ro`, `ri` | minutes online during a guild raid outside the group and inside |
| `zq` | the weight of the `zt` vote (minutes, Q218) |

A row is written as a string of base-36 numbers separated by commas, in the order of the table (`Security.FIELDS`; a zero is empty and trailing zeros are omitted: about 35 bytes), with the GUID as key. The **alternation companions** are not in the weekly row but in a field **per character** (`sec.alt[GUID]`, M21.3, Q219): up to 3 candidates `key,n,t,g1.g2…` separated by `;`, with the key = the GUID without `Player-`, `n` = all-time alternations, `t` = 1 if seen together, and the day numbers (base 36, days since 1970-01-01 UTC) of the last **6** alternations. So their weight does not grow with the weeks, and `n` is also the all-time datum of §4.4. The all-time totals (§4.4) are a row of the same kind in the order of `Security.LIFE`. Until M21.4 the rows are only in the officer's data (`officer.sec`, Q218). A session that crosses midnight at the end of the week is split between the two weeks (the minutes), and counts as a session in the week of its start.

### 4.3 The week

A week goes from **Monday 00:00 UTC** to Sunday 23:59 UTC and is written `YYYYWW` (ISO week). It is the same for every officer, in every time zone, and does not depend on a client function: so the copies of several officers merge under the same key. The game's weekly reset (`C_DateAndTime.GetSecondsUntilWeeklyReset`, in the dump) changes with region and server; M21.2 kept the ISO week in UTC (Q217): the game's reset changes with the region.

### 4.4 The fold into the all-time totals and the decay

- **Live window**: the current week and the **7** before it stay as weekly aggregates (8 weeks). The score uses the last **4** (§5).
- **Fold**: when a week leaves the 8, an observer **folds** it into the **all-time totals** of its characters: the copies of the week are merged (§6.3) and the numbers are added to the character's record in the `secwatch` set (`life:<n>`, §6.1). Then the week is deleted (expiry of `Store:Prune` 9 weeks after its end, the same on every client, so the summaries converge).
- **All-time totals** per character: weeks observed, first and last week, sessions (cut and complete), short and long sessions, online minutes, minutes per zone class, chat messages, highest level seen, `ro`, `ri`, minutes in a group with members (`gm`, added once at the fold by `SecurityCross:Fold`), the alternation companion with the most alternations and its number (the candidate with the highest `n` in `sec.alt`, §4.2), and the **long-term score**.
- **Decay**: the long-term score is an average that decays with a **half-life of 8 weeks**: at every folded week `L ← 0.917 · L + 0.083 · S_w`, where `S_w` is the score (§5.2) of the folded week alone. It is shown in the tooltip (`Long-term: 23`) and does not decide the light: the light belongs to the last 4 weeks. A week without observations of the character is not folded and decays nothing. M21.4 (Q220): `S_w` is the formula of §5.2 on the row of the week alone, with that week's minutes in a group, the account and the alternation at the end of the week; a week with fewer than 3 sessions or 30 minutes of the character has no `S_w` and decays nothing.
- The all-time totals stay **forever** (decision 6), even for a character who left the guild (§6.5).

### 4.5 The byte budget

- **SEC-16 Budget per character**: at most **1024 B** for a copy of everything kept about a character: the 8 weekly rows, the all-time row and the label, measured with `Config.EstimateSize`. Estimate: a weekly row about 60 B (75 with a companion), the all-time row about 80 B, a label with a reason at most 200 B: about 760 B in the full case. The M21.2 test simulates a year of weeks and checks that a character stays under the budget (the weeks beyond 8 are folded). **M21.2 measurement**: after a year of simulated weeks (two days a week with five logins of every duration, zones of every class, chat) a character weighs **574 B**; the worst case (every field as large as a whole week of minutes) is about 90 B per row and **838 B** with 8 weeks and the all-time totals, without a label. **M21.3 measurement**: the alternation candidates weigh about 50 B with one companion (about 625 B for the character of the simulated year) and at most **150 B** with 3 full companions: the worst case without a label becomes **988 B**, under the budget. With a full label (*Malicious* with 120 B of reason) the impossible worst case (every field full together) exceeds it; M21.4 measures the label with the records (Q219).
- **Copies**: for every closed week at most **3 copies** from different observers are kept (§6.3), so a character weighs at most about 2.2 KB in all; the current week keeps every observer's copy (Q220).
- **M21.4 measurement** (`Tests/test_security_score.lua`): a *Malicious* label with 120 B of reason weighs **242 B** as a record; a character with 4 weeks and that label weighs **439 B**; the impossible worst case (every field full together) reaches **1230 B** with the label (988 B without): the 1024 B budget holds for the plausible case, and is accepted (Q220).
- **A guild**: 300 characters active per week, 3 copies, 8 weeks: about 450 KB of aggregates, plus about 25 KB of all-time totals for 300 characters (which grow only with new characters, not with time). Only the officers' clients keep them. The measurement goes in [SPEC-10 R6](SPEC-10-risks-open-questions.md#1-risks) with M21.4.
- **A part** of a `secwatch` record stays under the 8192 B estimated like the other officer sets: a weekly record has at most **8 parts** (about 1000 active characters; with the fuller rows of M21.4, 947 fit); beyond that, the characters with the fewest minutes are left out and counted (`dropped`, `/accord debug`). A `life:<n>` record beyond 8192 B leaves out the characters seen for the longest time (the oldest `lw`), counted too (Q220).

## 5. The score

### 5.1 The signals and the weights

It is computed on the **window** of the last 4 weeks (the current one and the 3 before), with the merged rows of §6.3. Every signal that **raises** is worth from 0 to 1 and is multiplied by its weight; the sum of the weights that raise is 100. The signals that **lower** subtract points.

| Signal | Direction | Weight | Value |
|---|---|---|---|
| Short sessions | raises | 35 | with at least 3 complete sessions: `(short / complete) · min(1, short / 6) · f`, `f` = 1 with no long sessions, 0.5 with one, 0 with two or more |
| Stalled levels per online hour | raises | 15 (0 at maximum level) | §3.6 |
| Stalled zones | raises | 25 (40 at maximum level) | with at least 30 minutes observed: share of the minutes in a capital and starting zone; the minutes in a starting zone count only if in the window the character gained no levels |
| Silence in guild chat | raises | 15 | with at least 3 sessions (complete or cut): `max(0, 1 − messages / sessions)` |
| Online during a guild raid, outside the group | raises | 10 | with at least 30 minutes of `ro`: `min(1, ro / 90)`, times 0.25 if it also has `ri` minutes |
| Time in a group with members of other accounts | lowers | up to 40 | 1 point per 15 minutes in the window |
| Alt declared by a member with Accord | lowers | 60 (25 if joined only by a note) | §3.8 |
| Alternation with a member (suggestion) | lowers | 30 | §3.8 |
| Minutes inside a guild raid | lowers | up to 20 | 1 point per 30 minutes of `ri` |

### 5.2 The formula

`S = clamp(round(Σ weight · value of the raising signals − Σ points of the lowering signals), 0, 100)`.

Examples (to be tested in M21.4 as profiles, §5.5):

- 14 logins of 2 and a half minutes in 4 weeks, no levels, always in a capital, no messages, level 30: sessions 35, zones 25, chat 15; stalled levels are worth 0, because 0.6 online hours are not enough to expect a level at that band (`E` = 0.3 < 1): **75, red**. The same at level 1 (`E` = 2.3): 90. At maximum level: `35 + 40 + 15` = 90.
- A raider at maximum level: no short sessions, 15% of the time in a capital (6), writes in chat (0), 10 hours in a group (−40), 6 hours in raids (−12): **0, green**.
- A casual player at level 25: 12 sessions of 40–90 minutes, 3 levels in 12 hours (`E = 10`, 0.7 · 15 = 10.5), 20% in a capital (5), silent (15): **31, green**.
- A bank character of a member with Accord: like the first example, 90 − 60 = **30, green**. The same character without Accord but with 4 alternations in 3 days with their member: 90 − 30 = **60, yellow**, with `Probably an alt of <Name>`. With neither: **red**, and it is a false positive that the *Legitimate* label closes ([SPEC-10 R52](SPEC-10-risks-open-questions.md#1-risks)).

Weights and thresholds are in one place only (`SecurityScore.WEIGHTS`, `SecurityScore.LIGHTS`) and are tuned in M21.4 (Q205). **M21.4** tested them with the profiles of §5.5 on the merged rows of 4 weeks (`Tests/test_security_score.lua`) and keeps them **unchanged** (Q220): spy alt **74, red** (35 + 24.3 zones + 15 chat; the test coverage is 20 h, and with 8 h it is grey), raider **0, green**, casual **31, green**, bank character with Accord **30, green** (90 − 60), undeclared alt **60, yellow** with `Probably an alt of <Name>` (90 − 30), the same with no link and no alternation **90, red** (the R52 false positive that a label closes).

### 5.3 The lights and the neutral case

| Light | Score | Word (EN / IT) | Shape |
|---|---|---|---|
| green | 0–39 | `Usual activity` / `Attività consueta` | filled circle |
| yellow | 40–64 | `Worth a look` / `Da guardare` | triangle |
| red | 65–100 | `Unusual activity` / `Attività insolita` | octagon |
| grey | none | `Not enough data` / `Dati insufficienti` | empty circle |

- **SEC-17 Neutral case.** The light is grey, **without a number**, when in the window: the character has fewer than **3 sessions** observed (complete or cut) **or** fewer than **30 minutes** observed, **or** the guild coverage is under **10 hours**. The tooltip says why (`Seen online 1 time in the last 4 weeks.` / `Officers observed 6 h in the last 4 weeks.`) and the long-term score, if there is one.
- A character **never seen online** in the window has the grey light with `Not seen online` / `Non visto online`: inactivity is M8's, and the page points to the *Inactive* page.
- **The word always accompanies the light**, and the shape changes with the light (decision 11): the light is never read from colour alone, even in the colour modes ([ui-style](ui-style.md)). The icons chosen in M21.5 ([ui-icons](ui-icons.md), Q222): `fiber_manual_record` (green), `warning` (yellow), `report` (red), `radio_button_unchecked` (grey), `check` (*Cleared*), `dangerous` (*Malicious*); the page and the card have `security`.
- **No word** says *spy* or *suspect*: *Suspected* is only a label put by an officer (§7), never a result of the computation.

### 5.4 The facts

The tooltip (and the member card section) states the facts of the window, always with the coverage. Rows without data are omitted.

```
Unusual activity · 75/100
Last 4 weeks, observed by officers for 31 h (5%):
14 logins · average 2m 30s · 11 under 5 minutes · 0 over 30 minutes
Online 0.6 h · level 30 → 30 · 0 levels per online hour
Zones: 96% in a capital, always in Orgrimmar · 0% in instances
Grouped with members: 0 min
Guild chat: 0 messages
Online during a guild raid, not in it: 75 min
Probably an alt of <Name> (4 alternations on 3 days)
Account: no known link
Long-term: 64 · first seen in week 2026-49
Label: Suspected · by <officer>, 2026-12-10
A hint, not proof: check before acting.
```

The facts of decision 4 are all there: logins, average duration, levels gained and per online hour, zones, online hours, minutes in a group, chat messages, time online during a raid outside the group, the member with whom it alternates. The text is in the interface language; the numbers with `Locale` as elsewhere.

### 5.5 Test profiles

M21.4 tests the computation with five invented 4-week profiles, in `Tests/test_security_score.lua`: a **casual** (green), a **raider** (green), a **bank character** with the Accord account (green), a **spy alt** (red), an **undeclared alt** of a member who alternates with it (yellow, with the companion). Plus two edge cases: a character with 2 sessions (grey) and a *Legitimate* one (no signal).

## 6. Officer-only sets and synchronisation

### 6.1 The sets

M21 adds two sets to `Store.SETS` (at the end of `Store.SET_ORDER`), both **restricted** with `officerTool = true`, with the rules of [SPEC-12 §1.2](SPEC-12-officer-tools.md#12-officers-only-sets) (OFF-01…OFF-03), of the transport (OFF-04, OFF-05) and of the unproven channel (OFF-07…OFF-09).

| Set | Id | Content | Author admitted | `maxBytes` | Retention |
|---|---|---|---|---|---|
| `secwatch` | `w:<observer GUID>:<YYYYWW>:<p>` (`p` = 1–8) | the aggregates of a week seen by an observer (§4.2), with `cov` | the observer itself, an officer | 8192 | 9 weeks after the end of the week |
| `secwatch` | `life:<n>`, `n` = `Hash.Fast(GUID) % 16` | the all-time totals of the characters of group `n` (§4.4), with `upto` = the last folded week | an officer | 8192 | none: forever |
| `seclabel` | `<character GUID>` | the label (§7) | an officer | 512 | a removed label (`l = ""`) expires after 60 days; the others forever |

The shape of the records (M21.4, `Data/SecurityScore.lua`): a part of the week is `{ o = observer, wk = YYYYWW, p, cov = minutes, r = { [GUID] = row }, a = { [GUID] = alternation candidates } }`, with `a` only in the current week (the candidates are per character, §4.2); an all-time record is `{ n, upto, r = { [GUID] = all-time row } }`. The author of a part must be its observer (`o`); a label is `{ l, r = reason }`. Until M21.4 the fold went into `officer.sec.life`; now it goes into the `life:<n>` records and `officer.sec.life` remains only as a fallback without the sets (the function was never turned on in a published version: no migration).

- **SEC-20** A `life:<n>` record has `rev` = `upto` as a number (`YYYYWW`): the most recent fold always wins; two officers who fold the same week give the same `rev` and the most recent `time` wins (the usual rule). Whoever folds first reads the record they have and folds only the weeks after `upto`.
- **SEC-21** The M21 sets do not enter the `HELLO`/`BHELLO` summary, neither in `s` nor in `m` of `OHELLO`: a set that an already released client does not know never enters an existing summary type ([SPEC-02 §4](SPEC-02-network-protocol.md#4-synchronisation)). They have a **summary of their own** (§6.2), never `"extra"` nor another existing type.
- **SEC-22** A member's client rejects them from anyone (OFF-01); an officer accepts them only from an officer sender in their own roster (OFF-02, `authorAny`); they travel only on `OFFICER` or by whisper to an officer (OFF-04, OFF-05) and stay on this computer until the channel is proven (OFF-07). A client without M21 ignores them.

### 6.2 The `sc` summary

A new **`sc`** field of `OHELLO`, per **group** like `m` ([SPEC-12 §1.5](SPEC-12-officer-tools.md#15-synchronisation-between-officers)):

| Group | Content | Groups at most |
|---|---|---|
| `secwatch:<YYYYWW>` | the weekly records of that week | 9 |
| `seclife:<n>` | the `life:<n>` record | 16 |
| `seclabel:<n>`, `n` = `Hash.Fast(GUID) % 8` | the labels | 8 |

Every group is an 11-byte entry like those of `m`: at most 33 entries, about 360 B. The designated officer's whisper answer, the 2.5 KB pieces and the `O|<sender>` queue are those of SPEC-12 §1.5. An `OHELLO` without `sc` (a client without M21) never receives records of these sets.

- **Publication**: an observer with the proven channel sends the record of the current week at most **once every 60 minutes** and on exit, only if it changed (the record grows at every read and is resent whole, like the history); a closed week once; a fold and a label after the usual 5 s. M21.4: the record is written after every complete read of the roster, but the current week at most once every 60 minutes and only in the changed parts; a closed week when it differs from what is already written; on exit (`PLAYER_LOGOUT`) the current week is written anyway and reaches the others with the next summary. Before the channel is proven the records stay on this computer (OFF-07) and go out with the comparison of `sc` (OFF-09).

### 6.3 Merging the observations of several officers

Several officers online together observe the same sessions: their copies **are not added**.

- **SEC-23 One copy wins per character and week**: the one with the most observed minutes of the character (`m`); on a tie the copy with more coverage (`cov`); then the one with the smallest hash of the observer's GUID. All the character's fields (sessions, zones, chat, levels, raid, companions) come from that copy, so they stay consistent with each other. Same records, same result on every client.
- **Guild coverage** in a week: the highest `cov` among the copies (SEC-14).
- **SEC-24 At most 3 copies per week**: a client keeps the 3 weekly records with the highest `cov` (on a tie the smallest observer hash) and discards the others, even on receipt. The rule is the same on every client, so the summaries converge. A copy with little coverage counts little anyway. **M21.4** (Q220): the rule holds for **closed** weeks; the current week keeps every observer's copy, because its `cov` grows on every client at different times and the rule made the others' copies be discarded in turn at every write (measurement: 579 B/min per officer and about 700 copies discarded in 6 hours, against 56 B/min without). The merge still counts at most 3 copies of each week. A copy not kept on receipt is not an error of the sender.
- **The alternation companions** (M21.4, Q220): every observer sends theirs in the `a` field of the current week; per character and companion the copy with the most alternations in the window wins, and a companion seen *online together* by any observer is discarded (proof that it is not the same game account).
- **The limit of the merge**: two officers who observed two different halves of the same week do not give a whole week; the longer half wins. Separate days per copy would cost seven times the bytes; the coverage shown makes it visible (R54, Q208).

### 6.4 A demoted officer

Like OFF-10 ([SPEC-12 §1.6](SPEC-12-officer-tools.md#16-a-demoted-officer)): when no character of the account in the guild is an officer any more, the client deletes the `secwatch` and `seclabel` records, the open sessions (`secOpen`) and the data in memory, and stops observing. It keeps nothing, not even the all-time totals: the save file could be read outside the game. If promoted again, the 8 weeks, the all-time totals and the labels come back to them from the other officers with synchronisation (Q209).

### 6.5 A character who leaves, returns or changes name

- **Leaves**: no new weeks; their weekly rows expire like the others and the fold carries them into the all-time totals; the totals and the label stay **forever** (decision 6, like the extended notes of former members). The page shows them only with the `Former members` filter, with `left on <date>` from the history (`gone`, SPEC-12 §2.1).
- **Returns** with the same GUID: the history continues (totals, label, long term) and the tooltip says `Back in the guild since <date>`. A *Malicious* label from before is seen at once.
- **Changes name** (same GUID): nothing changes, the page shows the current name. A recreated character has a new GUID and starts from zero (Q210).

## 7. The labels

| Label (Italian) | Name in the interface (EN) | Meaning | Effect |
|---|---|---|---|
| Sospetto | `Suspected` | an officer wants the others to keep an eye on them | the score stays the computed one; the row has the label and the `Suspected` filter finds it; no other consequence |
| Verificato | `Verified` | an officer has checked who it is (for example a known alt of a member, a trusted friend) | **excludes from the signal**: the light becomes `Cleared` / `Verificato` (shape: tick, neutral colour), the score is shown dimmed only in the tooltip |
| Lecito | `Legitimate` | the activity is unusual but has an explanation (a bank character, a player with little time) | **excludes from the signal**, like *Verified*, with the word `Cleared` |
| Meschino | `Malicious` | **confirmed hostile**: an officer has checked and the character acts against the guild (for example passes information to a rival guild, scams members) | the light **stays red** whatever the score, with the word `Malicious` / `Meschino` in place of that of the light; the label is seen by **every officer** on the page, in the column and in the member card, even after a departure and a return; **no** automatic action (SEC-01) |

- **SEC-25** Only an officer sets, changes or removes a label, from the page and from the member card (M21.5). A label keeps **who** set it (the record's author) and **when** (`time`); it is always shown so (`by <officer>, <date>`; an author no longer in the roster is `a former officer`). The most recent write (`rev`) wins, like the extended notes.
- **Reason**: optional, at most 120 bytes (text cleaned like the extended notes, ONT-02), **mandatory for *Malicious***: a serious accusation must say why. The reason is seen by officers in the tooltip.
- **Removing** a label writes `l = ""` (a new revision, so it reaches everyone), which expires after 60 days.
- A label holds for the **character**, not for the account: an alt does not inherit it. The member card does show the labels of the account's other characters.
- A label does not enter the exports (EXP-01 holds for M21 too: no scores, no facts, no labels).

## 8. The views (M21.5)

### 8.1 The *Security* page

Name: **Security** / **Sicurezza** (not *Audit*: it says what it is for, Q203). A page of the *Officers* destination, after *Timeline*, visible only to an officer (and in the demo).

- At the top: the coverage of the last 4 weeks, the state of the officer channel (`Officer channel: working` / `no message seen yet`, like SPEC-12 §1.4) and the sentence `A hint, not proof: check before acting.`
- A sortable **table**, one row per guild character: character (class colour), main or account (`Accounts:MainOf`), light with word and score, logins and average duration in the window, levels per online hour, share in a capital and starting zone, chat messages, the character's coverage (observed minutes), label. Default order: score descending, the greys at the bottom, the excluded (*Verified*, *Legitimate*) after the greys.
- **Filters**: light (`All`, `Unusual`, `Worth a look`, `Usual`, `Not enough data`), label (`Any`, `No label`, each of the four), `Show cleared` (off), `Former members` (off).
- A left click on a row opens the member card; a right click a menu with `Set label…`, `Clear label`, `Open member card`, `Whisper`, `Invite` ([ui-style §9.17](ui-style.md#917-clicks-on-table-rows-issue-487-review-u-06-2026-12-03), #487).
- **Empty state**: before enough coverage the page says `Accord is still observing. Scores appear after about 10 hours of officer time online.` / `Accord sta ancora osservando. I punteggi compaiono dopo circa 10 ore di ufficiali online.`; with the module off (a member, the demo without data) it is not there.

### 8.2 The roster column

In the roster's officer view a **Security** / **Sicurezza** column, narrow: the light icon and the score (or the icon alone for grey, *Cleared*, *Malicious*), sortable, with the facts tooltip (§5.4). Seen only by an officer, like the other officer columns.

### 8.3 The member card

A **Security** section for officers only: the facts of §5.4 for the character, below the short rows of the account's other characters, and the label commands.

### 8.4 Accessibility

Every new view has its own review (decision 11), with the rules of [ui-style](ui-style.md) and of SPEC-25 §11: the light always with the shape, the number and the word, never colour alone; contrast of texts and icons in the three themes and in the colour modes; the character size chosen by the player; everything that is in the tooltip also in the member card (which opens with the keyboard); small screens: the less important columns (zones, chat) hide before the name and the light; clear empty states.

## 9. Transparency

The wiki ([Guild security](../wiki/Guild-Security.md)) tells **every member** (the "What I share" panel no longer says it: the owner removed the `secobs` entry and, for officers, `security` on 2026-12-02, #417; the wiki no longer has the Privacy and data page, removed on 2026-12-02):

> **What officers observe.** When an officer with Accord is online, their Accord notes when your characters come online and go offline, the kind of zone they are in, their level, and how many messages they write in guild chat, **never the text**. It also uses your group time with guildmates and your declared alts. From these, officers get a hint about unusual activity, which stays with them and is never shown to members. Accord never kicks anyone or changes ranks: officers decide by hand.

The same notice in Italian (the Italian-locale text):

> **Che cosa osservano gli ufficiali.** Quando un ufficiale con Accord è online, il suo Accord registra quando i tuoi personaggi entrano ed escono, il tipo di zona in cui sono, il loro livello e quanti messaggi scrivono nella chat di gilda, **mai il testo**. Usa anche il tempo in gruppo con i compagni di gilda e i tuoi alt dichiarati. Da questo gli ufficiali ricevono un indizio sull'attività insolita, che resta a loro e non si mostra mai ai membri. Accord non espelle nessuno e non cambia i gradi: decidono gli ufficiali, a mano.

- The member saves and sends nothing of this (SEC-02): there is nothing to switch off and no row in the panel.
- The notice is **only in the wiki** (plus the release text), never in the login summary nor shown once only (Q215 does not want security lines in the summary).

## 10. Traffic and space

- **Space** (§4.5): budget of 1024 B per character per copy, at most 3 copies per week, all-time totals that grow only with new characters. An open session lives only while the character is online, in `secOpen` (which survives a `/reload`).
- **Traffic** (measured in M21.4 in `Tests/test_sync_sim.lua`, scenario of SPEC-12 §1.5 with 5 officers): **budget** of **100 B/min on average per officer** for the M21 sets, on top of the 150 B/min of the M8 tools; the busiest client stays within the 2 KB/min of SPEC-02 §4; no M21 record on `GUILD` or by whisper to a member (the simulator checks it on every message); a member receives nothing. Estimate: a weekly record of 150 active characters is about 10 KB before codec compression, sent at most once an hour: about 170 B/min before compression, around 60–80 B/min after. If the measurement exceeds the budget, the current week is sent every 2 hours. **M21.4 measurement**: 5 officers observing the same 150 characters for 6 hours, with the week growing every 10 minutes and 5 labels, send **56 B/min on average per officer** for M21 (the `REC` of `secwatch` and `seclabel` plus the `sc` field, counted before compression); the busiest client sends 106 B/min in all; no M21 record on `GUILD` or to the member, who keeps nothing; every officer keeps the same copies and the 5 labels. The current week stays at once an hour.
- **A new officer** receives the 8 weeks (at most 3 copies each), the 16 all-time records and the labels, in pieces, with the transfer limit of SPEC-12 §1.5 if needed.

## 11. Demo, diagnostics, tests

- **Demo** (M7.4): the invented guild receives 8 weeks of invented aggregates from two invented officers, the five profiles of §5.5, one label per type and a character who left. In the demo nothing is observed or sent.
- **`/accord debug`**, `Security` section: module on or not and why, channel state, active session sources (roster, system lines, club presence), ids of zones that do not answer, open sessions, records per set, copies discarded (SEC-24), characters left out (`dropped`), estimated size. Never names, GUIDs, zones or texts (SPEC-09 §6).
- **Tests** (offline): `Tests/test_security.lua` (sessions from a simulated roster with and without system lines, cut sessions, histogram, zones from the client's simulated names, levels, chat count without the text, UTC week, fold, budget after a year, a member saves nothing), `Tests/test_security_cross.lua` (time in a group read, account, true alternation and coincidence, raid), `Tests/test_security_score.lua` (profiles, lights, neutral case, labels, merge of the copies), the scenario in `Tests/test_sync_sim.lua`, and the static OPS-01 test on the new files.

## 12. What the dump says and what remains to verify

The dump (`../WoW-Addons/docs/api.json`, Forever 1.60.1, build 70170) has: the events `CHAT_MSG_SYSTEM`, `CHAT_MSG_GUILD` (with `guid`), `GUILD_ROSTER_UPDATE`, `CLUB_MEMBER_PRESENCE_UPDATED`, `CALENDAR_UPDATE_EVENT_LIST`, `GROUP_ROSTER_UPDATE`; the functions `C_GuildInfo.GuildRoster`, `C_Club.GetGuildClubId`, `C_Club.GetMemberInfo` (with `presence` and `zone`), `C_Map.GetMapInfo`, `C_Map.GetMapChildrenInfo`, `C_DateAndTime.GetSecondsUntilWeeklyReset`, `GetMaxPlayerLevel`, `GetRealZoneText`, `C_Calendar.GetNumDayEvents`, `C_Calendar.GetDayEvent`, and among the globals `GetGuildRosterInfo`, `GetGuildRosterLastOnline`, `GetRaidRosterInfo`, `IsInRaid`, `GetNumGroupMembers`, `UnitIsInMyGuild`. These remain **[to verify]** in the game (M21.6 checklist):

- the system lines of members coming online and going offline: the global strings `ERR_FRIEND_ONLINE_SS` and `ERR_FRIEND_OFFLINE_S` are not in the dump, and Forever's server may not send them for the guild;
- `CLUB_MEMBER_PRESENCE_UPDATED` for the guild club;
- what the roster zone says for a character in an instance;
- the `uiMapID` of the capitals and starting zones and the names that `C_Map.GetMapInfo` and `C_Map.GetMapChildrenInfo` give on Forever (the `UIMapType` enum is not in the dump);
- the cost of reading the roster every 60 s in a large guild (M21.2);
- `OFFICER` for addon messages (S5): without it, every officer sees only what they observed themselves (R3).
