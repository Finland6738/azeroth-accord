# SPEC-24: Builds

Specification of the **M18 extra** ([roadmap](../roadmap/M18-builds.md), steps M18.7–M18.14, before M19.2): the **Builds** destination of the rail, where the officers publish for every class, spec and content (**Raid**, **PvP**, **Questing**) the **talent build** drawn like the game's window, the recommended **equipment set**, the **stat priority** and the **guides** written in Accord. Members read them, copy the talent code and see which recommended items they already have. Each section names the step that delivers it; M18.14 is the in-game test and the release, to be asked of the owner (proposal `v0.18.1`, [ADR 0020](../adr/0020-one-version-per-milestone.md)). The choices that belong to the owner are in [SPEC-10](SPEC-10-risks-open-questions.md) (Q111–Q121, Q123), with a proposal that the code applies until the owner answers. The architecture decision is [ADR 0034](../adr/0034-builds-destination-talent-builds-stay-kit-in-one-new-set.md).

It is born from the guild builds of M15.6–M15.7 ([SPEC-19 §8](SPEC-19-community.md#8-the-guild-builds-m156m157)): the `builds` set, the Accord code `ACB1`, the shape of the trees from the client and the rule that Accord does not apply talents **stay those of SPEC-19**; this specification says what is added and what changes.

**Exit criterion** (M18.14, in the game):
- a member opens **Builds → Talent trees** on their class and *Raid* and sees the officers' build drawn like the game's window, with the tree background, the ranks and the arrows from the client, and the four point counts;
- an officer imports a Wowhead link and the same talents appear;
- in **Equipment** the member sees the recommended items with the game's tooltips and a mark on those they have;
- **Stats** and **Guides** show what the officers wrote;
- a `v0.18.0` client in the same guild keeps receiving the talent builds and nothing else.

Code names, fields and interface texts are in English (with the Italian translation in `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). Times are server times in seconds (`Compat.ServerTime()`); lengths are in UTF-8 **bytes**; every text written by a player goes through the cleaning of [SPEC-15 §4.4](SPEC-15-guild-handbook-loot.md#44-cleaning).

## 1. Principles

The trust rules of [ADR 0005](../adr/0005-trust-first-hand-records-and-officer-relays.md), the community principles ([SPEC-19 §1](SPEC-19-community.md#1-principles), COM-05, COM-06, COM-09) and what always stays out ([SPEC-00 §3](SPEC-00-vision-scope.md#3-what-stays-out-always)) apply. In addition:

| # | Rule | What it means here |
|---|---|---|
| BKT-01 | **Accord does not change talents or equipment** | no click, record or message leads to a call that chooses, buys, saves, loads or imports talents ([SPEC-19 §8.6](SPEC-19-community.md#86-accord-does-not-apply-talents), with the sole exception of §3.2), nor to one that wears, swaps or moves an item (`EquipItemByName`, `EquipItem`, `C_Item.EquipItemByName`, `PickupInventoryItem`, `PickupItem`, `PickupContainerItem`, `C_Container.PickupContainerItem`, `C_Container.UseContainerItem`, `UseItemByName`, `AutoEquipCursorItem`, `C_EquipmentSet.UseEquipmentSet`, `C_EquipmentSet.CreateEquipmentSet`, `C_EquipmentSet.SaveEquipmentSet`); the test replaces them in the mock client with functions that make it fail |
| BKT-02 | **Nothing of the game is distributed** | names, icons, texts and tooltips of talents, the background of the trees, the class icons, the names, qualities, icons and tooltips of items, the names of stats and slots are read **from the client** while playing (§3), so they follow the client's language (M23); none enters the code, the records or the atlas |
| BKT-03 | **Only IDs in records** | a set carries item numbers, never names or links; a priority carries fixed keys (§9.1), never names; no record carries an address |
| BKT-04 | **No site** | no view text names or links a site, except the feedback page; the Wowhead link (§6) is read only to make an `ACB1` code of it and is **not saved, not shown, not opened**; the guides have no links (§10.1) |
| BKT-05 | **Officers write** | builds, sets, priorities and guides are written by the Guild Master and the officers, with the authority of the handbook and of the M15 builds (BLD-01); members read, copy and compare |
| BKT-06 | **Nothing copied** | no guide, list, priority or build taken from sites or from other addons (COM-09: inspiration only, never read or used); the officers write their own |
| BKT-07 | **What one owns stays on the computer** | "you have it" is computed from the M13.4 inventory ([SPEC-17 §5.4](SPEC-17-guild-economy.md)) and from what the character wears, only on this computer: it enters no record, summary or message |
| BKT-08 | **Shared traffic does not grow** | a single new set, small and hand-written, delivered like the handbook (§7.6); the limit of [SPEC-09 §7](SPEC-09-quality-release.md#7-shared-traffic-budget-m10) stays what it is today |

## 2. The destination, the switch, the files

### 2.1 The `buildkit` switch

Everything this specification adds is behind a new switch, **`buildkit`**, in [`Core/Features.lua`](../../AzerothAccord/Core/Features.lua), **off** in steps M18.8–M18.13 and **on** from M18.14. M18.7 writes it here and changes no code; M18.8 adds it, with the comment line at the top of the file. `buildkit` requires `community` (`Features.REQUIRES`): the talent builds stay in the M15 `builds` set, which lives behind `community`.

- **Off**: the **Builds** destination is not visible and the M15 *Builds* page stays in Community **exactly as today** (same filters, same table, same side card); `/accord builds` opens that page; the `buildkit` set (§7) is not written, not accepted and not sent (`feature = "buildkit"` in the set's definition) and its summary does not go out (§12.2).
- **On**: the builds page **leaves Community** and the Builds destination appears in the rail; `/accord builds` opens *Talent trees*; the earlier `Config.VIEWS` ids (`builds`, `community:builds`) stay valid and open the new page.

*Implementation (M18.14)*: `buildkit = true` in `Core/Features.lua`. The tests of the M15 page (`Tests/test_builds.lua`, the Community part of `Tests/test_ui_m3.lua`, rule R29 of `Tests/test_talent_shape.lua`) and the mock `v0.18` clients of the cross-client tests (`released` in `Tests/test_buildkit.lua`, `Tests/test_stats.lua`, `Tests/test_guides.lua`) keep the switch off on purpose; `Tests/test_ui_shell.lua` and `Tests/test_locales.lua` see the destination in a member's rail, after Community.

The guild switch of M15 (`builds` in the `G` record of the `community` set, [SPEC-19 §2.2](SPEC-19-community.md#22-the-guild-and-player-switches)) applies to the **whole** destination: off from the guild, the destination is not visible and the client leaves both `builds` and `buildkit`. A `v0.18` client reads the same name and does not know `buildkit`: for it it turns off only `builds`, as today.

### 2.2 The destination and its five pages

The **tenth** destination of the map of [ui-style §9.11](ui-style.md#911-navigation-two-levels-owner-2026-11-27), added by the owner (2026-11-30, decision 1), **after Community and before Personal** (SPEC-10 Q111). The pages are tabs of the top row, with the Material Symbols icons chosen by the owner:

| Page (`Config.VIEWS`) | Icon | Content | Step |
|---|---|---|---|
| **Builds** (`build`) | `build` | for the chosen class and content, one card per spec with the build, the set, the top stats and the guides (§11) | M18.13 |
| **Talent trees** (`talents`) | `park` | the three trees of the build, drawn like the game's window (§5) | M18.8, M18.9 |
| **Equipment** (`gear`) | `apparel` | the recommended set, slot by slot, with "you have it" (§8) | M18.10 |
| **Stats** (`stats`) | `analytics` | the stat priority (§9) | M18.11 |
| **Guides** (`guides`) | `school` | the guides written by the officers (§10) | M18.12 |

The destination has the **`build`** icon (owner). `build`, `park`, `apparel` and `analytics` are not yet in the atlas (`school` is): M18.8 adds them with `tools/make_icons.py` (a new icon needs a **game restart**, `/reload` is not enough). Pages that do not yet have their step show an empty state saying what is coming ("Gear sets arrive in a later version."). The first opening goes to *Talent trees* until *Builds* (§11) exists, then to *Builds*.

### 2.3 The class list and the chips

The same in all five pages, so changing page does not change the choice:

- **The class list** on the left: `Widgets.SideMenu` ([ui-style §9.11](ui-style.md#911-navigation-two-levels-owner-2026-11-27), like the professions menu), 188 wide, one row per class in the order of `Specs.ORDER`, with the **class icon from the client** (§3.1) and the name in the class colour; on the right the number of builds of the class. Since 2026-12-01 (owner) all classes have the coloured icon and the name in the class colour, even without builds, and **the chosen class opens its specs below it** (indented rows with the spec icon, `BuildsShell.MenuItems`; since #372 they are **compact child rows**: 28 high, 16 icon and a smaller name, so they do not look like other classes; since #443 the selection background is on the **open class**, the chosen spec has its text in the teal `control-active` and the spec rows have a `control-active` veil on mouse-over ([SPEC-10 Q263](SPEC-10-risks-open-questions.md)); the list rebuilt after a click does not leave the highlight on the row that moved); in *Guides* the first is *All specs*. The Builds page (overview) shows only the classes. In the **narrow panel** of the Guild window and below 700 points it becomes a **menu** (`Widgets.Select` with the class icon), as decided with Q111.
- **The content chips**, in the toolbar: *Raid*, *PvP*, *Questing* and *Dungeons* only while at least one `dungeon` build of the chosen class exists (§4.1, Q112). *Questing* is the M15 `level` context, with the new label `BK_CTX_QUESTING` ("Questing", also in Italian); the record's value does not change. *Implementation (M18.8)*: `BUILDS_CTX_LEVEL` stays "Levelling", because with the switch off the M15 page must stay the **same** (§2.1); the M15 page disappears with the switch on, and with it the old word.
- **The spec chips**: since 2026-12-01 only in the narrow panel, where the class menu is not present; otherwise the specs are in the menu. The specs are those of `Specs.BuildOf`: the three trees plus the **builds' own specs** (`Specs.BUILD_EXTRA`, owner 2026-12-01): *Guardian* for the druid (Feral tree, tank, icon `Ability_Racial_BearForm`), *Smiter* for the priest (Holy tree, icon `Spell_Holy_HolySmite`), *Shockadin* for the paladin (Holy tree, icon `Spell_Holy_SearingLight`); Feral takes the icon `Ability_Druid_CatForm`. They apply only in the builds (talents, equipment, stats, guides): season rosters and groups stay on the three trees. A client up to `v0.19.x` refuses (`owner`) a record with these specs. Icons **[verify]** in the game.
- **The content chips** have the icon before the name (2026-12-01): Raid `dragon`, PvP `swords`, Questing `explore`, Dungeons `skull`.
- **At opening**: the character's class, *Raid*, and the character's spec (the tree with the most points, `TalentShape.Mine`) **if it has anything** in that content, otherwise the first spec that has (like M15.7). Until the player chooses, the default follows the data that arrives. The choice stays for the session (it is not saved).

### 2.4 New and changed files

| File | Content | Step |
|---|---|---|
| `UI/BuildsShell.lua` | the destination, the five tabs, the class list, the chips and the common choice; the pages waiting for their step | M18.8 |
| `UI/TalentTree.lua` (changed) | the tree drawn like the game's window (the `game` style; the M15 style stays for the M15 page): background, cells, ranks, arrows; read-only and in editing | M18.8, M18.9 |
| `UI/TalentsPage.lua` | the *Talent trees* page: the card, the builds menu, *Copy code*, *Open a code*, the point bar (M18.8 separates it from `UI/Builds.lua`, which stays the M15 page with its editor) | M18.8, M18.9 |
| `UI/Builds.lua` (changed) | the M15 page, hidden with the switch on; its editor until M18.9 gives the new page its own | M18.8, M18.9 |
| `Data/TalentShape.lua` (changed) | the shape of the other classes through the view configuration (§3.2) | M18.8 |
| `Data/WowheadLink.lua` | the reading of a calculator link (§6) | M18.9 |
| `UI/TalentEditor.lua` | the officers' editor on the trees (§5.2), with *Import from Wowhead* | M18.9 |
| `Data/TalentCode.lua` (changed) | the game's rules for the editor clicks (`CanAdd`, `CanRemove`, `Add`, `Remove`) | M18.9 |
| `Data/BuildKit.lua` | the `buildkit` set: sets, priorities, guides (§7) | M18.10–M18.12 |
| `UI/Gear.lua`, `UI/Stats.lua`, `UI/Guides.lua` | the *Equipment*, *Stats*, *Guides* pages and their editors | M18.10–M18.12 |
| `UI/BuildsOverview.lua` | the *Builds* page (§11) | M18.13 |
| `Tests/mock/88_traits.lua` (changed) | the mock view configuration (§3.2); the BKT-01 functions make the test fail | M18.8, M18.10 |

### 2.5 Bus events and local data

`BUILDKIT_CHANGED(id)` for each record of the new set (in addition to the M15 `BUILDS_CHANGED(id)`), `BUILDS_PICK_CHANGED()` when the chosen class, content or spec change. They are added to the header of `Core/Bus.lua`.

No schema migration. Local, only on this computer: the M18.13 notice ledger (*Implementation*: it is that of the notice centre, `GuildKey:Data().notify.seen.buildkit = { [id] = announced revision }`, as for every other module; a separate `GuildKey:Data().buildkit` is not needed) and, in M18.10, the **worn** part of the inventory (§8.3). *Delete guild data* (M6.1) removes `buildkit`. The **personal backup** (M7.5) takes nothing new: the records come back from the synchronisation.

## 3. What is read from the client

*Implementation (M18.8)*: the APIs used for the trees, the icons and the view configuration were checked in the dump: `C_ClassTalents.InitializeViewLoadout(specID, level)`, `C_ClassTalents.GetTraitTreeForSpec`, `C_ClassTalents.GetActiveConfigID`, `C_Traits.GetTreeNodes`, `C_Traits.GetNodeInfo`, `C_Traits.GetTreeInfo` (`uiTextureKit`), `C_SpecializationInfo.GetSpecializationInfo(…, classID)` (`icon`, `background`), `C_Texture.GetAtlasInfo`, `C_CreatureInfo.GetClassInfo`, `C_Spell.GetSpellTexture`, `InCombatLockdown` are there; these are **not** there (they stay **[verify]**): `Constants.TraitConsts.VIEW_TRAIT_CONFIG_ID`, the game's talent window (Accord looks at `PlayerSpellsFrame`, `ClassTalentFrame` and `PlayerTalentFrame`; the dump has `PlayerSpellsFrame_LoadUI`), `CLASS_ICON_TCOORDS`, the `classicon-<class>` atlas and the background file names (`Interface\TalentFrame\<background>-TopLeft` and the other three parts, if the `background` is not an atlas).

All read-only. The APIs are in the WoW Forever dump (`1.60.1`, build 70170; to consult, never copy, [ADR 0002](../adr/0002-wow-forever-target-and-api-dump.md)); those marked **[verify]** do not appear there or have not been tried on Forever, and M18.14 checks them.

### 3.1 Per page

| Page | What | From where |
|---|---|---|
| All | the icon and name of a class | `C_CreatureInfo.GetClassInfo(classID)` (name and `classFile`); the icon from the game atlas `classicon-<class>` **[verify]**, otherwise from the character-creation class texture with the game's coordinates **[verify]**; with neither, Accord's class badge |
| All | the icon and name of a spec | `C_SpecializationInfo.GetSpecializationInfo(index, false, false, nil, nil, nil, classID)` (`name`, `icon`); `GetSpecializationInfoForClassID` as a fallback; Accord's name (`SPEC_*`) if the client does not answer |
| *Talent trees* | the shape of the trees, the maximum ranks, the prerequisites | `Data/TalentShape.lua` of M15.6 ([SPEC-19 §8.4](SPEC-19-community.md#84-the-shape-of-the-trees-from-the-client-otherwise-from-an-open-source)); for the other classes also the view configuration (§3.2) |
| *Talent trees* | the **background** of each tree | the `background` of `C_SpecializationInfo.GetSpecializationInfo(…, classID)` (a texture name), otherwise the tree's `uiTextureKit` (`C_Traits.GetTreeInfo`) as an atlas **[verify]**; without, the theme surface with the spec name as a watermark |
| *Talent trees* | the icon, name and tooltip of a talent | the spell of the node's entry (`C_Traits.GetEntryInfo`, `C_Traits.GetDefinitionInfo`), `C_Spell.GetSpellTexture`, `C_Spell.GetSpellInfo`, `GameTooltip:SetSpellByID` with "In this build: rank 3/5" below (like M15.7) |
| *Talent trees* | the prerequisite arrows | the position from the node's edges (`visibleEdges`); drawn with the game's arrow texture if the client provides it **[verify]**, otherwise with Accord's lines |
| *Talent trees* | the character's level and points, for *Use my talents* | `UnitLevel("player")`, `C_Traits` of the active configuration (like M15.7) |
| *Equipment* | name, quality, icon, tooltip of an item | `C_Item.GetItemInfo(id)`, `C_Item.GetItemIconByID(id)`; until the client has the item, `C_Item.RequestLoadItemDataByID(id)` and the `ITEM_DATA_LOAD_RESULT` event, with a neutral cell and "Loading…" in place of the name; the tooltip `GameTooltip:SetItemByID(id)` |
| *Equipment* | the name of a slot | the game's global strings (`HEADSLOT`, `NECKSLOT`, `SHOULDERSLOT`, `BACKSLOT`, `CHESTSLOT`, `WRISTSLOT`, `HANDSSLOT`, `WAISTSLOT`, `LEGSSLOT`, `FEETSLOT`, `FINGER0SLOT`, `FINGER1SLOT`, `TRINKET0SLOT`, `TRINKET1SLOT`, `MAINHANDSLOT`, `SECONDARYHANDSLOT`, `RANGEDSLOT`) **[verify]**, Accord's text if one is missing |
| *Equipment* | what is worn | `GetInventoryItemID("player", slot)` at login and on `PLAYER_EQUIPMENT_CHANGED` (§8.3) |
| *Stats* | the name of a stat | the game's global strings of the table in §9.1 **[verify]**, Accord's text if one is missing |

No value read from the client enters a record (BKT-02, BKT-03).

### 3.2 The trees of the other classes: the view configuration

In M15 all the `C_ClassTalents` functions that prepare a configuration were forbidden ([SPEC-19 §8.6](SPEC-19-community.md#86-accord-does-not-apply-talents)), and the shape of the other classes came from `C_Traits.GetNodeInfo` with the character's configuration, which may not answer for another class (R29; question 5 of the M15.8 test is still unanswered).

**Decision (SPEC-10 Q116, proposal applied): `C_ClassTalents.InitializeViewLoadout(specID, level)` is allowed, only for drawing.** It prepares the game's **view** configuration, the way the talent window shows the tree of another class (for example when inspecting a player): it does not touch the character's talents or its saved configurations. The rules:

1. It is called **only** from `Data/TalentShape.lua`, only for a class **different** from the character's, only when that class's shape cannot already be read with the character's configuration, **out of combat** and **never** while the game's talent window is open (so Accord does not change what the player is looking at); at most **once per class per session**, with the `specID` of the class's first spec (`TalentShape.SPEC_IDS`) and level 60.
2. Then the nodes are read with `C_Traits.GetNodeInfo(configID, nodeID)` on the view configuration (`Constants.TraitConsts.VIEW_TRAIT_CONFIG_ID` **[verify]**: it is not in the dump). If it does not answer, the class falls back to the table of [SPEC-19 §8.4](SPEC-19-community.md#84-the-shape-of-the-trees-from-the-client-otherwise-from-an-open-source) (not distributed) or is shown without a tree, as today.
3. **All the other functions of SPEC-19 §8.6 stay forbidden**, including `C_ClassTalents.ViewLoadout` (it fills the view configuration with ranks: Accord draws the ranks itself, from the `ACB1` code). The mock client of `Tests/mock/88_traits.lua` records the calls to `InitializeViewLoadout` and the test checks rules 1–3; the others make the test fail (the M18.8 criterion).
*Since [#994](https://github.com/Finland6738/azeroth-accord/issues/994)*: the shipped table gives the shape of every class ([SPEC-19 §8.4](SPEC-19-community.md#84-the-shape-of-the-trees-from-the-client-otherwise-from-an-open-source)), so the view configuration only adds the spells (tooltips) of another class, under the same rules.

*Implementation (M18.8)*: `TalentShape.FromView` in `Data/TalentShape.lua`; without the view configuration constant the call is not made; in combat or with the talent window open it is not made and is retried at the next visit; the shape read this way has `source = "view"` and stays for the session; `/accord debug` counts the calls, the classes read and the reasons a call was not made. `Tests/test_builds_destination.lua` checks rules 1–3.

4. M18.14 checks in the game that, after opening the trees of all the classes, the character's talents, its configurations and the game's talent window are **as before** (R46). If they are not, the call is forbidden again and the other classes go back to the M15 rule.

## 4. The talent builds: what changes from M15

The builds stay **records of the `builds` set** of [SPEC-19 §8.1](SPEC-19-community.md#81-the-builds-set), with the same fields, the same `maxBytes` (768), the same rules BLD-01…BLD-05 and the same `ACB1` code (§8.3 of SPEC-19). So a `v0.15`–`v0.18` client keeps receiving them and showing them on its Community page (§12).

### 4.1 The contexts

| Context (`ctx`) | Chip | New builds | Notes |
|---|---|---|---|
| `raid` | *Raid* | yes | |
| `pvp` | *PvP* | yes | |
| `level` | *Questing* | yes | the M15 levelling context, renamed in the interface |
| `dungeon` | *Dungeons* | **no** | owner's decision 2: the builds already written stay (the `ctx` does not change, BLD-03, and a `v0.18` client would refuse a new value), they are read under the *Dungeons* chip, which appears only while the chosen class has at least one; an officer can edit them (title, note, code) or remove them, not create any (Q112) |

The editor (M18.9) offers only *Raid*, *PvP* and *Questing*. `Builds:Save` refuses a **new** build with `dungeon` (`ctx`); the receiver still accepts it (a `v0.18` client can write it), so the state converges. *Implementation (M18.9)*: the refusal applies only with the `buildkit` switch on, so with the switch off the M15 page stays as it is (§2.1); the reason is `context`.

### 4.2 The level of a Questing build

The level is **not saved**: a new field in the `builds` record would make every `v0.15`–`v0.18` client refuse the record (`Builds.ValidRecord` refuses fields it does not know). The page shows as **level** what is needed, **points spent + 9** (like M15), and in the editor the officer chooses a level from 10 to 60 only to see *Available* while clicking (Q121). Raid and PvP are always at level 60, with 51 points.

### 4.3 The limits

They stay those of M15: at most **5** builds per class, spec and content and **100** for the guild (`Builds.PER_SLOT`, `Builds.MAX`); 20 revisions an hour per author (BLD-04). With more builds for the same spec and the same content, the page shows a **builds menu** (the title and the author), the most recent first.

## 5. The *Talent trees* page (M18.8, M18.9)

### 5.1 Read-only (M18.8)

Next to the class list, a card with:

- **At the top**: the build's title, the spec and the author with the time of the last change; the builds menu (§4.3) if there is more than one; on the right *Copy code* (the page's filled button, the M15.7 copy box) and *Open a code* (text button).
- **The three trees side by side**, like the game's window: for each tree the spec name and the points spent in the tree at the head, the client's **background** (§3.1) dimmed so the cells can be read, and the shape grid (rows and columns of SPEC-19 §8.4). Each talent is a square cell with the **client's icon** and at the bottom right the **rank `n/m`**: the build's talents with the border and the rank in `accent`, at maximum in `ok`; the others dimmed (grey icon, rank `0/m` in `text-3`). The prerequisite **arrows** go from the required talent to the one that requires it, lit if the build has both. The tooltip is the game's with "In this build: rank n/m".
- **The point bar**, under the trees, four numbers in mono as in the calculator: **Level** (60, or points + 9 for *Questing*), **Available** (level − 9), **Spent** (the sum of the ranks), **Remaining** (*Available* − *Spent*). Below, the build's note and "Accord never changes your talents: you pick them in the game." (`BUILDS_NEVER_APPLIED`).
- **Without a tree** (the client does not give the shape, code of other trees R28, code that does not fit): the card says so with the M15 text and still shows note and code.
- **Without a build** for the choice: the M15 empty state ("No build for this choice…") and, for officers, *New build*.
- **Space**: the cells are 40 points with 10 between them; if the card is narrower, the cells shrink down to 28; in the narrow panel of the Guild window, if three trees do not fit even so, the card shows one tree at a time with three chips (the specs) above, and the *Pop out* hint.
- **Client trees** (#392): when the client gives a single tree per class, it is cut into three with the pair of `posX` jumps that leaves three trees of **at most 4 columns** (`TalentShape.Cuts`; an empty column inside a tree no longer splits it), or into equal thirds; a shape with a tree of fewer than 3 talents or wider than 4 columns is refused and **does not stay in the session cache**, so a later read may give the whole trees. The three panels have **the same width** (the columns of the widest tree, `TalentTree.GameColumns`), so the names are not cut.
- *Implementation (M18.8)*: officers also have *New build* and *Edit*, which open the M15.7 window on the page's choice until M18.9 brings the editor into the trees. The client background is dimmed to 35 %; the arrows are a line and a head (`arrow_down`, `chevron`, `arrow_left` of the atlas), lit in `accent` if the build has both talents; the rank at maximum is in `ok`. One tree at a time even outside the Guild window when the card is narrower than three trees at 28 points.

### 5.2 The editor (M18.9)

For officers, *New* (tonal) and *Edit* open the same trees in **editing**, with title, note, content (*Raid*, *PvP*, *Questing*; fixed in *Edit*, BLD-03), spec and, for *Questing*, the level (§4.2):

- **click** adds a rank, **right-click** removes one; with *Shift* the click goes to maximum and the right-click to zero;
- the **game's rules** apply while clicking: 5 points per row in the same tree before the next row, the required talent at maximum rank, at most *Available* points; a click that would break them does nothing and the bar says why for two seconds; removing a rank that another talent requires is not possible (as in the game);
- *Use my talents* and pasting an `ACB1` code stay, with the M15 warnings and *Save anyway* when the pasted code breaks the rules;
- **Import from Wowhead** (§6);
- *Save*, *Cancel* with **Confirm** if there are changes, *Save over it* if another officer saved in the meantime, no opening in combat (like M15.7). *Remove* with **Confirm**.
- **Like the game's talent window** (owner, 2026-12-02, on a screenshot of the game): the three panels share **the whole width**, a third each, with the cells in the centre; above each panel the **spec icon** with the tree's points in a small badge on the corner and the **name** (also in the members' read-only page); at the top right of the editor the **Unspent talents** / *Talenti non spesi* counter (the *Available* points minus those spent: 51 at 60, level − 9 for *Questing*), which goes down at every click, in `ok` at zero and in `err` below zero. The four-count bar stays only in the members' page.
- **Save only with all points spent** (owner, 2026-12-02): *Save* is off while points remain (or, for *Questing*, there are too many for the level) and the status line says how many (`BK_SAVE_UNSPENT`, `BK_SAVE_OVER`); it also applies to a pasted code, *Use my talents* and the Wowhead import. Without trees from the client (only code and note) it is not counted and *Save* stays as before. Members see the builds read-only; the GM and officers create as many as they want per class, spec and content.
- **Height** (#392): the cells shrink down to 28 points also to fit the visible **height** of the editor page (`TalentEditor.VIEW`, 494 points: a tree of 11 rows at 40 points is 590 high); what remains below (note, code) is reached with the wheel or the **scroll bar** on the right (`Widgets.ScrollBar`).

No button applies, saves or loads talents in the game (BKT-01).

*Implementation (M18.9)*: the editor is a window (`UI/TalentEditor.lua`, `AzerothAccordTalentEditor`, 980 × 720) over the page, with the chosen class in the list on the left; the trees are those of the page (`TalentTree.New(…, { game = true, onCell })`): in editing each cell has a state layer and the game's tooltip adds "Click: add a rank. Right-click: remove one. With Shift: all of them."; read-only the cells have no click. Above the trees title, content, spec and, for *Questing*, the level; below the four-count bar, the why line (two seconds), the warnings of a pasted code, the note, the code field (it follows the clicks) with *Use my talents* and, next to it, *Import from Wowhead*. The rules are in `Data/TalentCode.lua` (`CanAdd`, `CanRemove`, `Add`, `Remove`); removing a rank is also refused when a talent further down would lose its row's points (as in the game). The level of a *Questing* build in *Edit* starts from points + 9. A new build takes the class of a pasted code or link; in *Edit* a code or link of another class is refused. After *Save* the page shows the saved build. The M15.7 window stays only for the M15 page (switch off).

## 6. Importing a Wowhead calculator link (M18.9)

Owner's decision 4: an officer pastes a link of the Wowhead talent calculator for WoW Forever and Accord makes a build of it. Example given by the owner: `https://www.wowhead.com/forever/talent-calc/druid/vgakgd5532220115001351--550311_t0/0BACDEhFjKpRsQ2BDeAf`.

### 6.1 What is read from it

The format is **not documented** (R45): the reading below is a hypothesis to confirm in M18.9 with the example links whose build the owner checks on the site. Only the text the officer pastes is read; Accord does not contact the site (it could not) and uses no data of the site.

1. **Shape**: the text, spaces removed, must contain `talent-calc/<class>/<build>`; the domain and the part before `talent-calc` do not matter (Q113). `<class>` is the English class name in lowercase (`warrior`, `paladin`, `hunter`, `rogue`, `priest`, `shaman`, `mage`, `warlock`, `druid`) and gives the token. Another class or none: "This is not a talent calculator link".
2. **The ranks**: from `<build>` what follows the first `_` is removed (in the example `_t0`) and what follows the first `/` (in the example `0BACDEhFjKpRsQ2BDeAf`, perhaps the order of the points); then the leading letters (in the example `vgakgd`). What remains is `<tree 1>-<tree 2>-<tree 3>` (in the example `5532220115001351`, empty, `550311`: 36 + 0 + 15 = 51 points): one digit per talent, in the tree's **row then column order** (the same as [SPEC-19 §8.3](SPEC-19-community.md#83-the-accord-code)), trailing zeros omitted, the trees in the game's order (`Data/Specs.lua`).
3. **The ignored parts** (the leading letters, `_…`, `/…`) are not used: the window says "Some parts of the link were not read: the order of the points and the settings of the site." when there are any.
4. **Check against the client's shape**: each digit goes onto the talent at the same position in the shape of `TalentShape.Of(class)`; a tree with more digits than its talents, a rank above the maximum, more than 51 points or a class without a shape refuse the link with the reason ("The link has more talents than the game's tree", "A rank is above the talent's maximum", "More than 51 points", "Your game does not give the talent trees of this class"). The game's rules (rows, prerequisites) are shown as warnings, as for a pasted code.
5. **Result**: an `ACB1` code in the editor's code field and the tree that updates; the spec follows the tree with the most points until the officer chooses it. The officer saves as for any build.

### 6.2 The link does not stay

The link is **not saved** (neither in the record, nor in the local data, nor in the editor's history), **not shown** after reading (the field empties) and **not opened** (BKT-04). It does not enter `/accord debug` or the reports. The saved build no longer depends on the site: a change of the format breaks only the import, never the builds already written (R45).

### 6.3 The tests

M18.9 asks the owner for at least **two links of two classes** with the ranks the site shows (talent by talent), and makes them the fixtures of `Tests/test_wowhead_link.lua`: the link imports at the site's ranks (the M18.9 criterion); a damaged link, one of another class or of another game of the site (for example without `forever`, if the shape does not fit) says why. If the examples show that the order of the digits is not row and column, M18.9 corrects §6.1 with the true order and writes it here. The **game's export code** is not part of this milestone (SPEC-10 Q114).

*Status (M18.9)*: the reading of §6.1 is in `Data/WowheadLink.lua` (`Read`, `Import`) and is still **the hypothesis**: the owner's only example link (the druid above) reads as 36/0/15 (`5532220115001351`, nothing, `550311`), but the ranks the site shows for that link have not yet been confirmed and the link of a second class is missing. The fixtures of `Tests/test_wowhead_link.lua` have the druid link and a hand-written warrior link in the same shape; when the owner gives the site's ranks and a second link, they are added there (`LINKS` table) and, if the order does not fit, §6.1 is corrected (SPEC-10 Q113). A text of more than 512 bytes is not a link. A query (`?…`) or a fragment (`#…`) count as unread parts. The messages are those of §6.1, plus "More than 51 points" with the number.

## 7. The `buildkit` set (M18.10–M18.12)

### 7.1 One set, three record types

Sets, priorities and guides live in **a single new set**, `buildkit`, with its summary (§12.2): one and not three, because every new summary adds a field to the `BHELLO`, which is already close to the limit (§12.2, Q117). The talent builds do **not** enter it: they stay in `builds` (§4).

| Type | Id | One per | Born in |
|---|---|---|---|
| Equipment set | `S:<CLASS>:<SPEC>:<ctx>` | class, spec and content | M18.10 |
| Stat priority | `P:<CLASS>:<SPEC>:<ctx>` | class, spec and content | M18.11 |
| Guide | `G:<n>` (`n` the creation time in seconds, like `T:<n>` of the builds) | — | M18.12 |

The id of a set and of a priority is **fixed** per class, spec and content: two officers writing the set of the same spec at the same time write the same record, and `Store.Compare` wins (§7.5), instead of leaving two sets. `<ctx>` is `raid`, `pvp` or `level` (never `dungeon`, §4.1).

`id`, `author`, `rev` and `time` are those of every record ([SPEC-02 §3](SPEC-02-network-protocol.md#3-data-sets)): `rev` is the record's revision, as for the handbook pages. A record with fields the type does not have is refused (`owner`).

### 7.2 The equipment set

| Field | Values | Notes |
|---|---|---|
| `title` | 0–40 bytes | "Molten Core, first weeks" |
| `note` | 0–300 bytes, at most 6 lines | |
| `g` | list of at most **17** texts `<slot>:<item>[,<alt>[,<alt>]][:<note>]` | `<slot>` is the game's slot number (1 head, 2 neck, 3 shoulders, 5 chest, 6 waist, 7 legs, 8 feet, 9 wrists, 10 hands, 11–12 fingers, 13–14 trinkets, 15 back, 16 main hand, 17 off hand, 18 ranged; never 4 shirt or 19 tabard), each at most once; `<item>` and the up to **two alternatives** are item numbers from 1 to 9 999 999; `<note>` 0–32 bytes ("Ragnaros", "Crafted: Blacksmithing"), without newlines |
| `del` | `true` | removed: no other field (§7.5) |

A slot without an item is not in the list. An item twice in the same slot is refused; the same item in two slots (two identical rings) is allowed: the game will tell whoever wears it. Accord does not check that the item goes in that slot (the client may not have it yet): the editor checks it with `C_Item.GetItemInfoInstant` (its `itemEquipLoc`) when available and warns ("This item does not go in this slot").

**Estimate** (`Config.EstimateSize`): 17 full slots with two alternatives and the full note about **1.9 KB** with title and note at the maximum; a typical set (17 slots, few alternatives, short notes) about 1 KB. Type limit **2048 B**, measured in M18.10.

*Implementation (M18.10)*: `Data/BuildKit.lua`. **Measurements** (`Tests/test_buildkit.lua`): the fullest set (17 slots, two alternatives each, notes of 32 bytes, title and note at the maximum) is **1704 B**, a typical set (17 slots, one alternative in four, a note in three) **589 B**; the 2048 B limit stays. The `g` rows are written in the order of the character window (§8.1), so two officers writing the same set write the same text. A number with leading zeros, a sign or an empty note after `:` are refused. The `P:` and `G:` ids are refused (`owner`) until M18.11 and M18.12 add them: the switch is off everywhere until M18.14, so no client writes them. The editor checks the slot with `C_Item.GetItemInfoInstant` (`Compat.Item.EquipLoc`, in the dump) and warns without refusing.

### 7.3 The stat priority

| Field | Values | Notes |
|---|---|---|
| `note` | 0–200 bytes, at most 4 lines | |
| `s` | list of **1–12** texts `<key>[<rel>][:<note>]`, in order | `<key>` from the table of §9.1, each at most once; `<rel>` is the relation with the stat **after**: `>` (more important), `>=` (a little more important) or `=` (equal); missing only on the last; `<note>` 0–20 bytes ("up to 9%", "cap 315") |
| `del` | `true` | removed |

Estimate with 12 rows and full notes about **900 B**; type limit **1024 B**, measured in M18.11.

*Implementation (M18.11)*: `Data/BuildKit.lua` (`SavePrio`, `RemovePrio`, `Prio`, `ValidPrio`). **Measurements** (`Tests/test_stats.lua`): the fullest priority (12 stats with notes of 20 bytes, the note of 200 bytes on 4 lines) is **794 B**, a typical one (5 stats, one note) **237 B**; the 1024 B limit stays. The receiver accepts a key it does not know if it is made of 1–12 capitals or digits and starts with a letter (`MASTERY`): it shows it as it is; the writer uses only the 24 keys of §9.1 (`stat`). The relation is written `>`, `>=` or `=`; every row except the last has one, the last does not (`SavePrio` removes that of the last row); a key twice, an empty note after `:` or a different relation are refused (`owner`). A removed priority stays a `del` record like a set (BKT-12). The editor's reasons are those of the sets plus `stat`, `twice`, `relation`, `statnote` and `many`.

### 7.4 The guide

| Field | Values | Notes |
|---|---|---|
| `cls` | the class token | fixed after creation (`locked`) |
| `spec` | the key of a spec of the class, or `ALL` | |
| `ctx` | `raid` \| `pvp` \| `level` \| `all` | `all` for a class guide that applies to every content |
| `title` | 1–40 bytes | |
| `body` | 0–**3000** bytes | the handbook format ([SPEC-15 §4](SPEC-15-guild-handbook-loot.md#4-the-text-format-m113)): `#` and `##` headings, paragraphs, lists; **without links** (§10.1) |
| `order` | integer 1–99 | the position in the class list; on a tie, the title |
| `created` | time | fixed |
| `del` | `true` | removed |

Estimate with the full body about **3.3 KB**. The set's `maxBytes` is therefore **4096** (the largest type); `BuildKit.Owner` checks the limit of each type.

*Implementation (M18.12)*: `Data/BuildKit.lua` (`SaveGuide`, `RemoveGuide`, `Guide`, `Guides`, `CheckGuide`, `ValidGuide`, `HasAddress`). **Measurements** (`Tests/test_guides.lua`): the fullest guide (40-byte title, 3000-byte body) is **3244 B**, within the set's 4096 B (`BuildKit.GUIDE_BYTES`). The id is `G:<n>` with `n` the creation time; two guides in the same second take the next number (like the M15 builds), `created` stays the true time. Title and body go through `HandbookText.Clean` at save time (a pasted item link becomes `[name]`); the receiver wants an already clean title and body (`Handbook.IsClean` and equal to `Clean`), without addresses (§10.1), `order` integer 1–99, `created` not after `time`; a removed record has no other fields. `spec` is `ALL` for all specs, `ctx` is `all` for all contents.

### 7.5 Limits, authority and conflicts (BKT-09…BKT-14)

| Limit | Value | Constant |
|---|---|---|
| Sets | one per class, spec and content: at most **81** (9 × 3 × 3) | from the id |
| Priorities | one per class, spec and content: at most **81** | from the id |
| Live guides | at most **40** for the guild and **8** per class | `BuildKit.GUIDES_MAX`, `BuildKit.GUIDES_PER_CLASS` |
| All guide bodies | **48 000** bytes | `BuildKit.GUIDES_TOTAL` |
| Revisions per author | **30** an hour, like the handbook | `BuildKit.WRITES_PER_HOUR` |

- **BKT-09 Officers write.** The Guild Master and the officers (`BuildKit.WRITERS = "officers"`, like `Builds.WRITERS`), with NET-12 and `authorAny`: every officer edits any record, which stays valid if the author loses their rank. A member does not write: `authority`, even against a forged client (the M18.12 criterion, "a member cannot write one").
- **BKT-10 Shape.** The ids, fields and limits of §7.2–§7.4; the class among the known tokens and the spec among its own (or `ALL`); the texts go through the cleaning of SPEC-15 §4.4; a guide with an address is refused (§10.1); otherwise `owner`.
- **BKT-11 Transitions.** `cls`, `ctx` and `created` of a guide do not change (`locked`); a spec can be changed (from a spec to `ALL`). Sets and priorities have class, spec and content in the id.
- **BKT-12 Removing.** `del = true` is accepted like any revision. A removed set or priority stays forever as a small record (about 60 B; at most 162), so it does not come back from an offline client; it is rewritten with a higher `rev`, that is, only on purpose. A removed guide stays **30 days**, then is forgotten (like a removed build).
- **BKT-13 Conflicts.** `Store.Compare` wins (the highest `rev`, then the `time`, then the author). The editor remembers the `rev` it started from: if at save time the record has changed, it says "Changed by <name> while you were editing" and asks for *Save over it* (like the M15 builds and the handbook, [SPEC-15 §3.5](SPEC-15-guild-handbook-loot.md#35-revisions-and-conflicts)). Past revisions neither travel nor are kept.
- **BKT-14 Beyond the limits.** `BuildKit:Save` refuses first (`limit`, `size`, `rate`) and the editor says so. A receiver of a guide beyond `GUIDES_MAX`, `GUIDES_PER_CLASS` or `GUIDES_TOTAL` keeps it (the state must converge) but the page shows the first ones by `order` and tells the officers, like the handbook (§3.2 of SPEC-15).

*Implementation (M18.12)*: BKT-11 is `BuildKit.Transition` (the set's `transition`): for a guide, class, content and `created` are fixed (`locked`), and a removed guide does not reopen even with a higher `rev` (`locked`; an older revision is just `older`). BKT-12 is `BuildKit.Expired` (the set's `expires`): a removed guide is forgotten after 30 days (`GUIDE_KEEP_REMOVED`) and an older removal is not taken (`expired`); removed sets and priorities stay (`keepDeleted`). BKT-14: the live guides are sorted by `order`, title and id, and counted in this order; the one that exceeds 40 in the guild, 8 in its class or the 48 000 bytes of all bodies stays in the client (the state converges, no refusal) but is not shown; officers read under the list how many there are ("%d guides are over the guild's limits and are not shown"). `SaveGuide` refuses first with `limit` (40 or 8) or `total`.

### 7.6 Delivery: like the handbook

The worst case of the set is large: 81 sets of 2 KB, 81 priorities of 1 KB and 48 KB of guides are about **290 KB** of records (about 150 KB on the wire, compressed), against the 68 KB of the 100 builds measured in M15.6. Sent by whisper to every new client, like the builds, they would exceed the first-exchange ceilings of [SPEC-09 §7](SPEC-09-quality-release.md#7-shared-traffic-budget-m10). So `buildkit` is delivered **from the start like the handbook** ([SPEC-15 §3.6](SPEC-15-guild-handbook-loot.md#36-synchronisation)):

- **never by whisper to each**: whoever is behind asks with a `REQ` with `s = "buildkit"`, the author's key and `g = 1`, after a random 5–20 s and not before **10 minutes** from login (`HB_REQ_AFTER`); the answer goes on `GUILD`, once for all those waiting for the same author; whoever answers ignores for 60 s another request for the same author;
- a `REC` carries a record if it exceeds 1 KB, otherwise several records up to 2.5 KB, compressed, in `BULK`;
- the pages ask on demand (`Sync:RequestSet("buildkit", author)`, answer by whisper only to whoever asks) for a record the summary says exists but the client does not yet have, when the player opens it.

M18.10 measures the first exchange in the simulator (§12.3); if the numbers said whisper is enough, it stays on `GUILD` anyway (less traffic for the guild).

*Implementation (M18.10)*: in `Net/Sync.lua` the summary is an entry of `Sync.OWN` with `asked = true` (`bk`, `bkb`, `[`): it is exchanged like the others of `Sync.OWN` but its records are never pushed; whoever is behind asks with `REQ { s = "buildkit", g = 1 }` after `HB_REQ_DELAY` and not before `HB_REQ_AFTER` from start, and whoever can deliver (the author's account or an officer) answers on `GUILD` once a minute per author (`HB_SERVED`), with the handbook code made general. A local change goes out on `GUILD` after the batch, like any other. `/accord debug` counts the requests and the answers (*builds kit*). The on-demand request of a page (`Sync:RequestSet`) is not needed yet: the page shows what the summary brought.

### 7.7 The guides: on request, when the page is opened (M18.12, SPEC-10 Q123)

Measured in M18.12, guides delivered like the rest (§7.6) bring the typical use (27 sets, 27 priorities, 15 guides of about 1.8 KB) **over the ceilings** of the first exchange of [SPEC-09 §7](SPEC-09-quality-release.md#7-shared-traffic-budget-m10): 77 B/min of kit messages per client, average 627 B/min (ceiling 600), busiest client 4245 B/min (ceiling 2560); with 5 minutes between two answers of the same author still 603 and 3478. The guides are about 27 of the 49 KB that every wave of arrivals receives. So, pending the owner's answer (SPEC-10 Q123):

- the guides are **in no summary** (`place` of `Net/Sync.lua` skips them): `bk` summarises only sets and priorities, which stay in the `GUILD` waves of §7.6;
- when the player opens *Guides*, or chooses another class there, the client asks for **the guides of that class** (`Sync:RequestGuides(cls)`) with `REQ { s = "buildkit", gc = class, gd }` by **WHISPER** to **one** officer online chosen at random (never itself); `gd` lists the guides of the class it holds as `"<n>:<rev>"` (at most 120); the officer answers by WHISPER, **only to whoever asks**, with the guides of the class the requester does not have or has older, and the removals of those it listed; if within 10 seconds nothing arrives (the officer does not have them, or has nothing new) the next one is asked, at most five; an officer answers at most 3 requests per sender every 5 minutes; the client does not request the same class before 5 minutes (`GUIDES_COOLDOWN`), except on purpose. Asking for one class only, and not all, is what keeps the cost low: a guide costs about 1 KB on the wire for each reader (measurements in §12.3);
- while the answer arrives the page shows the copy already held and, under the list, "Asking an officer for the latest guides…" (at most 10 seconds); with no officer online, "No officer is online: these are the guides received before.";
- a saved guide still goes out **once on `GUILD`** after the batch, like any local change: whoever is online receives it at once;
- the consequence: a player who never opens *Guides* does not receive them; whoever opens it sees the guides of a class after a few seconds the first time; an officer receives the other officers' guides when online at save time or when they open the page, so the officer asked may have only some of them (the next attempt, at random, may find another).

The alternative the owner can choose is to keep the guides in the waves of §7.6 and **raise the ceilings** of the first exchange of this set, as in Q122.

## 8. The *Equipment* page (M18.10)

### 8.1 What it shows

Next to the class list, a card with the set's title and note, the author and the time, and the slots in **two columns like the character window**: on the left head, neck, shoulders, back, chest, wrists; on the right hands, waist, legs, feet, two fingers, two trinkets; below, main hand, off hand, ranged. Each slot is a row 44 high:

- the client's **icon** (36 points, with the border in the quality colour), the **name** in the quality colour, below the slot name (§3.1) and the officer's note in `text-2`;
- the **alternatives** as two small icons (24) on the right, with their tooltip;
- the **"you have it"** mark (§8.3): filled `check_circle` in `ok` on the icon, and in the tooltip where ("Equipped", "In your bags", "In your bank", "In your mail", "On <character>"); an owned alternative has the small mark;
- the **game's tooltip** (`GameTooltip:SetItemByID`) when passing over the row; *Shift+click* puts the item link in the open chat (the game makes the link from the ID: Accord does not save it).

An empty slot shows the game's empty cell and "—". At the top, **"You have 9 of 17"** (the slots with the main item or an alternative owned). Without a set for the choice: "No gear set for this choice yet." and, for officers, *New gear set*.

*Implementation (M18.10)*: `UI/Gear.lua` (`ns.GearView`). "You have 9 of 17" counts on the slots **written** in the set ("Ne hai 2 su 4" for a set of four slots, in the Italian locale). The cell border is in the game's quality colour (`ITEM_QUALITY_COLORS`, which does not change with the theme); until the client has the item the border is `border-subtle` and the name "Loading…" in `text-3`, and `GET_ITEM_INFO_RECEIVED` redraws the page. The officer's note sits next to the slot name ("Collo · Onyxia", in the Italian locale). The "you have it" mark is `check_circle` in `ok` (the atlas has no filled `check_circle`); an item that only another character of the account has gets `switch_account` in `text-3`, so the two are told apart by shape and not only by colour. The small alternative icons (24 points) respond over 32 points, the minimum area of ui-style §9.5. Under a card 520 points wide the slots go in one column. The page has no filled button: officers have *Edit* (outlined) or *New gear set* (tonal); the main action is the editor's *Save*. Under the slots: "Shift+click an item to put its link in the chat. Accord never equips an item: you change your gear in the game.".

### 8.2 The editor (officers)

*New gear set* / *Edit* opens the same layout in editing: in each slot a field where the officer puts an item with **Shift+click on its link** (bags, chat, loot, character window: the `HandleModifiedItemClick` / `ChatEdit_InsertLink` hook **[verify]**, active only while an editor field has focus; only the number read from `item:(%d+)` is kept) or by writing the **number**; two fields for the alternatives and the 32-byte note. *Clear* empties a slot. Title, note, *Save*, *Cancel*, *Remove*, the conflicts of BKT-13. Class, spec and content are those chosen in the page.

*Implementation (M18.10)*: a window (`AzerothAccordGearEditor`, 820 × 720, `ns.GearEditor`) with title and note at the top and a 40-point row per slot, in the order of the page: the slot name, the warning mark, the item, two alternatives, the note and *Clear* (icon button). The hook is `hooksecurefunc("ChatEdit_InsertLink", …)`, installed at first opening; a link pasted into a field becomes its number when the field loses focus. An alternative without an item or a field that is not a number says "A field does not hold an item number…". *Save over it* saves over the revision that arrived in the meantime; *Cancel* and *Remove* ask for *Confirm*; no opening in combat; with the role lost the window closes.

### 8.3 "You have it": only on this computer

It is computed with `Inventory:Count(item, { alts = true, mail = true })` of M13.4 (bags, bank, mail of the character, the account bank and the alts of the same realm and faction) plus the **worn part** (Q120):

- M18.10 adds to each character's inventory `worn = { [slot] = item }` and `wornAt`, read with `GetInventoryItemID` at login and on `PLAYER_EQUIPMENT_CHANGED` (after 2 s, collected), IDs only; local like the rest of the inventory (in M19.3 it moves with it to the personal file, [SPEC-23 §3.1](SPEC-23-personal.md#31-the-azerothaccordpersonaldb-file));
- the connected character counts as **"you have it"**; another character of the account as **"On <name>"** (in the tooltip, the mark dimmed), because a bound item does not pass from one character to another;
- the age of the read (bags, bank, mail) is in the tooltip when it exceeds a day, as in M19.

None of this enters a record, a summary or a message (BKT-07); `/accord debug` says only how many set items were checked.

*Implementation (M18.10)*: `Data/Inventory.lua` reads `worn` with `Compat.Container.Worn()` (`GetInventoryItemID("player", 1–19)`) at login and `Inventory.WORN_DELAY` (2 s) after the first `PLAYER_EQUIPMENT_CHANGED`, never in combat (it waits for `PLAYER_REGEN_ENABLED`); it depends, like the rest of the inventory, on the `econ` switch. `Inventory:Count` gives `worn` (the connected character) and `wornBy` (the other characters), **never** inside `owned`: a worn item is not a shopping-list material. `BuildKit:Have(item)` gives where the connected character has it (worn, bags, bank, mail, account bank), the age of the read beyond a day and the names of the other characters that have it (the name without realm, in the tooltip "Ce l'ha un altro personaggio: …", in the Italian locale).

## 9. The *Stats* page (M18.11)

### 9.1 The stat keys

A **fixed** list of keys (Q119), with the name from the client (the global strings of item tooltips and of the character window **[verify]**, Accord's text if missing):

| Key | Stat | Key | Stat |
|---|---|---|---|
| `STR` | Strength | `SP` | Spell power (damage) |
| `AGI` | Agility | `HEAL` | Healing power |
| `STA` | Stamina | `SCRIT` | Spell crit |
| `INT` | Intellect | `SHIT` | Spell hit |
| `SPI` | Spirit | `MP5` | Mana per 5 seconds |
| `AP` | Attack power | `ARMOR` | Armor |
| `RAP` | Ranged attack power | `DEF` | Defense |
| `CRIT` | Crit | `DODGE` | Dodge |
| `HIT` | Hit | `PARRY` | Parry |
| `HASTE` | Haste | `BLOCK` | Block |
| `WSKILL` | Weapon skill | `BLOCKV` | Block value |
| `DPS` | Weapon damage per second | `RES` | Resistances |

A key that the receiving client does not know (added in a later version) is shown with the key itself and does not refuse the record: the list can grow without breaking old clients.

*Implementation (M18.11)*: `BuildKit.STAT_GLOBALS` gives for each key the game's global strings to try in order (for example `SPELL_STAT1_NAME`, then `ITEM_MOD_STRENGTH_SHORT` for `STR`); the first one the client has wins, provided it is a simple name (at most 40 bytes, without `%` or `|`: a game format string like "%d Armor" is not a name). **[verify]**: none of these strings is in the dump, which lists only functions; M18.14 checks the names in the game. If the client has none, Accord's word applies (`BK_STAT_<key>`, in `enUS.lua` and `itIT.lua`).

### 9.2 The page

A card with the note and the priority as **one row per stat**: the order number, the name, the note in `text-2`, and between one row and the next the relation in large type (`>`, `≥`, `=`); equal stats (`=`) sit in the same band. Officers have *Edit*: the rows with *Move up*, *Move down*, *Remove*, the relation menu and the note; *Add stat* from a menu of the keys not yet used; *Save*, the conflicts of BKT-13. Without a priority: "No stat priority for this choice yet.".

*Implementation (M18.11)*: `UI/Stats.lua` (`ns.StatsView`, `ns.StatsEditor`). The card has the title "Stat priority" and below spec, content, author and day; rows 40 high with the rank in `accent`, the name (in `text-2` if the key is unknown) and the note. Stats linked by `=` have the same band (`surface-2`) and the **same rank**; inside the band, between two rows, "=" with "as important as the next"; between two bands the large symbol (`>` or `≥` in `accent`) with the words ("more important than the next", "a little more important than the next"): the relation is never said only with the symbol or the colour. No filled button in the page: *Edit* (outlined) or *New stat priority* (tonal). The editor is a window (`AzerothAccordStatsEditor`, 680 × 720): the note (200 bytes), then one row per stat with the rank, the name, the relation menu (nothing on the last row), the 20-byte note and the icon buttons *Move up*, *Move down*, *Remove* (with tooltip; moving swaps stat and note, the relations stay in place); below, *Add stat* while the rows are fewer than 12 (the row before a new one takes `>`). *Save* is the only filled button; *Save over it*, *Cancel* and *Remove* ask for *Confirm*; no opening in combat; with the role lost the window closes.

## 10. The *Guides* page (M18.12)

### 10.1 The text, without links

The handbook format ([SPEC-15 §4](SPEC-15-guild-handbook-loot.md#4-the-text-format-m113)): `#` and `##`, paragraphs, bulleted and numbered lists, the cleaning of §4.4 (no `|`, no game code: a pasted item link becomes its name in square brackets). **Without links** (decision 3):

- `[[…]]` stays text (no page opens from a guide);
- a **web address** is not saved: text that contains `://`, `www.` or a word of the form `name.domain/…` or `name.com`, `.net`, `.org`, `.gg`, `.io`, `.eu` (Q118) makes the editor say "Guides cannot contain web addresses" and *Save* stays off while it is there; the receiver refuses the guide (`owner`, BKT-10). The M18.12 criterion is "a link pasted in the text is refused".

### 10.2 The page

On the left, next to the class list, the **list of guides** of the class, filtered by the chips (the chosen spec plus those for *All specs*; the chosen content plus those for all), sorted by `order` and title, with the spec and the content under the title. On the right the handbook **reader** (`SimpleHTML` per block, [SPEC-15 §4.2](SPEC-15-guild-handbook-loot.md#42-how-it-is-shown)) with the title, the author and the time. Officers have *New guide*, *Edit* and *Remove*: the handbook editor (title, spec, content, order, the body with the byte counter, *Preview*), the conflicts of BKT-13. Without guides: "No guides for this class yet.".

*Implementation (M18.12)*: `UI/Guides.lua` (`ns.GuidesView`, `ns.GuideEditor`). **Addresses** (Q118, `BuildKit.HasAddress`, case-insensitive): `://`, `www.`, a word followed by `.`, a letter and `/` (`name.domain/…`), or a word ending in `.com`, `.net`, `.org`, `.gg`, `.io`, `.eu`; "e.g.", "3.5", "1.5/2", "[[loot]]" stay text. The *All specs* **chip** (`BuildsShell.Chrome(f, { allSpecs = true })`, only in *Guides*) is a separate choice (`pick.all`): the other pages keep showing the chosen spec. The **list** is a card 240 points wide (at most 40% of the page) with rows 48 high (title; below spec and content in `text-2`); the chosen guide has the `secondary-container` background and the title in its colour, and the reader repeats its title. Under 560 points the list goes above the reader, 168 high. The **reader** makes one `SimpleHTML` per block with the writer's text escaped (`GuidesView.BlockHTML`): nothing is clickable, `[[…]]` stays as it is. Officers have *New guide* (tonal) above the list, *Edit* and *Remove* (outlined; *Remove* asks for *Confirm*) next to the title; no filled button in the page. The **editor** is a window (`AzerothAccordGuideEditor`, 720 × 740): title, spec (or *All specs*), content (or *All content*; off for a saved guide, BKT-11), order 1–99, the format line ("# heading, ## smaller heading, - list, 1. numbered list. No web addresses."), the body without a letter limit (a longer pasted text is seen whole and not saved, like the handbook), the counts "1,234 / 3,000 bytes" and "All guides: … / 48,000 bytes" (in `err` beyond the limit), *Preview* (tonal), *Remove*, *Cancel* and *Save* (the only filled one). *Save* is off while there is a reason, and the reason is written under the text (for an address: "Guides cannot contain web addresses."): the off button alone does not say it. *Save over it*, *Cancel* and *Remove* ask for *Confirm*; no opening in combat; with the role lost the window closes.

## 11. The *Builds* page (M18.13)

For the chosen class and content, **one card per spec** (three, side by side; one under the other in the narrow panel): the spec's icon and name, the **build** (title and points `21/30/0`; more builds: the most recent and "+2"), the **set** ("You have 9 of 17", or "No gear set"), the **top three stats** with the relations, and the titles of the **guides**. Each part opens its page with the same choice (the M18.13 criterion). The character's spec is first.

The rest of M18.13: the M15 `builds.new` notice widens to a new or changed set, priority or guide for the player's class, written by another in the last 7 days (one per record, "New gear set for Fury: Molten Core"); *What I share* (§13); the demo and `/accord debug` (§13); the **Guild-Builds** handbook page rewritten for the destination, with the previews.

*Implementation (M18.13)*: `UI/BuildsOverview.lua` (`ns.OverviewView`), view `build`, the first of the destination (`start = "build"` in the rail; `/accord builds` and the old ids still open *Talent trees*). Above the cards only the content chips: every spec has its own card, so no spec chips. The cards sit side by side while each is at least 232 points wide, otherwise one under the other in a scroll. Each card: the spec icon from the client (Accord's `build` icon if the client does not give it), the name and, for the character's spec, *Your spec*; then four rows of 48 points (buttons with the hover and press layer, the page's icon and name written, the `chevron_right` arrow, the tooltip "Open <page> for this spec."): *Talent trees* "21/30/0 · title" (the points first, so they stay visible when the title is cut) and "+n"; *Equipment* "You have 9 of 17" (`BuildKit:HaveCount`); *Stats* the first three with the relation symbol and "+n"; *Guides* the first two titles this client has (they arrive on request, §7.7) and "+n". An empty part says so in words in `text-3` ("No build", "No gear set", "No stat priority", "No guides yet"). A click does `BuildsShell:SetAll(class, content, spec)` and opens the page. **Notices**: instead of widening the M15 `builds` module (which stays the same, for new builds), a module of its own, `buildkit` (*Builds pages*), with a single type `changed` and the default `account.settings.notify.buildkit = { chat = true, toast = true }`: a set, a priority or a guide of the character's class, and a talent build of that class **changed** (revision > 1, `edited > created`), written by another in the last 7 days; the ledger keeps the announced revision, so a new revision is a notice again. Guides count only when the client has them (they arrive on `GUILD` at save time or on request). They are read from the Store after `BUILDKIT_CHANGED`/`BUILDS_CHANGED` (a second of collection), in `Data/BuildKit.lua`: they arrive with the window closed. Clicking a notice chooses the record's class, content and spec and opens its page (the guide or the chosen build). Never in the demo.

### 11.1 Search (#421)

The five pages have the toolbar's search box (owner's decision, 2026-12-02): a single search, which stays when the page changes. It finds by class, spec, content, author, title, talent (spell), equipment item, stat and guide title; every word typed must be there. The index (`BuildsShell.Index`) is per class, spec and content, made once and remade only when the builds change (`BUILDS_CHANGED`, `BUILDKIT_CHANGED`, `GUILD_CHANGED`), not at every key; names the client has not yet loaded are requested after 5 seconds. The class menu lists only those with a result (with the number), the spec rows only those that match, the cards of the *Builds* page say **why** ("Talento: X", "Oggetto: Y", "Autore: A", in the Italian locale), a line above the page says when there is nothing.

## 12. Compatibility and traffic

### 12.1 With M15 and with `v0.18` clients

| What | A `v0.15`–`v0.18` client | A client with `buildkit` |
|---|---|---|
| The talent builds (`builds`, `bd`) | receives them, shows them on its Community page, writes them | the same, on the *Talent trees* page; creates none with `dungeon` |
| A `dungeon` build written by an old client | — | accepts it and shows it under *Dungeons* |
| The `buildkit` set and the `bk` summary | does not know them: ignores the `bk`/`bkb` fields and the `buildkit` `REC`s (unknown set), without counting them against the author; its summaries stay **the same** as those of a new client | synchronises them (§7.6) |
| The guild switch `builds` | turns off the builds | turns off the whole destination (§2.1) |

The exit criterion checks it: a mock `v0.18.0` in the simulator receives the builds and nothing else, and its summaries do not change (M18.10).

### 12.2 The `bk` summary

A set that an already released client does not know never enters an existing summary type ([SPEC-02 §4](SPEC-02-network-protocol.md#4-synchronisation), COM-07), so `buildkit` has **its own**:

| Set | `summary` in `Net/Store.lua` | Field in `HELLO` and `DIGEST` | Field in `BHELLO` | Author key (proposal) | Born in |
|---|---|---|---|---|---|
| `buildkit` | `"buildkit"` | `bk` | `bkb` (1 block) | `"[" .. GUID` | M18.10 |

Like the others of `Sync.OWN`: the field is sent **even empty** if the client is in the set (switch on and `builds` on from the guild), never otherwise. The authors are few (the officers), so **one block**. The `[` character is among those unused (today `+ # % $ & ~ ^ = ! * ? @ < > /` are taken); M18.10 confirms it.

**The `BHELLO`.** With all the summaries the `BHELLO` of 1000 authors measured **637 B** against the limit of **640 B** (M16.2, [SPEC-20 §11.2](SPEC-20-guild-quests.md#112-the-qs-digest)); with the pinned addons (`pnb`, [ADR 0033](../adr/0033-pinned-addons-one-officer-record-requests-by-hand.md)) the limit rose to **660 B** and the `BHELLO` measures about **650 B** ([SPEC-11 §6.5](SPEC-11-data-trust.md#65-the-1000-logins-test)); `bkb` adds 7 to 12 B, and it is exceeded. Q75 (empty blocks not sent) does not lower the worst case. Proposal (Q117, applied): the limit goes to **720 B**, always three AceComm pieces (3 × 255 B), as Q75 and Q82 had already foreseen; no existing summary changes shape. M18.10 measures and writes the number here and in [SPEC-11 §6.5](SPEC-11-data-trust.md#65-the-1000-logins-test).

*Measurement (M18.10)*: the `BHELLO` of 1000 authors with all the summaries, `rs` and 10 authors in every `Sync.OWN` summary measures **661 B** with `bkb` and **649 B** without: 12 B more, 1 B over the earlier 660 B, within the **720 B**. The tests that measured the `BHELLO` with all the `Sync.OWN` summaries (`test_community`, `test_legacy`, `test_bingo`, `test_quiz`, `test_questlog`) now check the 720 B; the `[` character was free.

### 12.3 Estimate and measurements

For the guild of 50 clients of [SPEC-02 §4](SPEC-02-network-protocol.md#4-synchronisation):

| Part | Where it travels | Estimate |
|---|---|---|
| Chosen class, content and spec, "you have it", the worn part, the Wowhead link | nowhere | 0 |
| `builds` | as in M15 | unchanged |
| `buildkit`, guild aligned | `GUILD`, one `REC` per save | about ten saves a week of 0.3 to 3 KB: under **1 B/min** per client |
| `buildkit`, first exchange | `GUILD`, one answer per wave of requests (§7.6) | a typical use (27 sets, 27 priorities, 15 guides) about 80 KB of records, about 50 KB on the wire, **once for the whole guild** plus one copy per wave of arrivals; in the 45 minutes of the SPEC-02 §4 scenario about **20 B/min** per client on average; the worst case about 150 KB on the wire, about **60 B/min**. Measured on the new engine on 2026-12-29 (below): 38.4 B/min without the guides, 237.5 in the worst case with them |
| `bk` summary | `HELLO`, `DIGEST`, `BHELLO` | 11 B per officer with records in the `HELLO`; about 7 B in the `BHELLO` |

**Measurements of M18.10–M18.12** (`Tests/test_buildkit.lua`, the simulator's M10.8 scenario: 50 clients, 45 minutes, logins and logouts): an officer writes the typical use and then the worst case while half the guild is offline; the average per client, the busiest client (the officer who answers) and the `BHELLO` of 1000 authors are measured. Limits: those of [SPEC-09 §7](SPEC-09-quality-release.md#7-shared-traffic-budget-m10) (450 B/min average with the guild moving, 2 KB/min the busiest; for the first exchange the ceilings accepted with SPEC-10 Q26 and Q39). The test also checks that a client without `buildkit` (or a mock `v0.18.0`) neither receives nor sends anything of the set beyond the `REC`s on `GUILD`, which it ignores. The measured numbers replace the estimates here.

*Measurements of M18.10* (`Tests/test_buildkit.lua`, the SPEC-15 §3.7 scenario: 50 clients, 45 minutes, half the guild never entered, the availability maps; the sets written by an officer in the days before, so they arrive only on request; the entries and exits with a generator of its own, because the simulator's one also draws the latency and one more message would change who enters and leaves): without the kit the average is **549 B/min** and the busiest client **2046 B/min**. With the **typical use** (27 sets, one per spec in *Raid*, about 590 B each) the kit messages are **9.8 B/min** per client (35 `REC`, 8 `REQ`), the average **558 B/min** and the busiest client **2279 B/min**: within the estimate and the 2560 B/min ceiling (the average without the kit is already at 549 of the 550 accepted with Q26). The **worst case** (81 full sets from a single officer, about 1.7 KB each) **does not fit**: **130 B/min** of kit messages (588 `REC` for 13 `REQ`: every wave of arrivals receives everything), average **687 B/min**, busiest client (the officer who answers) **4732 B/min**. The priorities and guides (M18.11, M18.12) are measured in their steps. The choice on the worst case is the owner's (SPEC-10 Q115).

*Measurements of M18.11* (the same scenario, with one priority for each set): the **typical use** (27 sets and 27 priorities of 6 stats) sends **18.8 B/min** per client of kit messages (70 `REC`, 12 `REQ`), within the estimate of about 20 B/min; the average is **579 B/min** (549 without the kit) and the busiest client **2134 B/min**: the average rises more than the kit's bytes (the summaries that change bring more rounds of `HELLO` and `DIGEST`) but stays within the first-exchange ceilings (600 B/min average with SPEC-10 Q39, 2560 B/min for the busiest), which the test now checks in place of "without the kit + 20". The **worst case** (81 full sets and 81 full priorities from a single officer) stays **over the ceilings**: **91 B/min** of kit messages (411 `REC`, 8 `REQ`), average **639 B/min**, busiest client **4384 B/min**; less than M18.10 because in this run the waves of arrivals were fewer (8 `REQ` against 13): the number depends on how many waves there are, not on the size of the records. Pending the owner's answer the Q115 proposal applies (the limits of §7.5 stay, the worst case is only measured).

*Measurements of M18.12* (the same scenario, with 15 guides of about 1.8 KB of non-repeating text, written beforehand; a saved guide goes out on `GUILD`, so the officers online at that moment hold it, while sets and priorities stay only with their author as in M18.10 and M18.11; one player in five opens *Guides* 5 minutes after login, once, on their class). **With the guides in the waves of §7.6** the typical use exceeds the ceilings: 77 B/min of kit messages, average 627 B/min, busiest client 4245 B/min (with 5 minutes between two answers of the same author 49, 603 and 3478). **With the guides on request (§7.7)**: 28.1 B/min of kit messages, of which **18.6** from the set and priority waves and **9.5** from the guides requested (20 `REC` by whisper), average **594 B/min** (560 without the kit), busiest client **2544 B/min**: within the first-exchange ceilings (600 and 2560). A reader costs about 1 KB on the wire per guide of their class; asking for all classes instead of one cost 90–105 B/min. At the end of the 45 minutes 4 online readers out of 6 hold the guides of their class: the others asked when no officer holding them was online, and the page says so. The **worst case** (81 sets, 81 priorities, 40 guides with 48 000 bytes of text) stays **over the ceilings**: 164.6 B/min of kit messages (14.8 from the guides), average 693 B/min, busiest client 5381 B/min (SPEC-10 Q115, measured and not changed). The fullest guide is 3244 B (limit 4096).

*Typical-use ceilings since 2026-12-04* (owner's choice, SPEC-10 Q115): **620 B/min on average** and **3072 B/min for the busiest client** in the first exchange, in place of 600 and 2560. After #474 the send queue sleeps instead of running every 0.2 s: with the test seed (42) an answer leaves one simulator step (0.5 s) later, latencies and losses drawn afterwards change and the run measures **602 B/min** on average and **2718** for the busiest (591 and 2545 before). It is not more traffic: with seed 7 the traffic is identical before and after, and over seeds 42 and 1–6 the average is **585 B/min** (from 567 to 602; 586 before) and the busiest client **2669 B/min** on average (from 2347 to 2900; 2588 before). A single seed oscillates by about 15 B/min on the average: before blaming a change several seeds are compared. The worst case stays only measured; in the full run of 2026-12-04 (seed 42): 184.5 B/min of kit messages (the test stops beyond 200), average 742 B/min, busiest client 7824 B/min (M18.12: 164.6, 693 and 5381).

*Ceilings since 2026-12-29* (owner's decision, SPEC-10 Q115). The new engine sends the kit by its own way, and the test's counter still looked at the old one: it read 0, so the limits on the kit's own messages could not fail. It now counts what the engine sends: the contents of the kit, whole or in slices, and the questions that name them, each with its share of the message on the wire. The lists, beacons and claims of a whole shelf are not counted here, because they are not the kit's alone; the average of all the traffic has them. The test fails if the counter reads 0. Typical use runs on three seeds:

| B/min | Seed 42 | Seed 43 | Seed 44 | Average | Worst case (seed 42) |
|---|---:|---:|---:|---:|---:|
| Average per client, all the traffic | 627.7 | 647.3 | 569.3 | **614.8** | 815.4 |
| Busiest client | 2266 | 2206 | 1490 | **1988** | 4704 |
| The kit's own, without the guides | 38.7 | 42.1 | 34.5 | **38.4** | 116.5 |
| The guides | 103.5 | 73.6 | 66.2 | 81.1 | 121.0 |
| The kit's own, all | 142.1 | 115.7 | 100.7 | 119.5 | **237.5** |

| Limit, B/min | Before | Now | Measured |
|---|---:|---:|---:|
| Typical use, average per client | 620, one seed | **670**, three seeds | 614.8 |
| Typical use, busiest client | 3072, one seed | 3072, three seeds | 1988 |
| Typical use, the kit's own without the guides | 25, one seed | **42**, three seeds | 38.4 |
| Worst case, the kit's own with the guides | 200 | **260** | 237.5 |

The last two are the measured number and about a tenth more. Nothing is sent again and again: in typical use 570 to 909 contents of sets and priorities leave in 45 minutes, which is 11 to 17 times the 54 of the kit, and 26 to 31 clients online hold them all at the end; the guides leave 13 to 20 times each. In the worst case it is 6 times the 162 contents and 16 times each guide. They cost more than in M18.12 because a client takes the guides with the shelf of the pages, not only when it opens *Guides* ([SPEC-29 annex C §9](SPEC-29-m30-report.md#9-after-m317-2026-12-20)). The worst case is one seed.

### 12.4 What is never sent

The Wowhead link; the game's names, icons, tooltips, backgrounds and links (only IDs and keys); what a player owns or wears; the player's talents (except the code an officer saves on purpose with *Use my talents*); the class, content and spec a player is looking at; past revisions. No new message: only the `buildkit` set and its summary.

## 13. *What I share*, appearance, diagnostics, demo

- **What I share** ([SPEC-11 §5](SPEC-11-data-trust.md#5-what-i-share-panel-m76)), for officers: **Gear sets, stat priorities and guides** / *Set, priorità e guide* (`buildkit`), *the whole guild*, "What you write in the Builds pages: item numbers, stat keys and texts. Never what you own." The M15 **Builds** row stays.
- **Appearance**: [ui-style §9](ui-style.md#9-the-material-3-rules-adr-0027). The five pages are tabs of the destination's row, without a third level: class in the side menu, content and spec in chips. At most **one filled button** per page (*Copy code*, *Save*). The icons: `build`, `park`, `apparel`, `analytics`, `school` (§2.2) and `check_circle` (already in the atlas); the icons of the trees, classes, specs and items come from the client, not from the atlas. `Tests/test_ui_m3.lua` opens the new pages in the three themes.
- **`/accord debug`**: for `buildkit` the number of records per type and the refusals by reason; the session's calls to `InitializeViewLoadout` and the classes read that way; the items waiting for the client. Never names, texts, IDs of owned items or links (SPEC-09 §6). *Implementation (M18.13)*: the *Builds kit* row also counts the session's notices.
- **Demo** (M7.4, `Data/Demo.lua`, only with `buildkit` on): for the character's class and for another one, a build per spec in *Raid*, a set, a priority and two guides; a `dungeon` build to show the chip. Invented items and texts; in the demo nothing is sent and "you have it" marks two slots as a pretence. *Implementation (M18.13)*: `Data/Demo.lua` (`buildkit`, `buildkitBuilds`, `buildkitHave`), put in place by `Core/Demo.lua` only with `buildkit` on: for the character's class a raid build per spec (the two of M15.7 plus one), a set, a priority and a guide per spec and one for *All specs*; for another class the three raid builds and the rest for the first spec; the M15.7 `dungeon` build shows the chip. The items are **game item numbers**, like those of the demo bank, so the client gives names and tooltips instead of "Loading…" forever; the choice, titles and texts are invented. The demo's *You have it* comes from `buildkitHave` (two items), without reading the inventory.

## 14. Previews

Four design previews (the last two from M18.13), generated by `tools/make_mockups.py` with original art and invented data ([ADR 0019](../adr/0019-design-previews-original-art-invented-data.md)); in the *Builds* group of [mockups/previews](mockups/previews/README.md):

- **`builds-talent-trees`**: the Accord window on *Builds → Talent trees*, the classes as rows under the open page of the menu with the druid chosen, the *Raid* and *Balance* chips, the three trees with backgrounds, ranks and arrows drawn by us (in the game they come from the client) and the Level / Available / Spent / Remaining bar;
- **`builds-overview`** (M18.13): *Builds → Builds* for a warrior in *Raid*, three cards with *Fury* first, the four rows and a tooltip;
- **`builds-guides`** (M18.13): *Builds → Guides* with the list, the *Fury* chip and the reader;
- **`builds-equipment`**: *Builds → Equipment* for a *Fury* warrior in *Raid*, the seventeen slots in two columns with invented items, the "you have it" marks and "You have 9 of 17", and a tooltip.

The texts of the pages come from `Locale/enUS.lua`; the names of the builds, the items and the guides are invented.

## 15. Tests per step

| Step | File | Cases |
|---|---|---|
| M18.8 | `Tests/test_builds_destination.lua` (new), `Tests/test_talent_shape.lua`, `Tests/test_ui_m3.lua`, `Tests/test_features.lua` | a member sees their class's raid build with the four counts and copies its code (criterion); the view configuration only for another class, out of combat, once, never with the talent window open, and no other call of SPEC-19 §8.6 (criterion: the mock functions make the test fail); the *Dungeons* chip only with a `dungeon` build; the choice common to the five pages; with the switch off the M15 page is the same (criterion) |
| M18.9 | `Tests/test_talent_editor.lua` (new, in place of `Tests/test_builds.lua`), `Tests/test_wowhead_link.lua` (new), `Tests/test_ui_m3.lua` | the game's rules in the editor (rows, prerequisites, removing a required rank); the *Questing* level not saved; the owner's example links at the site's ranks for at least two classes (criterion); a damaged link, one of another class or of another game says why; the link stays in no data; a member does not have the edit buttons (criterion) |
| M18.10 | `Tests/test_buildkit.lua`, `Tests/test_inventory.lua` | shape and limits of the set; a member does not write (even forged); the conflicts; "you have it" from the mock inventory and from the worn part, never sent; no BKT-01 call; a mock `v0.18` receives nothing of `buildkit` and its summaries do not change (criterion); the first exchange and the `BHELLO` of 1000 authors (§12.3) |
| M18.11 | `Tests/test_buildkit.lua` | shape of the priority (keys, relations, notes); an unknown key shown and not refused; order and relations the same on another client (criterion) |
| M18.12 | `Tests/test_guides.lua` (new), `Tests/test_buildkit.lua`, `Tests/test_ui_m3.lua` | shape of the guide; an address refused in the editor and on receipt (criterion); the limits per class, per guild and in total; the 30 days of a removed guide; a member does not write (criterion) |
| M18.13 | `Tests/test_builds_overview.lua` (new, in place of the parts of `Tests/test_buildkit.lua` and `Tests/test_demo.lua`), `Tests/test_builds_destination.lua`, `Tests/test_ui_m3.lua` | a spec's card opens its four pages (criterion); the notice for the player's class; the demo fills every page (criterion); *What I share*; `/accord debug` |

## 16. What remains to verify in the client

In the M18.14 test ([`docs/checklists/M18-builds.md`](../checklists/M18-builds.md), written in M18.14, not yet done):

- the trees of one's own class and of the others (with the view configuration, R29), their background, the icons, the tooltips and the arrows; that the talents, the configurations and the game's talent window are as before (R46);
- the four counts; the editor and its rules; the import of a Wowhead link;
- the class and spec icons from the client; the item tooltips, the loading of an item the client does not have, *Shift+click* on a link inside the editor, "you have it" with a worn item, in bags, in the bank, in mail and on an alt;
- the names of stats and slots in the client's language;
- the guides, and a refused address;
- a `v0.18.0` client in the guild;
- that no talent and no item ever changes;
- the pages in the narrow panel of the Guild window and in the three themes.

## 17. Questions and risks

In [SPEC-10](SPEC-10-risks-open-questions.md), each with a proposal already applied pending the answer: **Q111** (place and icons of the destination), **Q112** (the dungeon builds), **Q113** (what is read from a Wowhead link), **Q114** (the game's code, not in this milestone), **Q115** (limits and sizes of the new set, confirmed in §7), **Q116** (the view configuration, §3.2), **Q117** (the `BHELLO` limit at 720 B), **Q118** (what an address in a guide is), **Q119** (the stat keys), **Q120** ("you have it" and the worn part), **Q121** (the level of a *Questing* build not saved), **Q123** (the guides on request, §7.7). Risks: **R28** and **R29** of M15, **R45** (the format of the Wowhead link), **R46** (the view configuration).
