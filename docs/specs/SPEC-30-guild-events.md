# SPEC-30: Guild events (sign-ups, line-up, attendance, warnings)

**Status: approved by the owner on 2026-12-20, with the recommended answer to each of the seven questions** (issue [#710](https://github.com/Finland6738/azeroth-accord/issues/710), milestone [M32](../roadmap/M32-guild-events.md)). Their code was to start after the change-over of the guild to the new sync engine (M31.4). What the engine needed for them, a client that does not know a set (§6.5), was built before it (M32.1). **On 2026-12-21 the owner said to start before M31.4, with the switch `schedule` off, and gave the login of §6.4 a limit of its own (Q338). The records, the rights and the ends are built (M32.2, `Data/GuildEvents.lua`), so are the places, the order and the reserve (M32.3), the page *Schedule* with the card of an event and the own answer (M32.4), the form (M32.5), the line-up (M32.6) and the notices with the rows of the Action Center and what gives way (M32.7a), and of the second release the attendance (M32.8) and the warnings with their number (M32.9); nothing of it shows while the switch is off.** Until the new pages are released, [SPEC-14](SPEC-14-calendar-raids-season.md) describes what the addon does. The decision is [ADR 0049](../adr/0049-guild-events-in-accord-attendance-and-warnings-by-officers.md); the answers are in [SPEC-10](SPEC-10-risks-open-questions.md), Q293 to Q299, and in §15.

Guild events inside the game, in the way the Discord bot Raid-Helper works: officers and members create events, members sign up with a character, an organiser makes the line-up, officers record who came and may give a warning. Everything stays in the game: no bot, no Discord, no web service ([ADR 0001](../adr/0001-client-only-addon-guild-only-data.md)).

It is designed on the **new sync engine** ([SPEC-29](SPEC-29-sync-engine.md), [ADR 0048](../adr/0048-new-sync-engine-immutable-versions-lists-signed-by-each-writer.md)). The code of the events starts only after the guild has moved to it (M31.4).

| Image (a drawing, not a screenshot) | What it shows |
|---|---|
| [events-list](mockups/previews/events-list.webp) | the page *Schedule*, with the texts of the addon (M32.4) |
| [events-card](mockups/previews/events-card.webp) | the card of an event, with the sign-ups by role and the own answer, with the texts of the addon (M32.4) |
| [events-create](mockups/previews/events-create.webp) | the form, with the texts and the arrangement of the addon (M32.5) |
| [events-lineup](mockups/previews/events-lineup.webp) | the line-up for who makes it, with the texts and the arrangement of the addon (M32.6) |
| [events-attendance](mockups/previews/events-attendance.webp) | the attendance, for officers, with the texts and the arrangement of the addon (M32.8) |
| [events-warnings](mockups/previews/events-warnings.webp) | the warnings, and the number that everybody sees, with the texts and the arrangement of the addon (M32.9) |

## 1. Words and principles

| Word | Meaning |
|---|---|
| **Official event** | created by an officer, or by a rank that the officers chose, in the name of the guild |
| **Member run** | created by a member, in their own name |
| **Organiser** | who created the event |
| **Sign-up** | what a player said about one event, with one character |
| **Place** | a seat in the event: given by the order of the sign-ups, or by the line-up once there is one |
| **Reserve** | who signed up and has no place yet |
| **Line-up** | the groups and the reserve, as the organiser saved them |
| **Attendance** | what officers wrote about who came |
| **Warning** | a decision of an officer about one player |

### 1.1 Already decided by the owner (2026-12-14)

These are requirements. They are not asked again.

| # | Requirement |
|---|---|
| **EVT-01** | Officers record the attendance when they confirm the roster, and it stays editable |
| **EVT-02** | The game calendar is no longer used to sign up. Events live in Accord: planned ones in the schedule of this document, "now" ones in the group finder ([SPEC-22](SPEC-22-group-finder.md)) |
| **EVT-03** | Only officers give warnings |
| **EVT-04** | Everybody sees only the number of warnings, one number for each player |
| **EVT-05** | Characters sign up, not accounts |

### 1.2 Principles

| # | Principle | What it means |
|---|---|---|
| **EVT-06** | **Nobody speaks for somebody else** | A sign-up is written only by its player. An organiser decides places, never answers |
| **EVT-07** | **Nothing is recorded by itself** | Accord never notes on its own who was in a raid. It looks at the officer's raid group when the officer presses the button, and keeps only what the officer confirms |
| **EVT-08** | **Nothing is decided by itself about a person** | No automatic warning, no automatic ban from sign-ups. A page may propose; an officer's click decides |
| **EVT-09** | **Official and member events differ in their identity, not in their colour** | The kind is part of the name of the record, so the engine itself refuses an official event from somebody without the right (§6.1) |
| **EVT-10** | **The same data give the same view on every computer** | Places, states and the order of the reserve are worked out from the records by fixed rules. They are never sent |
| **EVT-11** | **One event does one thing** | Planned events here, quick calls in the rallies, groups for now in the group finder. No second way to do the same (§9.8) |
| **EVT-12** | **No loot** | No points, no priority, no penalty in gold or loot ([SPEC-10 Q6](SPEC-10-risks-open-questions.md)) |

## 2. What exists today

Read on `origin/main` at `1e36b45d`. The issue says that its notes were quick and must be verified: this is the result.

### 2.1 The issue's notes against the code

| The issue says | Found |
|---|---|
| `raidev` already holds events and sign-ups | **Half true.** Events and answers are in the **game's calendar** (`Data/Calendar.lua`). `raidev` holds what the calendar cannot: the role (`R:`), the line-up (`C:`), an import of Raid-Helper (`H:`), and events of the addon with their answers (`F:`, `A:`) **only on a client without a calendar** |
| Records up to 12,288 bytes | Only the import. A role, an event and an answer have 512 bytes, a line-up 6,144 (estimated) |
| Permissions are only "officer or not" | True for raids (`Raid.CanWrite`). A choice of ranks exists for the handbook and the news (`Handbook.IsWriter`, the record `handbook` of `guildcfg`) and can be copied |
| Sign a home-made signature: no | The engine signs already, for everybody (SPEC-29 §10). Nothing to add |
| Which client build | Interface 16001, version 1.60.1, build 70170 (the project's API dump of 2026-10-01) |
| `C_Calendar.AddEvent` is protected | The dump does not say it. Never tried in the game. It does not matter any more with EVT-02 |
| FDCP charges a credit to who did not sign up in the calendar | **Only half of it is true**, and it changes the question: see §2.2 |

### 2.2 What FDCP really does (its version 1.0.4, read, not run)

Finland Dragon Credit Points is the loot addon of the same author. Accord never changes it.

- Its rule (`Domain/Absence.lua`) proposes **+1 credit for a member of the season's pool who did not play** on an official night. Nobody who played gets it, signed up or not.
- **The credit is the same** whether the member had signed up (`NO_SHOW`), had not (`NOT_SIGNED_UP`), or the calendar has no event for the day (`ABSENT`). Only the label changes.
- Who was benched by the officers pays nothing.
- An officer confirms all of them with one click; a guild may choose to have them written without a click. A single one is cancelled afterwards, like any correction.

So **moving the sign-ups out of the calendar costs nobody a credit.** ADR 0022 says the opposite, from a first reading. What FDCP does lose without a calendar event:

1. the label: every absent player becomes *absent, sign-ups unknown*;
2. its proposal of who sits on the bench no longer knows who said *no* or *maybe*: the officer leaves them out by hand.

### 2.3 The parts of today

| Part | Lines | What happens to it |
|---|---:|---|
| `Data/Calendar.lua` | 760 | **Removed** but for the realm's time (`Stamp`, `RealmNow`), which moves |
| `UI/Events.lua` (Raid → Events) | 1,045 | **Replaced** by the new pages |
| `Data/Composition.lua` | 768 | **Reused**: the target for each role, the counts of the season, the MS2 offers, *Fill line-up*, the places. The write into the calendar goes |
| `Data/RaidHelperText.lua`, the reader of the export | 438 | **Kept** (Q294) |
| `Data/RaidHelper.lua` | 1,033 | Matching of names kept, the writes into the calendar (about a third) **removed** |
| `Data/Season.lua`, `UI/Season.lua` | 1,220 | **Unchanged.** MS1 and MS2 choose the role at a sign-up, as today |
| `Data/Rallies.lua`, `UI/Rallies.lua` | 1,208 | **Unchanged** |
| `Data/Groups.lua` and its pages (SPEC-22) | 5,973 | **Unchanged**, but for one button (§9.8) |
| `Data/Absence.lua` (declared absences) | – | **Reused**: officers see who is away that day |
| `Data/GroupActivities.lua` (dungeons and raids with their size and levels) | 158 | **Reused** in the form |
| The data set `raidev` | – | **Retired** with the old page. Its number on the wire (18) is never used again, and its line in `Engine/Sets.lua` stays ([SPEC-29 §9.8](SPEC-29-sync-engine.md#98-a-set-of-a-later-version-m321)) |

## 3. Events

### 3.1 Kinds and content

| | Official event | Member run |
|---|---|---|
| Who creates it | officers, the Guild Master, the ranks they chose (§8) | every member; officers may set a rank from which (Q297) |
| Who edits and cancels it | the same people, all of them | its creator. An officer may correct or cancel it |
| Line-up | the same people | its creator |
| Attendance, warnings | officers | never |
| Mark in the list | shield and the word *Official* | group and the words *Member run* |
| Repeat and template | yes | no |
| How many | at most 60 not yet over | 3 for each player, not yet over |

| Field | Rule |
|---|---|
| Title | 1 to 48 characters |
| Activity | raid, dungeon, PvP, quests, other: the categories of the group finder |
| Where | an instance from the game's table (its name in the reader's language), or a text of 1 to 40 characters |
| Day and start | realm time. From 30 minutes to 60 days ahead |
| Duration | 30 minutes to 8 hours |
| Sign-ups close | at the start, or 1 to 72 hours before |
| Places | 2 to 40, or no limit |
| Places for each role | tank, healer, melee, ranged; optional; their sum at most the places. An official raid begins with the guild's target composition |
| From level, from rank | optional. Both are checked in the game's roster |
| When it is full | reserve list (default), or closed |
| Description | up to 700 characters, plain text |
| Handbook pages | up to three pages of the guild handbook: the raid rules and the loot rules are written once, there |

- **EVT-13** The description is one text, not the six texts of the issue. Rules that do not change from night to night are in the handbook, and the card opens them with a click. It spares traffic and nobody has to copy them.
- **EVT-14** Texts carry no game codes (`|`) and no control characters, as everywhere in Accord.

### 3.2 States

Only *closed by hand* and *cancelled* are saved. The others are worked out by each client from the time and the sign-ups.

```mermaid
stateDiagram-v2
  [*] --> Open: published
  Open --> Full: no place left
  Full --> Open: somebody withdraws
  Open --> Closed: the time to sign up is over, or by hand
  Full --> Closed
  Closed --> Open: opened again before the start
  Open --> Started: the start
  Closed --> Started
  Started --> Over: the end
  Over --> [*]: 10 days after its first day
  Open --> Cancelled: by hand
  Full --> Cancelled
  Closed --> Cancelled
  Cancelled --> [*]: 10 days after its first day
```

| State | A member can |
|---|---|
| **Open** | say anything |
| **Full** | sign up for the reserve, or not at all if the organiser chose *closed* |
| **Closed** | still say *late* or *not coming*, and withdraw. A new *coming* goes to the end of the reserve, marked *after the closing* |
| **Started** | as *closed* |
| **Over** | read |
| **Cancelled** | read, with the reason if the organiser wrote one |

- **EVT-15** Nobody is ever stopped from saying that they will not come.
- **When it closes, as built (M32.3).** At the start, or so many hours before it, on the realm's clock. A closing *by hand* writes its moment in the event, so every client knows who signed up before it, also after the text was changed. Opened again, the sign-ups count by their time and the mark goes. A **move that puts the automatic closing in the past** closes the sign-ups at the moment of the move: who had signed up keeps the place.
- *Closed when full* is asked by the client that signs up: a new *coming*, *late* or *reserve*, or another role, is refused when there is no place. It is never asked of a record that comes: two who take the last place at the same time are both there, and one waits for the next free place.
- **EVT-16** Officers also see *attendance to confirm* on an official event that is over. Members do not: the attendance is not theirs to read (§7.1).

### 3.3 Changing, moving, cancelling, deleting

- **EVT-17** An event can be moved to an earlier time, or to **at most 3 days later than its first day**. For another week the organiser duplicates it: the answers were given for another evening. Why 3 days: §6.3.
- **EVT-18** A sign-up remembers the start it was given for. After a move the player sees *The time changed: is it still good?*, and the organiser sees who has not confirmed it. The sign-up counts until the player changes it.
- **EVT-19** An event with sign-ups is **cancelled**, not deleted: who signed up must read it. Without sign-ups it can be deleted.
- **EVT-20** A deleted or cancelled event does not come back from an old computer. This is the engine's rule (SPEC-29 §8.6), not a new one.

### 3.4 Repeats and templates

- **A template** is a form that was saved: everything but the day. At most 20 in the guild, shared among who may create official events.
- **A repeat** is one record: the content of the form, a weekday, every week or every two, how many days ahead it shows (7 to 21), and a last day, at most 26 weeks away.
- **EVT-21** The evenings of a repeat are **not written by anybody**. Each client works them out from the one record, and they have the same name on every computer. So there are no doubles when two officers are online, and the next raid shows also if no officer has logged in for a week.
- **EVT-22** Changing or cancelling one evening writes a record for that evening only. Changing the repeat changes every evening that has none of its own.
- Two weeks before the last day the Action Center asks an officer whether to go on.

**As built (M32.10, `Data/GuildEvents.lua` *Repeats and templates*, `UI/Repeats.lua`; the switch is still off).** No new shape of record: `R:` and `T:` are the ones of M32.2, and no line of `Engine/`. What the lines above leave open:

- **The evenings** are the days `b`, `b + 7e`, ... up to `u`, each named `o<day>:<creator>:r<n>` and starting at the minute `h` of the realm's day (§3.1, the realm's clock read as UTC). Only day numbers and minutes go into a name or a start, never the computer's clock: on every client the same evenings, also over a change of summer time (the realm's 20:30 stays 20:30; in server time the evening moves an hour). An evening shows from `a` days before its day (7, 10, 14 or 21 in the form) until its records end, ten days after it. In `GuildEvents:Events()` and `:Event()` it is an event like any other: sign-ups, line-up, notices, attendance and the Action Center need nothing else.
- **One evening changed or cancelled** (EVT-22) writes the form of that evening as an `E:` with the same name; from then on that record is shown, and the repeat changed later leaves it as it is. A deleted record of an evening would let the repeat bring it back, so **an evening is cancelled, never deleted**: the card has no *Delete* for it and the data module refuses it.
- **Once the first evening has shown** (`b` is within `a` days), the first day and *how often* stay: they make the names, and a sign-up for an evening must not lose it. The start, the last day and everything of the form can change; a new start of the repeat moves every evening that has none of its own, and who signed up is asked (EVT-18).
- **A last day brought nearer**, and *End the repeat*, cancel the evenings after it that had answers (so who signed up reads it, EVT-19) and let the others go. *End* sets the last day to today, so today's evening stays; a repeat whose first evening has not come yet is deleted.
- **Going on.** A record of M32.2 lasts at most 26 weeks from its first day, so the question two weeks before the last day is answered with *Go on*: a new repeat with the same content, from the first evening after the last day, as long as the old one. Its evenings have other names; none falls on a day of the old one. The Action Center row (for who may make official events, urgency 2 in the last three days) goes once a repeat of the same title begins within three weeks of the last day, or when the last day is past.
- **A template** has the form and the start if it was given (`h`); at most 20 in the guild, asked only by who writes (two clients would disagree on which one is the 21st). A new official event can start *From a template* (everything but the day), and the card of an official event has *Save as template*. A template and its events are independent: changing or deleting it changes no event.
- **The page *Templates and repeats*** is the last page of Events (SPEC-04 §10.1), for who may make official events (the same right as the records): one table with the type, the name, *when* (*Every Thursday, 20:30*, or the start of a template), the last day and three icons on each row with their tooltip (EVT-53). The form of an event, in the modes *template* (no day; the start may stay empty) and *repeat* (first day, how often, how many days ahead, last day), takes the place of the table on this page.

## 4. Sign-ups

### 4.1 What a player can say

| Answer | Meaning | Counts for a place |
|---|---|---|
| **Coming** | | yes |
| **Late** | coming, with the time in the note | yes |
| **Tentative** | does not know yet | no |
| **Reserve** | comes only if needed | after all the others |
| **Not coming** | | no |
| **Withdrawn** | had said *coming*, *late*, *tentative* or *reserve*, and took it back | no |

*Withdrawn* is not a button: Accord writes it when somebody who had signed up chooses *Not coming*. With the time of that change officers can tell who said it in good time.

Not taken from the issue: **Invited**. It is not something the player says. Officers have the list *No answer*, as today (SPEC-14 §5.6), and a button *Remind*.

### 4.2 Rules

| # | Rule |
|---|---|
| **EVT-23** | A sign-up has: the character, the answer, the specialisation, the role, a note of up to 60 characters. It can be changed at any time, in one click, without deleting it |
| **EVT-24** | **One character for each player in an event.** Who signs up with another one is asked whether to change. If two computers of one player did it at the same time, the later sign-up counts on every client |
| **EVT-25** | Any character of one's own that is in the guild can be chosen, also one that is not logged in |
| **EVT-26** | Specialisation and role are proposed as today: MS1 of the season, MS2 if the role of MS1 is full, otherwise the class |
| **EVT-27** | **Places:** who says *coming* or *late* gets one, in the order of the sign-ups, while there are places in all and for the role. Who finds none is on the reserve |
| **EVT-28** | **The order** is the time of the sign-up. Changing the note, or *coming* into *late*, keeps it. Another role, or an answer that gave the place up, starts again |
| **EVT-29** | When a place is free the first of the reserve has it, on every client at the same moment, without a message. That player's client tells them |
| **EVT-30** | **Once a line-up is saved, the line-up gives the places**, and nobody moves up by themselves: the organiser sees the free seat and who is next |
| **EVT-31** | A sign-up that does not meet the level or the rank does not count, and the card says why |

**As built (M32.3, `GuildEvents.Work`).** One function works out the places from the event, its sign-ups, the line-up and the roster, the same on every client. What the rules above leave open:

- **Who gets a place by themselves**: only who said *coming* or *late* in time. The reserve has three parts, in this order: who found no place; who said *reserve*, because they come only if needed; who signed up after the closing. The second and the third get a place only from the organiser's line-up, also when places are free. **Confirmed by the owner on 2026-12-21: the organiser decides.**
- A place of a role goes to the first who has that role: a tank who waits does not stop the healer behind.
- **One character for each player**: the later answer counts, whatever it says, so *not coming* with one takes away *coming* with the other. *Later* is when the record was written, not the time of the place.
- The sign-up of a character that is no longer in the guild does not count.
- **With a line-up** the reserve is first the organiser's, in their order, then the rest as above. A character that the line-up names and that took the answer back or left the guild stays, marked *no longer signed up*. An empty line-up is none: saving it gives the places back to the order of the sign-ups.
- Until the roster has come after a login there is no answer, so nobody is shown without a place for some seconds.

**What nobody can guarantee:** the order rests on the time that each computer wrote. A player with a modified addon can claim to have been earlier. The organiser decides with the line-up, so nothing is won for sure. Two players who take the last place in the same second both see *coming* for some seconds; then every client shows the same one on the reserve.

### 4.3 Members without Accord

Today they can answer in the game calendar; with EVT-02 they cannot. In the owner's guild they were 14 of 77 on 2026-12-13. So:

- **EVT-32** The organiser can **add any member of the guild by hand** to the line-up, with a mark *added by hand*. It is the organiser's record, not an answer of the player.
- Attendance and warnings work for them like for the others.

## 5. Line-up

| # | Rule |
|---|---|
| **EVT-33** | Up to 8 groups of 5, the reserve, and for member runs *not taken*. Each place has a character and a role |
| **EVT-34** | The page works on this computer until **Save line-up**: one save is one message to the guild, however many players were moved. What is not saved stays after a `/reload`, with a mark |
| **EVT-35** | *Fill by role* proposes the places as today (SPEC-14 §7.4) and moves nobody who is placed |
| **EVT-36** | Beside the groups: the roles that are short against the event's numbers, and who could fill one with the MS2 of the season |
| **EVT-37** | Officers also see who of the season has not answered, and who declared an absence for that day |
| **EVT-38** | Everybody sees the saved line-up, and at the top of the card their own place. Who changes the answer afterwards stays in it, marked *no longer signed up*, until the organiser moves them |
| **EVT-39** | With FDCP as the guild's source for the raid, the line-up of an official **raid** is FDCP's, as today (RAID-01). Accord shows its night where FDCP gives it, and writes none. Other events have Accord's line-up (Q293) |

**As built (M32.6, `UI/ScheduleLineupModel.lua`, `UI/ScheduleLineup.lua`).** What the lines above leave open:

- **Where.** The button *Line-up* at the right of the card's head (before the icons in a narrow page) opens the page of the line-up in place of the card. It is there for who may make the line-up, and for everybody once one is saved. A member reads the groups, the reserve and who is not taken; nothing can be moved.
- **The page of who makes it**: at the left who is not placed, in the order of the sign-ups, each with the icon of the answer; then *No answer* and *Away that day*. In the middle the groups, the reserve and, for a run, *Not taken*. At the right the roles against the event's numbers and who could fill a short one with MS2. As many groups as the places need, eight without a limit; one that has somebody is always there. In the narrow panel, or under 700 points, the three take turns: *Players*, *Groups*, *Roles*.
- **Four ways to place somebody**: click the name and then the place; the right button for a menu (groups with their count, reserve, not taken, out, the roles of the class); drag; or the field *Name and group*: the beginning of a name and a number, then Enter (1 to 8, 0 the reserve, 9 not taken, - out; without a number the first group with a seat; Tab for the next name, Shift+Enter saves). What Enter would do is written beside the field.
- **On a place where somebody is** the two change places. Who comes without a place takes a free seat of the group if there is one, else the seat of who was there, who is not placed any more. In the reserve it means *before them*: its order is the organiser's.
- **What is not saved** is the text that the record would have, kept in the guild's table on this computer, for the whole account. The foot and the card say how many players moved. It goes when it is saved, when it is the saved one again, and with its event. *Undo* takes one step back (30 of them, for the session); *Empty the line-up* and *Back to the saved line-up* are steps like the others, so nothing asks first.
- **Two people.** A newer line-up that somebody saved while this one was made is said in the foot as soon as it comes, and the first *Save line-up* says it and saves nothing. The second one saves. *Back to the saved line-up* takes the other one, and *Undo* gives one's own back. Two saves at the very same time are two versions in *To review* (EVT-42).
- ***Fill by role*** is the rule of SPEC-14 §7.4 (`Composition.PlanFill`, the same function for both) with the event's own numbers. Two things differ. **Inside a role the first who signed up is taken first, not the first by name**, because the order of the sign-ups is what gives the places here (EVT-27). And it chooses the group: tanks and healers are spread over the groups that are needed. It takes who said *coming* or *late* in time; *reserve*, *tentative*, after the closing and under the level or the rank are left to the organiser, who may place them.
- **EVT-32.** The field finds every member of the guild; who has no answer, or said no, gets the mark *added by hand*. The role is the MS1 of the season, else the first one of the class. One character for each player: a second one is refused with the name of the first.
- **EVT-37.** *No answer* is for official events only: nobody was expected at a member's run. Both lists are for officers; a chosen rank makes the line-up without them. They are worked out over the frames when the page opens and when the data change.
- **EVT-39.** The data module knows it (`GuildEvents.ByFDCP`): of an official raid with FDCP as the source it shows no line-up of Accord and refuses to save one. One saved before stays and shows again with Accord as the source, as today. The page shows FDCP's night, raid and bench, when FDCP gives it on that computer (officers) and it is of the day of the event.
- **Size**: 80 names, all added by hand, are 1,484 bytes of the 2,048 allowed. More are refused in words, and the draft stays.

**In the game** (last steps, each to be tried first): *Invite the line-up*, one click for who is online (`C_PartyInfo.InviteUnit`, `C_PartyInfo.ConvertToRaid`), and *Set the raid groups* (`SetRaidSubgroup`, `SwapRaidSubgroup`), outside combat, only for the raid's leader or an assistant. All of them are in the dump. Whether the game lets an addon call them is not known.

**As built (M32.12a, `Data/EventsInvite.lua`, `UI/ScheduleLineup.lua`; the switch is still off).** The dump has all five calls (`C_PartyInfo.InviteUnit`, `C_PartyInfo.ConvertToRaid`, `UnitIsGroupAssistant`, and the globals `SetRaidSubgroup` and `SwapRaidSubgroup`, these two without a signature) and **says nothing about whether a call is protected**, so no button is left out for that reason: each goes through `Compat.Protected`, which sees the refusal of the client (*ADDON_ACTION_BLOCKED*) and answers *The game did not let Accord do it. Do it by hand.* instead of a count. If the client has no such function, the button is not drawn (`Compat.Group.Has`). If the game refuses them at the first click in the real client, the buttons go out of the page: part 9 of the checklist asks that. No line of `Engine/`, no new record, nothing written to the guild.

- **Where.** Two icon buttons at the foot of the line-up page, before *Empty the line-up*, for who makes the line-up and only there: *Invite the line-up* (`person_check`) and *Set the raid groups* (`view_kanban`). A member who reads the line-up has none. Both work on **the groups as the page shows them**, saved or not (the tooltip says so): the reserve and, in a run, *Not taken* are never asked; who said no or took the answer back is not in a group. The words of the result are in the foot of the page.
- **Only from a click, never in combat, nothing by itself.** The calls run inside the button's click, all of them, one after the other: no timer and no event of the game goes on for them. A second click does what is still left.
- **Invite.** Who is the player, is already in the group, or is offline (the roster) is not asked; the others are invited with the same door as the member card (`Reach.Invite`: only the group's leader, the game's spelling of the name, a refused call is *blocked*). The party takes five: with at least two in the group and more people to come than seats, the group is first made a raid (`ConvertToRaid`); **alone**, the first four are invited and the foot says *Press again for the other n once they have joined*, because a raid cannot be made of one. Invitations that the game asks to confirm are the game's.
- **Set the raid groups.** One read of the raid (`GetRaidRosterInfo`, the names with a realm match by the first name); then for each person of the line-up in the order of the page: already right, left alone; the group has a free seat, `SetRaidSubgroup`; it has none, `SwapRaidSubgroup` with someone who is not wanted there (who nobody put there first, then who is wanted elsewhere), never with one who has the right group. Who is in the raid and not in the line-up stays where they are unless they are in the way. The calls go by the indexes of that one read and do not wait for the game, which holds only if the client turns an index into a player when it is called (as the old game did; **not checked on Forever**, part 9 of the checklist); a second click puts right what is still wrong. Said in the foot: how many moved, how many were right, who is not in the raid, who could not be placed, how many names the game hides. Only the leader or an assistant (`UnitIsGroupLeader`, `UnitIsGroupAssistant`).
- **Not done.** No invitation of the reserve, no raid assignment of roles (the game's own), no *Ready check*, and nothing that reads the raid into the attendance (that is *Read my raid*, §7).
## 6. The data

### 6.1 Two new sets

`events` is in the code since M32.2 and `eventlog` since M32.8, both with the switch off; both have their row in [SPEC-29 annex A](SPEC-29-data-sets.md), which `tools/check_data_sets.py` compares with the code.

| Set | Shelf | Inside an instance | What |
|---|---|---|---|
| `events` | `now`: always in sync | yes, like `raidev` today (SPEC-29 §6.6) | events, sign-ups, line-ups, repeats, templates, marks of the counter |
| `eventlog` | `officer`: officers only | no | attendance, warnings |

**Why a new set and not `raidev`.** The issue asks to reuse it if possible. Its ids put the event before the player, and the new engine reads **the first character in the id** as the owner (`Engine/Authority.lua`, `Rights`); and clients that know `raidev` with today's rules would refuse the new kinds and remember the refusal for 30 days.

The name of an event is its key: `<o or m><first day>:<creator>:<number>`, for an evening of a repeat `o<day>:<creator>:r<number>`. The creator makes it unique: two computers never invent the same name.

| Record | Id | Content | Who writes | Two at the same time | Ends |
|---|---|---|---|---|---|
| Official event | `E:o…` | §3.1, the state by hand | officers and the chosen ranks | *review*: both stay, the newest is shown, an officer chooses | 10 days after the first day |
| Member run | `E:m…` | the same | the creator's account; an officer | *review* | the same |
| Line-up | `L:o…`, `L:m…` | places, reserve, *added by hand* | as the event's | *review* | the same |
| Sign-up | `S:<character>:<key>` | answer, specialisation, role, note, time of the place, start it was given for | only the account of the character | *own*: the newest | the same |
| Repeat | `R:<creator>:r<number>` | the form, weekday, first and last day | officers and the chosen ranks | *review* | 10 days after the last day |
| Template | `T:<creator>:<number>` | the form | the same | *review* | 400 days after the last change |
| Mark of the counter | `K:<number of the warning>`, which is `<officer>:<number>` | the character, nothing else | officers | *review* | with the counting (Q296) |
| Attendance | `A:<key>` (in `eventlog`) | title, start, one state for each character | officers | *review* | 180 days (Q296) |
| Warning | `W:<number>` (in `eventlog`) | character, kind, event, text of up to 200 characters; if taken back, by whom, when and why | officers | *review* | 180 days (Q296) |

- **EVT-40** A member **cannot** make an official event: the letter in the name of the record decides who may write it, and every client asks the roster of now. The same for a line-up of an official event.
- **EVT-41** A change by an officer who is no longer one needs the confirmation of a present officer. The engine does it by itself (SPEC-29 §10.4).
**As built (M32.2).** The fields are in the header of `Data/GuildEvents.lua`. What the table does not say:

- **The number of an event, a template or a warning is made with its creator**, so that two people, or two computers of one player, do not take the same one: it is the second of the day in which it was written, or the next free one.
- **An officer's hand on a member's run is written in the record** (a field that says so). The right to write that version is an officer's, so a member cannot use it, and who looks at the run later knows that it was not its creator.
- **An event is for a day at most 60 days after it was written**, also when a changed client writes it, and so are its sign-ups and line-up: with the end in the name, a far one would stay for years.
- **How many there may be** (60 official, three runs for each player) and the rank from which a member may create runs are asked by the client that creates, never of a record that comes: two clients would disagree on which one is the fourth. A member with a changed addon can make more than three; an officer cancels them.
- An event that is deleted by mistake with sign-ups on the way is not brought back: *no sign-ups* is what the deleting client has.
- **At most 60 versions of one author in an hour** are taken from the others; the rest waits and comes later.
- The time of the place is in the sign-up, and nobody's can be later than the sign-up itself. Earlier it can be (§4.2).

**`eventlog`, as built (M32.8, `Data/GuildEventLog.lua`).** The fields are in the header of the module.

- **Attendance** `A:<key>`: title, start and one text with a letter and a character for each player: `p` present, `l` late, `s` stood in, `e` excused, `n` did not come. Always in the same order, so the same attendance is the same text everywhere. Only of an official event; nobody twice; not before the event is on.
- **It ends 180 days after the first day of the event**, which is in its name: all the versions end on one day, also after a correction months later. It has its own title and start, because the event's records go after ten days and the attendance can still be changed then.
- **A warning** `W:<officer>:<number>` was **known and not written** in M32.8: with its fields, its limits (768 bytes) and its end (180 days after it was given), so that a client of that version does not refuse and remember what M32.9 sends. Its name has the officer, as the mark `K:<officer>:<number>` has; the table above says only the number. **Written since M32.9** (§7.2, *As built*), with no change of shape.
- **Neither can be deleted.** An attendance is corrected, a warning is taken back.
- **Who writes** is asked by the engine: an officer of the roster of now. What a former officer had confirmed stays good because a present officer confirms it (EVT-41). A chosen rank is not an officer.

- **EVT-42** In a *review* record both versions stay until somebody chooses, on the page *To review* that exists (M30.4). An officer cannot overwrite another one's change in silence. The two texts are in words, never the letters of the record: the form field by field, a line-up one line for each group with names and roles, an attendance one line for each state with its names. A sign-up is its player's alone and is never there. With the switch off nothing of the set is said there, or at the foot of a page.

### 6.2 Sizes

ESTIMATE, worked out offline with invented data and the compression of the engine; a change also carries about 110 bytes of signature and list and 30 of heading (SPEC-29 §9.5).

| Record | Text | Compressed | One change on the wire | Largest allowed |
|---|---:|---:|---:|---:|
| Sign-up | 96 to 160 | 83 to 135 | 225 to 275; counted as 310 | 448 |
| Event, 300 to 700 characters of text | 440 to 840 | 267 to 407 | 410 to 550 | 1,536 |
| Line-up of 25 and 5 / of 40 and 10 | 513 / 823 | 241 / 351 | 380 / 490 | 2,048 |
| Repeat, template | 855 | 412 | 550 | 1,536 |
| Attendance of 45 | 743 | 324 | 465, on `OFFICER` | 2,048 |
| Warning, 200 characters | 312 | 213 | 355, on `OFFICER` | 768 |
| Mark | 34 | 34 | 175 | 192 |

The largest sizes are counted as the addon counts them, with names and author, and M32.2 set two of them by the longest record that the fields allow: a sign-up with 60 letters of three bytes (400), a mark (147). An event with everything at its largest has 1,367 with a text of 700 plain letters. In an alphabet with two or three bytes for each letter the text has to be shorter then, about 430 or 290 letters: the form will say it.

A sign-up takes one packet of 255 bytes or two, everything else at most three.

### 6.3 Why everything of an event ends on one day

An end may not depend on another record, or two clients would disagree (SPEC-29 annex A §2). So it is worked out from the **first day**, which is in the name of every record of the event. That is why an event cannot be moved by weeks (EVT-17), and why a sign-up never disappears before its event. Ten days leave at least a week to confirm the attendance, also after a move.

### 6.4 Traffic, memory, time

ESTIMATE for a guild of 100 members, 80 with Accord, 40 of them online in the evening; each week 4 official events with 30 sign-ups and 10 member runs with 5; one sign-up in four is changed once.

| | Each week, the whole guild |
|---|---:|
| 213 sign-ups and changes, at 310 bytes | 66 KB |
| 23 events created or changed | 13 KB |
| 30 line-ups saved | 12 KB |
| on `OFFICER`: 8 attendances, 2 warnings with their marks | 5 KB |
| **All** | **about 96 KB**, or 10 bytes a minute for the guild as a whole |
| with what is told again to who was offline (three times, a guess) | about 290 KB |

| | Value | Limit today |
|---|---:|---:|
| **The worst ten minutes**: an event is published and 40 people sign up | 31 B/min for each client | 500 on average (ENG-N3) |
| Work for each client in those ten minutes (one signature each, 16 to 20 ms, in slices) | 0.8 s of 600 | 2 ms a frame |
| Records alive at the same time | about 530 | 5,000 planned for a guild (ENG-N7) |
| Saved file | + 0.13 MB | 4.4 MB measured offline in M30.6 |
| Memory | **+ 1.2 MB, measured (M32.3)**; the estimate was 1.6 to 3.5 | 4 MB more (M32); the engine as a whole is over its goal already |
| Officers, 180 days of register (about 155 records) | + 0.12 MB of file, at most 1 MB of memory | – |
| **One login after a week away** | 30 to 35 KB for the guild; **measured 43 with 40 members online, 60 to 66 with 80** (M32.3, below) | **60 KB of its own** since 2026-12-21 (ENG-N4a, Q338) with up to 40 members online, 0.5 KB more for each one over 40 (Q339): inside it |

Two of these are weak points, said openly:

- **The memory** of the new engine is one and a half times today's (SPEC-29 §7.1). This adds 1.2 MB to it (M32.3).
- **The login after a week** goes over the limit of one login. It was already missed once, with a long recipe list (annex C §5.2). Step M32.3 measures it before any page is written. If it is confirmed, the way out is one record for each player with all the open sign-ups: a fifth of the records. Its price is that two computers of one player can overwrite each other's sign-up. **Measured on 2026-12-21, before M32.3: see below; that way out is not enough.**

**MEASURED before building (M32.2, 2026-12-21): the login is over its limit in both shapes, so nothing was built.** The engine's own code, 40 clients all online, 1% of the packets lost (`Tests/lib/engine_net.lua`). The records are invented, of the kinds of §6.1: 14 events of 314 bytes, two line-ups saved for each (366 bytes), 170 sign-ups of 80 bytes, a quarter of them changed; the 30 members who stayed wrote them. Ten players come back one after the other; the figure is their average, everything that the whole guild sends counted. Not in the game.

| One login after a week away | Seed 7 | Seed 3 | Limit |
|---|---:|---:|---:|
| nothing was written meanwhile | 2.0 KB | – | 10 KB |
| **one record for each sign-up** (§6.1) | **46.8** | **42.8** | 10 |
| **one record for each player**, with all the open sign-ups | **36.4** | **34.2** | 10 |
| **no event at all**: 30 members changed one record of 66 bytes each, in another set | **12.1** | 9.3 | 10 |
| the events, and those 30 changes too: one for each sign-up / one for each player | 55.2 / 42.6 | 52.4 / – | 10 |

The two lines in bold with the sign-ups are the events in a guild in which nothing else changed: 2.0 KB of each figure is that guild, the rest is the events. With 80 clients online, the 70 who stayed writing the same week: 60.0 and 57.6 KB.

Other ways that were tried, seed 7:

| | One login after a week | The page opened afterwards |
|---|---:|---:|
| events and line-ups alone, no sign-up at all | 14.9 KB | – |
| sign-ups on the shelf `page`: one each / one for each player | 27.0 / 22.0 | 17.1 / 15.2 |
| sign-ups, line-ups and descriptions on `page`: one each / one for each player | 22.7 / 16.1 | 22.8 / 18.9 |
| half the events | 27.7 | – |
| **one day away**, a seventh of the events: one each / one for each player | 16.0 / 16.2 | – |

**What this says.**

- **No shape fits.** What costs is how many members wrote something: each has a list to sign and to bring, whatever is in it. Thirty members who change one small thing cost as much as the limit, without any event. Without any answer given twice the week would still be about 25 to 30 KB (ESTIMATE).
- **The limit was measured in another case.** ENG-N4 is the test T30: everybody logs in within two minutes, and one answer serves all. There a week of events costs **3.5 KB for each login** (2.7 with one record for each player), and a day of them 1.2: inside the limit.
- **What each client sends stays low.** 20 players who log in one every three minutes after a day away: 159 B/min for each client with a day of events, 119 with 20 ordinary changes and no event; the limit is 500 (ENG-N3). For one login after a week the client that sends most sends 4 to 13 KB with one record for each sign-up (16 with the other changes too) and 3 to 5 with one for each player; the player is in step within four minutes (six with the other changes). If 20 come back together after a week, for those three minutes and a half it is 508 B/min on average and 3,940 for the busiest, over the 500 and 2,048 that are measured over 45 minutes.
- One record for each player saves a fifth to a quarter and has its price (two computers of one player can overwrite each other's sign-up). It does not solve anything.

So the step stopped here, by the rule of [M32](../roadmap/M32-guild-events.md#budget). **The owner decided the same day ([Q338](SPEC-10-risks-open-questions.md)): one record for each sign-up, and 60 KB for the whole guild as the limit of one login alone after days away (ENG-N4a).** The limits of many logins together and of each client stay. All of them, and the memory, are measured on the real records in M32.3.

**MEASURED AGAIN on the real records (M32.3, 2026-12-21): inside every limit with 40 members online, over the 60 KB with 80; the owner then made that limit grow with the members online (Q339).** `Tests/test_events_traffic.lua`: the engine's own code, 1% of the packets lost, five seeds for the network and for the texts, every record one that `Data/GuildEvents.lua` accepts, GUIDs as long as real ones. A week as above: 14 events, 9 of them changed, 28 line-ups saved, 170 sign-ups of 73 bytes, 38 of them changed. The records of the week before are there too, unless the line says no. The lines with 80 and the second one were measured with the writes 15 seconds apart, the others 8, as the test has it now: on seed 1 the two give 42.8 and 44.0. The same five seeds run again gave 43.6 KB instead of 42.9, and 391 B/min (699 the busiest) instead of 358 (586) for the evening: two runs are not the same to the byte. Not in the game.

| One login alone after a week away, KB sent by the whole guild | Average of five seeds | Each seed | The dearest single login | Limit |
|---|---:|---|---:|---:|
| **40 online** | **42.9** | 42.2 to 44.0 | 50.5 | 60 |
| 40 online, and 30 members changed something else too | **47.5** | 46.2 to 48.8 | 53.4 | 60 |
| 60 online, and 30 other changes (three seeds) | **50.8** | 49.0 to 52.2 | 58.2 | 70 |
| **80 online** | **59.8** | 56.5 to 62.7 | 68.4 | 80 |
| 80 online, and 30 other changes | **61.6** | 56.3 to 66.4 | 69.6 | 80 |
| 80 online, the first week of events ever | **65.7** | 63.7 to 71.5 | 81.3 | 80 |

| The rest, 40 clients, five seeds | Measured | Limit |
|---|---:|---:|
| twenty logins together after a week, each | 2.9 KB (2.4 to 3.7) | 10 KB |
| one client in the 45 minutes of those logins | 34 B/min on average, 99 the busiest | 500 and 2,048 |
| one client in an evening of 45 minutes with a new event and 40 sign-ups, while others log in and out and write (as T30) | 358 B/min on average, 586 the busiest | 500 and 2,048 |
| the same evening without the event (two seeds) | 301 B/min on average, 727 the busiest: most of it is not the event | |
| memory: 546 records, 38 events | 1.2 MB: 0.4 in the engine, 0.4 in the module, 0.4 with the places of every event worked out at once | 4 MB |
| the places of 38 events, on the computer of the tests | 17 ms in all | 2 ms a frame: the page of M32.4 spreads them |

- **The login grows with how many are online and wrote.** With 80, seventy of them wrote during the week. What one client sends for one such login stays low: 3 to 16 KB at most, once 22. The player is in step within six minutes.
- **The limit, since [Q339](SPEC-10-risks-open-questions.md)** (the owner, 2026-12-21): 60 KB with up to 40 members online, and 0.5 KB more for each one over 40. It is asked of the average of the logins, as ENG-N4 is; a single one may be over it, as 81.3 was once.

**Lines.** The sync may have 12,000, everything counted; 98 are left after M32.1 (SPEC-29 §7.2), which took 10 of the 20 planned. The two sets need about 25 and the retired `raidev` gives back 8, because its line in `Engine/Sets.lua` stays: **about 17 lines**. The rest is in `Data/` and `UI/`, outside that count: about 4,400 new lines, about 2,300 removed, and 220 texts in nine languages.

### 6.5 A client that does not know a set

Found while this specification was written: in the engine as it was, a list that names **one** record of a set unknown to a client was refused **whole**. So from the first sign-up of a player with the new version, a guildmate with the older one would have got **nothing more of that player on that shelf**: no alts, no bank requests, no orders. The guild may update together once, for the change-over; it cannot do it for every new feature.

- **EVT-43** Before these sets are sent, every client in the guild must be able to **keep a list with a set that it does not know**: it checks the signature, keeps the entry, does not ask for its content, and goes on with the rest.
- **Built in M32.1, before the change-over** (owner, 2026-12-20: it does not wait for the end of the seven days of M31.3), so it is in `v1.0.0` and nobody is left behind. How it works, the cases and the rules for who adds a set are in [SPEC-29 §9.8](SPEC-29-sync-engine.md#98-a-set-of-a-later-version-m321).
- `events` takes the number **50** and `eventlog` **51**.
- **M32.2 must know every kind of record of §6.1**, also those that only the second release writes (`R:`, `T:`, `K:`). It does, with their fields and those that the second release adds to a line-up (who answered on Discord, §10.2). A client that knows the set and not the kind refuses the record and remembers the refusal for 30 days, also after its update.

### 6.6 Two people at the same time, and nobody online

| What happens | Result |
|---|---|
| Two members sign up in the same second | two records, two owners: nothing to solve |
| Two take the last place | the same one is on the reserve everywhere (EVT-27, then the lower character id) |
| One player signs up from two computers | the later one counts |
| Two officers change the same event, line-up or attendance | both versions stay, the newest shows with a mark, *To review* |
| Two officers give a warning for the same thing | two warnings, and the counter says 2. The form shows the player's warnings first; one is taken back |
| An officer cancels while a member signs up | the event is cancelled, the sign-up stays and is not counted |
| An officer creates an event and nobody is online | it is saved here; the page says *only on this computer* (M30.4) until another client has it |
| A member signs up and logs out at once | the same. The sign-up leaves with the next login of that player. **The organiser cannot know it before** |
| A member comes back after a week | the engine brings what is missing; until it is all here the page says that it is loading |
| The organiser of a member run leaves the guild | the run stays until its end; an officer can cancel it |
| A client cuts the line during a save | the whole record or the one before, never half (SPEC-29 §8.2) |

## 7. Attendance and warnings

### 7.1 Attendance

1. The officer opens *Attendance*: official events that are over and not confirmed come first.
2. **Read my raid** looks once at the raid group the officer is in (`GetRaidRosterInfo`) and prepares the list. Without it, the line-up prepares it.
3. The officer corrects each row and presses **Confirm the attendance**.

| State | Prepared when |
|---|---|
| **Present** | in the raid, or placed if the raid was not read |
| **Late** | in the raid and had said *late* |
| **Stood in** | in the raid, was not placed |
| **Excused** | had said *not coming* or had withdrawn before the sign-ups closed, or a declared absence covers the day |
| **Did not come** | had a place and is not in the raid. It is marked: *check this one* |

- **EVT-44** What Accord prepares is a proposal. Nothing is saved before the click, and the list can be changed afterwards for as long as it is kept, with the name of who changed it last.
- **EVT-45** Only officers read the attendance: the records travel only among them, as the other officers' data ([SPEC-12](SPEC-12-officer-tools.md)). FDCP has the same rule for its own.
- **EVT-53** The five states of a row are **five icons, with the meaning in the tooltip**, not five buttons with words (owner, 2026-12-20). The card beside the table has the same icons with their names and the count, so it is also the legend. The rule holds for every choice that is repeated on each row of a table. The keyboard reaches them, and the tooltip shows on the focus too.
- **EVT-46** The table *for each player* shows over the kept period: evenings present, late, stood in, excused, not come. Numbers, no score and no ranking. It can be exported like the other officers' tables.
- **EVT-47** An officer who reads the raid from outside it, or after it broke up, gets a wrong list: the button says how many of the placed players it found before it changes anything.

### 7.2 Warnings

| Field | Rule |
|---|---|
| Player | one character of theirs; it counts for the whole player |
| Kind | did not come, late without a word, behaviour, other |
| Event | optional |
| What happened | up to 200 characters, required |
| Officer, date | from the signature |

- **EVT-48** Giving one asks for a second click, and shows first the warnings that the player has.
- **EVT-49** A warning is not deleted by hand: an officer **takes it back** and writes why. It stops counting at once and stays in the register until its end.
- **EVT-50** **The counter** is the number of marks (`K:`) of all the characters of one player that have not ended. It is on the member card and, as a column the player can switch on, in the Roster. Each mark ends by itself, so the number goes down on every client on the same day with no message.
- **EVT-54** The warned player reads, of their own warnings, the kind, the event, the date and the text, never the officer's name (Q295). An officer's computer sends them by whisper when both are online, until that player's computer says that they arrived. Taken back, the player is told so. Their attendance is not shown to them.
- **EVT-51** Warning and mark are written together, on two shelves. If one of the two is ever missing, the officers' page says *the number and the register do not agree* and puts it right with one click.
- **Not taken from the issue**, to keep it small and fair: the severity (the counter says one number), the state *contested* (a member cannot write in the officers' register; they talk to an officer), thresholds with automatic measures and a suspension from sign-ups (EVT-08). The guild can write its rule in the handbook.

**7.2 as built (M32.9, `Data/GuildWarnings.lua`, `UI/Warnings.lua`; the switch is still off).** No line of `Engine/` and no new shape of record: `W:` and `K:` are written as M32.2 and M32.8 made them known. What §7.2 leaves open:

- **The page *Warnings*** is under *Officers*, *Members*, after *Attendance*, with the icon `warning`, for officers of the game: a rank chosen for the events does not see it (`Officer.VISIBLE_TO.warnings`). The register has the filters *Counting*, *Taken back* and *All* with their counts, and the columns player, what, event, officer and *Counts until*. A row opens what happened under the table, with who gave it and when; beside the table the card says what every member sees (the number) and what the warned player reads, never the officer's name or why it was taken back. In a narrow page the card beside is not there.
- **Giving one (EVT-48).** *Give a warning* on the page, and on the member card of any member for an officer, opens the form inside the page: the player first, and at once the number of that player and their warnings in the register (up to four, with what, event, date and whether they count); then what, the event (optional: the events of the last 14 days that have begun, and the evenings whose attendance is kept), what happened (one line, up to 200 letters, no game codes), and *Give the warning*, which says *Confirm* after the first click. Any change after the first click asks again. The warning is written first, the mark after it; if the mark cannot be written the warning stays and the page says so (EVT-51).
- **Its number and the end (Q296).** The number of a warning is the second of the day in which it was written, as for the events, or the next one free in both sets. The mark ends 90 days after it was written, on every client on the same day, by itself (`GuildEvents.Expired`); the warning stays 180 days after it was given. *Counts until* is the end of the mark.
- **Taking back (EVT-49)** needs why (up to 100 letters) and a second click. It writes the warning again with who, when and why, and deletes the mark: the number goes down at once on that computer and with the deletion everywhere. A warning taken back never counts again. There is no other way to remove one.
- **The number (EVT-50)** counts the marks of the characters that `Accounts:ProvedChars` joins to the character, as the likes do: a character joined only by a note counts alone. It is a section *Warnings* of the member card for everybody (*Warnings: 0* too, so that a taken back one is seen going), and a Roster column *Warnings*, the icon as its header, which the player switches on (not among the default columns) and which is empty for 0.
- **The repair (EVT-51).** The foot of the page says *The number and the register do not agree: n* and *Put it right* when, after 10 minutes, a warning that counts has no mark (a mark is written: **it counts 90 days from the repair**, not from the warning, because a mark's end is the time it was written; the page's *Counts until* says it), or when a warning taken back still has one, or when a mark has no warning at all (the mark is deleted). The last case is said only 10 minutes after the login or the change of guild, because the officers' register may still be coming.
- **What the warned player reads (EVT-54, Q295).** Each officer's computer looks every 30 seconds, not in a fight or an instance, for a warning of its register that it has not had answered, and whispers it (message `WARN`) to the first online character with the addon of the warned player's account (`Accounts:ProofChars`: never one joined by the BattleTag alone). It carries a reference (a hash of the warning's name: the officer is not in it), the character, what, the text, the date and the title and start of the event; taken back, the same with *taken back* and never why. The player's computer takes it only by whisper, only from an officer of its roster, only for one of its own characters, keeps it (50 at most, gone 180 days after it was given, never in the backup) and answers. An officer's computer remembers what was answered to it in its officers' data, so a player hears a warning at most once from each officer's computer; a silence doubles the wait, up to an hour, so a version that does not answer is not flooded. A whisper names the character that sends it, as every whisper does: it is one of the officers online, not necessarily the one who gave the warning.
- **Where the player reads it**: on their own member card, under the number: what, the event, the date, the text and *Counts until* or *Taken back*. The notice `events.warned` (*An officer gave you a warning. Your member card says what it is about.*, *A warning you had was taken back.*) carries none of the words; its click opens the own card. Nothing of the attendance is sent.
- ***What I share***: an officer has *Warnings you gave or took back: n* and a line for each mark written, which names the character only; a player has *Warnings you received, kept only on this computer: n*. `/accord debug` has counts only.
- **Two officers at once** give two warnings, and the number says 2 (§6.6); two versions of one warning are in *To review*, in words: player, what, event, what happened, taken back by, why.

**7.1 as built (M32.8, `UI/AttendanceModel.lua`, `UI/Attendance.lua`; the five states are in `Data/AttendanceModel.lua`).** What §7.1 leaves open:

- **From the start of the event, not only from its end.** The list has first the official events that are over and not confirmed, then the one that is on now, then the confirmed ones; never a run, a cancelled event or one still to come. When the last boss falls before the planned end the raid is still together, and that is the moment to read it. *To confirm* (EVT-16) is said only after the end.
- **One row for each player**, not for each character: who comes with another character than the one that had the place is found, and the row says with whom. Rows: who signed up, who is in the line-up, who was read in the raid, who is in the saved attendance, who was added by name. A declared absence adds a row only for who belongs to the season: the holidays of the others say nothing about an evening.
- **What is proposed when §7.1 says nothing.** Without the raid, who had a place and had said *late* is late. Who took the answer back **after** the closing and is not there gets **no state** and the mark *Check this one*: the rule excuses who said it in time, and whether they still had a place cannot be known. Tentative, reserve and no answer, and not in the raid: no state, no mark. A row without a state is not in the record.
- **A click on the state that is chosen takes it away.** A choice by hand stays when the raid is read afterwards.
- **Read my raid**: `GetRaidRosterInfo` once for each place of the raid group, on the click. It needs a raid group, not a party. A name with another realm is not the guild's member of the same first name; players of other guilds are counted and left out; names that the game hides are counted. Then the question *Use your raid?* with *x of the y players who had a place*. A no changes nothing. Whether the game hides these names inside an instance is not known: to try.
- **Nothing is kept of what is not confirmed**: the changes live on the page for the session, not in the saved file, unlike the line-up (EVT-34), because it is data about people. A `/reload` before *Confirm* loses them.
- **Two officers**: a newer attendance that comes while this one is corrected is said in the foot, and the first *Confirm* saves nothing; the second one saves. Two at the very same time are two versions in *To review*.
- **The keyboard** (EVT-53): in this client an icon cannot have the keyboard, so it reaches the five states through the field *Name and number*, as in the line-up: the beginning of a name and 1 to 5 (0: none), Enter; Tab the next name, Shift+Enter confirms. What Enter would do, with the meaning of the state, is beside the field, and the row is marked. The field finds every member of the guild (EVT-32).
- ***Players*** is the second half of the page: one row for each player over the evenings that are kept, sorted by name until a header is clicked. An evening counts once for a player also with two characters. The five columns have the icon as a title and the word in its tooltip and in the card beside.
- **Export**: the evening (name, class, answer, place, state) and the table for each player, in the box of the other officers' tables, never a GUID (SPEC-12 §6).
- **FDCP** (§10.1): of an official raid with FDCP as the source, the place is the one of FDCP's night when FDCP gives it to that computer. Without it **nobody is said not to have come**: who had said to come and is not in the raid has only the mark. The card beside says that FDCP keeps its own attendance; Accord neither reads nor changes it.
- **In a narrow page** (the guild window, or under 840 points) the card beside is not there, the answer is its icon alone, and the place and the raid are in the row's tooltip.
- **Size**: 80 names fit in the 2,048 bytes. `/accord debug` has the count alone, with the other officers' sets.

## 8. Permissions

| Action | Guild Master, officers | Ranks chosen for official events | Members |
|---|---|---|---|
| See events, sign-ups, line-ups, the counter | yes | yes | yes |
| Sign up | yes | yes | yes |
| Create a member run | yes | yes | all, unless officers set a rank (Q297) |
| Create, edit, cancel official events, repeats, templates | yes | yes | no |
| Line-up of an official event | yes | yes | no |
| Edit or cancel somebody else's run | yes | no | no |
| Read and confirm the attendance | yes | **no** | no |
| Give, read and take back warnings | yes | **no** | no |
| Choose the ranks | yes | no | no |

- **EVT-52** The ranks are chosen in a dialog of the Schedule page, like *Who writes* of the handbook: rank by rank, kept with its name, so that a renamed rank stops counting until it is confirmed. They are one more record (`events`) of `guildcfg`. While the switch is off that record is *not known yet*, never refused: a refusal is remembered for 30 days, also after the update that turns the switch on. An event of a chosen rank that arrives before the choice is looked at again when the choice comes. Without it: official events from officers only.
- A *raid leader* of the issue is such a rank. It cannot record the attendance: that data is on the officers' channel, and who is no officer for the game can neither hear nor write there. It also matches EVT-01.

## 9. Pages and flows

### 9.1 Where they go (Q298)

The rail has a destination **Events** since 2026-12-19, with Groups, Quests, Rallies and Availability. A page **Events** is in Raid, by the owner's choice of the same day. Nothing moves before the release.

**Decided (Q298):** the new page is the first of the destination Events and is called **Schedule**; the page Events of Raid goes away with the calendar that it shows. Then the word *Events* is in one place only.

The side menu is built (SPEC-04 §10, not tried in the game): Events has no categories, so Schedule and Templates and repeats are rows of the menu; Officers has its three categories, and Attendance and Warnings go under *Members* (`Shell.CATEGORIES`, [SPEC-04 §10.1](SPEC-04-ui-guild-tab-shell.md#101-the-pages-of-each-destination)).

The pages this feature needs, for the side menu of [#755](https://github.com/Finland6738/azeroth-accord/issues/755):

| Destination | Page | Who sees it | When |
|---|---|---|---|
| Events | **Schedule**: list or month; a card and the form open inside it | everybody | first release |
| Events | **Templates and repeats** | who creates official events | second release |
| Officers | **Attendance** | officers | second release |
| Officers | **Warnings** | officers | second release |
| Raid | *Events* goes away | – | first release |

So the menu needs room for three more entries than today in all: two more in Events, two more in Officers, one less in Raid. The card, the form and the line-up are states of Schedule, with their own links, not entries.

### 9.2 Schedule

A table that can be sorted by every column: type, event, where, when, organiser, signed up, you, state. Filters: *All, Official, Member runs*; *All, Upcoming, Past*, with *All* when the page opens; *Only mine*; the search box finds a title, a place or an organiser. A row opens the card. On top, *Your next event*. *Past* shows the ten days that are kept.

*Month* shows the same events in a month, as a second view of the page (second release).

**As built (M32.12a, `UI/ScheduleMonth.lua`; the switch is still off).** A choice *List* | *Month* is the first of the filters' row. *Month* takes the place of the table; the filters stay and count, except *All*, *Upcoming* and *Past*, which go: a month shows everything (the events of the last ten days are there, an older month is empty). Weeks begin on **Monday** and the grid has the weeks that the month needs (four to six), with the neighbours' days dimmed. Each day is a cell with its number (today's in the accent colour) and under it the events of that day by start, one line each: the mark of the player's answer or, without one, of the kind (official, run), the time and the title, dim when over or cancelled; the row's own tooltip as in the list. What does not fit is *+n more*, a menu of the day's events; a click on the line opens the card, which goes back to the month. A narrow page or a cell under 92 points shows the number of the events and nothing else; a click opens the one event or the menu. Title, the arrows and *Today* are above; the foot says how many events the month has. An event is on the day of its start, also when it ends after midnight. The same data as the list (`View.All`): nothing is read or sent for the month. The names of the months and of the days are those of *Over time* and *Availability*.

**As built (M32.4, `UI/Schedule.lua`).** What the lines above leave open:

- With no column chosen the list has the events that are not over by their start, so those in progress come first, then those that are over, the newest first (#937); *Past* has that order too. A click on a header sorts by that column until the next login: this table remembers no sort, so the order of the list is what a new session shows.\n- *Past* begins with the end of an event, so a **cancelled** event stays in *Upcoming* until its evening is over: who had signed up reads it there. *Only mine* is what this account answered or created.
- *Your next event* is the first, neither over nor cancelled, that this player comes to or waits for on the reserve. Without one the card is not there.
- *Signed up* counts the places that are taken, not the reserve: the row's tooltip says how many wait, and everything that a smaller window leaves out. Under 1000 points the table has no *where* and no *organiser*; in the panel of the guild window, or under 700, the type is its icon alone.
- Who has a place is worked out one event at a time over the frames (`Core/Executor.lua`); until then the row shows three dots. The states follow the clock without a new count. Nothing runs while the page is closed.
- **Opening the page asks for no event**: the set is always in sync, so the page is not in `Shell.PAGE_SETS`. Since M39.1 it asks for the season's roster and the handbook, which it reads (`Shell.PAGE_READS`).
- *Loading the guild's events*: until the guild's file and the roster are here, and on an empty page for one minute at most when others are online and nothing of theirs has come yet.
- `/accord schedule` opens it. `/accord events` opened the old page until M32.7b; since then it opens *Schedule* too. *To review* and the line at the foot of a page name *Schedule* for this set.
- *Create event* and the choice of the ranks are at the end of the filters' row (M32.5, below).

### 9.3 The card

Left: what it is. Right: the sign-ups by role with class colour and specialisation, then late, tentative, reserve, not coming. Below, always in the same place: *You come with, As, Note*, the five answers, *Save*. Officers and the organiser also have *Line-up*, officers *Attendance*.

**As built (M32.4, `UI/ScheduleCard.lua`).** The card shows what `GuildEvents:Standing` gives and decides nothing about places by itself.

- **In a narrow page** the two cards take turns, *Event* and *Sign-ups*; the own answer stays below both.
- **The lists** under the roles: *Late* (who also has a place above, with a clock), *Tentative*, *Reserve* in its order, *Not coming*, *Does not count*. Each line has the note, or the reason in words: no place for this role, only if needed, after the closing, not in the line-up, from level or rank, no longer in the guild, answered with another character, withdrawn, added by hand, no longer signed up. Who may change the event also sees who has not confirmed a new time. A click on a name opens the member card.
- **Character and role are chosen already** (EVT-26): the season's MS1 when it was declared for that character, MS2 when the places of the first role are taken and those of the second are not, else the first specialisation of the class. The menu *As* has only the roles that `Data/Specs.lua` gives to each tree.
- **One line under the answers says what Save will do**, when it is not plain: the event is moved and Save says that the time is good (EVT-18); no place is free, so the reserve; the sign-ups are closed, so the end of it; the level or the rank is not reached, so **the sign-up is saved and does not count**; the organiser gives the places; the event is closed when full. *Not coming* never has a warning (EVT-15).
- **EVT-24**: with another character chosen the line asks *You answered with X. Change to Y?*, and the button says *Change*.
- Save is off, with the reason under the mouse, until an answer is chosen and when nothing changed. What the player is writing stays when the data change. The label of the note says that the guild reads it.
- *Line-up* is a button of the card's head since M32.6 (§5, *As built*), and so is FDCP's line of §10.1 among its facts. *Attendance* is beside it since M32.8, for officers, once an official event has started. When it is over and not confirmed the badge says *Attendance to confirm*, and the state in the list *To confirm*, to officers only (EVT-16).
- **The icons over the cards, for who may change the event (M32.5).** Edit, duplicate, close the sign-ups or open them again, make the group, cancel, delete: one icon for each, the tooltip says what it does, and an icon that is off says why (*Somebody has signed up: cancel it instead*). They are in `ScheduleFormModel.Actions(model)`; the page only draws them. What cannot be taken back asks first (below).

### 9.4 Three flows

**A member.** A notice says *New event: Molten Core, 2026-12-24 20:30*. A click opens the card. Character and role are already chosen. *Coming*, *Save*. The card says *You have a place* or *Reserve 2*. A day later the line-up is saved: *Your place: group 2*. Half an hour before the start, a reminder. Four clicks in all.

**An organiser (member).** *Create event* → *Member run* → title, place, day → *Publish*. Places and levels come from the instance chosen. At the start, *Make the group* fills the form of the group finder.

**An officer.** *Create event* from a template → day → *Publish*. The evening before, *Line-up* → *Fill by role* → two changes → *Save line-up*. After the raid, *Attendance* → *Read my raid* → check → *Confirm the attendance*.

### 9.5 Notices

All of them are worked out on this computer from the records: no message is sent for a notice. They follow the quiet hours and the silence during a boss, and each kind can be switched off like the others (SPEC-13 §3.2).

| Kind | To whom | By default |
|---|---|---|
| `events.new` | everybody, for an official event; a member run only if its level fits | on, one line for several |
| `events.changed` | who signed up: time changed, cancelled | on |
| `events.place` | you have a place now; your place in the line-up changed | on |
| `events.soon` | who has a place: 30 minutes before the start | on |
| `events.warned` | the player (Q295) | on |

In the Action Center: an official event of the next 7 days without an answer of yours; for officers, an attendance to confirm and a repeat that ends.

**As built (M32.7a, `Data/GuildEventNotices.lua`; the switch is still off).** Four kinds of the notice module `events`, each with its switch in Settings, *Notices*; the fifth, `events.warned`, came with M32.9. The attendance row came with M32.8: *Confirm the attendance: ...*, for officers, medium urgency, for each official event that is over and not confirmed; the click opens it on the page. The repeat row came with M32.10: *The repeat ... ends soon*, for who may make official events, from 14 days before its last day (§3.4, *As built*); the click opens *Templates and repeats*. What the lines above leave open:

- **`events.warned`** came with M32.9 (§7.2 *As built*): posted when a warning of this player arrives by whisper, or is taken back, never with its words.
- **No message is sent.** One look, on this computer, over the frames of `Core/Executor.lua`, after 5 seconds without a change of the records, of the roster or of the account's characters (at most a minute, so a first sync is one look), and every minute (the half hour before a start comes with no change). It does nothing in a fight, in an instance or while a boss encounter runs, and the quiet hours and the hold are `Data/Notify.lua`'s, as for every notice. `Standing` (17 ms for all the events together) is asked only for an event that has an answer of this account or a line-up that names one of its characters, that is not over and not cancelled.
- **`events.new`**: an official event for everybody; a run only when one character of the account meets its level *and* its rank (EVT-31). **`events.changed`**: to who signed up with *coming*, *late*, *tentative* or *reserve*: a start that is not the one the player last read or answered for (EVT-18; a move back is told too, the player's own answer for the new start is not), or the cancellation with its reason. **`events.place`**: a place where there was none (*You have a place*), a group of the line-up (*Your place in X: group 2*), the reserve after a place (*You are on the reserve*), and a player put in by hand who had given no answer. **`events.soon`**: *X starts in N min*, once, to who has a place, from 30 minutes before the start (a player who logs in at 12 minutes is told *in 12 min*).
- **Never told**: an event that is over; one cancelled, or already answered, before the player knew it; an event this account made or changed; a move or cancellation to somebody who did not sign up or said *not coming*; a change that follows an answer of this account (its sign-up is newer than what was remembered) or a line-up it saved. The first look in a guild only remembers (NTF-04): turning the switch on makes no burst.
- **One line for several.** A look that finds more than one thing of a kind says one notice (*3 new guild events*, and its click opens the list). In the window after a login (NTF-05) each thing is posted by itself and `Notify` counts them (`Notify:Gathering()`), so the number is right. After a login after days away the same: one line for what came, nothing for what is over or cancelled. The number of the notice is in its key, so a second move, a move back, a group and back, or the reserve twice, while the first notice is unread, are other notices and are said again (`Notify:Post` moves up an unread notice of the same key and says nothing).
- **Once, after a `/reload` and with another character**: `Notify:Seen("events")`, of the account for each guild, in the saved file. For each live event at most `{ n, c, a, p, t, s, k }` (told as new; last start or cancellation told or answered for, with the time of the own answer seen then; place last seen with the time of the own answer; start of the last *soon*; start; how many notices were told, which is in their key so that the same state told again is a new notice): about 120 bytes, **12 KB for 100 live events and 43 KB for 360, which is more than can exist**. An event goes from it 12 days after its start when it is not there any more (its records go 10 days after the first day). *Clear guild data* keeps it, as every book of `Notify` (SPEC-13 §3.3). It never travels and is not in the backup.
- **With FDCP as the source of the raid** a member's client has no night of FDCP and the card says the place by the order of the sign-ups: so the notice says *You have a place by the order of the sign-ups ... FDCP chooses who plays.* and never a group; a line-up of Accord saved before is not shown for that raid (EVT-39) and says nothing.
- **The Action Center** has a provider `schedule`: an official event of the next 7 days, not cancelled, that no sign-up of this account answers (*not coming* and *withdrawn* are answers), and that one of its characters may join (level and rank). Urgency 3 within a day, 2 within three days, else 1 (reminder). The click opens the card.
- **The click** (`ScheduleView:Notice(key)`, for notices and rows): a form with a change is **asked about first**, with the page open behind the question (*Open X?* *What you wrote is lost.* *Open* / *Keep writing*), so it never looks dead; a form with no change gives way; an answer written on the open card of another event is asked about the same way, and on the card that is asked for it stays as it is; **an unsaved line-up is not asked about: it is kept on this computer (EVT-34)** and the card opens. An event that is gone says so on the page.

### 9.6 Icons and look

Everything is in Accord's own style ([ui-style](ui-style.md)); nothing is copied from Raid-Helper or Discord. Icons that already say the right thing ([ui-icons](ui-icons.md)): `event_available` coming, `schedule` late, `help` tentative, `hourglass_top` reserve, `event_busy` not coming, `shield_person` official, `group` member run (all seven in `ScheduleView.ICONS` since M32.4), `calendar_add_on` create, `warning` warnings. For the attendance: `check` present, `schedule` late, `event_busy` excused, `close` did not come. **Three new ones** are needed, each with its row in `ui-icons.md` in the step that adds it: the page *Attendance* (`fact_check`) and *Stood in* (`swap_horiz`), both since M32.8, and *Repeats* (`event_repeat`, since M32.10, with `bookmark` for a template). No state is said by colour alone.

### 9.7 What is shown when something is missing

| Situation | Text (meaning) |
|---|---|
| No event | *Nothing planned.* With the right to create one: the button |
| The guild's data are still coming after a login | *Loading the guild's events*, not *nothing planned* |
| An own sign-up that nobody has yet | *only on this computer* (M30.4) |
| The event of a sign-up has not arrived | the sign-up waits, nothing is shown of it |
| The organiser's change is missing | *a newer version is missing* (M30.4) |

### 9.8 Schedule, group finder, rallies

| I want to | Use | Why |
|---|---|---|
| plan something from tomorrow on | Schedule | it is saved, also when I log out |
| find people now | Group finder | a listing lives while its leader is online |
| call the guild in the next two hours | Rallies | quick, gone by itself |

The form refuses a start in less than 30 minutes and offers the group finder. At the start of a member run, *Make the group* opens the group finder's form with activity, size and level filled in.

**As built (M32.5, `UI/ScheduleFormModel.lua`, `UI/ScheduleForm.lua`, `UI/ScheduleDialogs.lua`).** What the lines above leave open:

- **The form** takes the place of the list and the card, with three cards: *What* (title, type, activity, where, handbook pages, description), *When* (day `YYYY-MM-DD`, start `HH:MM` in realm time, how long, when the sign-ups close) and *Who* (places, level, who can sign up, places for each role, *Reserve list* or *Close* when it is full, *What members see*). In the narrow panel of the guild window, or under 760 points, they stand one under the other. *Type* is a choice only for who may make both kinds; a member makes runs and nothing else. *Create event* is the last of the filters' row, the choice of the ranks (officers) the one before it.
- **The limits are the data module's.** The form turns what was typed into the form of a record, asks `GE.WrongField`, and a refusal of `GE:Create` or `GE:Change` is written in words next to its field (the first wrong field; *the first try* shows it, and it goes when it is mended). Nothing of it is a second set of rules: the hints take the numbers from the module's constants. A reason that no field owns (*60 official events*, *3 runs*) is at the foot. A start less than 30 minutes ahead says so, and offers *Make the group*.
- **Where, places, level.** For a raid or a dungeon the place is chosen from the game's table (or *Another place...*, a text of up to 40 characters); the places and the level come from the instance, and for an official raid the places and the four roles come from the guild's target composition, **until the player writes their own**. What the player typed is the draft: it stays when the guild's data change and when a save is refused. Nothing is sent before *Publish* or *Save*.
- **Changing (EVT-17, EVT-18).** *Edit* opens the form with the event; a new day or start is the move, at most 3 days after the first day (the reason says *For another week, duplicate it*), and the players who signed up are asked if it is still good (M32.4). If somebody else saved a version while this was written, the first *Save* says so and the second one saves. *Duplicate* is a new event a week later with the same content, without sign-ups, by who may make that kind.
- **Close, open, cancel, delete.** *Close sign-ups* and *Open sign-ups again* are one click: they can be taken back. *Cancel event* asks first, with the reason (up to 100 characters) that the people who signed up read, and *Delete event* asks first and is off with sign-ups, and for an officer on somebody else's run (EVT-19). Leaving the form with something written asks first too.
- **The dialog of the ranks (EVT-52, Q297)**: rank by rank, kept with its name; the officers' ranks are named and not a choice; a chosen rank that was renamed is shown as such and counts again when it is chosen and saved. One record `events` of `guildcfg`. It is for officers.
- ***Make the group*** (a member run that is not over): opens the group finder's form with the activity, the instance and the level of the run. It publishes nothing; the leader does, as always.
- **The word of the reserve** (the owner, 2026-12-21): *Only if needed: the organiser chooses.*

## 10. FDCP and Raid-Helper

### 10.1 A guild with FDCP (Q293)

Decided: **sign-ups are in Accord for everybody; FDCP goes on deciding credits from who played**, as it does today.

| Datum | Who has it |
|---|---|
| Season's pool, line-up and bench of a raid night, credits | FDCP, when the officers chose it as the source |
| Events, sign-ups, line-up of other events | Accord |
| Attendance for the credits | FDCP, its own, for each boss |
| Attendance of §7.1 and warnings | Accord, by an officer's hand |

- Accord tells the officer, on the card of an official raid: *FDCP does not see these sign-ups. It proposes a credit for who does not play, whether they signed up or not.* And lists who was excused, so that the officer can cancel those. **As built (M32.6)**: two facts of the card, for officers of a guild that uses FDCP for the raid or the loot; *excused* is who said *not coming* or withdrew before the closing, and who declared an absence for the day.
- **No event is written into the calendar to please FDCP.** A calendar event without answers would be worse than none: everybody would be labelled *did not sign up*.
- Later, if the owner wants it: Accord offers a small public interface that reads only (*who signed up for the night of this day*), and FDCP, in its own project, may ask it. It would give FDCP back the label and the bench proposal. Not part of M32.

### 10.2 Raid-Helper (Q294)

Today an officer pastes the export of a Raid-Helper event, and Accord writes it into the game calendar. With EVT-02 that end is gone. Decided: the paste **makes an official event of Accord**, with title, time and text; the sign-ups of matched members are shown as *From Discord* until the player answers in Accord, and can be placed in the line-up. They are in the line-up record of the officer, because nobody writes another's sign-up (EVT-06). The reader and the matching exist.

**As built (M32.11, `Data/EventsRaidHelper.lua`, `UI/RaidHelperBox.lua`; the switch is still off).** What the lines above leave open:

- **Who and where.** Who may make official events (`GuildEvents.CanOfficial`), with the switch on and the guild on the new engine. An icon at the end of the filters' row of *Schedule* (the old *Import from Raid-Helper*, with its tooltip) opens the box of M10.6: the same text field, *Check* and preview (title, time, who matched, who did not, left out). *Make the event* replaces *Import*. While `GuildEvents.Replaces()` is false the box is the old one, unchanged.
- **The event is made by the form.** *Make the event* opens the form of a new official event with the export's title (cut to 48 characters, without game codes) and its time; the guild's target composition fills the places as for any official raid. The export has **no place and no description**, so the first place of the list is proposed and the description is empty: the officer chooses and writes, then publishes. Nothing is written before *Publish*. A start that is too near or too far is refused by the form, as for any event (the box accepts the older window of M10.6).
- **From Discord.** At publication a second record is written, the line-up `L:` of the new event, with `p` empty (no place given) and `h` = what was said: *coming*, *late*, *tentative*, *reserve* (the bench), *not coming* (absence), with the role of the export (else the first of the class) and the character of the account (the old matching: contact Discord name, character name, hand match, then the character of the class, the season's, the main). At most 960 characters of `h` (about 60 members): the last answers (not coming, then tentative) are left out, and the preview says how many, so that a line-up of 40 places written later still fits the record of 2,048 bytes. If the line-up record is refused after the event was made, the event stays and the card says so.
- **No place, no answer.** `h` is not a sign-up and gives no place (EVT-06): the card has a list *From Discord (n)* for everybody, with each answer, and **who answers here, with any character of the account, leaves it** (also with *not coming*). The player's own line says *From Discord: Coming. Answer here to confirm.* In the line-up page they are in *Not placed*, with their role of Discord and *Fill by role* counts *coming* and *late* as sure; placed, they are *added by hand* (as in EVT-32, so the line-up does not call them *no longer signed up*) and read *From Discord* until they answer. A saved line-up keeps `h` (as since M32.6).
- **Hand match** stays on the officer's computer (SPEC-10 Q22): in the box a name that matched nobody can be chosen and matched to a member by character name, and the same text is read again. An import needs the matched members to be in the guild, as before.
- **What is gone from this path.** No write into the game calendar, no invitation, no `H:` record and nothing in `raidev`; the old code is still there for the guild that has not the switch on (M32.7b).
- **Not done, on purpose.** No change of an event already made by a second paste (a second paste makes a second event: the officer chose it); no update of `h` after publishing (paste and make the event again); no text from the export (it has none).

## 11. Privacy

- **Every member's computer holds** the events, the sign-ups with their notes, the line-ups and the marks of the counter. It is the guild's data, as today.
- **Only officers' computers hold** attendance and warnings with their reasons.
- **The counter, honestly.** The page shows a number. But a mark is a signed record, and the engine keeps who signed it and when. A member who opens the saved file with another program can read *which officer, on which day*; never the reason, the event or the kind. Hiding that as well would need a notary as for the likes. It is not proposed: officers answer for their decisions, and their names are in the roster.
- A player cannot turn sharing off, and does not need to: a sign-up is sent because they pressed the button ([ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)). *What I share* lists one's own events, sign-ups and warnings received.
- The note of a sign-up is read by the whole guild; the form says so beside the field.
- Nothing of it goes into the personal backup. `/accord debug` holds counts only.
- A demoted officer's computer deletes attendance and warnings (OFF-10). Who leaves the guild: their records stay until their end, a few days for the events, at most 180 for the officers' register.

## 12. Switch, versions, what becomes of the old

- A new switch `schedule` in `Core/Features.lua`, which needs `season`. **Off** in every version until the step that releases it: nothing shown, written, accepted or sent.
- When it is on, the old page Events, the calendar code and `raidev` are off. They leave the source with the step after the release.
- Nothing is brought over: what `raidev` holds ends by itself two days after its event.
- `/accord events` opens Schedule; `/accord schedule` too.

**As built (M32.7a; the switch is still off).** `GuildEvents.Replaces()` is the question: the switch is on **and** the guild is on the new engine, so a switch turned on too early takes nothing away. While it says yes: the view `events` is not visible (no tab, no row of the menu, no search result), `Shell.ALIASES` sends `events` to `schedule` (so `/accord events`, the last page remembered and any old link open Schedule); the help line of `/accord events` is left out; `Calendar.Enabled()` and `RaidHelper.Enabled()` say no (no call to the game's calendar, no paste, no old rows: the provider `events` is not there); the set `raidev` is not active (`Store.IsActive`: nothing written, accepted or sent; its line in `Engine/Sets.lua` stays); *What I share* hides the row of `raidev` and has a row for `events` (the own events, sign-ups and line-ups). Nothing is removed from the source; the times of `Calendar` (`Stamp`, `RealmNow`) are not the reading and stay. With the switch off everything is as it was, and no test of the old page changed. The Raid-Helper paste is not there until M32.11 (since then it makes an event, §10.2).
- Inside an instance the set travels first hand, like `raidev` today, so that a change of the line-up reaches the raid.

**As built (M32.7b; written and waiting in an open pull request, merged after the change-over M31.4 and `v1.0.0`; nothing tried in the game).**

- **The switch `schedule` is on** in `Core/Features.lua`. It still needs `season` and the new engine (`GuildEvents.Enabled`): on the old engine a guild has no events at all, neither the new ones nor the old page. `GuildEvents.Replaces()` is gone, with every gate it held: the old parts are not switched off any more, they are not there.
- **Out of the source**: `UI/Events.lua` (the page *Events* of *Raid*, its view, its tab, its row of the menu, its help line, its page help and its icon); in `Data/Calendar.lua` everything but `Calendar.Stamp` and `Calendar.RealmNow` (the reading of the game calendar, the answers written into it, the events only of the addon, the roles, the debug section); in `Data/Composition.lua` the line-up record `C:` and everything about it (`Lineup`, `Model`, `Place`, `PlaceMany`, `FillPlan`, `Fill`, `Unanswered`, `Plan`, `Push`, `Names`), while the target, the counts, `SeasonRows`, `SeasonRoles`, `SeasonWithout` and `PlanFill` stay; in `Data/RaidHelper.lua` the record `H:`, the import, the hand match that imported again (`SetMatch`), the comparison with the calendar, the export rows, the writes into the game calendar and the Action Center provider `events`, while the reading (`Preview`), the matching (`Index`, `Match`, `Character`, `AccountKey`) and `Learn` stay for the paste of §10.2 and the pages that ask for the account of a character; in `UI/RaidHelperBox.lua` the old *Import* (the box only makes an event); the kind `event` of `Data/Export.lua`; the row `raidev` of *What I share*; the provider `Lineup` of Accord's own season provider (`Season.Provider`, which named the old event keys).
- **`raidev`** is out of `Net/Store.lua` (`Store.SETS`, `Store.SET_ORDER`) and of the pages' lists (`Shell.PAGE_SETS`, `RecordState`). Its line in `Engine/Sets.lua` stays, and so do its names in the tables of the M25 sync (`Net/Sync.lua`), which goes with M31.5. Records of it that an older client sends find no module and are not shown; nothing is brought over (§12 above).
- **What is kept on the officer's computer**: the hand matches of Raid-Helper (`GuildKey:Data().raidHelper.manual`), as before. The names that matched nobody in an old import (`raidHelper.imports`) are dropped at the first look after a login (`RaidHelper:Prune`).
- **Links**: `Shell.ALIASES` sends `events` to `schedule` always (an old link, the last page remembered, `/accord events`). The notice of a new rally opens the page *Rallies* (it named the old view with the page `rallies`).
- **Texts and icons**: 181 texts that only the old page used are out of the nine tables (and of the list of strings identical to English); the texts it shared with Schedule (`EVENTS_COL_*`, `EVENTS_ANSWER_NONE`, `EVENTS_NAME_ROLE`, `EVENTS_AWAY_NAME`, `EVENTS_WHEN_HINT`, `EVENTS_CREATE`, `EVENTS_ERR_ROLE`, `SHARE_EVENTS_LINE`, `RH_STATE_*`, the reasons of the paste) stay. The places of its buttons are out of `Assets.ACTIONS` and of [ui-icons](ui-icons.md). `Core/Compat.lua` keeps its game-calendar functions (`Compat.Calendar`): nothing calls them now, and the feature list of `/accord debug` still says whether the client has a calendar.
- **Tests**: `test_calendar` is gone; `test_raid_helper` keeps the reader and the matching; `test_composition` keeps the rule of *Fill line-up* as a plain function; the tests of the old page in `test_events_notices` say now that the page, the calendar and `raidev` are gone. No line of `Engine/`.

## 13. Tests

A test is written before the code it checks, with the number of the requirement in its name. They run on the new engine, with the simulator of SPEC-29.

| File | What it proves |
|---|---|
| `test_events_data` (written, M32.2) | validity and limits of each record; a member's official event, a line-up by somebody without the right, a sign-up for somebody else: refused; the end worked out from the name; an event cannot be moved over 3 days |
| `test_events_cheat` (written, M32.2) | whole clients, one of which signs what its own addon refuses: the others show none of it, and take its honest records; an event before the choice of the ranks, and after it is taken away |
| `test_events_places` (written, M32.3) | order, role limits, reserve, moving up, after the closing, one character for each player; the same result for 200 random orders of arrival |
| `test_events_sync` (written, M32.3) | two sign-ups at once give two records and no double; two officers' changes both stay; a deleted event does not come back from a file of a month ago; a client away for a week ends like the others |
| `test_events_repeat` (written, M32.10) | the same evenings with the same names on every client, also over a change of summer time; one evening changed; the end of a repeat |
| `test_events_lineup` (written, M32.6) | the groups, the reserve and who is not taken; one record for a save and none before; the draft after a `/reload`; two people at once; *Fill by role*; short roles, MS2, no answer, absences; a member added by hand, one who took the answer back; members only read; FDCP as the source: nothing written; click, menu, drag, keyboard; the narrow panel; nothing there with the switch off. The widths in nine languages are in `test_locales` |
| `test_events_log` (the attendance written, M32.8; the warnings, M32.9) | the shape, the size and the end of the records; whole clients: nothing of it on `GUILD` or on the computer of a member, of a demoted officer or of a changed addon, and nothing of theirs taken; two officers at once; a client that does not know the set; the switch off. With M32.9: a warning and its mark written together; taken back, it stops counting at once and stays; the counter over several characters, its end on the same day on every client with no message, the repair; the whisper only to the warned player and only with what EVT-54 allows, once from each officer's computer; nothing of a reason, an officer or the attendance on a member's computer by sync, whisper, debug or *What I share*; a member, a changed addon and a demoted officer neither write nor read the register; an older officer and a player who does not answer keep working |
| `test_events_unknown_set` (written, M32.1) | §6.5: an older client keeps the list, gets everything else, and its own lists stay equal to the others'; its update, the way back, deletions and ends, forged numbers |
| `test_events_view` (written, M32.4) | the list, its filters and states, the card with every list and reason, the own answer, the narrow panel; nothing sent by looking, nothing run while the page is closed, nothing there with the switch off. The widths in nine languages are in `test_locales` |
| `test_events_form` (written, M32.5) | the form of an official event and of a run with every field and limit of §3.1; the reasons of the data module in words next to the field; nothing sent before Publish; what was typed kept; edit, move, duplicate, close, cancel with a reason, delete; the questions; the dialog of the ranks; *Make the group*; keyboard; the narrow panel; nothing there with the switch off. The widths in nine languages are in `test_locales` |
| `test_events_log_view` (the attendance written, M32.8; the warnings, M32.9) | the evenings and their order; every proposal of §7.1 with the raid and without; the five icons; the question before the raid is used; one record for a confirm and none before; changed later, also without its event; two officers; keyboard; the table for each player and the exports; the card, the list and the Action Center; FDCP; the narrow panel; who sees none of it; nothing runs while the page is closed, nothing there with the switch off. With M32.9: the page *Warnings*, the form with the player's warnings first and the second click, what is wrong in words, taking back, the repair, the card beside, the member card for everybody and for the player, the Roster column, *What I share*, a narrow page, who sees none of it. The widths in nine languages are in `test_locales` |
| `test_events_notices` (written, M32.7a) | each notice and its switch; quiet hours, a fight and a boss; one line for several, also after days away and in the window of a login; nothing about what is over, cancelled before it was known or the player's own doing; once after a `/reload` and with another character; no message sent; FDCP; the rows of the Action Center; a click that loses nothing; the old page and its parts off with the switch on and untouched with it off |
| `test_events_traffic` (written, M32.3) | the numbers of §6.4, five seeds, short form |

## 14. Acceptance

In the game, with two accounts and then the guild:

1. An officer publishes an event; a member online sees it within 30 seconds, one who logs in later within a minute.
2. The member signs up with an alt that is not logged in, changes *coming* into *late*, withdraws, signs up again: one line in the card, at the end of the order.
3. Two members take the last place at the same time: one has it, the other is *Reserve 1*, the same on both screens.
4. A member finds no way to create an official event, to change another's run or to open Attendance and Warnings.
5. Two officers change the same event at the same time: both texts are in *To review*.
6. An event cancelled while a player was away is still cancelled when that player comes back.
7. The officer confirms the attendance after a raid and corrects it the day after.
8. A warning gives 1 on the member card of every character of that player; taken back, 0; a member finds no reason anywhere in the addon.
9. An evening with 40 sign-ups: no slow frame caused by it, and the traffic of §6.4 in `/accord debug`.
10. A client with the version before M32 still gets everything else.

**As built (M32.12b; nothing tried in the game).** [The checklist](../checklists/M32-guild-events.md) starts with a table that says in which part each point is tried, with two accounts (its part 10) and with the guild (its part 11); the details are in its parts 1 to 9: the card, the form, the line-up, the notices, the attendance (point 7), the warnings (point 8), templates and repeats, the Raid-Helper paste, the month, the invitations and the raid groups. The game check comes after `v1.0.0`.

## 15. The owner's answers (2026-12-20)

The options and their consequences are in [SPEC-10](SPEC-10-risks-open-questions.md).

| # | Question | Answer |
|---|---|---|
| **Q293** | How FDCP and the sign-ups in Accord live together | sign-ups in Accord; FDCP unchanged; nothing written into the calendar |
| **Q294** | What becomes of the Raid-Helper import | the paste makes an event of Accord, in the second release |
| **Q295** | What a warned player reads about themselves | the reason, the event and the date of their own warnings |
| **Q296** | How long attendance and warnings are kept | a warning counts 90 days; the register is kept 180 |
| **Q297** | Who may create member runs | every member, three at a time |
| **Q298** | Where the pages go, and the two names *Events* | *Schedule* first in the destination Events; the old page leaves Raid |
| **Q299** | Before or after `v1.0.0` | written after the change-over, released after `v1.0.0` |

## 16. Not verified

- Nothing of this has run in the game. The sizes and the traffic of a whole week are worked out on paper; the logins, an evening and the memory of §6.4 were measured in a simulation, on real shapes of record with invented texts.
- FDCP was read, not run: the two addons were never tried together for this.
- The calls that change the game's raid group (M32.12a built them; the dump does not say whether the client lets an addon call them, nor in which order it applies a swap after a set) and whether officers' messages reach only officers (measure B-O of SPEC-29).
- How Raid-Helper works comes from the owner's text in the issue. No page of it was read again for this document.
