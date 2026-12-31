# SPEC-26: Guild security

Specification of milestone M21 ([roadmap](../roadmap/M21-guild-security.md)): the GM and the officers receive a **passive analysis of behaviour** of the guild's characters. It serves to tell a player with little time from an alt or from a spy of a rival guild. Officers see **objective facts** and a **risk indicator**, and with these they clean the roster **by hand**. Accord **observes and suggests, never acts** ([ADR 0023](../adr/0023-officer-tools-observe-and-suggest-officer-data-stays-among-officers.md), [ADR 0037](../adr/0037-guild-security-officers-observe-compact-aggregates-never-chat-text.md)).

**The owner's decisions of 2026-12-01** are in the [roadmap](../roadmap/M21-guild-security.md#owners-decisions-2026-12-01) and are not changed here:

- only for officers, in a page of the *Officers* destination and in a column of the roster's officer view;
- a score from 0 to 100 with a green, yellow or red light, a neutral signal and the facts in a tooltip;
- the **seven signals** (the score of the first version; **amended on 2026-12-21 to nine weighted signals in five families**, §5.1, issue #829): sessions, stalled levels per online hour, zones, time in a group and account, number of guild chat messages (**never the text**), alternation with a member, presence during a guild raid outside the group; bank withdrawals do not count;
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

- **Time in a group.** The minutes in a group with members of **other accounts**, from the social index window (`coplay` records; per day and pair the minutes that count, [SPEC-33](SPEC-33-minutes-that-count.md): what a second account confirms, and the rest only when nobody could contradict it). They are **read** when the score is computed and not recorded a second time (decision 5.4). When a week is folded (§4.4) the minutes of that week enter the all-time totals, as long as the `coplay` records exist (90 days). Time in a group exists only for members with Accord and their group companions: a member without Accord who plays only with others without Accord has 0 minutes, and the weight of this signal goes only downward (§5.1), so it does not penalise them. M21.3 counts it **per character** (the pairs of the character with characters of another account, not the whole account: a bank alt does not take the minutes of its main), with the days of the window's realm taken as UTC days (`SecurityCross:GroupWindow`, `GroupWeek`; Q219).
- **Account.** The character is in the same **proven** account (reciprocal list, ADR 0006) as another guild character: it is an alt declared by a member with Accord. A union only from a public `main:`/`alt:` note (ACC-05) counts less, because nobody verifies it (§5.1). A proven account whose other characters are all outside the guild gives no link (`SecurityCross:AccountLink`, Q219).
- **Alternation** (decision 5.6). An **alternation** is: a character A leaves and a character B enters within **120 s** (or the reverse). Every observer keeps, per character, at most **3 candidate companions** with the number of alternations and the days on which they happened. A candidate is **discarded** when the two characters are seen **online together** in a read (they cannot be the same game account), or when they are already in the same proven account. A candidate becomes a **suggestion** with at least **3 alternations on at least 2 different days** in the score window. The suggestion **lowers** the score and tells officers `Probably an alt of <Name>` / `Probabilmente un alt di <Nome>`. M21.3 confirmed the numbers (Q213) and fixed the rest (Q219): only a **seen** start and end count (never a cut end, SEC-12); a start may be up to 30 s before the other end (they are estimates at the middle of the interval); an alternation is written for **both** characters; with 3 full candidates it makes room, in order, a candidate with no alternations in the window, one seen together, one with a single alternation in the window, otherwise the new alternation is lost (`dropped`). The candidates are kept **per character, not per week** (§4.2).
- **Raid time** (decision 5.7). A **guild raid** is the time in which the observer is in a raid group with at least **10 guild members** (or at least half the group, if the group is smaller). In that time, at every read, every online guild character goes to `ri` (minutes inside the raid) if in the group, to `ro` (minutes online outside the raid) if not. A game calendar event of the guild (`calendarType` `GUILD_EVENT` with raid `eventType`) or an Accord event (`raidev`) in progress **without** an observer in the raid gives nothing: nobody sees the group (coverage, Q214). A calendar event does **not** widen the definition (Q219): with an observer in the raid the group is enough, with nobody in the raid nothing is known, and a member with no officer role reports nothing (SEC-02). The group is read from the names of the raid roster (`GetRaidRosterInfo`) and from the group read of [SPEC-07 §3.1](SPEC-07-reputation-social.md#3-social-index) (`CoPlay:GuildMembersInGroup`); if a raid slot cannot be read (a secret value, S7), in that read no minute goes to `ro`: the signal underestimates, it does not invent an absence.

### 3.9 New observations of format 2 (issue #829, [ADR 0053](../adr/0053-guild-security-score-v2-heavy-session-signals-red-needs-two-families.md))

The same observers read the same sources (§3.2): **nothing new is read from the game** beyond the guild-realm clock. The counters below are computed from the session starts and ends the module already sees (SEC-10 to SEC-13), so they stay compact aggregates (SEC-04): never a list of login times.

- **SEC-30 Check-in day counter.** Per character and per **UTC calendar day** of the week (7 slots, the same day on every officer's client, like the ISO week, §4.3) a two-bit state: `0` no complete session; `1` one complete session under 30 min and none of 30 min or more; `2` **two or more** complete sessions under 30 min and none of 30 min or more (a **check-in day**); `3` a session of 30 min or more that day (a complete one, or a cut one whose observed minutes reach 30: its real length is at least that, so it can only disqualify, never create a check-in day). A session counts on the day of its start. Cut sessions never count as short (SEC-12). The week's seven states are one number of 14 bits.
- **SEC-31 Observed days.** The week's record header holds a 7-bit mask `cd`: bit *k* is set when the guild coverage of day *k* is at least **30 minutes** (§3.4). A day without that coverage is not an observed day and never counts as a day without check-in.
- **SEC-32 Prime band.** An officer setting (M21.9; default **20:00–24:00 guild-realm time**, whole hours) names the band. The module keeps per character `pm` = observed minutes inside the band, and per record header `pc` = the guild coverage minutes inside the band and `pb` = the band that was used (two hours). The guild-realm clock is `GetGameTime` (realm time) against the UTC server time, as a quarter-hour offset `tz` in the header (**[to verify]** on Forever that `GetGameTime` gives the realm hour). **A change of the band starts a new epoch for that signal** (Q342, decided): nothing stored is reclassified; every week keeps the band it was recorded with (`pb`), the counters `pm` and `pc` of the week in progress restart at the change, old weeks stay as history and do not feed the new calculation, and the prime-time signal is N/A until the weeks of the new band reach the minimums again (10 observed sessions and 60% band coverage).
- **SEC-33 Login regularity.** The start of every **complete** session falls in one of **96 buckets of 15 minutes** of the realm day. Per week the record keeps only the **4 busiest buckets** with their counts (`rg`, one string: per bucket two base-36 characters for the bucket and one for the count, count saturating at 35). In the window the buckets of the four weeks are added and `R` is the share of the complete sessions in the 4 largest sums; keeping only each week's top 4 can lose a bucket that is small every week, so `R` is a **lower bound**: the signal can only underestimate (Q343, decided: `5 × clamp((R − 0.40) / 0.40, 0, 1)`: 0 at 40% or less, 2.5 at 60%, 5 at 80% or more).
- **SEC-34 Data-format version.** A weekly part record carries `v = 2`; a record without `v` is format 1. A format-1 row **decodes** with the new fields **absent (`nil`), not 0**; the signals that need them are N/A for that week (§5.1: they need at least 14 observed days with format-2 data), and the window mixes weeks of both formats without error. A client without format 2 ignores the trailing fields it does not know (they are appended after `zq` and after `L` in `Security.FIELDS` and `Security.LIFE`) and keeps working with the first version's score.
- **Social and group time.** The group time and the social index are read as before (§3.8); the only addition is that the score reads the **companions one by one** (the `coplay` pair records already say which account), to apply the per-companion cap and the cohort rule of §5.1. Nothing more is recorded.
- **Guild reference activity `Gm`** and the **comparison cohort** are computed when the score is computed, from the merged rows (§6.3): the median of the observed minutes `m` of the characters in the same level class (at maximum level or not) with at least 3 sessions in the window, the character itself excluded. Nothing is stored (Q341, decided; also at least 10 such characters and 70% social-index coverage, else the signal is N/A).
### 3.10 After the overload guard (M39.2)

When Accord uses too much of the game's time it pauses itself until the next `/reload` (`Core/Perf.lua`). The observation goes on alone (owner, 2026-12-31, [ADR 0062](../adr/0062-pages-on-request-officers-keep-everything-security-never-stops.md)), because nobody can make up for it later: the system lines, the club's presence, the count of the guild chat and the read of the roster every 60 s. They touch only this officer's own data, and the game saves them at the logout.

- **What waits for the `/reload`:** all that needs the sync or the executor: the records for the other officers (`secwatch`), the fold of old weeks, the pages.
- **It stops too when it is part of the trouble:** when the script that the guard named is one of its own (they have labels of their own in `/accord debug`), or when three of its scripts take over 50 ms, fail or do not finish after the pause. The report says which.
- The events that tell a new rank or another guild are silent then, so it reads both from the game before each read of the roster, and stops when the character is no officer any more or is in another guild.
- The read of the roster is one piece, about 5 ms with 1000 rows offline (§3.1), as before: it is not cut into slices, and this step did not change it.
- `Tests/test_light_work.lua` (4 tests, they pass; not tried in the game).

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

**Format 2** (issue #829) appends these fields to the weekly row, **after `zq`** (`Security.FIELDS`), in this order, empty when zero and trailing empties omitted like the others:

| Field | Content | Size |
|---|---|---|
| `d` | the seven two-bit day states (SEC-30), one number of 14 bits | up to 3 base-36 characters |
| `pm` | observed minutes in the prime band (SEC-32) | up to 3 characters (at most 1,680 a week) |
| `rg` | the 4 busiest 15-minute buckets with their counts (SEC-33) | 12 characters, one string field |
| `sw` | the single-week score **of rule 2** of the week, filled only for a week of format 2 when it leaves the score window of 4 weeks (§4.4), so the fold at the 8th week still has it | up to 2 characters |

**As built in M21.7**: `sw` holds the score **plus one** (0 means "none", because a score of 0 is a value and an empty field is read as 0); a field whose data were shed (SEC-35) is written as a single `-`, which reads as `false` ("unavailable because it gave way", never 0), while a field absent from a row of format 1 reads as `nil`; `rg` keeps a new bucket only in a free slot or in the place of a bucket with a single login (otherwise it is not kept), so it stays a lower bound; `pb` is the band as `start hour × 100 + end hour` (2024 for 20:00–24:00); a **week is of format 2 from its first record** (the switch `securityv2` on when the week was created): a week already begun in format 1 stays in format 1 until it closes, because its counters would be incomplete; `cd`, `pc`, `pb`, `tz` and `v` are written in every part of the week by the observer, and each observer's merged copy carries its own `v`.

and to the weekly **record header** (once per part, not per character): `v` (= 2), `cd` (observed-day mask), `pc` (guild coverage minutes in the band), `pb` (the band), `tz` (realm offset). The **all-time row** (`Security.LIFE`) appends `ck` (check-in days, all-time), `pm` (prime-band minutes) and `L2` (the long-term score of rule 2, §4.4) with the count of weeks folded into it `n2`, about 13 B more; all four are optional data (SEC-35). A row of format 1 has none of these fields: they read as **unavailable**, never as 0 (SEC-34).

### 4.3 The week

A week goes from **Monday 00:00 UTC** to Sunday 23:59 UTC and is written `YYYYWW` (ISO week). It is the same for every officer, in every time zone, and does not depend on a client function: so the copies of several officers merge under the same key. The game's weekly reset (`C_DateAndTime.GetSecondsUntilWeeklyReset`, in the dump) changes with region and server; M21.2 kept the ISO week in UTC (Q217): the game's reset changes with the region.

### 4.4 The fold into the all-time totals and the decay

- **Live window**: the current week and the **7** before it stay as weekly aggregates (8 weeks). The score uses the last **4** (§5).
- **Fold**: when a week leaves the 8, an observer **folds** it into the **all-time totals** of its characters: the copies of the week are merged (§6.3) and the numbers are added to the character's record in the `secwatch` set (`life:<n>`, §6.1). Then the week is deleted (expiry of `Store:Prune` 9 weeks after its end, the same on every client, so the summaries converge).
- **All-time totals** per character: weeks observed, first and last week, sessions (cut and complete), short and long sessions, online minutes, minutes per zone class, chat messages, highest level seen, `ro`, `ri`, minutes in a group with members (`gm`, added once at the fold by `SecurityCross:Fold`), the alternation companion with the most alternations and its number (the candidate with the highest `n` in `sec.alt`, §4.2), and the **long-term score**.
- **Format 2 and the long-term score** (§4.2, Q349 decided): when a week of format 2 leaves the 4 weeks of the score window, the module computes its single-week score `S_w` with the rules of §5 once and stores it in `sw`. **The long-term score of the first version, `L`, is kept as it is and keeps its own rule**: it goes on folding only weeks of format 1 and is never rewritten. A new long-term score **`L2`** starts empty and folds only the `sw` of weeks of format 2 (same half-life, same formula); values of the two rules are **never added, averaged or compared**. The tooltip shows them apart (`Long-term, first version: 23` and `Long-term: 31 (6 weeks)`), `L2` only after at least **4 folded weeks** (assumed, Q350); what the old data cannot give stays N/A until a valid sample accumulates.
- **Decay**: the long-term score is an average that decays with a **half-life of 8 weeks**: at every folded week `L ← 0.917 · L + 0.083 · S_w`, where `S_w` is the score (§5.2) of the folded week alone. It is shown in the tooltip (`Long-term: 23`) and does not decide the light: the light belongs to the last 4 weeks. A week without observations of the character is not folded and decays nothing. M21.4 (Q220): `S_w` is the formula of §5.2 on the row of the week alone, with that week's minutes in a group, the account and the alternation at the end of the week; a week with fewer than 3 sessions or 30 minutes of the character has no `S_w` and decays nothing.
- The all-time totals stay **forever** (decision 6), even for a character who left the guild (§6.5).

### 4.5 The byte budget

- **SEC-16 Budget per character**: at most **1024 B** for a copy of everything kept about a character: the 8 weekly rows, the all-time row and the label, measured with `Config.EstimateSize`. Estimate: a weekly row about 60 B (75 with a companion), the all-time row about 80 B, a label with a reason at most 200 B: about 760 B in the full case. The M21.2 test simulates a year of weeks and checks that a character stays under the budget (the weeks beyond 8 are folded). **M21.2 measurement**: after a year of simulated weeks (two days a week with five logins of every duration, zones of every class, chat) a character weighs **574 B**; the worst case (every field as large as a whole week of minutes) is about 90 B per row and **838 B** with 8 weeks and the all-time totals, without a label. **M21.3 measurement**: the alternation candidates weigh about 50 B with one companion (about 625 B for the character of the simulated year) and at most **150 B** with 3 full companions: the worst case without a label becomes **988 B**, under the budget. With a full label (*Malicious* with 120 B of reason) the impossible worst case (every field full together) exceeds it; M21.4 measures the label with the records (Q219).
- **Copies**: for every closed week at most **3 copies** from different observers are kept (§6.3), so a character weighs at most about 2.2 KB in all; the current week keeps every observer's copy (Q220).
- **M21.4 measurement** (`Tests/test_security_score.lua`): a *Malicious* label with 120 B of reason weighs **242 B** as a record; a character with 4 weeks and that label weighs **439 B**; the impossible worst case (every field full together) reaches **1230 B** with the label (988 B without): the 1024 B budget holds for the plausible case, and is accepted (Q220).
- **A guild**: 300 characters active per week, 3 copies, 8 weeks: about 450 KB of aggregates, plus about 25 KB of all-time totals for 300 characters (which grow only with new characters, not with time). Only the officers' clients keep them. The measurement goes in [SPEC-10 R6](SPEC-10-risks-open-questions.md#1-risks) with M21.4.
- **A part** of a `secwatch` record stays under the 8192 B estimated like the other officer sets: a weekly record has at most **8 parts** (about 1000 active characters; with the fuller rows of M21.4, 947 fit); beyond that, the characters with the fewest minutes are left out and counted (`dropped`, `/accord debug`). A `life:<n>` record beyond 8192 B leaves out the characters seen for the longest time (the oldest `lw`), counted too (Q220).
- **SEC-35 The 1024 B limit is hard** (owner, Q346, 2026-12-21: the 68 B overshoot of the first estimate is **not accepted**, and no format may be introduced that can exceed the limit). It holds for **every possible content**, with the label, not only for the plausible case. It is guaranteed **by construction**, not by hoping the worst case does not happen:
  - **Mandatory part**: the weekly rows and the all-time row of format 1 as in the M21.2 worst case (every field as large as a whole week): **838 B**, plus a label **without its reason** (the 242 B measured in M21.4 minus the 120 B reason): about **122 B**. Together **960 B**, which leaves **64 B** that no input can exceed.
  - **Optional part**: everything else, in the order in which it is **shed** when a character's copy would be over 1024 B at a write or a fold (`Security.Fit`, deterministic, the same on every client): 1. the all-time `L2`, `n2`, `ck`, `pm` (about 13 B); 2. the weekly `rg`, the oldest week first (regularity, 5 points); 3. the weekly `pm`, oldest first (prime time, 5 points); 4. the alternation candidates, from the third down to none (up to 150 B; the suggestion is lost, the deduction goes with it); 5. the weekly `d`, oldest first (check-in days, 15 points); 6. the label's **reason** is cut to fit (the label itself is never dropped). Step 6 cannot even be needed beyond the 64 B left by the mandatory part: a label reason is cut to at most 64 B only in the impossible case.
  - **What shedding does to the score**: a signal whose data were shed is **N/A**, never 0 (SEC-34), and the SEC-29 rule decides whether a number is still shown. A shed week says `n/a (data left out to stay within the size limit)` in the facts. Shedding is counted in `/accord debug` (`shed`) and happens only in cases that do not occur in a real guild; the plausible case never sheds.
  - **Estimate of the optional part** (arithmetic, not measured; M21.7 measures with `Config.EstimateSize`): the fields `d`, `pm`, `rg` of a week of the 4-week score window cost at most 4 + 4 + 13 = **21 B**; the four older weeks keep only `sw` (**3 B**); the all-time row **13 B**; in all 4 × 21 + 4 × 3 + 13 = **109 B**. **Plausible case** (the simulated year of M21.2, 574 B, or 625 B with a companion): about **680 to 735 B**, inside the limit with no shedding. **Full case** (every field at its maximum, three full companions, a full label): 838 + 109 + 150 + 242 = 1,339 B before `Security.Fit`, **at most 1,024 B after it** (960 B mandatory plus at most 64 B of what is left of the optional part, shed in the order above).
- **Parts and traffic**: a weekly row up to 21 B larger means fewer characters per 8 KB part: 947 fit in 8 parts before, about **730** with format 2 (the characters with the fewest minutes are still left out and counted, `dropped`), which is more than the owner's guild. The weekly record about 30% larger sends about **73 B/min** instead of 56 B/min per officer (§10), inside the 100 B/min budget; measured again by M21.7 in `Tests/test_sync_sim.lua` (five officers, 150 characters, six hours, synthetic rows): **49 B/min per officer in format 1 and 52 B/min in format 2** (the busiest client 68 and 71 B/min in all), well under the estimate. **M21.7 measurement of a character** (`Tests/test_security.lua`, the simulated year of M21.2 with format 2 on): **729 B** at most with no shedding, inside the 680–735 B expected; the worst case (every field full, three full companions) goes over 1024 B before `Security.Fit` and under it after, with the shed signals reading unavailable.

## 5. The score

### 5.1 The signals, the families and the weights

> **Owner's answers of 2026-12-21 (Q340–Q349, same issue) are applied in this text; where they differ from the defaults first written, they win.**
>
> **Amended 2026-12-21 (issue [#829](https://github.com/Finland6738/azeroth-accord/issues/829), [ADR 0053](../adr/0053-guild-security-score-v2-heavy-session-signals-red-needs-two-families.md)).** The nine signals, their weights, the families and the red gate below replace the five raising signals of the first version (35 / 15 / 25 / 15 / 10). Until the code steps of [M21.7 to M21.11](../roadmap/M21-guild-security.md#follow-up-the-integration-score-issue-829) are released, the game still computes the first version; the old numbers stay in the git history and in `Tests/test_security_score.lua` until M21.8 rewrites it.

The score is computed on the **window** of the last 4 weeks (28 days: the current week and the 3 before it), with the merged rows of §6.3. Every signal that **raises** is worth a value from 0 to 1 and is multiplied by its weight; **the weights of the raising signals sum to 100** and the scale stays 0–100. Signals **lower** the score by capped deductions. No signal is required: a character may match only some of them.

A signal belongs to one **family**. Signals of one family are **never counted as two confirmations** of each other (a short-session login that is also a check-in login is one behaviour seen twice).

| Signal | Family | Weight | Value (0 to 1) | Data it needs, otherwise **N/A** (never 0) |
|---|---|---|---|---|
| **Short sessions** (under 5 min) | A session behaviour | **30** | with at least 3 complete sessions: `(short / complete) · min(1, short / 6) · f`, `f` = 1 with no long session, 0.5 with one, 0 with two or more (unchanged from the first version; durations keep all five bins, no cut is moved) | at least 3 complete sessions |
| **Check-in days** | A | **15** | a *check-in day* is a day with **2 or more complete sessions under 30 min and no session of 30 min or more** (§3.9). `C` = check-in days, `D` = observed days of the window. With `C ≥ 3`: `min(1, C / (0.5 · D))`, so the whole weight is at half of the observed days; with `C < 3` the value is 0 (one busy day does nothing) | `D ≥ 14` observed days with format-2 data (Q340) |
| **Prime-time absence** | B time | **5** | `clamp(1 − P / (0.10 · T), 0, 1)`; `P` = observed minutes in the prime band (default 20:00–24:00 guild-realm time, officer setting, §3.9), `T` = total observed minutes. Never decisive alone | at least 10 observed sessions **and** officer coverage of at least **60%** of the prime band in the window (Q342) |
| **Login-time regularity** | B | **5** | `clamp((R − 0.40) / 0.40, 0, 1)`, `R` = share of the complete sessions whose start falls in the 4 busiest 15-minute buckets of the day (§3.9) | at least 8 complete sessions with a known start (Q343) |
| **Low activity × isolation** (one combined signal) | C guild integration | **15** | `clamp(1 − M / Gm, 0, 1) · clamp(1 − G / 60, 0, 1)`; `M` = the character's observed minutes, `Gm` = guild reference activity (median observed minutes of the comparable members), `G` = observed minutes grouped with guild members | social-index coverage of at least **70%** and at least **10** comparison characters (Q341); a companion without the addon is **never** evidence of "never grouped" |
| **Raid avoidance** | C | **12** | with at least 30 minutes of `ro`: `min(1, ro / 90)`, times 0.25 if the character also has `ri` minutes (unchanged formula, new weight) | at least one guild raid observed in the window (any `ro` or `ri` in the guild); otherwise N/A |
| **Stalled levels** per online hour | D character activity | **8** (0 at the maximum level) | §3.6, unchanged | off at the maximum level (shown as *not applicable*, not as 0) |
| **Zones**: capital and starting zone | D | **8** (**16** at the maximum level, where it takes the weight of the stalled levels) | with at least 30 minutes observed: share of the minutes in a capital, plus those in a starting zone only if no level was gained | at least 30 observed minutes |
| **Silence in guild chat** | E communication | **2** | with at least 3 sessions: `max(0, 1 − messages / sessions)` | at least 3 sessions |

Weights per family at most: **A 45, B 10, C 27, D 16, E 2** (sum 100). So **no family can reach the red line (65) alone**, and E (2) can never be one of the two confirming families.

**N/A is not 0.** A signal that cannot be computed adds no points, is **not** renormalised away (the total never gets "stretched" to hide the missing data), and is shown as `n/a` with the reason, for example `Prime time: n/a (officers saw 41% of the evening, 60% needed)`. The page and the tooltip tell a signal at 0 (`Prime time: 0`) from one that could not be computed. A window with several N/A signals is a lower bound: the facts say so (`3 of 9 signals could not be computed`).

**SEC-29 When the whole score is N/A** (Q347, decided). The overall number is shown only if **at least 3 of the 5 families are evaluable** (a family is evaluable when at least one of its signals could be computed) **and at least 60 of the 100 points of positive weight are computable** (at the maximum level the weight of the stalled levels counts as the zones'). N/A signals are never treated as 0 and **never redistributed** to the others. Otherwise the score is N/A and the light **grey**, with the reason (`Only 2 of 5 kinds of signal could be computed`). This comes on top of the neutral case of SEC-17.

**Lowering signals** (the deductions), all capped:

| Deduction | Cap | Rule |
|---|---|---|
| **Time grouped with other accounts** | **10** points in all (was 40); three companions give at most 9 | one point per 15 minutes with a *companion*, at most **3 points per companion account**. It counts only with **at least 3 distinct companion accounts**, so time with a single character (the accomplice case) is worth 0. The **cohort rule**: a companion counts only if its account's own observed minutes in the window are at least `Gm`, so a group of low-integration characters does not vouch for each other (Q344, decided) |
| **Declared alt** (proved account link, 25 → note only) and **alternation** suggestion (M21.3) | **5** points in all (was 60 and 30) | kept for the transition, **shown separately** (`Declared alt of <Name>: −5`) and **unable to cancel a red on its own** (§5.3). A *verified* declared alt also caps the **light** at yellow (SEC-28, Q345). No external main is ever identified and no intent is inferred |
| **Minutes inside a guild raid** | 20 (unchanged, Q344 decided) | 1 point per 30 minutes of `ri` |

### 5.2 The formula

- `raise = Σ weight · value` over the signals that could be computed (§5.1).
- `S₀ = raise − group deduction − raid deduction` (the *score before the alt rule*).
- `S = clamp(round(S₀ − alt deduction), 0, 100)`. This is the number that is shown.
- The **family points** are the points of the raising signals of each family, **before** any deduction.

Weights and thresholds stay in one place (`SecurityScore.WEIGHTS`, `SecurityScore.LIGHTS`, plus `SecurityScore.FAMILIES`).

**The first version's examples no longer apply** (the old 35 / 25 / 15 weights and the −60 and −30 deductions are gone); the profiles to test are in §5.5.

**As built in M21.8** (everything behind the officers' switch `securityv2`, which is **on since M21.12**, 2026-12-22; with it off the first version is computed with `SecurityScore.WEIGHTS_V1`, unchanged). Where the text above left a reading open, the code does this:

- **Social-index coverage** (Q341) is the share of the comparable characters (at least 3 sessions in the window) whose account is known through Accord (`Accounts:TokenOf`), because the group time of a member without the addon is only seen when a companion runs it. The cohort and `Gm` are computed once per change of the data (`Score:Cohort`), the character itself left out; the level class is the character's own (at the maximum level or not).
- **The declared alt** takes 5 points when the account link is proved and 2 when it comes only from a public note; an alternation suggestion takes 5; the three together never take more than 5.
- **A companion** is an *account* (`Accounts:AccountKey`): its minutes with the character come from the co-play pairs, its own minutes are those of its proved characters together. Without a median (`Gm` N/A) the cohort rule cannot be tested and the companion counts.
- **Prime time** uses only the weeks recorded with the band now in use (`pb`): `P`, `T` and the sessions are those weeks', the guild's coverage of the band is the highest of the copies (`pc`) against the band's minutes in those weeks (the week in progress counts its days so far). **Check-in days** and the observed days (`cd`) come from the copy that won the character's row; weeks of format 1 or with the data shed add nothing to `D`.
- **The single-week score** (`Security.WeekScore2`) applies the same rules to one week alone: the week's own cohort, group time and account; the check-in signal is always N/A in it (7 days are under the 14 needed); it returns nil (nothing decays) with fewer than 3 sessions or 30 minutes, or when SEC-29 fails.
- **The light** is decided on the rounded `S₀` (65 or more) and the families at 8 points each; yellow from the shown score 40. `SEC-28` caps only a red, and only when the declaration is proved and no officer has put *Suspected* or *Malicious* on the character (the reading of Q350). The result also carries `raw`, `held` (a total of 65 held back by the gate) and `capped`.
- **Long-term scores**: `L` (first version) is shown while it is above 0 or no `L2` exists, `L2` only from `n2` of 4 weeks (Q350); they are never added or compared.

### 5.3 The lights and the neutral case

| Light | Rule | Word (EN / IT) | Shape |
|---|---|---|---|
| green | `S` 0–39 | `Usual activity` / `Attività consueta` | filled circle |
| yellow | `S` 40–64, or a total of 65 or more that the gate below holds back | `Worth a look` / `Da guardare` | triangle |
| red | `S₀ ≥ 65` **and** at least **two different families with 8 points or more each** (family points of §5.2) **and** every signal that counts has its data | `Unusual activity` / `Attività insolita` | octagon |
| grey | none | `Not enough data` / `Dati insufficienti` | empty circle |

- **The red gate (SEC-26).** A total of 65 or more that fails the gate (only one family, or the second family under 8 points) is shown as **yellow** with the line `Only one kind of signal`. Two signals of the same family never count as two confirmations: short sessions plus check-in days cannot make a red alone (45 at most).
- **The alt rule (SEC-27).** The red is decided on `S₀`, before the declared-alt / alternation deduction: that deduction can lower the shown number but **cannot turn a red into a non-red on its own**. The tooltip shows both (`Unusual activity · 72/100 (declared alt −5)`).
- **SEC-28 A declared and verified alt** (Q345, decided). **Verified** = the character is in a **proved** account (reciprocal list, [ADR 0006](../adr/0006-account-token-and-always-shared-character-list.md)) with another guild character, and the declaration is **not contested**. For such a character the **light is yellow at most**: the raw score stays visible to officers (`72/100, shown as yellow: declared alt of <Name>`), it is **never made green automatically**, and `Legitimate` stays an explicit officer decision (§7). If the declaration is not verified (only a public `main:`/`alt:` note) or is **contested**, the normal score and light apply. An alternation *suggestion* is not a declaration: it gets the normal light. *Contested* is read as: the other list no longer confirms the link, or an officer has put the label `Suspected` or `Malicious` on the character (`Malicious` stays red whatever the cap, §7); Q350 asks the owner to confirm this reading.
- **SEC-17 Neutral case** (unchanged). The light is grey, **without a number**, when in the window the character has fewer than **3 sessions** observed (complete or cut) **or** fewer than **30 minutes** observed, **or** the guild coverage is under **10 hours**, **or** the rule SEC-29 fails. The tooltip says why and shows the long-term score, if there is one. A character **never seen online** in the window has the grey light with `Not seen online`.
- **The word always accompanies the light**, and the shape changes with the light (decision 11): never colour alone. Icons as chosen in M21.5 ([ui-icons](ui-icons.md), Q222). No word says *spy* or *suspect*; *Suspected* is only a label put by an officer (§7).
- **Yellow means review, never guilt.** The check-in pattern and an honest casual player who logs in briefly twice a day look **identical** in the aggregates (the same days, the same short sessions): the facts and the wording say so, and the tooltip ends with `A hint, not proof: check before acting.`

### 5.4 The facts

The tooltip (and the member card section) states the facts of the window, always with the coverage. Rows without data are omitted; a signal that could not be computed says `n/a` and why (§5.1); the other languages use their own short form of *not available* (`n.d.`, `k. A.`, `n/d`, `н/д`, `해당 없음`, `不适用`), the same in every text of a language.

```
Unusual activity · 68/100
Last 4 weeks, observed by officers for 100 h (5%):
14 logins · average 2m 30s · 14 under 5 minutes · 0 over 30 minutes
Check-in days: 7 of 28 observed days (2 or more logins under 30 min, none longer)
Prime time (20:00-24:00): 0 min of 35 observed · login times: 7 of 14 logins in 4 time slots
Online 0.6 h · level 30 → 30 · 0 levels per online hour
Zones: 96% in a capital, always in Orgrimmar · 0% in instances
Observed 35 min against a guild median of 1200 (low activity and no group time) · grouped with members: 0 min
Guild chat: 0 messages
Raid avoidance: n/a (no guild raid observed)
Declared alt of <Name>: −5 (shown apart; verified, so the light is yellow at most)
Account: no known link
Long-term, first version: 64 · long-term: 31 (6 weeks) · first seen in week 2026-49
Label: Suspected · by <officer>, 2026-12-10
A hint, not proof: check before acting.
```

The facts of decision 4 are all there; the v2 lines are the check-in days, the prime-time and regularity line, the isolation line and the `n/a` lines. A sentence says when the check-in pattern is **also what an honest player who logs in briefly twice a day looks like** (`Same pattern as a player with little time who logs in briefly twice a day`). The text is in the interface language; the numbers with `Locale` as elsewhere.

### 5.5 Test profiles (version 2, hand-computed in M21.7 and re-run by the code in M21.8)

The first version's profiles (casual, raider, bank character, spy alt, undeclared alt, plus the grey one) stay as cases of `Tests/test_security_score.lua`, with the **new numbers** below. The six reference profiles A–F of issue #829 are added. Points are computed by hand with the weights of §5.1; the code step must reproduce them within 0.5 point.

**Assumptions common to all profiles** (a fixture to build in M21.8; the old test fixture has 20 h of guild coverage, so prime time would be N/A there):

- 28 days, format-2 data for the four weeks; every day has at least 30 minutes of officer coverage, so `D = 28`; guild coverage 100 h, of which 61% of the prime band; social-index coverage 80%; 40 comparison characters with `Gm = 1,200` minutes in the window; at least one guild raid observed every week; maximum level 60.
- Sessions of a profile fall where its description says; "R" is the share of starts in the 4 busiest 15-minute slots.

| Profile (what it is) | Facts used | Short (30) | Check-in (15) | Prime (5) | Regular (5) | Isolation (15) | Raid avoid. (12) | Stalled (8) | Zones (8 / 16) | Chat (2) | Raise | Deductions | Score | Light |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **A** short-session character | 14 logins of 2.5 min, 2 a day on 7 days, level 30 fixed, always Orgrimmar, no chat, no group, nothing in the prime band, `R = 0.5`, `M = 35` | 30.0 | 7.5 (C = 7, D = 28, value 0.5) | 5.0 | 1.3 (0.25) | 14.6 (1 − 35/1200) | 0 | 0 (`E` = 0.3 < 1) | 8.0 | 2.0 | **68.3** | none | **68** | **red** (families A 37.5, C 14.6, D 8.0 each ≥ 8) |
| **B** max-level raider | 16 sessions, 1800 min, 15% capital, 40 messages, 360 min in raids, 600 min with one companion, `R = 0.6`, plays in the evening | 0 (f = 0) | 0 | 0 | 2.5 | 0 (M ≥ Gm) | 0 | n/a (max level) | 2.4 (0.15 · 16) | 0 | **4.9** | group 0 (one companion), raid −12 | **0** | green |
| **C** casual level 25 | 12 sessions of 40–90 min, 720 min, 3 levels, 20% capital, silent, never grouped, evenings, `R = 0.5` | 0 | 0 | 0 | 1.3 | 6.0 (1 − 720/1200 = 0.4) | 0 | 5.6 (E = 10, gained 3) | 1.6 | 2.0 | **16.5** | none | **16** | green |
| **D** check-in pattern | 56 logins of about 15 min, 2 a day on 28 days (6 under 5 min), level 30 fixed, always in a capital, no chat, no group, 10:00 and 15:00, `R = 0.95`, `M = 840` | 3.2 | 15.0 (C = 28) | 5.0 | 5.0 | 4.5 (0.3) | 0 | 8.0 (E = 7) | 8.0 | 2.0 | **50.7** | none | **51** | **yellow** (three families ≥ 8, total under 65) |
| **E** honest night-shift player | 12 observed sessions of 150 min at 01:00–05:00, `M = 1800`, level 40 to 48, 5% capital, 20 messages, `R = 0.6` | 0 | 0 | 5.0 (P = 0) | 2.5 | 0 (M ≥ Gm) | 0 | 1.6 (E = 10, gained 8) | 0.4 | 0 | **9.5** | none | **10** | **green** |
| **F** honest casual who logs in twice a day | 48 sessions of about 20 min on 24 days (2 under 5 min), `M = 960`, 40% of it in the prime band, level 25 → 29, 20% capital, 40 messages, 120 min with 4 busy companions, `R = 0.7` | 0.4 | 15.0 (C = 24, D = 28) | 0 | 3.75 | 0 (G = 120 ≥ 60) | 0 | 5.6 (E = 13.3, gained 4) | 1.6 | 0.3 | **26.7** | group −8 (4 companions × 2) | **19** | **green** |

**Reading the table against the three rules of the decision**

- **The honest casual player (F) is green**, not yellow, with these assumptions. Bound for the adversarial reading (every signal the profile does not show set to its worst, with no session under 5 minutes): family A 15 + B 10 + C (isolation 9, because `M ≥ 480`, plus raid avoidance 12) + D 16 + E 2 = **64**, one point under the red line and without the gate: **yellow at most**. The margin is thin on purpose to see: it holds only while she is online at least about 8 h in the window (Q340 lists the check-in thresholds that decide it).
- **The honest night-shift player (E) is green**. The prime-time and regularity signals give him 7.5 of 100; even with the isolation signal at its worst (an honest night player who plays little), B 10 + D 16 + E 2 + C 27 = 55 would be yellow, never red.
- **The answers of 2026-12-21 re-checked** (Q340–Q349): none changes A–F. The common assumptions already give every profile 5 of 5 families and 100 of 100 points computable (SEC-29), 28 observed days (Q340), a cohort of 40 with 80% coverage (Q341), regularity `5 × clamp((C − 0.40) / 0.40)` (Q343: 1.25 for A and C, 2.5 for B and E, 5 for D, 3.75 for F, as in the table) and at most 3 points per companion with 3 or more companions (Q344: F has 4 companions with 2 points each, 8 in all; B has one companion, 0). The margin of F's adversarial bound stays 64.
- **No single pattern gives red.** Each family at full strength with everything else at 0: A (short sessions 30 + check-in days 15) = **45**; B 10; C 27; D 16; E 2: none reaches 65. A total of 65 needs at least two families, and the gate asks for two with 8 points each. **A (red) is not a single pattern**: it is short sessions, isolation, the capital and silence together, which is the exit criterion of M21 ("a character who logs in many times a week for two minutes, does not level and never leaves the capital is red").
- **M37.2 checked** ([SPEC-33](SPEC-33-minutes-that-count.md)): the group minutes of the profiles are minutes that count. The score reads them as before, so no line of the table changes; B's and F's companions are taken to have Accord and to have recorded the same groups. A companion with Accord who did not record them gives none.
- **D is yellow, not red**: the check-in pattern alone is worth 18 (A) and the two lights of B and D bring it to 51. With raid avoidance at full (12) it reaches 63, still yellow. This is deliberate: it is also what the honest twice-a-day player looks like (F differs only in the minutes, the group time and the rest).

**The first version's profiles under the new rules**

| Profile | Result | Note |
|---|---|---|
| Spy alt | = A: **68 red** (was 74) | the harness fixture has to give the prime-band coverage |
| Raider, casual | **0** and **16**, green (were 0 and 31) | |
| **Bank character of a member with Accord** (declared and verified) | raise 77.3 (30 + 8.6 + 5 + 1.3 + 14.5 + 16 + 2); the declared alt takes 5: raw **72**, light **yellow** (was 30, green) | the contradiction found with the weights alone (72 red) is closed by SEC-28 (Q345, decided): yellow at most, raw number visible, never automatically green; the officer can set *Legitimate* |
| Undeclared alt with an alternation suggestion | raise 77.3, alternation −5: **72 red** (was 60, yellow) | an alternation suggestion is not a declaration, so SEC-28 does not apply; the *Legitimate* label (§7) still closes it |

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
