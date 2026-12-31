# SPEC-16: Recruitment, trials and mentors

Specification of milestone M12 ([roadmap](../roadmap/M12-recruitment.md)): the **recruitment text**, built from the gaps of the season roster (M10, [SPEC-14](SPEC-14-calendar-raids-season.md)) and from a short description of the guild taken from the handbook (M11, [SPEC-15](SPEC-15-guild-handbook-loot.md)), to be copied by hand; the **trials** of new members, followed by officers with private notes and a reminder at the end; the **welcome**, a to-do list for whoever has just joined, which ticks itself off; the **mentors**, a list of volunteers, with pairs suggested to officers from group play and the social graph. Each section names the step that delivers it (M12.2–M12.5; M12.9 is the test and the `v0.12.0` release). The choices that belong to the owner are in [SPEC-10](SPEC-10-risks-open-questions.md) (Q34–Q38), with a proposal that the code applies until the owner answers. The architecture decision is [ADR 0026](../adr/0026-recruitment-copied-by-hand-trials-among-officers-mentors-opt-in.md).

Code names, fields and interface texts are in English (with the Italian translation in `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). Record times are server times in seconds (`Compat.ServerTime()`); a **day** is the UTC day written `YYYYMMDD`, as in [SPEC-12](SPEC-12-officer-tools.md). Lengths are in UTF-8 **bytes** (an Italian accented letter counts 2).

## 1. Principles

The owner's integration rules ([SPEC-14 §1](SPEC-14-calendar-raids-season.md#1-principles)) and those of the officer tools ([ADR 0023](../adr/0023-officer-tools-observe-and-suggest-officer-data-stays-among-officers.md)) apply. In addition:

| # | Rule | What it means here |
|---|---|---|
| RC-01 | **The addon writes to no channel** | the recruitment text is shown in a box to copy; no call to `SendChatMessage`, `C_ChatInfo.SendChatMessage`, `BNSendWhisper` or similar, in any M12 module; an automatic message in a public channel would also be against the game's rules (§3.4) |
| RC-02 | **Observe and suggest** | a trial does not change the rank and does not kick; a pair of mentor and new member notifies nobody; officers act by hand in the game |
| RC-03 | **Officer data stays among officers** | trials and their notes are an officers-only set, with all the rules OFF-01…OFF-10 of [SPEC-12 §1](SPEC-12-officer-tools.md#1-who-sees-what-and-where-officer-data-goes) |
| RC-04 | **Mentor only who chooses it** | no member appears as a mentor without their own click; one leaves the list whenever one wants, with one click; the suggested pairs are seen only by officers |
| RC-05 | **Local where enough** | the recruitment text, the welcome list and the suggested pairs are computed on the client and do not travel |
| RC-06 | **Shared traffic does not rise** | M12 adds two small sets (§7); the limit of [SPEC-09 §7](SPEC-09-quality-release.md#7-shared-traffic-budget-m10) stays today's, with the peak of the first exchange accepted in SPEC-10 Q26 and R17 as the ceiling |

## 2. Modules, switch, local data

### 2.1 The `recruit` switch

All of M12 is behind a new switch, **`recruit`**, in [`Core/Features.lua`](../../AzerothAccord/Core/Features.lua), turned **on** by M12.9 (2026-11-27), for `v0.12.0`; the in-game test ([checklist](../checklists/M12.md)) is still to be done. Off: nothing of M12 is seen (neither the recruitment text button, nor the *Trials* page, nor the welcome card, nor the *Mentors* mode), the commands `/accord recruit` and `/accord welcome` answer as unknown commands, the sets `trials` and `mentor` are not written, not accepted and not sent (`feature = "recruit"` in the definition of `Net/Store.lua`), the `trials` provider of the Action Center is absent and no notice leaves.

`recruit` does **not** turn on other switches (no entry in `Features.IMPLIES`): every part that uses M10 or M11 asks for its own switch and, if it is off, the part is missing and says so (the gaps need `season`, the description `raid`, the Action Center row `actions`). Today they are all on. Like the other switches, the modules ask `Features.On("recruit")` when they act, never once only at load. Tests turn it on and off (`Tests/test_features.lua` and the tests of every step, §9).

### 2.2 New files

| File | Content | Step |
|---|---|---|
| `Data/Recruit.lua` | the recruitment text: parts, formats, limits (§3) | M12.2 |
| `UI/Recruit.lua` | the text window with the box to copy | M12.2 |
| `Data/Trials.lua` | the `trials` set, the `trials` provider of the Action Center, the end notice (§4) | M12.3 |
| `UI/Trials.lua` | the *Trials* page of the *Officers* tab and the *Trial* section of the member card | M12.3 |
| `Data/Onboarding.lua` | who is new, the list entries and their state (§5) | M12.4 |
| `UI/Onboarding.lua` | the *Welcome* card and `/accord welcome` | M12.4 |
| `Data/Mentors.lua` | the `mentor` set, the suggested pairs (§6) | M12.5 |
| `UI/Mentors.lua` | the *Mentors* mode of the *Reputation* view and the suggestions in the *Trials* page | M12.5 |

No new view in `Config.VIEWS`: the recruitment text opens from the *Season* view (and from `/accord recruit`), trials are a page of the *Officers* tab (`View.AddPage("trials", …)`, order 40, after *Timeline*), mentors a mode of the *Reputation* view (`View.AddMode("mentors", …)`), the welcome a card of the Action Center.

### 2.3 Bus events

`TRIALS_CHANGED(guid)` (a trial or a note arrived or written; `guid` nil = several characters), `ONBOARDING_CHANGED()` (a list entry changed, or the list appeared or closed), `MENTORS_CHANGED()` (a mentor offer arrived, written or withdrawn). They are added to the header of `Core/Bus.lua`. The recruitment text has no event of its own: it is rebuilt after `SEASON_CHANGED`, `SOURCES_CHANGED`, `FDCP_CHANGED` and `HANDBOOK_CHANGED` (§3.5).

### 2.4 Local data

No schema migration: the new keys are added where missing, at first use.

| Key | Content | Section |
|---|---|---|
| `GuildKey:Data().recruit` | `{ contact, extra, format }`: the contact row and the extra row written by this officer, the last format chosen | §3.3 |
| `GuildKey:Data().onboarding` | `{ [GUID] = { joined, how, known, done = { [entry] = time }, dismissed, notified, completed } }` or `{ none = true }`: the welcome list of every character of the account in this guild | §5 |

None of this is sent, and both keys stay out of the personal backups (M7.5). Trials (`trials`) and mentor offers (`mentor`) are synchronised sets (§4.1, §6.1).

## 3. The recruitment text (M12.2)

### 3.1 Who sees it

The **officers and the Guild Master** (`Recruit.VISIBLE_TO = "officers"`, a single point, SPEC-10 Q34): the *Recruitment text* button appears in the *Season* view next to the gaps (SPEC-14 §4.5) and `/accord recruit` opens the same window. The text uses only data that every member already sees (the gaps are roster numbers, the handbook belongs to the guild): the rule serves to avoid a different announcement from every member in a public channel, not to hide data. With `"members"` everyone would see it.

### 3.2 The parts

The text is built each time from four parts, in order, in the interface language of whoever opens it:

1. **Head**: the guild name, the faction and the realm (`<Guild> (<Alliance|Horde>, <realm>)`), from the game.
2. **Description**: from the handbook (`raid` on), the page `P:info` (*Guild info*, SPEC-15 §7.1), if it exists, is live and is no longer a template: the **first paragraph under the first heading** (in the templates it is *About us*), or the first paragraph if the page has no headings. Under the first heading only up to the next one is looked at; the first paragraph (or list) that, reduced to text, is not empty counts, and a list right under the paragraph, with no blank lines in between, is part of it. It goes through the text reader (`HandbookText`, SPEC-15 §4): `[[slug|text]]` links become the text, `[[slug]]` the page title, `[[season]]` and `[[loot]]` disappear, lists become sentences separated by `; `. It is cut at the last whole word within the format's limit (§3.3) and ends with `…`. Without a page, with the page still a template or with an empty paragraph the part is missing and the window says so: "Write the first paragraph of the handbook's Guild info page to add a description."
3. **Gaps**: from the source chosen for the season (`season` on; Accord or FDCP, SPEC-14 §3.1), with the same rows as the view (`Composition.Count`, `Composition.Gaps`): for every role with `target − MS1 > 0` the number and the role, in the order tank, healer, melee, ranged ("Looking for: 2 tanks, 1 healer, 3 ranged"). The gaps of **MS1** are used: the MS2 coverage is an internal fallback of the raid, not a free place (SPEC-10 Q34). With FDCP the season counts as open until FDCP says it is closed (`CLOSED`); without a roster readable from FDCP on this computer the part is missing and the window says so. Without an open season, without a target composition (`guildcfg` `target`) or without gaps the part is missing and the window says why ("No open season", "Set a target composition first", "No gaps against the target").
4. **Contact and extra line**: by default "Whisper <character name>" (the character that opens the window, with the surname on Forever: the game does not find a first name alone); the officer can replace it with their own text (`recruit.contact`, 0–48 bytes, for example a Discord name) and add a line of their own (`recruit.extra`, 0–100 bytes, for example the raid times). The two lines stay **only on this computer**: they are not guild data and do not travel.

The parts never contain `|`, line breaks inside a part or control characters: the lines written by the officer go through the cleaning of SPEC-15 §4.4 when saved, the game's names have none.

### 3.3 The two formats

| Format | Form | Limit | Cut |
|---|---|---|---|
| `chat` | a single line, parts separated by ` – ` | **255 bytes** (the limit of a game chat message) | first the description is shortened (down to 0), then the extra line; head, gaps and contact are not cut |
| `discord` | several lines: the head in bold (`**…**`), the description (up to 600 bytes), "Looking for:" with one role per line, the extra line, the contact | **1900 characters** (under the 2000 of a Discord message, like [SPEC-12 §6.4](SPEC-12-officer-tools.md#64-text-for-discord)) | as `chat` |

`Recruit.Build(format)` returns the text and the list of missing parts with the reason (for the window and for the tests). The format chosen last is remembered (`recruit.format`).

### 3.4 The window and the "never sent"

A small window (`UI/Recruit.lua`) with: the choice of format (*Chat line* / *Discord*), the two boxes for the contact and the extra line, the text box and the count ("212 / 255 bytes"). The text box is **read-only** and gets fully selected on click, like the copy box (`UI/CopyBox.lua`): the player copies with Ctrl+C and pastes wherever they want. Above: "Copy this text and post it yourself. Accord never posts it." No button sends the text.

- **REC-01** No M12 module calls a function that sends a chat or Battle.net message; the M12.2 test replaces those functions in the mock client with versions that fail the test if called, and opens the window with every combination of parts.
- **REC-02** The text is not saved (it is rebuilt) and is not a record: no traffic.
- **REC-03** The parts come only from the guild data the client holds and from the officer's two local lines; no web address is added by itself.

The game forbids automatically sending messages in public channels and the trade and search channels have their own rules: for this reason the text is only copied, and the sentence above the box says so.

### 3.5 When it changes

The open window is rebuilt after `SEASON_CHANGED` (a declaration or a season), `SOURCES_CHANGED` (the source or the target composition, which is a `guildcfg` record), `FDCP_CHANGED` (with FDCP as source) and `HANDBOOK_CHANGED` (the `P:info` page), collected for 0.5 s, and when the officer changes format or one of their lines; the window closes if the character can no longer see it or changes guild. It is the M12.2 criterion: the text changes when the gaps change. If the player has just selected the text, the selection is lost: the count flashes to say that the text is new.

## 4. Trials (M12.3)

A **trial** says that a character is on trial from day `start` for `days` days: officers mark it, write their impressions, and at the end the Action Center reminds them to decide. The decision is taken by hand in the game (a new rank, a greeting): Accord only records it.

### 4.1 The `trials` set

An **officers-only** set like those of M8 ([SPEC-12 §1.2](SPEC-12-officer-tools.md#12-officers-only-sets)): `restricted` for every record, `officerTool = true`, at the end of `Store.SET_ORDER`. Two record types:

| Record | Id | Fields | Who writes | `maxBytes` |
|---|---|---|---|---|
| Trial | `T:<GUID>:<start>` (`GUID` = the character on trial, `start` = the start day) | `char` (GUID), `start` (day), `days` (1–`Trials.MAX_DAYS`), `ends` (day, `start` + `days`; grows with an extension), `state` = `open` \| `passed` \| `failed` \| `cancelled`, `closed` (day, with a state other than `open`) | an officer (`authorAny`) | 256 |
| Note | `N:<GUID>:<start>:<officer GUID>` | `char`, `text` | the officer of its id, only them | 1280 |

- **Length**: default `Trials.DEFAULT_DAYS` = 14 days, from 1 to `Trials.MAX_DAYS` = 60; an **extension** moves `ends` further (at most `start` + 120 days) and can be done while the trial is open. `start` no more than 30 days in the past nor more than 14 in the future relative to the day of writing (SPEC-10 Q35).
- **One note per officer and per trial**, with the rules of [SPEC-12 §5](SPEC-12-officer-tools.md#5-extended-notes-m85) (ONT-02): at most 500 characters, 1000 bytes and 20 lines, no control characters except the line break, the `|` doubled in the display; *Delete* writes `text = ""` and the empty record expires after 60 days. Each officer writes only their own note; the others' are read.
- **A closed trial is not reopened**: for a second trial of the same character a new one is written, with another `start`. Closed trials stay as history in the member card.
- **Retention**: like the history and extended notes, **no age limit** (owner's answer to SPEC-10 Q14, confirmed for trials with Q35 on 2026-11-26); the size limits stay. It disappears only with OFF-10 (a demoted officer).

### 4.2 Trust rules (TRI-01…TRI-05)

- **TRI-01 Officers only.** OFF-01…OFF-03 apply: a client that is not an officer's rejects every `trials` record (`restricted`); an officer accepts it only if the sender is an officer in their own roster; the author must have been an officer when they wrote it (`authorAny`). No exception for the member on trial: they neither write nor receive anything about their own trial.
- **TRI-02 Only the officer channel.** OFF-04…OFF-09 apply: records travel only on `OFFICER` or in whisper to an officer, with the double `officerOnly` check of `Sync` and `Transport`; until the channel is proven (S5) they stay on this computer, with the row *Only on this computer until the officer channel works.* In the `m` summary of `OHELLO` the set is a single group, `trials` (the entries go from 47 to 48, about 530 B).
- **TRI-03 Shape.** Ids, fields and limits of §4.1 (valid days, `ends ≥ start + 1`, `ends ≤ start + 120`, `state` among the four, `closed` only with a closed state); a note with an author different from the GUID in its id is rejected. Otherwise `owner`.
- **TRI-04 Transitions.** A new revision of a trial can: extend it (larger `ends`, state `open`) or close it (`open` → a closed state). It cannot reopen it, shorten it, change `char` or `start`: it is rejected with the reason `locked`, like a closed season (SEA-03).
- **TRI-05 A demoted officer** loses trials and notes along with the other officer data: M12.3 adds `trials` to the list of OFF-10.

The rejection reason (`restricted`, `authority`, `owner`, `locked`) reaches the `/accord debug` counter through `Net/Store.lua`. A `v0.11` client does not know the set and ignores it (SPEC-02 §6), without counting it as rejected.

### 4.3 Who sees

Only **officers and the Guild Master** (`Officer.VISIBLE_TO.trials = "officers"`, the table of SPEC-12 §1.1, SPEC-10 Q35). The member on trial sees nothing of the trial in Accord: the game can already say it with the rank name, if the guild has a rank for trials. Two officers who mark the same person together write two open trials with different `start`s or the same with the same `start` (the most recent wins, `Store.Compare`); the view shows one row per character, the open trial with the furthest `ends`, and says how many others it has open ("2 open trials").

### 4.4 The reminder at the end

- **The `trials` provider** of the Action Center ([SPEC-13 §2.1](SPEC-13-action-center-notices.md#21-the-provider)), registered by `Data/Trials.lua` with `feature = "recruit"` and `visible()` = `Officer.CanSee("trials")`: for every **open** trial with `ends` equal to or before today's day a row "Trial of <name> ended on <date>: decide" (`urgency` 2, `time` = the start of day `ends`, `who` = the name), which opens the *Trials* page on that trial and disappears when an officer closes it (or extends it). If the character is no longer in the roster the row says "<name> left the guild during the trial" (`urgency` 1) and stays until an officer closes it (*Cancel*). No row before the day of the end.
- **The notice** `trials.ended` (level `normal`, chat, type switch `notify.trials.off.ended`), **once** per trial and per end day: the notice key is `<trial id>:<ends>`, so the same reminder does not return at every login nor with a `/reload`, and an extension gives a new one at the new end. It leaves on the end day at the provider's first refresh (at login, or when the day turns while playing); an officer who logs in three days later sees the Action Center row and the notice once. It is the M12.3 criterion: "the reminder appears once, on the end day".
- **The login summary** (M9.5) counts the finished trials to decide in the provider's row, like the others.

### 4.5 The interface

- ***Trials* page** of the *Officers* tab: the open trials (name, rank, start, end, days left, number of notes) and below, in a selector, the closed ones of the last 90 days (older ones from the member card). Buttons: *Start trial* (a menu of roster members, with the length and the start, today by default), *Extend* (more days), *Passed*, *Not passed*, *Cancel*, each with a second click **Confirm**. The same page shows, in a third selector *Suggested mentors*, the mentors suggested for new members (§6.4).
- ***Trial* section** of the member card, officers only: with an open trial, the buttons *Passed* and *Not passed* (#479) close it with a second click **Confirm** (the double-click protection of UI-03), without queueing promotions (that stays in the trial window); the open trial or the last closed one, the officers' notes (one's own editable, in the multi-line window of the extended notes, `UI/OfficerNotes.lua`, the others read-only with author and age, M7.2).
- **Passed** offers, with a checkbox (off by default), to add to one's own manual action queue ([SPEC-12 §4.2](SPEC-12-officer-tools.md#42-the-queue)) a promotion to do in the game; Accord does not promote (RC-02).

### 4.6 How it is built (M12.3)

- `Data/Trials.lua` (`ns.Trials`) and `UI/Trials.lua` (`ns.TrialsView`). The set has `maxBytes` 1280 (the note); a trial over 256 bytes is rejected by `Trials.ValidRecord`. The start window (30 days back, 14 forward) is checked when an officer writes (`Trials:Start`), not when a record arrives: an old trial stays valid.
- TRI-04 looks only at a revision **newer** than the one held (`Store.Compare`); an older one passes and the store discards it as `older`, without counting it among the rejections. A revision with the **same `rev`** (two officers who wrote without seeing each other, for example closing the same trial with different outcomes) is not blocked: `Store.Compare` decides, the same on every client whichever arrives first (RAID-02 of the 2026-12-02 review). `days` also does not change: an extension moves only `ends`.
- *Passed* with the switch on adds to the M8.4 queue a `promote` entry to the rank right above the member's among those the officer can give (`OfficerOps:RankChoices`); without a possible rank, or with the member outside the roster, the trial closes anyway and the window says why.
- The name of a character who left the guild comes from the roster, then from the account, then from the last event of the history (§2 of SPEC-12); the row "<name> left the guild during the trial" appears only after a non-empty roster reading.
- The notice uses the book of `Notify:Seen("trials")`: one key `<id>:<ends>` per finished trial; a key that is no longer worth remembering (trial closed or extended) is removed from the book, and does not come back because `ends` never decreases. The Action Center provider has order 32 and the row has `mark` = the trial's revision.
- The *Trials* page is registered with `View.AddPage("trials", { order = 40, visible = … })`: a page with false `visible()` is not in the selector of the *Officers* tab (the switch off). The *Start trial* members menu is a `Widgets.Select` with the roster in name order. A trial's note is written in the extended-notes window, to which `OfficerNotesView:Open(guid, name, backend)` passes where to read and write.
- The demo (§8) adds the three trials and the two notes to `D.recruit.trials`, put in place only with `recruit` on.

## 5. The welcome (M12.4)

### 5.1 Who is new

The list appears **only on the new member's client** and only if the client knows the character joined **after** the addon, in the guild, was already seeing the roster: whoever was in the guild when the guild installed Accord does not get it, as the first reading of the history does not "make the whole guild join" (TL-02). A character is **new** if ONB-01 holds and neither of the exclusions ONB-02, ONB-03 applies:

- **ONB-01 The join is known.** One of two signs:
  1. **seen by this client** (`how = "seen"`): the client reads the character's guild (`AzerothAccordDB.chars[realm][GUID].guild`, updated at every reading by `Data/Accounts.lua`) and the value held was another guild or none (`""`); the join time is the reading time. It applies to whoever had Accord before joining. It does not apply if the account already had that guild's data (created more than `Onboarding.KNOWN_MARGIN` = 60 s earlier): it knew it, so it is not a first join, and a "no guild" reading made while the game was not ready does not make an old member look new.
  2. **from the guild log** (`how = "log"`, **[to verify]**): the game's guild event log (`QueryGuildEventLog`, then the global `GetNumGuildEvents` and `GetGuildEventInfo`, which the Forever dump `1.60.1` does not list: there is only the event `GUILD_EVENT_LOG_UPDATE`; the functions with the same name in the dump are those of `C_Calendar`) has a join (`join`) of the own character in the last `Onboarding.NEW_DAYS` = 14 days; the join time is now minus the age of the event. Without realms the whole names are compared (M41.1): a namesake's join is not the own one, and a log that gives the first name alone finds nothing. It applies to whoever installs Accord after joining. It is read once, 60 s after the first login in the guild without an entry in `onboarding`; without the functions the sign is missing and only the first remains.
- **ONB-02 The addon was already there.** The client holds at least one record of this guild written by **another account** with a `time` earlier than the join (the proof that an Accord client of the guild was seeing the roster before). Without it, the character is not new: it is the guild starting to use Accord.
- **ONB-03 Not an alt.** Another character of the same account (`AzerothAccordDB.chars`) was already in this guild before the join (its read guild is this one, since earlier: `guildSince`, the time since which the client reads that guild for that character, added in M12.4 because `guildAt` is updated at every reading; without it, `guildAt`): whoever brings an alt into the guild is not a new member.

The sign is written once in `onboarding[GUID] = { joined, how }`; a character without the signs, or an alt (ONB-03), has `onboarding[GUID] = { none = true }` and is no longer checked. The key is per guild: every guild has its own entry, and whoever leaves and re-enters the same one keeps the earlier one.

ONB-02 cannot yet be known at the time of joining: the guild's records arrive with synchronisation, minutes later. The entry is therefore born as to be confirmed and the character is **new** from the first record that satisfies it (`known`, once and for all): before that nothing is seen, and without that record the entry stays so until expiry.

### 5.2 The entries

Four fixed entries, in order; each **ticks itself off** when the data is there (ONB-04) and is reread after the events of the module concerned. An entry that cannot be done in this guild is **not shown**:

| Entry | Ticks when | Not shown if | The click opens |
|---|---|---|---|
| `read` *Read the guild info and rules* | the account has read (`handbook.read`, SPEC-15 §5.4) the page `P:info` and the page `P:rules`, each if it exists and is visible | `raid` off, or neither of the two pages exists or is visible | the handbook at the first unread one |
| `main` *Choose your main* | the account has a **chosen** main (`Accounts:Main()` = `"chosen"`, [SPEC-05](SPEC-05-roster-alts-contacts.md)), or has a single character | — | the *Main character* card of *Settings* (the player's own member card does not offer choosing the character that is already the main by default) |
| `discord` *Add your Discord name* | the own `contacts` record has a Discord name, shared or read from the game | — | the Discord name card in *Settings* |
| `season` *Declare for the season* | with the Accord source, the account has a declaration in the open season (even *Not sure yet*); with FDCP, FDCP's `GetMember` finds a character of the account in the pool (**[to verify]** on a member's client) | `season` off, or no open season (it appears when an officer opens it), or with FDCP not loaded | the *Season* view, or FDCP |

A ticked entry stays ticked (`done[entry]` = time) even if the data later changes: the list welcomes, it does not watch. When all the shown entries are ticked the card says "All done. Welcome to <guild>!" for the rest of the session (`completed`), then no longer appears.

### 5.3 Where and for how long

- **The *Welcome* card** at the top of the Action Center's *Inbox* page (above the summary card, SPEC-13 §2.4), with the entries, the count ("2 of 4 done") and *Dismiss*; and a row of the `welcome` provider (urgency 1, "Welcome checklist: 2 of 4 done") that opens it. Without the `actions` switch the card is not there, and the list opens only with `/accord welcome`.
- **A chat line**, once (`notified`), when the character turns out to be new: "Welcome to <guild>! Accord has a short checklist for new members: /accord welcome".
- **Dismiss** closes it forever for that character (`dismissed`, M12.4 criterion: it can be closed); the list disappears anyway `Onboarding.SHOW_DAYS` = 30 days after the join.
- **`/accord welcome`** opens the list to anyone, even those who are not new or have closed it, in a small window with the same card: without an entry in `onboarding` it shows the same entries with their state, without an Action Center row and without writing anything.
- The chat line comes out after the quiet hours (`Notify:WhenFree`). *Delete guild data* (M6.1) keeps `onboarding`, so a closed list stays closed.

### 5.4 How it is built (M12.4)

- `Data/Onboarding.lua` (`ns.Onboarding`) and `UI/Onboarding.lua` (`ns.OnboardingView`); `UI/Actions.lua` asks the view for the card at the top of the *Inbox*; `UI/Settings.lua` has `View:ShowCard("main" | "contacts")`.
- `Data/Accounts.lua` emits `CHARACTER_GUILD_CHANGED(guid, from, to)` when the guild read for a character changes: it is the `seen` sign. The log is read with `Compat.Guild.QueryEventLog` and, 10 s later, `Compat.Guild.EventLog`.
- The whole store is looked at once per entry and per session (ONB-02); after that the arriving record is enough (`STORE_CHANGED`). The entries are reread 0.5 s after the events of their modules.

### 5.5 Only on this computer

The list writes no records and sends nothing: it reads data the client already has. Officers do **not** see a new member's progress (SPEC-10 Q36): it would need a new set with a message for every entry, and the list is a help for whoever joins, not a control. Whoever wants to know whether a new member has chosen the main or declared already sees it in the roster and in the season.

## 6. Mentors (M12.5)

### 6.1 The `mentor` set

A set synchronised on `GUILD` like the others, one record per account that offers itself:

| Field | Values | Notes |
|---|---|---|
| id | `M:<GUID>` | the character the mentor wants to be contacted with |
| `on` | `true` | the offer is valid |
| `off` | `true` | the mentor left the list: no other field (except a removal) |
| `removed`, `reason` | `true`, 1–120 bytes | since 2026-12-01: an officer removed the offer, with a message to the player (with `off`) |
| `topics` | from 1 to 6 (since 2026-12-01; an older offer without topics is still accepted) among `raids`, `dungeons`, `pvp`, `professions`, `leveling`, `addons` | the topics they help with |
| `note` | 0–80 bytes | free text, without `|`, line breaks or control characters |

Exactly one of `on` and `off`. `maxBytes = 384` (the estimate of a record with all topics and the longest note exceeds the 256 bytes foreseen in M12.1). The set has a **summary entirely of its own** (`summary = "mentor"`: `mn` of the `HELLO` and `DIGEST`, `mnb` of the `BHELLO`, [SPEC-02 §4](SPEC-02-network-protocol.md#4-synchronisation)): a new or changed offer does not make the other data of its author be requested, and a client that does not know the set (up to `v0.11.0`) sees the same summaries as before. In `v0.12.0` it was in the separate summary of the addon census (`c`), which a `v0.11.0` client computes without the offers: the two repaired each other forever (fixed after `v0.12.0`). An `off` record expires 60 days after its `time` (like a deleted extended note); an `on` record does not expire, but counts only if the character is in the roster.

**Trust rules (MEN-01…MEN-04):**

- **MEN-01 Only the own offer.** A record `M:<GUID>` is accepted only if the author is `GUID` or a character of the same account with the mutual list (NET-10), or if an officer relays it (NET-11) with the author's content; nobody, officers included, puts another in the list (`owner`), like SEA-01.
- **MEN-02 Shape.** Fields and limits above; an unknown topic, a note with `|` or a record with other fields are rejected (`owner`).
- **MEN-03 One per account.** `Mentors:Join` rejects (`account`) the offer of a second character of the account (the old one is left first); if live offers of two characters of the same account arrive, the view shows the one with the oldest `time` (on a tie the lower GUID), without rejecting the other, like SEA-05.
- **MEN-05 Removal by an officer (2026-12-01).** A record `{ off, removed, reason }` on `M:<GUID>` is accepted from any author who is an officer (NET-12, `authority`, `authorAny`), with a message of 1–120 bytes without `|` or control characters. It removes the offer from everyone's list; the player's client, when it receives it, publishes the notice `mentors.removed` (Data/Notify.lua) with the officer's name and the message. The player can offer again. A client up to `v0.19.x` rejects the record (`owner`) and keeps showing the offer until it updates.
- **MEN-04 Pace.** At most 10 revisions per hour per author are accepted by whoever receives (`rate`): entering and leaving continuously does not flood the guild. An `off` that follows a valid offer held by the receiver is always accepted (one leaves whenever one wants); the author's client too refuses to enter or modify beyond the limit, never to leave.

### 6.2 Joining and leaving

- **Only from the click** (RC-04): *Offer to mentor new members* in the *Mentors* page opens the offer dialog; *Save* puts in the list only with **at least one topic** chosen (`notopic`, since 2026-12-01; before, the click was enough) (the *What I share* row, §8, only shows it since 2026-11-30, [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)). No record exists before the click: the offer is **off by default** (SPEC-10 Q37).
- **Leaving** (*Leave the mentor list*) writes `off` at once (a new revision, so it reaches everyone) and the account disappears from the list and from the pairs of every client on its arrival; whoever receives an `off` removes the pairs already shown at the next redraw. One can return whenever one wants (a new `on`). It is the M12.5 criterion.
- **Whoever leaves the guild** no longer appears (is not in the roster); their record stays until it expires or they change it.

### 6.3 The mentor list

The *Mentors* mode of the *Reputation* view shows **all** members the list of live offers (character name, account main, topics, note, online or not) with the *Whisper* button (opens the chat box with `/w Name `, like SOC-20: the addon sends nothing). Filter by topic. At the top, for the player, their own offer with *Edit* and *Leave*. The list is public because whoever offers wants to be found; the **pairs** are not (§6.4).

### 6.4 The suggested pairs

Only on the client of an officer or the Guild Master (`Mentors.PAIRS_VISIBLE_TO = "officers"`, a single point, SPEC-10 Q37), computed when the *Trials* page or the card of a new member is opened, **never saved and never sent** (RC-05).

- **The new members** (from the officer's point of view): the accounts with an open trial (§4) and those with a `join` event in the officers' history ([SPEC-12 §2.2](SPEC-12-officer-tools.md#22-events-and-records)) in the last `Mentors.NEW_DAYS` = 30 days, still in the roster. The welcome list (§5) is not needed: it is only on the member's client.
- **The mentors**: the accounts with a live offer (§6.1), in the roster, different from the new member and who are not themselves new members.
- **The score** comes from the social graph of [SPEC-07 §3](SPEC-07-reputation-social.md#3-social-index) (minutes of play together per pair of accounts in the last 30 days, the same as the social index and the group map), in this order:
  1. **together** = the minutes between mentor and new member (they already know each other);
  2. **in common** = the sum, over the companions `c` of both, of `min(minutes(mentor, c), minutes(new, c))` (they play with the same people);
  3. **same group** of the group map (SOC-10) before the others;
  4. **common hours** of the availability map ([SPEC-14 §8](SPEC-14-calendar-raids-season.md#8-availability-map-m108)), with `season` on: the cells in which both usually play (level 2 or more), if the officer sees the names (Q23);
  5. on a tie the higher level of the mentor's main, then the name.
  Same data, same pairs on every officer client.
- **How many**: for each new member at most 3 mentors; a mentor appears as the **first choice** of at most `Mentors.MAX_PER_MENTOR` = 3 new members, assigned in order of joining (the oldest first): beyond that, the first choice goes to the next, so a heavily played mentor does not get everyone.
- **What is shown**: next to each new member the mentors with the reason ("2 h together", "plays with the same people", "same group", "usually online at the same hours"), or "No play together yet" when the graph says nothing; *Whisper* for the mentor and for the new member. No pair is accepted or recorded: the officer talks to the two in the game.
- **Only who offered**: the computation starts from the list of live offers at the moment of the computation; an account without an offer, or with `off`, is never a suggested mentor (M12.5 criterion).

The minutes of play together are data that every client receives (`coplay` goes to the whole guild, SPEC-03 §4): keeping the pairs for officers is an **interface rule**, like the census names (SPEC-10 Q17) and the group map (Q3), and *What I share* says so (§8). Co-play has no switches ([ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)).

### 6.5 How it is built (M12.5)

- `Data/Mentors.lua` (`ns.Mentors`) and `UI/Mentors.lua` (`ns.MentorsView`). *Offer to mentor new members* writes at once an offer without topics; *Edit* opens the window with topics and the note (line breaks and control characters become spaces, the `|` is removed, over 80 bytes it is not saved). *Leave* writes `off` for every live offer of the account. From another character of the account *Edit* and *Leave* act on the existing offer.
- The *Mentors* mode is the fifth of the *Reputation* view (order 50), with the search box by name. The *What I share* row shows the offer without switches (since 2026-11-30, [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)): one offers and withdraws in the *Mentors* page.
- The pairs: `Mentors:Newcomers` (open trials and joins of the last 30 days; the order of joining is the first recent join, otherwise the start of the trial), `Mentors:Pairs` (computed at every opening on the graph of `Social:Result()`; until the graph is computed the page says so), `Availability:Common` for the common hours. The reasons shown are all the true ones; *No play together yet* when the graph says nothing. A mentor who is already the first choice of 3 can appear as the second or third.
- Known limit: an account with a recent join counts as new even if that join is of an alt of a long-standing member (the rule of §6.4 looks at the history, not at the welcome), and in those 30 days it is not suggested as a mentor.
- The demo (§8) adds five offers to `D.recruit.mentor`.

## 7. Traffic

Estimate for the 50-client guild of [SPEC-02 §4](SPEC-02-network-protocol.md#4-synchronisation):

| Part | Where it travels | Estimate |
|---|---|---|
| Recruitment text | nowhere | 0 |
| Welcome | nowhere | 0 |
| Suggested pairs | nowhere (computed on the data the client has) | 0 |
| `trials` | only `OFFICER` and whisper between officers (TRI-02) | a trial about 120 B on the wire, a note up to about 900 B; a few writes a week; an entry of 11 bytes in the `m` summary of `OHELLO`: less than **2 B/min** per officer |
| `mentor` | `GUILD`, in its own summary (`mn`/`mnb`; in `v0.12.0` with the addon census) | about 150 B on the wire per record, written only by a click; with the guild aligned the measured cost is below the measurement noise; at the first exchange see below |

**The first exchange.** On the day `recruit` is turned on no `trials` or `mentor` record exists: offers and trials are born from clicks, scattered over the following days, so M12 **does not add** to the first exchange of the availability maps nor to that of the handbook. The ceiling stays the one the owner accepted for the first exchange (SPEC-10 Q26, R17): the average up to about **550 B/min** and the busiest client at the measured peak (2.3 KB/min); with the guild aligned the average at most **450 B/min** and the busiest client **2 KB/min** ([SPEC-09 §7](SPEC-09-quality-release.md#7-shared-traffic-budget-m10)). The limit **does not rise for M12**.

**Measured in M12.5** (`Tests/test_mentors.lua`, `recruit` on, the M10.8 scenario: 50 clients, 45 minutes, one account in ten that enters the mentor list and leaves it, that is ten writes, many more than the few a week expected). With the guild aligned: average **318 B/min** (324 without mentors), the busiest 774 B/min, within the limits. At the first exchange of the maps: average **560 B/min** (530 without), the busiest 2667 (2353); on seeds 42–45 average 543–583 B/min, the busiest up to 2667. The foreseen reduction (the separate summary) is applied and lowers the peak of the busiest (from 3353 to 2667) but not the average: it slightly exceeds the 550 B/min accepted for the first exchange with Q26. For this scenario the owner accepted up to **600 B/min** average and **2816 B/min** for the busiest client (2026-11-26, [SPEC-10 Q39](SPEC-10-risks-open-questions.md)), and the test enforces them; the rest of the limits do not change. M12.3 measures the trials in the officers' simulator of M8.2 (`Tests/test_sync_sim.lua`): no record on `GUILD` nor in whisper to a member, and the traffic of the officers' sets under the 150 B/min per officer of SPEC-12 §1.5.

**Since 2026-11-30** ([SPEC-10 Q122](SPEC-10-risks-open-questions.md)) the ceilings of this first exchange are **650 B/min** average and **3072 B/min** for the busiest client (measured 603 and 2824).

## 8. *What I share*, diagnostics, demo, backup

- **What I share** ([SPEC-11 §5](SPEC-11-data-trust.md#5-what-i-share-panel-m76)), with `ShareModel.Add` and `def.feature = "recruit"`:
  - row **Mentor offer** / *Offerta di mentore* (`mentor`): to whom *the whole guild*; the content: offer valid or not, topics, note, with `rev` and age; the switch is the offer itself (*Offer to mentor new members* / *Offriti come mentore ai nuovi membri*, off by default); the note says: "Officers may see you suggested as a mentor for new members, from the time you played together." With the offer off and an `off` record the row says that the exit was sent;
  - row **Welcome checklist** / *Lista di benvenuto*: *only on this computer*, no switch (nothing is sent);
  - for officers, the *Officer tools* row of SPEC-12 §7 adds the trials written by this character and their trial notes (**counts**, never the text), to whom *officers, on the officer channel* (or *only on this computer* until the channel is proven);
  - the recruitment text does not appear: it is not shared (the officer's two lines stay on the computer).
- **`/accord debug`**: for `trials` and `mentor` the number of records and the rejections by reason; for the welcome the sign used (`seen`, `log`, `none`) and whether the guild log functions are there. Never names, GUIDs or texts (SPEC-09 §6).
- **Demo** (M7.4, `Data/Demo.lua`): each step adds its part to the invented guild: M12.2 an open season with its declarations, a target composition with two gaps and the *Guild info* page (only with `recruit` on); M12.3 three trials (one ending today, one extended, one closed) with two notes; M12.4 the list of a new character with two entries ticked; M12.5 five mentor offers and the new members with the pairs. In the demo nothing is sent.
- **Backup** (M7.5): none of the M12 parts goes into the personal backup; the mentor offer comes back from synchronisation (the other clients hold it), trials are officer data, the list is local.

## 9. Tests per step

| Step | File | Cases |
|---|---|---|
| M12.2 | `Tests/test_recruit.lua` | the text changes when the gaps change (a declaration, the target, the FDCP source); gaps of MS1, not of MS2; description from the first paragraph of `P:info`, with links reduced to text, cut on the word; missing parts with the reason (no season, no target, no gap, page absent or template, `raid` or `season` off); `chat` within 255 bytes and `discord` within 1900 characters even with Italian text; no `|`; no send function called (REC-01); officers only; switch off |
| M12.3 | `Tests/test_trials.lua` | only officers write and receive; a member rejects every record, even their own; never on `GUILD` nor in whisper to a member (every message of the simulator), only on this computer without S5; extension yes, reopening and shortening no (`locked`); one note per officer, only its author; the reminder appears on the end day, once, even after a `/reload` and a second login, and again after an extension; the row disappears on closing; whoever leaves the guild; OFF-10 deletes the trials; switch off |
| M12.4 | `Tests/test_onboarding.lua` | a character that joined with Accord already installed has the list; one who was in the guild when the guild started using Accord does not (ONB-02); an alt of an account already in the guild does not (ONB-03); the guild log sign with the mock client and without the functions; each entry ticks itself off and does not go back; entries hidden when they cannot be done; *Dismiss* forever; 30 days; nothing is sent; `/accord welcome` for anyone |
| M12.5 | `Tests/test_mentors.lua` | only the own offer (MEN-01), one per account, pace; one leaves at any moment and the exit reaches everyone; only who offered is suggested; deterministic score and order on the same graph; at most 3 per new member and 3 first choices per mentor; the pairs only on an officer's client, never in a record or in a message; traffic in the simulator (§7); switch off |

## 10. What remains to verify in the client

In the M12.9 test (`docs/checklists/M12.md`):

- the exit criterion: an officer copies a recruitment text built from the season's gaps; a member on trial appears in the Action Center when the trial ends; a new member sees the welcome list;
- that the 255-byte `chat` line, with accented letters, fits whole in the game's chat box and in a channel, and the `discord` text pasted in Discord;
- the guild event log on Forever: whether the global `QueryGuildEventLog`, `GetNumGuildEvents` and `GetGuildEventInfo` exist, whether a plain member can read them, whether the own character's join is there and with which age; without them, only whoever had Accord before joining sees the list by itself (SPEC-10 R19);
- that the character's guild is read right after the join (`GUILD_CHANGED`, `PLAYER_GUILD_UPDATE`) and the `seen` sign is born at the right moment;
- the officer channel (S5) for trials and notes, and a member who does not receive them;
- the end day of a trial: the reminder leaves at 00:00 UTC of day `ends` (one or two in the morning in Italy), with the server time; to check that the date shown, UTC as in the history, is the one the officer expects;
- with FDCP as source, that `GetMember` on a member's client says whether their character is in the pool (the `season` entry of the welcome);
- the suggested pairs with the real group play of a guild (a dungeon evening with a new member);
- *Whisper* from the *Mentors* mode and from the suggestions (also with a name with a space), and the look of the mode, of the offer window and of the third selector of the *Trials* page.
