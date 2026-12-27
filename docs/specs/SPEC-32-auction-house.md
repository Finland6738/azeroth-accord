# SPEC-32: The Auction house page (a copy of the game's Browse window, shared with the guild)

**Status: the sharing approved by the owner on 2026-12-26 (Q402, Q405, Q406, with the recommended answers); the other questions keep a recommended answer that the owner can change. **M35.2 built on 2026-12-26: the storage of §6 only (`Data/AuctionHouse/Store.lua`, switch `auctionhouse` off), with the sizes and the load time of §6.2 and §6.3 measured offline on invented houses. M35.3 built the same day: the scan of §4 and §5 (`Data/AuctionHouse/Scan.lua`, switch off), read offline from an invented house of 31,200 rows. M35.4 built the same day: the claim of a scan in the engine (§7.2, §8, §9; `Data/AuctionHouse/Share.lua` and the set `ahscan`, switch off), its traffic measured offline. M35.5 built the same day: the board and the lane that carries it (§7.3, §7.5, §10.2, §10.3; `Data/AuctionHouse/Lane.lua`, switch off), measured offline with 40 and 80 members online. M35.9: the row of *What I share*, *Delete my auction scans*, the checklist and the manual; the switch stays off. M35.8 built the same day: the popup of §12 (`UI/AuctionPopup.lua`, switch off), tried offline only. M35.6 built the same day: the page of §11 (`UI/AuctionHouse.lua` and `UI/AuctionHouseModel.lua`, switch off) with price, name, level, available, the three houses, the source and *Get it*; the tree, the search, the filter and the star are M35.7, the popup M35.8.** Step [M35.1](../roadmap/M35-auction-house.md), issue [#880](https://github.com/Finland6738/azeroth-accord/issues/880).** The owner's decisions of the issue (comments of 2026-12-26) are written as they are; every question they left open has a recommended answer in [SPEC-10 Q401 to Q416](SPEC-10-risks-open-questions.md), which the owner can change. **Nothing in this document was tried in the game**: the Forever behaviour of the auction events is still unverified ([SPEC-10 R24](SPEC-10-risks-open-questions.md)), and every size and time below is **arithmetic**, not a measure, and says so. No step waits for an answer any more: the code starts with M35.2. **Corrected on 2026-12-26 in a second check against the code**: the engine lines left (about 10, not 58), the cost of the hash in the game, the pace of `GUILD`, the ids of the claims, the quality of an item, and how the rows are read.

It **amends [SPEC-17 §5.7](SPEC-17-guild-economy.md#57-accords-own-prices)** (the prices of the shopping list stay as they are, on this computer only) and **reverses [ECO-06](SPEC-17-guild-economy.md) and [Q76](SPEC-10-risks-open-questions.md) for the new page only**: [ADR 0055](../adr/0055-auction-house-data-shared-with-the-guild-reverses-eco-06.md). The game's own peer-to-peer auctions between members ([SPEC-17 §9](SPEC-17-guild-economy.md), `Data/Auction.lua`) are a different thing: **the new page is called *Auction house*, never *Auctions*.**

## 1. What the owner decided (issue #880, 2026-12-26)

| # | Decision |
|---|---|
| 1 | **Sync is reading and sharing.** What the player reads at the auction house is also shared with the guild. This reverses ECO-06 / Q76. |
| 2 | **Replicate the game's Browse Auctions window**: the category tree with sub-categories, the search box, the *Filter* button, the favourites star, and a table with *Price* (gold, silver, copper icons), *Name* (icon and quality colour), *Level* and *Available*, sortable by column, with a scroll bar. |
| 3 | **Keep everything**, in a **separate sub-module with its own data set**; `Data/Prices.lua`, its data and its limits stay as they are. |
| 4 | **Manual only**: the scan runs when the player presses the button on the open auction house, never by itself. |
| 5 | **Split by auction house**: `alliance`, `neutral` (the goblin houses), `horde`, each with its own scan, list and age, **per realm**. The key is the **house that is open**, not the character's faction. |
| 6 | **A popup shows the progress** of two things: reading the house, then sending or receiving the shared part. |
| 7 | **After `v1.0.0`**, like the bell of #846; development starts now, in steps ([M35](../roadmap/M35-auction-house.md)). |

## 2. Requirements

| ID | Requirement |
|---|---|
| AH-01 | **Accord never buys, bids, posts or cancels** (ECO-01 stays). The page reads; `PlaceBid`, `PostItem`, `PostCommodity`, `StartCommoditiesPurchase`, `CancelAuction`, `SetFavoriteItem` are never named in the code. The test of every step replaces them in the mock client with functions that fail if called |
| AH-02 | **A scan only on the player's click** on the open auction house; no timer, no login, no event starts one. **One full scan per 15 minutes for every addon together** (the server's limit): Accord has **one** reader of the replicate list, `Prices.Scan` (§5), so the page never makes a second request |
| AH-03 | **What Accord kept before stays private.** `Config.db.account.prices` (the lowest prices of the shopping list) is never read for sharing and never merged: only scans read **after the switch is on** are shared, as in [ADR 0051](../adr/0051-blacklist-notes-shared-with-the-guild-one-by-one.md) point 1 |
| AH-04 | **The key is the house, read from the open house**: `alliance`, `neutral` or `horde` (§4); if it cannot be read, the scan is not kept under any key and the page says so |
| AH-05 | **Every scan says who made it and when** to everybody, and the shared part is signed by its author ([SPEC-29](SPEC-29-sync-engine.md) §10.3) |
| AH-06 | **The newest scan of a house wins; two scans are never merged** (§9). A scan older than the one held is not fetched |
| AH-07 | **Only a scan of the guild's realm is shared**; a scan on another realm stays on this computer, in the same format |
| AH-08 | **No seller, bidder or buyer name is read into the data**, kept or sent: the rows carry `owner` and `highBidder`; the function of `Compat` that reads a row does not give them out |
| AH-09 | **No fixed-size promise is broken**: the limits of §6 (per house, per realm, resident total) and of §10 (traffic) are enforced by tests that fill them |
| AH-10 | **A payload is accepted whole or not at all**: the hash in the signed announcement must match, every field must be in range, the counts must match (§7.5) |
| AH-11 | **Everything of the module is in its own files** (`Data/AuctionHouse/`, `UI/AuctionHouse*.lua`), **outside the 12,000 lines of the sync** except one data-set row (§10.1), so the existing price code does not change except the one subscriber hook of §5 |
| AH-12 | **Every button that starts a scan says that it reads and shares**: the side tab on the auction house, the *Shopping list* button and the page's button have the same tooltip line (*What I share* has the row of §12) |
| AH-13 | **The switch** `auctionhouse` in `Core/Features.lua` (it needs `econ` and the new engine): off, nothing is read, kept, announced or served, and no page exists. Off, the scan of the shopping list's prices (`econ`) still shows its progress on the card of §12, reading part only ([Q453](SPEC-10-risks-open-questions.md)) |
| AH-14 | **A big scan never makes a frame slow**: 500 rows a frame as today, the sort and the search in slices of the executor, the page draws only the rows that can be seen (§11.3) |

## 3. The files

| File | What | Step |
|---|---|---|
| `Data/AuctionHouse/Store.lua` | the saved data, the text format, caps, ageing, favourites | M35.2 |
| `Data/AuctionHouse/Scan.lua` | the house key, the subscriber of `Prices.Scan`, the aggregation | M35.3 |
| `Data/AuctionHouse/Share.lua` | the announcement set, the board (which items), the check of what comes | M35.4, M35.5 |
| `Data/AuctionHouse/Lane.lua` | request, serve, broadcast, receive, limits | M35.5 |
| `Data/AuctionHouse/Tree.lua` | the category tree, the search, the filters, the sorts | M35.7 |
| `UI/AuctionHouse.lua`, `UI/AuctionPopup.lua` | the page of Economy, the popup | M35.6, M35.8 |

## 4. The house key (AH-04)

`AUCTION_HOUSE_SHOW` fires when a house opens. The dump has **no** call that says which of the three it is (`C_AuctionHouse` has none; searched on 2026-12-26). The proposed reading, **[verify]**: the auctioneer is the interaction target, so `UnitFactionGroup("npc")` at that moment is `"Alliance"`, `"Horde"`, or `nil` or `"Neutral"` (the goblins). A unit that is not there gives `nil` too, so **`UnitExists("npc")` is asked first**: only an auctioneer that is there and has no faction is `neutral`. In any other case the key is *unknown*: the scan is **refused with a line** ("Accord could not tell which auction house this is") and nothing is saved. It is never taken from the character's faction (`Prices.Key()` does that today and is wrong for a neutral house; it stays, §5). **As built (M35.3, `Compat.AuctionHouse.House`):** `Alliance` and `Horde` are those houses; no tag, an empty one or `Neutral` is `neutral`; any other tag, a unit that is not there, a hidden value or a missing function is *unknown*. It is read at every opening, and once more at the press if the opening did not tell. *Refused* is said of this page only: the shopping list still gets its prices from that scan, as today (Q418). `/accord debug` prints the house and what the auctioneer answered, so that check 1 needs nothing else. The reading is the first measure of the owner's checklist ([M35.9](../roadmap/M35-auction-house.md)); a second candidate, if `npc` does not answer, is the zone of the player at `AUCTION_HOUSE_SHOW` mapped to the three faction capitals and the neutral towns (a table in code, **[verify]**). Q409.

The realm part is `Player.RealmKey()` of the character that scans, as in `Prices`. A scan is **shared** only if that is the guild's realm key of the engine (AH-07); on a connected realm both keys are the same house by the game's rules, and a character of another realm of the account scans for itself.

## 5. The scan: one reader, two users (AH-02)

The server allows **one** `ReplicateItems` every 15 minutes for all addons; if the page asked on its own, one of the two readers would be refused. So `Prices.Scan` stays the **only** caller of `ReplicateItems` and the only owner of the 15-minute rule, the 60-second timeout and the buttons of [SPEC-17 §5.7](SPEC-17-guild-economy.md#57-accords-own-prices), and gets **one hook**, about eight lines, in the code that already reads the rows:

`Prices:Subscribe(fn)`: `fn("start")` when a scan starts, `fn("row", item, count, buyout, level, quality)` for each row, `fn("batch", read, total)` after each batch of 500, and `fn("done" | "refused" | "closed")`. **Each row is asked of the game once**: `Compat.AuctionHouse.ReplicateRow` already reads the whole row and gives three values of it; it gives two more at the end (`level` and `qualityID`), which `Prices` ignores. A second reading would double the work of a frame. The subscriber is called in a `pcall`, so that a failure of the sub-module never stops the shopping list. The names in the row do not leave `Compat` (AH-08). The data of `Prices` and its tests (`Tests/test_shopping.lua`) do not change.

**What the sub-module keeps of a row** (the aggregation, one entry per `itemID`):

| Field | From | Rule |
|---|---|---|
| `p` price | `buyoutPrice / count` | the lowest buyout per unit of the item; a row with `buyoutPrice` 0 does not count for the price but **does** count for `q` |
| `q` available | `count` | the sum over all rows of the item, buyout or not |
| `l` level | `level` of the row (the row also has a `levelType`) | the item's level as the window shows it; the first row with a level above 0 wins (Q419) **[verify]** which level the Browse window shows |
| `ql` quality | `qualityID` of the row | 0 to 9; the first row with a quality above 0 wins (Q419). It is kept because the colour of the name and the quality filter need it for **every** item, also those that the client has not loaded |

Never taken out of the row: `owner`, `ownerFullName`, `highBidder`, `bidderFullName`, the bids, the time left, the links (AH-08). **Battle pets and rows without an `itemID`** are skipped in the first version (Q414, they have a species, not an item), and the count of skipped rows is kept with the scan.

**As built by M35.3** (`AH.Scan`, `Tests/test_ah_scan.lua`; offline, nothing tried in the game):

- **When it is kept.** Only when every row was read. A window closed before the last row, a refusal, *Cancel*, an unknown house or an error keeps nothing, and the scan held before stays. A window closed after the last row changes nothing. The time of the scan (`at`) is the end of the reading, as in `Prices`.
- **Battle pets** are told by the item: every caged pet is the item 82800 (`Scan.PET_CAGE`) **[verify]**; no second call per row is made for them.
- **Fields over their limit** (§7.5) never cost the item: the quantity stops at 999,999 and the level at 120, a buyout per unit over the game's gold limit counts as no buyout (Q419).
- **The state for the popup** (§12) is `AH.Scan:State()`: `phase` is `waiting`, `reading`, `building`, `done`, `refused`, `closed`, `cancelled`, `unknown` or `failed`, with the house, the rows read and their total, the items, the skipped rows, the bytes and the seconds. The Bus event `AH_SCAN` says that it changed, once a batch while the rows are read. `AH.Scan:Cancel()` drops what was read; `Prices` finishes its own reading.
- **The text is written in slices** of the executor (AH-14): in one piece it took about 50 ms for 9,000 items. `AH.PutMap` takes what the scan gathered without a second copy.
- **Measured offline** (one PC, under load, Lua 5.1; the game's client differs by an unknown factor): the rows handed over cost **0.6 to 1.0 ms more in each frame of 500**; writing 9,000 items takes 14 slices, the longest **5 ms**, and 20,000 items about 30 slices, the longest 8 to 19 ms (the sort of the ids is one piece). The memory **while reading** is **1.8 MB for 9,000 items and 3.8 MB for 20,000**, about twice that until the next garbage cycle at the end, then only the text (0.1 to 0.24 MB). It is held for the seconds of a scan, so it is not the 2 MB of the open page (§6.3).

## 6. The data on each computer

### 6.1 Where and how

`Config.db.account.ahouse = { v = 1, scans = { ["<realm key>"] = { alliance = Houses, neutral = Houses, horde = Houses } }, fav = { [itemID] = true }, hide = { ["<GUID>"] = time hidden } }` with `Houses = { mine = Scan, guild = Scan }` (M35.2 wrote the shape that the next sentence describes: each house holds up to two sources), **per account**, in its own table, so that `prices` and its pruning are untouched.

`Scan = { src = "mine" | "guild", at = server time, by = GUID of the scanner, who = name, rows = rows read, skipped, n = items, left = items over `AH.MAX_ITEMS` that were left out, cut = the rule that cut a board (1 to 3, a `guild` board only), hash = the fingerprint in the claim (a `guild` board only, M35.5), blob = text }`, and each house keeps up to **two sources**: `mine` (the full list this player read) and `guild` (the board of §7, received). The page shows the newest of the two and lets the player pick the other (§11.1).

**`blob` is one text, not a table of tables** (the reason is memory and load time, §6.3). Entries sorted by `itemID`, joined with `;`; an entry is `gap,price,qty,lq` in **base 36**, `lq` being `level × 10 + quality` (two characters at most, so the quality costs almost nothing), and `gap` the difference from the previous `itemID` (the first is the id itself). The alphabet is `0-9a-z` and `,` `;`: nothing that needs an escape in a Lua string, so the saved file is a plain literal and loads fast.

### 6.2 What it weighs (arithmetic, and measured offline by `test_ah_store`)

An entry is counted as **14 bytes**: gap 1–3, price 3–5 (five base-36 characters reach 6,046 gold, six 217,678), quantity 1–3, `lq` 1–2, three commas and the `;`. **Tried offline on 2026-12-26 with invented houses** (2,500, 9,000 and 20,000 items, ids up to 60,000 and up to 250,000, prices and quantities drawn at random): **11.3 to 12.0 bytes** an entry, and half of that once deflated. The 14 is kept in the tables below as a margin, because no real house was seen.

| | Items | Bytes |
|---|---:|---:|
| A busy house, **assumed** (30,000 auctions, 9,000 different items: the owner said "tens of thousands of rows") | 9,000 | **126 KB** |
| The cap of one `mine` source, `AH.MAX_ITEMS` | 20,000 | **280 KB** |
| A board received (§7.3), `Board.MAX` | 2,500 | **35 KB** |
| One realm, three houses, `mine` + `guild`, all at the cap | | 3 × (280 + 35) = **0.95 MB** |
| The ceiling for the whole account, `AH.MAX_BYTES` | | **1.8 MB** (the guild's realm all at the cap, plus one other realm with `mine` only: 0.95 + 0.84) |
| A normal player, one realm, one or two houses scanned, boards of the others | | **0.15 to 0.45 MB** |

**Measured by M35.2** (`Tests/test_ah_store.lua`, invented houses of 2,500, 9,000 and 20,000 items, ids up to 60,000 and 250,000): **11.2 to 11.8 bytes** an entry, **224 KB for 20,000 items** (the test fails over 280 KB and over 14 bytes an entry). The worst text that is still valid (every number at its largest, ids spread to the limit) is **19 bytes** an entry, 380 KB for a scan at the cap: that is why `MAX_BYTES` is enforced on the bytes and not on the items, and a hand-made file cannot take more than 1.8 MB. `AH.MAX_BYTES` is 1,800,000 bytes (decimal, as the KB of this page); a price of 0 means *no buyout among the rows* (Q417).

If a house has more than `MAX_ITEMS` different items, the entries with the **highest value of the market** (`p × q`) are kept and the scan says how many were left out. Over `MAX_BYTES` the **oldest scan** goes whole (never half of one). The first real scan tells the true size of a house (`/accord debug` prints items, rows and bytes): if a house is far from 9,000 items the numbers above are redone before M35.4 (rule of stop, §10.4).

### 6.3 Memory and load time (AH-14)

- **Resident**: the blobs are strings, in memory from the login, so the whole of §6.2 counts: **0.15–0.45 MB for a normal player, 1.8 MB at the ceiling**, against 16.2 MB of the addon's peak with 25 languages ([Q398](SPEC-10-risks-open-questions.md)). Not tables: 9,000 entries as tables of three values would be about 9,000 × (56 + 3 × 16) ≈ 0.9 MB for a single house.
- **Opening the page** decodes **one** blob into four parallel arrays (id, price, quantity, `lq`). The estimate was 4 × 20,000 × 16 bytes ≈ 1.3 MB at the cap. **Measured by M35.2 (offline, after a garbage collection): 2.0 MB for 20,000 items, 1.0 MB for 9,000, 0.25 MB for 2,500**: a Lua array grows by doubling, so 20,000 entries sit in four arrays of 32,768 slots. This is **over the 2 MB of the rule of stop** ([§10.4](#104-rule-of-stop)) for a house at the cap, on top of the 0.15 to 1.8 MB of the blobs; the limit is not raised here. Released when the page closes (the next garbage cycle).
- **What M35.5 adds** (measured offline, after a garbage collection): **0.99 MB for the seconds in which the board of a 20,000-item scan is made**, 0.15 MB while a board of 2,500 items comes, 0.19 MB while it is checked, and nothing after but the board itself, which §6.2 counts. It reads the text entry by entry and never opens a scan into arrays.
- **What M35.6 must keep to**: a board can be made while the page is open (the player presses *Scan* on it), so **the page may take 1.0 MB at the cap, sorts included**, and the two together stay inside the 2 MB. Four arrays do not fit (2.0 MB). A way that does, by arithmetic: two arrays, the price in one and `id`, quantity and `lq` in one number of the other (21 + 20 + 11 bits, a Lua number holds 53) are 1.0 MB for 20,000 entries; the order of a sort (0.5 MB more) then needs a smaller `MAX_ITEMS`, or to be sorted in place. The other way is that the page lets go of its arrays while a scan is being shared. M35.6 measures what it takes (Q427).
- **What M35.6 does** ([Q428](SPEC-10-risks-open-questions.md)): neither two arrays nor letting go. The open scan is kept in **texts of binary records**, 13 bytes an item (about 260 KB at the cap), and the order of a sort in **2 bytes an item** (40 KB), so that the last eight sorts can be kept. A sort keeps no key and no name: it sorts short runs, writes each as such an order and merges them, reading a key again when its turn comes. **Measured offline** (`Tests/test_ah_page.lua`, after a garbage collection, 20,000 items): **563 KB held with eight sorts kept, 677 KB at the most while it reads and sorts**, 564 KB with the guild's board of the same size compared with the own scan, nothing left after the page closes. The row frames of the table are not in the figure (they were made before it was taken; offline they are not the game's). No unit of work between two looks at the frame's time takes more than **4 ms** (2 ms measured). Time in all, offline: reading the scan 39 ms, a sort by price, level or available 45 to 60 ms, by name 0.65 s; opening the page (read and sort by price) 114 ms in 56 slices, far under the 5 s. The game's client is faster or slower by an unknown factor.
- **With the tree, the search and the filters** (M35.7, the same test, the items spread over eight kinds): the kind of each item is **one byte** (20 KB at the cap) and the rows that pass the category, the search and the filters are an order of their own (40 KB). **605 KB held with eight sorts, 691 KB at the most** while it reads, places, sorts and narrows. Placing 20,000 items takes about 90 ms in all and one pass of search, filters and category about 50 ms, in slices; no unit of work over 4 ms (2 ms measured). Opening the page takes 226 ms in 113 slices.
- **Load time**: the saved literal has no escapes and no table constructor, so it is read as a copy of its bytes; the expectation is a few milliseconds per MB. **Measured by M35.2, offline** (Lua 5.1, one PC, a saved file of 1.79 MB with eight scans of 20,000 items, the median of 15 runs): **reading the file takes about 11 ms** (`loadfile`) and running it nothing; **the check of the login takes about 11 ms** for the eight blobs (it counts the entries with a plain search for `;`, about 1.5 ms a scan at the cap; a look at every character would cost 7 ms a scan, so the alphabet and every number are checked by `AH.Decode` when the page opens the scan, and a scan that fails there is dropped and counted); **`AH.Decode` of one scan at the cap takes about 33 ms**, which the page does in slices (M35.6). The game's own client is faster or slower by an unknown factor: the owner's `/accord debug Performance` after `v1.0.0` measures it there.

### 6.4 Ageing on the computer

- A `Scan` older than `AH.KEEP` = **14 days** is dropped at login; the house then reads *No scan*. Prices move in hours, so unlike `Prices` (30 days) an old list is worth less than the room it takes.
- The page shows the age always; rows are **dimmed after `AH.STALE` = 2 days** and the header says *Old scan* after 7 days (Q408).
- A newer scan **replaces** the older of the same source: no history is kept (no price curve, [V2 backlog](../roadmap/V2-backlog.md)).

### 6.5 Favourites

`fav` is **Accord's own** list, per account, up to `AH.MAX_FAV` = 500 items, about 8 bytes each on disk (4 KB), **never shared**. The game's favourites (`C_AuctionHouse.SetFavoriteItem`, `IsFavoriteItem`) are not used: they work only with the window open and writing them is a call to the server (AH-01). Q412. The list itself never leaves the computer; the one trace of it outside is that rule 2 of [§7.3](#73-which-2500-items-q403) lets a favourite of the scanner into the 2,500 items of the board, where nothing marks it.

## 7. What is shared

### 7.1 The three shapes, with arithmetic

The question was: every row, only what changed, or a summary per item. The limits that decide it ([SPEC-29 §5.3](SPEC-29-sync-engine.md#53-limits), none is raised): a login after days away costs the guild **60 KB** with up to 40 online (ENG-N4a); many logins together 10 KB each (ENG-N4); a client sends **500 B/min** on average and **2,048 B/min** at the busiest (ENG-N3); the largest record is 12,288 B; and **a page opens the whole `page` shelf of every writer** ([SPEC-29 §9.2](SPEC-29-sync-engine.md), measured: first page 4 minutes with three members online, still over ENG-N6).

| Shape | Size per house, with the format of §6.1 | Against the limits |
|---|---:|---|
| **Every row** (one per auction: item, count, buyout, bid, time) | 30,000 rows × about 22 B = **660 KB** | 11 times the login cap; at 2 KB/min it is 5.5 hours of one client's busiest rate. **No** |
| **Only the changes** since the last shared scan | between 10% and 40% of the items change price in a day: **13 to 50 KB** if the base is the same everywhere | It needs a base that every receiver holds, a chain of deltas, and a rule when two members scanned from different bases: with `own` revisions it is a new conflict policy, and the newcomer needs the whole base anyway (126 KB). **No**: more code in a frozen engine for the same worst case |
| **A summary per item, the whole house** | 9,000 items × 14 B = **126 KB** (280 KB at the cap) | Twice the login cap alone; the whole house on any shelf is **126 KB × three houses × every scanner's copy**. **No** as a whole |
| **A summary per item, the board only** | 2,500 items × 14 B = **35 KB** | One house is inside the 60 KB; transfer time at the proposed lane (§10.3) is 1.2 to 2.4 minutes. **Yes** |

**Decided (Q402, owner, 2026-12-26): share the board, keep the whole list.** *Keep everything* (decision 3) is about the player's own data and is complete: `mine` holds every item up to `MAX_ITEMS`. What travels is the **board**, a per-item summary of the 2,500 items that matter most, with the same fields (`p`, `q`, `l`, `ql`). The page works on either source with the same code and says which it shows (§11.1). If the owner wants the whole house shared, the format, the lane and the page do not change: only `Board.MAX` and the lane limits do, and that is decided by the measure of M35.5 (Q415).

### 7.2 Where it travels: the engine carries the claim, a lane carries the payload (Q404)

| Option | Size on the wire | Verdict |
|---|---|---|
| **(P) The payload as records in `page`** | 35 KB × 3 houses = 105 KB, **times every scanner whose `own` copy is still alive**; a page opens the whole shelf, so **every member who opens any page** downloads all of it | Breaks ENG-N6 and ENG-N4a for the whole guild. **No** |
| **(S) A new shelf for the auction data** | | A shelf is the protocol ([SPEC-29 §9.8](SPEC-29-sync-engine.md#98-a-set-of-a-later-version-m321)): a new version, the opposite of a frozen engine. **No** |
| **(M) The engine carries a signed claim; a separate lane carries the payload** | the claim, about 240 B with its list; the payload only when somebody asks | **Yes** |

Option (M) is a data set, `ahscan` (number from 50–59 or 65 up, the next free at M35.4, [SPEC-29 §9.8](SPEC-29-sync-engine.md#98-a-set-of-a-later-version-m321)), shelf `now`, policy **own**: the record `<GUID of the scanner>:<house>` says what that character last scanned (the GUID is in the id, as in `bnotes`: with the house alone, two scanners would write the same record). Body (text, about 70 B): `at` (scan time), `n` (items in the board), `rows` (rows read), `bytes` and `hash` (the first 9 bytes of SHA-256 of the payload, as 12 base-64 characters, the engine's own fingerprint form). Annex A of SPEC-29 gets the row: max record 160 B, end 14 days after `at`, author left: *goes*. By the weights of [SPEC-29 §9.5 and §9.8](SPEC-29-sync-engine.md#95-traffic), a changed line is about 110 B and each record 30 B of heading, 31 B of entry (a set that older clients do not know) and its 70 B: **240 B** for one house, **about 500 B** for a scanner of all three, **2.5 KB** for five such scanners at a login after days away, 4% of the 60 KB.

**As built (M35.4).** The number is **54**. The body is **one text**, `c = "at,n,rows,bytes,hash"`, the four numbers in base 36 in their one possible spelling: five named fields would make the record about 200 B by the engine's estimate, over the 160 (Q422). The largest record is **153 B**, its content 42 to 44 B. Another field, another spelling, a number out of range, a house that is not one of the three, or an author who is not the GUID of the id: refused. A client writes a claim after the player's own scan ends, or at the next login when the logout came first; never with no guild, in the demo, for a scan of another character of the account, of another realm (AH-07, Q421), older than 30 minutes, already claimed, or followed by somebody's newer one.

**Measured offline** (`test_ah_claim_traffic`: 40 clients, 1% of the packets lost, five seeds, each the average of ten players who come back one after the other after a week; bytes of the whole guild):

| One login after a week in which five members scanned | More than without claims (1.5 to 2.4 KB) |
|---|---|
| one house each, all five claims left | **+1.66 KB** (1.28 to 1.98) |
| all three houses each, the older claims taken back (§9): what the module leaves | **+1.62 KB** (1.38 to 1.96) |
| all three houses each, all fifteen claims left: every scanner logged out before taking the own one back | **+2.61 KB** (2.33 to 2.85): **0.11 KB over the 2.5 planned** (Q423) |

**The whole login in that worst case weighs 4.60 KB for the whole guild on average** (4.19 to 5.07 by seed; 1.99 KB without claims), and the dearest single one of fifty 8.4 KB: far from the 60 KB of ENG-N4a. A new claim costs the whole guild about 0.4 KB.

The payload is **not in the store**: it is a text of §6.1, in the saved file of whoever holds it, moved by the lane of §10.2.

### 7.3 Which 2,500 items (Q403)

The scanner chooses; a receiver never recomputes it, so two clients cannot disagree. The rule, in order, until `Board.MAX` is full:

1. Every item that the **guild's recipe catalogue** knows as a reagent or a product (`recipecat`, as far as the scanner's computer has it; without it the rule is skipped): the guild's crafting needs, about 1,000 to 1,500 items **[assumed, to be counted on the owner's real catalogue in M35.5]**.
2. Then the scanner's own favourites (a few) and the items of the *consumable*, *gem*, *enchant* and *trade goods* classes, by **value of the market** (`p × q`), descending.
3. Then the rest by value of the market. Ties: the lower `itemID`.

**As built (M35.5; M35.4 had rule 3 only):** the three rules in that order, over the items that have a buyout (Q417). Inside each rule the items go by the value of the market, then by the lower id, so when a rule alone has more than there is room for its best ones are kept. Rule 1 takes a recipe's product and materials from what this computer **already knows** (the materials that the recipes page read before); the game is not asked for hundreds of recipes at the end of a scan (Q425). The classes of rule 2 are *consumable* (0), *gem* (3), *trade goods* (7) and *item enhancement* (8); the numbers are **[verify]**, because the dump does not list `Enum.ItemClass`. How many items each rule gave on the owner's real catalogue is printed by `/accord debug` after a scan: it could not be counted offline.

The board says `n` items and which of the three rules cut it (`cut` = 1, 2 or 3; 0 = nothing was left out), so a reader knows whether an item that is missing was not on the market or was left out. **What travels** is `1<cut>;<board>`: the version of the format, the cut and the text of §6.1. The `bytes` and the `hash` of the claim are of all of it, so the version and the cut are signed too.

### 7.4 What a board is not

Not a price history, not a list of sellers, not the auctions of the scanner; no row of it can be traced to a person but its scanner.

### 7.5 What a receiver checks (AH-10)

In order, and **any failure drops the whole payload**, counted in `/accord debug` with the reason: the length equals `bytes`; the SHA-256 equals the signed `hash` (35 KB is 547 blocks of 64 bytes at 0.3 ms each **in the real client** ([SPEC-29 ENG-V5](SPEC-29-sync-engine.md#4-the-real-constraints)): **about 165 ms in all**, so always in slices of the executor, some 80 frames at 2 ms; the scanner pays the same once); the format version; at most `Board.MAX` entries; ids strictly increasing and at most 2,000,000; `p` from 1 to 9,999,999,999 copper (the game's gold limit); `q` from 1 to 999,999; `l` from 0 to 120; `n` equal to the announced `n`. A payload for an announcement that is no longer the newest of its house is not accepted.

**As built (M35.5, `Share.Check`):** in that order. Every number must be in its one possible spelling, and an item without a buyout (`p` = 0) is refused, because no honest board has one. A part is looked at when it comes: from a member of the guild, for the board that was asked for, a number that exists, the exact length, only characters of the format; anything else is not kept. **Who holds a board checks it once a session too**, before the first answer: a file that was changed by hand is dropped and never sent.

## 8. Who writes, and false prices (Q406)

**Approved by the owner on 2026-12-26.**

- **Who may announce**: any member whose key the engine accepts; the announcement is a signed revision, so its author cannot be forged by a carrier ([SPEC-29 ENG-S2, ENG-S5](SPEC-29-sync-engine.md)). Rank is not asked: the owner asked for "any member, signed", and a price list is not a power.
- **What the signature proves** is who said it and that the payload is the one announced (the hash). It does **not** prove that the prices are true: a member can scan honestly, then edit the file, or modify the client.
- **What a false price costs a reader**: a look. Accord buys nothing (AH-01), and the prices of the new page feed no calculation of the shopping list, the orders or the goals (Q411). That is why a heavier defence is not bought now.
- **The defences that cost nothing**: the author's name and the age are on every list; **an outlier mark** on a row whose price is more than 20 times above or below the same item in the other source of the house (when both exist), with the tooltip *Differs a lot from your own scan*; the format checks of §7.5; at most one accepted announcement per house per writer every 10 minutes; the engine's own limits per writer.
- **What the player can do**: *Hide this player's scans* in the source menu of the page, **local** (a list of up to 50 GUIDs in `ahouse`), and a hidden author's announcements are not fetched.
- **What is not built**: an officers' list that mutes a scanner for everybody (a second set, for which the engine has no lines left, §10.1). If somebody abuses it, that is the reason to build it; Q406 says so, and R63 is its risk.

## 9. Newest wins and ageing (AH-06, Q408)

- For one house the **newest announcement by engine stamp** (then leaf, as always, never by arrival) is *the* shared scan. Older announcements of other authors stay in the store until their end, 14 days after `at`, because they cost about 130 B each; their payloads are not fetched.
- The author's `at` must lie within 30 minutes **before** the stamp of the revision, otherwise the announcement is ignored (a clock set wrong cannot win the newest).
- A writer who **sees a newer scan of a house than its own** retires its own older record for that house at the next quiet moment (a deletion of its own record, one more small change for the guild), so a house settles at about one live record.
- The payload is kept by whoever fetched it, **replaced** by the next newer one of the house, dropped at 14 days.
- **As built (M35.4)**: two claims of the same second are ordered by the id of the record, not by the leaf, which the modules do not see: also the same on every client (Q422). A claim of an author hidden on this computer, or of one who left the guild, does not count. The own older claim is taken back 1 to 5 minutes after the newer one is here, never in a fight or an instance. A second claim of a house within 10 minutes of the last one accepted **waits** (it is asked for again later), it is not refused for good. An honest client never sends one: its own next claim waits for the ten minutes.
- **Two scans are never merged** (AH-06). The page shows one source of a house at a time: the newest by `at` by default (the player's `mine` if it is as new), and a menu says what else exists, with age and author.

## 10. The engine

### 10.1 Lines

**About 10 lines are left of 12,000** ([SPEC-29 §7.2](SPEC-29-sync-engine.md#72-simpler-measured), M33.4: 11,990; counted again on 2026-12-26: 11,991). The first version of this page said 58, an older number. So the set must be **at most 8 lines**: 1 in `Engine/Sets.lua` and at most 7 in `Store.SETS`. It is possible: `eventlog` took 6 in all, `cdown` 8, `bnotes` 12 with its two rules more. The rate of a writer (§8) and every other rule therefore live in the module, not in the table. **After it 1 or 2 lines are left**, so the next set of any milestone needs the owner to raise the limit, and a mute for officers (§8) would too. `Data/AuctionHouse/` and the lane are **outside the count**, like `Data/GuildBlacklist.lua`. Nothing else of the engine or of `Net/Transport.lua` changes: no shelf, no message type, no change of protocol.

**As built (M35.4): 6 lines**, 1 in `Engine/Sets.lua` and 5 in `Store.SETS`: 11,996, so **4 are left** ([SPEC-29 §7.2](SPEC-29-sync-engine.md#72-simpler-measured)). **M35.5 adds none.**

### 10.2 The lane (M35.5)

The payload moves **beside the engine, on an addon prefix of its own**, with its own small queue in `Lane.lua`. The game counts each prefix apart ([SPEC-29 ENG-V2](SPEC-29-sync-engine.md#4-the-real-constraints)), so a board that is leaving never delays the engine or the messages of the other modules (`Net/Transport.lua`), as they would if it used theirs. It goes in parts of **at most 240 bytes** (the addon message limit of 255 less a header of 15), numbered `k` of `m`, each with the hash prefix of the announcement it belongs to.

1. **Ask.** A player opens the page of a house, and the newest announced scan is newer than what they hold: the page says *A newer scan by Alice, 1 h ago, 35 KB, about 2 minutes: Get it*. **One click** (§11.4); nothing is fetched by itself. The request is the short-lived message `AHWANT <house> <hash prefix>` on `GUILD`.
2. **Hold and answer.** A member who holds that payload and is not in an instance, a fight or a battleground answers the first request with `CLAIM` and serves it **by whisper**; with **three askers or more within 30 seconds** it is said once on `GUILD` (the same rule as the page shelf, [SPEC-29 §9.3](SPEC-29-sync-engine.md)), so 40 members cost the guild one 35 KB transfer and not forty.
3. **Receive.** Parts arrive in any order; a part is kept for at most 10 minutes; when all are here the checks of §7.5 run and the payload is accepted whole or dropped. A missing part is asked again, at most 3 times, from another holder.
4. **Hold.** The receiver is now a holder, and answers like the others; the author need not be online.

**As built (M35.5).** The prefix is `AzAcAH`; a part is 240 bytes of the payload with 9 before it, 255 with the prefix, the most the game takes. Four messages: `W` *I want it* (with the list of what lacks, when it is not everything), `C` *I send it, done in so many seconds*, `P` a part, `Q` *I do not want it any more*. The rules that the text above left open (Q424):

- **Who answers**: whoever holds the newest board waits a random 0.5 to 4 s, and longer if it sent the same member this board already, is sending another one, or heard somebody else say that they send it. Who hears a `C` first stays silent. Two at once: the higher of two random numbers sends, and who has begun already goes before everybody.
- **Whisper or guild**: with three members or more waiting for the same board the parts go once on `GUILD`; with one, by whisper. With two it stays as it was, and they are served one after the other. Who asks while it is being said on `GUILD` joins: only the parts that somebody still lacks are said.
- **Asking again**: 15 to 23 s after the last part or after the time that the holder said, never within 60 s of the last request, three times at most. Two requests that nobody answers: *nobody who has it is online*. After ten minutes all of it is given up.
- **A fight** holds what is being sent for up to 60 s, then it ends; **an instance or a battleground** ends it at once, and the others go on with what lacks. The one who asked and enters an instance stops too, and keeps nothing.
- **A member is heard once in 50 s** for each board, so that nobody can use up the hour of the holders by asking.
- **A member of bad faith** can spoil a transfer by sending a wrong part: the whole is dropped and the player presses again. It costs time and never a wrong price; there is no list of who did it (Q426).

### 10.3 The limit of the lane: ENG-N12 (Q405, approved)

The lane is a **user-started bulk transfer**, which none of the limits of §5.3 was made for: 35 KB in 73 seconds is 29 KB a minute, **14 times the busiest rate of ENG-N3** (2,048 B/min). It cannot fit that rate, and the rate is not raised for the rest. So the lane has its own limit, **approved by the owner on 2026-12-26**: a holder serves **one request at a time**, at most **2 packets a second by whisper** (480 B/s) and **1 a second on `GUILD`**, at most **150 KB an hour**, never in an instance, a battleground or a fight, and **stops at once** when the player enters one. The 1 on `GUILD` is not a choice: the game lets out 10 packets for each prefix and then one a second (ENG-V2), and only whispers are free of that. Receiving: one house per scan per client, `AHWANT` at most once a minute per house. Asking counts too, and the hour is kept over a `/reload`.

**Measured by M35.5, offline** (`test_ah_lane` and `test_ah_lane_traffic`: the real files on a network of the tests, a board of 2,500 items and 36.8 KB, five seeds; nothing in the game):

| Case (five seeds; KB of 1,024 bytes, so the limit of an hour is 146.5) | 40 online | 80 online |
|---|---|---|
| **One member asks**, nothing lost | 154 packets, 39,099 bytes in all, **88 s** from the click to the saved board | the same |
| **Ten ask within 30 s**, nothing lost (12 online) | 166 packets on `GUILD`, 2 by whisper, all have it **154 s** after the last click | – |
| **Everybody asks within 30 s**, 1% lost: the whole guild sends | **54 to 57 KB**, 1.4 boards | **68 to 72 KB**, 1.6 to 1.8 boards |
| ... half of them have it after / the last one | 214 to 226 s / 338 to 374 s | 238 to 271 s / 430 to 470 s |
| ... the most that one client sent | 42 KB | 42 KB |
| **One after the other during an hour**, 5% lost: a member | 22 to 27 KB | 11 to 13 KB |
| ... half have it after / the last one | 288 to 360 s / 513 to 600 s | 340 to 418 s / 577 to 596 s |
| ... had to press again (all five seeds together) | 25 times for 195 members | 30 times for 395 |
| ... the most that one client sent in an hour | 146 KB, the limit | 146 KB, the limit |
| **A login after a week**, five scanners of three houses, the whole guild | 4.2 KB on average, the dearest 5.8; **the lane 0** | 4.6 KB on average, the dearest 10.3; **the lane 0** |
| ... and one board, if the player then asks for it | 34 KB more: 40 KB at most | 34 KB more: 44 KB at most |

In no seed did a client pass 2 packets a second by whisper, 1 on `GUILD` or 150,000 bytes an hour, and none sent anything in an instance, a battleground or a fight (the network of the tests fails the test if one does). The first plan said 146 packets and 73 s for one board by whisper; a board takes the dearest items, whose numbers are the longest (14.7 bytes an item here, against the 11 to 12 of a whole house), and the question, the answer and the check take the rest. The `C` of a holder counts in its one packet a second on `GUILD`. The slow part of a broadcast is what gets lost: one part in a hundred lost means that four listeners in five lack at least one and ask again a minute later.

The engine's traffic for the claim itself: one scan of one house is **about 240 B** for the guild (§7.2), inside the ordinary records of [§9.5](SPEC-29-sync-engine.md#95-traffic). A scanner can scan at most once every 15 minutes, so **≤ 30 B/min** from one scanner.

### 10.4 Rule of stop

If M35.5 measures, on the simulator, a login after days away over **60 KB** with the claims in (ENG-N4a), or the lane over its own limit, or the memory of §6.3 over 2 MB, **the work stops before any page of the sharing** and the owner is asked ([M33 had the same rule](../roadmap/M33-shared-blacklist.md)).

**Read by M35.5 (2026-12-26): nothing stops.** A login after a week costs 10.3 KB at the most of 30 (limit 60), 44 KB with a board fetched by hand after it. The lane never passed its own limit in any of the 20 simulated guilds (two sizes, five seeds, two ways of asking). The lane's own memory is 0.99 MB at the most (limit 2). The 2.0 MB of the page as M35.2 measured it are **not** settled by this step: §6.3 says what M35.6 must keep to.

## 11. The page

### 11.1 Place, house and source

A page **Auction house** of the *Economy* destination (`UI/AuctionHouse.lua`, icon: `gavel`, the icon of the auction in [ui-icons](ui-icons.md), [Q429](SPEC-10-risks-open-questions.md)), after *Goals*, behind `econ` and `auctionhouse`. It uses `Widgets.DataTable` ([ui-style §9.9](ui-style.md)) for the table, the Material 3 rules of [ui-style §9](ui-style.md#9-the-material-3-rules-adr-0027) and the three themes.

**Which house it opens on** (Q409), the first that applies: (1) the house that is **open in the game now**; (2) the house this player **last scanned**; (3) the house of the character's faction (Alliance, Horde); (4) the house with the **newest scan of any source**; (5) `neutral`. A **three-way chip** *Alliance · Neutral · Horde* is always on the toolbar; each chip has the age of its newest scan (*2 h*, or *—*) and is dimmed when it has none; the tooltip names the author and the source. An empty house shows *Nobody in the guild has scanned this house yet. Open it in the game and press the scan button.*

**The source** of a house is the newest of `mine` (all items) and `guild` (the board). A line under the toolbar says: *Your scan, 3 h ago, 9,104 items* or *Board from Alice, 1 h ago, 2,500 of the house's items*, and a small menu changes the source and hides an author (§8).

### 11.2 What it replicates

| Part of the game's window | The page |
|---|---|
| Category list with sub-categories | A tree on the left built from the game's own categories at run time: classes from `C_Item.GetItemClassInfo`, sub-classes from `GetItemSubClassInfo` (and the auction house's `GetFilterGroups` for the grouping), each item placed by `GetItemInfoInstant(itemID)`. The names are the client's own, so the page adds **no locale key for a category** ([LANG-04](SPEC-27-languages.md)). A node shows its item count. *All* at the top |
| Search box | Substring of the name, case-insensitive, over the loaded names (§11.3), in slices |
| *Filter* button | A menu: quality (Poor to Legendary, as checkboxes), **level range** (two numbers), *Only favourites*; a chip row shows what is active, *Clear* removes all |
| Favourites star | A star on each row, Accord's own list (§6.5); *Only favourites* in the Filter |
| Table | **Price** (the coin icons: gold, silver, copper, as `GetCoinTextureString` draws them), **Name** (the item's icon and its quality colour), **Level**, **Available**; a click on a header sorts, a second click reverses; scroll bar |
| Tooltip | The game's item tooltip on the row, as the Builds page does |
| Favourites list | The *Only favourites* filter: the favourites that the open scan has ([Q435](SPEC-10-risks-open-questions.md)) |
| Not copied | Buying, bidding, selling, the *Auctions* tab, the *Buy* and *Bid* buttons, commodity purchase (AH-01) |

**Built by M35.7.** `Data/AuctionHouse/Tree.lua` makes the tree from the items of the open scan: only classes and sub-classes that hold an item, in the order of their names, without `GetFilterGroups` (it groups filters, not categories); an item whose class the client does not know is under the client's word *Other*, so that every item is in one node and the counts add up ([Q434](SPEC-10-risks-open-questions.md)). A click on a class opens it, a second click closes it. The counts follow the search and the filters, not the chosen category. Search, filters and category are one pass over the order of the sort; a new one stops the old work, and all of them last while the page is open ([Q435](SPEC-10-risks-open-questions.md), [Q437](SPEC-10-risks-open-questions.md)). The footer says how many names are still missing from a search ([Q436](SPEC-10-risks-open-questions.md)).

### 11.3 Cost (AH-14, arithmetic)

**Built by M35.6 and measured offline** (§6.3): the arithmetic below was written before the code; the sorts cost less. Until the tree of M35.7 the page opens **sorted by price, cheapest first**, so that opening it needs no name ([Q430](SPEC-10-risks-open-questions.md)); the rows on screen ask for their names, and the names of the whole list are asked for only while it is sorted by name, 40 every quarter of a second, the list sorted again every 10 seconds as they come.

- **Rows on screen**: about 16 row frames, recycled, whatever the number of items.
- **Sorting** 20,000 items by price takes about 20,000 × 14.3 ≈ 290,000 comparisons, roughly 0.15 to 0.3 s in one piece in Lua: too long for a frame, so it runs in the executor in slices of 1,000 comparisons (about 290 frames, **under 5 s**, with *Sorting…* shown) and the result is **cached** by house, source, key and direction until the scan changes. A category of 3,000 items (a large one) needs 35,000 comparisons, **about 35 frames**. The default view (a category, by name) is the one that matters and stays under a second.
- **Names** are not saved (Q413): 20,000 names would be 0.4 MB more on disk. The page asks the client for the names of **the items of the current category** with `C_Item.RequestLoadItemDataByID`, in slices; a name that is not yet here shows as the item id in grey, and the footer says *Loading names: 420 left*. Sorting by name uses the names that are loaded; the rest goes last. At scan time the rows carry names for free, but they are used only to warm the client's cache, never kept.
- **Search** over 20,000 loaded names is about 6 ms per pass; sliced.

### 11.4 Fetching from the page

If the newest shared scan of the chosen house is newer than what the player holds, the line of §11.1 has **one button, *Get it***, with the size and an estimate (*35 KB, about 2 minutes*). It opens the popup (§12). Nothing is fetched on opening the page, so a member who never presses it never pays the traffic (and the lane's budget is not touched).

**M35.6** has the button, and until the popup of M35.8 the same line says how the fetch goes: *Asking the guild…*, *Receiving: part 3 of 40*, or *It could not be fetched. Try again later.* with the button again ([Q433](SPEC-10-risks-open-questions.md)). On a board of somebody else, a price **more than 20 times** above or below the same item of the player's own scan is marked (§8, [Q431](SPEC-10-risks-open-questions.md)).

## 12. The popup (decision 6)

A small card, **not modal**, at the right edge of the auction house window when it is open (as the side tab is), or over the page otherwise. It has **two parts**, each with its own bar:

| Part | Shows | Ends with |
|---|---|---|
| **1. Reading the house** | Waiting for the server (a bar that counts 60 s, the timeout of `Prices.TIMEOUT`), then *Reading rows 12,000 / 31,200* (the bar is `rows ÷ total`, known when the list arrives), then *Building the list: 8,412 items* | *Alliance house: 9,104 items from 31,200 rows, read in 14 s* (or *Refused: another addon scanned in the last 15 minutes*, *Closed before the end: nothing was kept*, *Unknown house*) |
| **2. Sharing** | After the player's own scan: *Announced to the guild* (immediately), then *Waiting for requests* and, once someone asks, *Sending to Bob: part 118 / 146*; after **Get it**: *Receiving from Carol: part 40 / 146, about 1 min left*, *Checking*, *Saved* | *Sent to 3 members*; *Received the Neutral house, scan by Carol, 2 h ago*; or *Damaged, dropped* / *Nobody who has it is online* / *Stopped: you entered an instance* |

- Opens on the player's scan press (from any of the three buttons, AH-12) and on **Get it**; it **never** opens by itself for a request served to somebody else (that appears only as a line in the page's footer and in `/accord debug`, so a player in a raid is not disturbed).
- *Cancel* stops the reading of part 1 (nothing is kept) or the fetching or serving of part 2. Closing the window does not stop either.
- The popup uses the bus events of the scan (`AH_SCAN`, §5) and of the lane; its texts are a handful of keys, **written in all the interface languages** in M35.8, as the rule of the day says.
- **With the switch `auctionhouse` off** (as every release so far) and `econ` on, a press of the tab or of the *Shopping list* button that starts a scan, or that the game refuses at once, opens the card with **part 1 only**, drawn from `Prices:ScanState()` and redrawn at each batch of rows (`Prices:Subscribe`): the wait, the rows, then *Auction house scanned: N prices kept on this computer*, *Refused* or *Closed before the end*. There is no *Cancel* (`Prices` cannot stop a scan): the cross closes the card and the scan goes on. `AH.Scan`, `AH.Share` and `AH.Lane` stay unregistered ([Q453](SPEC-10-risks-open-questions.md)).

**Built by M35.8** (`Tests/test_ah_popup.lua`; offline, nothing tried in the game):

- **Place** ([Q443](SPEC-10-risks-open-questions.md)): under the side tab at the right edge of the game's window; with that window closed, over the Auction house page; with neither, at the right of the screen. It follows the window and the page as they are opened, closed or moved. A timer runs only while the card is shown and something counts down (the wait for the server, the wait before *Get it* may be pressed again, the time left of a fetch).
- **Third button** ([Q438](SPEC-10-risks-open-questions.md)): the page has a scan button of its own. All three call the same action and have the same tooltip, with the line about reading and sharing while the switch is on ([Q440](SPEC-10-risks-open-questions.md)).
- **Fight, instance, guild** ([Q441](SPEC-10-risks-open-questions.md)): the card shows the work and does not decide it, so they act the same with it open or closed. A fight cancels nothing: the rows are read on and parts that are on their way still come; what waits for the end of the fight says *Paused: you are in a fight*, and shows its progress again after it. An instance or a change of guild end the reading (`AH.Scan`) and the fetch (`AH.Lane`), and the card says *Stopped: you entered an instance* or *your guild changed*; what is sent to others follows the lane. A scan that is building its list is not stopped: every row was read.
- **Sharing**: when the own scan is not announced the card says why ([Q439](SPEC-10-risks-open-questions.md)); *Cancel* on the sending calls `AH.Lane:StopServing`, and the same board is not answered for 10 minutes ([Q442](SPEC-10-risks-open-questions.md)). A board sent while the card is closed is one line in the footer of the page and in `/accord debug`.

## 13. Privacy and *What I share* (AH-03, AH-08)

- The row *Auction prices* of *What I share* ([SPEC-17 §11](SPEC-17-guild-economy.md#11-what-i-share-appearance-diagnostics-demo)) stays *only on this computer* **for the shopping list's prices**, and a new row **Auction house scans** says: *the board of each house you scan on the guild's realm: item, lowest price, how many, level, your name and the time*. No seller names, no bids, no prices that Accord saw before the switch was turned on.
- **No switch for the player to stop sharing** after pressing the scan button, by [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md): the click on a button that says what it does is the consent, as for the blacklist. The way not to share is not to press the button; *Delete my auction scans* in Settings removes `mine`, the received boards and the favourites from this computer (the signed claims already given stay until their end, 14 days, like any record; Q407).

**As built (M35.9).** The row *Auction house scans* (`UI/ShareModel.lua`, id `ahscan`, behind the switch) says what a scan gives, and lists the own claims; while the switch is on the row *Auction prices* speaks of the shopping list's prices only. *Delete my auction scans* is in *Settings*, *Saved data* (press, then *Confirm*); `AH.Clear()` says `AH_CLEARED` on the bus, the page lets go of what it read and the card loses its finished parts. Work in progress goes on ([Q444](SPEC-10-risks-open-questions.md), [Q445](SPEC-10-risks-open-questions.md)). What to try in the game: [the checklist of M35](../checklists/M35.md).

## 14. Tests and acceptance

The tests of each step are named in the [roadmap](../roadmap/M35-auction-house.md). The acceptance of the milestone, **in the game, after `v1.0.0`, with a guildmate** (R24 applies to all of it): the owner scans the house that is open, the key is the right one (**check 1**, the first thing that is not known); the same house scanned by two members shows the newer; a third member gets the board by **Get it** with the popup in step; a scan of a house of the other faction is possible and shows under its own chip; the page shows the categories the game shows; nothing is bought, bid, posted or favourited in the game's own list; and the file and the memory are not worse than the numbers of §6 (`/accord debug`).

## 15. Open questions

[SPEC-10 Q401 to Q445](SPEC-10-risks-open-questions.md), each with an answer. **Decided by the owner on 2026-12-26:** Q401, Q402 (what is shared), Q405 (the limit of the lane) and Q406 (who is trusted). The others keep the recommended answer unless the owner changes it; none blocks a step.
