# Guild blacklist

Short notes that members **chose to share** about players outside the guild. When a listed player joins your group, one
box tells you why. *Guild → Guild blacklist*, or `/accord blacklist guild`.

> **Not verified in the game yet.** See [[What is tested, and what is not|Limits#what-is-tested-and-what-is-not]].

> **Nobody checks these notes.** They are what a member wrote, with their name. The listed player does not know and
> cannot answer. Write facts, and talk to an officer when a note looks wrong.

## Three lists

| Name on the screen | Who writes it | Who reads it |
|---|---|---|
| **Blacklist** (*Personal*) | you | only you ([Personal](Personal#blacklist)) |
| **Guild blacklist** (*Guild*) | members who choose to share a note | every member with Accord |
| **Blocked players** (*Officers → Applications*) | officers | officers ([Guild applications](Guild-Applications)) |

The three never feed each other, and nothing acts by itself: Accord does not refuse an invitation, hide a whisper or
ignore a player.

## The page

One row for each player, with the number of notes, the newest one and its day. Open a row to read every note with its
author. Nothing is added up into a score. The chip **What I share** lists your own notes, each with the day it ends and
an icon to take it back.

![Guild blacklist: the notes of all the members in one list, and the open player with three notes](../specs/mockups/previews/blacklist-guild.webp)

*Design preview, not a screenshot: drawn from the addon's own layout and texts with invented players and notes
([all previews](https://github.com/Finland6738/azeroth-accord/blob/main/docs/specs/mockups/previews/README.md)).*

## Share a note

In *Personal → Blacklist* the form asks every time who may read the note:

- **Share with the guild**: the whole guild reads it, **with your name** and the day.
- **Only for me**: nobody else sees it.

| Rule | Value |
|---|---|
| Length | up to 120 bytes. **Ready reasons** has short facts to pick from |
| How many | one of yours about each player, 10 of yours at a time, 300 in the guild |
| How long | 180 days after the last change |
| About whom | players outside the guild only. A player of whom only the first name is known cannot be shared: target them, or wait until Accord learns the whole name |

The column **Shared** says *shared until the date* or *only you see this*. Stop sharing, or remove the entry, and the
note is taken back from the guild. Entries you wrote before sharing existed stay private, and there is no *share all*.

## The box

When a listed player **joins your group, or is there when you join**, one box shows up to three notes, then *and 2
more*. **View** opens the page on that player.

- Once for each player and group. Never in combat or inside an instance: it waits until you are out.
- A note that only you have is in the same box, marked *Only you see this*.
- It is a notice like the others: quiet hours hold it, and *Settings → Notifications* switches it off.

## For officers

- **Take off** removes a note of another member for everybody, with a **required reason**. Its author gets a notice with
  the officer and the reason, and keeps the private entry.
- **In the guild now**: a listed player who joined the guild. Members no longer see the notes; officers do, and get one
  notice.
- **Taken off**: the notes taken off, with the reason, for 180 days.
- A listed player who **applies** to the guild has an icon beside the name in [[Applications|Guild-Applications]], with
  the notes in its tooltip.

A member who leaves the guild takes their notes away.
