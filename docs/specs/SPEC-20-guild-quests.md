# SPEC-20: Guild quests

Specification of milestone M16 ([roadmap](../roadmap/M16-quests.md)): a **Quest** page with the active quests in the logs of all the guild characters that have Accord, **online and offline**, with **one row per quest**. Each row says the quest level, its **ideal range** (the level ±2) with a colour given by the player's level, and how many characters have it; the **panel** on the right says who they are, with *Whisper* and *Invite*. The owner's decisions are from 2026-11-26 (the title source: update of 2026-11-28). Each section names the step that delivers it (M16.2–M16.5; M16.6 is the trial and the `v0.16.0` release). The choices still open are in [SPEC-10](SPEC-10-risks-open-questions.md) (R32–R34, Q79–Q86), each with a proposal that the code applies until the owner answers. The titles (Q79, owner's answer of 2026-11-29) come **only from the game**: no table bundled in Accord (§6).

**Exit criterion** (M16.6, in the game): a quest accepted by a member appears in the **Quest** page of another member, with that character in the panel; when the member completes or abandons it, it disappears from the page. A character who leaves the game stays in the list with the quests of their log.

Code names, fields and interface texts are in English (with the Italian translation in `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). Record times are server times in seconds (`Compat.ServerTime()`). Lengths are in UTF-8 **bytes**. Texts that arrive from another client (titles, log headers) go through the cleaning of [SPEC-15 §4.4](SPEC-15-guild-handbook-loot.md) (no `|` and no control characters) and never go into a chat line as a code.

## 1. Principles

The trust rules of [ADR 0005](../adr/0005-trust-first-hand-records-and-officer-relays.md), what always stays out ([SPEC-00 §3](SPEC-00-vision-scope.md#3-cosa-resta-fuori-sempre)) and the rule of [SPEC-19](SPEC-19-community.md) COM-09 (no other addon) apply. In addition:

| # | Rule | What it means here |
|---|---|---|
| QST-01 | **One row per quest** | the page groups by quest id: two characters with the same quest make one row that counts 2; the column counts **characters**, not accounts (owner) |
| QST-02 | **Only those with Accord** | only the characters that publish their log are known; a member without Accord does not appear and is never shown as "missing" or "without quests" |
| QST-03 | **Sharing always on** | the log is shared for everyone, **with no switch** (owner, 2026-11-30, [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)). Everyone sees **every name**: no pseudonym, no hidden name (owner) |
| QST-04 | **Always aligned** | accepting, completing or abandoning a quest is published at once (§4.4) and a completed quest disappears; the records of offline characters stay on every client and pass to whoever arrives later (§4.5); whoever leaves the guild disappears (§4.6) |
| QST-05 | **Nothing depends on an open view** | reading the log, publishing and cleaning up former members start from game events even with no Accord window open (the lesson of PR #210: the roster and the guild key arrive in the background, [SPEC-13](SPEC-13-action-center-notices.md) and `Data/Role.lua`) |
| QST-06 | **Accord does not touch the log** | Accord reads the log and does not change it: it does not accept, abandon or share quests, does not track or untrack, does not open or close headers (§3.3). The tests replace the calls that change the log with functions that fail the test |
| QST-07 | **Shared traffic does not rise** | M16 adds one set written by log events (§11); the limit of [SPEC-09 §7](SPEC-09-quality-release.md#7-budget-di-traffico-condiviso-m10) stays what it is today; if the measurement exceeds it, first the pace is reduced (§4.4), then the owner is asked (Q83) |
| QST-08 | **A digest of its own** | the `quests` set has a **digest type of its own** (§11.2), never the census's `summary = "extra"` nor those of M13–M15 |
| QST-09 | **No linked site** | as in M15 (COM-06): the page shows no site addresses; the titles come from the game (§6), with no external sources |

## 2. Modules, switch, local data

### 2.1 The `quests` switch

All of M16 sits behind a new switch, **`quests`**, in [`Core/Features.lua`](../../AzerothAccord/Core/Features.lua), **off** in steps M16.2–M16.5 and turned on by M16.6. M16.1 writes it here and does not change code; M16.2 adds it, with the comment line at the top of `Core/Features.lua`.

Off: nothing of M16 is visible (neither the *Quests* page nor the *What I share* row); `/accord quests` answers like an unknown command; the log is not read; the `quests` set is not written, not accepted and not sent (`feature = "quests"` in the `Net/Store.lua` definition); its digest field is not sent (§11.2).

`quests` does **not** turn on other switches (no entry in `Features.IMPLIES` nor in `Features.REQUIRES`). *Find a group for this quest* (§9.3) also needs `groups`: without it, the button is absent. The modules ask `Features.On("quests")` when they act, never once only at load time; `Tests/test_features.lua` and the tests of each step turn it on and off (§13).

### 2.2 New files

| File | Content | Step |
|---|---|---|
| `Data/QuestLog.lua` | reading one's own log (§3), the character record, publication and pace (§4.4), withdrawal (§5), cleaning up former members (§4.6) | M16.2 |
| `Data/Quests.lua` | the page model: the rows per quest, the characters of each row, the colours (§7), the filters (§8.3) | M16.4 |
| `Data/QuestTitle.lua` | choosing the title to show: the client, then the sender, then `Quest #<id>` (§6.3), and the requests to the client | M16.3 |
| `UI/Quests.lua` | the *Quests* page, the filter bar, grouping by zone | M16.4 |
| `UI/QuestHolders.lua` | the right-hand panel with one row per character, *Whisper*, *Invite*, *Find a group for this quest* (§9) | M16.5 |
| `Tests/mock/90_questlog.lua` | fake `C_QuestLog`: a log with headers, hidden, internal, daily, elite, ready-to-turn-in, failed quests, collapsed headers; the calls of QST-06 fail the test | M16.2 |

### 2.3 The view

Registered like the others (`Shell:RegisterView`), in the **Groups** destination of the map of [ui-style §9.11](ui-style.md#911-navigazione-due-livelli-proprietario-2026-11-27), which already provides for it ("Quest (M16)"). No new icon in the bar.

| View (`Config.VIEWS`) | Page | Command | Visible |
|---|---|---|---|
| `quests` | *Quests* / *Missioni*, after the group finder | `/accord quests` (`/accord quests <text>` opens the page with the search filled in) | with `quests` on |

### 2.4 Bus events

`QUESTS_CHANGED(guid)` (a character's record arrived, changed or removed; `guid` = the character) and `QUEST_TITLES_CHANGED()` (the game loaded a requested or shown title, §6.3). They are added to the header of `Core/Bus.lua`.

### 2.5 Local data

No schema migration: the new keys are added where missing, on first use.

| Key | Content | Default |
|---|---|---|
| `char.questView` | the page's filters, search, order and grouping (§8.3), per character | all off, order by count |
| `quests` records | in the guild store, like the other sets | — |

*Delete guild data* (M6.1) removes the `quests` records; one's own come back on the next log read. The **personal backup** (M7.5) takes nothing: one's own log is re-read from the game and the others come back from synchronisation. The backup format does not change.

## 3. Reading the log (M16.2)

### 3.1 The calls, checked against the Forever dump

Checked on 2026-11-29 against the `1.60.1` build 70170 dump (`../WoW-Addons/docs/api.json`, [ADR 0002](../adr/0002-wow-forever-target-and-api-dump.md)). Accord calls them through `Compat` (`Compat.Quest`), so that tests and the demo replace them.

| Call or event | In the dump | What it gives | Use |
|---|---|---|---|
| `C_QuestLog.GetNumQuestLogEntries()` | yes | `numShownEntries`, `numQuests` | how many rows to read; if `numQuests` is more than the quests read, some header is collapsed (§3.3) |
| `C_QuestLog.GetInfo(questLogIndex)` | yes | the `QuestInfo` structure: `title`, `questID`, `level`, `difficultyLevel`, `suggestedGroup`, `frequency` (`Enum.QuestFrequency`: `Default`, `Daily`, `Weekly`, `ResetByScheduler`), `isHeader`, `isHidden`, `isInternalOnly`, `isTask`, `isBounty`, `isCollapsed`, `startEvent`, `questClassification` | reading each row; the title of a header is the "zone" (§3.2) |
| `C_QuestLog.GetMaxNumQuests()` | yes | the maximum number of quests in the log | the record limit (§4.2) |
| `C_QuestLog.IsEliteQuest(questID)`, `C_QuestLog.GetQuestTagInfo(questID)` | yes | whether it is elite (`isElite` in the `QuestTagInfo` structure) | the elite icon |
| `C_QuestLog.GetSuggestedGroupSize(questID)` | yes | the suggested group | if `suggestedGroup` of `GetInfo` is 0 |
| `C_QuestLog.ReadyForTurnIn(questID)`, `C_QuestLog.IsComplete(questID)` | yes | ready to turn in | the *Ready to turn in* mark |
| `C_QuestLog.IsFailed(questID)` | yes | failed (a timed quest that ran out) | the *Failed* mark in the panel |
| `C_QuestLog.GetHeaderIndexForQuest(questID)` | yes | the index of the quest's header | the zone of a quest under a collapsed header (§3.3) |
| `C_QuestLog.IsOnQuest(questID)` | yes | whether the quest is still in the log | confirming the quests under a collapsed header (§3.3) |
| `C_QuestLog.GetLogIndexForQuestID(questID)` | yes ("only for quests, not for headers") | the log index of a quest the character has | the title from one's own log, with `GetInfo` (§6.3) |
| `C_QuestLog.GetTitleForQuestID(questID)` | yes ("only for quests, not for headers") | the title in the client language, **even for a quest not in the log**, if the client knows it | the title fallback (§6.3) |
| `C_QuestLog.RequestLoadQuestByID(questID)` and event `QUEST_DATA_LOAD_RESULT(questID, success)` | yes | asks the server for the data of a quest the client does not have | to get the title of a quest the client does not know (§6.3) |
| `C_QuestLog.GetQuestDifficultyLevel(questID)` | yes | the difficulty level | if `level` is missing (scaling quests: `isScaling`) |
| Events `QUEST_ACCEPTED(questId)`, `QUEST_REMOVED(questID, wasReplayQuest)`, `QUEST_TURNED_IN(questID, xpReward, moneyReward)`, `QUEST_LOG_UPDATE()`, `UNIT_QUEST_LOG_CHANGED(unit)` | yes | the log changes | when to re-read (§4.4) |
| `UnitLevel("player")`, `GetLocale()`, `GetGuildRosterInfo`, `GetGuildRosterLastOnline` | yes | the player's level, the client language, level, class, online status and zone of the members | the colours (§7), the titles (§6.3), the panel (§9) |

**What the client does not give.**

- **The minimum level of a quest is not in the dump**: no `C_QuestLog` function nor structure carries it (`QuestInfo` has only `level` and `difficultyLevel`; the `minLevel` and `requiredLevel` fields of the dump belong to other systems, such as `C_LFGList` and `C_AuctionHouse`). M16 does not show it: the ideal range is computed from the quest level (§7). The title source would have it (`requiredLevel` of QuestieDB, §6.2), but M16 does not take it (Q86).
- **The title in the client language**, for a quest that is not in the log, is given by `GetTitleForQuestID` only if the client already has the quest data; otherwise `RequestLoadQuestByID` is needed and the answer arrives later, with `QUEST_DATA_LOAD_RESULT`. Whether Forever answers for every id, and in which language, is **[to verify]** (R33).
- **The objectives** (5/8) would be read with `C_QuestLog.GetQuestObjectives`, but they stay out of M16 (owner).
- The earlier global functions (`GetQuestLogTitle`, the global `GetNumQuestLogEntries`, `SelectQuestLogEntry`) **are not in the dump**: Accord uses only `C_QuestLog`. `ExpandQuestHeader` and `CollapseQuestHeader` exist, and Accord does not call them (QST-06).

### 3.2 What goes in

Accord scans the rows from 1 to `numShownEntries`; the zone of a quest is the title of the last header (`isHeader`) before it.

- **In**: normal quests, **daily** ones (`frequency` = `Daily`, marked), weekly ones (marked as daily: Q86), **ready to turn in** ones (marked), failed ones (marked), elite and group ones, dungeons and raids.
- **Out**: headers (`isHeader`), hidden quests (`isHidden`) and internal ones (`isInternalOnly`), task quests and bounties (`isTask`, `isBounty`, which Forever should not have), a row with `questID` 0 or absent.

### 3.3 Collapsed headers

The game's log does not list the quests under a header **collapsed** by the player (`isCollapsed`): `numQuests` counts them, `GetInfo` does not return them. Accord **does not open or close** headers (QST-06: it would change the player's log and risks a protection error). Quests under a collapsed header are kept as follows:

1. those already in one's own record stay if `C_QuestLog.IsOnQuest(id)` still says yes; their zone comes from `GetHeaderIndexForQuest` (the header is visible even when collapsed); level, group, elite and state from the per-id calls of §3.1;
2. an accepted quest (`QUEST_ACCEPTED`) goes in even if its header is collapsed;
3. if `numQuests` stays higher than the known quests, the record carries `part = 1` and the panel says *Some quests are hidden in a collapsed header* under that character.

How the Forever log behaves with collapsed headers is **[to verify]** in M16.6 (R32).

### 3.4 When it is read

- **At login**: after the first `QUEST_LOG_UPDATE` that follows `PLAYER_ENTERING_WORLD` (before that the log may be empty) **and** after the guild key is known (`Role`, with its background retries from PR #210). No view needs to be open (QST-05). If the log turns out empty while one's own record has quests, Accord re-reads after 10 and 30 seconds before withdrawing the record (an empty log at login is more often data not yet arrived than a truly empty log; §4.4).
- **On changes**: `QUEST_ACCEPTED`, `QUEST_REMOVED`, `QUEST_TURNED_IN` and `UNIT_QUEST_LOG_CHANGED("player")` mark the log as to be re-read; `QUEST_LOG_UPDATE`, which arrives often (even for every objective), re-reads only if marked or at most every 60 seconds. Objective progress does not change the record (it does not fit), the move to *ready to turn in* does.
- It is not read in demo (§10) nor with `quests` off.

## 4. The `quests` set (M16.2)

### 4.1 The record

One record per character, **id = the character GUID** (like `addons` and `avail`).

| Field | Values | Notes |
|---|---|---|
| `q` | list of entries `{ id, lv, g, f, z }` | `id` = quest id (1–999 999); `lv` = level (1–80; `difficultyLevel` if `level` is missing); `g` = suggested group (0–40); `f` = marks as bits: 1 elite, 2 daily, 4 ready to turn in, 8 failed; `z` = index into `zn` (0 = no header) |
| `zn` | list of 0–25 texts of 1–48 bytes | the log headers as written by the sender's client (usually zone names, but also *Class*, *Dungeon* and the like) |
| `lc` | `enUS`, `itIT`, … (4 characters) | the sender's client language: says which language `zn` and `t` are in (§8.4) |
| `t` | map `id → title` (1–96 bytes) | the title the sender's client gives to each quest in its log, in language `lc` (§6.3): the receiver's fallback when its client does not know the quest. Written by M16.2 |
| `part` | `1` or absent | some quests are under a collapsed header and are not known (§3.3) |
| `del` | `true` | the withdrawal: the log became empty, or it was written by a version that still had the switch (§5); no other field |

The character's level, class, online status and zone are **not** in the record: they come from the game roster (§9).

### 4.2 Limits

- At most `C_QuestLog.GetMaxNumQuests()` entries, and never more than **35** (the validation limit, which does not depend on the receiving client); entries with the same `id` are rejected.
- `maxBytes` = **6144** per record, in the `Config.EstimateSize` estimate (every number counts 8 bytes, every key too: much more than on the wire). M16.2 measurement (`Tests/test_questlog.lua`): 35 quests with 20 headers of 42 bytes and their titles estimate **5641 B**; the 2048 estimate of M16.1 would have held only 16. A larger record is rejected (reason `size`); one's own is shortened by removing first the longest `t` titles, then the longest `zn` texts (their quests stay without a zone), then the last entries.

### 4.3 Trust rules (QREC-01…QREC-05)

| # | Rule |
|---|---|
| QREC-01 | **First-hand or from an officer.** A record is accepted if the sender is the character itself or a character of **its account** (mutual list of `accounts`, NET-10, `Store:SameAccount(rec.id, rec.author)` like the census), or if an **officer** relays it (NET-11). A record for the character of another account, sent by a member who is not an officer, is rejected (reason `relay`): this is the M16.2 criterion |
| QREC-02 | **Form.** `id` is a player GUID; each entry has the five integers within their ranges; `z` not beyond `#zn`; texts cleaned and within limits; `lc` of 4 letters; a `del` with no other fields. A malformed entry makes the whole record rejected (reason `shape`), not just the entry |
| QREC-03 | **Guild characters only.** A record is accepted only if its character is in the receiver's roster; with the roster not yet read, it waits (`wait`, like `legacy`), and with the roster read and the character absent it is rejected (reason `left`) |
| QREC-04 | **The most recent wins**, with the usual rule (`rev`, then `time`, then the author's GUID): a whole log replaces the previous one, so a completed quest disappears at the next publication |
| QREC-05 | **Pace.** The receiver accepts at most 6 new records per hour per character first-hand beyond the pace of §4.4 (a modified client that sends more is ignored, reason `rate`); an officer's relays and synchronisation answers do not count |

### 4.4 When it goes out

- **Immediately, collected.** A log change (§3.4) makes one's own record be published after **10 seconds** with no other changes (turning in a quest and accepting the next go together), and at most **one publication every 60 seconds** per character (proposal, Q83). It goes out as a `REC` on `GUILD`, with the usual queue and the silence during bosses ([SPEC-14 §10](SPEC-14-calendar-raids-season.md#10-silenzio-durante-i-boss)).
- It is published **only if the content changes**: the list of ids, marks, zones and `part` (not the order of the log's rows).
- **At login**: it is published if the log read differs from one's own record, if one's own record is missing (new computer, deleted data) or if it is older than **24 hours**; so the age shown (§9.1) is at most a day for a character who plays, and a login with the same log costs nothing in the other hours.
- **An empty log is not a record** (correction before `v0.16.0`, §11.3): a character with no quests publishes nothing, neither at login nor afterwards; when the log becomes empty and one's own record had quests a single `del` goes out (small), and after that `del` a still-empty log sends nothing more, not even after 24 hours. Quests all under collapsed headers (`part`) are not an empty log and go out as before. For whoever looks nothing changes: a character with no quests has no rows in the page in either case.
- **At logout** nothing is sent: the earlier record stays valid, because the log does not change while the character is offline (owner).

### 4.5 Offline characters

Every client keeps the records it receives on `GUILD`, so whoever was online sees the characters who leave with their quests. Whoever arrives later (or has a new computer) receives them from the synchronisation of [SPEC-02 §4](SPEC-02-network-protocol.md#4-sincronizzazione): from the character's account, if one of its characters is online, otherwise from the **designated officer** (NET-04, NET-11).

The owner asked that "every client relay the records". With the trust rules a member who is not an officer **cannot** relay another account's record: the receiver could not tell it from a false record (QREC-01, the M16.2 criterion). The limit: in a guild without an officer with Accord online, a new client sees an offline character only when that character or one of its alts comes back online. The proposal is to keep the rule (SPEC-10 Q81).

### 4.6 Whoever leaves the guild

A character who is no longer in the roster **disappears**: from the page and the panel at once (the page shows only characters in the current roster), and its record is removed from the store at the first **complete** roster read that does not contain it (`Roster` with the `GetNumGuildMembers` count full, so a still-partial roster at login removes nobody). A record that arrives later for it is rejected (QREC-03). It comes back if it returns to the guild and publishes. The cleanup runs with the background roster ticker (PR #210), with no view open (QST-05).

No expiry by age while the character is in the guild (proposal, Q85): the log does not change while it is offline. A `del` expires after 60 days, like the other sets.

## 5. Sharing and *What I share* (M16.2)

- **Always on, no switch** (owner, 2026-11-30, [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md); before: `account.settings.shareQuests`, Q85). A saved value is ignored.
- A `del` from a previous version is accepted; on one's own characters the next read (at login or at the first log change) publishes again.
- **What I share** ([SPEC-11 §5](SPEC-11-data-trust.md#5-pannello-cosa-condivido-m76)), with `ShareModel.Add` and `def.feature = "quests"`: **Quest log** / *Diario delle missioni*, *the whole guild*; the content: how many quests, the first 5 with their level, when the last record went out; the text "Your active quests, with their level and zone header. Never your objectives or where you are."; *always shared*.

## 6. Titles (M16.3)

### 6.1 The owner's decision

Before (2026-11-26, 2026-11-28): English titles by default from a table bundled in Accord, built from QuestieDB Forever, with a switch for Italian. The M16.1 check found that QuestieDB's licence is not only GPL-3 and that it has no Italian (Q79, Q80).

**Owner's answer (2026-11-29, Q79)**: *"I would prefer to get it from the game if you can not use questie, but we are not gonna force people to download it, so our addon must work without other addons."* So **no title table**: Accord does not distribute titles, has no tool that builds them and does not read Questie or other addons (COM-09). The titles come **only from the game**, in the client language.

### 6.2 What QuestieDB has (checked 2026-11-29)

It stays as a note of why: no Italian titles (nine languages), English titles in `data/Forever/foreverQuestDB.lua`, a GPL-3 licence for only part of the content (the historical part is "all rights reserved in case of doubt"), rows that come from Wowhead. Nothing of QuestieDB goes into Accord.

### 6.3 Which title is shown

| 1st | 2nd | 3rd |
|---|---|---|
| the title from the **client** of whoever is looking: from their log if they have the quest, otherwise `C_QuestLog.GetTitleForQuestID`; if the client does not know it, `RequestLoadQuestByID` and the row is shown again at `QUEST_DATA_LOAD_RESULT` (`QUEST_TITLES_CHANGED`) | the title the **sender** put in their record (`t`, in the language `lc` of their client) | `Quest #<id>` / `Missione #<id>` |

- The requests to the client: at most 20 in 60 seconds, never more than once per id per session (until the interface reloads), only for the rows the page shows (the closed page asks nothing). The view says which rows it shows (`QuestTitle:Rows(ids)`, `Rows(nil)` when it closes); rows beyond the limit wait for a slot while they stay shown, those no longer shown are dropped. `QUEST_TITLES_CHANGED` fires when `QUEST_DATA_LOAD_RESULT` succeeds for a requested or shown id, collecting nearby answers. Whether Forever answers for every id is **[to verify]** (R33).
- **The sender's title**, when several records have the same quest: first the records in the language of the viewer's client, then all; the most frequent title wins, at equal frequency the first in order. Only valid records of characters in the guild count.
- No title is copied into the store: the client title appears as soon as the game has it. In demo the client is not read and not asked (§10): the made-up titles of the records apply.
- **The language.** The client title is in the game language: an Italian client shows titles in Italian (Q80), an English one in English. The M16.1 **language switch** (*English / Italiano*) **is gone**: without a table Accord has only the client language, and a switch that changes nothing would confuse. The sender's title can be in another language (`lc`); it is used only when the client has none.
- Search by name (§8.3) searches the shown title and the sender's title (M16.4).

### 6.4 Credits

No external source: nothing to add to the credits or to `docs/third-party.md` (QST-09).

## 7. Ideal level and colours (M16.4)

**The ideal range** of a quest is its level ±2: a level 24 quest is shown "Lv 24, ideal 22–26" / "Liv 24, ideale 22–26" (owner).

**The colour** is Accord's, **not** the game's (`GetQuestDifficultyColor` stays unused), with d = player level − quest level:

| d | Colour | Meaning |
|---|---|---|
| above +6 | gray | too easy |
| +3 to +6 | green | easy (the owner did not name this band: it reads as green) |
| 0 to +2 | green | in the ideal range |
| −1, −2 | yellow | in the ideal range, challenging |
| −3, −4 | orange | hard |
| −5 and below | red | the character is too low |

The table is **a single constant** (`Quests.COLOURS`, with thresholds), so changing it means changing one line. The colours are the theme's tones ([ui-style §9](ui-style.md#9-le-regole-di-material-3-adr-0027)), with the contrast of the Material 3 rules on every background; colour is never the only sign: the column also says the level, and the tooltip says the band in words.

The "player" is the **connected character** (`UnitLevel("player")`); the colour is recomputed at `PLAYER_LEVEL_UP`. In the panel (§9) each character row has the colour computed with **that character's** level.

## 8. The *Quests* page (M16.4)

### 8.1 The rows

One row per quest id (QST-01), with the columns of a sortable `Widgets.DataTable`:

| Column | Content |
|---|---|
| Title | the title of §6.3; the **elite** icon (mark `f` 1 of at least one character) and the **group** one with the number (`g` > 1); the *Daily* mark |
| Level | "Lv 24, ideal 22–26", in the colour of §7 |
| Zone | the header (§8.4) |
| Characters | how many characters have it (QST-01); with a mark if at least one is online |
| Ready | how many have it ready to turn in (*Ready* with the number), empty if none |

**Default order**: by number of characters, then by level, then by title (owner). A row's level is the most frequent one among the characters (usually the same for all); at equal frequency the lowest.

### 8.2 What goes in

The quests of every character **in the roster** with a valid, non-withdrawn record, including one's own characters (also the connected one) and the offline ones. Never a member without a record (QST-02): the empty page says *No quests shared yet. Members with Accord share their quest log automatically.*

### 8.3 Filters, search, grouping

In the toolbar, as filter chips (ui-style §9: no third navigation level):

- **search** by name (§6.3), also from the command `/accord quests <text>`;
- **Group by zone** / *Raggruppa per zona*: rows under a header per zone, as in the game's log (§8.4), zones in alphabetical order, *Other* at the bottom;
- **Online** / *Online*: only the quests of at least one online character;
- **I have it too** / *Ce l'ho anch'io*: only the quests that the **connected character** also has (Q86);
- **Elite or group** / *Élite o di gruppo*: only those with the elite mark or with `g` > 1;
- **Suited to my level** / *Adatte al mio livello*: only those with the player in the **ideal range** (d from −2 to +2, Q86);
- **Hide gray** / *Nascondi le grigie*: removes the gray ones for the player (owner: optional).

Filters combine (all must hold) and are remembered per character (`char.questView`). The row's count stays that of all characters even with *Online* on; the panel marks the online ones.

**Since issue #383**: each filter has its icon before the name (*Group by zone* `location_on`, *Online* `sensors`, *I have it too* `person`, *Elite or group* `star`, *Suited to my level* `person_check`, *Hide gray* `filter_alt`; table `QuestsView.CHIP_ICONS`, prefix `questchip` of [ui-icons](ui-icons.md)) and a tooltip that says what it does; all have the same look, that of the shared chip (`Widgets.Chip`, which issue #390 makes a check mark across the addon). At the end of the same row, on the right, the ***Table*** / ***Detailed*** switch (§9.5).

### 8.4 The zone and the sender's language

The log header is a text from the **sender's** client, in their language (`lc`): the same place can be "Elwynn Forest" for one and "Foresta di Elwynn" for another. Proposal (Q84): a row's zone is the header of the **connected character**, if it has the quest; otherwise the most frequent header among the characters **with the same client language** as the viewer; otherwise the most frequent overall. Zones are grouped by text; two languages can therefore give two groups for the same place, and the row goes into only one anyway.

### 8.5 The Action Center and notices

M16 adds no Action Center rows and no notices: a companion's quest is not something that waits for the player. An idea for later (a notice when an online companion accepts a quest I also have) stays out (§12).

### 8.6 How it is built (M16.4)

`Data/Quests.lua` is the model (rows, characters of each row, colours, filters, zones), `UI/Quests.lua` the page. The state is in `char.questView` (`search`, `byZone`, `online`, `mine`, `group`, `suited`, `hideGray`, `sort`). The marks after the title use icons **already in the atlas** (`crown` elite, `group` with the number, `refresh` daily; the `fiber_manual_record` dot for whoever is online): no new icon. The level colours are five theme tokens, `quest-gray`, `quest-green`, `quest-yellow`, `quest-orange`, `quest-red`, with at least 4.5:1 on every surface and on the chosen row in the three themes (`Tests/test_theme.lua`). With *Group by zone* the headers are table rows: sorting reorders the quests inside each zone and leaves the zones where they are. For `QuestTitle:Rows` the page gives only the rows **on screen** (also after a scroll) and `Rows(nil)` when it closes. The panel of §9 is registered with `QuestsView:SetPanel`. The toolbar's search box, shared by the pages, shows this page's search while it is open. Not tried in the real client.

## 9. The characters panel (M16.5)

### 9.1 The rows

A click on a row opens the panel on the right, like the member card ([SPEC-05 §2](SPEC-05-roster-alts-contacts.md#2-scheda-membro)), with the title, the level and the ideal range of the quest, and **one row per character** that has it (owner):

- **name**, **level** (in the colour of §7 for that character) and **class** (the class colour), from the roster;
- **online** or **offline**; the **zone** if online (`GetGuildRosterInfo`, which the game already gives for every member: Accord does not send it);
- **Ready to turn in** / *Pronta da consegnare*, and *Failed* if failed;
- **the age of the data**: for an online character "now"; for an offline one the time since the record (`time`), with the age widget of [SPEC-11 §1.2](SPEC-11-data-trust.md#12-letà) ("2 h ago", "3 days ago");
- the note *Some quests are hidden in a collapsed header* if its record has `part` (§3.3).

Order: online first, then by level close to the player's, then by name. Alts of the same account are shown as separate rows (QST-01) with the account mark of SPEC-05.

### 9.2 *Whisper* and *Invite*

- **Whisper** / *Sussurra*: opens the chat line with the name (like the member card); for everyone, also offline (the game will say they are not connected).
- **Invite** / *Invita*: invites to the group through `Compat` (the same call as the M9 group finder, [SPEC-13 §6.6](SPEC-13-action-center-notices.md#66-accettare-e-invitare)), **only for online characters** not already in the group, and never during combat (the M16.5 criterion). Absent for one's own character.
- At most **one filled button** per page (ui-style §9): in the rows *Invite* is tonal and *Whisper* is a text button.

### 9.3 *Find a group for this quest*

At the bottom of the panel, only with `groups` on: opens the guild group finder ([SPEC-13 §6](SPEC-13-action-center-notices.md#6-cercagruppi-della-gilda-m96m97); in M18 the one that replaces it) with the type *quest* and the quest **title** already written, in the form of a new post. It publishes nothing by itself: the post goes out from the player's click.

### 9.4 How it is built (M16.5)

`UI/QuestHolders.lua` is the panel, registered with `QuestsView:SetPanel`; `Panel.Describe` is a plain function (tested offline) and `Quests.SortHolders` gives the order of §9.1. It is a side sheet like the member card: a window next to the Accord one (same placement, `MemberCard.PlaceDetached`); in the Guild window panel it sits under the chips, to the right of the table (which narrows) if wide, otherwise above with *Back*. The account mark is *main* or *alt*; one's own character says *you* and has no buttons. The age uses `Widgets.Provenance` (for an online one "now", i.e. *just now*), and is redrawn every 30 seconds. *Whisper* and *Invite* use the spelling of `Transport.WhisperTarget` (otherwise the roster name) and re-check at the click: online, not in group, not in combat, `CanInvite`; the result is written at the bottom of the panel. *Find a group* uses `GroupsView:Compose("quest", title)`: the form of a new post (title cut to 40 bytes), even with an open post, which stays as it is until the player publishes (and confirms the replacement). Not tried in the real client.

Since issue #383 *Find a group* also passes the quest's **ideal band** (`Compose("quest", title, { min, max })`): the *Create group* form opens with the type *Quest*, the quest as the activity, that band (narrowed within the activity's) and the character's role, and *Create* remains to be pressed ([SPEC-22 §7.6](SPEC-22-group-finder.md#76-create-group)).

### 9.5 Rows that open (issue #383)

The owner (2026-12-02) wants the characters **inside the table**. A switch in the filter row chooses between two modes, remembered per character (`char.questView.tableMode`, [SPEC-10](SPEC-10-risks-open-questions.md) Q253). Since issue #441 the two names are swapped (names only: behaviour, default and saved choice do not change):

- ***Table*** (the default): a click on a quest **opens its row** and shows below the characters that have it, with the ▸ / ▾ mark before the title; **one quest open at a time** (accordion): opening another closes the first, a second click closes it. One row per character, in the order of §9.1: the name in the class colour, the level in the colour of §7, the class, the account mark, online and the zone, *Ready to turn in* or *Failed*, the `part` note, and on the right *Whisper* and *Invite* with the rules of §9.2. The last row has *Find a group for this quest* (opens the *Create group* form already filled in, §9.4), the note *Some quests are hidden in a collapsed header* if a character has `part`, and the outcome of the last click. No panel on the right. Rows are 40 points tall.
- ***Detailed***: the compact table of §8 with the panel of §9.1–§9.4, as before.

*How it is built*: the rows under a quest are level 2 rows of the same `Widgets.DataTable` (zone headers are level 0, quests level 1): a sort keeps them under their quest. The row itself draws them (`rowUpdate`); the data come from `QuestHolders.Describe`, the clicks from `QuestHolders:Whisper`, `:Invite` and `:FindGroup(row)`. Not tried in the real client.

## 10. Appearance, diagnostics, demo, backup

- **Appearance**: everything according to [ui-style §9](ui-style.md#9-le-regole-di-material-3-adr-0027) (Material 3, [ADR 0027](../adr/0027-material-3-rules-adapted-to-accord.md)). The page is a tab of the Groups row; the list is a sortable `Widgets.DataTable`; the filters are chips. Icons are Material Symbols (§9.10): M16.4 used those already in the atlas (§8.6), none new. `Tests/test_ui_m3.lua` opens the page and the panel in the three themes.
- **`/accord debug`**: the `quests` records held, how many characters and how many distinct quests; rejections by reason (`relay`, `shape`, `left`, `rate`, `size`); one's own publications of the last hour and those avoided because they were equal; the title requests to the client and the answers. Never names, GUIDs, titles or zones (SPEC-09 §6).
- **Demo** (M7.4, `Data/Demo.lua`, only with `quests` on): M16.4 gives made-up logs to about ten characters of the fake guild (some quests in common, an elite group one, a daily, one ready to turn in, offline characters with different ages); the titles are made up, not from the table. In the demo nothing is read from the real log and nothing is sent.
- **Backup** (M7.5): nothing (§2.5).

## 11. Traffic

### 11.1 Estimate

For the 50-client guild of [SPEC-02 §4](SPEC-02-network-protocol.md#4-sincronizzazione):

| Part | Where it travels | Estimate |
|---|---|---|
| Switches, filters, titles from the client | nowhere | 0 |
| One record | `REC` on `GUILD` | about 600 B before compression for a full log (25 quests, 10 headers), less on the wire |
| A character doing quests | `GUILD` | one change every 3–5 minutes, collected (§4.4): 12 to 20 records an hour, i.e. **120 to 200 B/min** while doing quests, below the busiest client's limit |
| The guild | `GUILD` | with 15 characters out of 50 doing quests, about **50 B/min** on average per client; with the guild still (raid, city) almost nothing |
| Login | `GUILD` | at most one record a day per character, if the log has not changed (§4.4) |
| The first exchange | `WHISPER` (send) or `GUILD` (answer to the request) | a new client receives all the records: with 100 characters about 40–60 KB once, like the M15.6 builds (68 KB measured) |
| `qs` digest | `HELLO`, `BHELLO`, `DIGEST` | 11 bytes per author with a `quests` record, plus the field name |

Today's average with the guild on the move is close to the 450 B/min limit ([SPEC-09 §7](SPEC-09-quality-release.md#7-budget-di-traffico-condiviso-m10)): the roughly 50 B/min of M16 is the biggest item since M10. QST-07: if the M16.2 measurement exceeds the limit, first the pace is reduced (at most one publication every 3 minutes after the first of a period of changes; the first stays "immediate"), then the owner is asked (Q83).

### 11.2 The `qs` digest

The `quests` set does not exist for any already released client (up to `v0.15.0`): by the rule of SPEC-02 §4 ("a set that an already released client does not know never enters an existing digest type") it has a **digest type of its own** (QST-08), sent with the `quests` switch on, **even empty** (so that whoever knows it is distinguished from whoever does not):

| Set | `summary` in `Net/Store.lua` | Field in `HELLO` and `DIGEST` | Field in `BHELLO` | Author key (proposal) | Born in |
|---|---|---|---|---|---|
| `quests` | `"quests"` | `qs` | `qsb`, **4 blocks** (M16.2 measurement) | `">" .. GUID` | M16.2 |

The key character is confirmed at the step among the unused ones (today `+ # % $ & ~ ^ = ! * ? @ <`). **Never** the census's `summary = "extra"`, nor `econ`, `bulletin`, `auction` or the six of M15. Sending, requesting and relaying are those of SPEC-02 §4.2 and §4.3 (`Sync.OWN`, like M15), with sending by `WHISPER` (unlike the handbook): the records are small.

**The blocks.** Unlike the M15 sets, `quests` has **one author per character** with Accord, and the records change often: with a single block, every change in a large guild would make everyone send the `DIGEST` of all the authors. For this reason the proposal is 6 blocks (the census has 12). But the 1000-author `BHELLO` measured **617 B** in M15.6 against the **640 B** limit ([SPEC-11 §6.5](SPEC-11-data-trust.md#65-la-prova-dei-1000-accessi)), and 6 blocks add about 30 bytes: it goes over. M16.2 measures the `BHELLO` with `qsb`; if it exceeds 640 B the SPEC-10 Q75 proposal applies first (the blocks of `cmb`, `qzb`, `ssb` only when not empty), and if that is not enough the limit goes to **720 B** (still 3 AceComm pieces) as proposed in Q75 and Q82. No existing digest changes form.

**M16.2 measurement** (`Tests/test_questlog.lua`, 1000 authors all with a log and every other digest full): without `qsb` the `BHELLO` is **617 B**, with 6 blocks **645 B** (over 640), with **4 blocks 637 B**. Q75 (`cmb`, `qzb`, `ssb` only when not empty) does not lower the worst case, where those digests are not empty, and would ask the receiver to read an absent field as empty; the 720 B limit is not needed. `qsb` therefore has **4 blocks**: a change in a large guild makes a quarter of the authors' `DIGEST` be requested.

### 11.3 Measurements

M16.2 measures in the simulator (`Tests/test_sync_sim.lua`, the M10.8 scenario: 50 clients, 45 minutes, logins and logouts) with 15 characters doing quests, one change every 3 minutes each; and a new client receiving 100 records while their characters are offline (only the designated officer and the accounts deliver). The test enforces the limits of [SPEC-09 §7](SPEC-09-quality-release.md#7-budget-di-traffico-condiviso-m10), checks that a client without `quests` (or a fake `v0.15.0`) neither receives nor sends anything of the set beyond the `REC`s on `GUILD`, which it ignores, and that its earlier digests stay equal to those of a new client; it measures the 1000-author `BHELLO` with all the digests, `qsb` included. The measured numbers replace the estimates of §11.1 in this section.

**M16.6 measurement, with the switch on** (2026-11-29, fake client logs **empty**; in brackets the same tests with `quests` off): the QST-07 limit is **exceeded** in the simulator. It stays open (Q83): no pace or limit was changed.

| Test | Measurement | Limit |
|---|---|---|
| `test_sync_sim`, 50 clients, average with the guild on the move | 532 B/min (431) | 450 |
| `test_sync_sim`, bytes per login | 8.5 KB (9.2 KB: already over before M16) | 8 KB |
| `test_mentors`, first exchange, average | 669 B/min (below the limit) | 600 |
| `test_recipe_sync`, late login with 400 recipes | 8839 B (below the limit) | 8 KB |

In addition, in `test_sync_sim` two cases with few clients failed only with `quests` on: whoever joins later was not aligned in the expected time, and in one the `quests` record of an author who comes back reached another client only about 14 minutes after the test's 120 seconds expired.

**The causes and the fix** (before `v0.16.0`, 2026-11-29). The pace of §4.4 was not the cause (with empty logs no change starts), nor were the empty `qs`/`qsb` fields (a few bytes per `HELLO`):

1. **An empty log made a record.** Every character published an empty `quests` record at login: 50 more authors in the `qs` digests, in the `DIGEST`s and in the first exchange of every new client, and a record still in flight when a test with few clients checks alignment 20 seconds after a login (the cause of the first case). Now an empty log is not a record (§4.4).
2. **The returning author was not queried.** Whoever receives a `HELLO` asks the author for the records it has newer (SPEC-02 §4 point 3), but for the `Sync.OWN` types (M15 and M16) the author's own voice did not count: a member who is not an officer received no request, and the client behind waited for its own next `HELLO` (15–20 minutes) for the author to send it the records (the cause of the second case). Now the request goes out at once, as for the older types.

No limit, pace or digest format changes; `qs` is still sent even when empty (§11.2). **Measurement after the fix** (same tests, `quests` on, empty logs):

| Test | Before (M16.6) | After | Limit |
|---|---|---|---|
| `test_sync_sim`, 50 clients, average with the guild on the move | 532 B/min | **431 B/min** (as with `quests` off) | 450 |
| `test_sync_sim`, bytes per login | 8.5 KB | 9.2 KB (as with `quests` off) | 8 KB |
| `test_mentors`, first exchange, average | 669 B/min | **544 B/min** | 600 |
| `test_recipe_sync`, late login with 400 recipes | 8839 B | **6.1 KB** | 8 KB |
| `test_sync_sim`, the two cases with few clients | fail | **pass** | |

**The bytes per login stay over the limit**, as already before M16 and unrelated to `quests`: with 1% of messages lost a couple of records reach some clients only with the next `HELLO` round (the convergence after the last login measures 1200 s, within the 25 minutes allowed), and the measurement divides by the logins all the traffic of those 20 minutes, background `HELLO`s included (about 72 B/min per client with an aligned guild). It stays open: either the repair of a lost `REC` becomes faster, or the measurement counts only the traffic caused by logins; neither was changed in this fix.

The measurement with **full** logs (15 characters doing quests, one change every 3 minutes, §11.3 above) is still to be done in the simulator.

## 12. What stays out

- **Objective progress** (5/8), quest texts, rewards: after M16 (owner).
- **Where** the characters are beyond the zone the game already shows in the roster; no coordinates, no map (SPEC-00 §3).
- **Available quests** (not yet accepted), chains, quests completed in the past: M19 (Personal) shows the quests of one's own characters; the guild sees only the active logs.
- **No action on the log** (QST-06): Accord does not accept, share or abandon quests and does not open headers.
- **No other addon**: Accord does not read Questie or other quest addons (COM-09) and does not distribute their data: the titles come from the game (§6, Q79).
- **No notice** for companions' quests (§8.5), no minimum level (§3.1, Q86).

## 13. Tests per step

| Step | File | Cases |
|---|---|---|
| M16.2 | `Tests/test_questlog.lua`, `Tests/test_features.lua` | reading the fake log: headers, hidden, internal and task quests out; daily, elite, group, ready and failed ones with their mark; collapsed headers (§3.3) and `part`; the empty log at login does not publish at once; a completed or abandoned quest leaves the record at the next publication (M16.2 criterion); a false record for the character of another account sent by a member is rejected, from an officer it is accepted (M16.2 criterion); form, 35 entries, `maxBytes`; the pace (10 s, 60 s, no publication if equal, login and the 24 hours); withdrawal with `del` for all the account's characters and turning back on; the former member removed only with the complete roster and rejected afterwards; everything in the background with no open view (QST-05, like `Tests/test_background.lua`); none of the QST-06 calls (the fake functions fail the test); traffic and `BHELLO` (§11.3); a fake `v0.15` client; switch off |
| M16.3 | `Tests/test_quest_titles.lua` | the client's title, then the sender's (`t`), then `Quest #<id>`, and the switch to the client's title when the game loads it (M16.3 criterion); the choice among the titles of several senders; the requests to the client (at most 20 a minute, one per id, only for the rows shown); a fake English client and an Italian one; switch off |
| M16.4 | `Tests/test_quests.lua`, `Tests/test_ui_m3.lua` | two characters with the same quest make one row that counts 2 (M16.4 criterion); the colour follows the table of §7 for the player's level at every threshold (M16.4 criterion); the ideal range; the order by count; each filter and their sum; search in the shown title and the sender's; grouping by zone with different languages (§8.4); a member without a record does not appear; the demo; the page in the three themes; switch off |
| M16.5 | `Tests/test_quests.lua`, `Tests/test_ui_m3.lua` | offline characters show the data age; *Invite* only for online ones, not for oneself nor for whoever is already in the group, never in combat (M16.5 criterion); *Whisper*; *Find a group for this quest* fills the group finder form and publishes nothing; the button absent without `groups` |

## 14. What remains to verify in the client

In the M16.6 trial (`docs/checklists/M16.md`):

- the exit criterion with two computers: accepting, completing and abandoning a quest; a character who leaves stays with their quests and the right age; a client that joins later sees it (from the account or from an officer);
- `C_QuestLog.GetInfo` on Forever: the fields `level`, `suggestedGroup`, `frequency`, `isHidden`, `isInternalOnly`; `IsEliteQuest` and `GetQuestTagInfo` for an elite quest; `ReadyForTurnIn`; collapsed headers (R32);
- `GetTitleForQuestID` for a quest that is not in the log, before and after `RequestLoadQuestByID`, with the client in English and in Italian (R33);
- `GetMaxNumQuests` on Forever (the log limit), and the empty log at login;
- *Invite* and *Whisper* from the panel, also with a character of another realm;
- the page and the panel in the narrow panel of the Guild window and in the three themes;
- the traffic of an evening of quests with `/accord debug` (QST-07).
