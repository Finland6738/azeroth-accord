# Events

The guild's raids, dungeons and evenings live **inside Accord**: somebody publishes an event, everybody with Accord sees
it, signs up with a character and a role, and sees their place. Accord writes nothing into the game's calendar. *Events
→ Schedule*, or `/accord schedule`.

> **Not verified in the game yet.** See [[What is tested, and what is not|Limits#what-is-tested-and-what-is-not]].

## At a glance

| I want to… | Do this |
|---|---|
| see what is planned | open **Schedule**; on top, **Your next event** |
| sign up, or say that I cannot come | click the event, choose an answer, press **Save** |
| make an event | **Create event**, at the end of the filters |
| make the groups | **Line-up**, on the event's card |
| call the guild together right now | a [rally](#pvp-and-world-rallies) |

![The page Schedule: official events and runs of members in one table, with the own answer](../specs/mockups/previews/events-list.webp)

*Design preview, not a screenshot: drawn from the addon's own layout and texts with invented characters
([all previews](https://github.com/Finland6738/azeroth-accord/blob/main/docs/specs/mockups/previews/README.md)).*

## Two kinds of event

| | Official event | Member run |
|---|---|---|
| Who makes it | officers, the Guild Master and the ranks the officers chose | every member (officers may set a rank from which) |
| Who changes or cancels it, and makes the line-up | the same people | its maker; an officer may correct or cancel it |
| How many | at most 60 not over yet | 3 for each player, not over yet |

## The schedule

A table of the events with where, when, the organiser, how many signed up and your answer.

- **Filters**: *All*, *Official*, *Member runs*; *All*, *Upcoming*, *Past* (the past ten days); *Only mine*. The search finds a
  title, a place or an organiser.
- The list opens on **All**: what is in progress first, then what is coming by its start, then what is over, the newest
  first. Click a column's title to sort by it (until you log out).
- **List | Month** shows the same events in a calendar of the month.
- Every time is the **realm's time**, the same for the whole guild.

## Sign up

Click a row to open the event's card: what it is at the left, the sign-ups by role at the right, your answer at the
bottom.

![The card of an event: what it is at the left, the sign-ups by role at the right, the own answer below](../specs/mockups/previews/events-card.webp)

*Design preview, not a screenshot, with invented characters.*

Choose **You come with** (any character of your account), **As** (the role), a note if you like, an answer, and press
**Save**.

| Answer | What it means | Counts for a place |
|---|---|---|
| **Coming** | | yes |
| **Late** | coming; write the time in the note | yes |
| **Tentative** | you do not know yet | no |
| **Reserve** | only if needed: the organiser chooses | after all the others |
| **Not coming** | also after the closing | no |

- Character and role are proposed from your [[season declaration|Season-Roster]], if you made one; you can change both.
- **The order of the sign-ups gives the places**, then the reserve. When somebody withdraws, the first on the reserve
  moves up.
- A line under the answers says what *Save* will do when it is not plain: no place is free, the sign-ups are closed, or
  your level or rank is not reached.
- If the organiser moves the event, the card asks whether the new time is still good. Your sign-up counts until you
  change it.
- The whole guild reads the note.

## Create an event

**Create event** opens a form with three cards. Nothing is sent before **Publish**.

| Card | What you choose |
|---|---|
| **What** | title, official event or member run, activity, where, handbook pages, description (up to 700 characters) |
| **When** | the day and the start in realm time (30 minutes to 60 days ahead), how long (30 minutes to 8 hours), when the sign-ups close |
| **Who** | places (2 to 40, or no limit), places for each role, from which level and rank, and what happens when it is full: *Reserve list* or *Close* |

For something that starts in less than 30 minutes the form offers the [[group finder|Groups]] instead.

**On the card, for who may change the event**: *Edit*, *Duplicate* (a week later, without the sign-ups), *Close
sign-ups* and *Open sign-ups again*, *Make the group* (a member run), *Cancel* (with a reason) and *Delete* (only
without sign-ups). An event can move earlier, or at most 3 days later.

## Line-up

**Line-up** on the card opens the groups: for who makes the event, and for everybody once a line-up is saved.

![The line-up: who is not placed, the groups and the reserve, the roles that are short](../specs/mockups/previews/events-lineup.webp)

*Design preview, not a screenshot, with invented characters.*

- Up to **8 groups of 5** and the reserve. At the left who is not placed, in the order of the sign-ups; at the right the
  roles that are short, and who could fill one with their second spec.
- **Four ways to place somebody**: click the name and then the place; right-click for a menu; drag; or type the
  beginning of the name and a group number, then **Enter**.
- **Fill by role** places who said *Coming* or *Late*, in the order of the sign-ups, and moves nobody who is placed.
- The page works **on your computer until Save line-up**. *Undo* takes one step back.
- **Invite the line-up** invites who is online, and **Set the raid groups** arranges the raid. Whether the game lets an
  addon do these is not verified; a refusal is said in words.
- When [[FDCP|Raid-and-Loot-Addons]] is the guild's source for the raid, the line-up of an official raid is FDCP's:
  Accord shows it and writes none.

## Templates and repeats

For who makes official events:

- A **template** is an event without its day: **Save as template** on a card, then **From a template** in the form. At
  most 20 in the guild.
- A **repeat** is an event every week or every two weeks, for at most 26 weeks. It shows 7 to 21 days ahead, also if no
  officer logs in. One evening can be changed or cancelled alone. Two weeks before the last day the
  [[Action Center|Action-Center]] asks whether to go on.

Officers can also turn a Raid-Helper event into an official one: see [[Raid-Helper events|Raid-Helper]].

## Attendance and warnings (officers)

Two pages under *Officers → Members*. Members do not see these pages.

**Attendance.** After an official event, **Read my raid** proposes who was present, late, stood in, excused or did not
come. An officer corrects the list and confirms it. There is a table for each player, and two exports.

![Officers, Attendance: the list that Accord prepares after a raid, corrected by hand and then confirmed](../specs/mockups/previews/events-attendance.webp)

*Design preview, not a screenshot, with invented characters.*

**Warnings.** An officer gives a warning with a reason, from the page or from the member card, or takes it back.

| Who | What they see |
|---|---|
| Officers | the number and the reasons |
| Every member | the number, on the member card and in the Roster's *Warnings* column |
| The warned player | the number, a notice, and on their own member card the reason, the event and the date. Never the officer's name |

## PvP and world rallies

A **rally** is a quick call to the guild: *PvP at the crossroads in 15 minutes*. Open **Events → Rallies**.

- **Call one**: **PvP** or **World** (a world boss, an invasion), the **meeting point in words**, when it starts (now to
  2 hours) and how long it lasts (15 minutes to 2 hours). Any member may call one: one open at a time, at most 4 in an
  hour.
- **Answer** with **Coming** or **Not coming**. Everybody with Accord sees who answered what.
- Only the caller can **Change** or **Close** it. It ends by itself at its time and is removed 10 minutes later.
- If you log in later, you receive the open rallies of the callers who are online.

**No position is ever shared**: the meeting point is only the text the caller writes.

## Notices

A new event, a change to one you signed up for, your place, and the start in 30 minutes each have a switch in
[[Settings|Settings#notifications]]. A member run is announced only when one of your characters fits it.

## What is shared

- **Events, sign-ups and line-ups** reach the whole guild, and go 10 days after the event's day.
- **Attendance and the register of warnings** stay on the officers' computers. The warned player alone receives their
  own reason, in a whisper. Every member's computer holds a mark for each warning: the character, never the reason or
  the event. Somebody who opens the saved file with another program can read which officer gave it, and when.
- **Rallies and answers** reach the whole guild and are removed 10 minutes after the end.
- During a boss fight Accord holds everything back but its short urgent messages.
