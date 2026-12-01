# M17 — Professions assistant

**Goal:** an assistant that levels every profession from 1 to 300 inside Accord. For each step it shows what to craft or where to gather, and the materials as **owned/needed**. A small movable tracker follows the player while they craft. The owner asked for it on 2026-11-27 and answered the design questions the same day (below). After M17 comes [M18](M18-group-finder.md), the guild group finder, and then `v1.0.0` ([ADR 0020](../adr/0020-one-version-per-milestone.md), update of 2026-11-27).

**Switched off until complete.** Everything of M17 ships behind a new switch `professions` in `AzerothAccord/Core/Features.lua`. The last step turns it on.

**Exit criterion:** in game, a player opens a crafting profession's window and sees:
- the current step of the route;
- the materials as owned/needed, counting the bags, the bank and an alt.

They craft until the next skill level, and the assistant moves to the next step by itself. Materials the player lacks go to the shopping list (M13.4) with one click.

## Owner's decisions (2026-11-27)

- **Everything native, no external links.** Accord shows no address of any website, and opens none.
- **Route data, option c: both of these.**
  - A full 1–300 route **computed by Accord**, from a bundled table of each recipe's skill thresholds (orange, yellow, green, grey). The table comes from an **open-source source whose licence allows it**; the source and the licence are proposed to the owner in M17.1, before use.
  - A live **best recipe now**, from the colours the game shows in the open profession window.
- **Guides of other sites are not copied.** They carry no licence, so all rights are reserved. Their routes, texts and tables stay out of Accord unless their author gives written permission. The owner may ask for it; with a permission, a route from such a site can be added as an option, credited in About. Without one, Accord computes its own route and builds its own tables from open data and from data gathered in game.
- **Owned** counts the bags, the bank, the player's alts and the mail, as the shopping list of M13.4 does (the same module). The guild bank has a column of its own.
- **Intermediate materials** are broken down into raw ones, with an on/off switch.
- **Prices:** never from another addon (owner, 2026-11-28: Accord never calls another addon, except the loot addons the officers choose). Prices come only from Accord itself, if at all; see SPEC-10 Q76.
- **Missing materials** go to the shopping list, and from there to the guild (wishlist) or to the guild bank (request).
- **The "Create" button** in the tracker crafts directly when the game allows it. Otherwise it selects the recipe in the profession window.
- **Professions:**
  - crafting, with the full route, the tracker and "missing to the shopping list": Alchemy, Blacksmithing, Enchanting, Engineering, Leatherworking, Tailoring, Cooking (with a Fishing + Cooking option), First Aid;
  - gathering, secondary and Forever skills, with internal tables of level bands, zones, spots or progression: Mining, Herbalism, Skinning, Fishing (alone and with Cooking), Lockpicking, Camping, Merchant's Favor.

## Owner's decisions (2026-11-28): data sources

After an analysis of OneForAll (a WoW Forever addon), the owner decided:
- **M17 first works as planned for the guild.** OneForAll is only inspiration: Accord makes its own version of each idea and takes no code, data or format from it.
- **Data sources**, used as databases when the tables are built (not at runtime):
  - **CMaNGOS** (GPL-3) for trainers and training costs;
  - **QuestieDB Forever** (GPL-3) for where recipes come from (vendors, quests, drops).

  Parts taken from Wowhead are left out. M17.1 lists each table with its source and licence.
- **Never through other addons** (owner, 2026-11-28): Accord does not read other addons' messages and players are never asked to install one. Only the loot addons the officers choose are read (ADR 0022); for every other addon Accord only takes ideas and writes its own code.

## M17.1 — Specification
- Branch: `step/m17-1-spec`
- Scope: write a new SPEC-21 ("Assistente delle professioni"), in Italian. It covers:
  - **the data sources**: for each table (recipe thresholds; gathering bands and zones; Lockpicking, Camping and Merchant's Favor), an open source with its licence, or "gathered in game" with how. The proposal goes to the owner as a SPEC-10 question before M17.2. A tool in `tools/` builds each table, never by hand.
  - what the game gives on Forever: the whole recipe list and its reagents (`C_TradeSkillUI`); the recipe colours in the open window; the skill levels (`C_SkillInfo`); item counts (`C_Item.GetItemCount`); the mail; whether crafting from an addon is allowed, and with what.
  - the route algorithm: the cheapest by materials owned and prices, else by the fewest crafts, and how it chooses among orange and yellow recipes; how "best now" corrects it;
  - the views: the levelling page in the **Professions** tab, the tracker as an M3 side sheet ([ui-style §9](../specs/ui-style.md#9-le-regole-di-material-3-adr-0027)), owned/needed bars;
  - what is local and what is shared (nothing of the route is sent);
  - new SPEC-10 questions for what is still open.
- Done when:
  - [x] SPEC-21 is linked from the spec index; `tools/check_docs.py` passes.
  - [x] The data sources are an answered SPEC-10 question: SPEC-10 Q87–Q94, answered by the owner on 2026-11-29: "Yes, all as proposed".

  Written in [SPEC-21](../specs/SPEC-21-professions-assistant.md) (2026-11-29). The licence check found that **neither chosen source is plain GPL-3 for the game content**: CMaNGOS Classic-DB is GPL-3.0 but its `COPYRIGHT.md` says the Blizzard content in it is *all rights reserved* (fair use), and QuestieDB has no single licence (the doubt of Q79). The yellow and green recipe thresholds are in **no open source** (Skillet-Classic's table is scraped from Wowhead): the proposal takes the grey threshold from the client, the orange one from the trainer window, recipe tooltips or Classic-DB, and the yellow one from the colours observed in game, with a cautious estimate until seen. Camping and Merchant's Favor are in no source and not in the API dump: game data only (Q94). Nothing of the route is sent (no data set, no traffic).

## M17.2 — Data tables
- Branch: `step/m17-2-data`
- Spec: SPEC-21; the owner's answer on the sources
- Scope:
  - the tools that build the thresholds table and the gathering and Forever-skill tables from the approved sources, with each licence in `docs/third-party.md` and the credits;
  - the tables in `AzerothAccord/Data/`, as compact as the recipe encoding (`Recipes.Encode`).
- Done when:
  - [x] The tables are rebuilt by the tools, not edited by hand; `tools/check_addon.py` checks they are listed with their licence.

  Done on 2026-11-29: `tools/make_prof_tables.py` reads a local shallow clone of CMaNGOS Classic-DB (commit `04bc476`, 2026-11-27), only from numeric columns, and writes `Data/ProfTables.lua` (11 tables, 31.5 KB: trainer recipes, ranks, trainers, recipe items with their sources, vendors, quests, NPC places, fishing areas and fish, gathering nodes, skinning places) and `Data/ProfTables-LICENSE.txt`. `Data/ProfData.lua` decodes them lazily, only with the switch `professions` on (added, off, needs `econ`), and holds the rules of the CMaNGOS core. `tools/check_addon.py` checks the licence, the source, the absence of texts and the SHA-256 of the file. Not in Classic-DB, so from the game only: yellow and green thresholds, node levels, Lockpicking, Camping, Merchant's Favor, NPC faction.

## M17.3 — Route engine
- Branch: `step/m17-3-route`
- Spec: SPEC-21
- Scope:
  - the 1–300 route of a crafting profession from the thresholds and the recipe reagents (read from the game, cached with the recipe catalogue);
  - "best recipe now" from the colours of the open window;
  - recomputing when the skill rises (`SKILL_LINES_CHANGED`) or the owned materials change;
  - the Fishing + Cooking option.
- Done when:
  - [x] The route for a test profession reaches 300 with only recipes the thresholds allow; a skill-up moves to the next step.

  Done on 2026-11-29: `Data/ProfSkills.lua` (levels from `C_SkillInfo`, in the background), `Data/SkillThresholds.lua` (grey threshold, points per craft and colours from the open window, kept in `account.prof.obs`; learned recipes in `char.levelling.learned`), `Data/ProfRoute.lua` (the route, best recipe now, Fishing + Cooking), tested in `Tests/test_prof_route.lua` with the fake window of `Tests/mock/91_professions.lua`. The window's read is the recipe scan's (`RecipeScan:Read`), so no second pass over the recipes. Not checked in the real client: the colours and `maxTrivialLevel` of recipes not learned (R39), `GetCraftableCount`, the chance model (R35).

## M17.4 — Levelling page
- Branch: `step/m17-4-page`
- Spec: SPEC-21; ui-style §9
- Scope:
  - in the **Professions** tab, a **Levelling** page with the profession chooser, the route as a list of steps (skill range, recipe, how many crafts) and, for each step, its materials as **owned/needed** bars from the M13.4 counts (bags, bank, alts, mail; the guild bank apart);
  - prices from Accord's own auction prices (`Data/Prices.lua`: the player's auction house scan and what they browse, SPEC-17 §5.7, SPEC-10 Q76), never from another addon;
  - **Missing to the shopping list**.
- Done when:
  - [x] Each step shows owned/needed that matches the counts of M13.4; the missing materials reach the shopping list.

  Done on 2026-11-29: `UI/Levelling.lua` (view `levelling`, `/accord level`), `Shopping:AddAtLeast` for the hand-off, a preview route for a profession not learned, the demo's Leatherworking 87; tested in `Tests/test_levelling.lua`. The places (zone names) of a recipe's sources come with the zone names of M17.6. Not checked in the real client.

## M17.5 — Tracker and "Create"
- Branch: `step/m17-5-tracker`
- Spec: SPEC-21
- Scope:
  - a small movable tracker, shown while a profession window is open: the current step, its materials as owned/needed, and how many crafts are possible now;
  - **Create**: direct crafting when the game allows it, else it selects the recipe in the profession window;
  - the tracker remembers its place.
- Done when:
  - [x] The tracker moves to the next step at the next skill level; Create never errors when the game refuses (it falls back to selecting).

  Done on 2026-11-29: `UI/ProfTracker.lua` (a compact M3 card beside the game's window, read only, never anchored to it; the place in `account.prof.tracker`), `Compat.TradeSkill.Craft` / `SelectRecipe` / `Casting` / `WindowCorner`, tested in `Tests/test_prof_tracker.lua`. The dump has `CraftRecipe` and `OpenRecipe` but no `SetRecipeItemSelection` or `SetSelectedRecipeID`, so selecting is `OpenRecipe` only. Create runs only from the click, never in combat; a missing call, an error or `ADDON_ACTION_BLOCKED` / `_FORBIDDEN` selects the recipe and the button says *Select* for that client build. Not checked in the real client: whether Forever lets an addon call `CraftRecipe` (R37), `OpenRecipe`, which window Forever shows.

## M17.6 — Gathering and Forever skills
- Branch: `step/m17-6-gathering`
- Spec: SPEC-21
- Scope: the pages for Mining, Herbalism, Skinning and Fishing (level bands and where to go, from the tables of M17.2) and for Lockpicking, Camping and Merchant's Favor (their progression), with the player's skill level and the next band.
- Done when:
  - [x] Each skill shows the band for the player's level and the next one; nothing points to a website.

  Done on 2026-11-29: `UI/Gathering.lua` (the parts of the Levelling page for Mining, Herbalism, Skinning, Fishing, Lockpicking, Camping and Merchant's Favor), `Data/ProfSeen.lua` (node levels from the world tooltip, a refused attempt and a gathered node, kept by node name; the locked boxes seen; what raised the Forever skills), tested in `Tests/test_gathering.lua` with `Tests/mock/92_gathering.lua`. Camping and Merchant's Favor have no skill-line id yet (no `/accord debug` of the owner with them): they are found by their English name, [verify]. Not checked in the real client: `WORLD_CURSOR_TOOLTIP_UPDATE` and the fields of the tooltip data, the client's "requires" sentences, the target name and spell of a gathering cast, `GetMapPosFromWorldPos` with Classic-DB's coordinates and the area ids (R38), the descriptions of the Forever skills. Not part of this step and still without one: reading the trainer window (SPEC-21 §4.4).

## M17.7 — In-game check and `v0.17.0`
- Branch: `step/m17-7-release`
- Scope:
  - `docs/checklists/M17.md`, and the switch `professions` turned on;
  - the wiki and both READMEs up to date.

  The full release check, the full tests and `v1.0.0` moved to M18.7 (2026-11-27), then to M18.6 (2026-11-30), then to M22.7 (2026-11-30), then to M23.7 (2026-12-01).
- Done when:
  - [x] The checklist exists.
  - [ ] The in-game checks pass and the owner tags `v0.17.0`.

  Done in code (2026-11-30): [the M17 checklist](../checklists/M17.md), which also covers the fixes shipped since `v0.16.0`; the switch `professions` is on in `Core/Features.lua`; README and wiki describe M17 as part of `v0.17.0`. The in-game checks are the owner's; they are not run. Still not done by any step: reading the trainer window (SPEC-21 §4.4).
  - *Released (2026-11-30):* `v0.17.0` was tagged before the in-game checks, under the owner's standing approval for milestone tags (ADR 0020 update of 2026-11-25), and without waiting for the full tests and CI (ADR 0012 point 9). This box stays open until the checks pass.
