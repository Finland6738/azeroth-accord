# SPEC-31: The shared blacklist

**Status: approved by the owner on 2026-12-20, with the recommended answer to each of the eleven questions** (issue [#751](https://github.com/Finland6738/azeroth-accord/issues/751), milestone [M33](../roadmap/M33-shared-blacklist.md)). **The notes and their rules (M33.1), the two pages (M33.2), the box and the officers' part (M33.3) are built, all on 2026-12-21, with the switch `guildblacklist` off. M33.4 turned it on (2026-12-22): it is on `main`, goes out with `v1.0.0` and has not been tried in the game.** It runs only on the new sync engine (M31.4). From its release, [SPEC-23 §2.7](SPEC-23-personal.md#27-the-blacklist-page-m1910) and [ADR 0036](../adr/0036-personal-extra-blacklist-and-histories-stay-on-this-computer.md) say, with a note, that an entry is shared only by the player's click; every other entry is private and never sent. The decision is [ADR 0051](../adr/0051-blacklist-notes-shared-with-the-guild-one-by-one.md); the answers are in [SPEC-10](SPEC-10-risks-open-questions.md), Q315 to Q325, and in §11.

The owner asked on 2026-12-19 for a blacklist of the whole guild: in Personal a player sees their own list, in Guild a list with the entries of everybody, and when a listed player is in the group a popup says why, with the notes that the members wrote.

| Image (a drawing, not a screenshot) | What it shows |
|---|---|
| [blacklist-guild](mockups/previews/blacklist-guild.webp) | the guild's page, with a player open who has three notes (drawn from the texts of the code since M33.2) |
| [blacklist-share](mockups/previews/blacklist-share.webp) | the personal page: the form with its two buttons, and who reads each entry (drawn from the texts of the code since M33.2) |
| [blacklist-popup](mockups/previews/blacklist-popup.webp) | the box when a listed player is in the group (drawn from the texts of the code since M33.3) |
| [blacklist-officers](mockups/previews/blacklist-officers.webp) | an officer takes one note off with a reason (drawn from the texts of the code since M33.3) |

## 1. Three lists, three names

| Name on the screen | Whose | Who reads it | What it does |
|---|---|---|---|
| **Blacklist** (Personal) | one player's | only that player | reminds, tells |
| **Guild blacklist** (Guild), new | the notes that members chose to share | every member with Accord | tells |
| **Blocked players** (Officers, Applications) | the officers' | officers | stops applications to the guild ([SPEC-25 §15](SPEC-25-guild-discovery.md)) |

- **GBL-01** The three never feed each other. Who is on the guild blacklist can still apply; who is blocked is not on the guild blacklist. The words *blocked* and *block* are only for the officers' list, *blacklist* and *note* only for the other two.
- **GBL-02** Nothing acts by itself: no invitation refused, no whisper hidden, no player ignored or removed (point 2 of ADR 0036 stays).

## 2. What is shared, and when (Q315)

**Decided: the player chooses for each entry.** The form has two buttons in place of *Save*: **Share with the guild** and **Only for me**. There is no choice made in advance.

| | Everything new is shared | **A choice for each entry** |
|---|---|---|
| The owner's wish, a list with everybody's entries | complete | has what members decided to say |
| What the private list is for (*whispers me for gold*, a personal quarrel) | gone: who wants a reminder writes nothing, or tells the guild | stays |
| A form that did one thing yesterday does another today | yes, and the player may not notice | no: the button says it |
| Accusations written in anger | more | fewer: one more word to read before the click |
| Work | none | one button in place of another |

- **GBL-03** **What was written while the list was private stays private.** No update, import or change-over shares it. Each old entry has a closed lock; a click opens the form with its text, to be read again and then shared. There is no *share all*.
- **GBL-04** Sharing stops with a click on the same icon (a second one confirms), and when the entry is removed. The guild loses the note, the private entry stays until it is removed.
- **GBL-05** One text only: a change to a shared entry changes what the guild reads.
- This is not a switch that turns a feature off ([ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)): it is the player's own text, sent because they pressed a button, as a post or a mentor's offer.
- **GBL-06** The personal backup carries the private list as today (#523). It does not say what was shared, and an import shares nothing.

## 3. Who reads it, and who wrote it (Q316)

- **GBL-07** Every member with Accord reads every note, **with the character that wrote it and the day**. The name cannot be hidden anyway: each record of the new engine is signed ([SPEC-29 §8](SPEC-29-sync-engine.md#8-the-data)). It also makes a note worth more than a rumour: one can ask.
- **GBL-08** The form says it before the click: *The whole guild reads a shared note, with your name. Write what happened, not what you think of the player.*
- **GBL-08a** **Ready reasons** (owner, 2026-12-21): a drop-down in the form (five rows, it scrolls) has eighteen short facts, in a group first, then trade and chat; in a narrow panel it has a row of its own. A pick writes the text in the field, to be changed or completed; it saves and shares nothing by itself. A text that the player wrote is kept and the ready one goes after it. The note is that text, in the language of its author's Accord: readers with another language see it as it was written. The menu is in the form of the private list too, so it is there before the switch is on.
- **GBL-09** The page and the box say *Nobody checked these notes*.

## 4. One player, several notes (Q318, Q319)

- **GBL-10** A member has one note for each player, whichever of their characters wrote it. The notes about one player are one row: name, number of notes, the newest one, its day. The open row shows them all, the newest first, each with its author. Nothing is added up into a score.
- **GBL-11** **Who is who.** By the character's GUID, when the note has it (from the target, the menu, the group, the card). A note without it counts by the **whole** name and realm. Unlike the private list, the first name alone never matches here: an accusation must not fall on somebody with the same first name.
- **GBL-11a** **A note about a player of whom only the first name is known is not shared** (owner, 2026-12-21, Q335): on Forever a whole name has two words. The entry stays private; from the target, or once the private list has learned the GUID, it can be shared.
- **GBL-12** With a GUID a rename changes nothing, and who takes the old name later is not listed. When its author meets the player, a note without a GUID learns it, as the private list does today. Two notes, one with and one without a GUID, are the same row when the whole name is the same.
- **GBL-13** A note is about one character. The game does not tell the other characters of a stranger, and Accord does not guess.

## 5. Moderation (Q317, Q323)

| Who | Can |
|---|---|
| Author | change the note, take it back |
| Officer | **take off** one note of anybody, with a reason that is required (up to 120 bytes) |
| Other members | nothing on the page; they talk to the author or to an officer |

- **GBL-14** **Taking off** puts the officer's record in the place of the note: the text is gone from every page at once, and from the files 14 days later (the grace of [SPEC-29 §8.7](SPEC-29-sync-engine.md#87-retention)). The author is told by a notice: which player, which officer, why. The entry stays in their private list. This is how an officer removes a mentor's offer today ([SPEC-16 MEN-05](SPEC-16-recruitment-trials-mentors.md#61-the-mentor-set)).
- **GBL-15** The trace: officers see in *Taken off* the player, the author, the officer, the reason and the day, for 180 days. Members see nothing of it, but the record is on their computers: a person who opens the saved file can read it.
- **GBL-16** The author may write a better note and share it; nothing is locked. Accord never shares it again by itself. If somebody insists, it is for the officers to talk, or to change the rank.
- **GBL-17** **Nobody lists a guildmate**, so no officer either: sharing a note about a player who is in the roster is refused, *Guildmates are not on this list. Talk to an officer.* The private list may have them, as today.
- **GBL-18** **A listed player who joins the guild** disappears from the page and from the box for members. Officers still see the row, with an icon (*In the guild now*), and get one notice. If the player leaves, what is left of the notes shows again. That player's own computer, like everybody's, receives the records: with another program they could be read there.
- **GBL-19** **An author who leaves the guild** takes their notes away at once, as happens to quest logs: nobody is left to answer for them. This holds for the character that wrote them. Officers who want to keep one write their own.
- **GBL-20** A listed player who applies to the guild has the icon beside the name in *Applications*, with the notes in the tooltip. Nothing else changes there.

**As built (M33.3).** Each note of another member has an icon (`delete`, *Take off*) for officers; it opens a form at the foot of the open player with the reason and the two buttons, and Enter in the reason presses *Take off*. The rank is asked by the page and again by `GuildBlacklist:TakeOff`, before the engine's own rule. *In the guild now* and *Taken off* are two more chips of the page, only for officers; a row of *In the guild now* has the icon `groups` after the name and says so in its tooltip. An officer who is not one any more sees none of it at the next drawing. The notice to the author comes once on each computer of the author, the one to the officers once until the player leaves the guild (asked every minute). An application carries no GUID, so GBL-20 goes by the whole name.

**What this does about false accusations, and what it does not.** It shows the author, asks for facts, keeps the text short, lets every note die after 180 days, keeps guildmates out and gives officers a way to take one off. **It remains that** nobody checks whether a note is true; the listed player does not know of it and cannot answer; a member can copy a text elsewhere; who left the guild keeps what their computer had. Whether the game's rules say anything about such lists in an addon was not looked up.

## 6. Limits (Q320)

| | Limit | Why |
|---|---:|---|
| Length of a note | 120 bytes, as today | a fact, not a trial. About 120 Latin letters, 60 Cyrillic, 40 Chinese |
| Shared notes for each player | 10 | the private list keeps its 500 |
| In the guild | 300 | asked by the client that shares: *The guild's list is full*. Two who share at the same moment may go over by one; nothing is refused for it |
| Life | **180 days** from the last change | then it goes by itself on every computer. The private entry stays and can be shared again |
| Changes of one author | 10 an hour | as the mentors' offers |

There is no reminder that a note is about to end: who still needs it meets the player again.

## 7. The box (Q321)

- **GBL-21** It comes when a listed player **joins the player's group, or is there when the player joins**, also in a raid. Several at once make one box: their names, and the newest note of each.
- **GBL-22** It is one of the addon's notices ([ui-style §9.12](ui-style.md#912-on-screen-notices-owner-2026-11-29)): the same surface, ring and icon, 420 wide in place of 360, in the place of the others. It shows up to three notes, the newest first, then *and 2 more*. It does not darken the screen, takes no key and stays until it is closed. *View* opens the guild's page on that player.
- **GBL-23** **Once for each player and group.** Kept on this computer until the group ends, so that a `/reload` does not show it again.
- **GBL-24** **Never in combat, never inside an instance.** It waits, and comes 3 seconds after the fight or 5 after leaving, only if the player is still in the group. Inside, the notice is already in the list of the notices. Never in battlegrounds and arenas, where the game makes the group.
- **GBL-25** A note that only this player has (the private list) is in the same box, marked *Only you see this*. It takes the place of today's notice *joined your group*, so nobody is told twice. The other three notices of the private list (whisper, request, roster) do not change and look only at the private list.
- **GBL-26** Like every kind of notice it can be switched off in *Settings, Notices*. It is on.

**As built (M33.3)**, `Data/GuildBlacklistNotices.lua` and `UI/Toast.lua`:

- The group is looked at one second after it changes, two after a loading screen, and when a note comes: a note written while the player is already in the group makes the box too, once.
- Who is in the box is asked again when it is drawn. In a fight or an instance the notice waits in the list; after a `/reload` in the instance it is posted again. The rule of the instance holds also for who lets the other notices out there, and the player's quiet hours hold the box like the rest.
- *Once for each player and group* is `personal.groupTold` in the personal file: the GUID and the name of who was told of, removed when the group ends. It never leaves the computer.
- Several players: the title has the names, each line one player's newest note, three at most.
- **A guildmate makes no box for a shared note, for officers either** ([Q337](SPEC-10-risks-open-questions.md), decided by the owner on 2026-12-21); a private note about one does, as today.
- **With the box switched off** in the Settings, *joined your group* of the private list is back as it was. With the private list's notices off, a player that only the private list has makes no box.
- The entries of the box hold private words, so they are of the session and are never saved in the guild's file. A name or a GUID that the client hides is compared with nothing.

What the game allows: a frame of the addon may show at any time, but Accord keeps quiet in a fight ([SPEC-13 §4](SPEC-13-action-center-notices.md#4-quiet-hours-m94)); inside some instances the game hides names and GUIDs from addons, and what cannot be read is not compared. The list is already on the computer, so nothing is asked of anybody when a group forms. The guild's own group finder needs no mark: only guildmates answer there. The game's finder is not touched.

## 8. Pages and words (Q322, Q324)

- **Guild, Guild blacklist**: a page after *Guild addons*, icon `block` (the same word, the same icon: [ui-icons](ui-icons.md)). Six pages, so the menu of Guild stays without categories ([SPEC-04 §10.1](SPEC-04-ui-guild-tab-shell.md#101-the-pages-of-each-destination)). The table at the left, the open player at the right; in a narrow panel the open player takes the page, with *Back*. Every column sorts, the search finds names, notes and authors.
- **Add** opens the same form on the personal page. `/accord blacklist` does not change; `/accord blacklist guild` opens the guild's page.
- **What I share** (built M33.2; Q336, decided by the owner on 2026-12-21) is the second chip of the guild's page: the own notes, each with the day it ends and an icon (`cancel`, *Take back*; a second click confirms) that stops that one note, also when its private entry is gone. Enter in the form presses *Only for me*: only a click on *Share with the guild* shares. Saving a new entry with *Share with the guild* that the guild refuses (a first name alone, a guildmate, ten notes already...) keeps the entry private and says why in the foot line.
- **Personal, Blacklist**: the column *Shared* has an icon with a tooltip in each row: `share` (*Shared with the guild until 2027-06-18. Click to stop*) or `lock` (*Only you see this. Click to read it again and share it*). The line *It is never sent* goes.
- The member card, the menu of a player and the mark on a request stay as today, for the private list.
- No state is said by colour alone. No new icon: `lock` gets a second meaning in ui-icons (*only you see it*) with the code.

| Where | English text |
|---|---|
| Page, notice | *Guild blacklist* |
| Form | *Share with the guild*, *Only for me*; the line of GBL-08 |
| Guild page | *Notes by guildmates about players outside the guild.* |
| Foot | *9 players, 13 notes. A note goes by itself 180 days after it was written.* |
| Open player, box | *Nobody checked these notes.* |
| Box | *Grimtusk Bloodaxe is in your group* |
| Empty page | *No notes. Add a player to your blacklist and share it with the guild.* |
| Data still coming | *Loading the guild's notes* |
| Officer | *Take off the note of Maren?* *Nobody in the guild sees it any more. Maren reads your reason and your name.* |
| Notice to the author | *Valdris took your note about Orgrund off the guild blacklist: reason* |
| Refusals | *Guildmates are not on this list. Talk to an officer.* *You share 10 notes already. Take one back first.* *The guild's list is full.* *Write the whole name, or add the player from the target.* |

72 new texts in nine languages: 41 with the pages (M33.2), 31 with the box and the officers' part (M33.3).

## 9. The data

### 9.1 One new set

| | |
|---|---|
| Name, number | `bnotes`, **52** (50 and 51 are of the guild events) |
| Shelf | `now`: the box needs it when no page is open. Not inside an instance |
| Id | `<GUID of the author>:<GUID of the listed player>`, or `:~` and a short fingerprint of name and realm while the GUID is not known. It begins with the author, as the engine's rule wants, and two computers of one player cannot give one id to two people |
| A note | `n` name, `r` realm, `g` GUID if known, `w` the text |
| Taken off | `off`, `n`, `w` the officer's reason: in the same record, written by an officer |
| Who writes | the account of the author; an officer only the form *taken off* (`authority`, as `mentor`). A former officer's one needs the confirmation of a present officer, which the engine does by itself |
| Two at the same time | *own*: the newest counts |
| End | 180 days after the last change (`days`) |
| Author left | goes at the leaving (`leaves = 0`, as `quests`) |
| Largest | 512 bytes |

- **The id stays** when a note without a GUID learns it: `g` says it from then on (M33.1). The `|` of a text is written as `/`, so that no text colours or links anything in a reader's window.
- **What was taken off goes with its author too**, as the note would: who left takes the trace of GBL-15 away (M33.1).
- **A change of a shared entry is written in the guild first** (GBL-05); if the guild cannot have it (ten changes in the hour, the player is a guildmate now), the entry does not change either. An entry changed or removed on a character of another guild leaves the note as it is, because nothing goes out unseen: the entry then says that the two texts differ.
- The client refuses what breaks §5 and §6 when writing; when reading it refuses a wrong shape, a wrong owner and unknown fields. The number of notes is **not** a reason to refuse a record: two clients would disagree on which one is the eleventh. A modified client can go over; officers see it and take the notes off.
- *Is it shared?* is asked of the record, not kept in the private list: there is nothing to migrate.
- The set belongs to the new engine alone. With today's sync it does not exist, so there is no summary and no message for it. Its row enters [SPEC-29 annex A](SPEC-29-data-sets.md) with the step that adds it.
- `/accord debug`: counts only. *What I share* lists the own notes. The demo shows invented ones.

### 9.2 What it costs

MEASURED offline on 2026-12-21 (M33.1, `Tests/test_guild_blacklist_traffic.lua`) with the engine's own code, the real rule of the set and 40 clients (`Tests/lib/engine_net.lua`), one seed, 1% of the packets lost. Not in the game. The second column is the estimate of 2026-12-20, from a script of the day with shorter notes.

| | Measured | Estimate | Limit |
|---|---:|---:|---:|
| A note: its text | 170 bytes on average, 199 the longest | 125 to 133; 226 | 512 |
| One note shared or changed, everything counted, for the whole guild | about **1.1 KB** | 0.8 KB | – |
| **An hour with 40 new notes** (far more than real) | 20 B/min for each client, 44 the busiest | 15.6; 28 | 500 |
| At rest, with 100 notes | 1.3 B/min; 1.1 without | no difference | 100 |
| **A login after a week** in which 12 members wrote a note, average of ten | **8.0 KB**; 2.0 with none | 4.7; 0.9 | 10 (ENG-N4) |
| **A newcomer, once**, with a full list of 300 | 67 KB; 11 without notes. In step after 170 s; 65 without | 69; 14 | – |
| Memory, 300 notes: the engine | **0.26 MB** | 0.27 | 1 MB (the rule of stop) |
| the same, shown to the modules and as rows of the page | 0.2 + 0.2 MB, once asked for | – | – |

**The login is nearer to its limit than was estimated.** ENG-N4 is the average of the logins (T30), and that holds: over 27 logins with other seeds the average was 8.0 KB too. One login alone goes from 6 to 11 KB, by how many clients answer the same question: 2 of 37 were over 10. The twelve notes are the hard case, from twelve members with a list to sign each; with none, a login costs what it costs today.

| | Estimate of 2026-12-20 | Limit |
|---|---:|---:|
| Work for each client at a change | one signature, 16 to 20 ms in slices (SPEC-29 §7.1) | 2 ms a frame |

ESTIMATE: 0.1 MB of saved file for 300 notes. 100 members with 10 notes each would be 1,000, but the list stops at about 300.

**Lines of the engine** (limit 12,000): one in `Engine/Sets.lua` and 11 in the table `Store.SETS`, so **12**. With M31.4 the count is 11,942: 58 left, 41 after the 17 of the guild events. The rest is in `Data/` and `UI/`, outside the count: `Data/GuildBlacklist.lua` and about 700 lines still to come.

## 10. Before or after the change-over (Q325)

**Decided: after it. Nothing has to be in the format before M31.4.**

- It is a **new set with a number of its own**. Since M32.1 ([SPEC-29 §9.8](SPEC-29-sync-engine.md#98-a-set-of-a-later-version-m321)) an older client keeps a list that names a set it does not know, takes everything else and asks for the notes at its own update. That rule is in `v1.0.0` itself. Nothing is converted.
- To add it before would save nothing: the numbers from 50 on are treated as *later* sets in any case.
- Nobody could try it before: the new engine is off in every published version, and the notes do not exist on today's sync. It would be one more untried thing on the evening when the whole guild moves.
- The private lists are untouched by the change-over ([SPEC-29 §11.3](SPEC-29-sync-engine.md#113-what-is-not-brought-over)).

Who still has the older version simply sees no notes and no box. The first version that sends notes must know both forms of the record (§9.1): a refused one is remembered for 30 days.

**Release (Q325):** the code right after M31.4, with its switch off; on in `v1.0.0` (it was planned as `v0.32.0`, two weeks after the change-over; the owner's final run of 2026-12-22 has no release before `v1.0.0`). It is small, and it would be the first real use of a new set, before the much larger guild events.

## 11. The ten points of the issue

| Point of the issue | The owner's answer (2026-12-20) | Where | Question |
|---|---|---|---|
| 1 Which entries | a choice for each; the old ones stay private | §2 | Q315 |
| 2 Who sees what | every member, with the author's name | §3 | Q316 |
| 3 Moderation | the author changes and takes back; an officer takes off with a reason; who leaves takes the notes away | §5 | Q317 |
| 4 Several authors | one row, every note, the newest first, no score | §4 | Q318 |
| 5 Identity | GUID, else the whole name; never the first name alone | §4 | Q319 |
| 6 Size and sync | 10 for each player, 300 for the guild, 120 bytes, 180 days | §6, §9 | Q320 |
| 7 The popup | a notice that stays until closed; once for each group; not in combat or instances | §7 | Q321 |
| 8 Personal and guild | two pages, one form, one box; *Blocked players* apart | §1, §8 | Q322 |
| 9 Privacy and wording | a line before the click; no guildmates; nothing more in the backup | §2, §5 | Q323 |
| 10 Interface | in Guild, after *Guild addons*, icon `block`, nine languages | §8 | Q324 |
| – When | after the change-over | §10 | Q325 |

## 12. Tests and acceptance

A test is written before the code it checks, with the number of the requirement in its name.

| File | What it proves |
|---|---|
| `test_guild_blacklist_data` | both forms and their limits; a note in another's name, an officer's form by a member, a note on a guildmate, unknown fields: refused; **after an update nothing old is shared**; stopping, removing, expiring; the backup shares nothing |
| `test_guild_blacklist_sync` | several authors; two computers of one player; a note taken off does not come back from an old file; a former officer; the author leaves and returns; a client that does not know the set gets everything else |
| `test_guild_blacklist_who` | GUID, whole name, rename, an old name taken by another, first name alone: no match; a listed player joins and leaves the guild |
| `test_guild_blacklist_box` | once for each player and group, over a `/reload`; combat, instance, battleground; several players; own and shared notes in one box; unreadable names |
| `test_guild_blacklist_view` | the page, the form, the icons and their tooltips, the officer's part, empty and loading, the narrow panel, the keyboard |
| `test_guild_blacklist_traffic` | the numbers of §9.2, short form |

In the game, with a guildmate and a third character outside the guild:

1. An entry written before the update is still private, and the guildmate does not see it.
2. A note shared by one is on the other's page within three minutes; both authors' notes are in one row.
3. The third character joins the group: one box, once, also after `/reload`; in a dungeon nothing comes until the way out.
4. An officer takes a note off: gone for the guildmate, whose notice says why.
5. The third character joins the guild: members no longer see the row, officers do.

## 13. Not verified

- Nothing of this has run in the game. The numbers of §9.2 come from a simulation; the notes, the network and the seeds are ours.
- Which names and GUIDs the game gives when a group forms, and whether it hides them in some instances of Forever.
- That an officer's *taken off* behaves in the game as in the tests: between simulated clients it stays off, also from old files, after the officer's demotion and for a newcomer (M33.1).
- A note with one word for a name and no GUID can still come from a changed client: it stands alone in the list and is never recognised.
