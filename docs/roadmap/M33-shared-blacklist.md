# M33 — The shared blacklist

> **Approved by the owner on 2026-12-20** (issue [#751](https://github.com/Finland6738/azeroth-accord/issues/751)), with the recommended answers to Q315 to Q325 in [SPEC-10](../specs/SPEC-10-risks-open-questions.md). On 2026-12-21 the owner said to start. **M33.1, M33.2 and M33.3 were built with the switch off; M33.4 turned it on (2026-12-22), and it is on `main` and goes out with `v1.0.0`.**

**Goal:** members share with the guild a short note about a player outside it, and who has that player in the group reads the notes.

Specification: [SPEC-31](../specs/SPEC-31-shared-blacklist.md), with four images. Decision: [ADR 0051](../adr/0051-blacklist-notes-shared-with-the-guild-one-by-one.md).

**Exit criterion:** the five checks of [SPEC-31 §12](../specs/SPEC-31-shared-blacklist.md#12-tests-and-acceptance) pass in the game, and no entry written before the update was ever shared without a click.

## When

- **The code was to start after the change-over of the guild ([M31.4](M31-engine-changeover.md))**; M33.1 was built while M31.4 waited for the owner's checks, and either can land first: it is a new set of the new engine, which older clients keep without reading it (M32.1). It needs nothing in the format of `v1.0.0` ([SPEC-31 §10](../specs/SPEC-31-shared-blacklist.md#10-before-or-after-the-change-over-q325)).
- **Released in `v1.0.0`** (owner, final run of 2026-12-22: no `v0.32.0`; it was planned as `v0.32.0` two weeks after the change-over, Q325). M32, the guild events, comes out in the same release.
- It does not wait for M32 and M32 does not wait for it.

## Budget

| | Planned | Measured (M33.1, 2026-12-21, offline) | Limit |
|---|---:|---:|---|
| Lines that count for the sync | 14 | **12**: 11,942 with M31.4 | 58 left of 12,000; 17 are for the guild events |
| Lines of `Data/` and `UI/` | about 1,100 | `Data/GuildBlacklist.lua` 460; the pages about 800 (M33.2); the box and the officers about 600 (M33.3) | none |
| Texts, in nine languages | about 45 | 72 (41 in M33.2, 31 in M33.3) | – |
| Traffic, an hour with 40 new notes | 16 B/min for each client | **20**, 44 the busiest | 500 |
| One login after a week, 12 new notes | 4.7 KB | **8.0 KB** on average; one alone from 6 to 11 | 10 KB on average (ENG-N4) |
| Memory, a full list | 0.27 MB | **0.26 MB**, and 0.4 more when the page or the box asks | 1 MB |

How they were measured: [SPEC-31 §9.2](../specs/SPEC-31-shared-blacklist.md#92-what-it-costs). **The rule of stop does not apply**, with less room than planned for the login.

**Rule of stop:** if M33.1 measures a login over 10 KB, or more than 1 MB for a full list, the work stops before any page and the owner is asked.

All steps: the switch `guildblacklist` (it needs `personal` and the new engine) was off until M33.4 and is on now.

### M33.1 — The notes
- Branch: `step/m33-1-notes`. Size: medium. Suggested: Opus, high: it is data about people.
- Depends on: M31.4.
- Scope: the set `bnotes` (number 52) with both forms of its record, its rows in `Engine/Sets.lua`, `Store.SETS` and [annex A](../specs/SPEC-29-data-sets.md); sharing and stopping from the private list; who is who; guildmates; ends and limits; the traffic, the login and the memory.
- Done when: [x] `test_guild_blacklist_data`, `test_guild_blacklist_sync`, `test_guild_blacklist_who` and `test_guild_blacklist_traffic` are green; the test *nothing old is shared* is written first.
- Built (2026-12-21): `Data/GuildBlacklist.lua`, called by `Data/Blacklist.lua` when an entry changes, goes or learns a GUID, and by nobody for sharing until M33.2 has its button. For M33.2: the reasons of a refusal (`Share`, `Changed`), an entry whose note has another text (`Note`), a shared entry about a player who has joined cannot be changed until sharing stops, and the text for a first name alone, which is not shared ([Q335](../specs/SPEC-10-risks-open-questions.md), decided 2026-12-21).
- From the game: nothing.

### M33.2 — The two pages
- Branch: `step/m33-2-pages`. Size: medium. Suggested: Sonnet, high.
- Scope: the two buttons of the form and the column *Shared*; the page *Guild blacklist*; *What I share*; the texts in nine languages; the images made again from them.
- Done when: [x] `test_guild_blacklist_view` is green, also in the narrow panel and with the tabs at the top.
- Built (2026-12-21): the two buttons and the column *Shared* in `UI/Blacklist.lua`; the page *Guild blacklist* (`UI/GuildBlacklist.lua`, order 71, after *Guild addons*) with *What I share* as its second chip; `/accord blacklist guild`; 41 texts in nine languages; the images `blacklist-guild` and `blacklist-share` drawn again from the real texts. All of it only while the switch is on. The box and the officers' part (*Take off*, *In the guild now*, *Taken off*) are M33.3. Q336, two small things, was decided by the owner on 2026-12-21: both stay as built.
- From the game: how it looks.

### M33.3 — The box, and the officers
- Branch: `step/m33-3-box`. Size: medium. Suggested: Opus, medium.
- Scope: the box in `UI/Toast.lua`, its rules of time and place, own and shared notes together; taking off with a reason, *Taken off*, *In the guild now*, the notices, the icon in *Applications*.
- Done when: [x] `test_guild_blacklist_box` and the officers' part of `test_guild_blacklist_view` are green.
- Built (2026-12-21): `Data/GuildBlacklistNotices.lua` (the box and the two notices), a `box` flag for a kind in `Data/Notify.lua`, the wider box in `UI/Toast.lua`, the form *Take off*, the chips *In the guild now* and *Taken off* in `UI/GuildBlacklist.lua`, the icon in *Applications*. No line of the engine or of `Net/`. The images `blacklist-popup` and `blacklist-officers` drawn again from the real texts. [Q337](../specs/SPEC-10-risks-open-questions.md), one small thing, was decided by the owner on 2026-12-21: no box for a listed player who is in the guild now, for anybody, as built.
- Added the same day, asked by the owner: the **ready reasons** in the form (SPEC-31 GBL-08a), a drop-down of eighteen facts for who has no time to write. It works in the private list too, with the switch off.
- From the game: what a group gives to read when it forms.

### M33.4 — Release
- Branch: `step/m33-4-release`. Size: small. Suggested: Sonnet, medium.
- Scope: the switch on; wiki, checklist, news; SPEC-23 §2.7 and ADR 0036 brought into line with ADR 0051.
- Done when: [ ] the five checks pass in the game; [ ] the owner releases it and closes #751.
- Built (2026-12-22), in the owner's final run to `v1.0.0` (no `v0.32.0`, no tag, no version bump): the switch `guildblacklist` is on in `Core/Features.lua`; the tests that assumed it off now say so (`test_blacklist` keeps the private notice with the switch off, `test_locales` lists the new page); no line of `Engine/` or `Net/`, so the sync stays at **11,990** of 12,000 (recounted); the wiki page [Guild blacklist](../wiki/Guild-Blacklist.md), the sidebar, *Personal*, *Commands* and *Interface tour*; the checklist [M33](../checklists/M33-shared-blacklist.md) with the five checks of SPEC-31 §12; SPEC-23 §2.7 and ADR 0036 carry a note that ADR 0051 replaces them for the sharing of entries. **No release news**: the pending set is full ([Q355](../specs/SPEC-10-risks-open-questions.md)).
- The two boxes of *Done when* stay open: the five checks pass in the game (after `v1.0.0`, the owner with a guildmate), and the owner releases it and closes #751.
- From the game: a guildmate and a character outside the guild.
