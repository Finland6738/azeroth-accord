# M16 — Guild quests

**Goal:** a **Quest** tab. It lists the quests active in the quest logs of every guild character, online and offline, with one row per quest. Each row shows the quest's ideal level range and who has it. The owner asked for it on 2026-11-26 and answered the design questions the same day (below). After M16 comes [M17](M17-professions.md), the professions assistant, and then `v1.0.0` ([ADR 0020](../adr/0020-one-version-per-milestone.md), update of 2026-11-27).

**Switched off until complete.** Everything of M16 ships behind a new switch `quests` in `AzerothAccord/Core/Features.lua`. The last step turns it on.

**Exit criterion:** in game, a quest accepted by a member appears in another member's **Quest** tab, with that character in its panel. When the member completes or abandons it, it disappears from the tab. A character who logs out stays listed with the quests in their log.

## Owner's decisions (2026-11-26)

- **The list.**
  - One row per quest ID, with the quest's name and level, and its **ideal range**: the quest level ±2, shown as "Lv 24, ideal 22–26".
  - Icons for **elite** quests and for the **group size** the game suggests.
  - The count column counts **characters**, and the list is sorted by it by default.
- **Colours.** Accord uses its own table, not the game's, with d = the player's level minus the quest's level:

  | d | Colour |
  |---|---|
  | above +6 | gray |
  | +3 to +6 | green |
  | 0 to +2 | green |
  | −1, −2 | yellow |
  | −3, −4 | orange |
  | −5 and below | red (the character is too low) |

  The owner did not name +3 to +6; it is read as green. The table is one constant.
- **Which quests.**
  - In: daily quests and quests ready to turn in, which are marked.
  - Out: the log's headers and hidden or internal quests.
  - An optional filter hides the quests that are gray for the player.
- **The panel on the right**, like the member card. It has one row per character that has the quest:
  - name, level, class, online or offline, and the zone if online;
  - "ready to turn in", and the age of the data;
  - **Whisper** and **Invite** buttons.

  Objective progress (5/8) comes later, not in M16.
- **Filters:**
  - search by name;
  - grouping by zone, as in the game's quest log;
  - only online, only quests I have too, elite or group, and suited to my level.
- **Privacy.**
  - Sharing is **on by default** for everybody. It has an off switch in Settings and in *What I share*, and switching it off withdraws what was shared.
  - **Everybody sees every name.**
- **Always in sync.**
  - Accepting, completing or abandoning a quest is sent at once, and completed quests disappear.
  - Every client relays the records, so offline characters stay visible. A log cannot change while its character is offline, so the record stays accurate.
  - A character who leaves the guild disappears.
- **Titles.**
  - English by default, with a switch to Italian.
  - The titles come from an English and Italian table included in Accord, built from an open database whose licence is compatible with GPL-3. Its source and licence are proposed to the owner in M16.1, before use.
  - A quest missing from the table shows the title the client knows, or else the sender's.
  - *Update 2026-11-28 (owner):* the source is **QuestieDB Forever** (GPL-3), already used by OneForAll. Parts that come from Wowhead are left out. Whether it has Italian titles is not checked yet: M16.1 checks it, and if they are missing, it proposes an alternative to the owner as a SPEC-10 question.
  - *Update 2026-11-29 (owner, SPEC-10 Q79):* "I would prefer to get it from the game if you can not use questie, but we are not gonna force people to download it, so our addon must work without other addons." QuestieDB's licence is not clean (M16.1), so there is **no title table**: the titles come **only from the game**, in the client's language. The order is the client's own title (`C_QuestLog.GetTitleForQuestID` or the quest log), then the title the sender put in their record, then "Quest #id". Nothing of QuestieDB goes into Accord, and Accord needs no other addon. This replaces the two points above.
- Only characters whose players have Accord are known. A member without it is never shown as missing.

## M16.1 — Specification
- Branch: `step/m16-1-spec`
- Scope: write a new SPEC-20 ("Missioni della gilda"), in Italian. It covers:
  - the data set: one record per character with its quests (id, level, suggested group, elite, daily, ready to turn in, zone header), its size limit, when it goes out, and the relay that keeps offline characters;
  - the traffic in the shared budget of SPEC-09 §7, measured in the simulator;
  - the `C_QuestLog` calls checked against the Forever API dump, with what the client cannot give: a quest's minimum level is not in the dump;
  - the colour table and the ideal range;
  - the view, the panel and the filters;
  - the share switch and *What I share*;
  - the title table: its source, its licence and its size. The source and licence go to the owner as a SPEC-10 question before M16.3.
  - New SPEC-10 questions for what is still open.
- Done when:
  - [x] SPEC-20 is linked from the spec index; the title source is an open SPEC-10 question or answered; `tools/check_docs.py` passes.

  Done in [SPEC-20](../specs/SPEC-20-guild-quests.md) (2026-11-29). QuestieDB has **no Italian titles** (nine locales, none Italian), and its licence is GPL-3 only for part of its content: the title source and licence are SPEC-10 Q79 (open, needed before M16.3), the Italian titles Q80 (proposal: the client's own title when the game runs in Italian). The quest's minimum level is not in the API dump.

## M16.2 — Quest log data
- Branch: `step/m16-2-quest-data`
- Spec: SPEC-20
- Scope:
  - read the character's own quest log (headers, hidden and internal quests left out);
  - publish its record when the log changes and after login;
  - relay the records of others, and remove the character when it leaves the guild;
  - honour the share switch, with a `del` record when it is switched off.
- Done when:
  - [x] A completed or abandoned quest leaves the record at the next publication, and a forged record for another account's character is refused.

  Done in `Data/QuestLog.lua` (2026-11-29), switch `quests` still off. The record also carries the client's title of every quest (`t`), the fallback of the Q79 answer. Measured: `qsb` has **4 blocks**, because with 6 the 1000-author `BHELLO` was 645 B and with 4 it is 637 B (limit 640). A full record of 35 quests is 5641 B in the size estimate, so `maxBytes` is 6144. Not checked in the real client.

## M16.3 — Titles from the game
- Branch: `step/m16-3-titles`
- Spec: SPEC-20 §6; the owner's answer to Q79 (2026-11-29)
- Scope:
  - the title shown for a quest: the client's own (from the quest log, else `C_QuestLog.GetTitleForQuestID`, asking `RequestLoadQuestByID` for a quest the client does not know, at most 20 a minute and once per id per session, only for the rows shown), then the sender's title (`t` of the record), then "Quest #id";
  - no tool and no bundled table, nothing from QuestieDB, no other addon.
  - The English/Italian switch is **dropped**: without a table Accord only has the client's language, so the switch would change nothing. An Italian client shows Italian titles (Q80).
- Done when:
  - [x] A quest the client does not know still shows a title (the sender's, else "Quest #id"), and it shows the client's own once the game loads it.

  Done in `Data/QuestTitle.lua` (2026-11-29), switch `quests` still off. The view of M16.4 tells it which rows it shows (`QuestTitle:Rows`), which is what the requests to the game follow. Not checked in the real client (R33).

## M16.4 — Quest view
- Branch: `step/m16-4-quest-view`
- Spec: SPEC-20; SPEC-04
- Scope:
  - the **Quest** tab and `/accord quests`;
  - one row per quest, with the name, the level, the ideal range, the colour, the elite and group icons, the count of characters, and the "ready to turn in" mark;
  - the filters, the search and the grouping by zone.
- Done when:
  - [x] Two characters with the same quest make one row counting 2; the colour follows the table for the player's level.

  Done in `Data/Quests.lua` and `UI/Quests.lua` (2026-11-29), switch `quests` still off. The marks use icons already in the atlas (crown, group, refresh), so no restart for a new texture. The page leaves a hook for the panel of M16.5 (`QuestsView:SetPanel`): until it is there a click on a row does nothing. Not checked in the real client.

## M16.5 — Holders panel
- Branch: `step/m16-5-holders`
- Spec: SPEC-20
- Scope:
  - the panel on the right with one row per character, as in the owner's decisions;
  - **Whisper** and **Invite**;
  - **Find a group for this quest**, which opens the guild group finder of M9 with the kind *quest* and the quest's name filled in.
- Done when:
  - [x] Offline characters show the age of their data; Invite is offered only for online characters.

  Done in `UI/QuestHolders.lua` (2026-11-29), switch `quests` still off. *Find a group for this quest* uses `GroupsView:Compose`, which fills the form of a new listing and posts nothing, also over an open listing. Not checked in the real client.

## M16.6 — In-game check and `v0.16.0`
- Branch: `step/m16-6-release`
- Scope:
  - `docs/checklists/M16.md`, and the switch `quests` turned on;
  - the wiki and both READMEs up to date.

  The full release check, the full tests and `v1.0.0` moved to M17.7, then to M18.7 (2026-11-27), then to M18.6 (2026-11-30), then to M22.7 (2026-11-30), then to M23.7 (2026-12-01).
- Done when:
  - [x] The checklist exists.
  - [ ] The in-game checks pass and the owner tags `v0.16.0`.
  - *Released (2026-11-29):* `v0.16.0` was tagged before the in-game checks, under the owner's standing approval for milestone tags (ADR 0020 update of 2026-11-25), and without waiting for the full tests and CI (ADR 0012 point 9), after the traffic fix of PR #227. Full quest logs are not yet measured in the simulator. This box stays open until the checks pass.

  Done in code (2026-11-29): [the M16 checklist](../checklists/M16.md); the switch `quests` is on in `Core/Features.lua`; README and wiki describe M16 as part of `v0.16.0`. The in-game checks are the owner's; they are not run.
