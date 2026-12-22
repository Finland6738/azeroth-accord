# M32 — Guild events: sign-ups, line-up, attendance, warnings

> **Approved by the owner on 2026-12-20** (issue [#710](https://github.com/Finland6738/azeroth-accord/issues/710)), with the recommended answers to Q293–Q299 in [SPEC-10](../specs/SPEC-10-risks-open-questions.md). **M32.1 is done** (2026-12-20); the code of the events was to wait for the change-over. **On 2026-12-21 the owner said to start now with the switch off, and decided the limit of a login after days away ([Q338](../specs/SPEC-10-risks-open-questions.md)). M32.2 to M32.6, the first part of M32.7 (the notices) and M32.8 (the attendance) are done. Since M32.7b (on `main` 2026-12-22, PR #847) the switch `schedule` is on and the old page Events is gone. The limit of the login grows with the members online since the owner's answer to [Q339](../specs/SPEC-10-risks-open-questions.md): M32.4 may start.**

**Goal:** guild events inside the game, in the way Raid-Helper works on Discord: members sign up with a character, an organiser makes the line-up, officers record who came and may give a warning.

Specification: [SPEC-30](../specs/SPEC-30-guild-events.md), with six images. Decision: [ADR 0049](../adr/0049-guild-events-in-accord-attendance-and-warnings-by-officers.md).

**Exit criterion:** the owner's guild plans its raids for four weeks only with Accord: events, sign-ups, line-up and attendance, with no lost sign-up and no slow frame.

## When

- **The code was to start only after the change-over of the guild to the new engine ([M31.4](M31-engine-changeover.md))**, because it adds shared data and is designed on that engine only. On 2026-12-21, with M31.4 ready and waiting for the owner's checks in the game, the owner said to start with the switch off: it does nothing until the new engine runs.
- **Except M32.1, done before it**: the owner decided on 2026-12-20 not to wait for the end of the seven days of M31.3, so it is in `v0.31.0` itself. Without it, whoever updates later would stop receiving other data of who updated first ([SPEC-30 §6.5](../specs/SPEC-30-guild-events.md#65-a-client-that-does-not-know-a-set)).
- **Both releases come after `v1.0.0`** (owner, Q299): `v1.1.0` and `v1.2.0`. The steps may be written before it, with the switch off, while the new engine is watched for 30 days.

## The two releases

| | What it has | Steps |
|---|---|---|
| **First useful release, as small as it can be** | the list, the card, sign-ups with roles, places and reserve, official events and member runs, the line-up, the ranks, the notices. The old page Events and the calendar go | M32.1 to M32.7 (7a: the notices; 7b: the release) |
| **Second release** | attendance, warnings with the number for everybody, templates and repeats, the Raid-Helper paste, the month, inviting from the line-up | M32.8 to M32.12 |

Why the line-up is already in the first: officers have one today, and would lose it. Why attendance is not: it is worth something only when there are events with sign-ups to compare it with.

## Budget

ESTIMATE, from [SPEC-30 §6](../specs/SPEC-30-guild-events.md#6-the-data). Each step reports its own numbers here.

| | Planned | Limit |
|---|---:|---|
| Lines that count for the sync | 10 used by M32.1, **12 by M32.2**, none by M32.3 to M32.7a, **6 by M32.8**; none planned after it | 40 left of 12,000: 11,960 with M31.4 (2026-12-21). **11,990 on `main` after M31.5 and M32.7b** (2026-12-22): M32.7b took 9 lines out with `raidev` |
| Lines of `Data/` and `UI/` | 4,400 new, 2,300 removed. M32.2: `Data/GuildEvents.lua`, 538; M32.3: 188 more; M32.4: `UI/Schedule.lua` and `UI/ScheduleCard.lua`, 1203; M32.5: `UI/ScheduleFormModel.lua`, `UI/ScheduleForm.lua`, `UI/ScheduleDialogs.lua`, 1159, and 120 more in the two pages; M32.6: `UI/ScheduleLineupModel.lua` and `UI/ScheduleLineup.lua`, 1109, and 120 more in the others; M32.7a: `Data/GuildEventNotices.lua`, 419, and about 90 more in the others; M32.8: `Data/GuildEventLog.lua`, `UI/AttendanceModel.lua`, `UI/Attendance.lua`, 1,085, and about 120 more in the others | none |
| Texts, in nine languages | 220. M32.4: 86; M32.5: 108; M32.6: 50; M32.7a: 22; M32.8: 75. **341 so far, over the 220 of the estimate** | – |
| Traffic of one client | 31 B/min in the worst ten minutes. **Measured (M32.3): 358 on average and 586 the busiest** in an evening with a new event and 40 sign-ups, everything else of the guild counted | 500 on average, 2,048 the busiest |
| Many logins together, after a week | **Measured (M32.3): 2.9 KB each** | 10 KB each |
| One login after a week away | 30 to 35 KB. **Measured (M32.2, 2026-12-21, offline): 43 to 47 KB** with one record for each sign-up, **34 to 36** with one for each player | 10 KB: over it in both shapes. **60 KB since 2026-12-21** (the owner, Q338). **Measured again on the real records (M32.3, five seeds): 42.9 KB** with 40 online, 47.5 with 30 other changes; **with 80 online 59.8, 61.6 with other changes, 65.7 in the first week of events**. Since Q339 the limit is 0.5 KB higher for each member online over 40, 80 KB with 80: inside it |
| Memory | 1.6 to 3.5 MB. **Measured (M32.3): 1.2** | 4 MB more; the engine is over its goal already |

**Rule of stop:** if M32.3 measures one login after a week over 60 KB for the whole guild, or 0.5 KB more for each member online over 40 (ENG-N4a; Q338, Q339), many logins together over 10 KB each, a client over 500 B/min on average or 2,048 at most, or more than 4 MB of memory, the work stops before any page is written and the owner is asked. A limit is never raised by a session.

**Applied on 2026-12-21, in M32.2.** The login was measured before the code, because the way out would have undone part of this step. Both shapes are over, and so is every other one that was tried; a guild without any event is at the limit too, when 30 members change one small record each. The numbers and what they contain are in [SPEC-30 §6.4](../specs/SPEC-30-guild-events.md#64-traffic-memory-time). The owner answered Q338 the same day: one record for each sign-up, and the limit above.

**Applied again on 2026-12-21, in M32.3**: everything is inside with 40 members online, the number SPEC-30 §6.4 was planned with; one login is over with 80. The rules of the places do not depend on it, so the step is on `main` with the switch off, and the owner was asked. **Answered the same day ([Q339](../specs/SPEC-10-risks-open-questions.md)): 60 KB with up to 40 online, more with more players.** M32.4 may start.

All steps: the switch `schedule` stays off until M32.7; no test or text of an earlier step is loosened; nothing is sent by a page that is only looked at.

## First release

### M32.1 — A set that an older client does not know
- Branch: `step/m32-1-unknown-sets`. Size: small. Suggested: Opus, high.
- Done on 2026-12-20, before M31.4, by the owner's word of that day: it did not wait for the end of the seven days of M31.3.
- Scope: a list with an entry of an unknown set is checked, kept and passed on; the entry is counted and not asked for; the sums of the beacon stay equal on old and new clients (SPEC-30 EVT-43).
- Done when: [x] `test_events_unknown_set` is green; the random histories and the traffic tests of the engine give the same numbers as before, to the byte (short forms).
- Found on the way: a content that travels with its list had no entry, and an older client cannot make it; a question for *all* was answered, and the others silenced, by who does not have it. Both corrected for the sets to come ([SPEC-29 §9.8](../specs/SPEC-29-sync-engine.md#98-a-set-of-a-later-version-m321)). `Engine/` 8,591 lines, 11,902 with everything counted.
- From the game: nothing.

### M32.2 — Records, rights and ends
- Branch: `step/m32-2-records`. Size: large. Suggested: Opus, high.
- Depends on: M31.4, M32.1.
- Scope: the set `events` (`E:`, `S:`, `L:`; the kinds of the second release are known and not written, SPEC-30 §6.5), with its rows in `Engine/Sets.lua`, `Store.SETS` and [annex A](../specs/SPEC-29-data-sets.md); who may write each record; the choice of the ranks (`guildcfg`); the end worked out from the name; the switch `schedule`.
- Done when: [x] `test_events_data` is green, with every refusal of SPEC-30 §6.1 tried by a client that cheats.
- Built (2026-12-21), after the measure and the owner's answer (see *Rule of stop*): `Data/GuildEvents.lua` with every kind of record, its limits, its end and who may write it; creating, changing, closing, cancelling and deleting an event, the own sign-up, the save of a line-up and the choice of the ranks, called by nobody until the pages come. `test_events_data` (108 wrong records) and `test_events_cheat` (whole clients, one with a changed addon). No text yet.
- For M32.3: `SignUps(key)` gives one record for each character; EVT-24 (one for each player, the later one), the order by `p` and what does not count (level, rank) are still to be worked out. For M32.5: the reasons of a refusal are in the header of the module; the text of an event in other alphabets has to be shorter (SPEC-30 §6.2).
- From the game: nothing.

### M32.3 — Places, order, reserve, and the measure
- Branch: `step/m32-3-places`. Size: medium. Suggested: Opus, high.
- Scope: the rules of SPEC-30 §3.2, §3.3 and §4.2; then the traffic, the login and the memory on five seeds in the short form.
- Done when: [x] `test_events_places`, `test_events_sync` and `test_events_traffic` are green; the numbers are in the table above. **If one is over, the work stops here.** One was: one login with 80 online; the owner answered Q339 the same day.
- Built (2026-12-21): `GuildEvents:Standing(key)` says who has a place, who is on the reserve and why, who does not count; `GuildEvents.Work` is the same from the records alone, and the order in which they come changes nothing (200 random orders). *Closed when full* is asked by who signs up. A new field of the event, `z`: the moment of a closing by hand, or of a move that put the closing in the past; without it nobody could tell who had signed up before. How the rules were read where they leave something open: SPEC-30 §3.2 and §4.2, *As built*.
- For M32.4: `Standing` gives `nil, "roster"` until the roster is here: the page says that it is loading. Asking for every event at once took 17 ms on the computer of the tests: spread it. A character under the level may still sign up: the form should say that it will not count.
- For M32.6: the reserve of a line-up is shown in the order it was saved; an empty line-up gives the places back to the order of the sign-ups.
- From the game: nothing.

### M32.4 — Schedule and the card
- Branch: `step/m32-4-schedule`. Size: large. Suggested: Opus, medium.
- Scope: the list with sort, filters and search, *Your next event*, the card, the own answer, all the texts in nine languages; the images made again from the real texts.
- Done when: [x] `test_events_view` is green; the page stands in the narrow panel of the guild window too.
- Built (2026-12-21): `UI/Schedule.lua` (the list) and `UI/ScheduleCard.lua` (the card and the own answer), with everything they show in plain functions. How the open points were read: SPEC-30 §9.2 and §9.3, *As built*. No line of `Engine/`. The images *events-list* and *events-card* are made from the addon's texts now.
- For M32.5: *Create event* goes at the end of the filters' row; *Edit*, *Close* and *Cancel* have no place yet, the head of the card (`Card.HEAD`) has room at the right in a wide page, and in a narrow one it holds *Event* and *Sign-ups*. After publishing, `ScheduleView:Open(key)` shows the card.
- For M32.6: the sign-ups' card has a title where *Sign-ups* and *Line-up* may be a choice. With a saved line-up the card already shows its places, its reserve, *added by hand*, *no longer signed up* and *Your place: group 2*.
- For M32.7: `ScheduleView:Open(key)` for the notices and the Action Center; `/accord events` moves to this page; the texts that this page shares with the old one (`EVENTS_COL_*`, `EVENTS_ANSWER_NONE`, `EVENTS_NAME_ROLE`, `EVENTS_ERR_ROLE`) stay.
- From the game: how it looks, with one event made by hand: [the checklist](../checklists/M32-guild-events.md), after M31.4.

### M32.5 — Creating, changing, cancelling
- Branch: `step/m32-5-form`. Size: medium. Suggested: Sonnet, high.
- Scope: the form for official events and member runs, duplicate, move, cancel with a reason, the dialog of the ranks, *Make the group* to the group finder.
- Done when: [x] `test_events_form` is green, keyboard included.
- Built (2026-12-21): `UI/ScheduleFormModel.lua` (the draft, what the form turns it into, the words of every reason, the actions of the card), `UI/ScheduleForm.lua` (the form), `UI/ScheduleDialogs.lua` (the questions and the dialog of the ranks); *Create event* and the choice of the ranks at the end of the filters' row; the icons over the card; *Make the group* (`GroupsView:Compose` takes an instance's mapID now). The image *events-create* is made from the addon's texts. How the open points were read: SPEC-30 §9.8, *As built*. No line of `Engine/`; `GuildEvents.Config()` is a new reading function of the ranks, `GuildEvents.Work` is as it was. **One text of M32.4 changed**: *Reserve* says *Only if needed: the organiser chooses.* (the owner, 2026-12-21).
- **Not here, on purpose:** the move is not a button of its own: *Edit* with a new day or start is the move (EVT-17, EVT-18). Templates, repeats and *Save as template* of the image are the second release's, so the new image has none of them.
- For M32.6: the card has the room for *Line-up* in `ScheduleCard.ACTION_ORDER` (one more icon, or the title of the card where *Sign-ups* and *Line-up* may be a choice); `FM.Actions(model)` is the list of what a player can do and the place to add it. A form `d.mode == "edit"` keeps the line-up as it is (the data module writes the event only). The questions of the page are `ScheduleDialogs:Ask{ title, text, confirm, field, onConfirm }`.
- For M32.7: `ScheduleView:Open(key)` for the notices; the texts of the form are `EVTF_*`, those of the card's icons `EVT_*`; the old page Events is as it was.
- From the game: how it looks, the keyboard, the narrow panel: [the checklist](../checklists/M32-guild-events.md), part 2.

### M32.6 — Line-up
- Branch: `step/m32-6-lineup`. Size: medium. Suggested: Opus, medium.
- Scope: `Data/Composition.lua` on the new events: eight groups, reserve, one save, *Fill by role*, MS2, no answer and absences, members added by hand; FDCP as the source.
- Done when: [x] `test_events_lineup` is green, and the rules of `test_composition` that stay are too.
- Built (2026-12-21): `UI/ScheduleLineupModel.lua` (the draft, every step, *Fill by role*, the save, the field of the keyboard) and `UI/ScheduleLineup.lua` (the page), opened by the button *Line-up* of the card; FDCP's facts on the card. How the open points were read: SPEC-30 §5, *As built*. No line of `Engine/`, and `GuildEvents.Work` is as it was: `Standing(key, places)` asks it with the draft in place of the saved line-up, `GuildEvents.ByFDCP` is EVT-39, `Composition.PlanFill` is the rule of *Fill line-up* taken out of `FillPlan`, for both. The images *events-lineup* and *events-create* have the arrangement of the pages now.
- **Not here, on purpose:** inviting the line-up and setting the raid groups (M32.12a), the paste of Raid-Helper (M32.11; a saved line-up keeps the `h` that it has).
- One draw of the page with 60 sign-ups and 40 placed: 6.4 ms on the computer of the tests, once for each click and not while nothing changes; a move 2.7, *Fill by role* 5.7. To look at in the game with a full raid.
- For M32.7 (done in M32.7a): `ScheduleLineup:Open(key)` opens the page. With the saved line-up `Standing(key).rows[char].group` is the group for the notice *your place in the line-up changed*. When `UI/Events.lua`, the calendar and `raidev` go, `Composition.PlanFill`, `SeasonRoles`, `SeasonWithout`, `SeasonRows`, `Target` stay, and `RaidHelper.AccountKey` is used by the new pages too: it has to stay or move. With FDCP as the source a member's client has no night of FDCP, so the card says the place by the order of the sign-ups: the notices should not promise more than that.
- From the game: dragging names, the menu, the field, the narrow panel: [the checklist](../checklists/M32-guild-events.md), part 3.

### M32.7 — Notices, the old page goes, release
Split on 2026-12-21 in two parts, because the guild still runs the old engine and has only the old page: the first part is code that does nothing while the switch is off; the second one is the release.

#### M32.7a — The notices, the rows of the Action Center, and what gives way
- Branch: `step/m32-7-notices`. Size: medium. Suggested: Sonnet, high.
- Scope: the notices of [SPEC-30 §9.5](../specs/SPEC-30-guild-events.md#95-notices) (`events.new`, `.changed`, `.place`, `.soon`; `.warned` is M32.9's), worked out on this computer, none sent; the rows of the Action Center; a click that never loses what is being written; with the switch on `/accord events` opens *Schedule* and the old page Events, its menu entries, its rows, the calendar reading, `raidev` and the Raid-Helper paste are off, **without being removed from the source**; what the old page's other users do (Share data, links, help). The switch `schedule` stays **off**.
- Done when: [x] `test_events_notices` is green, and the tests of the old page, of the notices and of the Action Center are green and unchanged.
- Built (2026-12-21): `Data/GuildEventNotices.lua`; `GuildEvents.Replaces()` (= the switch is on and the guild is on the new engine); `ScheduleView:Notice(key)`; `Notify:Gathering()`. No line of `Engine/`, `GuildEvents.Work` as it was. How the open points were read: SPEC-30 §9.5, *As built*. Texts: 22 in nine languages. `docs/checklists/M32-guild-events.md`, part 4.
- **Not here, on purpose:** the switch on, the old page and the calendar code out of the source, `raidev` out of the source (its line in `Engine/Sets.lua` stays), a release, a tag, the wiki text for players, SPEC-14 and ADR 0022 brought into line. They wait for M31.4, `v1.0.0` and the owner: M32.7b.
- From the game: part 4 of [the checklist](../checklists/M32-guild-events.md).

#### M32.7b — The switch on, the old page out of the source, release
- Branch: `step/m32-7-release`. Size: medium. Suggested: Sonnet, high. After M31.4 and `v1.0.0`, with the owner.
- Scope: the switch on; the old page Events, the calendar code and `raidev` out of the source (its line in `Engine/Sets.lua` stays); wiki, checklist, changelog; SPEC-14 and ADR 0022 brought into line with ADR 0049.
- Done when: [ ] full tests and CI green; [ ] points 1 to 6, 9 and 10 of SPEC-30 §14 pass in the game; [ ] the owner releases it.
- From the game: **an evening with two accounts, then a week with the guild.**
- [x] **On `main`** (2026-12-22, PR #847), in the owner's final run to `v1.0.0`, after the change-over M31.4 and the removal of M25's sync (M31.5): merged with no tag and no release of its own; the three boxes above stay open, because the owner's checks in the game come after `v1.0.0` (owner, 2026-12-22). Sync count 11,990 of 12,000 ([SPEC-29 §7.2](../specs/SPEC-29-sync-engine.md#72-simpler-measured)). What it holds: the switch on, the old page Events, the calendar code and `raidev` out of the source (its line in `Engine/Sets.lua` stays), the gates of `GuildEvents.Replaces()` gone with it; SPEC-14 and ADR 0022 marked where ADR 0049 replaces them; the wiki page [Events](../wiki/Events.md) and [Raid-Helper](../wiki/Raid-Helper.md) for players; the evening with two accounts and the week with the guild in [the checklist](../checklists/M32-guild-events.md), parts 10 and 11. How it was read: SPEC-30 §12, *As built (M32.7b)*. No release, no tag, no version number: the boxes above wait for the game and the owner.

## Second release

### M32.8 — Attendance
- Branch: `step/m32-8-attendance`. Size: medium. Suggested: Opus, medium.
- Scope: the set `eventlog` on the officers' shelf, the page, *Read my raid*, confirm and correct, the table for each player, the export.
- Done when: [x] the attendance part of `test_events_log` is green; nothing of it reaches a member in any run.
- Built (2026-12-21), switch off: `Data/GuildEventLog.lua` (the set `eventlog`, number 51, on the officers' shelf; the raid read once; one record for a confirm), `UI/AttendanceModel.lua` (what is proposed, the changes, the field of the keyboard), `UI/Attendance.lua` (the page under Officers, Members); the button and the badge on the card, *To confirm* in the list, the row of the Action Center, two exports, two icons. How the open points were read: SPEC-30 §6.1 and §7.1, *As built*. The image *events-attendance* has the texts and the arrangement of the page.
- **Read otherwise than the text**, to know: the page opens an event from its start, not only from its end; who took the answer back after the closing gets no state and a mark, not *did not come*; what is not confirmed is lost with a `/reload`.
- One draw of the page with 60 answers and a raid of 40: about 11 ms on the computer of the tests while other tests ran, once for each click or change of the data, not while nothing changes. To look at in the game.
- For M32.9: `W:<officer>:<number>` is known by `EL.ValidRecord` with its fields and is written by nobody; `EL.Players()` and the page's `Players` skip it. The card beside the table has *Did not come* with the names: the button *Give a warning* of the image goes under it. `Officer.VISIBLE_TO.attendance` is the right to see; warnings may have their own line. In *To review* a warning has no words of its own yet (`RecordState.Lines`).
- From the game: `GetRaidRosterInfo` in a real raid, also inside the instance; that `OFFICER` reaches officers only (measure B-O): part 5 of [the checklist](../checklists/M32-guild-events.md).

### M32.9 — Warnings and the number
- Branch: `step/m32-9-warnings`. Size: medium. Suggested: Opus, high: it is data about people.
- Scope: the register, the marks, the number on the member card and in the Roster, taking back, the repair, what the warned player reads (Q295).
- Done when: [x] the warnings part of `test_events_log` is green; [ ] points 7 and 8 of SPEC-30 §14 pass in the game.
- Built (2026-12-21), switch off: `Data/GuildWarnings.lua` (give: the warning `W:` in `eventlog`, then the mark `K:` in `events`; take back with why, which deletes the mark; the number over the proved characters of a player; the repair; the whisper `WARN` to the warned player and its answer, once from each officer's computer, a silence doubling the wait up to an hour), `UI/Warnings.lua` (the page under Officers, Members, with the form inside it, the card beside, the section of the member card for everybody, the Roster column the player switches on), the notice `events.warned`, rows of *What I share*, the words of a warning in *To review*. No line of `Engine/`, no new shape of record. 74 texts in nine languages; the icon `warning` for the page, the button and the card. How the open points were read: SPEC-30 §7.2, *As built*. The image *events-warnings* drawn again with the texts and the arrangement of the page.
- **Read otherwise than the text**, to know: a mark put back by the repair counts 90 days from the repair; the player reads the warnings on the own member card; a player may hear one warning once from each officer's computer that is online.
- From the game: two accounts, one of them an officer: part 6 of [the checklist](../checklists/M32-guild-events.md).

### M32.10 — Templates and repeats
- Branch: `step/m32-10-repeats`. Size: medium. Suggested: Opus, medium.
- Scope: `T:` and `R:`, the evenings worked out, one evening changed or cancelled, the reminder at the end; the page.
- Done when: [x] `test_events_repeat` is green, also over a change of summer time.
- Built (2026-12-22), switch off: in `Data/GuildEvents.lua` the evenings worked out from the record `R:` (`GE.Days`, `GE.Evening`, `GE.Worked`; in `:Events()` and `:Event()` like any event), saving, ending and going on of a repeat, the templates `T:`, `:Ending()`; `UI/Repeats.lua` (the page *Templates and repeats* in Events, for who may make official events, with the icons of each row), the form of an event in the modes *template* and *repeat* on that page, *From a template* in a new event, *Save as template* on the card, the row of the Action Center two weeks before the last day. No line of `Engine/`, no new shape of record. 72 texts in nine languages; the icons `event_repeat` and `bookmark`. How the open points were read: SPEC-30 §3.4, *As built*.
- **Read otherwise than the text**, to know: *going on* is a new repeat from the next evening (a record of M32.2 lasts at most 26 weeks from its first day), and the Action Center stops asking once a repeat of the same title begins within three weeks of the last day; once the first evening has shown, the first day and how often stay; an evening of a repeat is cancelled, never deleted; *End the repeat* leaves today's evening.
- From the game: two weeks of a real repeat: part 7 of [the checklist](../checklists/M32-guild-events.md).

### M32.11 — The paste of Raid-Helper
- Branch: `step/m32-11-raid-helper`. Size: small. Suggested: Sonnet, high. If the guild has left Discord by then, ask the owner whether the import goes instead (Q294).
- Scope: the paste makes an event; matched sign-ups *From Discord*; the writes into the calendar go.
- Done when: [x] the tests of the reader and of the matching are green on the new events (`Tests/test_events_raidhelper.lua`).
- Built (2026-12-22), switch off: `Data/EventsRaidHelper.lua` (the paste read with the old reader and matching, the text of what was said on Discord, who has not answered here), the button of the page *Schedule* and the box of the paste (`UI/RaidHelperBox.lua`, which makes an official event when the guild events are on, and matches a name by hand), `FM.FromRaidHelper` (the form is filled with the title and the time), *From Discord* on the card and in the line-up. No line of `Engine/`, no new shape of record (`h` of `L:` since M32.2); no write into the game calendar, nothing in `raidev`. 11 texts in nine languages; no new icon. How the open points were read: SPEC-30 §10.2, *As built*.
- From the game: one real export, which nobody has tried yet (SPEC-10 R16): part 8 of [the checklist](../checklists/M32-guild-events.md).

### M32.12a — Month, invitations
- Branch: `step/m32-12a-month-invite`. Size: medium. Suggested: Sonnet, high.
- Scope: the month view; *Invite the line-up* and *Set the raid groups*, only if the game allows them to an addon.
- Done when: [x] `Tests/test_events_month.lua` and `Tests/test_events_invite.lua` are green, with the tests that walk over the pages, the locales and the icons.
- Built (2026-12-22), switch off: `UI/ScheduleMonth.lua` (*List* | *Month* in the filters' row of *Schedule*; weeks from Monday, a line for each event, *+n more* as a menu, counts in a narrow page, the arrows and *Today*), `Data/EventsInvite.lua` and two icons at the foot of the line-up page (`UI/ScheduleLineup.lua`), `Compat.Group.ConvertToRaid`, `SetSubgroup`, `SwapSubgroup`, `RaidRoster`, `CanArrange`, `Has`. The dump has all the calls and does not say which are protected: each goes through `Compat.Protected` and a refusal is said in words, so no button was left out; the client that lacks a function shows no button. No line of `Engine/`, no new record. 31 texts in nine languages; the icons `chevron_left`, `view_kanban`. How the open points were read: SPEC-30 §5 and §9.2, *As built*; Q351.
- From the game: the month, the invitation and the raid groups with a real raid: part 9 of [the checklist](../checklists/M32-guild-events.md).

### M32.12b — Checklist, wiki, release
- Branch: `step/m32-12b-release`. Size: medium. Suggested: Sonnet, high. Together with M32.7b, after the change-over M31.4 and `v1.0.0`.
- Scope: the checklist tried in the game, the wiki, the release (the switch on, the old page out, `v1.1.0`), close #710.
- Done when: [ ] full tests and CI green; [ ] every point of SPEC-30 §14 passes in the game; [ ] the owner releases it and closes #710.
- From the game: SPEC-30 §14 with two accounts and then the guild.
- [x] **On `main`** (2026-12-22), in the owner's final run to `v1.0.0`, after M32.7b: documentation only, with no release, no tag, no version number, no `v1.1.0` news and #710 left open. What it holds: [the checklist](../checklists/M32-guild-events.md) now has a table that says where each of the ten points of [SPEC-30 §14](../specs/SPEC-30-guild-events.md#14-acceptance) is tried (two accounts first, then the guild), and the two rows of the evening with two accounts that were missing (§14.7, the attendance; §14.8, the warning), the month, the invitations and the raid groups, and the wiki read again; the wiki pages that still said *no attendance* or *the first page is Group finder* agree with [Events](../wiki/Events.md) and [Raid-Helper](../wiki/Raid-Helper.md). The three boxes above stay open: the owner's checks in the game, the full tests and CI, and closing #710 come after `v1.0.0` (owner, 2026-12-22). No line of `Engine/`.
