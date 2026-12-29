# M31 — New sync engine: the change-over

**Goal:** the guild moves to the new engine in one day, **from zero**, without touching the old files. The plan and its common rules are in [M26](M26-engine-foundations.md).

**Decided by the owner on 2026-12-15** (it replaces decision 5 of 2026-12-13): one officer brings over, once, only the handbook, the guild page (profile and logo) and the blocked players, as new versions signed by them. No importer, no old data of absent authors ([SPEC-29 §11](../specs/SPEC-29-sync-engine.md#11-the-change-over-from-zero)).

**Exit criterion:** the owner's guild uses the new engine with no lost record, no deleted record back and no slow frame caused by the sync. Since the owner's final run (2026-12-22) there is no `v0.31.0` and no 30 days before the code of M25 goes: both are on `main`, and the change-over is published in `v1.0.0`; the checks in the game come after it.

**What is not brought over** ([SPEC-29 §11.3](../specs/SPEC-29-sync-engine.md#113-what-is-not-brought-over) has the whole list):

- *Lost:* likes received, co-play, the applications that were answered, the roster's timeline, officers' notes, trials, security weeks and labels, the history of the guild message, the guild's firsts, polls and their results, bingo, quiz, Secret Santa, the older part of the bank's log.
- *Set again by the officers:* who writes the handbook and the news, raid and loot sources, pinned addons, the community choices, the switch of the realm catalogue, builds, goals, news, the calendar and the season.
- *Set again by each member:* wish lists, mentor offers, answers to events, season entries.
- *Comes back by itself:* characters, contacts, addons, quest logs, statistics, usual hours; recipes when a profession window is opened; the bank's tabs at the next visit.

**What each guild has to do before the day:**

- close or finish: bank requests, crafting orders, board posts, **auctions with bids**, polls, applications that wait for an answer;
- note down: the raid events that are coming and who answered, trials and absences that are running, officers' notes worth keeping, the season's roster, builds;
- block the declined players who must never apply again: the blocked players are brought over, the declines are not;
- every active officer has a key that the Guild Master's page *Officers' keys* shows as confirmed (since M31.0 the key is made in the game; `tools/officer-key.html` is optional).

## M31.0 — Keys made in the game, for officers too
- Branch: `step/m31-0-officer-keys`
- Depends on: M30.6
- Decided by the owner on 2026-12-16 ([SPEC-10 Q292](../specs/SPEC-10-risks-open-questions.md)); it replaces the decision of 2026-12-11 (officers' keys made outside the game).
- Scope ([SPEC-29 §10.3](../specs/SPEC-29-sync-engine.md#103-keys)): an officer's own key made in the addon, on the page *Key*: one button and some seconds of mouse movement while a bar fills; it counts for an officer's changes (the refusal of M30.4 goes); the confirmation stays the Guild Master's client or two officers' clients; `tools/officer-key.html` and pasting stay optional. The BattleTag mixed into the seed (no protection against anybody: it is public). No key twice in the guild, for officers and members: a new key equal to one known on another player's character is made again from new readings, five tries, then a plain message; looked at again when another player's character announces the own key; equal keys counted for B-K in `/accord debug`. The check at login that the file belongs to the player (a fingerprint of the BattleTag), with one window and *Start again* for a copied file, which empties exactly the listed tables after a confirmation. The Guild Master's page *Officers' keys*: who has a key, which are confirmed, who was not heard yet, and *Take it back* with a confirmation. With the engine off nothing of it runs or shows.
- Done when:
  - [x] Tests for each point, with the engine on and off (`Tests/test_engine_keymaking.lua`, and the real signatures in `Tests/test_engine_keys.lua`); a late or a changed BattleTag never brings the window and never deletes. `Engine/` grows by no line (8,539, [SPEC-29 §7.2](../specs/SPEC-29-sync-engine.md#72-simpler-measured)).
  - [ ] In the game: the rows of [the checklist of M30](../checklists/M30.md) marked **[key step]**.
- Open: how random the game's readings are (B-K, 50 logins, the owner's measure). If B-K fails, officers make their keys outside the game again.
- Suggested: Opus, high.

## M31.1 — The copy of the three things
- Branch: `step/m31-1-copy`
- Depends on: M30.6, M31.0
- Scope: a page for officers: a preview that says what would be written (pages, profile, logo, blocked players), then one click. New versions signed by that officer; what is here already is not written over; the default pages that were deleted stay deleted. The memories of this computer that speak of old data are put back once ([SPEC-29 §11.4](../specs/SPEC-29-sync-engine.md#114-what-this-computer-remembers-of-the-old-data)): likes given, kudos waiting, polls voted, read marks, what was told, the `base` of a draft.
- **Not the declined applications** (owner, 2026-12-16, [SPEC-10 Q290](../specs/SPEC-10-risks-open-questions.md)): the guild forgets them. The applicant's own computer still refuses a second application.
- Done when:
  - [x] The checks of [SPEC-29 §12.3](../specs/SPEC-29-sync-engine.md#123-checks-of-the-change-over) are green. Twice gives the same. A cut at any point goes on at the next start. The old files are identical byte by byte.
  - [x] False records added by hand to a file never show the name of somebody who did not write them.
  - [ ] In the game: tried in M31.3, on a **copy** of the real file.
- Tests: new `Tests/test_engine_changeover.lua` (8 tests, with the engine on and off).
- Built (2026-12-19): the page *Bring over* of Settings (`UI/Changeover.lua`) and the copy (`Data/Changeover.lua`), outside `Engine/`, which grows by no line (8,539; 11,850 with everything counted, [SPEC-29 §7.2](../specs/SPEC-29-sync-engine.md#72-simpler-measured)). Choices of the step, written in [SPEC-29 §11](../specs/SPEC-29-sync-engine.md#11-the-change-over-from-zero): a deleted default page stays deleted through the record `seeded` (the engine writes no mark that names nothing); a block has no reason, so the name and the account token go; of `econ` only what was seen goes, and of the book of the notices all but *New versions*; a cut goes on by itself at the next start of the same key (`copy` in the vault of the guild).
- Suggested: Opus, high.

## M31.2 — Dropped
It was *Old data of absent authors*: officers confirming old records for 30 days. Dropped on 2026-12-15 with the decision above; the number is not used again.

## M31.3 — Side by side on the owner's clients
- Branch: `step/m31-3-side-by-side` (the code), `docs/m31-3-…` (the result of the seven days)
- Depends on: M31.1
- Scope: the development switch runs both engines on the owner's two clients only: M25 decides, the new one listens and computes, a daily report says where they differ. The copy of M31.1 is tried there on a **copy** of the real file. No preview of an import: there is none.
- Done when:
  - [x] The code: the mode, the mirror of what this client writes, the comparison and the daily report (`Tests/test_engine_side.lua`, `Tests/test_engine_side_report.lua`, 14 tests).
  - [ ] In the game: the copy of M31.1 tried on a copy of the real file ([the checklist, §5](../checklists/M31-side-by-side.md#5-try-bring-over-on-a-copy-of-the-real-file-once-about-30-minutes)).
  - [ ] Seven days with every difference explained; the limits of time, memory and file hold in the game.
- Built (2026-12-19): `AzerothAccordVaultDB.run = "side"` in a development copy, switched by `/accord measure side on | off`; `Data/SideBySide.lua`, outside the count; `Engine/` grows by 10 lines (8,549; 11,860 with everything counted, [SPEC-29 §7.2](../specs/SPEC-29-sync-engine.md#72-simpler-measured)). How it works and what each difference is called: [SPEC-29 §11.5](../specs/SPEC-29-sync-engine.md#115-the-change-over-and-the-way-back). The owner's steps: [the checklist](../checklists/M31-side-by-side.md).
- Real client: the seven days and the try of the copy.
- Suggested: Opus, medium.

## M31.7 — A lighter engine, before the change-over
- Branch: `step/m31-7-lighter-engine`
- Depends on: M31.3 (the code). It comes before M31.4: who changes over gets this one.
- Asked by the owner on 2026-12-20, from the list of what is worse than today's sync ([annex C §7](../specs/SPEC-29-m30-report.md#7-where-the-new-engine-is-worse)).
- Scope: the stutter and the wait at a login, the memory, the three traffic limits missed. Nothing of today's sync changes.
- Done when:
  - [x] Every number has its before, its after and its limit ([annex C §9](../specs/SPEC-29-m30-report.md#9-after-m317-2026-12-20)): the stutter gone, the wait from 19 to 7 s, the long recipe list inside its limit. **Still missed, accepted by the owner on 2026-12-20:** the memory, 1.5 times today's; the first exchange of the gear sets, 666 B/min on three seeds against 620. The limits do not change, and no more tuning is done before M31.4. (On 2026-12-29 the owner raised the 620 to 670: [SPEC-10 Q115](../specs/SPEC-10-risks-open-questions.md).)
  - [x] A test that keeps them: `Tests/test_engine_weight.lua`. `Engine/` 8,581 lines, 11,892 with everything counted ([SPEC-29 §7.2](../specs/SPEC-29-sync-engine.md#72-simpler-measured)).
  - [ ] In the game: the line *first data* and the slowest steps of `/accord debug`, with the engine side by side ([the checklist of M31.3](../checklists/M31-side-by-side.md)).
- Suggested: Opus, high.

## M31.8 — A guild that changes its name
- Branch: `step/m31-8-guild-rename`
- Depends on: M31.1. It comes before M31.4: afterwards the guild's data would have to be signed again.
- Asked by the owner on 2026-12-20 (the list of what comes before M31.4); ENG-R8 of SPEC-29.
- Scope ([SPEC-29 §10.2](../specs/SPEC-29-sync-engine.md#102-the-guild)): the engine knows the guild by the number that the game's server gives it, in its file and in every signature, and no longer by its name. A rename, its refund or two in a row change nothing; another guild with the same name is another guild. The modules' own data of the guild follow the new name. No statement of the Guild Master, no button, no new message. Nothing of today's sync changes.
- Done when:
  - [x] `Tests/test_engine_rename.lua` and the new cases of `Tests/test_engine_guild.lua`: clients with the old and the new name at once, one away since before, a new member, a `/reload` and a crash in the middle, a late number, who leaves, another guild with the old name, a modified client.
  - [x] `Engine/` 8,605 lines, 11,916 with everything counted ([SPEC-29 §7.2](../specs/SPEC-29-sync-engine.md#72-simpler-measured)).
  - [ ] In the game, **before M31.4**: two members read the same number ([the checklist, §1](../checklists/M31-side-by-side.md#1-before-you-begin)). At a real rename, if one ever comes: the number stays.
- Suggested: Opus, high.

## M31.4 — Change-over, `v1.0.0`
- Branch: `step/m31-4-changeover`
- Depends on: M31.3 **and the owner's word, given for this step alone**
- Scope: the new engine on for everybody; clients of M25 see the notice of a newer version that they already have; checklist, wiki, release notes: *the whole guild updates together, and starts from zero*. The checklist has what to close and what to note down before the day (above), which officers still have no confirmed key (the Guild Master's page *Officers' keys*), and the order of the first evening: officers first, then the copy of M31.1, then everybody. Written way back: the previous version finds its own file as it was on that day; what was written with the new engine is lost going back.
- Done when:
  - [ ] The owner has a copy of the `SavedVariables` folders, the day is chosen, the guild is told.
  - [ ] Two members of the guild read the same number (M31.8).
  - [ ] Full tests and CI green; `docs/checklists/M31.md` run on two accounts.
  - [x] On `main` (2026-12-22, PR #804), in the owner's final run to `v1.0.0`: no tag and no release of its own, and the three gates above stay open, because the owner's checks in the game come after `v1.0.0` (owner, 2026-12-22). `Engine/` 8,612 lines, 11,961 of 12,000 with everything counted, M32 and M33 included ([SPEC-29 §7.2](../specs/SPEC-29-sync-engine.md#72-simpler-measured)).
- Built (2026-12-21; on `main` since 2026-12-22): the engine on in every copy (`Live.AUTO`; `"side"` only in a development copy; off only with a vault file of a newer Accord); M25's clients told by the header `3|UPGRADE|` on their prefix, sent by `Net/Upgrade.lua` ([SPEC-29 §11.5](../specs/SPEC-29-sync-engine.md#115-the-change-over-and-the-way-back)); [the checklist](../checklists/M31.md) with the gates in order; the wiki ([Bringing the old data over](../wiki/Bringing-Over.md), [Installation](../wiki/Installation.md), FAQ). The engine's handler of addon messages no longer compares a value that the game hides (left by #802). The change-over is the first of the five pieces of the news of `1.0.0` (the owner's answer of 2026-12-21, [SPEC-10 Q334](../specs/SPEC-10-risks-open-questions.md)). Not done as planned, by the owner's choice: the seven days of M31.3; the 5 *really different* records of 2026-12-20 were not looked into. `Engine/` 8,610 lines, 11,942 with everything counted, M33.1 included ([SPEC-29 §7.2](../specs/SPEC-29-sync-engine.md#72-simpler-measured)). Still for after M31.4: the AceComm bundled with the addon (#802).
- Suggested: Opus, high.

## M31.5 — M25 goes
- Branch: `step/m31-5-remove-m25`
- Depends on: 30 days after M31.4 without serious reports. **Not waited for:** the owner's final run to `v1.0.0` (2026-12-22) puts this step right after M31.4, with no wait and no release of its own.
- Scope: the code of `Net/` that nothing uses, its tests and the development switch; SPEC-28 marked as replaced, SPEC-02, SPEC-03, SPEC-07 and SPEC-11 brought into line. The old saved file stays on the players' computers until the owner decides otherwise.
- Done when:
  - [x] The sync is at most 12,000 lines with everything counted ([SPEC-29 §7.2](../specs/SPEC-29-sync-engine.md#72-simpler-measured): `Engine/`, the signatures, `Executor`, `Transport`, `Codec`, what is left of `Net/Store.lua`), and no file of `Engine/` is over 600. `Net/Transport.lua` (1,516) stays as it is: the messages between two players and those of players without a guild use it. **11,999** on 2026-12-22: `Engine/` 8,591 (longest file 567), the signatures 720, `Executor` 385, `Transport` 1,516, `Codec` 201, `Store.SETS` 478 and the door of the facade 108. The rest of `Net/Store.lua` (666 lines) and `Net/Sync.lua` (143) are outside the count, with the reason, in [SPEC-29 §7.2](../specs/SPEC-29-sync-engine.md#72-simpler-measured); with them 12,808 ([SPEC-10 Q353](../specs/SPEC-10-risks-open-questions.md)). **11,990** after M32.7b (2026-12-22): `Store.SETS` 469 without the set `raidev`; with the two files outside the count 12,799.
- Built (2026-12-22, on `main` without a tag): `Net/Manifest.lua`, `Net/Vouch.lua` and `Data/SideBySide.lua` removed; `Net/Sync.lua` from 3,751 lines to 143, the pause that the engine asks and what the modules get when the engine does not run; `Net/Store.lua` without the carried records, the summary kinds and the rev of NET-01, and its table without the 49 lines of fields that only M25 read; the side by side mode and the development switch `run` gone (`Live.Mode()` is `"on"` unless the vault file is a newer Accord's); `/accord sync reset` gone ([SPEC-10 Q354](../specs/SPEC-10-risks-open-questions.md)); the engine no longer switches off the signal to M25's clients when it starts, so that it really goes out (a leftover of M30.1 that kept `Upgrade.AUTO` off). The tests: the seven files of M25's sync and the two of the side by side removed, and every other test on the engine (the harness had kept them on M25 by default); what became of each is in [annex B](../specs/SPEC-29-tests-of-m25.md). The old saved files (`AzerothAccordDB`, `AzerothAccordSyncDB`) stay on the players' computers, untouched. Not tried in the game; the full suite and CI not waited for.
- Suggested: Sonnet, high.

## M31.6 — `v1.0.0`
- Branch: `chore/m31-6-release-1`
- Depends on: M31.5, decision 7
- Scope: the full release check of SPEC-09 and the tag, on the owner's word.
- Done when:
  - [ ] The release checklist is complete.
- Built (2026-12-23), in the owner's final run: the changelog promoted to `[1.0.0]` with a *Read first* that says the whole guild must update together (the new engine talks on `AzAccord3`, `Codec.PROTO` stays 2 and the old prefix `AzAccord2` is only heard header-only: `v0.30.0` and older exchange nothing with it), that nothing was checked in the real client and that the 16 new languages are first translations; the entry `1.0.0` of the news kept, with the second sentence of *Availability has moved* removed from the 25 tables (the page *Events* of *Raid* is gone and the *Raid* tab is hidden); the README, the wiki *Home*, the `v1.0.0` row of [RELEASING](../RELEASING.md), [the CurseForge text](../releases/curseforge-v1.0.0.md) and a note in [the release check](../checklists/release.md). The switches of `Core/Features.lua` are all on except `memberRecipes` (owner, 2026-11-27); no roadmap file asks for another one off. The tag is set by the coordinator once CI is green on the merge commit.
- **The box above stays open:** the owner's in-game run (the release check, [M31](../checklists/M31.md), [M32](../checklists/M32-guild-events.md), [M33](../checklists/M33-shared-blacklist.md) and [M34](../checklists/M34.md)) comes **after** `v1.0.0` and is theirs; it is ticked when they have run it.
