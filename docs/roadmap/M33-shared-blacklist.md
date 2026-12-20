# M33 — The shared blacklist

> **Proposed on 2026-12-20, waiting for the owner** (issue [#751](https://github.com/Finland6738/azeroth-accord/issues/751), questions Q315 to Q325 in [SPEC-10](../specs/SPEC-10-risks-open-questions.md)). No code before their word.

**Goal:** members share with the guild a short note about a player outside it, and who has that player in the group reads the notes.

Specification: [SPEC-31](../specs/SPEC-31-shared-blacklist.md), with four images. Decision: [ADR 0051](../adr/0051-blacklist-notes-shared-with-the-guild-one-by-one.md) (*Proposed*).

**Exit criterion:** the five checks of [SPEC-31 §12](../specs/SPEC-31-shared-blacklist.md#12-tests-and-acceptance) pass in the game, and no entry written before the update was ever shared without a click.

## When

- **The code starts after the change-over of the guild ([M31.4](M31-engine-changeover.md))**: it is a new set of the new engine, which older clients keep without reading it (M32.1). It needs nothing in the format of `v0.31.0` ([SPEC-31 §10](../specs/SPEC-31-shared-blacklist.md#10-before-or-after-the-change-over-q325)).
- **Released as `v0.32.0`, before `v1.0.0`**, two weeks after the change-over if it went well (Q325). The number of a milestone and that of its version differ here: M32, the guild events, comes out after `v1.0.0`.
- It does not wait for M32 and M32 does not wait for it.

## Budget

| | Planned | Limit |
|---|---:|---|
| Lines that count for the sync | 14 | 84 left of 12,000; 17 are for the guild events |
| Lines of `Data/` and `UI/` | about 1,100 | none |
| Texts, in nine languages | about 45 | – |
| Traffic, an hour with 40 new notes | 16 B/min for each client | 500 |
| One login after a week | 4.7 KB | 10 KB |
| Memory, a full list | 0.27 MB | – |

**Rule of stop:** if M33.1 measures a login over 10 KB, or more than 1 MB for a full list, the work stops before any page and the owner is asked.

All steps: the switch `guildblacklist` (it needs `personal` and the new engine) stays off until M33.4.

### M33.1 — The notes
- Branch: `step/m33-1-notes`. Size: medium. Suggested: Opus, high: it is data about people.
- Depends on: M31.4, and the owner's approval.
- Scope: the set `bnotes` (number 52) with both forms of its record, its rows in `Engine/Sets.lua`, `Store.SETS` and [annex A](../specs/SPEC-29-data-sets.md); sharing and stopping from the private list; who is who; guildmates; ends and limits; the traffic, the login and the memory.
- Done when: [ ] `test_guild_blacklist_data`, `test_guild_blacklist_sync`, `test_guild_blacklist_who` and `test_guild_blacklist_traffic` are green; the test *nothing old is shared* is written first.
- From the game: nothing.

### M33.2 — The two pages
- Branch: `step/m33-2-pages`. Size: medium. Suggested: Sonnet, high.
- Scope: the two buttons of the form and the column *Shared*; the page *Guild blacklist*; *What I share*; the texts in nine languages; the images made again from them.
- Done when: [ ] `test_guild_blacklist_view` is green, also in the narrow panel and with the tabs at the top.
- From the game: how it looks.

### M33.3 — The box, and the officers
- Branch: `step/m33-3-box`. Size: medium. Suggested: Opus, medium.
- Scope: the box in `UI/Toast.lua`, its rules of time and place, own and shared notes together; taking off with a reason, *Taken off*, *In the guild now*, the notices, the icon in *Applications*.
- Done when: [ ] `test_guild_blacklist_box` and the officers' part of `test_guild_blacklist_view` are green.
- From the game: what a group gives to read when it forms.

### M33.4 — Release
- Branch: `step/m33-4-release`. Size: small. Suggested: Sonnet, medium.
- Scope: the switch on; wiki, checklist, news; SPEC-23 §2.7 and ADR 0036 brought into line with ADR 0051.
- Done when: [ ] the five checks pass in the game; [ ] the owner releases it and closes #751.
- From the game: a guildmate and a character outside the guild.
