# SPEC-21: Professions assistant

Specification of milestone M17 ([roadmap](../roadmap/M17-professions.md)): an assistant that takes **every profession from 1 to 300 inside Accord**. For each stretch it says what to craft (or where to gather) and shows the materials as **owned/needed**; a small movable window, the **tracker**, follows the player while crafting, with a **Create** button. The owner's decisions are from 2026-11-27 (the design) and 2026-11-28 (the data sources and "never through other addons"). Each section names the step that delivers it (M17.2–M17.6; M17.7 is the test and the `v0.17.0` release). The choices still open are in [SPEC-10](SPEC-10-risks-open-questions.md) (R35–R39, Q87–Q98), each with a proposal.

**The data sources are decided.** The owner had chosen CMaNGOS for trainers and QuestieDB Forever for where recipes come from (2026-11-28). The M17.1 check (§4) found that **neither is GPL-3 only** for the game content, and that the yellow and green thresholds of the recipes are in no open source. The owner answered Q87–Q94 on 2026-11-29: **"Yes, all as proposed"**. So: Classic-DB for numbers and ids only, nothing from QuestieDB, and the rest from the game; M17.2 built the tables (§4.9).

**Exit criterion** (M17.7, in the game): a player opens the window of a crafting profession and sees the current stretch of the route and its materials as owned/needed, counting bags, bank and an alt. They craft up to the next level and the assistant moves on to the following stretch by itself. The missing materials go to the shopping list (M13.4) with one click.

Code names, fields and interface texts are in English (with the Italian translation in `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). The names of recipes, items, NPCs and zones are read **from the client**, in the player's language: Accord's tables hold only numbers and ids (§4.1).

## 1. Principles

What always stays out applies ([SPEC-00 §3](SPEC-00-vision-scope.md#3-what-stays-out-always)), as do the rule of [SPEC-19](SPEC-19-community.md) COM-09 (no other addon) and ECO-01 of [SPEC-17](SPEC-17-guild-economy.md) (the addon never moves gold or items). In addition:

| # | Rule | What it means here |
|---|---|---|
| PRF-01 | **Everything inside Accord, no website** | Accord shows the address of no website and opens none (owner, 2026-11-27); not even the source credits show addresses in the game (§4.7) |
| PRF-02 | **No copied guides** | the guides of other sites have no licence: all rights reserved. Routes, texts and tables from those guides stay out, unless the author gives written permission (which the owner may ask for; with permission, a route is added as an option, with the credit in *About*). Accord **computes** its own route (§6) |
| PRF-03 | **Never through other addons** | Accord does not read other addons or their messages, and does not ask to install any (owner, 2026-11-28). Prices are only Accord's own ([SPEC-17 §5.7](SPEC-17-guild-economy.md#57-accords-own-prices), SPEC-10 Q76) |
| PRF-04 | **The game first, then the tables** | what the client gives (list of recipes, materials, colours, levels, trainers seen) always wins over a table shipped in Accord; a table is used only for what the client does not give (§3.2) |
| PRF-05 | **Tables from a tool, with the licence** | every table is built with a tool in `tools/`, **never by hand**, from a local copy of a source whose licence is written in `docs/third-party.md`, in the credits and in a `-LICENSE.txt` file next to it; the parts that come from Wowhead stay out; only **numbers and ids** are taken, never game texts (§4) |
| PRF-06 | **The route stays on this computer** | nothing of the route, the observed thresholds, the tracker or the player's choices is sent to the guild: no new set, no summary, no traffic (§9) |
| PRF-07 | **Nothing depends on an open view** | skill levels, colour observations, the move to the next stretch and the tracker start from game events even with no Accord window open (the lesson of PR #210, like QST-05 of SPEC-20) |
| PRF-08 | **Create only from the click** | Accord crafts an item only from the player's click on *Create*, never on its own, never in combat; it does not buy from trainers or vendors, and does not auction (§7.3) |

## 2. Modules, switch, local data

### 2.1 The `professions` switch

All of M17 is behind a new switch, **`professions`**, in [`Core/Features.lua`](../../AzerothAccord/Core/Features.lua), **off** in steps M17.2–M17.6 and **on from M17.7** (2026-11-30; in-game test not run, [checklist](../checklists/M17.md)). M17.1 writes it here and changes no code; M17.2 adds it, with the comment line at the top of `Core/Features.lua`.

Off: nothing of M17 is visible (no *Levelling* page, no tracker, no *What I share* row); `/accord level` answers like an unknown command; no colour observation is recorded; the tables in `Data/` stay in the package but no module reads them.

`professions` **requires** `econ` (`Features.REQUIRES`, like `auctions`): owned items (`Data/Inventory.lua`), own prices (`Data/Prices.lua`) and the shopping list are M13 modules. With `econ` off, `professions` is off too. It turns no others on. The modules ask `Features.On("professions")` when they act, never once only at load.

### 2.2 New files

| File | Content | Step |
|---|---|---|
| `tools/make_prof_tables.py` | the tool that builds the tables from a **local** copy of the approved sources (it downloads nothing, like `tools/make_talent_trees.py`); writes the source, the commit and the licence at the top of every table | M17.2 |
| `Data/ProfTables.lua` | the generated tables (§4), compact like the recipe encoding (`Recipes.Encode`) | M17.2 |
| `Data/ProfTables-LICENSE.txt` | the licences and notes of the sources, copied by the tool | M17.2 |
| `Data/ProfData.lua` | the table reader (lazy decoding, only with `professions` on; nil and a reason for a damaged table) and the CMaNGOS core rules (gathering bands, skinning level, fishing probability) | M17.2 |
| `Data/ProfSkills.lua` | the character's skills from `C_SkillInfo` (§3.1), the list of professions of §5, the events | M17.3 |
| `Data/SkillThresholds.lua` | the thresholds of every recipe: from the client, from the table, from the observed colours (§4.2) | M17.3 |
| `Data/ProfRoute.lua` | the route engine and *best recipe now* (§6) | M17.3 |
| `UI/Levelling.lua` | the *Levelling* page (§7.1) | M17.4 |
| `UI/ProfTracker.lua` | the tracker and *Create* (§7.2, §7.3) | M17.5 |
| `Data/ProfSeen.lua` | what the game shows of nodes, locked boxes and Forever skills, learned in the background (§4.5–§4.7) | M17.6 |
| `UI/Gathering.lua` | the page parts for gathering, fishing and Forever skills (§8) | M17.6 |
| `Tests/mock/91_professions.lua` | a fake client: a profession window with colours that change with the level, `C_SkillInfo`, a trainer window, `CraftRecipe` that succeeds or is blocked | M17.3 |
| `Tests/mock/92_gathering.lua` | a fake client: tooltip of the object under the cursor and of items, loot, zone names | M17.6 |

### 2.3 The view

Registered like the others (`Shell:RegisterView`), in the **Professions** destination of the map in [ui-style §9.11](ui-style.md#911-navigation-two-levels-owner-2026-11-27), which already foresees it ("Levelling (M17)"). No new icon in the rail.

| View (`Config.VIEWS`) | Page | Command | Visible |
|---|---|---|---|
| `levelling` | *Levelling*, after the shopping list | `/accord level` (`/accord level <profession>` opens the page on that profession) | with `professions` on |

One page for all professions: the profession is chosen in a **side menu** to the left of the page (owner, 2026-11-30; an exception to ui-style §9.11). For the gathering professions, fishing and the Forever skills the same page shows the bands instead of the route (§8).

### 2.4 Bus events

`PROF_SKILLS_CHANGED(skillLine, before, after)` (the level or the maximum of a character skill changed; from M17.6 with the previous level, absent at the first read, and the new one), `PROF_SEEN_CHANGED(what, skillLine)` (M17.6: what has been seen of nodes, boxes or Forever skills changed, or a name arrived), `PROF_ROUTE_CHANGED(skillLine, what)` (the route of a profession must be recomputed, `"stale"`, or has been recomputed, `"done"`) and `PROF_THRESHOLDS_CHANGED(skillLine)` (an observation changed the thresholds of some recipes, or the learned recipes changed). They are added to the header of `Core/Bus.lua`.

### 2.5 Local data

No schema migration: the new keys are added where missing, on first use. None of this is a guild record.

| Key | Content | Default |
|---|---|---|
| `account.prof.obs[recipeID]` | what the window showed of a recipe (§4.2): the profession `l`, the grey threshold `grey`, the client's orange `o` if it gives it, the points per craft `k` (if more than 1), the colour limits `yLo`, `yHi`, `gLo`, `gHi` and the client build (M17.3) | empty |
| `account.prof.trainers[npcKey]` | the trainers seen by a character of the account (§4.4): profession, services with cost and required levels, zone, faction, time | empty |
| `account.prof.nodes[nodeName]` | the gathering nodes seen (§4.5): the profession `l`, the required level `req` if the game showed it, the upper limit `max` of a node only gathered, the items received `items`, the time; at most 500 (M17.6) | empty |
| `account.prof.boxes[itemID]` | the locked boxes seen (§4.6), by item because the name changes with the language: the required level `req` and the time (M17.6) | empty |
| `account.prof.skillLog[skillLine]` | for Camping and Merchant's Favor, what preceded each increase (§4.7): time, level before and after, spell, window type, zone; last 200 entries | empty |
| `account.prof.craftBlocked` | the client build in which `CraftRecipe` turned out to be blocked (§7.3) | absent |
| `account.prof.tracker` | tracker position (`point`, `relPoint`, `x`, `y`) and *Keep the tracker visible* (`keep`); the height follows the content and the width is fixed (M17.5) | next to the profession window |
| `char.levelling` | `learned[skillLine]`: the recipes learned by the character, read from the window (M17.3); `options`: the criterion (§6.3) and the options `alts`, `mail`, `trainer`, `fishing` (M17.3); the profession chosen on the page (M17.4); `tracked`, the last profession of the tracker, which with *Keep the tracker visible* returns at login (M17.5) | the character's first crafting profession, *Cheapest* |

*Delete guild data* (M6.1) touches nothing of M17 (it is not guild data). The **personal backup** (M7.5) takes nothing: observations are redone by playing, the rest is re-read from the game. The backup format does not change.

## 3. What the game gives (M17.3)

### 3.1 The calls, checked against the Forever dump

Checked on 2026-11-29 against the dump `1.60.1` build 70170 (`../WoW-Addons/docs/api.json`, [ADR 0002](../adr/0002-wow-forever-target-and-api-dump.md)). Accord calls them through `Compat` (`Compat.TradeSkill`, `Compat.Skill`, `Compat.Trainer`), so tests and the demo replace them. "Verified" means seen on Forever in the owner's `/accord debug`.

| Call or event | In the dump | What it gives | Use |
|---|---|---|---|
| `C_TradeSkillUI.GetAllRecipeIDs()` | **no** | the **whole** list of the open profession, learned and not (**verified** on 2026-11-27: 593 ids for Leatherworking; [SPEC-06 §1.5](SPEC-06-professions-recipes.md)) | the candidate recipes of the route; the guild catalogue (`recipecat`) gives them also for a profession the player has not opened |
| `C_TradeSkillUI.GetRecipeInfo(recipeSpellID)` | yes (the `TradeSkillRecipeInfo` structure without fields) | **verified** on 2026-11-27: `learned`, `craftable`, `disabled`, `relativeDifficulty`, `maxTrivialLevel`, `numSkillUps`, `canSkillUp`, `categoryID`, `isEnchantingRecipe`, `isGatheringRecipe`, `firstCraft`… **no required level** | the current colour (`relativeDifficulty`: 0 orange, 1 yellow, 2 green, 3 grey), the **grey** threshold (`maxTrivialLevel`), the points per craft (`numSkillUps`) |
| `C_TradeSkillUI.GetRecipeSchematic(recipeSpellID, false)` | yes (structure without fields) | the base materials and the crafted item, already read and cached by M13.3 (`Data/Reagents.lua`); the fields are **[to verify]** (R21) | the materials of every stretch |
| `C_TradeSkillUI.GetCraftableCount(recipeSpellID)` | yes | how many crafts can be done **now** (with the bags) | *Possible now* of the tracker |
| `C_TradeSkillUI.CraftRecipe(recipeSpellID, numCasts)` | yes | crafts; whether an addon may call it, and under which conditions (click, open window), is **[to verify]** (R37) | *Create* (§7.3) |
| `C_TradeSkillUI.OpenRecipe(recipeID)` | yes | selects the recipe in the open window | the fallback of *Create* |
| `C_TradeSkillUI.GetBaseProfessionInfo()`, `GetProfessionInfoBySkillLineID`, `GetTradeSkillDisplayName`, `IsNPCCrafting`, `OpenTradeSkill(skillLine)` | yes | which profession is open, the name, whether the window is another player's | the tracker shows only for the player's own profession |
| Events `TRADE_SKILL_SHOW`, `TRADE_SKILL_CLOSE`, `TRADE_SKILL_LIST_UPDATE`, `TRADE_SKILL_CRAFT_BEGIN`, `UPDATE_TRADESKILL_CAST_STOPPED`, `TRADE_SKILL_ITEM_CRAFTED_RESULT`, `NEW_RECIPE_LEARNED` | yes | the window, the crafts, the new recipes | tracker, observations, recomputation |
| `C_SkillInfo.GetNumSkillLines()`, `GetSkillLineInfo(index)`, `GetSkillLineInfoByID(id)`; event `SKILL_LINES_CHANGED` | yes | `SkillLineAttributes`: `skillID`, `name`, `isHeader`, `rank`, `tempPoints`, `modifier`, `maxRank`, `skillLineCategoryID`, `description` | the level and maximum of every skill, also gathering, fishing, Lockpicking and the Forever skills (§5); already read for `accounts.profs` (PR #210) |
| `GetProfessions()`, `GetProfessionInfo(index)` | yes (globals, signature not in the dump) | the character's professions | cross-check; **[to verify]** |
| `C_Item.GetItemCount(itemInfo, includeBank, includeUses, includeReagentBank, includeAccountBank)` | yes | the client's count for the connected character | cross-check of the bags; owned items come from `Inventory:Count` of M13.4 |
| `GetNumTrainerServices`, `GetTrainerServiceInfo`, `GetTrainerServiceCost`, `GetTrainerServiceSkillReq`, `GetTrainerServiceLevelReq`, `GetTrainerServiceSkillLine`, `IsTradeskillTrainer`, `GetTrainerTradeskillRankValues`; events `TRAINER_SHOW`, `TRAINER_UPDATE`, `TRAINER_CLOSED` | yes (globals, signatures not in the dump) | the services of the open trainer: recipe, cost, required skill and character level | the trainers seen (§4.4) and the orange threshold of trainer recipes; **[to verify]** the signatures |
| `C_Map.GetBestMapForUnit`, `GetMapInfo`, `GetAreaInfo(areaID)`, `GetMapPosFromWorldPos`, `GetMapInfoAtPosition`; `GetZoneText`, `GetRealZoneText`, `GetSubZoneText` | yes | zone names in the client language, the zone of a point in the world | the places in the tables (§4.4–§4.6); **[to verify]** that area ids and coordinates match (R38) |
| `C_Spell.GetSpellName`, `C_Item.GetItemNameByID`, `C_Item.GetItemInfoInstant` | yes | names and icons of recipes and items | all rows |
| `C_TooltipInfo.GetItemByID(itemID)` | yes | the tooltip lines of an item | the required level of a recipe item or a box (§4.2, §4.6), read with the pattern of the client's global string (`ITEM_MIN_SKILL`, "Requires %s (%d)"), so it works in every language; **[to verify]** |
| Events `CHAT_MSG_SKILL`, `UNIT_SPELLCAST_SUCCEEDED`, `LOOT_OPENED`, `PLAYER_INTERACTION_MANAGER_FRAME_SHOW` | yes | a skill increase, the spell just cast, the loot, the type of window opened | the observations of the gathering and Forever skills (§4.5–§4.7) |

**What Accord never calls**: `BuyTrainerService` (it does not learn recipes in place of the player), `C_SkillInfo.AbandonSkill`, `ExpandSkillHeader`, `CollapseSkillHeader`, `SetSelectedSkill`, `C_TradeSkillUI.SetSourceTypeFilter`, `SetShowLearned`, `SetShowUnlearned` (they would change the player's window or skills), `CraftEnchant`, `CraftSalvage`, `RecraftRecipe` and the functions of the game's crafting orders. The tests replace them with functions that make the test fail.

### 3.2 What the client does not give

- **The orange threshold** (the level at which a recipe is learned): `GetRecipeInfo` does not give it (verified, SPEC-06 §1.5). The trainer window gives it for its recipes (`GetTrainerServiceSkillReq`), and so does the tooltip of a recipe item the player sees; for all the others a table is needed (§4.2).
- **The yellow and green thresholds**: the client gives only the **current colour** of each recipe at the current level, with the window open. Whether it also gives it for unlearned recipes is **[to verify]** (R39).
- **Where a recipe comes from** (trainer, vendor, drop, quest), the trainers that have not been seen and their costs.
- **The gathering bands**: the required level of the nodes (ores, herbs), where they are, the level of the fishing zones, the boxes for Lockpicking.
- **Camping and Merchant's Favor**, Forever skills: the dump does not know them (no name or function; `PLAYER_CAMPING` is leaving the game). The client lists them only among the `C_SkillInfo` skills.

## 4. The data sources and the licences (M17.2)

### 4.1 The sources checked on 2026-11-29

The licences were read from the public repositories (licence file, README, copyright notes) on 2026-11-29.

| Source | Declared licence | Notes | Outcome (owner, 2026-11-29: as proposed) |
|---|---|---|---|
| **CMaNGOS Classic-DB** (`cmangos/classic-db`: the content database for `mangos-classic`, patch 1.12, builds 5875–6141) | **GPL-3.0** (`LICENSE.md`, which must accompany every copy) | the README and `COPYRIGHT.md` say the database **contains protected material that is not under the GPL-3**: the content of World of Warcraft belongs to Blizzard, *all rights reserved*; CMaNGOS claims a non-commercial *fair use* and says that material "cannot be modified or altered" without Blizzard's permission. It is for 1.12, not for Forever (R36) | **yes, numbers and ids only** (Q87): costs, required levels, ids of recipes, items, NPCs and quests, coordinates; **no text** (names, comments, the `locales` tables) |
| **CMaNGOS core** (`cmangos/mangos-classic`) | **GPL-2.0 or later** (source file headers), so compatible with the GPL-3 | contains the game **rules** as it emulates them: the probability of a skill-up by colour (`Player::SkillGainChance`, `UpdateCraftSkill`: green = halfway between yellow and grey), the gathering bands (`UpdateGatherSkill`: yellow +25, green +50, grey +100 from the required level), the level required to skin (`SpellEffects.cpp`: level < 10 → 1, < 20 → (level − 10) × 10, otherwise level × 5) | **yes, as rules written in Accord's code**, with the credit; no code copied |
| **QuestieDB Forever** (`Questie/QuestieDB`, folder `data/Forever`: items with `vendors`, `npcDrops`, `objectDrops`, `questRewards`; NPCs with zones) | **no single licence** (GitHub: *NOASSERTION*): `LICENSE.md` says the historical content imported into Questie never had a clear licence, "in case of doubt" it is *all rights reserved*; the Questie group accepts copies under GPL-3 terms but cannot promise it for all contributors | it is the same source and the same doubt as SPEC-10 Q79, where the owner chose game data; it has **Forever** data, which Classic-DB does not; some corrections cite Wowhead | **no** (Q89) |
| **Skillet-Classic** (`b-morgan/Skillet-Classic`, `SkillLevelData*.lua`) | GPL-3.0 | the orange/yellow/green/grey thresholds are there, but they come from a script that **reads Wowhead** (`ScrapeWowhead.js`): Wowhead data | **no** (PRF-05) |
| Site guides (routes 1–300) | none | all rights reserved | **no** (PRF-02) |
| Client files (DBC: `SkillLineAbility`, `Lock`, `FactionTemplate`) | Blizzard's | Accord neither reads nor distributes them, not even extracts from others | **no** |

**What is taken from Classic-DB** (Q87, yes): only number and id columns. The tool reads a local copy (a shallow `git clone` outside the repository, passed with `--source`; the `Full_DB/*.sql.gz` dump is read compressed), notes the commit, and writes `Data/ProfTables.lua` with the source and the commit at the top; `Data/ProfTables-LICENSE.txt` has Classic-DB's `LICENSE.md` and `COPYRIGHT.md` and the note that Accord takes only numeric facts. Names are read from the client at each use (PRF-04): a row whose id the client does not know is not shown.

The sections that follow state, table by table, the candidate source, what is gathered in the game and what stays out. Each table has a SPEC-10 question.

### 4.2 The recipe thresholds (Q88)

The four thresholds of a recipe: **orange** from the level at which it is learned, **yellow**, **green**, **grey** (no skill-up).

| Threshold | From where | How |
|---|---|---|
| Grey | **the client** | `maxTrivialLevel` of `GetRecipeInfo` (verified on Forever) |
| Orange | **the client**, then **Classic-DB** | the trainer window (`GetTrainerServiceSkillReq`) for the trainer recipes seen; the tooltip of a recipe item seen (`ITEM_MIN_SKILL`); otherwise Classic-DB: `npc_trainer.reqskillvalue` (and `npc_trainer_template`) for trainer recipes, `item_template.RequiredSkillRank` of the item that teaches the recipe (`spellid_2` with `spelltrigger_2` = 6) for the others |
| Yellow | **gathered in the game** | in no open source (it is in the client's `SkillLineAbility` file; Skillet-Classic takes it from Wowhead). Accord observes the colours: at every `TRADE_SKILL_LIST_UPDATE` and at every level change with the window open, for each recipe, the colour at level `r` tightens the limits (orange → yellow > `r`; yellow → yellow ≤ `r` and green > `r`; green → green ≤ `r`). Until the limits fix it, a prudent **estimate**: yellow = orange + ⌊(grey − orange) / 4⌋, within the observed limits |
| Green | **rule** | halfway between yellow and grey, ⌊(yellow + grey) / 2⌋ (the CMaNGOS core rule), within the observed limits |

- The observations are kept in `account.prof.obs` (per account, with the client build). An observation that **contradicts** the limits held (a new build, or a game change) resets them for that recipe and stands alone (M17.3: the rule holds with any build, so a contradiction never lingers). They do not travel (PRF-06, Q95).
- The orange, in order (M17.3): the required level the client gives (`Compat.TradeSkill.RequiredLevel`), then the guild catalogue (`recipecat`, which keeps the levels given by clients), then Classic-DB (`ProfData.Orange`). With none of the three, 1, marked *estimated*: it is the prudent side (yellow arrives early, so more crafts are expected).
- The window is read once only: the recipe scan read (`RecipeScan:Read`, at every `TRADE_SKILL_SHOW` and `TRADE_SKILL_LIST_UPDATE`, collected for 2 s) also passes the `GetRecipeInfo` tables to `SkillThresholds:Observe`; a new level with the window open asks for a new read (M17.3). The read goes in slices (2026-12-13, [SPEC-06 §1.3](SPEC-06-professions-recipes.md)): one that a skill-up cuts in two is dropped and done again, so a colour is never kept with the wrong level.
- An **estimated** threshold is marked on the page ("estimated") and in the tooltip; the route uses it with its estimate, and the window corrects it as soon as the player gets there (§6.5).
- A recipe without a grey threshold (the client does not give it and it is not in the catalogue) does not enter the route; the page says how many there are.

### 4.3 Where recipes come from (Q89)

What the page says next to a recipe the player does not have: *Trainer*, *Vendor*, *Drop*, *Quest*, with the places. The owner had chosen QuestieDB Forever (2026-11-28); the options, after the check of §4.1:

- **(a) Classic-DB, numbers and ids only** (proposal): `npc_trainer` (trainers), `npc_vendor` (vendors, with `maxcount` > 0 for limited stock), `creature_loot_template` and `gameobject_loot_template` (loot: it says only *Drop*, and *World drop* above 10 different creatures, without creature names), `quest_template` (the rewards: the quest id, the title from the client as in SPEC-20 §6.3). The places are the coordinates of the `creature` rows (map, x, y), which the client turns into the zone name (`C_Map.GetMapPosFromWorldPos`, then `GetMapInfoAtPosition`, **[to verify]**, R38). The limit: it is 1.12, and Forever may have changed recipes and vendors (R36).
- **(b) QuestieDB Forever, ids only**: it has Forever's data, but with the licence doubt of Q79; the rows and corrections that cite Wowhead would be left out.
- **(c) The game only**: the trainers and vendors that a character of the account opens (their windows), the recipe items it sees. Clean, but at first almost everything is "Source unknown".

In all options what the game has shown wins (PRF-04).

**Faction.** The faction of an NPC in Classic-DB is a `FactionTemplate` id of the client, which Accord does not have: the tool cannot say whether a trainer belongs to the Alliance or the Horde. Proposal: a place is shown with the faction only if the game has seen it (the trainer opened); the others with *Either faction*, and first those in the player's zone. Measured in M17.2: it **cannot be derived**. `creature_template.Faction` is a `FactionTemplate` id, and without that client file no other Classic-DB number gives the faction; a hand-written list stays out. The tables have no faction.

### 4.4 Trainers and costs (Q90)

- **Game**: at `TRAINER_SHOW` of a profession trainer (`IsTradeskillTrainer`), Accord reads the services (`GetTrainerServiceInfo`, `GetTrainerServiceCost`, `GetTrainerServiceSkillReq`, `GetTrainerServiceLevelReq`, `GetTrainerServiceSkillLine`) and keeps them in `account.prof.trainers` with the NPC name (`UnitName("npc")`), the zone, the character's faction and the time. No purchase (`BuyTrainerService` is never called).
- **Classic-DB**: `npc_trainer` and `npc_trainer_template` (recipe, `spellcost`, `reqskill`, `reqskillvalue`, `reqlevel`) and the ranks (*Apprentice*, *Journeyman*, *Expert*, *Artisan*: the spells that raise the maximum, with the required character level and the cost). The places as in §4.3.
- The route uses the cost to choose between a recipe to learn and one already known (§6.3), and inserts a *Train Journeyman* stretch when the level reaches the rank maximum (§6.2).

### 4.5 Gathering: Mining, Herbalism, Skinning (Q91)

| Datum | From where |
|---|---|
| The colour bands | **rule** of CMaNGOS core: from the required level `L`, orange up to `L` + 25, yellow up to `L` + 50, green up to `L` + 100, then grey |
| The required level of a node (ore, herb) | **gathered in the game**: Classic-DB does not have it (it is in the client's `Lock` file). Accord reads the node tooltip on mouse-over and the error message of an attempt with too low a level, with the client's global strings **[to verify]**; a gathered node says that its level is ≤ the player's. It keeps the level by node name in `account.prof.nodes` |
| The level required to skin | **rule** of CMaNGOS core, from the creature level |
| Where the nodes and the creatures to skin are | **Classic-DB** (Q91): the positions of `gameobject` (per gathered item, on the two continents) and of `creature` with `SkinningLootId` (per level band); the tool groups them by place and keeps the 5 densest places per type, as (map, x, y, how many); the client gives the zone name |

Mining also includes **smelting** (*Smelting*), which is done in a profession window: for that, "best recipe now" from the colours applies (§6.5), with no route of its own.

**How it is done in M17.6** (`Data/ProfSeen.lua`; the calls in `Compat.Tooltip`, `Compat.Loot`, `Compat.Map.ZoneAt`). All **[to verify]** in the game.

- The **tooltip** of the object under the cursor: at `WORLD_CURSOR_TOOLTIP_UPDATE`, `C_TooltipInfo.GetWorldCursor()` (both in the dump; no hook on the game's tooltip). A unit under the cursor does not count. The first line is the node name; a line that names Mining or Herbalism (with the skill name in the client language) makes it a node, one with the level gives it. The phrases recognised are the client's global strings: `ITEM_MIN_SKILL`, `ERR_USE_LOCKED_WITH_SPELL_KNOWN_SI`, `SPELL_FAILED_MIN_SKILL` with the level; `LOCKED_WITH_SPELL`, `LOCKED_WITH_SPELL_KNOWN`, `ERR_USE_LOCKED_WITH_SPELL_S` without.
- The **refused attempt**: `UI_ERROR_MESSAGE` with a phrase carrying the level counts for the node seen under the cursor in the last 30 seconds, or for the one the cast was sent to.
- The **gathered node**: `UNIT_SPELLCAST_SENT` (the target name) and then `LOOT_OPENED` from a world object (`GetLootSourceInfo`), with a gathering spell (a rank spell of the `rank` table, or one with the same name) or an already known node; without the target name, the node under the cursor counts, only after the gathering spell of its profession. The upper limit is the character's level **with bonuses** (equipment and talents).
- The most recent observation wins over the one it contradicts. Nothing is learned in the demo.

### 4.6 Fishing and Lockpicking (Q92, Q93)

- **Fishing**: Classic-DB `skill_fishing_base_level` (area id → minimum level to fish without losing the catch) and `fishing_loot_template` (area → fish), confirmed on the local copy in M17.2 (§4.9). The core rule (`GameObject::Use`): below the base level nothing, then probability = level − base + 5, sure catch from base + 95; the base level can be negative. The area name from the client (`C_Map.GetAreaInfo`, **[to verify]** that the ids match, R38). The fishing colour bands are not those of gathering: the page shows the minimum level of each zone and the zones suited to the player's level.
- **Fishing + Cooking** (owner): in the Cooking route, an option that uses only the fish recipes whose fish the player can catch at their level, and says where (from `fishing_loot_template`). In M17.3: a fish is an item of the `fish` table; it can be caught if an area that gives it has a base ≤ the character's fishing level; every stretch names the 3 areas with the lowest base; the fish **do not cost** (they are caught, not bought) and do not count among the missing; recipes without fish stay out.
- **Lockpicking**: boxes and chests have a `lockid` in Classic-DB, but the required level is in the client's `Lock` file. Proposal: **gathered in the game**: the boxes the account has seen (bags, bank, mail, loot) with the required level read from their tooltip (`ITEM_MIN_SKILL`), and the player's level. No table. In M17.6: the items of the M13.4 inventory and of the loot, 20 per frame, never in combat, each item once per session.

### 4.7 Camping and Merchant's Favor (Q94)

Forever skills: they are not in Classic-DB (1.12 does not have them), not in the dump, and on 2026-11-29 no open source was found. Proposal: **from the game only**:

- the level, the maximum and the description from `C_SkillInfo` (`description` of `SkillLineAttributes`, if the client fills it);
- a local log of **what preceded each increase** (`account.prof.skillLog`): the spell cast in the last 10 seconds (`UNIT_SPELLCAST_SUCCEEDED`), the type of window open (`PLAYER_INTERACTION_MANAGER_FRAME_SHOW`, for example a vendor), the zone; the page shows it as *What raised it for you*;
- the ids of these skills are fixed from the owner's `/accord debug` (which lists every skill with its id), not from the name, which changes with the language. In M17.6 that `/accord debug` was not there: the two skills are recognised **by their English name** (*Camping*, *Merchant's Favor*) **[to verify]**, and `/accord debug` now lists every other skill with id and name, so M17.7 fixes the ids. The log takes the spell of the last 10 seconds, the window opened or closed less than 10 seconds ago and the zone.

The owner answered "as proposed" (Q94, 2026-11-29) and has not yet given a progression text: if they do (a text of their own, not copied), Accord will show it on the page.

### 4.8 Credits

For every approved source: a line in `docs/third-party.md` (source, commit, licence, what is taken), the licence text in `Data/ProfTables-LICENSE.txt` and the name on the *About* page, only with `professions` on ("Profession data from CMaNGOS Classic-DB (GPL-3.0); rules after CMaNGOS core (mangos-classic), GPL-2.0-or-later (only numbers and ids)."), **without addresses** (PRF-01): the addresses are in the licence files and in the repository documentation, not in the game. `tools/check_addon.py` checks that every table of `Data/ProfTables.lua` has its licence (M17.2 criterion), that the tables are those of the tool, that the file has no texts (only the tool's fields and Base64) and that it was not touched by hand: the first line is the SHA-256 of the rest, and the check recomputes it.

### 4.9 The tables built (M17.2)

`tools/make_prof_tables.py --source <copy of classic-db> --date <commit date>` from commit `04bc47631b680b99cdfeee88488dafb5e871c207` (2026-11-27) of Classic-DB; `--check` rebuilds the tables and says whether they differ (same copy, same file). The parser drops every quoted value while reading, and a column that is not numeric cannot be requested: no text reaches the tables. Each table is a list of rows of integers, the first column ascending (differences), signed columns zigzag-encoded, each value a varint, the bytes in Base64, like `Recipes.Encode`.

| Table | Columns | Rows | Bytes | Use |
|---|---|---|---|---|
| `trainer` | spell, skill, req, cost, level | 422 | 3214 | the trainer recipes: the recipe (not the trainer's "learn" spell), the lowest required level (orange), the lowest cost and character level (§4.2, §4.4) |
| `rank` | skill, max, req, level, cost, spell | 43 | 385 | the ranks (*Apprentice* … *Artisan*): those of books and quests (for example *Expert* of Cooking and First Aid) are in `item` or missing (§6.2) |
| `trainerNpc` | npc, skill | 252 | 788 | which trainers teach a profession |
| `item` | item, spell, skill, req, src | 822 | 6962 | the recipe items: the recipe, the required level (orange), the source as bits (1 vendor, 2 limited stock, 4 drop, 8 world drop, over 10 creatures; 16 quest) |
| `vendor` | item, npc, limited | 594 | 2420 | the vendors of a recipe item |
| `quest` | item, quest | 74 | 234 | the quests that give it |
| `npc` | npc, map, x, y | 464 | 2928 | where a trainer or vendor is (the first spawn point), in world yards |
| `fishing` | area, base | 57 | 155 | the fishing base level of an area or subarea |
| `fish` | area, item | 452 | 1352 | the fish of an area that a recipe uses and that no spell creates (Fishing + Cooking) |
| `node` | item, skill, map, x, y, count | 175 | 1627 | veins and herbs per gathered item, the 5 densest places in squares of 250 yards, on the two continents |
| `skin` | band, map, x, y, count | 65 | 464 | the creatures to skin per band of 5 levels, the 5 densest places |

The file is 31.5 KB and is decoded only when a module asks for a table, with `professions` on. How the tool recognises nodes without the client files: an **herb** is a trade item of the herb subclass; an **ore** is a material of the smelting spells, that is, of those that need the same fire as the smelting spells taught by the Mining trainers (so *Smelt Copper*, which is learned with the skill, is included too), minus the bars (created by a spell). Left out are the ores no smelting uses (for example Incendicite) and the nodes inside instances: for those the data gathered in the game apply (M17.6). Classic-DB does **not** have, and these come from the game only: the yellow and green thresholds, the required level of nodes, Lockpicking, Camping and Merchant's Favor, the NPC faction (§4.3).

## 5. The professions

| Group | Professions | What it has |
|---|---|---|
| Crafting | Alchemy, Blacksmithing, Enchanting, Engineering, Leatherworking, Tailoring, Cooking (with the Fishing + Cooking option), First Aid | the 1–300 route (§6), the tracker and *Create* (§7.2), *Missing to the shopping list* |
| Gathering | Mining (with smelting), Herbalism, Skinning | the bands, the player's level and the band after, where to go (§8) |
| Secondary | Fishing | the minimum level of the zones, the suited zones, the fish (§4.6) |
| Forever skills and Lockpicking | Lockpicking, Camping, Merchant's Favor | the progression (§4.6, §4.7) |

The professions of the connected character come from `C_SkillInfo` (§3.1) in the background, at login and at `SKILL_LINES_CHANGED` (PRF-07); the page menu shows first its own with the level, then below a line, greyed out, the others (to prepare for a new profession, with data from the guild catalogue). The account's alts: their level from their last read (`accounts.profs`, PR #210), read only (Q98).

**Enchanting** crafts onto an item: the route exists, but *Create* only selects the recipe (§7.3), because `CraftEnchant` needs a target. That on Forever Enchanting uses the same window (`C_TradeSkillUI`) as the others is **[to verify]** (R39).

## 6. The route (M17.3)

### 6.1 What goes in

For the character's profession `P`, at level `r` with rank maximum `m`:

- **the candidate recipes**: the learned ones (`learned`); with *Include trainer recipes* (on) also the trainer ones not learned, with their cost; never those to buy, from loot or from a quest that the player does not have (they are shown on the page as *Other recipes for this range*, with the source, without entering the route; Q96);
- for each: the thresholds (§4.2), the materials from the M13.3 cache (a recipe without known materials stays out, and the page says to open the profession once), the points per skill-up (`numSkillUps`, at least 1), the crafted item and how many (`made`);
- the **owned items** from `Inventory:Count` (bags, bank, alts and mail according to the options; the guild bank separately and never consumed by the computation), the **prices** from `Prices:Get` (Accord's own, SPEC-17 §5.7).

### 6.2 The probability of a skill-up

At level `s`, for a recipe with yellow `Y` and grey `G`: orange (`s` < `Y`) → 1; between `Y` and `G` → (`G` − `s`) / (`G` − `Y`); grey (`s` ≥ `G`) → 0. It is the game's linear model as the community describes it (a fact of the rules, not copied data); CMaNGOS core instead uses fixed steps (yellow 75%, green 25%). The model is **a constant** (`Route.CHANCE`, one line), chosen with Q96; `/accord debug` counts crafts and skill-ups by colour, so the model can be compared with the game.

The expected number of crafts for one point is 1 / probability; with `numSkillUps` = `k` one skill-up is worth `k` points.

**The ranks.** When `s` reaches the rank maximum (75, 150, 225), the route inserts a *Train <rank>* stretch with the required character level and the cost (§4.4); if the character is too low, the route stops there and says so.

### 6.3 The choice, point by point

The route goes from `r` to 300 (or to the maximum reachable) one point at a time. For each point it chooses the recipe with the lowest **expected cost per point**:

1. **Cheapest** (default): cost = expected crafts × cost of the **missing** materials at Accord's own auction price; owned items cost 0 and are consumed in the order of the route (like the shopping list reserve, SPEC-17 §5.3), so the first stretch uses what the player has and the later stretches buy; the cost of a trainer recipe is added once, at the stretch where it enters. If a missing material **has no price**, the recipe is compared by number of crafts after those with a known price (the roadmap's fallback criterion: "else by the fewest crafts").
2. **Fewest crafts**: cost = expected crafts; with equal crafts, fewer missing materials.

**The products of the stretches** (#471, review M-11, owner 2026-12-04). When a stretch ends, what its crafts produce (expected crafts × the minimum produced by one craft) **is added to the reserve**: the later stretches use the bolts, bars and other intermediates already made instead of buying or remaking them, and the recipe of the point where the stretch ends is already chosen with that reserve. It holds for **both criteria**, because the reserve is the same: *Cheapest* no longer overestimates the cost, and in *Fewest crafts* the crafts remain those, but an intermediate already made no longer counts among the missing materials (in the tie-break, in the missing and in the cost). The stretch's materials table (§7) keeps showing what the player **owns now**.

**Orange or yellow.** An orange gives one point per craft, a yellow fewer: at equal material cost the orange wins; a yellow wins only when its cost divided by the probability is lower. At equal cost: orange before yellow before green, then fewer different materials, then the lowest id (same choice on every computer).

Consecutive points with the same recipe make a **stretch**: `{ from, to, recipe, expected crafts (rounded up), materials, cost, colour at the start }`. With *Break down intermediate materials* (the switch of SPEC-17 §5.3) missing intermediates are broken down into their materials, and the stretch cost includes them; the skill-ups that intermediates give are not counted in advance: they arrive as a higher level, and the route is recomputed (§6.4).

The computation is in chunks of **25 points per frame** (`Route.CHUNK`: 300 points for a hundred candidates in 12 frames), never in combat (it waits for the end and retries every 2 s). M17.3 chose a fixed number of points instead of a measure in milliseconds: it does not call the client's clock at every point.

**How it is done in M17.3.** The cost of a trainer recipe counts only once in the cost of the stretch where it enters; in the choice of a point it is divided by the points the recipe can still give (grey − `s`), so a recipe to learn does not always lose at the first point. With *Break down intermediate materials* a missing intermediate is worth the cost of its materials (recursive, at most `Shopping.DEPTH` levels, never through an item already on the branch), if all have a price; otherwise its auction price. The materials of a stretch remain those of the recipe: the breakdown for shopping is done by the shopping list (§7.4). An option missing from the character takes the default (`Route.OPTIONS`); the breakdown switch is the shopping list's.

### 6.4 When it is recomputed

**`"stale"` is told once per burst** (2026-12-13): a route already waiting for its computation says nothing more when another input changes, except for an option the player just changed. The materials of a profession arrive one by one, and each one used to redraw the tracker (181 redraws in five minutes in the owner's report). The tracker redraws 0.2 s after `"stale"` and at once at `"done"`.

The route is recomputed, collected for 0.5 s, at: `SKILL_LINES_CHANGED` with a different level or maximum (`PROF_SKILLS_CHANGED`); a different count of a route material (see below); a new price; the materials of a recipe read (`REAGENTS_CHANGED`); `NEW_RECIPE_LEARNED` (the recipe enters among the learned, then `PROF_THRESHOLDS_CHANGED`); `PROF_THRESHOLDS_CHANGED`; a change of options or of the breakdown switch. The **current stretch** is the one that contains `r`: a skill-up advances it by itself (M17.3 criterion), with no view open (PRF-07). The computation itself is done when someone asks for it (the page, the tracker), with the inputs always kept up to date in the background.

**The inventory** (#470, review M-10). At `INVENTORY_CHANGED` Accord waits 1 s with no other changes (`Route.LOOT_DELAY`: a whole loot window makes a single check), then counts again the materials read in the last computation of each route (the reagents of all candidates, with the same choices for alts and mail; free fish not) and recomputes **only** the routes in which a count changed: an item that is not a material triggers no computation. The set is rebuilt at every computation. `SHOPPING_CHANGED`, which also follows every change of the inventory and of the guild bank, counts only when the breakdown switch changes: the route reads nothing else from the shopping list.

In M17.3: only the routes **already requested once** in the session are recomputed in the background (no computation for a profession nobody looks at); the current stretch is read from the `ProfSkills` level **immediately**, on the held route, even before the new computation finishes. Nothing of the route is saved: it is redone at first use after login.

### 6.5 *Best recipe now*

With the profession window open, from the colours the game shows: among the learned recipes that still give skill-ups (`relativeDifficulty` < 3) and can be crafted now (`GetCraftableCount` > 0), the first by colour (orange, then yellow, then green), then by possible crafts, then by the cost of the chosen criterion. The tracker shows it when it differs from the route stretch ("Now: Heavy Armor Kit, orange, 6 possible").

**How it corrects the route**: the window colour is an observation (§4.2). If the stretch's recipe turns out easier than expected (green where the estimate said yellow), the thresholds tighten and the route is recomputed; if the stretch cannot be crafted now, *best recipe now* is the alternative of the moment, and the route remains the plan.

## 7. The views (M17.4, M17.5)

All according to [ui-style §9](ui-style.md#9-the-material-3-rules-adr-0027) (Material 3, [ADR 0027](../adr/0027-material-3-rules-adapted-to-accord.md)): at most one filled button per page, chips for filters, Material Symbols icons already in the atlas where they exist (M17.4 says which new ones are needed).

### 7.1 The *Levelling* page (M17.4)

- **Side menu** (owner, 2026-11-30): the professions of §5 with the game image, the name and the level. On the right, in a card, the title *Levelling - <profession>* and the **toolbar**: the segmented selector *Cheapest* / *Fewest crafts* (a choice, not a navigation); the chips *Count alts* and *Count mail* (on), *Include trainer recipes* (on), *Break down intermediate materials*, *Fishing + Cooking* (only for Cooking).
- **Header**: the profession, `87 / 150` with a bar, the rank; the route summary ("To 300: 14 steps, ≈ 410 crafts, ≈ 38g at auction prices, oldest price 3 h ago"); the warning lines: recipes without known materials, estimated thresholds, missing prices.
- **The stretches**, in order (a route is not sorted: it is a list, not a table of §9.9): the range `87–110`, the icon and name of the recipe in the colour it has at the start of the stretch (with the word: *orange*, *yellow*…), `≈ 23 crafts`, the cost, the source if to be learned (*Trainer, 50s*), the state (*done*, *current*, *next*). The current stretch is open: its materials with the **owned/needed bar** (`Widgets.ThinBar`, `ok` when full), `12 / 40` in mono, *Missing 28*, the *Guild bank* column (dimmed with age) and the price, like the shopping list (SPEC-17 §5.6). The other stretches open with a click.
- **Missing to the shopping list** (§7.4): tonal, in the stretch and at the bottom for the whole route. The page has no filled button.
- The gathering professions and the others of §5 show their parts here (§8).

**How it is done in M17.4** (`UI/Levelling.lua`, view `levelling`, page 26 of Professions).

- The stretches are a table with a header and **no sortable column**; the materials table of the open stretch is sortable (§9.9, `char.ui.tableSort["levelling.materials"]`), like the other recipes' ones. The open stretch sits below the list, with its title, *Missing to the shopping list* and *Other recipes (N)*; it follows the level until the player opens another.
- The owned items of each stretch are the **whole** counts of `Inventory:Count` (M17.4 criterion), not what is left after the earlier stretches: the tooltip says how many the stretches between the current one and the open one use.
- *Whole route to the shopping list* adds up the crafts of a recipe present in several stretches; `Shopping:AddAtLeast` keeps the larger number, so two clicks do not double it.
- *Other recipes*: the recipes seen in the window, not learned, not trainer ones, taught by an item, with thresholds in the range of the stretch; only the type of source is said (*Vendor*, *Drop*, *World drop*, *Quest*). **The places** of the vendors (§4.3) are given from M17.6, with zone names.
- A profession **not learned** has a preview route from level 1 with the first rank (`route.preview`): only the trainer recipes seen on this computer.
- The demo (§10) puts Leatherworking 87 with invented thresholds, materials and recipes; `Compat.Skill` is in the overlay.
- **Small page** (owner, 2026-11-30; measures in [ui-style §9.11](ui-style.md#911-navigation-two-levels-owner-2026-11-27)): the professions in a field of the card (since #755; before an icon-only menu); the chips behind *Options*; header and summary of one line each (warnings and alts in the tooltip); without the *Source* and *State* columns (in the row tooltip; the current stretch has the range in the accent colour) and without *estimated*; materials without bar and price (in the tooltip); buttons *Add missing* and *Whole route*. At the minimum window three stretches and two materials are visible.
- The icons are those already in the atlas (`menu_book` for a rank to learn) and the game's own for recipes and items: none new. The colours are the `prof-*` tokens, with the values of the `quest-*` ones.

### 7.2 The tracker (M17.5)

A small detached, movable M3 **side sheet**, shown at `TRADE_SKILL_SHOW` for a **own** profession of the character (not another player's window nor an NPC's, `IsNPCCrafting`) and hidden at `TRADE_SKILL_CLOSE`; with *Keep the tracker visible* it stays also with the window closed (to gather materials). It shows even if Accord's window has never been opened in the session (PRF-07).

- **Content**: the profession and `87 / 150`; the current stretch (recipe, colour, *Craft 6 more*, a bar to the end of the stretch); the materials as owned/needed, with **how many are in the bags** shown apart (crafting happens only from there); *Possible now: 4* (`GetCraftableCount`); the *best recipe now* line when different (§6.5); the line of the next stretch.
- **Buttons**: **Create** (filled, the only one), *Missing to the shopping list* (text), *Open in Accord* (text: opens the page on the stretch).
- **Place**: the first time next to the profession window; it is dragged by the header and remembers place and size per account (`account.prof.tracker`, M17.5 criterion); it comes back inside the screen if the resolution changes. During combat it does not move and *Create* is off.

### 7.3 *Create*

- **It crafts when the game allows it**: from the click, with the window open on the same profession, out of combat and with no cast in progress, Accord calls `C_TradeSkillUI.CraftRecipe(recipe, n)` with `n` = the minimum of the crafts that remain in the stretch and those possible now; with Shift `n` = 1 (Q97). No craft starts on its own, not even the next one.
- **Otherwise it selects the recipe**: if the call does not exist, gives an error (protected with `pcall`) or the game blocks it (`ADDON_ACTION_BLOCKED` for Accord), Accord calls `OpenRecipe(recipe)`, so the player presses *Create* in the game's window; from then on and for that client build it keeps `account.prof.craftBlocked` and the button says *Select*. For Enchanting and for recipes that need a target it always selects. The M17.5 criterion: *Create* never raises an error when the game refuses.
- **The crafts** (`TRADE_SKILL_ITEM_CRAFTED_RESULT`, `UPDATE_TRADESKILL_CAST_STOPPED`) update the tracker; the new level arrives from `SKILL_LINES_CHANGED` (§6.4).

**How it is done in M17.5** (`UI/ProfTracker.lua`; the calls in `Compat.TradeSkill`: `Craft`, `SelectRecipe`, `Casting`, `WindowCorner`, and `Compat.ShiftDown`).

- **The dump** (`1.60.1` build 70170, checked on 2026-11-29): `C_TradeSkillUI.CraftRecipe(recipeSpellID, numCasts, …)` and `OpenRecipe(recipeID)` exist, with the event `OPEN_RECIPE_RESPONSE`; `SetRecipeItemSelection` and `SetSelectedRecipeID` **do not exist**, so the fallback is only `OpenRecipe`; the events `ADDON_ACTION_BLOCKED` and `ADDON_ACTION_FORBIDDEN` (system `RestrictedActions`, with `isTainted` and `function`) exist; `ProfessionsFrame_LoadUI` says the game window is `ProfessionsFrame` **[to verify]**. The dump does not say whether `CraftRecipe` is protected (R37): **[to verify]**.
- **The tracker** is an Accord panel on `UIParent` (`MEDIUM` strata, *medium* radius, `surface-1`, 300 wide), never anchored to a game window: the first time Accord **only reads** the top-right corner of the profession window (`GetRight`, `GetTop`, the scale) and places itself next to it, otherwise to the right of the centre. No hook, no game function replaced, no game window touched.
- **The current stretch** is that of `Route:Current` (the live level, so a skill-up advances it at once, before the recomputation; M17.5 criterion). *Craft ≈ N more* are the expected crafts from the level to the end of the stretch, with `Route.CHANCE` and the recipe's thresholds (without thresholds, those of the stretch in proportion). The materials are those of the recipe (`Reagents`, what *Create* takes from the bags) for those crafts, owned from the M13.4 counts with the page options, and *bags N* apart; at most 6 rows, then a row that points to the page.
- **In combat**: a tracker already on screen stays, is not dragged and *Create* is off; a window opened in combat shows the tracker only at `PLAYER_REGEN_ENABLED`, if it is still open.
- ***Create***: from the click (`OnClick`, a hardware event), with the window open on that profession, out of combat (`InCombatLockdown`) and with no cast in progress (`UnitCastingInfo("player")`). `ADDON_ACTION_BLOCKED` or `_FORBIDDEN` with Accord's name **during** the call, or within 3 seconds with `CraftRecipe` in the function name, count as a refusal. The button says *Select* also when the bags are not enough for one craft (`GetCraftableCount` = 0): then it selects without marking `craftBlocked`. A new client build tries to craft again.
- **The cross** hides the tracker until the next window (#364: a repeated `TRADE_SKILL_SHOW` with the window open does not bring it back; it resets at `TRADE_SKILL_CLOSE`); **the pin** is *Keep the tracker visible*, on with a tonal `secondary-container` disc behind it. Cross and pin sit above the draggable header. Next to the pin there is **the lock** (owner, 2026-12-02, #419): closed (`lock`, with the same tonal disc) the tracker stays where it is and the header is not draggable; open (`lock_open`, the initial value) it moves as before. It is remembered per account (`account.prof.tracker.locked`). Long rows (recipe, crafts, *Now*, *Next*) wrap; *Missing to the shopping list* and *Open in Accord* sit one under the other and, if a translation is wider than the tracker, show only the icon with the name in the tooltip. The size is not changed by hand (the height follows the content): the deviation from "place and size" of §7.2 is intended, to keep it small.
- **Demo**: the overlay's `Craft` and `SelectRecipe` do not call the game and the button is off (*Demo mode: nothing is crafted*).
- **Test**: `Tests/test_prof_tracker.lua` (27 cases), with the fake client's `CraftRecipe` that crafts, is missing, errors, blocks, forbids or blocks a frame later, and always blocks outside a click.

### 7.4 The missing materials

*Missing to the shopping list* adds to the M13.4 shopping list the **recipes** of the stretch (or of all remaining stretches) with the expected **number of crafts**, as the player would with *Add to list* (the list adds up the materials and computes the missing; a recipe already on the list takes the larger quantity); beyond `Shopping.MAX_RECIPES` (50) the first stretches are kept and a line says how many stay out. From there *Ask the guild* (the wish list) and *Ask the bank* (the request to the bank) of [SPEC-17 §5.8](SPEC-17-guild-economy.md#58-ask-the-guild-and-ask-the-bank) apply, with their confirmations: M17 does not write directly into the wish list or the requests.

## 8. Gathering, fishing and Forever skills (M17.6)

On the same page, with the profession chosen in the menu:

- **Mining, Herbalism**: one row per node type with the required level (*not seen yet* until the game has shown it, §4.5), the colour band for the player's level, the places (zone names from the client); at the top the player's band and **the band after** ("Next: Mithril Deposit at 175, in …"). The M17.6 criterion: every skill shows the band of the player's level and the one after.
- **Skinning**: "you can skin creatures up to level N" from the rule, the creature level bands and the places.
- **Fishing**: the zones with their minimum level, those suited to the player at the top; the fish per zone.
- **Lockpicking**: the level, the boxes seen with their required level and the colour.
- **Camping, Merchant's Favor**: the level and the maximum, the client's description if there is one, *What raised it for you* (§4.7) and the owner's text if they give it (Q94).

None of these parts shows an address or a map with coordinates (PRF-01): only zone names.

**How it is done in M17.6** (`UI/Gathering.lua`, in the *Levelling* page in place of the route).

- Above the table three rows: the **band** of the character's level (for nodes and boxes from the rule: which required levels are orange, yellow and green, even when no node is yet known), what is there **now** in that band and **the next one**.
- **Nodes**: the rows are the items of the `node` table (the ore or herb), with the node the game has shown to give that item; a node seen but not yet gathered has a row of its own. *Needs*: the level, `≤ n` for a node only gathered, *not seen yet*.
- **Skinning**: the 5-level bands of the `skin` table with the required skill. **Fishing**: the level with bonuses; the areas with the client's name (those with the same name and level together).
- A skill not learned is shown from level 1 without colours; Camping and Merchant's Favor only when the character has them (the name comes from the client).
- The Mining smelting row is *best recipe now* (§6.5) with the window open.
- The *Other recipes* (§7.1) give the vendors' zones (`npc`, with `C_Map`).
- Zones are derived with `C_Map.GetMapPosFromWorldPos` and `GetMapInfoAtPosition`; a continent is not a zone, and without a name the place is not shown (R38).

## 9. What is local and what is shared

| What | Where it is | Does it travel? |
|---|---|---|
| The route, the stretches, the current stretch, *best recipe now* | computed on this computer | **no** |
| The observed thresholds, the trainers seen, the nodes and boxes seen, the Forever skill log | `account.prof` | **no** (Q95 proposes keeping them so) |
| The page options, the tracker place | `char.levelling`, `account.prof.tracker` | no |
| Owned items, prices | the M13.4 modules (SPEC-17 §5.4, §5.7) | no |
| The profession level | `accounts.profs`, already published by PR #210 | yes, **as today**: M17 does not change it |
| The missing materials | only if the player presses *Ask the guild* or *Ask the bank* from the shopping list | as in SPEC-17 |

**What I share** ([SPEC-11 §5](SPEC-11-data-trust.md#5-what-i-share-panel-m76)), with `def.feature = "professions"`: the row *Profession levelling*, *only on this computer*: "Your route, what you have seen of recipes, trainers and nodes, and the tracker. Nothing is sent." No switch (there is nothing to turn off).

## 10. Look, diagnostics, demo, traffic

- **Look**: §7; `Tests/test_ui_m3.lua` opens the page and the tracker in the three themes. The recipe colours are the game's translated into theme tokens (`prof-orange`, `prof-yellow`, `prof-green`, `prof-gray`), with at least 4.5:1 on every surface (`Tests/test_theme.lua`); the colour word always accompanies the colour.
- **`/accord debug`**: per profession, the candidate recipes, with known materials, with observed or estimated thresholds; the time of the last computation; crafts and skill-ups by colour (§6.2); the trainers seen; whether `CraftRecipe` is blocked; the `C_SkillInfo` skills with their id (to fix those of Forever, §4.7). Never character names or GUIDs (SPEC-09 §6).
- **Demo** (M7.4, only with `professions` on): a fake Leatherworking 87 character with a route invented from the demo's recipes and fake inventory; nothing is read from the real game and *Create* does not call the game.
- **Traffic**: **zero**. M17 adds no sets, summaries, messages or fields; the budget of [SPEC-09 §7](SPEC-09-quality-release.md#7-shared-traffic-budget-m10) does not change. If the owner chooses to share the observed thresholds (Q95), the estimate and the measurement must be done first, in M17.3.

## 11. What stays out

- Routes, texts and tables of guides from other sites (PRF-02); Wowhead data; the client files (DBC).
- Any reading of other addons, even of prices (PRF-03).
- Buying materials, learning recipes, auctioning: Accord points, the player acts (PRF-08).
- A map with points or coordinates, arrows, gathering routes (only zone names).
- Professions beyond 300 and specialisations (*Gnomish*, *Goblin*, *Dragonscale*…): only as recipes, with no guided choice.
- Sharing the observations with the guild, until the owner chooses it (Q95).

## 12. Tests per step

| Step | File | Cases |
|---|---|---|
| M17.2 | `Tests/test_prof_tables.lua`, `tools/check_addon.py`, `tools/make_prof_tables.py --check` | the tables decode into the tool's rows; every table has source, commit and licence; no game text in the tables (only numbers and ids); a damaged table gives nil and a reason, never an error; off (or with `econ` off) nothing is decoded; the readers (trainers, ranks, recipe items, sources, places, fishing, nodes, skinning); the core rules; the credit in *About* without an address; the tool rebuilds the same tables from the same copy; the file is not touched by hand; no row from Wowhead or QuestieDB |
| M17.3 | `Tests/test_prof_route.lua`, `Tests/test_features.lua` | the route of a fake profession reaches 300 only with recipes the thresholds allow (M17.3 criterion); a skill-up moves to the next stretch, with no view open; orange and yellow according to §6.3; owned items consumed in order; without prices the fallback criterion; the ranks and the character level; observations tighten the thresholds and the estimate stays within the limits; *best recipe now*; Fishing + Cooking; the calls forbidden by §3.1 make the test fail; `professions` off and `econ` off |
| M17.4 | `Tests/test_levelling.lua`, `Tests/test_ui_m3.lua` | owned/needed equal to the M13.4 counts (M17.4 criterion); the guild bank apart; *Missing to the shopping list* brings the missing into the list; the page in the three themes; the demo |
| M17.5 | `Tests/test_prof_tracker.lua` | the tracker moves to the next stretch at the next level; *Create* with the call that succeeds, that is missing, that errors and blocked: never an error, the fallback selects the recipe (M17.5 criterion); Shift; off in combat; the remembered place; the tracker shows without Accord's window open |
| M17.6 | `Tests/test_gathering.lua` | every skill shows the band of the level and the one after (M17.6 criterion); the rule bands; the *not seen yet* node; the Forever skill log; no address in any text |

## 13. What remains to verify in the client

In the M17.7 test (`docs/checklists/M17.md`):

- the exit criterion: a crafting profession from its level to the next stretch, with bags, bank and an alt;
- `GetRecipeInfo` for **unlearned** recipes: are `relativeDifficulty` and `maxTrivialLevel` there? (R39);
- `CraftRecipe` from an Accord button: does it craft, is it blocked, does it want the click? Does the game show the "addon blocked" box with `ADDON_ACTION_FORBIDDEN`? And does `OpenRecipe` select the recipe in the game's window (R37); which window Forever shows (`ProfessionsFrame` or `TradeSkillFrame`) and whether the tracker sits next to it;
- the trainer window: the signatures of `GetTrainerServiceInfo`, `GetTrainerServiceCost`, `GetTrainerServiceSkillReq`;
- the tooltip of a recipe item and of a box with `C_TooltipInfo.GetItemByID`, and the tooltip and error of a gathering node (§4.5);
- `C_Map.GetMapPosFromWorldPos` and `GetAreaInfo` with the Classic-DB coordinates and ids (R38);
- Enchanting and smelting in the same window as the other professions (R39);
- the ids, name and description of Camping and Merchant's Favor in `C_SkillInfo` (§4.7);
- `WORLD_CURSOR_TOOLTIP_UPDATE` and the lines of `C_TooltipInfo.GetWorldCursor` for a node (the `leftText` field), which global strings the client uses in the tooltip, in the error and for boxes, and the target and spell of `UNIT_SPELLCAST_SENT` in a gathering (§4.5, M17.6);
- the trainer window (§4.4) is **not read**: no step until M17.7 delivers it, so `account.prof.trainers` stays empty, and the costs and levels come from the tables and from what the profession window shows;
- some estimated thresholds against the game's colours (R35), and the probability per colour (§6.2).
