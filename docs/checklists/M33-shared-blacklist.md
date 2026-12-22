# M33: shared blacklist, what to try in the game

The switch `guildblacklist` is **on** in the build of M33.4, which is on `main` and goes out with `v1.0.0`. It runs only on the new sync engine (M31.4). **The game check comes after `v1.0.0`** (owner, 2026-12-22): nothing below has been tried in the game. The five checks are those of [SPEC-31 §12](../specs/SPEC-31-shared-blacklist.md#12-tests-and-acceptance); the manual is [Guild blacklist](../wiki/Guild-Blacklist.md).

**You need** two characters in the guild, **A** an officer and **B** a member, on two accounts (the owner has one account: this needs a guildmate), and a third character, **C**, **outside the guild**, that can join a group with A or B. Both guild characters run the build of `v1.0.0` and are on the new sync.

Write the result next to each row and note the time it took.

## 1. An old entry stays private

Do it **before** anything else, on a character that had entries in the private list before the update (or add one by hand in the saved file before the update).

| # | Do | Expect | Result |
|---|---|---|---|
| 1 | On A, open *Personal, Blacklist* | the old entries are there, each with a closed lock in *Shared* | |
| 2 | On B, open *Guild, Guild blacklist* | nothing of A's old entries; the page says nobody checked the notes | |
| 3 | On A, click a lock | the form opens with the old text, to read again; nothing is shared until *Share with the guild* is clicked | |
| 4 | Try *Share all* | there is no such button | |

## 2. A shared note reaches the other

| # | Do | Expect | Result |
|---|---|---|---|
| 1 | On A, add C (target C, **Use target**), a reason, **Share with the guild** | the form said *The whole guild reads a shared note, with your name*; the icon in *Shared* is `share` with a date 180 days ahead | |
| 2 | On B, open *Guild, Guild blacklist* | within **three minutes** a row for C, one note, with A's name and the day | |
| 3 | On B, add C with another text, **Share with the guild** | on A, within three minutes, one row for C with two notes, each with its author | |
| 4 | On A, click the `share` icon of the note | a second click confirms; the note leaves B's page; A's private entry stays | |
| 5 | Share a player by first name only (an entry without a GUID) | refused, with a reason in the foot line, the entry stays private | |
| 6 | Try to share a note about a guildmate | *Guildmates are not on this list. Talk to an officer.* | |

## 3. The box when the player joins the group

| # | Do | Expect | Result |
|---|---|---|---|
| 1 | C joins B's group, in the open world | **one** box with C's notes, newest first; **View** opens the page on C | |
| 2 | `/reload`, C still in the group | no second box | |
| 3 | C leaves, joins again | a new box (a new group) | |
| 4 | Enter a dungeon with C | nothing comes inside; the notice is in the list; the box comes after the way out (5 seconds) | |
| 5 | C joins during a fight | the box waits until 3 seconds after the fight | |
| 6 | A note only B has (private list) about C | the same box, marked *Only you see this* | |

## 4. An officer takes a note off

| # | Do | Expect | Result |
|---|---|---|---|
| 1 | On B (a member), look at the notes of A | no *Take off* icon | |
| 2 | On A (an officer), open C, click *Take off* on **B's** note, leave the reason empty | refused: the reason is required | |
| 3 | Write a reason, confirm | the note is gone from every page at once; it is in *Taken off* with player, author, officer, reason, day | |
| 4 | On B | a notice that says which player, which officer and why; B's private entry is still there | |
| 5 | B shares a better note | it is accepted; nothing locks B | |

## 5. The listed player joins the guild

| # | Do | Expect | Result |
|---|---|---|---|
| 1 | Invite C to the guild | on B (a member) the row for C is gone from the page and the box | |
| 2 | On A (an officer) | the row is still there under *In the guild now*, with an icon, and one notice came | |
| 3 | C joins a group with B | no box for the notes of the guild; a private note of B still makes one | |
| 4 | C leaves the guild | what is left of the notes shows again for members | |

## Also look at

- C applies to the guild: the icon beside the name in *Applications*, notes in the tooltip, nothing else changed.
- A shared note's author leaves the guild: their notes go at once.
- In the narrow panel and with the tabs at the top: the page, the form and the box are readable.
- The box can be switched off in *Settings, Notices*; then *joined your group* of the private list is back as before.
- A note stops by itself 180 days after the last change (do not wait: look at the date in the tooltip).
