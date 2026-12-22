# Guild blacklist

> **From `v1.0.0`**. Nothing on it has been checked in the real game yet. It works only on the new sync, so only between guildmates who updated.

The **guild blacklist** is a page of **Guild** with the short notes that members **chose to share** about players outside the guild. When a listed player joins your group, one box tells you why. Nobody checks these notes: they are what a member wrote, with their name, and nothing more.

## Three lists, three names

| Name on the screen | Whose | Who reads it |
|---|---|---|
| **Blacklist** (Personal) | yours | only you ([[Personal]]) |
| **Guild blacklist** (Guild) | the notes members chose to share | every member with Accord |
| **Blocked players** (Officers, Applications) | the officers' | officers ([[Guild-Applications]]) |

The three never feed each other, and nothing acts by itself: Accord does not refuse an invitation, hide a whisper or ignore a player.

## Share a note

In **Personal, Blacklist** the form has two buttons in place of *Save*:

- **Share with the guild**: the whole guild reads the note, **with your name** and the day. The form says it before the click: write what happened, not what you think of the player.
- **Only for me**: as before, nobody else sees it.

Rules:

- **What you wrote before this update stays private.** Nothing shares it by itself, and there is no *share all*. Each old entry has a closed lock; a click opens the form with its text, to read again and then share.
- A note is up to **120 bytes**, one note for each player from you, at most **10** for each player and **300** in the guild. It ends **180 days** after the last change.
- The column **Shared** has an icon for each row: *shared until the date* (click to stop) or *only you see this* (click to read it again and share it). Stopping, or removing the entry, takes the note back from the guild. The private entry stays until you remove it.
- A player of whom only the first name is known is not shared: on Forever a whole name has two words. Target the player, or wait until Accord learns them, then share.
- **Guildmates are not listed**: Accord refuses a note about a player who is in the roster (*Guildmates are not on this list. Talk to an officer.*).
- Short of time? The menu **Ready reasons** has short facts to pick from; you can change the text before you share.

## The page

**Guild, Guild blacklist** (after *Guild addons*; `/accord blacklist guild`): one row for each player, with the number of notes, the newest one and its day. Open a row to read every note, the newest first, each with its author. Nothing is added up into a score. The page says that nobody checked the notes. Every column sorts and the search finds names, notes and authors.

The second chip, **What I share**, lists your own notes, each with the day it ends and an icon to take it back (a second click confirms).

## The box

When a listed player **joins your group, or is there when you join**, one box shows up to three notes, the newest first, then *and 2 more*. **View** opens the page on that player. It is one of the addon's notices, so quiet hours hold it and you can switch it off in *Settings, Notices*.

- once for each player and group, also after a `/reload`;
- never in a fight and never inside an instance: it waits, and comes 3 seconds after the fight or 5 after you leave; inside, the notice is already in the list;
- a note that only you have is in the same box, marked *Only you see this*;
- a player who is in your guild now makes no box.

## Officers

An officer sees an icon on every note of another member: **Take off** opens a form with a **required reason** (up to 120 bytes). The note is gone for everybody at once, and its author gets a notice with the player, the officer and the reason. The author's private entry stays, and the author may write a better note.

Two more chips, only for officers:

- **In the guild now**: a listed player who joined the guild. Members no longer see them; officers see the row, with an icon, and get one notice. If the player leaves, the notes show again.
- **Taken off**: the player, the author, the officer, the reason and the day, for 180 days.

A listed player who **applies** to the guild has an icon beside the name in *Applications*, with the notes in the tooltip. Nothing else changes there. A member who leaves the guild takes their notes away.

## What it does not do

Nobody checks whether a note is true; the listed player does not know and cannot answer; a member can copy a text elsewhere. Write facts, and talk to an officer when a note looks wrong.

See also: [[Personal]], [[Guild-Applications]], [[Two-Versions]].
