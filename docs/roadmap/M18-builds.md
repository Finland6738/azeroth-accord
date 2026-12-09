# M18 extra — Builds: talent trees, equipment, stats and guides

**Goal:** a **Builds** destination in the navigation rail where the officers publish, for every class and spec and for each content (**Raid**, **PvP**, **Questing**):
- the **talent build**, drawn like the game's own talent window;
- a recommended **gear set**;
- the **stat priority**;
- **guides** written in Accord.

The members read them, copy the talent code and see which recommended items they already have.

The owner asked for it on 2026-11-30, with a picture of a talent calculator: a class list on the left, the three trees side by side with their art, ranks such as `5/5`, arrows between talents, and a bar with Level, Available, Spent and Remaining points. The pages and their Material Symbols icons are the owner's: **Builds** `build`, **Talent trees** `park`, **Equipment** `apparel`, **Stats** `analytics`, **Guides** `school`.

It grows out of the guild builds of M15.6–M15.7 ([SPEC-19 §8](../specs/SPEC-19-community.md#8-the-guild-builds-m156m157)). Those are today one page of Community: a sortable list with a narrow side sheet, where the tree does not look like the game's.

**When.** "Subito, come extra di M18, prima di M19" (owner, 2026-11-30). The steps continue M18's numbering (M18.7–M18.14) and run **before M19.2**. M19.1 is already on `main` behind the switch `personal`, which stays off. The release at the end is asked of the owner (proposal `v0.18.1`; [ADR 0020](../adr/0020-one-version-per-milestone.md): any tag other than a milestone's is asked first). `v1.0.0` stays after M22.

## Owner's decisions (2026-11-30)

1. **A destination of its own**, *Builds* (`build`), with five pages as tabs ([ui-style §9.11](../specs/ui-style.md#911-navigazione-due-livelli-proprietario-2026-11-27): a new destination needs the owner's consent, and this is the owner's request). The builds page leaves Community. Proposed place: after Community, before Personal (SPEC-10 Q111).
2. **Contents: Raid, PvP, Questing.** *Dungeons* is no longer offered. The builds already written for `dungeon` keep their record, because `ctx` cannot change (BLD-03) and older clients reject an unknown value. They stay readable under a *Dungeons* chip that shows only while such builds exist (SPEC-10 Q112). *Questing* is the `level` context of M15.
3. **Guides are texts written in Accord by the officers**, like the handbook pages: headings and paragraphs, per class, spec (or all specs) and content. They contain no links: nothing in the addon points to a website, except the feedback page.
4. **Import a Wowhead talent-calculator link.** An officer pastes a link of the Wowhead talent calculator for WoW Forever, for example `https://www.wowhead.com/forever/talent-calc/druid/…`. Accord reads the class and the ranks from it and makes the build, saved as Accord's own code (`ACB1`).
   - The link is **never stored, shown or opened**. Accord cannot open a website anyway.
   - The format is not documented, so it is read from example links whose build the owner checks on the site (SPEC-10 Q113, R45).
   - The game's own export string is **not** part of this milestone (SPEC-10 Q114).
5. **Officers write** builds, gear sets, stat priorities and guides, with the authority of the handbook (as BLD-01 of M15). Members read, copy and compare.

## Rules kept from M15 and the project

- **Accord never changes a talent and never equips an item.** The calls of [SPEC-19 §8.6](../specs/SPEC-19-community.md#86-accord-does-not-apply-talents) stay forbidden, and so do `EquipItemByName`, `C_EquipmentSet.UseEquipmentSet` and the other equip calls.
  - One change for M18.7 to decide: `C_ClassTalents.InitializeViewLoadout` prepares the game's *view* configuration, which is the way the game shows another class's tree. It does not touch the character's talents.
  - It could give the trees of the **other classes** (R29). M18.7 decides whether to move it from the forbidden list to the allowed one, and M18.14 checks it in the game.
- **No game art, names or texts are shipped.** The following are read from the client at run time:
  - talent names, icons and tooltips (`C_Traits`, `C_Spell`, `GameTooltip:SetSpellByID`);
  - the background art of each tree (the `background` of `C_SpecializationInfo.GetSpecializationInfo(…, classID)`, or the tree's `uiTextureKit`);
  - class icons, item names, qualities, icons and tooltips (`C_Item.GetItemInfo`, `C_Item.RequestLoadItemDataByID`, `GameTooltip:SetItemByID`);
  - stat names (the client's own global strings).
  
  So everything follows the client's language (M23).
- **Item records hold IDs only**, never names or links.
- **No copied guides, lists or priorities from websites or other addons.** The officers write their own (COM-09: other addons are inspiration only, never read or used).
- **Traffic within [SPEC-09 §7](../specs/SPEC-09-quality-release.md#7-budget-di-traffico-condiviso-m10).** Talent builds stay in the `builds` set, so `v0.15`–`v0.18` clients keep seeing them. Gear sets, stat priorities and guides go into **one new set** with a summary of its own, under the guild switch `builds`. It is one set, not three, because the `BHELLO` of 1000 authors was already 617 B of 640 in M15.6. They are delivered like the handbook pages (one `GUILD` answer for everyone waiting for the same author) if the first exchange exceeds the caps.
- **Switched off until complete.** A new switch in `Core/Features.lua` (proposed `buildkit`) hides the destination. While it is off, the M15 page stays in Community exactly as today. M18.14 turns it on.

**Exit criterion:** in game:
- a member opens **Builds → Talent trees** on their class and *Raid*, and sees the officers' build drawn like the game's window, with the tree art, ranks and arrows from the client, and the four point counts;
- an officer imports a Wowhead link, and the same talents appear;
- on **Equipment**, the member sees the recommended items with the game's tooltips and a mark on the ones they have;
- **Stats** and **Guides** show what the officers wrote;
- a `v0.18.0` client in the same guild keeps receiving the talent builds and nothing else.

## M18.7 — Specification
- Branch: `step/m18-7-builds-spec`
- Scope:
  - write a new spec ("Build"), in Italian, linked from the spec index, and an ADR for the destination and the new set. It covers:
    - the destination, its five pages, the class list and the chips;
    - what each page reads from the client;
    - the records (fields, `maxBytes`, limits per class, spec and content, and per guild), the authority and the conflict rules;
    - the import of a Wowhead link, from example links the owner checks;
    - the compatibility with M15 and with `v0.18` clients;
    - the summary kind and its author key, the traffic estimate, and what is never sent;
    - `InitializeViewLoadout` (allowed or not);
    - the SPEC-10 questions still open;
  - update SPEC-19 §8 (what moves to the new spec), ui-style §9.11 (the tenth destination and its icons) and SPEC-10;
  - a design preview of the *Talent trees* and *Equipment* pages with `tools/make_mockups.py` (original art, invented data, [ADR 0019](../adr/0019-design-previews-original-art-invented-data.md)).
- Done when:
  - [x] The spec is linked from the spec index and answers each point above; the previews are generated and pass `tools/check_docs.py`. ([SPEC-24](../specs/SPEC-24-builds.md), [ADR 0034](../adr/0034-builds-destination-talent-builds-stay-kit-in-one-new-set.md))

## M18.8 — The destination and the talent trees
- Branch: `step/m18-8-talent-trees`
- Scope:
  - the **Builds** destination (`build`) behind the new switch, with its five tabs (empty pages say what is coming);
  - the M15 *Builds* page and `/accord builds` move here; `Config.VIEWS` keeps the old ids working;
  - the **class list** on the left for every page (the class icons from the client), a menu in the narrow guild panel;
  - the **content** chips (Raid, PvP, Questing, and Dungeons only while old builds exist) and the **spec** chips;
  - opening on the player's class, *Raid* and their spec when it has something;
  - the **Talent trees** page, read only:
    - the three trees side by side with the client's background art;
    - the client's talent icons and the rank `n/m` in each cell, the prerequisite arrows, the game's tooltip with *In this build: rank n/m*;
    - the bar Level, Available, Spent, Remaining;
    - a build menu when a spec has more than one build;
    - *Copy code* and *Open a code* as in M15;
  - the trees of the other classes, through the view configuration if M18.7 allows it, and a test that proves no talent call of §8.6 is made.
- Done when:
  - [x] A member sees the raid build of their class drawn with the four counts and copies its code; the test fakes show no forbidden call; with the switch off the M15 page is unchanged. (`Tests/test_builds_destination.lua`; not checked in the real game, M18.14)

## M18.9 — Talent editor and Wowhead import
- Branch: `step/m18-9-talent-editor`
- Scope:
  - officers: *New* and *Edit* open the tree in edit mode: a click adds a rank, a right click removes one;
  - the game's rules are applied while clicking: 5 points per row in the same tree before the next row, and the required talent at its maximum;
  - the level for a Questing build (10–60, Available = level − 9);
  - title, note, content and spec;
  - *Use my talents* and pasting an `ACB1` code stay;
  - **Import from Wowhead**: paste a Wowhead talent-calculator link for WoW Forever, read its class and ranks into an `ACB1` build, show what could not be read, and never keep the link;
  - fixtures from the owner's example links, with the ranks the site shows.
- Done when:
  - [x] The owner's example link imports to the talents the site shows, for at least two classes; a damaged or other-game link says why; a member has no edit buttons. (`Tests/test_talent_editor.lua`, `Tests/test_wowhead_link.lua`; the owner's druid link reads to 36/0/15 by the reading of SPEC-24 §6.1, but the ranks the site shows and a second class's link wait for the owner, SPEC-10 Q113; not checked in the real game, M18.14)

## M18.10 — Equipment
- Branch: `step/m18-10-equipment`
- Scope:
  - the **new set** (proposed `buildkit`, own summary `bk` / `bkb`) with its first record kind, the **gear set**: class, spec, content, title, note, and for each slot one item ID, up to two alternatives and a short officer's note (where to get it);
  - officers only, and the limits of M18.7;
  - the **Equipment** page: the slots in two columns like the character window, each item with the client's icon, name in its quality colour and tooltip (loaded on demand, with a placeholder until the client has it);
  - officers put an item with **Shift+click on its link** (bags, chat, loot) or by its ID;
  - members see **"you have it"**: equipped, or in the bags, bank or mail of a character of the account, from the inventory of M13.4, on this computer only;
  - traffic measured in the simulator, with the first exchange and the `BHELLO` of 1000 authors (limit 640 B);
  - a `v0.18` client ignores the set and keeps its summaries.
- Done when:
  - [x] An officer's gear set reaches a member with the game's tooltips and the right "you have it" marks; a `v0.18` client receives nothing of the new set; the traffic stays within SPEC-09 §7. (`Tests/test_buildkit.lua`, `Tests/test_inventory.lua`; the BHELLO of 1000 authors is 661 B with `bkb`, within the 720 B of Q117; typical use (27 sets): 9.8 B/min of kit messages, busiest client 2279 B/min, within the caps; the worst case of 81 full sets goes over them (130 B/min, busiest 4732 B/min) and is asked of the owner in SPEC-10 Q115; not checked in the real game, M18.14)

## M18.11 — Stats
- Branch: `step/m18-11-stats`
- Scope:
  - the **stat priority** record in the same set: an ordered list of stats from a fixed list of keys, named with the client's own strings;
  - between two stats the relation `>`, `≥` or `=`;
  - on each row a short limit or note ("up to 9%");
  - the **Stats** page, and the officers' editor (move up, move down, add, remove).
- Done when:
  - [x] A priority written by an officer shows in the same order with the same relations on another client, with the stat names in that client's language. (`Tests/test_stats.lua`, `Tests/test_buildkit.lua`; a full priority is 794 B of 1024; typical use (27 sets and 27 priorities): 18.8 B/min of kit messages, average 579 B/min, busiest 2134 B/min, within the first-exchange caps; the worst case of 81 full sets and 81 full priorities stays over them (91 B/min, busiest 4384 B/min), SPEC-10 Q115; the game's stat strings are not in the API dump and not checked in the real game, M18.14)

## M18.12 — Guides
- Branch: `step/m18-12-guides`
- Scope:
  - the **guide** record in the same set: title, class, spec or all specs, content, and the text in the handbook's format (headings, paragraphs, lists; the cleaning of SPEC-15 §4.4; no links);
  - the size and the number per guild from M18.7;
  - the **Guides** page: the list on the left, the reader on the right, and the officers' editor of the handbook (conflicts, *Save over it*).
- Done when:
  - [x] An officer's guide reaches a member and reads the same; a link pasted in the text is refused; a member cannot write one. (`Tests/test_guides.lua`, `Tests/test_buildkit.lua`; guides are delivered **on demand** (SPEC-24 §7.7, SPEC-10 Q123): with them in the GUILD waves the typical first exchange went over the caps (avg 627 B/min, busiest 4245); on demand, the typical use (27 sets, 27 priorities, 15 guides, one player in five opening Guides) is 28.1 B/min of kit messages (18.6 waves, 9.5 guides), avg 594, busiest 2544, within the caps; the worst case (81 + 81 + 40 guides) stays over them (164.6 B/min, busiest 5381, Q115); a full guide is 3244 B of 4096; not checked in the real game, M18.14)

## M18.13 — The Builds page, notices, demo and wiki
- Branch: `step/m18-13-builds-page`
- Scope:
  - the **Builds** page: for the class and content chosen, one card per spec with its build (points), gear set ("you have 9 of 17"), the first stats and the guides, each opening its page;
  - a notice for a new build, set or guide for the player's class (the M15 notice `builds.new` widened);
  - *What I share* for officers;
  - demo data for every page;
  - `/accord debug` counts;
  - the wiki page **Guild-Builds** and its Italian twin rewritten for the destination, with the previews.
- Done when:
  - [x] The overview card of a spec links to its four pages; the demo fills every page; the wiki pair passes `tools/check_docs.py`. (`Tests/test_builds_overview.lua`, `Tests/test_builds_destination.lua`, `Tests/test_ui_m3.lua`; the notices are a module of their own, `buildkit`, chat and toast by default; the demo's items are game item numbers the client names; not checked in the real game, M18.14)

## M18.14 — Check
- Branch: `step/m18-14-check`
- Scope:
  - the in-game checklist `docs/checklists/M18-builds.md`. It checks:
    - the trees of the own class and of the others, their art, icons and tooltips;
    - the four point counts;
    - the editor and the Wowhead import;
    - item tooltips and "you have it";
    - the stat names in the client's language;
    - guides;
    - a `v0.18.0` client in the guild;
    - that no talent or item is ever changed;
  - the switch turned on;
  - the release asked of the owner (proposal `v0.18.1`).
- Done when:
  - [x] The checklist is written and linked; the switch is on; the destination shows for a member. ([docs/checklists/M18-builds.md](../checklists/M18-builds.md), linked from the READMEs, `ROADMAP.md` and the wiki page *Guild builds*; `buildkit = true` in `Core/Features.lua`; `Tests/test_features.lua` "the switch of the Builds destination, as shipped" and `Tests/test_ui_shell.lua` see *Builds* in the rail of a member after Community; the M15 tests pin the switch off; **the checklist is not run yet**: nothing is checked in the real game, and the release is asked of the owner, proposal `v0.18.1`)
  - *Released (2026-12-01):* `v0.18.1`, tagged on the owner's approval (a fix-number tag, ADR 0020) before the in-game check. The test files of the Builds work and the traffic simulator passed (M18.14, PR #319); the full suite and CI were not run (ADR 0012 point 9).
