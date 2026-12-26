# M35 — The Auction house page

> **Specified on 2026-12-26, the sharing approved by the owner the same day** (issue [#880](https://github.com/Finland6738/azeroth-accord/issues/880)); the owner's decisions of that day are in [SPEC-32 §1](../specs/SPEC-32-auction-house.md#1-what-the-owner-decided-issue-880-2026-12-26) and the questions are [SPEC-10 Q401 to Q416](../specs/SPEC-10-risks-open-questions.md): Q401, Q402, Q405 and Q406 are decided, the others keep their recommended answer unless the owner changes it. **No step waits for an answer.**

**Goal:** a page *Auction house* in the Economy tab that copies the game's Browse Auctions window from what the player reads at the open auction house, shares it with the guild, and shows a progress popup.

Specification: [SPEC-32](../specs/SPEC-32-auction-house.md). Decision: [ADR 0055](../adr/0055-auction-house-data-shared-with-the-guild-reverses-eco-06.md), which reverses ECO-06 and Q76 for this page.

**Exit criterion:** the checks of [SPEC-32 §14](../specs/SPEC-32-auction-house.md#14-tests-and-acceptance) pass in the game with a guildmate, nothing is bought, bid, posted or put in the game's favourites, and the size, memory and traffic are inside the numbers of SPEC-32 §6 and §10.

## When

- **After `v1.0.0`** (owner, 2026-12-26), **but built now, in steps, with the switch `auctionhouse` off**, like M32 and M33: it is a new set and a new module, which older clients keep without reading it ([SPEC-29 §9.8](../specs/SPEC-29-sync-engine.md#98-a-set-of-a-later-version-m321)). It must not touch what the release of `v1.0.0` does: **every step of M35 changes documents, `Data/AuctionHouse/`, `UI/AuctionHouse*.lua`, the locale tables and, in M35.3 and M35.4 only, the one hook in `Data/Prices.lua` and the one row of `Engine/Sets.lua` and `Store.SETS`.**
- The release: with the owner's checks in the game, `v1.1.0` (Q416).

## Budget

| | Planned (arithmetic, SPEC-32) | Limit |
|---|---:|---|
| Lines that count for the sync | 8 at most (one set); **6 used by M35.4** | 4 left of 12,000 (11,996) |
| Lines of `Data/AuctionHouse/` and `UI/` | about 2,300 | none |
| Texts, in all 25 tables (M34 is done) | about 50 | – |
| Saved file, a normal player | 0.15 to 0.45 MB | 1.8 MB at the ceiling (`AH.MAX_BYTES`) |
| Memory with the page open, at the cap | 1.3 MB more; measured 2.0 MB with four arrays (M35.2) | **1.0 MB for M35.6** (Q427): making a board takes 0.99 MB, together 2 MB; **measured offline (M35.7, with the tree and the filters): 605 KB held with eight sorts, 691 KB at the most** |
| The claim, for the guild | about 240 B a scan of one house | inside ENG-N3 |
| A login after days away, five scanners | +2.5 KB; **measured offline: +1.62 KB as the module leaves the claims, +2.61 KB if nobody takes an older one back** (Q423) | 60 KB (ENG-N4a) |
| The lane, one board | 35 KB: 73 s by whisper, about 2 min 20 s on `GUILD`; **measured offline (M35.5): 88 s by whisper for one, 154 s on `GUILD` for ten; 40 or 80 who all ask cost the guild 54 to 72 KB** | ENG-N12 (Q405, approved) |

**Rule of stop:** if M35.3 finds that a house is far from 9,000 items (twice as many or less than a third), the numbers of SPEC-32 §6 and §7 are redone and the owner is told before M35.4; if M35.5 measures a login over 60 KB, the lane over its own limit or the memory over 2 MB, the work stops before any page of the sharing and the owner is asked.

All steps: the switch `auctionhouse` (it needs `econ`) is off until M35.9.

### M35.1 — Specification and decision
- Branch: `docs/880-auction-house-spec`. Size: medium. Done.
- Scope: SPEC-32, ADR 0055, this file, Q401–Q416 and R63–R65 in SPEC-10, the notes in SPEC-17.
- Done when: [x] `tools/check_docs.py` passes; [x] the owner answers Q402, Q405, Q406 (2026-12-26, as recommended).
- From the game: nothing.

### M35.2 — The data model and the storage
- Branch: `step/m35-2-ah-store`. Size: medium. Suggested: Sonnet, high. **Done.** Module `ns.AH` (`AzerothAccord.AH`), saved table `ahouse` in `Config.db.account`; measured sizes and times in [SPEC-32 §6.2 and §6.3](../specs/SPEC-32-auction-house.md#62-what-it-weighs-arithmetic-and-measured-offline-by-test_ah_store); the decoded page holds 2.0 MB at the cap, over the 2 MB of the rule of stop: M35.5 and M35.6 decide.
- Depends on: nothing (it can start now).
- Scope: `Data/AuctionHouse/Store.lua`: the saved table `ahouse` (SPEC-32 §6.1), the text format (`gap,price,qty,lq` in base 36, `lq` = level × 10 + quality), encode and decode, `MAX_ITEMS`, `MAX_BYTES`, ageing at 14 days, keeping the highest `p × q` over the cap, the favourites (500), the local hidden authors (50), *Delete my auction scans*; the switch `auctionhouse` in `Core/Features.lua` (off); the public interface of the module.
- Done when: [x] `test_ah_store` is green: the round trip of random houses, an entry order never changes a blob, a blob of 20,000 items is 280 KB or less, the ceiling drops whole oldest scans, a damaged blob is dropped and counted, nothing in the text needs an escape; [x] a 1.8 MB saved file is loaded and its time is written in the PR (offline).
- From the game: nothing.

### M35.3 — The scan read
- Branch: `step/m35-3-ah-scan`. Size: medium. Suggested: Opus, high (it touches `Prices.lua`). **Done**, offline only. Module `AH.Scan`; what the code decided and the measures are in [SPEC-32 §5](../specs/SPEC-32-auction-house.md#5-the-scan-one-reader-two-users-ah-02), questions Q418 and Q419. **The rule of stop is not read yet**: the real number of items needs the owner's first scan.
- Depends on: M35.2.
- Scope: `Data/AuctionHouse/Scan.lua`; `Prices:Subscribe(fn)` in `Data/Prices.lua` (about eight lines, the rest of `Prices` and its tests untouched; each row is asked of the game once, `Compat.AuctionHouse.ReplicateRow` gives the level and the quality too); the house key from the open house (`UnitExists` and `UnitFactionGroup("npc")` at `AUCTION_HOUSE_SHOW`, unknown refused, SPEC-32 §4); the aggregation per item (price per unit, quantity, level, quality) with no seller or bidder name kept (AH-08); battle pets and rows without an item skipped and counted; the progress state for the popup; `Compat.AuctionHouse` gets the two or three reads it lacks; `/accord debug` prints items, rows, bytes of the last scan.
- Done when: [x] `test_ah_scan` is green with a mock client of 31,200 rows: 500 a frame, the totals right, the owner names never in the saved text, the unknown house refused, a close before the end keeps nothing; [x] the tests of `Prices` (in `test_shopping`; there is no `test_prices` file) are unchanged and green; [x] a test replaces `PlaceBid`, `PostItem`, `PostCommodity`, `StartCommoditiesPurchase`, `CancelAuction` and `SetFavoriteItem` with functions that fail if called (AH-01).
- From the game: the first thing the owner checks: **which house key** the open house gives and the real number of items (SPEC-32 §14); everything else is offline.

### M35.4 — Sharing 1: the claim in the engine
- Branch: `step/m35-4-ah-claim`. Size: medium. Suggested: Opus, high (engine). **Done**, offline only. Module `AH.Share`, set `ahscan` (54), **6 lines**, 4 left; what the code decided and the measured traffic are in [SPEC-32 §7.2](../specs/SPEC-32-auction-house.md#72-where-it-travels-the-engine-carries-the-claim-a-lane-carries-the-payload-q404), questions Q421 to Q423. The board does not travel yet.
- Depends on: M35.3.
- Scope: the set `ahscan` (the next free number, SPEC-29 §9.8) in `Engine/Sets.lua` and `Store.SETS`, **at most 8 lines in all** (SPEC-32 §10.1; if it does not fit, stop and ask the owner), records `<GUID>:<house>`, its row in [annex A](../specs/SPEC-29-data-sets.md); `Data/AuctionHouse/Share.lua`: write the claim after the player's own scan on the guild's realm (AH-07), newest wins by stamp, the 30-minute rule on `at`, at most one accepted per house per writer every 10 minutes, retiring the own older claim; the line count in SPEC-29 §7.2.
- Done when: [x] `test_ah_claim_data`, `test_ah_claim_sync` and `test_ah_claim_traffic` are green: the engine's tests of data sets still pass, a forged author is refused, a scan of another realm is never announced, a login after days with five scanners costs 2.5 KB or less more (+1.62 KB; the worst case, no older claim taken back, is +2.61 KB, **over by 0.11**, Q423); [x] **the lines left are written in SPEC-29**.
- From the game: nothing.

### M35.5 — Sharing 2: the board and the lane
- Branch: `step/m35-5-ah-lane`. Size: large. Suggested: Opus, high. **Done**, offline only. Module `AH.Lane`, prefix `AzAcAH`, no line that counts for the sync; what the code decided and the measures are in [SPEC-32 §10.2 and §10.3](../specs/SPEC-32-auction-house.md#102-the-lane-m355), questions Q424 to Q427. **The rule of stop is read: nothing stops** (§10.4). The button that calls `Lane:Get` came with M35.6, the popup comes with M35.8.
- Depends on: M35.4.
- Scope: `Data/AuctionHouse/Lane.lua`: the board from the full list (the three rules of SPEC-32 §7.3, `Board.MAX` = 2,500), the verification of §7.5, an addon prefix of its own, request on `GUILD`, claim, whisper, one broadcast for three askers within 30 seconds, receive in parts of 240 bytes with a 10-minute window, three re-asks, hold and serve, the limits of ENG-N12 ([SPEC-29 §5.3](../specs/SPEC-29-sync-engine.md#53-limits)), nothing in an instance, a battleground or a fight.
- Done when: [x] `test_ah_lane` and `test_ah_lane_traffic` are green: a damaged payload is dropped whole, a missing part is asked again, 40 and 80 online with five seeds each stay inside the lane's limit and the login inside 60 KB, no part is sent in an instance, the author may be offline; [x] **the measures of SPEC-32 §10.3 are replaced by what was measured** and the rule of stop is read.
- From the game: nothing (offline simulator); the owner's first transfer between two accounts is in M35.9.

### M35.6 — The page
- Branch: `step/m35-6-ah-page`. Size: large. Suggested: Opus, high. **Done**, offline only. `UI/AuctionHouse.lua` and `UI/AuctionHouseModel.lua`; what the code decided and the measures are in [SPEC-32 §6.3 and §11](../specs/SPEC-32-auction-house.md#11-the-page), questions Q428 to Q433. *Get it* is on the page with one line for how the fetch goes; the popup is M35.8. The design previews are `auctions*.webp` in [`previews/`](../specs/mockups/previews/README.md).
- Depends on: M35.2 (it can run in parallel with M35.4 and M35.5 on the player's own scans).
- Scope: `UI/AuctionHouse.lua`: the page of Economy with its icon (one name, one icon, [ui-icons](../specs/ui-icons.md)), the three-way house chip with the age of each, the choice of the house on opening (SPEC-32 §11.1), the source line and menu, the table on `Widgets.DataTable` with **Price** (coins), **Name** (icon and quality colour), **Level**, **Available**, sortable, a virtual list of about 16 row frames, **at most 1.0 MB of entries and sorts at the cap** (SPEC-32 §6.3, Q427), the sorts in slices of the executor and cached, the names loaded in slices, the item tooltip, the empty states; every text in all the tables.
- Done when: [x] `test_ah_page` is green with 20,000 items: no slice over the frame budget (no unit of work over 4 ms, offline), the sort by price under 5 s of slices, a house with no scan says so; [x] the page in the three themes, drawn in the PR.
- From the game: nothing.

### M35.7 — Categories, search, Filter, favourites
- Branch: `step/m35-7-ah-filters`. Size: medium. Suggested: Sonnet, high. **Done**, offline only. `Data/AuctionHouse/Tree.lua`; what the code decided is in [SPEC-32 §11.2](../specs/SPEC-32-auction-house.md#112-what-it-replicates), questions Q434 to Q437.
- Depends on: M35.6.
- Scope: `Data/AuctionHouse/Tree.lua`: the category tree from the game's own classes and sub-classes with the count of each node, the placement of an item by `GetItemInfoInstant`; the search box; the *Filter* menu (quality, level range, only favourites) and its chips; the star and the favourites list.
- Done when: [x] `test_ah_tree` is green: every item goes to one node, the counts add up, a filter changes the rows and the counts, a favourite survives a new scan and is never sent; [x] the page uses no function that writes the game's favourites (AH-01).
- From the game: nothing.

### M35.8 — The progress popup
- Branch: `step/m35-8-ah-popup`. Size: small. Suggested: Sonnet, high. **Done**, offline only. `UI/AuctionPopup.lua`; what the code decided is in [SPEC-32 §12](../specs/SPEC-32-auction-house.md#12-the-popup-decision-6), questions Q438 to Q443. The page got the third scan button.
- Depends on: M35.3, and for its second part M35.5.
- Scope: `UI/AuctionPopup.lua`: the two parts of [SPEC-32 §12](../specs/SPEC-32-auction-house.md#12-the-popup-decision-6) with their states and texts, *Cancel*, the side of the auction house window, the same line about reading and sharing in the tooltips of the three scan buttons (AH-12), **Get it** on the page; the texts in all the tables.
- Done when: [x] `test_ah_popup` is green: every state of the table of §12 is reached, a request served to another never opens it, *Cancel* keeps nothing of a half read; [x] `test_locales` is green.
- From the game: nothing.

### M35.9 — Checklist, wiki, release preparation
- Branch: `step/m35-9-ah-check`. Size: medium. Suggested: Sonnet, high. **The preparation is done** (offline); the owner's checks and the release are open.
- Depends on: M35.2 to M35.8.
- Scope: `docs/checklists/M35.md` (the house key, a scan of each of the three houses, two members, **Get it**, the popup in step, the page against the game's window, `/accord debug` size and memory, no call that trades); the wiki page; *What I share* row of SPEC-17 §11 and in the privacy panel; README; SPEC-17 ECO-06 and §5.7 and ADR 0028 get their final note; the switch is turned **on** only with the owner's word, after `v1.0.0`.
- Done: [x] the [checklist](../checklists/M35.md), the [wiki page](../wiki/Auction-House.md) (says that the page is not available yet), the row of *What I share*, *Delete my auction scans* in Settings, README and the final notes in SPEC-17 and ADR 0028 ([Q444, Q445](../specs/SPEC-10-risks-open-questions.md)). The switch stays **off**.
- Done when: [x] `tools/check_docs.py` is green; [ ] the owner runs the checklist with a guildmate and releases it (Q416), closing #880.
- From the game: the whole checklist.
