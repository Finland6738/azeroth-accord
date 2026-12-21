# M32 — Guild events: sign-ups, line-up, attendance, warnings

> **Approved by the owner on 2026-12-20** (issue [#710](https://github.com/Finland6738/azeroth-accord/issues/710)), with the recommended answers to Q293–Q299 in [SPEC-10](../specs/SPEC-10-risks-open-questions.md). **M32.1 is done** (2026-12-20); the code of the events waits for the change-over. **On 2026-12-21 the owner said to start now with the switch off. M32.2 measured the login first and stopped by the rule below: nothing is built, [Q338](../specs/SPEC-10-risks-open-questions.md) is with the owner.**

**Goal:** guild events inside the game, in the way Raid-Helper works on Discord: members sign up with a character, an organiser makes the line-up, officers record who came and may give a warning.

Specification: [SPEC-30](../specs/SPEC-30-guild-events.md), with six images. Decision: [ADR 0049](../adr/0049-guild-events-in-accord-attendance-and-warnings-by-officers.md).

**Exit criterion:** the owner's guild plans its raids for four weeks only with Accord: events, sign-ups, line-up and attendance, with no lost sign-up and no slow frame.

## When

- **The code starts only after the change-over of the guild to the new engine ([M31.4](M31-engine-changeover.md))**, because it adds shared data and is designed on that engine only.
- **Except M32.1, done before it**: the owner decided on 2026-12-20 not to wait for the end of the seven days of M31.3, so it is in `v0.31.0` itself. Without it, whoever updates later would stop receiving other data of who updated first ([SPEC-30 §6.5](../specs/SPEC-30-guild-events.md#65-a-client-that-does-not-know-a-set)).
- **Both releases come after `v1.0.0`** (owner, Q299): `v1.1.0` and `v1.2.0`. The steps may be written before it, with the switch off, while the new engine is watched for 30 days.

## The two releases

| | What it has | Steps |
|---|---|---|
| **First useful release, as small as it can be** | the list, the card, sign-ups with roles, places and reserve, official events and member runs, the line-up, the ranks, the notices. The old page Events and the calendar go | M32.1 to M32.7 |
| **Second release** | attendance, warnings with the number for everybody, templates and repeats, the Raid-Helper paste, the month, inviting from the line-up | M32.8 to M32.12 |

Why the line-up is already in the first: officers have one today, and would lose it. Why attendance is not: it is worth something only when there are events with sign-ups to compare it with.

## Budget

ESTIMATE, from [SPEC-30 §6](../specs/SPEC-30-guild-events.md#6-the-data). Each step reports its own numbers here.

| | Planned | Limit |
|---|---:|---|
| Lines that count for the sync | 10 used by M32.1; 17 to come | 58 left of 12,000: 11,942 with M31.4 and M33.1 (2026-12-21) |
| Lines of `Data/` and `UI/` | 4,400 new, 2,300 removed | none |
| Texts, in nine languages | 220 | – |
| Traffic, the worst ten minutes | 31 B/min for each client | 500 on average |
| One login after a week away | 30 to 35 KB. **Measured (M32.2, 2026-12-21, offline): 43 to 47 KB** with one record for each sign-up, **34 to 36** with one for each player | **10 KB: over it in both shapes** |
| Memory | 1.6 to 3.5 MB | the engine is over its goal already |

**Rule of stop:** if M32.3 measures a login over 10 KB or more than 4 MB of memory, the work stops before any page is written, the sign-ups go into one record for each player (SPEC-30 §6.4), and it is measured again. A limit is never raised by a session.

**Applied on 2026-12-21, in M32.2.** The login was measured before the code, because the way out would have undone part of this step. Both shapes are over, and so is every other one that was tried; a guild without any event is at the limit too, when 30 members change one small record each. The numbers and what they contain are in [SPEC-30 §6.4](../specs/SPEC-30-guild-events.md#64-traffic-memory-time). **No step goes on before the owner answers Q338.**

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
- Done when: [ ] `test_events_data` is green, with every refusal of SPEC-30 §6.1 tried by a client that cheats.
- **Stopped on 2026-12-21 before any code**, after the measure of the two shapes of the sign-ups (see *Rule of stop*). It starts again with the owner's answer to Q338, which decides the shape.
- From the game: nothing.

### M32.3 — Places, order, reserve, and the measure
- Branch: `step/m32-3-places`. Size: medium. Suggested: Opus, high.
- Scope: the rules of SPEC-30 §3.2, §3.3 and §4.2; then the traffic, the login and the memory on five seeds in the short form.
- Done when: [ ] `test_events_places`, `test_events_sync` and `test_events_traffic` are green; the numbers are in the table above. **If one is over, the work stops here.**
- From the game: nothing.

### M32.4 — Schedule and the card
- Branch: `step/m32-4-schedule`. Size: large. Suggested: Opus, medium.
- Scope: the list with sort, filters and search, *Your next event*, the card, the own answer, all the texts in nine languages; the images made again from the real texts.
- Done when: [ ] `test_events_view` is green; the page stands in the narrow panel of the guild window too.
- From the game: how it looks, with one event made by hand.

### M32.5 — Creating, changing, cancelling
- Branch: `step/m32-5-form`. Size: medium. Suggested: Sonnet, high.
- Scope: the form for official events and member runs, duplicate, move, cancel with a reason, the dialog of the ranks, *Make the group* to the group finder.
- Done when: [ ] `test_events_form` is green, keyboard included.
- From the game: how it looks.

### M32.6 — Line-up
- Branch: `step/m32-6-lineup`. Size: medium. Suggested: Opus, medium.
- Scope: `Data/Composition.lua` on the new events: eight groups, reserve, one save, *Fill by role*, MS2, no answer and absences, members added by hand; FDCP as the source.
- Done when: [ ] `test_events_lineup` is green, and the rules of `test_composition` that stay are too.
- From the game: dragging names.

### M32.7 — Notices, the old page goes, release
- Branch: `step/m32-7-release`. Size: medium. Suggested: Sonnet, high.
- Scope: the notices and the rows of the Action Center; the page in its place (Q298); the switch on; the old page Events, the calendar code and `raidev` out of the source (its line in `Engine/Sets.lua` stays); wiki, checklist, changelog; SPEC-14 and ADR 0022 brought into line with ADR 0049.
- Done when: [ ] full tests and CI green; [ ] points 1 to 6, 9 and 10 of SPEC-30 §14 pass in the game; [ ] the owner releases it.
- From the game: **an evening with two accounts, then a week with the guild.**

## Second release

### M32.8 — Attendance
- Branch: `step/m32-8-attendance`. Size: medium. Suggested: Opus, medium.
- Scope: the set `eventlog` on the officers' shelf, the page, *Read my raid*, confirm and correct, the table for each player, the export.
- Done when: [ ] the attendance part of `test_events_log` is green; nothing of it reaches a member in any run.
- From the game: `GetRaidRosterInfo` in a real raid; that `OFFICER` reaches officers only (measure B-O).

### M32.9 — Warnings and the number
- Branch: `step/m32-9-warnings`. Size: medium. Suggested: Opus, high: it is data about people.
- Scope: the register, the marks, the number on the member card and in the Roster, taking back, the repair, what the warned player reads (Q295).
- Done when: [ ] the warnings part of `test_events_log` is green; [ ] points 7 and 8 of SPEC-30 §14 pass in the game.
- From the game: two accounts, one of them an officer.

### M32.10 — Templates and repeats
- Branch: `step/m32-10-repeats`. Size: medium. Suggested: Opus, medium.
- Scope: `T:` and `R:`, the evenings worked out, one evening changed or cancelled, the reminder at the end; the page.
- Done when: [ ] `test_events_repeat` is green, also over a change of summer time.
- From the game: two weeks of a real repeat.

### M32.11 — The paste of Raid-Helper
- Branch: `step/m32-11-raid-helper`. Size: small. Suggested: Sonnet, high. If the guild has left Discord by then, ask the owner whether the import goes instead (Q294).
- Scope: the paste makes an event; matched sign-ups *From Discord*; the writes into the calendar go.
- Done when: [ ] the tests of the reader and of the matching are green on the new events.
- From the game: one real export, which nobody has tried yet (SPEC-10 R16).

### M32.12 — Month, invitations, release
- Branch: `step/m32-12-release`. Size: medium. Suggested: Sonnet, high.
- Scope: the month view; *Invite the line-up* and *Set the raid groups*, only if the game allows them to an addon; checklist, wiki, release.
- Done when: [ ] full tests and CI green; [ ] every point of SPEC-30 §14 passes in the game; [ ] the owner releases it and closes #710.
- From the game: the invitation and the raid groups, with a real raid.
