# SPEC-17: Guild economy

Specification of milestone M13 ([roadmap](../roadmap/M13-economy.md)): the **crafting orders** with their states, born from the M3 requests and from "who can craft" ([SPEC-06](SPEC-06-professions-recipes.md)); the guild's **demand for materials**; each player's **wish list**; the personal **shopping list**, with the *owned/needed* counts that the M17 professions assistant reuses; the **buy/sell board** (WTS/WTB) with the double manual confirmation; the **guild goals** read from the bank logs ([SPEC-08](SPEC-08-guild-bank.md)); and the peer-to-peer **guild auctions**, without a host (M13.10, after M14, owner's answer of 2026-11-28). Each section names the step that delivers it (M13.2–M13.10; M13.11 is the test and the `v0.13.0` release). The choices that belong to the owner are in [SPEC-10](SPEC-10-risks-open-questions.md) (Q40–Q49), with a proposal that the code applies until the owner answers. The architecture decision is [ADR 0028](../adr/0028-guild-economy-never-moves-gold-or-items-each-side-writes-its-own-record.md).

Code names, fields and interface texts are in English (with the Italian translation in `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). Record times are server times in seconds (`Compat.ServerTime()`); a **day** is the UTC day written `YYYYMMDD`, as in [SPEC-12](SPEC-12-officer-tools.md). Lengths are in UTF-8 **bytes** (an Italian accented letter counts 2). An **item** is its `itemID`; variants (enchants, suffixes) do not count in M13.

## 1. Principles

The owner's integration rules apply ([SPEC-14 §1](SPEC-14-calendar-raids-season.md#1-principles), [ADR 0022](../adr/0022-integrations-with-raid-and-loot-addons.md)), and so does what always stays out ([SPEC-00 §3](SPEC-00-vision-scope.md#3-what-stays-out-always)). In addition:

| # | Rule | What it means here |
|---|---|---|
| ECO-01 | **The addon never moves gold or items** | no call that trades, mails, buys, sells, deposits or withdraws (`InitiateTrade`, `AcceptTrade`, `SendMail`, `TakeInboxItem`, `PlaceAuctionBid`, `C_CraftingOrders.PlaceNewOrder`, `DepositGuildBankMoney`…), in any M13 module; an order, a deal or a goal **records** what the players do by hand in the game. The test of every step replaces those functions in the mock client with versions that fail the test if called, as REC-01 |
| ECO-02 | **Everyone writes only their own part** | an order and a deal involve two players: each writes **their own record** (the buyer theirs, the crafter theirs), and the state that is shown is derived from the two; no record has two authors, so nobody changes the other's part and two simultaneous writes do not fight over the same `rev` (§3.2, §7.2) |
| ECO-03 | **Closed only by both** | an order is *delivered* and a deal is *concluded* only when **both** have confirmed it by hand; a confirmation from one side only stays open, and says so |
| ECO-04 | **Prices as text** | the price of an order or of an ad is a text written by the player (`"5g"`, `"materials + tip"`), never a number the addon collects; no accounts, no balances, no fees |
| ECO-05 | **What one owns stays on the computer** | the counts of bags, bank, alts and mail (§5) stay only on this computer and never travel; the shopping list is private until the player presses *Ask the guild* or *Ask the bank*, and even then only what is **missing** goes out |
| ECO-06 | **Own prices, no other addon** | auction prices are Accord's own: read from the game's auction house (the full scan the player starts, and the results they are already browsing), kept only on this computer per realm and faction, never sent (§5.7); no other addon is read or required. **Since 2026-12-26 (owner): this holds for the shopping list's prices, but not for the new *Auction house* page, whose scans are shared with the guild: [SPEC-32](SPEC-32-auction-house.md), [ADR 0055](../adr/0055-auction-house-data-shared-with-the-guild-reverses-eco-06.md); it applies from the day its switch is turned on. Built by M35 (M35.1 to M35.9), with the switch still off** ([SPEC-19 COM-09](SPEC-19-community.md), [ADR 0022](../adr/0022-integrations-with-raid-and-loot-addons.md) point 4) |
| ECO-07 | **Shared traffic does not grow** | M13 adds four small sets, written on click (§10); the limit of [SPEC-09 §7](SPEC-09-quality-release.md#7-shared-traffic-budget-m10) stays what it is today |

## 2. Modules, switch, local data

### 2.1 The `econ` switch

All of M13 is behind a new switch, **`econ`**, in [`Core/Features.lua`](../../AzerothAccord/Core/Features.lua), turned **on** by M13.11 (off in steps M13.2–M13.9). Off: nothing of M13 is visible (neither the *Market* view, nor the *Shopping list* page, nor the Action Center rows, nor the *What I share* rows), the `/accord market` and `/accord shopping` commands answer like unknown commands, the `orders`, `wish`, `board` and `goals` sets are not written, not accepted and not sent (`feature = "econ"` in the set's definition), the `ec` summary is not sent (§10.2), the inventory is not read and the auction house is not read (no prices, no scan). The *Request craft* button stays the M3 one (a pre-filled whisper).

`econ` does **not** turn on other switches (no entry in `Features.IMPLIES`): the Action Center rows and the notices also need `actions`; everything else uses sets without a switch (`recipes`, `recipecat`, `bank`, `bankreq`). Like the other switches, the modules ask `Features.On("econ")` when they act, never once only at load. The tests turn it on and off (`Tests/test_features.lua` and the tests of every step, §12).

### 2.2 New files

| File | Content | Step |
|---|---|---|
| `Data/Orders.lua` | the `orders` set, the derived states, the migration of the M3 reminders, the `orders` Action Center provider, the notices (§3) | M13.2 |
| `UI/Market.lua` | the *Market* view and its modes (`View.AddMode`), used by all the steps | M13.2 |
| `UI/Orders.lua` | the *Orders* mode of the *Market* view, the *New order* window, the *Market* section of the member card | M13.2 |
| `Data/Reagents.lua` | the materials of a recipe read from the game, their cache, the breakdown of intermediates (§5.2, §5.3); reused by M17 | M13.3 |
| `Data/Demand.lua` | the demand for materials, computed (§4.1) | M13.3 |
| `Data/Wishlist.lua`, `UI/Wishlist.lua` | the `wish` set and the *Wishlist* mode (§4.2) | M13.3 |
| `Data/Inventory.lua` | the owned counts: bags, bank, alts, mail, guild bank (§5.4, §5.5); **the module M17 reuses** | M13.4 |
| `Data/Prices.lua` | Accord's own auction prices, from the game's auction house (§5.7); reused by M17 | M13.4 (own prices since 2026-11-28) |
| `Data/Shopping.lua`, `UI/Shopping.lua` | the shopping list and the *Shopping list* page of the *Professions* view (§5) | M13.4 |
| `Data/Board.lua`, `UI/Board.lua` | the `board` set and the *Board* mode (§6) | M13.5 |
| `Data/Goals.lua`, `UI/Goals.lua` | the `goals` set, the progress from the logs, the *Goals* page of Economy (§7) | M13.9 |

**One new view**, *Market* (`market` in `Config.VIEWS`, after `bank`; `/accord market`), with the *Wishlist*, *Demand* and *Board* modes (`View.AddMode`, in this order, each added by its step). Since the M13.7 navigation ([ui-style §9.11](ui-style.md#911-navigation-two-levels-owner-2026-11-27)) the **Orders** are a page of *Professions* and the **goals** (M13.9) a page of *Economy* (`goals` in `Config.VIEWS`, after *Market*; `/accord goals`). The shopping list is a page of the *Professions* view (`/accord shopping`), next to the catalogue, because it starts from the recipes and because M17 adds the *Levelling* page to it.

### 2.3 Bus events

`ORDERS_CHANGED(id)` (an order or the crafter's part arrived or written; `id` nil = several orders), `WISHLIST_CHANGED(guid)`, `DEMAND_CHANGED()` (the demand recomputed), `INVENTORY_CHANGED(guid)` (the counts of a character of the account: bags, bank or mail), `REAGENTS_CHANGED(recipeID)` (the materials of a recipe read from the game), `PRICES_CHANGED()` (own prices written: a scan read or results browsed), `PRICES_SCAN()` (the auction house opened or closed, a scan started, refused or finished), `SHOPPING_CHANGED()`, `BOARD_CHANGED(id)`, `GOALS_CHANGED(id)`. They are added to the header of `Core/Bus.lua`. `INVENTORY_CHANGED`, `REAGENTS_CHANGED` and `PRICES_CHANGED` are the interface M17 listens to.

### 2.4 Local data

No schema migration: the new keys are added where missing, on first use.

| Key | Content | Section |
|---|---|---|
| `AzerothAccordPersonalDB.inventory` (in `AzerothAccordDB.inventory` until M19.3, [SPEC-23 §3.1](SPEC-23-personal.md#31-the-azerothaccordpersonaldb-file)) | `[realm][GUID] = { name, faction, bags, bank, mail, bagsAt, bankAt, mailAt, mailPartial }`: for each character of the account the `{ [itemID] = n }` counts of bags and bank from the last read and its time; `mail` is the list `{ { i = itemID, n, x = time at which the message expires } }`, `mailMoney` the gold of the messages `{ { c = copper, x } }` (#453, [SPEC-23 §2.8](SPEC-23-personal.md)) (so a message that expired between two visits stops counting); the `"*"` key holds `{ bank, bankAt }` of the account bank, if the client has one, counted only once (M13.4) | §5.4 |
| `AzerothAccordDB.reagents` | `[recipeID] = { out, made, r = { { itemID, n } … }, at, build }`: the materials of a recipe as the game gave them | §5.2 |
| `AzerothAccordDB.shopping` | `{ list = { { recipe, n, line } … }, breakdown, alts, mail, missingOnly, skill, at }`: the account's shopping list (`n` = how many times to craft the recipe, `line` = the profession it was added from; `alts` and `mail` count until they are `false`) | §5.1 |
| `GuildKey:Data().econ` | `{ next, seen, migrated, hidden, boardNext, boardWarned, reached, goalSeen }`: the id counter, the notice ledgers, the M3 reminders already offered as orders, the board authors hidden by this player, the ad counter, the board notice already read, the goals this client has seen reached and, without the Action Center, those already announced | §3, §6, §7 |

`inventory`, `reagents` and `shopping` are **per account** (all the characters of the computer see them) and **outside any guild**: an alt in another guild counts all the same (§5.4). None of this is sent (ECO-05) and none of it enters the personal backup (M7.5): the inventory is re-read, the materials are asked of the game, the list is rebuilt. *Delete guild data* (M6.1) removes `econ`, not the inventory.

## 3. Crafting orders (M13.2)

An **order** says: *buyer B asks crafter C to craft recipe R `n` times*. It is born from *Request craft* (SPEC-06 §2.3), which with `econ` on opens the *New order* window instead of just the whisper.

### 3.1 The `orders` set

A set synchronised on `GUILD`, with two record types, one per party (ECO-02):

| Record | Id | Fields | Who writes | `maxBytes` |
|---|---|---|---|---|
| Order | `O:<buyer GUID>:<n>` | `crafter` (GUID), `recipe` (spellID), `item` (itemID crafted, if known), `count` (1–`Orders.MAX_COUNT` = 200), `mats` = `buyer` \| `crafter` \| `mixed` (who brings the materials), `price` (0–24 bytes, text, ECO-04), `note` (0–80 bytes), `by` (day, optional: by when), `created`, `state` = `open` \| `received` \| `cancelled`, `closed` (time, with a state other than `open`) | the buyer's account | 512 |
| Crafter's part | `A:<buyer GUID>:<n>` (same number as the order) | `crafter` (GUID), `state` = `accepted` \| `declined` \| `working` \| `ready` \| `handed`, `note` (0–80 bytes), `at` (time of the last step) | the account of the order's crafter | 384 |

The sizes are those estimated by `Config.EstimateSize`, which also counts the field names: with note and price at the maximum an order reaches about 420 and a part about 280, so the limits are 512 and 384 (M13.2; on the wire the estimates of §10.1 stand). The set's `maxBytes` is 512, the part is held to 384 by `Orders.ValidRecord`. `item` is not written for now: the crafted item will be given by the recipe schema (M13.3).

The number `n` grows per buyer (`GuildKey:Data().econ.next`, never below the highest number the client holds); an order is not reused. `note` and `price` go through the cleaning of SPEC-15 §4.4 (no `|`, newlines or control characters).

### 3.2 The states that are shown

The state of the order is not written: every client **derives** it from the two records, in the same way (`Orders.State(o, a)`):

| State | When | Who can act |
|---|---|---|
| *requested* | order `open`, no crafter's part (or a part from another character) | the crafter accepts or declines; the buyer cancels |
| *accepted* | order `open`, part `accepted` | the crafter moves to *in progress* or *ready*, or gives up (`declined`); the buyer cancels |
| *in progress* | order `open`, part `working` | as above |
| *ready* | order `open`, part `ready` | the two meet in the game; each marks the handover |
| *delivered* | order `received` **and** part `handed` (ECO-03) | nobody: it is closed |
| *cancelled* | order `cancelled`, or part `declined`, or expired (§3.4) | nobody: it is closed |

With a delivery confirmed by one side only the row stays *ready* and says who is missing: in the *Confirm delivery* or *Waiting: <name>* column, in the bar and in the tooltip "Delivered on Bob's side, waiting for you to confirm" or "Delivered on Alice's side, waiting for Bob to confirm". This is the M13.2 criterion ("both mark it delivered"). The buyer can mark `received` even from *accepted* or *in progress* (the crafter delivered without going through *ready*); the crafter can mark `handed` from the same states. The buyer can cancel as long as their record is `open`, even a *ready* order (an order that is ready and never delivered must not stay stuck); after `received` they have no more steps, and the crafter can only mark `handed`.

### 3.3 Trust rules (ORD-01…ORD-06)

- **ORD-01 Only the buyer and the crafter.** An `O:` record is accepted only if the author is the GUID in its id or a character of the same account with the mutual list (NET-10), or if an officer relays it (NET-11) with the author's content. An `A:` record is accepted only if the author is the order's `crafter` or a character of their account, with the same rules. Nobody, officers included, writes another's part (`owner`). This is the M13.2 criterion.
- **ORD-02 Shape.** Fields and limits of §3.1; `crafter` different from the buyer and from their account; `recipe` and `item` positive integers; `by` between the creation day and 60 days later; `created` not after the record's `time` and `closed` between the two; no field beyond those of §3.1. Otherwise `owner`.
- The materials column is titled *Mats from* with the values *Buyer*, *Crafter* and *Both* (the stored value stays `mixed`); the header tooltip explains it (#458).
- **ORD-03 The content does not change.** After the first write `crafter`, `recipe`, `item`, `count`, `mats`, `price` and `created` stay as they are; a revision of the order changes only `state`, `note` and `closed`. The part's `crafter` must also be the order's. Otherwise `locked`, like TRI-04.
- **ORD-04 Transitions.** The order: `open` → `received` or `cancelled`, never back. The part: `accepted` → `working` → `ready` → `handed`, with `declined` from `accepted`, `working` or `ready` (and as a first write), never from `handed`; a state can skip forward (`accepted` → `ready`), not go back. A revision that goes back is refused (`locked`); one older than the one held is discarded by the store as `older`.
- **ORD-05 The part waits for its order.** An `A:` part that arrives before its `O:` cannot be checked (the crafter is not known): it waits (reason `wait`, at most 10 minutes and 200 records: a send sends the parts before the orders, `A:` before `O:`) and is accepted when the order arrives. `wait` is counted in `/accord debug` but **not** against the sender (`quietWait`): it comes from an honest client and does not lead to quarantine (SPEC-11 §6.3).
- **ORD-06 Pace and limits.** At most `Orders.MAX_OPEN` = 10 open orders per buyer (counting their account); at most 30 revisions an hour per author are accepted by the receiver (`rate`); `Orders:Create` refuses beyond the limits (`limit`). The crafter has no limit on orders received: they decline the ones they do not want.

The refusal reason (`owner`, `locked`, `wait`, `rate`) reaches the `/accord debug` counter through `Net/Store.lua`. A `v0.12` client does not know the set and ignores it (SPEC-02 §6), without counting it as refused.

### 3.4 Duration and retention

- An order still *requested* after `Orders.REQUEST_DAYS` = 14 days, or with `by` past for 7 days without a delivery, is shown *cancelled* ("expired"): every client decides it from the date, without writing anything.
- An order **without** `by`, accepted or confirmed by one side only, with no step for `Orders.STALE_DAYS` = 60 days is shown *cancelled* ("expired"), so no order stays open forever (SPEC-10 Q50).
- A closed order (delivered, cancelled or expired) and its part are deleted **30 days** after the closing (the most recent of `closed` and `at`; for an expired one, the moment of expiry), like the closed bank requests after 60 (SPEC-02 §6). Expiry is judged on what the store holds (pruning judges all the records before removing any) or on the waiting part; an order closed by the buyer whose part is not held expires 30 days after `closed`, so a delivery already deleted does not come back as confirmed by one side only.
- A buyer or a crafter who leaves the guild: their open orders are shown *cancelled* ("left the guild") after a non-empty roster read; the records stay until expiry.

### 3.5 Birth of an order

- **From the *Request craft* button** (catalogue, "who can craft" and a member's list), with `econ` on for every crafter who is not of the player's own account, online or not: the *New order* window (`UI/Orders.lua`) shows the recipe with its icon, the crafter (chosen; a menu of the others who can craft it, online first, from `Crafters:Who`), *How many*, *Materials* (*I bring them* / *You use yours* / *Some of each*, segmented), *Price*, *Note*, *Needed by* (optional, `YYYY-MM-DD`: the `by` field) and, from M13.3–M13.4, the recipe's materials with their own *owned/needed* (§5) when known. The filled button is *Place order*. **From the member card** (#479, *Request craft* under a profession) the same window opens with that member chosen and, in place of the recipe name, a menu with a filter of the recipes known for that profession (`View:OpenFor`, list from `Recipes:Lookup`, by name); once the recipe is chosen, the crafter menu also lists the others who can craft it. Without a recipe *Place order* says to choose one; if no list is known the window does not open, the list is requested (`Recipes:Ensure`) and a line in chat says so. Below, off by default, *Also whisper <name>* opens the chat box with the M3 whisper (the addon does not send it, SPEC-06 §2.3).
- **Offline too**: an order can be made to a crafter who is not online (it arrives with the synchronisation); the window says so ("Bob is offline: he will see the order when he logs in").
- **One crafter per order** (SPEC-10 Q41): an order "to anyone who can craft it" would want a race among crafters over who takes it, that is, two writers of the same datum.
- The crafter can be changed in the window; without anyone online the whisper switch is disabled.
- `Orders:Create` still emits `CRAFT_REQUESTED(guid, recipeId)`; the M9 `craft` provider (SPEC-13 §2.3) with `econ` on no longer records new reminders: the order rows replace them.

### 3.6 The M3 reminders (the migration)

The local *Request craft* reminders (`GuildKey:Data().craftAsks`, `{ guid, recipeId, at }`, at most 20, SPEC-13 §2.3) were whispers: the crafter does not know they have them in Accord. The migration **does not publish them on its own** (SPEC-10 Q42): on the first opening of the *Orders* mode with `econ` on, every reminder still open and younger than 7 days becomes a *From your earlier requests* row with *Make it an order* (opens *New order* already filled with the recipe and the crafter, quantity 1) and *Dismiss*. An offered reminder does not come back (`econ.migrated[<guid>:<recipeId>:<at>]`); the untouched ones expire as before after 7 days. A reminder is marked offered when the player presses *Dismiss* or when the order born from it is written (closing the window leaves it), and it is also removed from `craftAsks`, hence also from the Action Center; the mode shows three at a time and says how many remain. This is the M13.2 criterion ("old M3 requests are migrated"): no earlier request is lost, none becomes public without a click.

### 3.7 Action Center and notices

- **The `orders` provider** ([SPEC-13 §2.1](SPEC-13-action-center-notices.md#21-the-provider)), registered by `Data/Orders.lua` with `feature = "econ"`: to the crafter every *requested* order ("Alice ordered 2 × Flask of the Titans", urgency 2); to the buyer every *ready* order ("Bob has your Flask of the Titans ready", urgency 2); to both a delivery confirmed only by the other ("Confirm the delivery of …", urgency 2); to the buyer a declined or expired order, once (urgency 1, goes away with *Done*, remembered in `econ.done`). Each row opens the *Orders* mode on that order.
- **The notices** of the `orders` module (level `normal`, chat and toast, type switches `notify.orders.off.<type>`): `new` (to the crafter), `state` (to the buyer, when the part changes), `delivered` (to both, at closing). Once per order and state (key `<id>:<state>` in the `Notify:Seen("orders")` ledger); the first time everything already there counts as seen, as for the bank (SPEC-08 §10).
- With `actions` off the rows are not there and the notices come out in chat like those of the bank before M9.

### 3.8 The *Orders* mode

A table with three chips at the top: *For me* (the crafter is me or one of my alts), *Mine* (the buyer is me), *Everyone* (all, SPEC-10 Q40; the view starts here). Columns: item (icon, name, `n ×`), buyer, crafter, state (with the token of §11), materials, price, age. The *Show closed ones too* chip adds the ones closed in the last 30 days; the search box filters by item and names. The steps depend on who is looking and on the state: for the crafter *Accept*, *Decline*, *Working on it*, *Ready*, *Handed over*; for the buyer *Cancel order*, *Received*. Five buttons do not fit in a row: the row has the **next step** (never *Decline* or *Cancel*), and the chosen row (one click) has under the table a **bar** with all the steps, a field for the note that goes with the step (the crafter's stays if no new one is written) and *Whisper*, which opens the chat box to the other party. Every step wants a second **Confirm** click, like the trials (SPEC-16 §4.5). The row tooltip has both parties' notes, the transitions with their times and, from M13.3–M13.4, the materials with the *owned/needed* of whoever is looking. At the top, when there are any, the M3 requests (§3.6).

### 3.9 The crafter's cooldowns (issue #522, review I-27, [ADR 0052](../adr/0052-profession-cooldowns-shared-only-when-the-crafter-chooses.md))

A recipe with a cooldown (a transmutation, Mooncloth) cannot be crafted until the cooldown ends. The buyer sees it **next to the crafter**, but only if the crafter **chose to share their cooldowns**: a switch of the Timers page of Personal, **off until chosen**, for the whole WoW account (`account.settings.shareCooldowns`; [SPEC-23 PER-01](SPEC-23-personal.md)). Nothing is written or sent while it is off.

- **The set `cdown`** (`Data/CooldownShare.lua`, number 53 of the new engine, shelf `page`, summary kind `cdown`/`cd`, switch `personal`): one record for each character of the account that is in the guild and has cooldowns. Id = the character's GUID, author = a character of the same account (NET-10), fields `c` or `del`, nothing else; at most 512 bytes (20 recipes with 20 different ends are 4 hundred and some). `c` is groups `<end>:<recipe>,<recipe>` separated by `;`: the recipes that share one end (a family of transmutations is one group), the end in server time rounded **up** to 5 minutes; a recipe whose cooldown ended is in the group `0:` (*ready*; when it ended is not said). At most 20 recipes (`Timers.COOLDOWNS_MAX`). The reader does not trust the text (`CooldownShare.Decode`: whole numbers, no empty piece, no recipe twice).
- **When it is written.** After the choice (a second), 60 seconds after a change of the cooldowns read by Timers (`CHARACTERS_CHANGED`), and 90 to 240 seconds after the first HELLO of a session; never twice in half an hour for one record, and again after 7 days if nothing changed. The record is valid 14 days from its writing (`expires`); a guildmate who left shows nothing.
- **Taking it back.** The switch turned off writes `{ del = true }` for every record of the account that is not one; nothing is written again. A withdrawal that reaches a client is shown as no cooldown. The setting is not in the exports.
- **Where it shows** (`CooldownShare.For(guid, recipe)` → *ready* or *ready in 14 h*, the time as the Timers page says it): the **New order** window (the line under the crafter, *Cooldown: ready in 14 h*, joined to *offline* when it is, and each crafter in the menu, *Bob (online) · ready in 14 h*) and the **who can craft** lists of Professions (the member's detail, *… - Cooldown: ready in 14 h*), for the recipe the cooldown belongs to. Nothing for a recipe without a cooldown, nor for a crafter who did not choose it. It changes nothing of the rules of an order: it never stops an order and nothing is decided by it.
- **What I share** has a row, *Profession cooldowns*, that says whether it is sent and for how many characters.
- **Cost.** One record of about 100 to 300 bytes for each crafter who chose it and each character with cooldowns; written at most every half hour; the `page` shelf, so a member fetches it when the Orders or Professions page opens ([SPEC-29 annex A](SPEC-29-data-sets.md)). On today's sync one summary field `cd`, **sparse** (a guild where nobody shares pays nothing in its HELLO). Counted lines of the engine: 10 (`Store.SETS` 9, `Engine/Sets.lua` 1). A client of `v0.30.0` and one of the first engine ignore the set.
- **To verify in the game** ([checklist](../checklists/issue-522-crafter-cooldowns.md)): that the recipe ids of the cooldowns read from the profession window are the ones of the orders (the same spell ids as the recipe lists); that the transmutations of one profession really share one end; the look of the line in the order window.
- **Decided by the owner (2026-12-20):** Q326, the cooldowns go as built (the other way, asking the crafter at the moment of the order, was not chosen).

## 4. Demand for materials and wish list (M13.3)

### 4.1 The demand

The **demand** is the sum, per item, of the materials the guild needs; it is **computed** on every client from the data it has and does not travel (`Demand:Compute`, recomputed 1 s after `ORDERS_CHANGED`, `GOALS_CHANGED`, `REAGENTS_CHANGED`):

- **from open orders** (*requested*, *accepted*, *in progress*): the recipe's materials (§5.2) times `count`, with the breakdown off (an order asks for that recipe, not for its intermediates);
- **from open item goals** (§7): what is missing to reach the target.

The *Demand* mode of the *Market* view shows one row per item: icon and name, how many are needed, from how many orders and goals (the tooltip lists them), how many the guild bank has according to the snapshot the player sees (SPEC-08 §6, with its age) and, if the player has any, their own (§5.4). An order whose materials the client does not yet know is counted separately ("Materials unknown for 2 orders": they are read by opening the profession, §5.2). The demand **changes when an order closes** (M13.3 criterion): it is a computation, not a state to keep in order.

A *ready* order does not enter the demand (it needs nothing more). The goals arrive with M13.9 through `Goals:Demand(t)` → `{ id, item, missing, title }`, which `Data/Demand.lua` calls if present. The column of the viewer's owned counts (*Yours*) exists from M13.4, with the inventory. `DEMAND_CHANGED` goes out 1 s after a change of orders, goals, materials, roster or bank snapshot; the view recomputes every time it is drawn.

### 4.2 The `wish` set

One record **per character** with their wishes:

| Field | Values | Notes |
|---|---|---|
| id | `W:<GUID>` | the character who wishes |
| `e` | from 0 to `Wishlist.MAX` = 30 entries `{ i = itemID, n = quantity 1–999, u = expiry day, s = "sl" if it comes from the shopping list }` | the list; empty = no wishes |
| `note` | 0–80 bytes | one line for the whole list |

`maxBytes = 2560`: the `Config.EstimateSize` estimate, which also counts the field names, for 30 entries and the note reaches about 2 400 (M13.3; on the wire the record is much smaller, §10.3). Only the character's account writes it (NET-10, or an officer relaying it; WSH-01, `owner`); an item twice, a quantity out of bounds, an expiry more than 30 days after the record's `time` or already past at write time are refused (WSH-02, `owner`); at most 20 revisions an hour per author (WSH-03, `rate`).

- **Expiry** (M13.3 criterion): each entry has its own, `Wishlist.DAYS` = 14 days by default, from 1 to 30. An expired entry **disappears by itself** on every client from the date, without writing; the author's client removes it from the record at the next write. A record without live entries expires 30 days after its `time`.
- **The shopping list entry** (M13.4, *Ask the guild*): `Wishlist:Plan(wants)` says what would be written (`entries`, `asked`, `left`) without writing, for the confirmation; `Wishlist:Ask(wants)` writes. When 30 entries are not enough, the hand-written entries stay, the old shopping-list ones give way and the most numerous missing items enter first (SPEC-10 Q51).
- **Who sees**: the whole guild (SPEC-10 Q43): whoever wishes wants the others to know.
- **The *Wishlist* mode**: at the top one's own list (adding an item from a pasted link, from the name of an item in the client's cache or from the shopping list; the quantity; the days; *Remove*); below, the guild's wishes per item, with who wishes them (online first), how many they want, the expiry, and *I have some*, which opens a pre-filled whisper ("Hi! I have Linen Cloth for your wishlist.", the addon does not send it). From M13.4 the player sees next to every item how many they have (*Yours* column, §5.4), so they know whether they can help; from the shopping list one adds with *Ask the guild* (§5.8). An item name is recognised only if the client already knows it.
- Wishing is not asking for a price: for buying and selling there is the board (§6).

## 5. The shopping list (M13.4)

The owner's decisions of 2026-11-27 ([M13.4](../roadmap/M13-economy.md#m134--shopping-list)): the player chooses recipes and quantities from the whole profession; Accord sums the materials read from the game; a switch breaks down the intermediates; each material shows *owned/needed*; the auction prices (from an external price addon in the first version; Accord's own since 2026-11-28, §5.7); *Ask the guild* and *Ask the bank*.

### 5.1 The list

- **One chooses from the catalogue** (SPEC-06 §2.4): every row of the guild catalogue has *Add to list* (M13.4; icon only since #442, the name is in the tooltip; each click adds once; the catalogue header has the *Shopping list* button) (also recipes that nobody can craft and those the player does not know: it is a list for buying, not for crafting); the *Shopping list* page has the same menu as the professions, a menu of its recipes filtered by the panel's search box (which also filters the material rows), *How many* and *Add*. A recipe already in the list raises the quantity.
- **Each entry**: the recipe, *How many* (1–999; for recipes that give more pieces at a time one chooses how many times to craft it, and the row says how many pieces come out), *Remove*. At most `Shopping.MAX_RECIPES` = 50 recipes, even from different professions; *Clear list* with confirmation.
- **One list per account** (`AzerothAccordDB.shopping`): every character of the computer sees it, because one buys with one and crafts with another.
- **Private** (ECO-05): it is not a record and does not travel, until the player presses *Ask the guild* or *Ask the bank* (§5.8), and even then only what is missing goes out.

### 5.2 The materials, from the game

A recipe's materials are read with `C_TradeSkillUI.GetRecipeSchematic(recipeSpellID, isRecraft, recipeLevel)` (in the Forever dump `1.60.1`: arguments `recipeSpellID`, `isRecraft` = `false`, `recipeLevel` optional; it returns `CraftingRecipeSchematic`, a structure **whose fields the dump does not list**, **[verify]**). The fields of the modern client are read through `Compat.TradeSkill.Schematic`, which tolerates missing names:

- `reagentSlotSchematics`: for each slot `reagents` (the alternatives, `{ itemID }`), `quantityRequired`, `reagentType` (only the **basic materials** are kept: `Enum.CraftingReagentType.Basic`, or `required` true when the type is missing; optional ones and *finishing* ones are not);
- `outputItemID` and `quantityMin` / `quantityMax`: the crafted item and how many at a time (`made` = `quantityMin`, at least 1).

A slot with several alternatives counts the **first** and shows the others in the tooltip ("or Heavy Leather"); the choice of material quality (`supportsQualities`) is not on Forever for the recipes seen (SPEC-06 §1.5) and is not handled.

- **In M13.3** (`Data/Reagents.lua`) there are the read, the cache, the queue and `item` of new orders (`outputItemID`, locked after the first write); the row of an order lists the materials in the tooltip. The breakdown (§5.3) and the *owned/needed* are M13.4's; from M13.4 the tooltip of an order's row and that of the recipe in the *New order* window say `owned/needed` for each material. Each slot is kept as `{ itemID, quantity, alternatives… }`.
- **Cache** (`AzerothAccordDB.reagents`): the answer is kept per account, with the client build (`build`); a new build makes it be re-read at the first chance. It is not personal data but neither is it a record: it **does not travel** (SPEC-10 Q45).
- **When it is read**: at the scan of one's own profession (`RecipeScan`, SPEC-06 §1.3) for that profession's recipes, at most 50 per second, each batch a job of the executor that stops between two recipes ([SPEC-28 §8](SPEC-28-sync-v2.md) SYN-53, 2026-12-13); and when a view asks for a recipe it does not have (`Reagents:Ensure(recipeID)`). If the game answers only with the profession window open (**[verify]** in M13.11), a recipe of a profession the player does not have stays "Materials unknown: open <profession> once with any character of this computer" until a character of the account opens that profession; no other fallback in M13.4.
- **Never invented**: a recipe without an answer from the game has no materials, not zero materials.

### 5.3 The intermediates

An **intermediate** is a material that a recipe of the catalogue crafts (a *Bolt of Silk Cloth* from *Silk Cloth*). The index `Reagents:MakerOf(itemID)` goes from the crafted item (`out` of the cache) to the recipe, in the same profession first, then in the others; with several recipes for the same item the one with the fewest different materials wins, then the lowest id (same index, same choice on every client).

- **The *Break down intermediate materials* switch** (`shopping.breakdown`, off by default) replaces each intermediate with the materials of its recipe, `⌈missing / made⌉` times, up to 4 levels, without loops (an item already seen in the branch stays as it is).
- **What one has first**: only the **missing** part of the intermediate is broken down (SPEC-10 Q44): with 3 *Bolt of Silk Cloth* already owned out of 5 needed, the materials of 2 are looked up. The intermediate's row stays visible, dimmed, with "3 owned, 2 broken down".
- With the switch off every intermediate is a material like the others. Changing the switch changes the totals (M13.4 criterion); it is remembered per account.
- **How it is computed** (M13.4, `Shopping:Compute`): level by level, with the materials summed per item; each item has its own reserve of owned counts, consumed by the first level that asks for it, so the same piece is not counted twice; an intermediate is broken down only if none of its recipe's materials is already on its branch (itself or an ancestor). The `Reagents:Makers()` index is built once per computation from the materials cache and the guild catalogues (for each recipe's profession); the preferred profession is that of the first recipe in the list that states it.

### 5.4 Owned: the account inventory (`Data/Inventory.lua`)

The module M17 reuses. For each character of the account on this computer it keeps the last read (`inventory[realm][GUID]`, since M19.3 in the personal file `AzerothAccordPersonalDB`, SPEC-23 §3.1), and answers `Inventory:Count(itemID, opts)` with the parts separated.

| Part | How it is read | When |
|---|---|---|
| **Bags** (`bags`) | the `Enum.BagIndex` bags from `Backpack` (0) to `Bag_4` (4) and `ReagentBag` (5) if present: `C_Container.GetContainerNumSlots`, `GetContainerItemInfo(bag, slot)` → `itemID`, `stackCount` | at login, after `BAG_UPDATE_DELAYED` (collected for 0.5 s) and at `PLAYER_LOGOUT` |
| **Bank** (`bank`) | with the bank open (`BANKFRAME_OPENED`, `PLAYERBANKSLOTS_CHANGED`, `BAG_UPDATE_DELAYED` while it is open, these two collected for 0.5 s): `Characterbanktab` (-2) and the bank bags (`CharacterBankTab_1`… or bags 6–12 of the classic client, those that `GetContainerNumSlots` says are not empty) **[verify]**; the account bank (`Accountbanktab`, -3) only if the client provides it, counted **once** for all the characters | at opening and at changes while it is open; between two visits the last read stays |
| **Mail** (`mail`) | with the mailbox open (`MAIL_SHOW`, `MAIL_INBOX_UPDATE`): for each message of `GetInboxNumItems()` the attachments of `GetInboxItem(message, attachment)` (global: name, `itemID`, icon, quantity…; **signature not in the dump**, **[verify]**), skipping cash-on-delivery messages (`GetInboxHeaderInfo`: `CODAmount` > 0) and those that expire before the next probable read | at opening of the mailbox; between two visits the last read stays, minus the messages already expired (`daysLeft`); with the attachments the message's money is also kept (#453) |
| **Alts** | the same parts of the account's **other** characters, from their last read | always, from the cache |
| **Guild bank** | **separate**, never added to the owned counts: the bank snapshot the player sees (`Req:BankItems()`, SPEC-08 §9, with its age) | always, from the bank cache |

- **Owned = bags + bank + mail of the character + bags, bank and mail of the alts that count**; the guild bank is its own column. The alts that count are those **of the same realm and the same faction** (those one can mail to); the others are seen in the tooltip but not summed (SPEC-10 Q44).
- **Each part with its age**: a material's tooltip says "Bags 12, Bank 40 (2 days ago), Mail 5 (1 h ago), Alts: Bob 20 (bank, 5 days ago)". A part never read (an alt that has never opened the bank with Accord) says "never read" and counts 0.
- **Mail only as reliable as the game**: if the game says more messages than it shows (`GetInboxNumItems` returns shown and total), the read is partial (`mailPartial`) and the part says so ("more mail than the game shows"). Items mailed to an alt are not counted until the alt opens the mailbox: the row reminds of it ("items sent by mail count when the receiver opens the mailbox"). If in M13.11 mail cannot be read reliably, the part is turned off (`Inventory.READ_MAIL = false`, a single point) and the owned counts stay bags, bank and alts.
- **Only on this computer** (ECO-05): the inventory is not a record, does not travel, does not enter the backup and is not seen in any summary; a character played from another computer counts only from the last time it logged in here.
- **Interface for M17**: `Inventory:Count(itemID, { alts = true, mail = true, guildBank = false })` → `{ owned, bags, bank, mail, account, alts = { [GUID] = n }, others = { [GUID] = n }, guildBank, guildBankAt, ages = { bags, bank, mail } }` (`account` the account bank, `others` the alts of another realm or faction: they are shown, not summed); `Inventory:CountMany(itemIDs, opts)`; `Inventory:Characters()`; the `INVENTORY_CHANGED` event. No view reads the table directly (`Inventory.Root` for the modules that walk it).
- **The bag indices** (M13.4, `Compat.Container`): bags 0–5; the bank from the tabs `CharacterBankTab_1`…`_9` (6–14) and, if none has slots, from the single container `Characterbanktab` (-2), so it is not counted twice; the account bank in the same way from `AccountBankTab_1`…`_9` (15–23) or `Accountbanktab` (-3). The bank opens with `BANKFRAME_OPENED` or with `PLAYER_INTERACTION_MANAGER_FRAME_SHOW` of type *Banker* or *AccountBanker*, the mailbox with `MAIL_SHOW` or the type *MailInfo* (**[verify]** on Forever, like the guild bank, SPEC-08). With the demo active nothing is read.

### 5.5 While playing

The list **updates while the player gathers and buys** (owner's decision): `BAG_UPDATE_DELAYED` re-reads the bags (0.5 s), `INVENTORY_CHANGED` recomputes the totals (0.2 s) and the open page redraws the rows without going back to the top. A material that has just been completed flashes once (`Motion`, off with animations off). No read during combat beyond the game's own: with `InCombatLockdown()` the re-read waits for the end.

### 5.6 The *Shopping list* page

- At the top the chosen recipes, each with quantity and *Remove*; below, the *Break down intermediate materials* switch, the *Missing only* and *Count alts* (on) and *Count mail* (on) chips.
- **One row per material**: icon and name (quality colour), an *owned/needed* **bar** (`Widgets.ThinBar`, `accent` on `surface-3`, `ok` when full), the text `12 / 40` in mono, *Missing 28* (in `err` while missing), the *Guild bank* column (`Bank 15`, dimmed with the M7.2 age) and Accord's own auction price (§5.7), dimmed when old. Order: the missing first, then by name.
- **At the bottom**: how many materials are missing, and with prices the estimated cost of the missing ones ("≈ 54g 20s at auction prices, oldest seen 3 h ago"); with no price at all a line: *Scan the auction house to see prices*.
- The buttons *Scan auction house* (tonal, active only with the auction house open, §5.7), *Ask the bank* (tonal) and *Ask the guild* (tonal); the page has no filled button (it concludes nothing, ui-style §9.6).

### 5.7 Accord's own prices

> **Note (2026-12-26, issue #880):** the *Auction house* page of Economy reads the same full scan, keeps its own data and **shares it with the guild** ([SPEC-32](SPEC-32-auction-house.md)). Nothing below changes: the prices of this section stay on this computer, `Prices.Scan` stays the only caller of `ReplicateItems`, and it gets one subscriber hook (SPEC-32 §5). **Final note (M35.9):** the page is built and its switch `auctionhouse` is off; it is turned on only with the owner's word, after the [checks in the game](../checklists/M35.md). Until then everything below is the whole truth about auction prices.

The first version (M13.4, `v0.13`) read the prices from the public API of an external price addon. On 2026-11-28 the owner decided that Accord **never goes through other addons** ([SPEC-19 COM-09](SPEC-19-community.md), [ADR 0022](../adr/0022-integrations-with-raid-and-loot-addons.md) point 4) and asked to keep the prices with a version **of Accord's own** (SPEC-10 Q76): no price addon is read or required, and Accord copies neither code nor data from any. All the calls are `C_AuctionHouse` from the Forever dump (*AuctionHouse* system), behind `Compat.AuctionHouse` in `Core/Compat.lua`.

- **The full scan**: the player presses **Scan auction house** with the auction house open, never Accord by itself (opening the auction house asks for nothing). The button is at the bottom of the *Shopping list*; on the auction house window (`AuctionHouseFrame`, **[verify]** the name on Forever) a square **side tab** with the `manage_search` icon and the tooltip does the same, **outside** the right edge, like the side tabs of the guild window (#555: the button inside the window covered Filter and Search). The tab uses the `CommunitiesFrameTabTemplate` frame; if `Blizzard_Communities` is not yet loaded, the same game graphics by path (**[verify]**). Both are off with the auction house closed, during a scan and for the 15 minutes after. Accord calls `C_AuctionHouse.ReplicateItems()`; on the `REPLICATE_ITEM_LIST_UPDATE` event it reads `GetNumReplicateItems()` rows with `GetReplicateItemInfo(i)` (index from 0: the dump types it `number`, not `luaIndex`), 500 rows per frame, and for each item keeps the **lowest buyout price per unit** (`buyoutPrice / count`; bid-only auctions, `buyoutPrice` 0, do not count). The prices are written only when the last row is read: if the auction house closes before, nothing is kept.
- **What the player sees** of a scan: a small card with the wait for the server, the rows read and the end (the prices kept, *refused*, or *closed before the end*); it is the card of [SPEC-32 §12](SPEC-32-auction-house.md), with its reading part only while the switch `auctionhouse` is off, and the status line of the *Shopping list*.
- **The limit**: the server allows **one full scan every 15 minutes for all addons together**, only with the auction house open. Accord asks for at most one every 15 minutes (`Prices.SCAN_EVERY` = 900 s, the time of the last request saved per account, even after a `/reload`); the button says how many minutes are left. Another addon may have used the scan: if the list does not arrive within `Prices.TIMEOUT` (60 s, **[verify]**: the refusal is believed to be silent) the scan is *refused* and the page says so in one line.
- **The fallback**: the results the player is already looking at. `AUCTION_HOUSE_BROWSE_RESULTS_UPDATED` → `GetBrowseResults()`, the `minPrice` of each row (per unit, **[verify]** for items that are not *commodities*); `COMMODITY_SEARCH_RESULTS_UPDATED(itemID)` → the lowest `unitPrice` of `GetCommoditySearchResultInfo`. A price seen this way replaces the older one of the same item, even after a successful scan.
- **Where they are**: `Config.db.account.prices.by["<realm>|<faction>"] = { p = { [item] = copper per unit }, t = { [item] = server time at which it was seen }, scan, rows }`, **only on this computer**, per realm and faction (each has its own auction house); prices older than 30 days are removed at login. They enter no record, no wish list, no board ad (where the price is the player's text, ECO-04), no backup and no summary: **no traffic**. *What I share* has the row *Auction prices* / *Prezzi d'asta*: *only on this computer*. *Delete guild data* does not touch them (they are not a guild's).
- **No move** (ECO-01): Accord does not buy, bid, post or cancel; the functions that do so (`PlaceBid`, `PostItem`, `PostCommodity`, `StartCommoditiesPurchase`, `CancelAuction`…) are never named in the code.
- **The age**: each price has the time at which it was seen. The column dims it after 7 days (`Prices.STALE`); the material's hint says *Auction price: 1s 50c each (seen 3 h ago)*, the cost at the bottom the age of the oldest price used. The public interface of `Data/Prices.lua` stays that of M13.4 (`Level`, `Available`, `Get(item)` → copper, days, plus the seen time as a third value), so the shopping list and M17 do not change.
- **Without prices**: the column is empty and the bottom says *Scan the auction house to see prices*; the rest of the page works the same.

### 5.8 *Ask the guild* and *Ask the bank*

- **Ask the guild**: writes the **missing** items into one's own wish list (§4.2), with `s = "sl"`, the default expiry and the missing quantities; an entry already in the list for the same item takes the larger quantity. Beyond 30 entries: the 30 most numerous missing ones are kept and the confirmation window says how many are left out. Before writing, a confirmation lists what becomes visible to the guild ("The guild will see: Linen Cloth × 28, Coarse Thread × 6"). With the breakdown on, the basic materials are asked for, otherwise the intermediates. When a material is no longer missing its entry stays until it expires or the player removes it (SPEC-10 Q52).
- **Ask the bank**: a list of the missing items **that the guild bank shows** (snapshots visible at the rank, `Req:BankItems()`), each with *Request*, which opens the bank requests panel (SPEC-08 §9, *Withdraw*) **already filled in**: the item, the quantity = the minimum of the missing and the available, the reason `Shopping list: <first recipes>` (at most 120 bytes). The player sends one request at a time (SPEC-10 Q46): the limits of BANK-20 (5 open per character) and BANK-25 (not beyond what is available) stay. A material the bank does not show does not appear; a missing one already requested with an open request says "Already requested". This is the M13.4 criterion: the request holds only what is missing.

## 6. The buy/sell board (M13.5)

### 6.1 The `board` set

| Record | Id | Fields | Who writes | `maxBytes` |
|---|---|---|---|---|
| Ad | `P:<GUID>:<n>` | `kind` = `wts` \| `wtb`, `item` (itemID), `count` (1–9999), `price` (0–24 bytes, text, ECO-04), `note` (0–80 bytes), `until` (expiry time), `state` = `open` \| `withdrawn` \| `done`, `with` (GUID of the other party, with `done`) | the author's account | 448 |
| Reply | `D:<ad author GUID>:<n>:<GUID>` | `state` = `want` \| `withdrawn` \| `done`, `note` (0–80 bytes) | the account of the character in the id | 320 |

- **Duration** (SPEC-10 Q47): `Board.DAYS` = 3 days by default, from 1 to 7 (`until` no more than 7 days after the `time` of the first write); at most `Board.MAX_OPEN` = 10 open ads per account and 20 revisions an hour per author (`rate`). An expired ad **disappears by itself** on every client from the date (M13.5 criterion); the records are deleted 7 days after `until` (or after the deal closes), the replies with their ad; a `done` ad whose reply is not known is deleted 7 days after that confirmation, so a deal already deleted does not come back as confirmed by one side only.
- **Trust** (BRD-01…BRD-03): everyone writes only their own records (NET-10, NET-11 for relaying; `owner`); the content of an ad (`kind`, `item`, `count`, `price`, `until`) does not change after the first write and a withdrawn ad stays withdrawn (BRD-02, `locked`): for another price or another duration one withdraws and writes a new one; a reply that arrives before its ad waits (BRD-03, `wait`, like ORD-05, not counted against the sender; at most 10 minutes and 200 records). One does not reply to oneself or from an alt. The sizes (448 and 320 bytes, the `Config.EstimateSize` estimate, which also counts the field names) are those of a record with GUID, price and note at the maximum (M13.5; the 320 and 192 bytes written before were not enough).
- **A record that confirms after expiry does not count**: the confirmation is valid if the record's `time` is not after `until`.

### 6.2 The deal with the double confirmation

1. **Interest**: whoever sees an ad presses *Deal* and writes their `want` reply (and, if they wish, *Whisper*). The author sees "Carol wants this" in the row.
2. **The exchange is in the game**: the two meet and exchange (trade, mail, auction): the addon does nothing (ECO-01).
3. **Two confirmations**: the author presses *Deal done with Carol* (the ad goes to `done` with `with` = Carol); Carol presses *Deal done* (her reply goes to `done`). The deal is **concluded** only with **both** (ECO-03); with only one the row says "Confirmed by Alice, waiting for Carol" and the ad **stays open** for everyone else (M13.5 criterion). Every confirmation is a second **Confirm** click.
4. **Second thoughts**: until the other party has confirmed, each can withdraw their own confirmation or their own interest (`withdrawn`); after the two confirmations the deal is closed and nobody reopens it: the client no longer offers steps, and whoever receives and has both confirmations refuses (`locked`) a revision that removes one written more than `Board.LOCK_GRACE` = 10 minutes after the closing. Within those 10 minutes the two writes crossed (the withdrawal left before the other's confirmation arrived) and the withdrawal holds on every client (SPEC-10 Q53). An ad with an author's confirmation toward a person who does not confirm by the expiry expires like the others.

A concluded ad shows "Deal closed between Alice and Carol" for 7 days. No player ratings, no history of deals beyond these 7 days (SPEC-10 Q47).

### 6.3 The *Board* mode

Two columns of chips, *Selling* and *Buying* (or *All*), the search by item name, the *Only what I can help with* chip (the WTB ads for items the player owns, §5.4, and the WTS ones for items in their shopping list or among their wishes). Row: type (label), item, quantity, price (the author's text, in mono), author (online first), expiry, replies. *New post* (tonal) opens the window; the filled button is *Post* inside it. A click on a row chooses it: the bar under the table has the steps of whoever is looking (*Deal*, *Deal done*, *Take back*, *Not interested*; for the author the choice of **with whom**, *Deal done with <name>*, *Take back*, *Withdraw post*), the note, *Whisper* and *Hide posts*; every step asks for a second click. **No officer moderation** (like groups and gatherings, SPEC-10 Q18 and Q24): the author withdraws their ad; everyone can **hide** the ads of an author on their own computer (*Hide posts from <name>*, `econ.hidden`, undone from *Settings*, data card: *Show hidden board authors again*). A row warns once: "Accord does not trade. Prices are what the author wrote; check the trade window." (it stays until the player presses *Got it*, `econ.boardWarned`).

### 6.4 The board notices

`board` module (level `normal`, chat and toast, switches `notify.board.off.<type>`; only with the Action Center on):

| Type | To whom | When | Key |
|---|---|---|---|
| `want` | the author (the account) | someone replies *Deal* to one of their open ads | `<ad id>:want:<GUID>` |
| `confirm` | the other party | the other confirms the exchange: to the author the confirmation of whoever replied, to whoever replied the author's confirmation toward them | `<ad id>:confirm:<GUID of the confirmer>` |
| `expired` | the author | the ad reaches its expiry without closing or being withdrawn | `<ad id>:expired` |

Once only for each (ledger `Notify:Seen("board")`, even after a `/reload`); the first time everything already there counts as seen (NTF-04). If the confirmation arrives before the interest, only the confirmation comes out. Nothing for one's own actions or for authors hidden on this computer. Without the roster read, the next check is awaited (the names). The expiry is caught by the check that runs every minute. The click opens the ad in the board.

## 7. Guild goals (M13.9)

### 7.1 The `goals` set

One record per goal, written by the **officers and the Guild Master** (`Goals.WRITERS = "officers"`, a single point, SPEC-10 Q48), like the seasons (NET-12 with `authorAny`: it stays valid if the author loses their rank):

| Field | Values | Notes |
|---|---|---|
| id | `G:<n>` | `n` is the creation time in seconds, chosen by whoever creates (two officers do not create the same id in the same second; if it happens the most recent wins, `Store.Compare`) |
| `kind` | `items` \| `gold` | |
| `item` | itemID | only with `items` |
| `target` | 1–100 000 pieces, or gold in copper (from 1 to 1 000 000 gold, whole coins) | the target |
| `start`, `ends` | days | `ends` from `start` + 1 to `start` + 180 |
| `title` | 1–40 bytes | "Flasks for Naxxramas" |
| `note` | 0–120 bytes | |
| `state` | `open` \| `cancelled` | an officer cancels; *reached* and *ended* are not written (§7.2) |

`maxBytes = 448` (the `Config.EstimateSize` estimates also count the field names: a record with title and note at the maximum reaches about 400; M13.9, originally 384); at most `Goals.MAX_OPEN` = 5 open goals per guild (`Goals:Create` refuses beyond, `limit`). `start` is the creation day. Wrong shape: `owner`; a sender who is not an officer: `authority`. After creation only `title`, `note`, `ends` (only later) and `state` change (`locked` for the rest); a cancelled goal stays cancelled. Two writes with the same `rev` follow `Store.Compare`, so all clients keep the same one (even two goals created in the same second). Only open goals are edited and cancelled.

**Retention**: a record is deleted 90 days after the end of the `ends` day, or 90 days after cancellation. Only the record counts, never the moment a client saw it reached: so everyone deletes it together and nobody sends it back to whoever removed it. The page shows among the closed ones those closed no more than 90 days ago.

### 7.2 The progress, from the bank logs

The progress is **not written**: every client computes it from the bank logs it has (SPEC-08 §8, `BankLog`, the deterministic union of the records of all authors), in the rows of `Goals:List` and `Goals:Get`:

- **items**: the sum of the `deposit` entries of that item, over all the tabs, with the entry time on the `start` day or after and no later than the end of the `ends` day;
- **gold**: the sum of the money deposits (money log, tab 0) in the same interval; withdrawals and repairs are **not** subtracted (SPEC-10 Q48): a goal counts how much the guild gave, not the balance.
- **Only the deposits that count** (M37.3, [SPEC-33 §6](SPEC-33-minutes-that-count.md#6-deposits-in-the-guild-bank)): those in the logs of two players, or of an officer (older ones as before). What waits is not in the progress: the row gives it apart (`waiting`, `waitingBy`), and the demand asks for what is still missing without it. The goal's tooltip and the bar under the table say how much waits, when something does ([SPEC-33 §7](SPEC-33-minutes-that-count.md#7-what-the-pages-say)).
- **Closed** when the progress reaches `target` (*reached*, with the day of the entry that reached it) or after the `ends` day (*ended*): every client decides it from the same data, without writing anything in the set (M13.9 criterion). A log read later can still change an *ended* goal into *reached* if the entry falls within the interval.
- **Local memory** (SPEC-10 Q56): the logs are short (`BankLog` keeps the 150 most recent entries per record), so the entries that reached a goal may drop out of them. A client remembers in `GuildKey:Data().econ.reached` (never sent) that it saw it reached: it stays *reached*, with the earliest day it saw, and shows at least the target. A client that never saw it reached may show less.
- **Who contributed**: per account and only what counts, like donations (BANK-11), visible like their ranking (`BankLog.DONATIONS_VISIBLE_TO`, SPEC-10 Q5).
- **Same data, same number**: two clients with the same logs give the same progress (the criterion "progress matches the logs"). A member who does not see a tab does not see its log (SPEC-08 §8): their progress may be **lower** than an officer's, and the row says so ("Counted from the logs you can see: 3 of 5 tabs"; the bank tabs are those the game declares or the highest one the client has a record of). The log times are rounded (BANK-10): an entry near `start` or `ends` may fall on the wrong side of a block; the tooltip says "about".
- **Stale log**: capture happens only when a member with Accord opens the bank, and an unchanged log is not republished. A row says the age of the most recent log that counts for the goal ("Newest bank log: 3 d ago"); with more than 7 days, or without logs, the bar is dimmed.

### 7.3 The *Goals* page

A **page of the Economy destination** ([ui-style §9.11](ui-style.md#911-navigation-two-levels-owner-2026-11-27)), not a mode of *Market*. The *Open* and *Closed* chips (the ones closed in the last 90 days); a sortable `Widgets.DataTable` (§9.9; in place of the cards, M13.9) with title, item or gold, `340 / 500` with the percentage and its `Widgets.ThinBar`, and the days left or how it closed. The chosen row opens below the top three contributors, the age of the log, the tabs counted and the note. For officers *New goal* (the filled button), *Edit* and *Cancel goal* with **Confirm**. The search filters title and item. An item goal enters the demand (§4.1) for what is missing. A `goals.reached` **notice** (level `normal`, once per goal, key `<id>`, only if reached in the last 7 days) to everyone when a goal is reached; without the Action Center, a line in chat. The `goals` Action Center provider does not exist (a goal does not ask the individual for an action).

## 8. Demand, wishes and board: what is seen alongside

- The **member card** (SPEC-05) adds, with `econ` on, a *Market* section: their open orders as buyer and as crafter (M13.2; a click opens the order), their wishes (M13.3), their open ads (M13.5).
- The **recipe catalogue** (SPEC-06 §2.4) says for each recipe how many open orders it has ("2 open orders", M13.2) and offers *Add to shopping list* (M13.4).
- The *Bank* view does not change: the goals are on the *Goals* page of Economy and read its logs.
- **The auction price on the Market lists** (issue #844, SPEC-10 Q446–Q448): every list whose row is one item shows the price per unit of §5.7, this player's own, **never** the scans the guild shares on the *Auction house* page ([SPEC-32](SPEC-32-auction-house.md)). It is read and formatted as on the shopping list, dimmed after `Prices.STALE` = 7 days, with the age in the tooltip; an item without a price shows nothing, not a zero.

  | List | Where | Why |
  |---|---|---|
  | own wishlist (§4.2) | *Price* column, and the row's tooltip | the name still has room at the least window width |
  | *Demand* (§4.1) | *Price* column; the tooltip adds what all the needed pieces would cost | the same |
  | the guild's wishes (§4.2) | the row's tooltip | the column of who wishes keeps the width of a name, and the item's name has the least width left |
  | board (§6.3) | the row's tooltip, under the author's own price | six columns and a button: no room |
  | auctions between members (§9.5) | the row's tooltip | item, best bid and seller have no room to give |

  The widths were reckoned for the least window width, 720, with the rail as icons. *Settings → Appearance → Interface size* draws the whole window larger or smaller, so it changes none of this. With the names beside the rail's icons at that least width, the names in the two tables with the column are cut with dots. It is **only a hint** (Q447): no judgement, no record, no message, and the price of an ad stays the poster's text (ECO-04). Ads come from guildmates, so from the player's own faction; the price is always that of the player's own realm and faction. Without any price, one line says *Scan the auction house to see prices* (Q448), beside the empty states, never instead of them. An open list with the column is drawn again after `PRICES_CHANGED`, once per burst.

## 9. Guild auctions, peer to peer (M13.10, after M14)

**Owner's answer (2026-11-28, SPEC-10 Q49):** the auctions are done, **without a host**: every client computes the same winner from the same bids. The step in the code comes **after M14** (after `v0.14.0`, before M15). The earlier design, with an officer as host, is not done.

**Done in M13.10** (`Data/Auction.lua`, `UI/Auctions.lua`, `Tests/test_auctions.lua`), with the numbers of SPEC-10 Q64 and the delay rule of Q78; it enters `v0.15.0`.

### 9.1 What

- An **auction** is a board ad (§6) with a starting price, a minimum raise and an end time. It is posted by **whoever owns the item** (a member, or an officer for an item they took from the bank).
- The **bids** are records synchronised like the other guild data, each with the **server time** (`GetServerTime`, the same for all clients).
- Payment and handover stay **by hand** (ECO-01): the auction says who won and at what price, and the seller confirms the exchange like a board deal (§6.2). The addon never moves gold or items.
- No host: the seller **does not have to be online** during the auction, and no officer has the last word.
- **No GDKP** (SPEC-10 Q30): only items of the seller, never raid loot sold for gold. The module takes the item from the seller's bags (the inventory of §5.4) and remembers it in a row; a bound item cannot be posted.

### 9.2 The `auction` set

| Record | Id | Fields | Who writes | `maxBytes` |
|---|---|---|---|---|
| Auction | `A:<GUID>:<n>` | `item` (itemID), `count` (1–200), `start` (whole gold, 1–999999), `step` (minimum raise in gold, 1–99999), `ends` (server time), `note` (0–80 bytes), `state` = `open` \| `withdrawn` \| `sold` \| `unsold`, `with` (GUID of the winner, with `sold`), `price` (gold, with `sold`) | the seller's account | 416 |
| Bid | `B:<seller GUID>:<n>:<GUID>` | `amount` (whole gold), `at` (server time at the click), `state` = `bid` \| `done` | the account of the character in the id | 224 |

- **One bid per bidder** and per auction: raising is a revision of the same record, with a higher `amount` and a new `at`; a bid is neither lowered nor withdrawn (AUC-03).
- **Duration** from 1 hour to 3 days, **24 hours** by default (`Auction.HOURS`); at most **3 open auctions** per account and 20 revisions an hour per author (`rate`). The records are deleted 7 days after `ends` (or after closing), the bids with their auction.
- The content of an auction (`item`, `count`, `start`, `step`, `ends`) does not change after the first write (`locked`). The seller **withdraws** it only as long as their client has not seen bids.
- **Shape** (M13.10): `ends` no more than 72 hours (plus `Auction.SKEW`) from the record's `time`; `withdrawn` only with a `time` before `ends`, `sold` and `unsold` only after; `with` and `price` only with `sold`. A bid has `at` no more than `time` + 30 s. The sizes (416 and 224 bytes) are those of a record with long GUIDs and all fields at the maximum: the `Config.EstimateSize` estimate gives 389 bytes for such an auction, beyond the 384 written before (M13.10).
- **Seller's second thoughts**: until the deal is concluded it moves from *Sold to* to *Not sold* and back, also to the next bidder (§9.3 point 7); a sold or unsold auction does not go back to open or withdrawn (`locked`).
- **Local data** (`GuildKey:Data().econ.auc`, never sent): the bidder this seller last sold to (`tried`, §9.3 point 7), the arrival time of the bids heard first-hand (`arrived`; a revision with the same `at` and the same amount, that is, the winner's *Deal done* or *Take back*, keeps the earlier arrival: review ECO-02), the frozen winner (`frozen`), the notices given without the Action Center (`told`).

### 9.3 The rule, the same on every client

1. **Valid bids**: `amount` at least `start`; `at` not after `ends`; not the seller's or one of their alts'.
2. **Winner**: the valid bid with the highest `amount`; at equal amount the **oldest** (lower `at`); at equal time the lower **GUID**. No case stays open.
3. **Minimum raise**: the bidder's client does not send a bid below the best one it sees plus `step`. Receivers do **not** discard it for the raise: the rule of point 2 is enough to give everyone the same winner, even when two bids cross.
4. **Anti-backdating**: a bid that arrives with `at` more than **30 s** in the past relative to the receiver's server time counts with the **arrival** time (`Auction.SKEW`); one with `at` more than 30 s in the future is refused (`future`); one that arrives after `ends` with an arrival time after `ends` does not count. So one does not win by giving a fake time. The rule applies to bids heard **first-hand on `GUILD`** (the live broadcast of the bidder's account); one that arrives by whisper (the synchronisation after a login) or from an officer keeps its `at`: a client that was away cannot tell a late copy from a late bid (SPEC-10 Q78).
5. **Settling**: for **5 minutes** after `ends` the auction is *closing* (`Auction.SETTLE`) and accepts the valid bids still in transit. After that, every client that **in this session** had the auction still open (an in-memory mark, reset at every login and `/reload`: it heard the whole settling, the login catch-up included) **freezes** the winner it computed and no longer changes it (`econ.auc.frozen`); a client that was out at the end (usually the seller, who does not have to be online) or that receives it afterwards computes from the bids it has after the catch-up, never from those it had at logout (review ECO-01), until the seller's record aligns it.
6. **The seller's word**: the seller, when they open the closed auction, sees the winner and presses *Sold to <name>* (`sold`, `with`, `price`) or *Not sold* (`unsold`). From that record on every client shows the **seller's** winner: if a client, because of a lost message, had computed something else, it aligns. The winner confirms with *Deal done* (their bid goes to `done`). The deal is **concluded** only with the two confirmations, as in §6.2 (second thoughts within `Board.LOCK_GRACE`, SPEC-10 Q53).
7. **The next bidder** (issue #469, review M-09, SPEC-10 Q268): after *Not sold* the seller has, besides *Sold to <winner>*, a second *Sold to <name>* for the **next** one: the first valid bid, in the order of point 2, **below** the winner's, or below the one they last sold to if that is lower (`econ.auc.tried`, only on the seller's computer), never of a character of the same account as the winner or as that one. The price is that member's bid. So after another *Not sold* one goes on to the one after; selling to the winner again restarts the order. A bid is not withdrawn (AUC-03): *Take back* removes only the confirmation. The record is a **normal** `sold` with `with` and `price`: no new state or field, so an older client shows it as any sale and the next bidder receives *You won* there and can press *Deal done*. A seller on another computer has no `tried` and restarts from below the winner.

No flash auctions: no extension in the last minutes, no automatic bids, no deposits, no penalties.

### 9.4 Trust rules (AUC-01…AUC-05)

- **AUC-01**: everyone writes only their own records (NET-10, NET-11 for relaying; `owner`).
- **AUC-02**: the content of an auction is locked; a withdrawn or closed auction does not reopen (`locked`).
- **AUC-03**: a bid only goes up; a revision with a lower `amount` or an older `at` is refused (`locked`).
- **AUC-04**: a bid that arrives before its auction waits (`wait`, like BRD-03: at most 10 minutes and 200 records, not counted against the sender).
- **AUC-05**: the times (`at`, `ends`) are checked with the receiver's server time (§9.3 point 4), never with the computer's time.
- **AUC-06** (#469): a `sold` record is accepted only if the receiver has the bid of `with` for that auction, with `amount` at least `price` (a raise the seller did not see only makes it higher) and `at` not after `ends`; `price` is not below `start` (`owner`). Until the bid is there the record **waits** (`wait`, like AUC-04, not counted against the sender) and is retried when it arrives. A client that does not yet have the auction takes the waiting bid and the record together. Clients released earlier do not make this check.

### 9.5 The page and the notices

- The auctions are an *Auctions* chip of the board (§6.3): row with item, quantity, best bid and bidder, bids, time left (*closing* in the 5 minutes), seller. *New auction* opens the form; *Bid* asks for the amount (pre-filled with the best plus `step`) and a second **Confirm** click. Under the confirmation question a line says how much the character has ("You have 12g 50s on this character", `GetMoney`), in the warning colour if the bid is higher: it **does not block** (a bid is a promise), it is not sent, and it is missing if the client does not report the gold (issue #468).
- **The form** (M13.10): the item is chosen from a list of the **unbound** items in bags 0–5 (`ContainerItemInfo.isBound` from the dump; a client that does not report it counts the slot as free [verify]); quantity up to that in the bags, hours (1–72, 24), start and minimum raise in whole gold, note. *Start auction* is the filled button. Errors: `bound`, `bags`, `start`, `step`, `hours`, `limit` (3 in progress).
- **The bar** of the chosen auction: the amount and *Bid* for the bidder; *Withdraw auction* (only without bids), *Sold to <name>* and *Not sold* for the seller (after *Not sold* also *Sold to <next>*, with name and price in the confirmation question); *Deal done* and *Take back* for the winner; *Whisper*. Every step asks for **Confirm**. The member card shows their auctions in progress in the *Market* section.
- Notices (SPEC-13), once each: to the **seller** for a **new bid** on their auction, to whoever has been **outbid**, to the **winner** at the end of the settling, to the **seller** when the auction is closed and awaits *Sold*. A row in the Action Center for the seller and the winner until the deal is concluded.
- The notices belong to the `auctions` module (chat and toast; types `bid`, `outbid` once per revision of one's own bid, `won`, `ended`), which *Settings* turns off one by one; without the Action Center they are lines in chat. `bid` has **one entry per auction until it is read** (key `<id>:bid`, NTF-07): later bids update the entry with the best one, without coming out again; after reading, a new better bid opens another. The Action Center has the `auctions` provider (`sell:` and `wait:` for the seller, `won:` for the winner). Every 60 s a time check (`Auction.TICK`) triggers the end and the settling even without new messages.
- A row warns once: "Accord does not trade. Bids are promises; pay and hand over in the game."

### 9.6 Switch, summary, traffic

- A switch of its own, `auctions`, off until the step is finished and its tests pass; turned on at the end of M13.10, it enters `v0.15.0`. It applies only with `econ` on (`Features.REQUIRES`): the auctions are part of the board.
- The `auction` set does not exist for any client already released: by SPEC-02 §4 it has a **summary type of its own** (`au` in `HELLO` and `DIGEST`, `aub` in `BHELLO`), never `ec` nor `"extra"`. It is sent only with `auctions` on. An older client receives, asks and refuses nothing (test with a `v0.14` client). In the summary an author's key is `"^" .. GUID`; the `BHELLO` has 1 block (`Sync.AU_BLOCKS`).
- **Traffic**: an auction about 220 B on the wire, a bid about 130 B. A lively auction of 20 bids in a day is under 3 KB for the guild; a few auctions a week: under **1 B/min** per client. The simulator measures an auction with 30 bidders in the last 5 minutes against the SPEC-09 §7 budget.

### 9.7 Tests (M13.10)

`Tests/test_auctions.lua`: the same winner on three clients that receive the bids in different orders (criterion); equal amount and equal time; a backdated bid counts with the arrival time; a future one is refused; one after the end discarded, one in transit during the settling accepted; the seller's *Sold* record aligns a client that missed a bid; the two confirmations; a bid only goes up; the seller and their alts do not bid; withdrawal only without bids; owner, shape, pace, bid before the auction; a `v0.14` client without the set; switch off; traffic.

For the next bidder (#469): the order, at equal amount and time, the winner's alts, a *Take back*; only the seller; false or bid-less sales refused; the record before its bid, also on a new client; a record with only the earlier fields; the notices and *Deal done*; between clients, including one that was away.

## 10. Traffic

### 10.1 Estimate

For the guild of 50 clients of [SPEC-02 §4](SPEC-02-network-protocol.md#4-synchronisation):

| Part | Where it travels | Estimate |
|---|---|---|
| Shopping list, inventory, materials, prices, demand, goal progress | nowhere | 0 |
| `orders` | `GUILD`, `ec` summary | an order about 200 B on the wire, the part about 120 B; each order 3–5 revisions in all; a few orders a day per guild: under **2 B/min** per client |
| `wish` | `GUILD`, `ec` summary | a record from 100 to 900 B; written by a click (or by *Ask the guild*): under **1 B/min** |
| `board` | `GUILD`, `ec` summary | an ad about 180 B, a reply about 100 B; a few ads a day: under **2 B/min** |
| `goals` | `GUILD`, `ec` summary | a few records a month: negligible |
| `ec` summary | `HELLO`, `BHELLO`, `DIGEST` | 11 bytes per author who has M13 records, only from whoever has `econ` on |

**The first exchange.** On the day `econ` is turned on no M13 record exists: they are born from clicks, spread over the following days. M13 **does not add up** with the first exchanges of M10–M12 and the limit **does not rise** (ECO-07): with the guild aligned the average is at most **450 B/min** and the busiest client **2 KB/min**; for the first exchange the ceilings accepted with SPEC-10 Q26 and Q39 stay ([SPEC-09 §7](SPEC-09-quality-release.md#7-shared-traffic-budget-m10)).

### 10.2 The `ec` summary

The `orders`, `wish`, `board` and `goals` sets do not exist for any client already released (up to `v0.12.0`): by the rule of SPEC-02 §4 ("a set that an already released client does not know never enters an existing summary type") they have a **summary type of their own**, a single one for the four (key of `"$" .. GUID`), in `ec` of `HELLO` and `DIGEST` and in `ecb` of `BHELLO` (1 block), like the recipe catalogue (`rc`). It is sent only with `econ` on (even empty, so whoever knows the sets is distinguished from whoever does not); sending, requesting and relaying are those of §4.2 and §4.3. The four sets are born together in `v0.13.0` and turned on together: a set that arrives later (the M13.10 auctions) has a summary of its own (`au`, §9.6).

### 10.3 Measurements

Every step that writes a set measures it in the simulator (`Tests/test_sync_sim.lua`, the M10.8 scenario: 50 clients, 45 minutes, logins and logouts), with a load higher than the real one: M13.2 a new order every 5 minutes for the whole guild with all the transitions; M13.3 a wish changed every 3 minutes; M13.5 an ad every 3 minutes and a reply every 5. The test enforces the limits above and checks that a client without `econ` neither receives nor sends anything of M13 beyond the `REC`s on `GUILD`, which it ignores.

**M13.2, measured** (`Tests/test_orders.lua`, 9 orders with all 45 transitions, note and price at the maximum): on average **328 B/min** per client (283 without orders), the busiest client **1573 B/min** (859): within the limits. A `BHELLO` with all the summaries, for 1000 authors, is **509 B** out of 512: one more summary (the M13.10 auctions) would need room first.

**M13.3, measured** (`Tests/test_wishlist.lua`, 15 lists of 30 entries with quantities at the maximum written during the scenario): on average **267 B/min** per client (253 without wishes), the busiest client **1197 B/min** (868): within the limits.

**M13.10, measured** (`Tests/test_auctions.lua`, one auction with 30 bids in its last 5 minutes and a new auction every 6 minutes, one client in ten with `auctions` off): on average **334 B/min** per client (310 without the auctions), the busiest client **1658 B/min** (851): within the limits. A `BHELLO` of 1000 authors with all the summaries, `aub` included, is **545 B** out of 640.

**M13.5, measured** (`Tests/test_board.lua`, 15 ads with price and note at the maximum and 6 replies during the scenario): on average **304 B/min** per client (248 without the board), the busiest client **1122 B/min** (726): within the limits.

## 11. *What I share*, appearance, diagnostics, demo

- **What I share** ([SPEC-11 §5](SPEC-11-data-trust.md#5-what-i-share-panel-m76)), with `ShareModel.Add` and `def.feature = "econ"`:
  - **Craft orders** / *Ordini di crafting* (`orders`): to whom *the whole guild*; the content: one's own orders and one's own crafter parts, with state, price and note; no switch (orders are made with a click);
  - **Wishlist** / *Lista dei desideri* (`wish`): *the whole guild*; the entries with quantity and expiry;
  - **Buy and sell posts** / *Annunci compro/vendo* (`board`): *the whole guild*; the ads and the replies;
  - **Bags, bank and mail counts** / *Conteggi di borse, banca e posta*: *only on this computer*; the note says: "Your alts' counts stay on this computer. Ask the guild and Ask the bank send only the missing materials.";
  - **Shopping list** / *Lista della spesa*: *only on this computer*;
  - **Auction prices** / *Prezzi d'asta* (`prices`): *only on this computer*; the note says: "The prices Accord reads at the auction house (your scan, what you browse) stay on this computer, per realm and faction." (§5.7);
  - **Auction house scans** (`ahscan`, M35.9, with the `auctionhouse` switch, [SPEC-32 §13](SPEC-32-auction-house.md#13-privacy-and-what-i-share-ah-03-ah-08)): *the whole guild*, when a scan button is pressed: the list of the house (item, lowest price, how many, level), the name and the time; no seller names, no bids. While that switch is on, the note of *Auction prices* speaks of the shopping list's prices only;
  - **Auctions and bids** / *Aste e offerte* (`auction`, M13.10, with the `auctions` switch): *the whole guild*; the auctions and the bids;
  - for officers, **Guild goals** / *Obiettivi di gilda* (`goals`): *the whole guild*.
- **Appearance**: everything according to [ui-style §9](ui-style.md#9-the-material-3-rules-adr-0027) (Material 3, [ADR 0027](../adr/0027-material-3-rules-adapted-to-accord.md)). The modes of the *Market* view are a row of chips; the filters are chips; every table is a `Widgets.DataTable` with the chosen row in `secondary-container`; at most **one filled button** per view or dialog (*Place order*, *Post*, *New goal*); the buttons repeated on rows are tonal (32 points); the *owned/needed* and goal bars are `Widgets.ThinBar`; an order's state has its token (`accent-text` *requested*, `text-2` *accepted* and *in progress*, `ok` *ready* and *delivered*, `text-3` *cancelled*), so does an ad's (`accent-text` open, `ok` concluded, `text-3` withdrawn or expired); the *WTS* and *WTB* labels are informational badges (16 % of the tint, not `err`); the confirmations (*Confirm*, *Ask the guild*) are dialogs. `Tests/test_ui_m3.lua` opens the new pages.
- **`/accord debug`**: for `orders`, `wish`, `board` and `goals` the number of records and the refusals by reason; for the inventory how many parts and characters are read, whether mail is partial; for the materials how many recipes are in the cache and how many the game did not give, and the names of the schema fields seen (like the fields of `GetRecipeInfo`, SPEC-06 §1.5); for the prices how many there are for this realm and faction, how many sets, the age of the last scan, the scans requested and refused and the prices seen while browsing. Never names, GUIDs, items or texts (SPEC-09 §6).
- **Demo** (M7.4, `Data/Demo.lua`, only with `econ` on): M13.2 five orders in different states (one with the delivery confirmed by one side only); M13.3 three wish lists; M13.4 a shopping list of three recipes with an intermediate, an invented inventory of two characters and a guild bank, without prices (in the demo no real price is read or written); M13.5 six ads and a half-done deal; M13.9 two goals, one reached. In the demo nothing is sent and the real inventory is not touched.
- **Backup** (M7.5): no part of M13; orders, wishes, ads and goals come back from the synchronisation (the other clients hold them).

## 12. Tests per step

| Step | File | Cases |
|---|---|---|
| M13.2 | `Tests/test_orders.lua` | only the buyer writes the order and only the crafter their part, even against a forged client and an officer (ORD-01); content locked and transitions only forward (`locked`); the part that arrives before the order waits (`wait`); the derived states, the same on every client; *delivered* only with the two confirmations, one alone stays *ready* (criterion); expiry of a *requested* order and of one with `by`; whoever leaves the guild; the M3 reminders offered as orders, never published by themselves, once (criterion); limits and pace; Action Center rows and notices once; no function that moves items or gold called (ECO-01); traffic (§10.3); switch off |
| M13.3 | `Tests/test_demand.lua`, `Tests/test_wishlist.lua` | the materials from the mock game (missing fields, cache, new build, read at scan); the demand sums open orders and goals and changes when an order closes (criterion); unknown materials counted separately; a wish entry expires by itself (criterion); shape, owner, pace; *I have some* sends nothing; traffic; switch off |
| M13.4 | `Tests/test_inventory.lua`, `Tests/test_shopping.lua` (with the cases of the materials and of `MakerOf`; the mock-game read with missing fields, the cache and the new build stay in the M13.3 `Tests/test_demand.lua`), the mock client `Tests/mock/82_containers.lua` | correct owned counts for the bags, the bank and an alt (criterion), with mail and without, with an alt of another realm that does not count; guild bank only in its column; partial and cash-on-delivery mail; read after `BAG_UPDATE_DELAYED`; materials from the mock game with the fields of the modern client and with missing fields; cache and new build; the breakdown changes the totals (criterion), only the missing part, 4 levels, no loops; *Ask the guild* writes only the missing ones; *Ask the bank* fills in only what is missing and the bank shows (criterion); own prices with a mock auction house (`Tests/mock/83_auctionhouse.lua`): the scan started by the player and never by itself, the lowest price per unit, one scan every 15 minutes even after a `/reload`, the fallback on what is browsed and on *commodities*, the auction house closed halfway, never a function that buys, bids, posts or cancels; inventory never in a record or a message; switch off |
| M13.5 | `Tests/test_board.lua` | a deal confirmed by one side only stays open (criterion); concluded with the two confirmations and does not reopen; withdrawal before the second confirmation, even crossed with the other's confirmation; the ads expire by themselves (criterion); owner, shape, pace, reply before the ad; content locked; a pre-M13 client neither receives nor asks nor refuses anything; one does not reply to oneself; hiding an author; traffic; switch off |
| M13.10 | `Tests/test_auctions.lua` | the cases of §9.7: the same winner in three orders and among simulator clients (criterion); equal amount and equal time; the backdated bid counts at arrival, the one relayed by an officer keeps `at` (Q78); future refused; after the end discarded, in transit during the settling accepted; the frozen winner and the *Sold* record that aligns; the two confirmations and `LOCK_GRACE`; only goes up; seller and alts; withdrawal only without bids; owner, shape, sizes, pace, waiting; bound items and bags; notices once and Action Center; the chip and the form; `au` and `aub`, a `BHELLO` with all the summaries; a `v0.14` client; switch off (even with `econ` off); traffic |
| M13.9 | `Tests/test_goals.lua` | the progress is the sum of the log deposits in the interval (criterion), the same for two clients with the same logs; withdrawals not subtracted; closed when reached or at the end (criterion); a member who sees fewer tabs; only officers write (`authority`); at most 5 open; the notice once; switch off |

## 13. What remains to verify in the client

In the M13.11 test (`docs/checklists/M13.md`):

- the exit criterion: a member orders a craft, the crafter accepts it and both mark it delivered; a guild goal shows the progress from the bank logs;
- `C_TradeSkillUI.GetRecipeSchematic` on Forever: whether it answers, with which fields (`reagentSlotSchematics`, `quantityRequired`, `reagentType`, `outputItemID`, `quantityMin`), for recipes not learned, with the profession window closed, and for a profession the character does not have (SPEC-10 R21, Q45);
- the bags and the bank: the indices of the bank bags on Forever (`Characterbanktab`, bags 6–12 or `CharacterBankTab_1`…), the account bank (`Accountbanktab`) if it exists, and that `PLAYER_LOGOUT` leaves time to save the bags;
- the mail: the signature of the global `GetInboxItem`, the cash on delivery in `GetInboxHeaderInfo`, the limit of the messages shown and `MAIL_INBOX_UPDATE` after an item is taken (SPEC-10 R22);
- the price scan on Forever: that `C_AuctionHouse.ReplicateItems` answers with `REPLICATE_ITEM_LIST_UPDATE`, the 0-based index of `GetReplicateItemInfo`, that a refusal (within 15 minutes of another scan) is silent, the name of the `AuctionHouseFrame` window, and the per-unit `minPrice` of the browsed results (R24);
- the double confirmation of a deal and of an order between two computers, with a `/reload` in the middle;
- the bank logs for a goal: a deposit made by a member appears in the progress after the visit of someone with Accord, and the times rounded at the edges of the interval (R23);
- that no game window (trade, mail, auction, the game's crafting orders) opens or changes because of M13;
- the appearance of the *Market* view, of the *Shopping list* page and of their windows in the three themes.
- the auctions (M13.10, in the `v0.15.0` test): `ContainerItemInfo.isBound` on Forever (a bound item does not appear in the form), an auction among three computers with bids in the last minute and a `/reload` during the settling, the seller's *Sold* and the winner's *Deal done*, the notices, and the *Auctions* chip with its bar in the three themes (that the board chips fit in one row).
- the sale to the next bidder (#469): after *Not sold* the two *Sold to* in the bar (that they fit in one row), the question with name and price, and the notice *You won* and the next one's *Deal done*, also with the earlier version.

The game's crafting orders system (`C_CraftingOrders`, in the dump) is **not used**: placing an order there moves gold and materials (ECO-01), and it is not known whether it is active on Forever (`ShouldShowCraftingOrderTab`); Accord's orders are the guild's only.
