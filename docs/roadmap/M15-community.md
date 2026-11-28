# M15 — Community and fun

**Goal:** opt-in community features:
- rare sightings;
- the guild's legacy;
- bingo and bounties;
- quizzes;
- Secret Santa;
- a library of **guild builds**: talent builds per class, spec and context, chosen by the officers (owner, 2026-11-28).

Help requests, first planned here, are a listing type of the guild group finder in M9.6 (2026-11-24). No gambling and no gold stakes. Each feature can be switched off by the guild and by the player. After M15 comes [M16](M16-quests.md), the guild quests the owner added on 2026-11-26, and then `v1.0.0`.

**Exit criterion:** in game, a rare sighting reaches only members who opted in, a weekly bingo card ticks itself from game events, and a member copies an officer's raid build for their class and opens it in OneForAll.

## Owner's decisions (2026-11-28): guild builds

The owner asked for them after an analysis of OneForAll, a WoW Forever addon under GPL-3 like Accord, whose talent planner keeps presets and imports build codes.
- **Contexts.** Each context (raid, dungeon, levelling, battlegrounds) has a list of builds per class and spec, each with a note.
- **Officers write them,** creating and editing builds as they do the handbook pages (M11.4).
- **The same build code as the others.** A build is copied as a code in the format of OneForAll, talentsforever.com and wowforevertalents.com (one digit per talent, its rank, in a fixed order), so it opens in each of them. It is small, so it costs little to sync.
- **Only if it is legal, else an alternative.** A code format is a fact, not a work, so using it is allowed. The shape of the trees (rows, columns, ranks, prerequisites) comes from one of two sources:
  - the talentsforever data (CC BY 4.0, compatible with GPL-3, credited in About);
  - OneForAll's `TalentData.lua` (GPL-3, credited).

  M15.1 checks the licence of the chosen source. If neither holds, the alternative is to read the trees from the client at runtime (`C_Traits`, `C_ClassTalents`) and ship no table.
- **Accord never applies talents by itself.** It shows the build and copies its code; the player picks the talents in the game.
- **No links to websites**, as in M17: the code is copied, the address of a site is never shown.

### M15.1 — Specification
- Branch: `step/m15-1-spec`
- Scope: write a new SPEC-19 ("Comunità"), in Italian. It says, for each feature, what it sends, who receives it, and its switch. For the guild builds it also covers:
  - the build record and who writes it;
  - the code format and its compatibility with OneForAll and the two sites;
  - the source and the licence of the tree shapes, or the runtime alternative;
  - the view.
- Done when:
  - [ ] SPEC-19 is linked from the spec index; `tools/check_docs.py` passes.

### M15.2 — Rare sightings
- Branch: `step/m15-2-rares`
- Spec: SPEC-19
- Scope: share a rare or elite seen, with the zone name and the time. No coordinates.
- Done when:
  - [ ] No position beyond the zone name is ever sent.

### M15.3 — Guild legacy
- Branch: `step/m15-3-legacy`
- Spec: SPEC-19
- Scope: a timeline of the guild's firsts and achievements, from the game's events and from officers' entries.
- Done when:
  - [ ] The same achievement seen by many clients is one entry.

### M15.4 — Bingo and bounties
- Branch: `step/m15-4-bingo`
- Spec: SPEC-19
- Scope: weekly cards of goals that tick themselves from game events, and bounties set by officers. Rewards are only recognition.
- Done when:
  - [ ] No gold or item is ever staked or moved by the addon.

### M15.5 — Quiz and Secret Santa
- Branch: `step/m15-5-quiz-santa`
- Spec: SPEC-19
- Scope:
  - guild quizzes run by an officer, answered by whisper;
  - a Secret Santa draw among opted-in members.
- Done when:
  - [ ] Only the drawn giver learns their recipient; the draw cannot be repeated to fish for a name.

### M15.6 — Guild builds: data
- Branch: `step/m15-6-builds-data`
- Spec: SPEC-19
- Scope:
  - the builds data set: class, spec, context, the code and a note, written only by officers (as the handbook pages);
  - its own sync summary kind, never `"extra"`;
  - the code read and written in the format of OneForAll and the two sites;
  - the tree shapes from the approved source, built by a tool in `tools/` with its licence in the credits, or read from the client.
- Done when:
  - [ ] A code exported by Accord imports in OneForAll's format and back, unchanged; a member cannot write a build.

### M15.7 — Guild builds: view
- Branch: `step/m15-7-builds-view`
- Spec: SPEC-19; ui-style §9
- Scope:
  - a page in the **Community** destination: filter chips for the context, the class and the spec, one row per build with its note;
  - the tree drawn read-only, with the client's own icons and tooltips;
  - *Copy code*, and for officers *New build*, *Edit* and *Remove*;
  - nothing applies talents, and no website is linked.
- Done when:
  - [ ] A member sees the raid builds for their class first and copies one; Accord never changes a talent.

### M15.8 — In-game check and `v0.15.0`
- Branch: `step/m15-8-release`
- Scope:
  - `docs/checklists/M15.md`;
  - the wiki and both READMEs up to date.

  The full release check and `v1.0.0` moved to M16.6 (2026-11-26), then to M17.7 and M18.7 (2026-11-27).
- Done when:
  - [ ] The checklist exists.
  - [ ] The in-game checks pass and the owner tags `v0.15.0`.
