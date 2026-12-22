# M31.3: both sync engines side by side, for seven days

The new sync engine ([SPEC-29](../specs/SPEC-29-sync-engine.md)) runs beside today's sync on **your two clients only**. Today's sync decides everything, as always: what you see, what is saved, what the guild gets. The new one listens, computes, and a report says each day where the two differ ([SPEC-29 §11.5](../specs/SPEC-29-sync-engine.md#115-the-change-over-and-the-way-back)). **Nothing of this has run in the game yet.**

> **Since M31.4** (the sources after `v0.30.0`) the new engine runs alone in every copy, a published one too, and **since M31.5 the side by side mode is gone** with M25's sync (no `/accord measure side`, no section *Side by side*). This page is kept as the record of M31.3, for the sources before M31.4; the change-over has [its own checklist](M31.md).

**You need:** **O**, an officer or the Guild Master, and **M**, a second account, better a member who is not an officer. The rest of the guild needs nothing and notices nothing. You can play and raid as usual: unlike the switch `run = "on"` of [M30](M30.md), this one goes on exchanging the guild's data with everybody.

## 1. Before you begin

1. Close the game. **Copy the `WTF` folder** of `<WoW folder>` somewhere else. Keep that copy until the seven days are over.
2. In the repository, on an up-to-date `main`: `python -I -X utf8 tools/fetch_libs.py`, then `python -I -X utf8 tools/install_addon.py`. If the second account plays from another WoW folder or another computer, install the same copy there too. A published package (CurseForge, GitHub) ignores the switch.
3. Do not let the CurseForge app update Accord during the seven days: it would put the published package back, and the new engine would stop.
4. Start the game (**restart**, not `/reload`: there is a new file).

5. **The guild's number, one minute, with any guildmate** (it needs no Accord and no second account of yours): both type `/run print(C_Club.GetGuildClubId())` and read the number aloud. **It must be the same.** The new engine signs with it ([SPEC-29 §10.2](../specs/SPEC-29-sync-engine.md#102-the-guild)); with two different numbers, or *nil* after some minutes of play, it could exchange nothing: stop here and say so.

## 2. Switch it on (on O and on M)

1. `/accord measure side on`. The chat says it starts at the next `/reload`.
2. `/reload`.
3. Play. The computer makes its key by itself in some minutes; there is no page and no button for it.
4. After about five minutes: `/accord debug`. The section *Side by side* says *the new one: running*. If it still says *no key yet*, move the mouse and look again later. The line *guild number* shows a mark of four characters: the same one on O and on M.

## 3. Each day

Play as usual, **with O and M online together for at least half an hour**: a change by a player whose client was never here with yours cannot arrive, and is not judged. The addon compares by itself ten minutes after the login, then every half hour. The first comparison of the day writes one line in the chat: *side by side, day N of 7: …*. Only a day with a comparison counts.

On both clients, at the end of the evening:

| | Do | Look at |
|---|---|---|
| 1 | `/accord measure side` | it compares now and lists every real difference on your screen: the data set, the record, the fields. **This text has ids of characters in it: keep it for yourself** |
| 2 | `/accord debug save`, then `/reload`, and send the report | the section *Side by side* has numbers and labels only, no names |

Once in the seven days, do each of these on one client and look at both: change a contact, open a profession, visit the guild bank, write and delete a handbook page (O), answer an event, post and close an order or a board post, write an officer note (O), run an instance, change character.

### What the numbers mean

| Word in the report | Meaning | Is it a problem? |
|---|---|---|
| *the same* | both engines would show the same | no |
| *on the way* | written less than 20 minutes ago | no; it must be gone at a later comparison |
| *by an author without the new engine* | written by a guildmate who runs only today's sync | no: most of the guild. Also your own characters that did not log in since you switched it on |
| *by an author who was away* | written by your other client, and the two were not together for 20 minutes since | no; it goes after an evening together |
| *of a page not opened* | the new engine has it, and today's sync asks for it only when its page is opened | no; open the page and it goes |
| **really different** | none of the above explains it | **yes: each one needs an explanation** |

| The reason after a real difference | What it says |
|---|---|
| *the engine refused it: …* | you wrote it with today's sync and the new engine said no, and why (`owner`: the rule of that set; `authority`: not your right; `size`, `immutable`) |
| *it waits for a right or a key* | it arrived, and the new engine does not know yet whether its author may write it |
| *a version is missing* | the new engine knows that there is a newer one and does not have it |
| *two versions to choose from* | two people wrote at the same time: today's sync keeps one, the new engine shows both to an officer |
| *the new engine is behind*, *the old sync is behind* | one of the two has it and the other does not, for no known reason: **the important ones** |

| Other numbers | Good when |
|---|---|
| *written again at login* | 0 from the second day on. More means that the new engine did not have something you had written: a loss to explain. *After a cut logout* is explained: you left before the engine was ready |
| *refused* | 0, or explained by the table above |
| *slowest step of the engine* | 16 ms or less; its name is beside it. The time of the comparison itself is apart |
| *file* | it does not grow every day by the same amount |
| *first data … after the login* | the wait that everybody would have after the change-over: does it disturb you? Today nothing waits |

Stop and send the report if: the game stutters, Accord says that it paused itself, red errors of Accord appear, or anything in the guild's data looks different from before. The two engines share the same few milliseconds of each frame, so today's sync may be a little slower while both run.

## 4. Switch it off

`/accord measure side off`, then `/reload`, on both clients. Nothing of the guild depends on it. The days and the trial data stay in the file; `/accord measure side forget` deletes them (only the trial's, never the guild's). Then install the published version again, or leave the copy: with the switch off it behaves like the published one.

**The seven days end well** when there were seven days with a comparison, every real difference has an explanation, and the time, the memory and the file are fine. Otherwise the change-over does not start ([SPEC-29 §12.5](../specs/SPEC-29-sync-engine.md#125-stop-rules), rule 5).

## 5. Try *Bring over* on a copy of the real file (once, about 30 minutes)

This tries the copy of the change-over ([M31.1](../roadmap/M31-engine-changeover.md)), with the new engine **alone**. It changes your files (the new table, and the likes, votes and read marks that this computer remembers, [SPEC-29 §11.4](../specs/SPEC-29-sync-engine.md#114-what-this-computer-remembers-of-the-old-data)), so the last step, putting the copy back, is **not optional**: the real change-over starts from zero only if nothing of this trial is left. Do it outside raid evenings: for that half hour these two clients exchange nothing with the guild.

1. Log out with both accounts and **close the game**. Copy the `WTF` folder to a new place: this is the copy you put back at the end.
2. Start the game. On O and on M: `/run AzerothAccordVaultDB = AzerothAccordVaultDB or {format=1}; AzerothAccordVaultDB.run = "on"`, then `/reload`. Wait until *Settings*, *Key* says that the key is ready.
3. Do the rows **D18**, **D19** and **D20** of [the checklist of M30](M30.md#d-two-accounts-the-engine-on-on-both), and note what you see.
4. `/accord debug save`, `/reload`, then keep the report aside (it is in the `WTF` folder too, and step 6 replaces that folder).
5. Log out with both accounts and **close the game**.
6. Put the copy of step 1 back in place of the whole `WTF` folder. Start the game: the side by side mode goes on from where it was, and *Settings* has no page *Key*.
