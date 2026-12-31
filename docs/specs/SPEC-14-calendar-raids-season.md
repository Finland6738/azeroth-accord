# SPEC-14: Calendar, raids and the season roster

Specification of milestone M10 ([roadmap](../roadmap/M10-calendar-raids.md)): the **season roster** (each raider declares once per season what they play), **events and sign-ups on the game's calendar**, the **import of Raid-Helper events** from Discord, the **bench and the composition**, the **availability map** and the **PvP and world rallies**. Everything works **together with** the raid and loot addons the guild already uses, never against them ([ADR 0022](../adr/0022-integrations-with-raid-and-loot-addons.md)). Each section names the step that builds it. The choices that belong to the owner are in [SPEC-10](SPEC-10-risks-open-questions.md) (Q20–Q25): the owner accepted them as proposed (2026-11-25).

Code names, fields and interface texts are in English (with the Italian translation in `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). The times of records are server times in seconds (`Compat.ServerTime()`); the dates of events are those of the game's calendar (realm time).

> **Partly superseded since M32.7b** (merged after the change-over M31.4 and `v1.0.0`) by [SPEC-30](SPEC-30-guild-events.md) and [ADR 0049](../adr/0049-guild-events-in-accord-attendance-and-warnings-by-officers.md) (issue [#710](https://github.com/Finland6738/azeroth-accord/issues/710)): RAID-02, RAID-05, §5 (events and sign-ups on the game's calendar, the set `raidev`), §6.2, §6.4 to §6.6 (the import of Raid-Helper into the old page and the calendar) and §7.2 (the line-up record `C:`) no longer describe the addon; each is marked *Superseded* and kept as it was written. What stays: the source and the providers (§3), the season roster (§4), the reader and the matching of Raid-Helper (§6.1, §6.3, used by the paste of SPEC-30 §10.2), the target composition (§7.1), FDCP as the source (§7.3, as SPEC-30 EVT-39), the rule of *Fill line-up* (§7.4, used by *Fill by role*), the availability map (§8), the rallies (§9) and the silence during bosses (§10). The texts *Events view* and `/accord events` below mean the old page: `/accord events` opens *Schedule* now.

## 1. Principles

The owner's integration rules (2026-11-24, [M10](../roadmap/M10-calendar-raids.md#integration-rules-owner-2026-11-24)) apply to every step:

| # | Rule | What it means here |
|---|---|---|
| RAID-01 | **One source per datum** | the season roster, the lineup and the bench (`raid`) belong to Accord **or** to FDCP, according to the `sources` record of `guildcfg` chosen by the officers (§3); never a guess by each client |
| RAID-02 | *(Superseded since M32.7b: SPEC-30, ADR 0049.)* **The game's calendar is the common ground** | events and responses are read and written in the game's calendar (§5); an addon-only event exists only without a calendar and says so |
| RAID-03 | **Read-only integrations** | Accord reads another addon only from its public versioned API (level 1); it never writes its data nor reads its SavedVariables; level 2 never |
| RAID-04 | **No loot engine** | no score, priority or assignment of items (SPEC-10 Q6) |
| RAID-05 | *(Superseded since M32.7b: officers record the attendance of the guild events, SPEC-30 §7.1.)* **No attendance** | Accord neither records nor sends who was at a raid; the availability map (§8) counts only online presence |
| RAID-06 | **Only loot and raid-roster addons** | no other guild manager is recognised or read |
| RAID-07 | **Discord only by pasting** | no connection to Discord or to a bot: the Raid-Helper event enters as text pasted by an officer and comes back as text to paste (§6) |
| RAID-08 | **Shared traffic** | Accord and the other addons send on the same channels with the same server limits ([SPEC-09 §7](SPEC-09-quality-release.md#7-shared-traffic-budget-m10)); silence during bosses (§10) |

## 2. Modules, switch, local data

### 2.1 Switch

Since M10.3, M10 has a switch of its own, `season`, in [`Core/Features.lua`](../../AzerothAccord/Core/Features.lua), separate from `raid` so that M10 can be released as `v0.10.0` before M11 is complete. `season` covers M10.2 (recognition of addons, choice of the season roster source, `guildcfg` set), M10.3 (`season` set, *Season* view, `/accord season`) and the following steps; it is **on** since step M10.10 (2026-11-26), which completed M10 in the code. `raid` stays for the M11 functions read from FDCP (*Raid* view, `/accord raid`, the `loot` source, *Loot (FDCP)* in the member card) and is off until M11 is complete; `raid` on also turns `season` on (`Features.IMPLIES`), because M11 rests on M10. With `season` on and `raid` off the *Season* view also shows the choice of the `raid` source, FDCP's pool (the rows of M11.7) and the section *Raid and loot addons in the guild*; `SetSource("loot", …)` answers `false, "off"`; FDCP registers its callbacks only if the `raid` source is FDCP. `season` off means, besides what is already written in ADR 0022 point 10: no *Season*, *Events* or *Availability* view, no new command, the sets `guildcfg`, `season`, `raidev`, `avail` and `rally` are neither accepted nor sent (`feature = "season"` in the definition of `Net/Store.lua`), no call to `C_Calendar`, no rally: as in `v0.9.0`. As with the other switches, modules ask `Features.On("season")` when they act, tests turn it on or off, and `Tests/test_features.lua` and `Tests/test_season.lua` check that nothing is shown or sent while it is off.

**Since 2026-12-27 the *Season* view is hidden from the interface** (owner; `View.HIDDEN` in `UI/Season.lua`, as the *Raid* view since 2026-12-22): no rail entry, no help line for `/accord season`, no setup row, no welcome item, no link from the handbook. The switch, the sets, the sync and the code are unchanged; what this specification says of the view holds again when `View.HIDDEN` is false.

### 2.2 New files

| File | Content | Step |
|---|---|---|
| `Data/Specs.lua` | the table of classes and specialisations of the base game, with the default role (§4.3) | M10.3 |
| `Data/Season.lua` | season and declarations, the `OWN` provider of `Integrations` (§4) | M10.3 |
| `UI/Season.lua` | the *Season* view: the own declaration, the list, the counts for officers, the export (§4.6) | M10.3, M10.4 |
| `Data/Calendar.lua` | reading guild events and responses, the own response, addon-only events (§5) | M10.5 |
| `Data/RaidHelperText.lua` | the reader of the pasted text, JSON and CSV (§6.1) | M10.6 |
| `Data/RaidHelper.lua` | matching, `H:` records, comparison, copy into the calendar, row in the Action Center (§6) | M10.6 |
| `UI/RaidHelperBox.lua` | the box where the officer pastes, checks and imports (§6) | M10.6 |
| `Data/Composition.lua` | target composition, season roster counts (§4.5, §7.1); lineup and bench (§7.2) | M10.4, M10.7 |
| `UI/Events.lua` | the *Events* view: list, detail, sign-up, import, composition | M10.5–M10.7 |
| `Data/Availability.lua`, `UI/Availability.lua` | the availability map (§8) | M10.8 |
| `Data/Rallies.lua`, `UI/Rallies.lua` | the rallies (§9): a page of the *Events* view, a notice and the Action Center | M10.9 |

The **Raid** view of M11.7 (`UI/Raid.lua`) remains the place for choosing sources and reading FDCP; *Season* and *Events* sit beside it. The **Availability** page (§8) sits under the **Groups** destination, after Rallies (owner, 2026-12-19, issue #754; before it was under Raid; the label, the `season` switch, the data, the command and the icon are unchanged). `Config.VIEWS` adds `season`, `events`, `availability`. Commands: `/accord season`, `/accord events`, `/accord availability` (with the switch off they answer like an unknown command).

### 2.3 Bus events

`SEASON_CHANGED()` (season opened or closed, declaration arrived or written, source changed), `CALENDAR_CHANGED()` (calendar events or responses re-read), `EVENT_CHANGED(key)` (an event: responses, roles, import, composition), `AVAILABILITY_CHANGED()`, `RALLY_CHANGED(id)`. They are added to the header of `Core/Bus.lua`.

### 2.4 Settings

No schema migration: the new keys are added where missing, with their default, at first use.

| Key | Type and default | Section |
|---|---|---|
| `GuildKey:Data().raidHelper` | `{ manual = { [normalised name] = GUID }, imports = { [id] = { unmatched = { names }, at } } }`, only on the officer's computer (SPEC-10 Q22) | §6.4 |
| `AzerothAccordDB.avail` | `{ weeks = { [week] = { [hour of the week] = minutes } } }` per account, 8 weeks | §8.1 |

## 3. The source and the providers (M10.2, M10.3)

### 3.1 The source

The source is the `sources` record of `guildcfg` ([SPEC-03 §8](SPEC-03-data-model.md#8-guild-settings-guildcfg)), already built in M10.2: `raid` = `accord` | `fdcp`, `loot` = `none` | `fdcp`, written only by officers, the same for everyone. M10 does not change its values. What depends on the `raid` source:

| Datum | With `accord` | With `fdcp` |
|---|---|---|
| Season and declarations (MS1, MS2, OS, note) | Accord's `season` set (§4) | FDCP's `GetSeason()` and `GetPool()` (level 1) or the *Open FDCP* button (level 0); Accord neither asks for nor accepts declarations of its own |
| Lineup and bench of a night | `C:` record of `raidev` (§7) | FDCP's `GetNight()`, read-only; on an FDCP member's client it does not give the night (§3.3) |
| Target composition | `target` record of `guildcfg` (§7.1) | same: it is an Accord setting, used only to compare |

Not dependent on the source: **events and responses** (always the game's calendar, §5), the **Raid-Helper import** (§6, which writes into the calendar), the **availability map** (§8) and the **rallies** (§9). FDCP has none of these data of its own: it reads responses from the calendar like Accord.

**Changing source.** Switching from `accord` to `fdcp` hides Accord's declarations and compositions but does not delete them: switching back to `accord` they reappear, with the season that was open. During a season the change is possible (the officer decides), and the *Raid* view says so with a notice: "Season declarations kept in Accord stay hidden while FDCP is the source".

### 3.2 The providers' interface

`Integrations:Provider("raid")` gives `Integrations.OWN` (filled by `Data/Season.lua` in M10.3) or `ns.FDCP`. The two do **not** have the same interface: in common they have only `Season()` and `Entry(name)` (RAID-03); `nil` means "not on this client", never "empty":

| Function | `OWN` | `ns.FDCP` |
|---|---|---|
| `Season()` | `{ id, name, state = "OPEN" \| "CLOSED", start }` | `{ id, name, state, updated, asOf }` |
| `Entry(name)` | `{ name, guid?, class, role, ms1, ms2?, os?, note?, unsure? }` for that name, in the open season | the pool entry converted with `Composition.FromPool` (an alt gives that of its main, even if inactive) |
| `id`, `Level()` | `"accord"`; `1`, or `nil` with seasons off | not present (the level is given by `Integrations:Detect("fdcp")`) |
| `Entries()`, `CanDeclare()`, `Gaps()` (`Lineup(eventKey)` until M32.7b) | the entries of the current season, whether one can declare, `{}` (the composition of an old event until M32.7b) | not present: `Pool()` and `Night()` do the part of `Entries` and `Lineup` |

With FDCP as the source `UI/Season.lua`, `UI/Events.lua` and the other readers call the functions of `ns.FDCP` directly. Gaps in FDCP's data are stated in one line ("FDCP shows MS2 and OS to officers only"), never as an empty column.

### 3.3 FDCP as the source

With `raid = fdcp` and FDCP at level 1 (`API_VERSION == 1`): the season is that of `GetSeason()`, the roster is `GetPool()` (mains with `ms1`, `ms2`, `os`, `role`, `status`, `alts`, `avail`; on a member's client only active mains, without `ms2`, `os`, `avail`), the night is `GetNight()` (only on an officer's client). At level 0 Accord shows only the *Open FDCP* button and the season's name if there is one. Accord does not open, close or change an FDCP season. Every field of FDCP's tables is read in a protected way (absent, of the wrong type or unreadable counts as missing) and every text loses the `|` character (#476). FDCP writes a player as `Name-Surname-Forever` or `Name Surname-Forever`: names become `Name Surname` as they are read ([SPEC-11 §6.6](SPEC-11-data-trust.md#66-names-with-a-space)), and the own credits are asked with the whole name. What more FDCP would need is in the [request for FDCP's API](../integrations/FDCP-API-requests.md) (SPEC-10 Q10).

### 3.4 Who has the addons in the guild (M10.2)

At the bottom the *Raid* view has the section **Raid and loot addons in the guild**: for each addon in `Integrations.KNOWN` (loot and raid roster only, rule 6) the recognition on this client (state, version, level, folder name confirmed or not) and, from the addon census of M9.9 through `Integrations:Holders(id)`, how many members who share their list have it loaded, out of how many, with the versions. **Who** has it, by name, follows the rules of `Census:Who` ([SPEC-13 §8.4](SPEC-13-action-center-notices.md), SPEC-10 Q11 and Q17): officers and the Guild Master see everyone, the others only their own entry. With the census off, nobody sharing yet, or the player not sharing, a line says so instead of an empty table. The section writes nothing and sends nothing; it is behind the `raid` switch like the rest of the view.

## 4. The season roster (M10.3, M10.4)

The owner's model (2026-11-19): the season roster **is not a sign-up and is not an attendance register**. It says what each raider plays for the whole season: **MS1** mandatory (main specialisation with its role), **MS2** optional (a second one accepted for the whole season, if the raid needs it), **OS** optional (one that the player would like to play, that the raid will not ask for), **a free note** (for example availability); "not sure yet" is a valid answer. The declaration holds for the season, because loot follows the declared specialisation. Declaring is optional.

### 4.1 The `season` set

A set synchronised on `GUILD` like the others, with two kinds of record:

| Record | Id | Fields | Who writes |
|---|---|---|---|
| Season | `S:<n>` (`n` integer from 1, increasing) | `kind = "season"`, `n`, `name` (1–32 characters), `start` (day, `YYYYMMDD`), `opened` (time of opening), `closed` (time, optional; a closed season is not reopened) | only officers and Guild Master (NET-12, `authorAny`: stays valid if the officer loses their rank) |
| Declaration | `E:<n>:<GUID>` (`GUID` = the declared character) | `kind = "entry"`, `n`, `class` (`classFile`), `ms1 = { spec, role }`, `ms2 = { spec, role }` (optional), `os = { spec, role }` (optional), `note` (0–80 characters), `unsure` (boolean), `first` (time of the first write), `conv` (`true` after the passage from `unsure`) | only the character's account (§4.2) |

Maximum size of a record 512 bytes. No other kind of record is accepted (`owner`).

**The current season** is the record `S:<n>` with the highest `n` and without `closed`. **Opening a season** (an officer, M10.3) writes `S:<n+1>` and closes the previous one (`closed` = now) in the same operation; two officers opening together write the same id and the most recent version wins (§3 of SPEC-02). A newly opened season is **empty**: no declaration is copied from the previous one. Closed seasons stay **readable** (chosen from a menu of the view) with their declarations.

**Retention**: the current season and the 3 previous ones are kept (with their declarations); an older season is deleted 30 days after the opening (`opened`) of the season 4 places later. It is the answer to SPEC-10 Q20, decided by the owner as proposed (2026-11-25).

### 4.2 Trust rules (SEA-01…SEA-06)

- **SEA-01 Only one's own entry.** A declaration `E:<n>:<GUID>` is accepted only if its author is `GUID` or a character of the **same account** with the reciprocal list (NET-10, [SPEC-02 §6](SPEC-02-network-protocol.md#6-trust-and-integrity)); with an officer's relay (NET-11) if the author is not online, but the content must still be the author's (`rev` and `time` do not change). A false entry, that is written by someone who is not of the character's account, is rejected with the reason `owner`, and an entry by an officer for another member too: **nobody writes another's entry**, officers included (roadmap M10.3).
- **SEA-02 Locked for the season.** After the first write, `ms1`, `ms2`, `os`, `class` no longer change while season `n` stays the current one: a version with a higher `rev` that changes them is rejected (`locked`), like the content of bank requests ([SPEC-03 §7](SPEC-03-data-model.md#7-bank-requests-bankreq)). Exceptions, decided by the owner as proposed in SPEC-10 Q20 (2026-11-25): the entry can be corrected freely for **30 minutes** after `first` (typos; the check uses the new version's `time` minus `first`, both the author's, so it is only an interface rule against mistakes, not against a malicious client that lies about the time, which stays within the one-hour-in-the-future limit of SPEC-02 §6); an `unsure = true` entry can become **once** a real declaration (then `first` restarts); the **note** can always be changed. `first` never changes afterwards, except for the passage from `unsure`.
- **SEA-03 Existing and open season.** A declaration for a season that does not yet exist on this client is held pending (reason `wait`, at most 200 entries, up to 10 minutes, then discarded; it will arrive again with synchronisation); for a closed season it is accepted only if its `first` precedes `closed` and its `time` does not exceed `closed` by more than the tolerance hour of SPEC-02 §6 (an entry written before the closing that arrives late); otherwise `closed`. A closed season is not reopened (`locked`). The class must be the roster's, when the roster knows it (`class`).
- **SEA-04 Valid content.** `class` of the character as the roster gives it; `spec` from the table of `Data/Specs.lua` for that class; `role` one of `tank`, `healer`, `melee`, `ranged`, allowed for that specialisation (§4.3); `ms2` and `os` different from `ms1`; `note` without control characters or `|`; `unsure = true` means no mandatory specialisation. Otherwise `owner`.
- **SEA-05 One entry per account.** An account can declare only one character per season: `Season:Declare` rejects (`account`) the entry of a second character of the account; if entries of two characters of the same account arrive, the view shows the one with the oldest `first` (on a tie, the lower GUID) and says how many it hides, without rejecting them (so all clients show the same one, whatever the order of arrival).
- **SEA-06 With FDCP as the source** no entry is written (`Season:Declare` and `Season:SetNote` answer `nil, "source"`); received entries are accepted and kept (they are needed if one goes back to `accord`) but not shown.

Each rule comes from a constant of `Data/Season.lua` (`Season.LOCK`, `Season.KEEP`, `Season.DROP_AFTER`, `Season.WAIT`, `Season.NOTE_MAX`, `Season.NAME_MAX`) and who opens and closes a season from `Raid.WRITERS = "officers"` (SPEC-10 Q21). The rejection reason (`owner`, `class`, `wait`, `closed`, `locked`) reaches the `/accord debug` counter through `Net/Store.lua`, which since M10.3 passes the reason of the `owner` rule and of a set's transition instead of a generic one.

### 4.3 Specialisations and roles

`Data/Specs.lua` lists for each class of the base game the three talent trees with the name in English (`Arms`, `Fury`, `Protection`…) and the allowed roles, the first the default: for example `Druid` `Feral` = `tank` or `melee`, `Shaman` `Enhancement` = `melee` (or `tank`, if the guild wants it), `Priest` `Shadow` = `ranged`. The role is always chosen in the declaration, because in the base game a tree does not decide the role. The class comes from the roster, it is not chosen. Classes absent on Forever (for example those of later expansions) do not appear; a new class of the client that the table does not know can be declared only with `unsure`. The names of the trees are confirmed in the client in M10.10.

### 4.4 The own declaration

In the *Season* view, with an open season and `raid = accord`: class (from the roster), MS1 with the role, MS2, OS, note, or *Not sure yet*. Below, the text: "Your declaration holds for the whole season: loot follows the declared spec." Before saving, a second click on the button (*Confirm*) confirms and a line repeats the lock. After the 30 minutes of correction the entry is shown locked, with the date; the note is saved with *Save note*. Without an open season the view says that the officers have not opened one; an officer sees at the top the name of the new season, *Open season* (starts today) and *Close season*. The own declaration also appears in *What I share* ([SPEC-11 §5](SPEC-11-data-trust.md)). (M10.3)

### 4.5 Counts for officers (M10.4)

From the chosen source, for the current season:

- per role (tank, healer, melee, ranged) the raiders with that role in **MS1**; beside it, how many **MS2 would add** (raiders with MS2 in that role and MS1 in another);
- the **shortfalls** against the target composition (§7.1): for each role `target − MS1`, and how many MS2 would cover;
- members **without a declaration** (with the addon or not) in a separate list, never counted as a shortfall; the *Not sure yet* ones apart too.

All members see the list of declarations (name, class, MS1, MS2, OS, note). The counts and the shortfalls are seen by everyone: they are roster numbers, not reserved data.

**Implementation (M10.4,** `Data/Composition.lua`, `UI/Season.lua`**).** The counts exist only for the current season (an old one shows the declarations). The two sources are reduced to the same rows (`FromAccord`, `FromPool`). With FDCP: the role of MS1 is FDCP's (`TANK`, `HEALER`; a `DAMAGER` is melee or ranged according to the specialisation, `Specs.GAME`, with the client's ids **[to verify]**), MS2 and OS have the role of their specialisation; `INACTIVE` mains are neither counted nor exported (the view says how many there are), so that an officer's client and a member's (which does not receive them) count the same; those without a recognisable role are listed apart; on a member's client (`SNAPSHOT`) the MS2 coverage is not shown. **Without a declaration** is a guild account (group of [SPEC-05](SPEC-05-roster-alts-contacts.md)) none of whose characters has an entry, or with FDCP nobody is a main or an alt of a counted main: it is listed once, with the main's name, without level filters.

### 4.6 Export

A text ready for Discord (with the parts of [SPEC-12 §6](SPEC-12-officer-tools.md#6-exports-m86): blocks under a message's limit), and a CSV with columns `name`, `realm`, `class`, `role`, `ms1`, `ms2`, `os`, `unsure`, `note`, `declared_date`, in the copy box (`UI/ExportBox.lua`). Like the M8 exports, above the box there is the notice that the text leaves the game.

**Implementation (M10.4,** `Data/Export.lua`, type `season`**).** Officers and Guild Master export, like the other exports (EXP-01 applies here too): the rows of the season shown, without those who have not declared. In the CSV `role` is the role of MS1, `ms1` the English name of the tree, `ms2` and `os` the tree with the role in brackets (`Fury (melee)`); with FDCP `note` and `declared_date` are empty. The Discord text has the columns name, class, MS1, MS2, OS, note in the interface language.

## 5. Events and sign-ups on the game's calendar (M10.5)

> **Superseded since M32.7b** by [SPEC-30](SPEC-30-guild-events.md) (§3, §4, §12: the events and sign-ups live in Accord, the code that read and wrote the game calendar and the set `raidev` are out of the source; `raidev` keeps its line in `Engine/Sets.lua`. §5.6 lives on as EVT-37 of the line-up page). Kept as it was written.

### 5.1 What the dump says

Verified on 2026-11-25 on the Forever dump `1.60.1` (build 70170, `../WoW-Addons/docs/api.json`, only consulted). `C_Calendar` is there, complete:

| Use | Functions and events |
|---|---|
| Loading | `C_Calendar.OpenCalendar()`; event `CALENDAR_UPDATE_EVENT_LIST` |
| Guild events | `GetNumGuildEvents()`, `GetGuildEventInfo(i)` → `CalendarGuildEventInfo` (`eventID`, `year`, `month`, `monthDay`, `hour`, `minute`, `eventType`, `title`, `calendarType`, `inviteStatus`, `clubID`); `CALENDAR_UPDATE_GUILD_EVENTS` |
| One day | `GetMonthInfo(offset)`, `GetNumDayEvents(offset, day)`, `GetDayEvent(offset, day, i)` → `CalendarDayEvent` (also `inviteType`, `modStatus`, `isLocked`); `GetEventIndexInfo(eventID, monthOffset, monthDay)` |
| Opening an event | `OpenEvent(offset, day, i)` → `success`; `GetEventInfo()` → `CalendarEventInfo` (`title`, `description`, `creator`, `eventType`, `time`, `isLocked`, `inviteStatus`, `inviteType`, `calendarType`); `CloseEvent()`; events `CALENDAR_OPEN_EVENT`, `CALENDAR_CLOSE_EVENT`, `CALENDAR_UPDATE_EVENT` |
| Responses | `GetNumInvites()`, `EventGetInvite(i)` → `CalendarEventInviteInfo` (`name`, `classFilename`, `inviteStatus`, `modStatus`, `inviteIsMine`, `type`, `guid`); `CALENDAR_UPDATE_INVITE_LIST(hasCompleteList)` |
| Answering | `EventSignUp()` (sign-up event), `EventAvailable()` (accepts an invitation), `EventTentative()`, `EventDecline()`; `EventGetStatusOptions(i)` |
| Creating and changing (officers, §6.5) | `CanAddEvent()`, `CreateGuildSignUpEvent()`, `EventSetTitle`, `EventSetDescription`, `EventSetDate(month, day, year)`, `EventSetTime(hour, minute)`, `EventSetType`, `AddEvent()`, `EventCanEdit()`, `UpdateEvent()`, `CanSendInvite()`, `EventInvite(name)`, `EventSetInviteStatus(i, status)`, `EventRemoveInviteByGuid(guid)`, `CanEditGuildEvent()` (global) |
| State and errors | `IsActionPending()`, `CALENDAR_ACTION_PENDING(pending)`, `CALENDAR_UPDATE_ERROR(errorReason)`, `…_WITH_COUNT`, `…_WITH_PLAYER_NAME` |

The values of `Enum.CalendarStatus` are **not in the dump** (only the type's name). The modern client's are used, the same that FDCP reads: 0 invited, 1 available, 2 declined, 3 confirmed, 4 out, 5 standby, 6 signed up, 7 not signed up, 8 tentative **[to verify]**. Accord reduces them to three answers like FDCP: **yes** = 1, 3, 6; **maybe** = 5, 8; **no** = 2, 4; 0 and 7 = no answer. `CalendarEventType` (raid = 0) too is a value of the modern client **[to verify]**.

*Done in M10.5:* the values are in **a single constant**, `Compat.CALENDAR_STATUS` in `Core/Compat.lua` (with the reduction `Compat.CALENDAR_ANSWER` and `Compat.CALENDAR_EVENT_RAID`); if the client has `Enum.CalendarStatus` its values apply (`Compat.Calendar.Status()`). All calls to `C_Calendar` go through `Compat.Calendar`; in the tests there is a fake `C_Calendar` (`Tests/mock/62_calendar.lua`).

### 5.2 Reading

- At the first `PLAYER_ENTERING_WORLD` with the switch on, `OpenCalendar()` (once: FDCP and the game's interface do it too); at every `CALENDAR_UPDATE_EVENT_LIST` and `CALENDAR_UPDATE_GUILD_EVENTS` the list of **guild events of the next 14 days** and the past 7 is re-read, whoever created them, with `GetGuildEventInfo`.
- The **responses** of an event are read by opening it (`OpenEvent` → `GetNumInvites` → `EventGetInvite` → `CloseEvent`) only when the *Events* view shows that event or an officer compares it (§6.3), never for all events in the background.
- **The open event is only one for the client**, shared with the game's calendar window and with the other addons. Accord does not open an event while the calendar window is visible (`CalendarFrame:IsShown()`) or `IsActionPending()` is true, and always closes the event it opened; if the game's window opens midway, Accord stops and tries again later.
- Nothing is read in combat or during a boss (§10).
- An event is identified by the key `c<eventID>`; the title and the responses are neither saved nor sent: they are re-read from the calendar.
- *Done in M10.5 (`Data/Calendar.lua`):* an event's time is that of the calendar (realm time) read as UTC (`Calendar.Stamp`); the 7- and 14-day windows and the 2-day expiry have margins of days, so the time-zone difference with the server time does not matter. Comparisons with margins of hours (an addon event that began at most 1 hour ago, the *Events* view's default event up to 3 hours after the start) use the realm time, `Calendar.RealmNow()` (`Compat.RealmTime`, otherwise the server time) (RAID-05 of the 2026-12-02 revision). **The response** goes out in the click only if the client has already loaded the open event (`GetEventInfo` not nil); otherwise Accord keeps it and sends it when `CALENDAR_OPEN_EVENT` arrives, choosing the call from the loaded event (or from the calendar row); if the client rejects it outside the click the game's calendar is opened as always (RAID-01, [to verify] in game, M10 checklist §5). If the game's window opens an event while Accord has one open (`CALENDAR_OPEN_EVENT` with the window visible), Accord leaves it and says so.

### 5.3 Answering from Accord

From the *Events* view, a player's click on **Sign up**, **Tentative** or **Decline**: Accord opens the event, calls `EventSignUp()` (guild sign-up event, `calendarType` `GUILD_EVENT`, to which the player has not yet answered) or `EventAvailable()` (invitation, or an event to which they have already answered) **[to verify]**, `EventTentative()` or `EventDecline()`, waits for the own state in the event to be the answer given (`CALENDAR_UPDATE_INVITE_LIST` or `CALENDAR_UPDATE_EVENT`; the client also sends them at opening, before the server's answer) or `CALENDAR_UPDATE_ERROR`, at most 10 s (`Calendar.ANSWER_WAIT`), closes again and shows the outcome. So **the same answer** is in the game's calendar, in FDCP and in the other clients. An answer given in the game's window appears in Accord at the re-read. The calls go out only from a click **[to verify]**: if the client rejects them from an addon (protected action: `ADDON_ACTION_BLOCKED` on a `C_Calendar` function, or the call does not go out), Accord closes the event, opens the game's calendar window (`ToggleCalendar`) and says so.

**The role** has no place in the game's calendar (no function writes an invitation's note). Accord keeps it in a record of its own (`R:`, §5.5), preselected from MS1 or, if MS1 is already covered and a role is missing, from MS2; the player changes it. A member without a declaration can sign up all the same (role from the class).

*Done in M10.5:* "covered" means that the other sign-ups (yes or maybe) with that role are already as many as the target composition asks (§7.1), and MS2's role is not; without a target MS1 applies. With FDCP as the source the declaration is that of FDCP's pool (the provider's `Entry`: `FDCP.Entry(name)` converts the pool entry into the Season's form with `Composition.FromPool`, also for an inactive main; RAID-03). The role from the class is the first role of the first tree of `Data/Specs.lua`. The role chosen earlier for that event stays preselected.

### 5.4 The addon-only fallback

**Only** when the client has no usable calendar (the `calendar` capability of Compat: `C_Calendar` absent, or no `CALENDAR_UPDATE_EVENT_LIST` within 60 s of `OpenCalendar`), an officer can create an event in the addon, and members answer in the addon. These events are always marked **"Not in the game calendar"**, even on clients that do have the calendar. With FDCP as the source (`loot = fdcp`, or since M10.5 also `raid = fdcp`), the event shows in addition: "FDCP reads sign-ups from the game calendar only: answers here do not count for FDCP". *Done in M10.5:* while the client is still waiting for the list (state `unknown`) nobody creates events of their own; an addon event starts from one hour ago to 60 days ahead and has a size from 5 to 40. When the calendar becomes usable again, Accord no longer creates events of its own and suggests that the officer create the event in the game (§6.5 does it for an import).

### 5.5 The `raidev` set

Calendar events are not copied: `raidev` keeps only what the calendar cannot keep.

| Record | Id | Fields | Who writes | Expiry |
|---|---|---|---|---|
| Role for an event | `R:<key>:<GUID>` | `role`, `spec` (`ms1` \| `ms2` \| `class`), `at` (the event's start, since M10.5) | the character's account | 2 days after the event |
| Addon-only event (§5.4) | `F:<GUID>:<n>` | `title` (1–48), `start` (server time), `size` (5–40), `note` (0–120) | officers only | 2 days after the start |
| Answer to an addon-only event | `A:<key>:<GUID>` | `answer` = `yes` \| `maybe` \| `no`, `role`, `at` (the event's start, since M10.5) | the character's account | as the event |
| Raid-Helper import (§6) | `H:<Discord event id>` (`H:t<start>` without id) | `title`, `start`, `at` (time of the import), `s` = `{ { g = GUID, st, role?, class?, spec? } }` (at most 80; `st` = `signed`, `late`, `bench`, `tentative`, `absence`) | officers only | 2 days after `start` |
| Composition (§7) | `C:<key>` | `at` (the event's start), `raid = { GUID }`, `bench = { GUID }` (at most 40 + 40, no character twice), `as?` = `{ [GUID] = role }` (who plays MS2 in that role) | officers only | 2 days after the event |

The key of an event is `c<eventID>` (calendar) or `f<GUID>:<n>` (addon only). Trust: `R:` and `A:` as SEA-01 (first hand or an officer's relay, never another's entry); `F:`, `H:` and `C:` NET-12 with `authorAny`. Maximum size of a record 512 bytes; of an `H:` 12 KB estimated (80 sign-ups; about 2 KB on the wire, compressed), decided in M10.6; of a `C:` 6 KB estimated (`Composition.LINEUP_BYTES`, M10.7). None of these records says who was at a raid (RAID-05): a composition is a plan, not an attendance, and expires with the event.

*Done in M10.5:* the `raidev` set (`Net/Store.lua`, behind `season`) accepts `R:`, `F:` and `A:`; *in M10.6* also `H:` (the set's limit rises to 12 KB, the other records stay at 512 bytes: `Calendar.MAX_BYTES`); *in M10.7* also `C:`. The own roles and answers are in *What I share*, like the imports and compositions written by an officer.

### 5.6 Who has not answered and who is absent (#499, review I-04)

In the *Events* view, below the responses of the chosen event, **only officers** (`Raid.CanWrite`, and for absences `Officer.CanSee("absences")`, [SPEC-12 §1](SPEC-12-officer-tools.md)) see two lists. They are computed when the view is drawn: no new record, no message, no write into the game's calendar, no new call to `C_Calendar` (the invitations are those already read for the chosen event, §5.2).

- **No answer** (`Composition:Unanswered`). **Expected**: the members of the season roster of the guild's source (the entries of Accord's current season, also "not sure yet"; with FDCP the non-inactive mains of the pool, with their alts). Without a season (or with an empty season): the guild members **invited in the game's calendar** without an answer (state *invited* or *not signed up*). **Answered**: whoever has any answer in the calendar (yes, maybe or no), in the addon for an addon-only event, or a matched Raid-Helper sign-up, in any state (also *absence*); the own answer is also read from the list of events. The characters of one player (`Accounts:GroupOf`) count once and are shown with the main's name in the guild; whoever no longer has any character in the guild does not appear. For a calendar event the list appears only after the responses have been read. An unmatched Raid-Helper name cannot count: whoever signed up only there stays in the list until the officer matches the name (§6.3). An event only on Discord is computed in the same way, on the imported sign-ups.
- **Absent that day** (`Absence:Covering`): the guild's accounts (all, not only the season) whose most recent `absence` record covers the event's day, that is `from` ≤ day ≤ `until`, with the return day. The day is the realm date of the event's start. An absence has no reason or text (INA-05). Whoever is absent and has not answered appears in both lists.

A member's view model contains neither list.

## 6. Raid-Helper events from Discord (M10.6)

The owner's guild collects raid sign-ups with the Raid-Helper bot in a Discord forum channel (2026-11-24). Accord never contacts Discord or Raid-Helper (RAID-07, [ADR 0001](../adr/0001-client-only-addon-guild-only-data.md)): an officer copies the event's export and pastes it into a box in Accord.

### 6.1 The formats

**JSON.** From the public documentation of Raid-Helper's API (read on 2026-11-25): the address `https://raid-helper.xyz/api/v4/events/<id>` gives the complete data of an event **without authorisation**, so an officer opens it in the browser and copies the text. Event fields: `id`, `serverId`, `leaderId`, `leaderName`, `channelId`, `channelName`, `title`, `description`, `startTime`, `endTime`, `closingTime` (Unix times), `date`, `time` (text), `classes`, `roles`, `signUps`, `lastUpdated`. The fields of **each sign-up** are not described in the public page; from known exports they are `name` (the name shown on the Discord server), `userId`, `className`, `specName`, `roleName`, `status`, `entryTime`, `position`, and the special states are fake classes: `className` = `Tentative`, `Late`, `Bench`, `Absence` **[to verify]** with a real export at the start of M10.6. The earlier form (`/api/v2/events/<id>`) is also accepted if it has the same fields.

**CSV.** Raid-Helper's site also exports an event as CSV; the columns are recognised **from the header** (case and spaces ignored): a name is needed (`name`, `discord name`, `user`) and at least one of class, role or state; unknown columns are ignored **[to verify]** with a real export.

**Reader rules** (`Data/RaidHelper.lua`): a JSON and CSV reader written for Accord, that **never executes anything** from the text (no `loadstring`); text at most 200 KB, JSON depth at most 8, at most 200 sign-ups, every text cut to 64 characters and cleaned (no control characters, `|` doubled); unknown fields ignored. A text it does not understand is rejected with a clear message ("This is not a Raid-Helper event export: …") and nothing is saved.

| Raid-Helper state | Answer in Accord |
|---|---|
| signed up with a real class (`primary`) | **yes** |
| `Late` | **yes**, marked *late* |
| `Bench` | **yes**, marked *bench* (an indication: the bench is decided by the composition, §7) |
| `Tentative` | **maybe** |
| `Absence` | **no** |

*Done in M10.6 (`Data/RaidHelperText.lua`), without a real export (it stays **[to verify]**, §13):* the JSON must have `title` and `signUps`; `startTime` (seconds, or milliseconds) can be missing and then the officer writes date and time; `id` is used only if it is digits. The state comes from `className` (`Late`, `Bench`, `Tentative`, `Absence`), otherwise from `status`; `status` = `queued` counts as **bench**, a `secondary` sign-up counts after the `primary` ones (documented by third parties, not by Raid-Helper). The class comes from `className`; for a row without a real class (`Tank`, `Tentative`…) the specialisation (with trailing digits removed, `Protection1`) gives the possible classes and decides the matched character. The role comes from `roleName`, then from the name (`Guardian`, `Tank`), then from the specialisation. The CSV: the **first row** is the header; separator `,`, `;` or tab; RFC 4180 quotes; title and date are written by the officer. A `||` (the game's box may double `|`) becomes `|` again before reading.

### 6.2 Who imports

> **Superseded since M32.7b** by [SPEC-30](SPEC-30-guild-events.md) (§10.2: who may make official events pastes, and the paste makes an event). Kept as it was written.

Only officers and Guild Master (SPEC-10 Q21, `Raid.WRITERS = "officers"`, one single place). The import is tied to a day and an hour (from `startTime`); a new import of the same Discord event (`id`) replaces the previous one. *Done in M10.6:* `startTime` becomes the realm time with the current difference between `C_DateAndTime.GetCurrentCalendarTime` **[to verify]** and the server time, to the quarter hour; a daylight-saving change between today and the event is not seen, and the officer can write date and time in the box. A date older than 2 days or beyond 366 days is rejected. Without an id (CSV) the record is `H:t<start>`, or that of an import at the same date and time.

### 6.3 Matching by Discord name

Each sign-up is matched to a guild **account**, in this order:

1. a manual match already made by this officer for that name (§6.4);
2. the Discord name of the M2.5 contacts (the name written by the player or the game's `discordInfo` field, [SPEC-05](SPEC-05-roster-alts-contacts.md)), compared without case, outer spaces, leading `@` and `#0000` discriminator;
3. the name of a guild character equal to the Discord name (many use the main's name as a nickname).

Raid-Helper shows the **nickname on the server**, which may differ from the user name written in Accord: that is why point 1 counts more than the others. A name that matches more than one account is not matched (it goes by hand). Accounts are grouped with their alts ([SPEC-05](SPEC-05-roster-alts-contacts.md)): the sign-up goes to the account's character with the sign-up's class, then to that of the season declaration, then to the main. Names that match nobody go into a list that the officer matches by hand.

### 6.4 What stays and where

> **Superseded since M32.7b** by [SPEC-30](SPEC-30-guild-events.md) (§10.2: no `H:` record; the hand matches stay on the officer's computer as before (`GuildKey:Data().raidHelper.manual`), the names of old imports are dropped). Kept as it was written.

- The `H:` record (synchronised on `GUILD`) contains **only the matched members** (GUID, state, role, class, specialisation) and the time of the import. Every member sees their own state on Discord.
- The **unmatched names** and the **manual matches** stay on the importing officer's computer (`GuildKey:Data().raidHelper`), never sent: the former are deleted when the event is 2 days past, the latter stay for the following events until the name no longer matches a guild member (SPEC-10 Q22). So Accord keeps no data of people outside the guild beyond those names, and only for the duration of the event.

Officers see, beside the import: the composition by role next to the season roster; **who is signed up on Discord but not in the game's calendar**; **who is signed up in the calendar but not on Discord**.

*Done in M10.6 (`Data/RaidHelper.lua`):* "signed up" in the comparison is yes or maybe; whoever answered differently is in a separate list. An account counts **once** per event (the first `primary` sign-up). At most 80 matched members per record; the others are counted in the preview. Beyond the names, nothing else of the unmatched people is saved: the export read stays **only in memory** until the reload, so that a manual match applies immediately; afterwards, the match is saved and the officer pastes again. The `H:` record is shown with the calendar event at the same date and time (first the one with the same title), otherwise alone, marked *From Discord*.

### 6.5 In the game's calendar

> **Superseded since M32.7b** by [SPEC-30](SPEC-30-guild-events.md) (§10.2: nothing is written into the game calendar). Kept as it was written.

With **one confirmation** from the officer ("Create the event in the game calendar and invite N members?"), Accord:

1. if the day's event does not exist, creates it: `CreateGuildSignUpEvent()`, `EventSetTitle`, `EventSetDescription` (the text "Imported from Raid-Helper"), `EventSetDate`, `EventSetTime`, `EventSetType` (raid), `AddEvent()`; if it exists (same day and time, created by the officer or editable, `EventCanEdit()`), uses it;
2. for matched members who have not answered in the calendar: `EventInvite(name)` if the event is by invitation, and `EventSetInviteStatus(i, state)` (**yes** → confirmed 3, **maybe** → tentative 8, **no** → declined 2) **only** where the client allows it to that officer (`CanEditGuildEvent()`, `EventCanEdit()`, `EventGetStatusOptions(i)` containing the state) **[to verify]**;
3. **never changes an answer that the member has already given in the calendar**: the game's answer wins and the difference is shown (SPEC-10 Q25);
4. one call at a time, waiting for `CALENDAR_ACTION_PENDING(false)` or an error, at most 40 invitations per confirmation; an error stops the series and the view says who was left out.

If the client does not allow writing others' state, Accord creates the event and sends the invitations, and the matched members find in the **Action Center** a row "Answer in the game calendar: <event>" (provider `events`, M9.2), which opens the view on the event. FDCP links to a night the **first raid event of the day**, guild ones first: if the day already has another raid event, the confirmation says so ("FDCP links the first raid event of the day").

*Done in M10.6:* the confirmation is a second click (**Confirm**) under the sentence that says what will happen. An existing event at the same date and time is used only if `EventCanEdit()`; if it cannot be edited, Accord stops and does not create a second one. The title in the calendar is cut to 31 characters **[to verify]**, the description is in the officer's language. It writes only on an invitation with state **invited** or **not signed up**: any other state (even unknown) is an answer and is not touched. The limit of 40 counts the **members** written (invitation, state or both). Each call waits for its effect in the invitation list and `IsActionPending()` false, at most 10 s; a calendar error, a call rejected by the client (`ADDON_ACTION_BLOCKED`), server silence, the game's window, combat or a boss stop the series. The Action Center row appears for every imported event in which the own account is matched, the event is in the calendar and the own answer is missing, even when the officer has not yet written anything.

### 6.6 Back to Discord

> **Superseded since M32.7b** by [SPEC-30](SPEC-30-guild-events.md) (§12: the export of an old event's sign-ups went with the page). Kept as it was written.

The composition decided in the game (§7) is exported as text to paste on Discord, with the export of §4.6.

*Done in M10.6:* the `event` type of `Data/Export.lua`, officers only: a calendar or imported event, one row per account with `name`, `realm`, `class`, `role`, `game_answer`, `discord` (CSV and text for Discord, with the event's title and date). *In M10.7* the column `lineup` (`raid` | `bench` | empty; in Discord *Line-up*): first the raid, then the bench, then the others; whoever is in the composition appears even without an answer, with the composition's character and role; an addon-only event that has a composition is also exported.

## 7. Bench and composition (M10.7)

### 7.1 Target composition

A second `guildcfg` record, id `target`: `size` (10, 20, 25 or 40), `tank`, `healer`, `melee`, `ranged` (integers, sum ≤ `size`). Only officers write it (like `sources`), it applies to the whole guild; without a record no shortfall is computed. `Integrations.ValidRecord` accepts `sources` **or** `target`, each with its own fields. Done in M10.4 (`Composition:SetTarget`, an empty field counts as 0; seats beyond the sum of the roles stay without a role; no command to remove the target, it is changed).

### 7.2 With Accord as the source

> **Superseded since M32.7b** by [SPEC-30](SPEC-30-guild-events.md) (§5, §6: the line-up is the record `L:` of the set `events`). Kept as it was written.

For an event, an officer puts the sign-ups (**yes** and **maybe** from the calendar, plus the matched ones of an import) in the **raid** or on the **bench**. Beside it, the composition by role (from the roles of the `R:` record, otherwise MS1) against the target; when a role is missing, the view suggests who has **MS2** in that role. Only officers change the composition (`C:` record, NET-12); every member sees where they have been put. Optional, with a confirmation like §6.5: write into the calendar **confirmed** (3) for the raid and **standby** (5) for the bench, so that FDCP sees the same lineup (FDCP counts standby as "maybe").

*Done in M10.7 (`Data/Composition.lua`, `UI/Events.lua`):*

- **Who can be placed**: one account at a time, among those who answered yes or maybe in the calendar (or in an addon-only event) and the matched ones of an import who on Discord are not absent; the **"no" given in the game wins** over Discord. Whoever is already in the composition can be moved or removed even if they later changed their answer, and is marked *no longer signed up*. Placing another character of the same account replaces the first. An event only on Discord has no composition: first it is brought into the calendar (§6.5), because the key is that of the calendar or the addon.
- **Role**: the MS2 with which they were placed (`as`), otherwise the `R:` (or `A:`) record, otherwise the season's MS1, otherwise Discord's role; with none it counts among the "without role". MS2 comes only from Accord's declaration: the view suggests, among the bench, unassigned and raid, whoever has MS2 in a role in which the raid is below the target, and the officer places them **as MS2**.
- **Who sees**: everyone sees, choosing the event, their own place, the raid and the bench with the roles and the counts against the target; unassigned, suggestions and buttons are seen by officers and the Guild Master (`Raid.WRITERS`). Two officers changing together: the most recent version of the record wins.
- **In the calendar** (*Write to calendar*, second click **Confirm**; if the composition changes between the two clicks it is confirmed again): only in a guild calendar event, with the same writing as §6.5 (`RaidHelper:Write`): at most 40 members per confirmation, one call at a time, **never over an answer already given** (SPEC-10 Q25), even if given with another character of the account (a rule that since M10.7 also applies to §6.5). So the confirmed or standby state reaches **only those who have not yet answered in the game** (for example whoever signed up on Discord); whoever signed up in the game stays "signed up", and for FDCP their answer is the one they gave.

### 7.3 With FDCP as the source

The lineup and the bench of the night are FDCP's (`GetNight()`, read-only, already done in M11.7); Accord offers no bench of its own and does not accept `C:` records written in that period (`source`). On an FDCP member's client it does not give the night: the view says so and refers to FDCP.

*Done in M10.7:* in the *Events* view a line says that the composition is FDCP's and, where FDCP gives the open night, shows its raid and bench (it is not tied to the chosen event: the view says instance and date). "In that period" means a `C:` with `time` equal to or after that of the `sources` record that chooses FDCP; earlier ones are accepted and stay, hidden, and become visible again with the `accord` source (§3.1).

### 7.4 Filling the lineup in one click (#500, review I-05)

*Fill line-up* in the *Events* view, for whoever can change the composition (§7.2), with a second click **Confirm** under the sentence that says how many go to the raid, how many to the bench and how many remain to be placed by hand; if the plan changes between the two clicks it is confirmed again (`Composition:FillPlan`, `Composition:Fill`).

- **Who**: the unassigned sign-ups (§7.2) who said **yes**: the answer of the calendar or of the addon event, and only without that Raid-Helper's state (also *late* and *bench*, §6.1). The **maybes** are left to be placed by hand. Whoever is already in the composition is neither moved nor removed, even if no longer signed up; nobody is placed as MS2.
- **Order**: that of the view (tank, healer, melee, ranged, without role; then the name).
- **Where**: first each role into the raid up to the target, counting those already assigned; then those who remain take the raid seats that belong to no role (size − assigned − seats still open for roles); then the bench. The size is that of the target, otherwise of the addon event, at most 40 (`LINEUP_MAX`); without a target only the size is filled. The seats of a role that the sign-ups do not cover **stay open**. Whoever has no known role does not go to the bench while the raid still has seats: the officer decides.
- **When not**: while the responses of a calendar event are not read (`answers`); with nobody to place nothing is written (`nothing`).
- **One write**: `Composition:PlaceMany` applies all the places with the same rules as `Place` (which now uses it) and writes, hence sends to the guild, the `C:` record **only once**; a refused place refuses everything. Two officers together: the last write wins, as before. The game's calendar is not touched: *Write to calendar* remains.

## 8. Availability map (M10.8)

Done in M10.8: `Data/Availability.lua`, `UI/Availability.lua`, `Tests/test_availability.lua`.

### 8.1 What is measured

**Only online presence** of the own account: every client counts the minutes in which a character of the account is connected, per hour of the week (168 cells, the first is Monday 00:00, realm time: `Compat.RealmTime()`, otherwise the server time read as UTC), in the last **8 weeks** (`AzerothAccordDB.avail = { since, weeks }`, per account and not per guild; the current week and the 8 previous ones are kept, and spoiled values or those from a clock set forward are discarded). Nothing else: not where the player is, not what they do, not whether they were at a raid (RAID-05). Characters of other guilds count, because they say when the person plays. The count does not enter backups. With the `season` switch off nothing is counted.

A week **counts** for a cell when the account was online in it for at least **10 minutes** (`Availability.MIN_MINUTES`). The measured weeks of a cell are the last 8 starting from the first recorded (`since`); the hour of the current week enters the count only when it has passed, or if the account has already been there.

### 8.2 The `avail` set

One record per writing character (`id` = its GUID), with `p` = the 168 cells reduced to 4 levels (0: never; 1: less than one week in four; 2: up to half; 3: more than half), in 42 bytes (two bits per cell, the first in the low bits of the first byte), and `w` = the number of measured weeks (1–8), or `{ del = true }`; no other field (a record with anything else is rejected, `owner`). Maximum 256 bytes. The first check starts 2–4 minutes after the session's first `HELLO`, then one every hour. It is published only if `p` differs from the account's last record (of any of its characters), and **at most once a week** (at most once a day while the measured week is only one): every changed record makes clients request the data of its author, and this is what keeps traffic low (§11). An identical record is rewritten after 14 days, before it expires. Retention 30 days. The view merges by account (the most recent record of its characters in the guild). First hand or an officer's relay; a record of another account is rejected (`owner`).

### 8.3 Who shares and who sees

Since 2026-11-30 sharing is **always on, without a switch** (owner, [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md); before: Q23, on by default with *Share when I usually play*). A saved value is ignored; an empty record (`del`) from a previous version is accepted, and on one's own the next check publishes again. Everyone sees the guild's map as **counts per cell** ("12 members usually online": accounts from level 2 up, `Availability.USUAL`, out of those who share); the per-member detail (who is in a cell, by level) is seen by officers and the Guild Master, and each their own (`Availability.NAMES_VISIBLE_TO = "officers"`, a single place). It is an interface rule: the records reach the whole guild. With FDCP as the source, officers see in addition, for the day of the chosen cell, who declared it in FDCP (`avail` of the pool), labelled as a declaration, not as a measurement, and never added to the counts.

**Colours of the guild map** (owner, 2026-11-30; replaces the four shades of the accent): a cell's colour is the share between the members usually online (the number written) and the **guild's players with at least one character in the top five ranks** (Guild Master and the four below, `Availability.TOP_RANKS`; the same definition as the likes badges), at most 100%: **green** up to 25%, **yellow** above 25 and up to 50%, **orange** above 50 and up to 75%, **red** above 75%; the number is dark on the colour. Only members who share count, so while few have Accord the shares stay low. Beside the selector there is the legend of the four colours, with the definition in the tooltip; a cell's tooltip says the share. The *Mine* map does not change.

## 9. PvP and world rallies (M10.9)

A quick call: "PvP at the crossroads in 15 minutes", with the responses **coming** / **not coming**.

- **The `rally` set**, **volatile** and **first-hand only** like `groups` ([SPEC-13 §6.2](SPEC-13-action-center-notices.md#62-the-groups-set)): outside the synchronisation digests, never relayed by an officer, 384 bytes per record. Two kinds of record:
  - rally, id `<GUID>:<n>` of the caller: `kind` = `pvp` | `world`, `text` (the meeting point **in words**, 1–60 bytes, without `|` or control characters), `created` (time of the call, at most 5 minutes ahead of whoever receives), `start` (`created` + from 0 to 2 hours), `ends` (`start` + from 15 minutes to 2 hours; not `until`, a reserved word in Lua), `closed` = `true` after closing;
  - response, id `<rally id>:<GUID>` of the character who responds: `answer` = `yes` | `no`, `ends` (the rally's end at the time of the response, for retention when the rally is not there), at most 20 revisions.
- A record **accepts no other field**: coordinates and maps are rejected (`owner`). Accord never reads the player's position (no call to `C_Map.GetPlayerMapPosition` or similar): the meeting point is only the text the caller writes.
- **Expires by itself**: every client considers it finished at `ends` and deletes it 10 minutes later (10 minutes after closing if closed earlier), with its responses, without needing a message. If the caller extends it, the responses stay with it. A rally is not closed at logout.
- Who can: every member with the addon (SPEC-10 Q24); one open rally per character (calling another closes the previous), at most 4 per hour; only the caller changes it (at most one change every 10 seconds; the start stays within 2 hours of `created`) or closes it; no officer moderation. Nobody responds to their own rally. The limits also apply **in whoever receives**: only the newest open rally of a caller counts, and the fifth in an hour is ignored.
- **Whoever arrives later** asks with the message **`RASK`** (`GUILD`, `NORMAL`, `h` = 4-byte fingerprints of rallies and responses already known, `a` = `true` to also get the responses). Every client answers in whisper with a `REC` with what is its own and not in `h`: its own open rally and, only with `a`, its own responses to open rallies. Two questions, each at most one every 10 minutes (one handled every 5 minutes per sender): 30–60 s after the first `HELLO` of a login, if the notice is on, **without** responses (only callers answer); when the *Rallies* page is opened, **with** responses. The page's *Refresh* button (issue #569) immediately sends a `RASK` with the responses and `u = true` (`Transport.RATE.RASK_CLICK = { 1, 10 }`; whoever receives handles one every 8 seconds per sender, `Rallies.CLICK_HANDLE`). It is a message of its own and not M9.6's `GASK` with `k = "rally"` as planned: a `v0.9.0` client does not know `k` and would answer with its group listings. The rally of someone offline does not arrive (first hand only).
- A notice (module `rally`, kind `called`, level `alert`, of [SPEC-13 §3.2](SPEC-13-action-center-notices.md#32-modules-kinds-and-switches), by default only as a chat line), once per rally and never to the own account, and a row in the Action Center (urgency 2) while it is open; both also behind the `actions` switch. The silence of §10 and quiet hours are respected.
- The view: the **Rallies** page of the *Events* view (`UI/Rallies.lua`): call form, list, *Coming* / *Not coming*, who has responded. The own rallies and responses are in *What I share*.
- **The redone page (issue #384, [SPEC-10](SPEC-10-risks-open-questions.md) Q254)**, in the *Groups* destination: at the top a sentence says what a rally is for and who sees it (*Any member can call one*). Two cards, side by side from 860 points up and one below the other under that (the Guild window's panel): ***Call a rally*** with the fields labelled in normal text (not only the placeholder) **Type** (PvP or World, with a line that says what the chosen one means), **Meeting point**, **Starts** (*Now*, *In 15 min*, *In 30 min*, *In 1 h*, *In 2 h*) and **Duration** (*15 min*, *30 min*, *1 h*, *2 h*: whole hours without "00"), a **preview line** (*PvP rally at the crossroads. Starts: In 15 min. Lasts: 30 min.*) and *Call a rally* **disabled while the meeting point is missing**, with the reason in the tooltip and in the preview; Enter in the field calls. ***Rallies now*** with the rally menu, *Coming* / *Not coming* and who has responded; without rallies an **empty state** with the `location_on` icon, *No rally right now.* and *Be the first: call a rally with the form.* Each control has a tooltip; the chosen state of the segmented buttons has the fill and the tick (not only the colour). Not tried in the real client.

## 10. Silence during bosses

Like FDCP, Accord **sends nothing** during a boss encounter: from `ENCOUNTER_START` to `ENCOUNTER_END` (both in the dump), or while `C_InstanceEncounter.IsEncounterInProgress()` (or the global `IsEncounterInProgress`) is true, the `Transport` queue holds `NORMAL` and `BULK` messages; only the short `ALERT` answers already planned remain (NET-05). Calls to `C_Calendar` and the reading of responses wait for the end of combat. The rule applies to all of Accord's traffic, not only M10; it is added in M10.5 to the `Encounter` capability already present in `Compat.RESTRICTION_KINDS`.

*Done in M10.5:* `Transport.BossSilence()` (from `ENCOUNTER_START` to `ENCOUNTER_END`, `Compat.EncounterInProgress()`) holds in the queue everything except `ALERT`, and the queue restarts at `ENCOUNTER_END`. Like the rest of M10 it is behind the `season` switch, on since M10.10.

*NET-04 correction of the 2026-12-02 revision:* the `ENCOUNTER_START` flag always won over the client's answer and was turned off only by `ENCOUNTER_END`: whoever leaves the instance during the fight does not receive it, and traffic stayed stopped for the rest of the session. Now the flag carries the start time; after 5 seconds the client's answer decides (`C_InstanceEncounter.IsEncounterInProgress` or the global, a "no" turns the flag off), without those APIs the flag turns itself off after 30 minutes (`Compat.ENCOUNTER_MAX`), and a loading screen (`PLAYER_ENTERING_WORLD`) always turns it off. `/accord debug` says when the silence is active.

## 11. Traffic

Estimate for a guild of 50 clients (the scenario of [SPEC-02 §4](SPEC-02-network-protocol.md#4-synchronisation)): declarations once per season (about 200 bytes each); roles per event about 60 bytes per sign-up; an import at most 2 KB per event; availability about 125 bytes on the wire per record, at most one a week per account; rallies like group listings. An `H:` import on the wire is compressed (the 12 KB of §5.5 are the in-memory estimate). On average less than **20 B/min** per client on top of today's traffic, to be measured in the simulator in M10.3 (season), M10.5 (events) and M10.8 (availability). The shared budget is in [SPEC-09 §7](SPEC-09-quality-release.md#7-shared-traffic-budget-m10).

**Measured in M10.8** (`Tests/test_availability.lua`, 50 clients, the 45 minutes of logins, logouts, writes and lockdown of the SPEC-02 §4 scenario, with `season` on; average per client in B/min, in brackets without the map):

| Scenario | Average | Busiest client |
|---|---|---|
| aligned guild, in which one account in seven has a new map (the changes of a whole day, in 45 minutes) | 324 (249) | 1811 (843) |
| **first exchange**: half the guild never logged in and nobody has anyone's map | **530** (370) | **2353** (1034) |

The estimate of 20 B/min does not hold: every new or changed map makes the whole group of its author be requested (accounts, contacts, addons and map). The reduction made is publishing at most weekly (§8.2). In the first exchange the average exceeds the limit of 450 B/min and the busiest client the 2 KB/min: the owner **accepted** it (2026-11-26, [SPEC-10](SPEC-10-risks-open-questions.md) Q26, risk R17): in the first exchange the average may reach about 550 B/min and the busiest client the measured peak; with an aligned guild the limits of 450 B/min and 2 KB/min stay.

**Measured in M10.9** (`Tests/test_rallies.lua`, 50 clients, network with 1% losses): in 45 minutes with 9 rallies (one every 5 minutes, more than expected in an evening), 146 responses, logins and logouts, the average per client goes from **46 to 71 B/min** (+25) and the busiest client from 89 to 197 B/min; the comparison is with a guild with no other writes, not with the SPEC-02 §4 scenario. In a 60 s window: 48 responses cost about 5.4 KB sent across the whole guild (about 115 bytes each), opening the page with those 48 responses the same, while the question after a login (only callers answer) is indistinguishable from the traffic of an idle guild. In the M10.8 scenario, with the random sequence of logins separated from that of the network (seed 42), the question after login without rallies does not change the averages measurably (367 against 367 and 554 against 548 B/min); the simulator sends it only with the `rallies` option, so the M10.8 numbers stay those above. The budget of SPEC-09 §7 and the sharing of availability do not change; rallies add to the first exchange of R17.

## 11.1 Search in the Raid view (#421)

The bar's search box filters the rows of the *Raid* view (names, classes, roles and specs of the roster, lineup and bench, addons and who has them): a title or an addon that matches keeps everything under it; with no results a line says so. The *Season* view has no search.

## 12. Tests per step

| Step | File | Cases |
|---|---|---|
| M10.3 | `Tests/test_season.lua` | opening a season (officers only) closes the previous one; a new season is empty and the old one stays readable; an entry does not change after the 30 minutes (`locked`), the note does, `unsure` becomes a declaration once; a false entry of another account or an officer's for another member is rejected (`owner`); invalid content; two characters of the same account (SEA-05); with FDCP as the source no entry is written; retention of the 4 seasons; switch off |
| M10.4 | `Tests/test_season_view.lua` | counts per role from MS1, coverage of MS2, shortfalls against the target; whoever has not declared is apart; same counts from the FDCP source (fake FDCP client); CSV and Discord export |
| M10.5 | `Tests/test_calendar.lua` | fake `C_Calendar` client: guild events read whoever created them; the answer from Accord is the same in the calendar; an answer given in the game appears; no opening with the calendar window visible or an action in progress; fallback only without a calendar and marked; a member without a declaration signs up; silence during a boss |
| M10.6 | `Tests/test_raid_helper.lua` | JSON and CSV samples with invented names; every state; unknown fields ignored; broken, too long or too deep text rejected; matching by Discord name among alts; manual match remembered; unmatched names never sent; calendar calls with and without permission, an answer already given not changed |
| M10.7 | `Tests/test_composition.lua` | only officers write the composition; every member sees where they are; MS2 suggestion; with FDCP as the source no composition is written |
| #499 | `Tests/test_composition.lua` | no answer: season roster minus the answers, calendar invitations with and without a season, alts counted once, Raid-Helper and addon events; absences covering the day; a member sees neither list |
| M10.8 | `Tests/test_availability.lua` | only online minutes; 8 weeks; levels; switch off withdraws; no raid attendance data in any record |
| M10.9 | `Tests/test_rallies.lua` | expiry on their own, also between clients; no coordinates in messages and no reading of the position; limits per character and in whoever receives; volatile and first hand only; `RASK` after login and from the page; notice, Action Center, view; silence during a boss; traffic; switch off |

## 13. What remains to verify in the client

In the M10.10 trial (`docs/checklists/M10.md`), with a guild that has FDCP and one that does not:

- the values of `Enum.CalendarStatus` and `CalendarEventType`, which the dump does not have;
- whether `EventSignUp`, `EventAvailable`, `EventTentative`, `EventDecline` work when called from an addon (from the click) or are protected, and which of the two is needed for "yes" on a guild sign-up event already answered (M10.5 uses `EventAvailable`);
- that the client sends `CALENDAR_UPDATE_EVENT_LIST` after `OpenCalendar` within 60 s (otherwise Accord falls back to addon-only events);
- whether an officer can create a guild sign-up event and write another member's state (`EventSetInviteStatus`) on Forever;
- whether guild events load without opening the calendar window;
- the current format of Raid-Helper's JSON and CSV export (fields of a sign-up, special states, CSV header);
- whether `EventInvite` works on a guild sign-up event, whether `AddEvent` and the writes work outside a click, the maximum length of a title, and `C_DateAndTime.GetCurrentCalendarTime`;
- whether a pasted text of many KB enters whole in the game's box and whether the box doubles `|`;
- the names of the talent trees of each class on Forever;
- that FDCP sees as a sign-up the answer given by Accord, and the lineup confirmed or on standby;
- the officer's row for the composition in the *Events* view (width, player menus).
