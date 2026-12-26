# 0055. Auction house data is shared with the guild (reverses ECO-06 and Q76 for the new page); a signed claim in the engine, a board on a lane, a full list on each computer

- Status: Accepted (owner, 2026-12-26: the sharing itself, and what is shared, the lane's limit and who is trusted, [SPEC-10 Q401, Q402, Q405, Q406](../specs/SPEC-10-risks-open-questions.md), with the recommended answers); in force from the day the switch is on. The other questions of Q403 to Q416 keep a recommended answer that the owner can change
- Date: 2026-12-26 (issue [#880](https://github.com/Finland6738/azeroth-accord/issues/880))
- Reverses, **for the Auction house page only, from the day its switch is turned on**: **ECO-06** of [SPEC-17](../specs/SPEC-17-guild-economy.md) and **Q76** of [SPEC-10](../specs/SPEC-10-risks-open-questions.md) (*auction prices stay only on this computer, never sent*). Until then they describe the addon.
- Related: [ADR 0028](0028-guild-economy-never-moves-gold-or-items-each-side-writes-its-own-record.md) (ECO-01 to ECO-07), [ADR 0051](0051-blacklist-notes-shared-with-the-guild-one-by-one.md) (the same kind of reversal), [ADR 0031](0031-no-player-switches-for-features-and-sharing.md), [ADR 0048](0048-new-sync-engine-immutable-versions-lists-signed-by-each-writer.md)

## Context

Since 2026-11-28 the prices of the shopping list are Accord's own and stay **only on this computer, per realm and faction, never sent** ([SPEC-17 §5.7](../specs/SPEC-17-guild-economy.md#57-accords-own-prices), `Data/Prices.lua`: *no traffic at all*). On 2026-12-26 the owner asked for a page that copies the game's Browse Auctions window from what the player reads at the auction house, **shares that data with the guild**, and shows a progress popup. The data is split by the house that is open: Alliance, Neutral, Horde.

Four things make it hard, and the decision must answer each.

- **It reverses a rule.** Players were told *auction prices stay on this computer*. What they read before the switch was on was read under that promise.
- **It is big.** A busy house has tens of thousands of auctions; by arithmetic (not measured) a summary per item is about 126 KB for 9,000 items. The limits of the engine are 60 KB for a whole guild's login after days away, 500 B/min on average and 2,048 B/min at the busiest, and a page opens the whole `page` shelf of every writer. The engine is frozen apart from planned steps, with about 10 lines left.
- **The server limits the reading**: one full scan every 15 minutes for all addons together. A second reader in Accord would be refused.
- **A member can send false prices**, and a signature does not make a price true.

## Decision

1. **The data of the Auction house page is shared with the guild.** The player's click on *Scan auction house* reads the house and shares the result; every button that starts a scan says so (AH-12). Accord still **never buys, bids, posts or cancels** (ECO-01), still scans **only on a click** on the open house, and still makes **at most one full scan per 15 minutes**, shared by all addons. ECO-02 to ECO-05 and ECO-07 are untouched.
2. **What the players read before the switch is on stays private.** `Config.db.account.prices` is never merged or shared; only scans read afterwards are. No *share all*.
3. **One reader, two users.** `Prices.Scan` stays the only caller of `ReplicateItems`; the new sub-module subscribes to its rows (one hook of about eight lines). The data set, the format and the limits of `Data/Prices.lua` do not change.
4. **The sub-module has its own data**: `Config.db.account.ahouse`, per realm and per house (`alliance`, `neutral`, `horde`, read from the house that is open, never from the character's faction), the **whole list** of items kept on each computer in a compact text, capped per house and in total, aged out at 14 days.
5. **What travels is the claim in the engine and the board on a lane.** A new set (`ahscan`, shelf `now`, policy *own*, about 240 B with its list, signed like every record) says *who scanned which house when, with the hash of the board*. The board itself (a per-item summary of at most 2,500 items, about 35 KB) is **not** in the store: it moves beside the engine on a prefix of its own, **only when a member presses *Get it***, from any holder, by whisper or once on `GUILD` for three askers or more, under a limit of its own, ENG-N12. Putting the board on the `page` shelf would make every member who opens any page download it (105 KB or more); a new shelf would change the protocol. Sharing every row (660 KB per house) or only the changes (a base and chains of deltas, a new conflict rule) was rejected, with the arithmetic in [SPEC-32 §7.1](../specs/SPEC-32-auction-house.md#71-the-three-shapes-with-arithmetic).
6. **Any member may announce, signed; the newest scan of a house wins; two scans are never merged.** The signature proves the author and that the board is the announced one; it does not prove the prices. A false price costs a reader a look, because no price of this page feeds a purchase, a goal or the shopping list. The author and the age are always shown; a row that differs more than 20 times from the other source of the house is marked; a player can hide an author on their own computer. A mute for everybody is not built until somebody abuses the page.
7. **The engine stays frozen**: one data-set row (at most 8 lines, which leaves 1 or 2) is the only change, the sub-module and the lane are outside the 12,000 lines, and the traffic and time limits of SPEC-29 are not raised; the lane's own limit is new and applies to this lane only.
8. **After `v1.0.0`**, in the milestone [M35](../roadmap/M35-auction-house.md), switch `auctionhouse` (it needs `econ` and the new engine), built in small steps with the switch off.

## Consequences

- SPEC-17 ECO-06, §5.7 and the *What I share* row get a note that points to [SPEC-32](../specs/SPEC-32-auction-house.md) for the page; the text for the shopping list does not change, because it stays true.
- A new row in *What I share* says what the scan shares (item, lowest price, quantity, level, the scanner's name and the time; no seller or bidder names, AH-08).
- The engine gets one data set and one row in annex A; ENG-N12 is in SPEC-29 §5.3 (Q405). After this set the engine has no lines left for another one: the next needs the owner to raise the limit.
- **What is not known** and decides the numbers: the real size of a house (9,000 items is an assumption), the way to read which house is open (`UnitFactionGroup("npc")` is a proposal, R64), what `ReplicateItems` does on Forever (R24), the real cost of the lane. All are measured in M35.3 to M35.5 and by the owner after `v1.0.0`; the rule of stop of [SPEC-32 §10.4](../specs/SPEC-32-auction-house.md#104-rule-of-stop) applies.
- **If the owner answers differently**: sharing the whole house (Q415) changes `Board.MAX` and the lane limits, not the format or the page; sharing nothing returns to ECO-06 with the page working on the player's own scans, and the sharing steps M35.4 and M35.5 are dropped.
