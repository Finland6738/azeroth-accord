# Development roadmap

One file per milestone; each file lists the **development steps** of that milestone. A step is one branch and one pull request, shipped automatically with `tools/ship_step.py` when its checks are green ([ADR 0012](../adr/0012-git-flow-and-automated-shipping.md)). The short overview is in [ROADMAP.md](../../ROADMAP.md); the behaviour every step implements is in the [specification](../specs/README.md).

| Milestone | File | Goal | Steps | Needs the real client |
|---|---|---|---|---|
| **M0** | [M0-spike.md](M0-spike.md) | Answer the open technical questions in the real client | 8 | yes, the whole milestone |
| **M1** | [M1-foundations.md](M1-foundations.md) | Addon skeleton, tests, Compat, data store, transport, sync, the Accord tab | 9 | final check |
| **M2** | [M2-roster.md](M2-roster.md) | Extended roster, alts, member card, contacts, co-play recording | 7 | final check |
| **M3** | [M3-professions.md](M3-professions.md) | Recipes per member, "who can craft", craft requests | 6 | final check |
| **M4** | [M4-reputation.md](M4-reputation.md) | Likes, social index, group map, suggested teammates | 7 | final check |
| **M5** | [M5-guild-bank.md](M5-guild-bank.md) | Bank snapshots, logs, donations, requests | 7 | final check |
| **M6** | [M6-release.md](M6-release.md) | Settings, Italian, polish, diagnostics, packaging, images, the ecosystem look of FDCP, About and credits, Italian wiki, v0.6.0 | 17 | release checklist |
| **M7** | [M7-data-trust.md](M7-data-trust.md) | Provenance, guild of alts outside the guild, demo, backup, "what I share", hardening | 8 | final check |
| **M8** | [M8-officer-tools.md](M8-officer-tools.md) | Roster timeline, inactivity, cleanup wizard, manual-ops queue, notes, export, bank requests from the bank with a tip | 8 | final check |
| **M9** | [M9-action-center.md](M9-action-center.md) | Action Center, notifications, quiet hours, login digest; guild-only group finder; Guild addons table | 10 | final check |
| **M10** | [M10-calendar-raids.md](M10-calendar-raids.md) | Season roster, sign-ups on the game calendar, Raid-Helper events from Discord, composition, availability, rallies; raid and loot addons detected, one source per datum | 10 | final check |
| **M11** | [M11-loot-handbook.md](M11-loot-handbook.md) | Guild handbook pages; loot system and addon documented, detected in the guild, FDCP read through its API | 8 | final check |
| **M12** | [M12-recruitment.md](M12-recruitment.md) | Recruitment, trials, onboarding, mentors; the Material 3 rules applied to the interface (ADR 0027) | 9 | final check |
| **M13** | [M13-economy.md](M13-economy.md) | Craft orders, materials, shopping list, wishlist, buy and sell board, goals; interface rules (Material Symbols icons, navigation rail, sortable tables) | 11 | final check |
| **M14** | [M14-board-polls.md](M14-board-polls.md) | Board, MOTD history, polls, kudos | 6 | final check |
| **M15** | [M15-community.md](M15-community.md) | Opt-in community features and guild builds | 8 | final check |
| **M16** | [M16-quests.md](M16-quests.md) | Guild quests: the quests in every guild character's log, who has each one | 6 | final check |
| **M17** | [M17-professions.md](M17-professions.md) | Professions assistant: a 1–300 route computed by Accord, owned/needed materials, a tracker with Create; gathering and Forever skills | 7 | final check |
| **M18** | [M18-group-finder.md](M18-group-finder.md) | Guild group finder, simple like the game's: groups on the left, Create group on the right, request and answer with messages and notices, automatic size (5/10/20/40/Flex); v0.18.0 | 6 | final check and full release check |
| **M18 extra** | [M18-builds.md](M18-builds.md) | Builds destination: talent trees like the game's, gear sets, stat priorities and guides per class, spec and content (Raid, PvP, Questing); Wowhead link import; before M19.2 | 8 (M18.7–M18.14) | final check; `v0.18.1` |
| **M19** | [M19-personal.md](M19-personal.md) | Personal: all the account's characters in one place, search and item tooltips, cooldowns, mail, lockouts and resets, reputations, currencies, quests; item level shared; v0.19.0 | 7 | final check; `v0.19.0` |
| **M19 extra** | [M19-personal-extra.md](M19-personal-extra.md) | Personal extra: play partners and their graph, a private blacklist, gold and time played over time, a character diary, a to-do list with reminders; after M20.5, before M20.6 (owner, 2026-12-01) | 8 (M19.8–M19.15) | final check; `v0.19.1` (with the M20.1–M20.5 code, switch `discovery` off) |
| **M20** | [M20-guild-discovery.md](M20-guild-discovery.md) | Guild discovery for players without a guild: right-click a player, the guild's public profile, Discover and Discovered guilds; v0.20.0 | 6 | final check; `v0.20.0` |
| **M21** | [M21-guild-security.md](M21-guild-security.md) | Guild security for officers: an alt and spy detector from sessions, levels per online hour, zones, group time, guild chat count, alternation and raid time; a 0–100 score with a light, manual labels, compact aggregates; v0.21.0 | 6 | final check; `v0.21.0` |
| **M22** | [M22-guild-applications.md](M22-guild-applications.md) | Guild applications: one with a message per player and guild, the officers' table with Whisper, Invite, Reply; v0.22.0 | 4 | final check; `v0.22.0` |
| **M23** | [M23-languages.md](M23-languages.md) | Nine interface languages (English default), the game's language or a choice in Settings, font fallback for Cyrillic, Korean and Chinese; v0.23.0 | 7 | final check; `v0.23.0` |
| **M24** | [M24-realm-guild-catalogue.md](M24-realm-guild-catalogue.md) | Realm guild catalogue by proximity: guildless players' clients ask on their own when they meet a member of a guild that opted in, once a day per guild, no channel; *Find a guild*; v0.24.0 | 7 | final check; `v0.24.0` (pre-release, 2026-12-06); `v1.0.0` moved after M25 (owner, 2026-12-07) |
| **M25** | [M25-sync-v2.md](M25-sync-v2.md) | Sync v2 (SPEC-28): any member transports, vouched 128-bit fingerprints, three sync levels, frame-capped executor, protocol v2 without v1 compatibility; v0.25.0 | 9 + side step | final check; `v0.25.0`; replaced by M26–M31 |
| **M26** | [M26-engine-foundations.md](M26-engine-foundations.md) | New sync engine: rules and measures. The specification and the ADR of a new sync engine that replaces M25: versions that never change, lists signed by each computer, any member carries, conflicts kept, deletions that last; the facts it needs measured in the game with commands inside Accord (owner, 2026-12-13: a new engine instead of more corrections of M25, every member's data signed) | 6 | two or three evenings of measures |
| **M27** | [M27-engine-data.md](M27-engine-data.md) | New sync engine: the data. Versions, signed lists, validity, deletions, conflicts, the saved file; no network, no game | 7 | no |
| **M28** | [M28-engine-guild-keys.md](M28-engine-guild-keys.md) | New sync engine: guild, keys and rights. The guild as a state and not a reading, one picture of the roster, keys of members and officers, former officers' changes | 6 | an evening, two accounts |
| **M29** | [M29-engine-exchange.md](M29-engine-exchange.md) | New sync engine: discovery and transfer. A short beacon, exact requests, transfers that resume, officers' channel, limits against floods | 6 | no |
| **M30** | [M30-engine-addon.md](M30-engine-addon.md) | New sync engine: the addon on top of it. The modules and pages of today on the new engine; conflicts, waiting and missing data shown | 6 | the pages |
| **M31** | [M31-engine-changeover.md](M31-engine-changeover.md) | New sync engine: the change-over. The guild starts from zero and one officer brings over only the handbook, the guild page and the blocked players; both engines side by side on the owner's clients, the change-over of the whole guild, M25 removed; before it a lighter engine (M31.7) and a guild that changes its name (M31.8) | 8 | yes; the change-over needs the owner's word |
| **M32** | [M32-guild-events.md](M32-guild-events.md) | **Approved (2026-12-20); M32.1 to M32.7a and M32.8 done, switch off.** Guild events: sign-ups by character, line-up, attendance, warnings (SPEC-30, issue [#710](https://github.com/Finland6738/azeroth-accord/issues/710)); in two releases after `v1.0.0`; the code only after M31.4 | 12 | two accounts, then the guild |
| **M33** | [M33-shared-blacklist.md](M33-shared-blacklist.md) | **Approved (2026-12-20); M33.1 to M33.3 built, off.** The shared blacklist: notes about players outside the guild, shared one by one, and a box when one of them is in the group (SPEC-31, issue [#751](https://github.com/Finland6738/azeroth-accord/issues/751)); after M31.4, released in `v1.0.0` (no `v0.32.0`) | 4 | a guildmate and a character outside the guild |
| **M34** | [M34-25-languages.md](M34-25-languages.md) | **25 interface languages** (issue #665, owner option (a), the very last work): M34.1 plan and framework done, M34.2 `zhTW`, M34.3 `ukUA`, M34.4 `elGR`, M34.5 `viVN`, M34.6 `idID` and M34.7 `jaJP` and M34.8 `plPL` and M34.9 `csCZ` and M34.10 `roRO` and M34.11 `huHU` and M34.12 `trTR` and M34.13 `nlNL` and M34.14 `svSE` and M34.15 `daDK` and M34.16 `nbNO` and M34.17 `fiFI` done, one step per new language (`zhTW`, `ukUA`, `elGR`, `viVN`, `idID`, `jaJP`, `plPL`, `csCZ`, `roRO`, `huHU`, `trTR`, `nlNL`, `svSE`, `daDK`, `nbNO`, `fiFI`), then the layout pass, wiki, checklist and the rule of 25 tables (M34.18 done); no release of its own, it ends in `v1.0.0` | 18 | 25 tables at 100%; the rule of 25 tables |
| **M35** | [M35-auction-house.md](M35-auction-house.md) | **Specified, the sharing approved (2026-12-26).** The *Auction house* page of Economy: a copy of the game's Browse Auctions window from what the player reads at the open house, split Alliance / Neutral / Horde, shared with the guild (SPEC-32, ADR 0055, issue [#880](https://github.com/Finland6738/azeroth-accord/issues/880)); after `v1.0.0`, built now in steps with the switch off | 9 | a guildmate, the three houses |
| **M36** | [M36-code-structure.md](M36-code-structure.md) | **Asked by the owner (2026-12-27); all three steps done, the evening in the game open.** The structure of the code: data without the interface, each data set in its module. Nothing changes for the player, no version of its own. | 3 | an evening with the next version |
| **M37** | [M37-observers.md](M37-observers.md) | **Asked by the owner (2026-12-27); done, not released.** Observers: how many players saw each minute played together and each deposit, as counts in `/accord debug`; time together counts what a second account confirms; a bank deposit counts when two accounts saw it, or an officer; and the texts that say it (M37.4). | 4 | the counts of a real guild |
| **M38** | [M38-azeroth-lib.md](M38-azeroth-lib.md) | **In progress: all the code is written (M38.1 to M38.5), nothing of it was tried in the game or is in a release. Next: the interface kit, the tests, one session in the game, then the release ([the order](M38-azeroth-lib.md)).** The shared library `azeroth-lib`: *Comm* for the long messages, then *Jobs* inside the Executor; the other six modules stay out ([ADR 0061](../adr/0061-comm-then-jobs-of-azeroth-lib.md)). Nothing changes for the player. | 5 | one session, one client |
| **M39** | [M39-pages-on-request-security.md](M39-pages-on-request-security.md) | **Written, both steps; six of their test files pass, the others were not run; not tried in the game, not in a release.** A client asks only for the pages that its player opens, the officers' clients keep everything, and what security needs never stops ([ADR 0062](../adr/0062-pages-on-request-officers-keep-everything-security-never-stops.md)). | 2 | the same session as M38, one client |
| **M40** | [M40-role-icons.md](M40-role-icons.md) | **Asked by the owner (2026-12-31); M40.1 written, not tried in the game.** The role icon of a member comes from the talents, one or two icons, and the public note is no longer read for it. | 1 | the [checklist](../checklists/M40.md) in the game |
| **M41** | [M41-names-of-players.md](M41-names-of-players.md) | **M41.1 and M41.2 written, not tried in the game.** Every form of a player's name is read as `Name Surname` and shown so; then one form in the saved files. | 2 | the [checklist](../checklists/M41.md) in the game |
| **M42** | [M42-pages-by-rank.md](M42-pages-by-rank.md) | **Proposed (2027-01-01), no code before the owner's yes.** Pages by rank: the Guild Master chooses which pages of Accord each guild rank sees ([SPEC-34](../specs/SPEC-34-pages-by-rank.md), [ADR 0066](../adr/0066-pages-by-rank-hide-only-written-by-the-guild-master.md)). It only hides; it keeps no secret. | 4 | the Guild Master and a member |
| **M43** | [M43-the-kit.md](M43-the-kit.md) | **M43.1 done, M43.2 in part; the rest planned, not started: the owner opens it.** The common base `azeroth-kit`: fetched and checked, not loaded and not in the package; then tools, look and widgets made again with it ([ADR 0067](../adr/0067-the-kit-enters-fetched-not-loaded-and-not-shipped.md)). | 15 | every page, the settings kept, the memory |
| **M44** | [M44-structure-after-the-kit.md](M44-structure-after-the-kit.md) | **Planned, not started: after M38 and M43, when the owner opens it.** The structure of the code that stays ours: a check of the layers, the large files in parts, the choice about modules loaded on demand. | 7 | each page opened once, and the memory read |
| — | [V2-backlog.md](V2-backlog.md) | Where the first ideas went, what is not planned, what stays out | — | — |

**Releases.** The first is `v0.8.0` (2026-11-25), covering M1 to M8, tagged before the in-game checks by the owner's decision; `v0.1.0` to `v0.7.0` are not tagged. From M9 on, `v0.<N>.0` follows each completed milestone, with the unfinished pieces of later ones hidden ([RELEASING](../RELEASING.md)). M10 is complete in code (its switch is on since M10.10, in-game check pending); M11 is complete in code (its switch `raid` is on since M11.8, in-game check pending); M12 is complete in code (its switch `recruit` is on since M12.9, in-game check pending); M13 is complete in code (its switch `econ` is on since M13.11; the auctions of M13.10, switch `auctions`, came after M14, in `v0.15.0`; in-game check pending); M14 is complete in code (its switch `bulletin` is on since M14.6, in-game check pending); M15 is complete in code (its switch `community` is on since M15.8, in-game check pending); M16 is complete in code (its switch `quests` is on since M16.6, in-game check pending); M17 is complete in code (its switch `professions` is on since M17.7, in-game check pending); M18 is complete in code (its switch `groupfinder` is on since M18.6, in-game check pending); its extra, the Builds destination, is complete in code (its switch `buildkit` is on since M18.14, in-game check pending) and came with `v0.18.1` (2026-12-01); M19 is complete in code (its switch `personal` is on since M19.7, in-game check pending) and came with `v0.19.0` (2026-12-01); the Personal extra (M19.8–M19.15) is complete in code and came with `v0.19.1` (2026-12-01), in-game check pending ([checklist](../checklists/M19-extra.md)), together with the M20.1–M20.5 code (switch `discovery` off); M20 is complete in code (its switch `discovery` is on since M20.6, in-game check pending, [checklist](../checklists/M20.md)) and came with `v0.20.0` (2026-12-01). M21 is complete in code (its switch `security` is on since M21.6, in-game check pending, [checklist](../checklists/M21.md)) and came with `v0.21.0` (2026-12-01). M22 is complete in code (its switch `applications` is on since M22.4, in-game check pending, [checklist](../checklists/M22.md)) and came with `v0.22.0` (2026-12-02). M23 is complete in code (nine languages, in-game check pending, [checklist](../checklists/M23.md)) and came with `v0.23.0` (2026-12-02). M24 is complete in code (its switch `catalog` is on since M24.7, in-game check pending, [checklist](../checklists/M24.md)); `v0.24.0` was published as a pre-release on 2026-12-06, before that check, and `v0.24.1`, its first fix release, on the same day.
## Order and dependencies

```mermaid
flowchart LR
  M0[M0 Spike] --> M1[M1 Foundations] --> M2[M2 Roster] --> M3[M3 Professions] --> M4[M4 Reputation] --> M5[M5 Guild bank] --> M6[M6 Release]
  M6 --> M7[M7 Data trust] --> M8[M8 Officer tools] --> M9[M9 Action Center] --> M10[M10 Calendar and raids] --> M11[M11 Loot and handbook]
  M11 --> M12[M12 Recruitment] --> M13[M13 Economy] --> M14[M14 Board and polls] --> M15[M15 Community] --> M16[M16 Quests] --> M17[M17 Professions] --> M18[M18 Group finder] --> M18X[M18 extra Builds] --> M19[M19 Personal] --> M20A[M20.1–M20.5 Guild discovery, switch off] --> M19X[M19 extra Personal, v0.19.1] --> M20[M20.6 Guild discovery release] --> M21[M21 Guild security] --> M22[M22 Applications] --> M23[M23 Languages] --> M24[M24 Realm guild catalogue] --> M25[M25 Sync v2] --> M26[M26 Rules and measures] --> M27[M27 Data] --> M28[M28 Guild, keys, rights] --> M29[M29 Discovery and transfer] --> M30[M30 The addon] --> M31[M31 Change-over] --> V1[v1.0.0]
  V1 --> M32[M32 Guild events]
  M31 -.-> M33[M33 Shared blacklist]
  M33 -.-> M34[M34 25 languages, the last work]
  V1 -.-> M35[M35 Auction house, after v1.0.0]
  V1 -.-> M36[M36 Structure of the code]
  V1 -.-> M37[M37 Observers]
  V1 -.-> M38[M38 azeroth-lib]
  M38 -.-> M39[M39 Pages on request, security]
  V1 -.-> M40[M40 Role icons from the talents]
  V1 -.-> M41[M41 The names of players]
  V1 -.-> M42[M42 Pages by rank]
  V1 -.-> M43[M43 The kit]
  M38 -.-> M43
  M43 -.-> M44[M44 The structure of the code]
```

Every milestone ends with its in-game check and its version, `v0.N.0`; fixes raise the last number; `v1.0.0` follows M31 (owner, 2026-12-13; it was after M25: owner, 2026-11-30; renumbered 2026-12-01; M24 added 2026-12-04; M25 added 2026-12-07; [ADR 0020](../adr/0020-one-version-per-milestone.md)). M26 to M31 were added on 2026-12-13: one new sync engine in six milestones; it stays off until `v1.0.0`. Each milestone from M7 on opens with a step that writes its specification in `docs/specs/` (SPEC-11 to SPEC-22), in Italian, before any code.

M0 can change the plan: each check names the specs and ADRs it may revise. M1 may start on the specification's assumptions while the owner runs the probe; M0.8 then revises what the results contradict.

## How a step is written

```
### M<N>.<k> — Title
- Branch:      step/m<N>-<k>-<short-name>
- Depends on:  previous steps
- Spec:        the sections it implements
- Scope:       what it creates or changes
- Done when:   acceptance criteria (checkboxes)
- Tests:       offline tests that must exist and pass
- Docs:        what to update in the same pull request
- Real client: what only the game can confirm (listed in the PR as "not verified")
```

## Definition of done (every step)

- [ ] The acceptance criteria of the step are met.
- [ ] `python -I -X utf8 tools/check_docs.py` and the tests of the touched files (`python -X utf8 Tests/run_tests.py test_<file>`) pass locally. The whole suite is optional: the owner is asked ([ADR 0012](../adr/0012-git-flow-and-automated-shipping.md), point 12).
- [ ] `CHANGELOG.md` ("Unreleased"), the affected specs and ADRs, both READMEs when features or status change, and `docs/wiki/` for anything a user can see are updated in the same pull request.
- [ ] The pull request lists what was **not** verified in the real client.
- [ ] No personal data; every new API is checked against the Forever dump and guarded by Compat.
- [ ] The step's checkboxes in its milestone file are ticked in the same pull request.
