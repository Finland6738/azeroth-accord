# 0028. Guild economy: Accord never moves gold or items, each side writes its own record, owned counts stay local

- Status: Accepted
- Date: 2026-11-27 ([M13.1](../roadmap/M13-economy.md), [SPEC-17](../specs/SPEC-17-guild-economy.md))
- Note (2026-12-26): point 6 (auction prices only on this computer) stays true for the shopping list; the new *Auction house* page shares its scans with the guild, [ADR 0055](0055-auction-house-data-shared-with-the-guild-reverses-eco-06.md) (accepted, not in force until its switch is on)
- Updated: 2026-11-28 (owner: point 6, Accord's own auction prices instead of a price addon, [SPEC-10 Q76](../specs/SPEC-10-risks-open-questions.md))

## Context

M13 adds a guild economy: craft orders with states (from the craft requests of M3), the materials the guild needs, a personal shopping list that compares the materials of chosen recipes with what the player owns, wishlists, a buy and sell board, and guild goals read from the bank logs. The owner decided the shopping list on 2026-11-27: owned counts from the bags, the bank, the player's alts and the mail, the guild bank in a column of its own, auction prices (first from a price addon when it was installed; Accord's own since 2026-11-28, point 6), and two buttons that ask the guild or the guild bank for what is missing. M17 (the professions assistant) reuses the same counts. Three things need a lasting decision:

- **Money and items.** An order, a deal or a goal is about gold and items changing hands. An addon that moved them (trade, mail, auction or the game's own crafting orders) would act for the player, could lose their property to a bug or a forged message, and would turn Accord into a market engine.
- **Two people, one agreement.** An order has a buyer and a crafter; a deal has two traders. With the per-author sync (ADR 0005), one record written by both would have two writers of one `rev`, and one side could overwrite the other's word.
- **What a player owns.** The counts of every character's bags, bank and mail are private, and alts may be in another guild or none.

## Decision

1. **Accord never moves gold or items.** No module of M13 calls a function that trades, mails, buys, sells, bids, deposits or withdraws, nor the game's crafting orders (`C_CraftingOrders`). Orders, deals and goals record what players do by hand in the game; prices are text the player writes, never an amount Accord collects. Tests replace those functions with failing stubs.
2. **Each side writes its own record.** An order is two records: the buyer's (`O:<buyer>:<n>`, the content and the buyer's state) and the crafter's (`A:<buyer>:<n>`, the crafter's state). A deal on the board is the poster's post and the other trader's answer. The visible state is derived from both by every client in the same way. Nobody, officers included, writes the other side's record.
3. **Closed only by both.** An order is delivered, and a deal is closed, only when both sides have confirmed by hand. A confirmation from one side leaves it open and says who is missing.
4. **Owned counts stay on this computer.** Bags, bank and mail are read per character of the account and kept in the account's saved variables, outside any guild; they never travel and are not in the personal backup. The shopping list is private; *Ask the guild* publishes only the missing materials as the player's wishlist, and *Ask the bank* prefills an existing guild-bank request with a missing material. The counting module is the one interface M17 uses.
5. **Materials come from the game.** A recipe's reagents are read with `C_TradeSkillUI.GetRecipeSchematic` and cached per account; they are not shared and never guessed.
6. **Accord's own prices, from the game's auction house.** M13.1–M13.4 read one price addon through its public API, which widened point 4 of ADR 0022. *Update 2026-11-28 (owner, SPEC-10 Q76):* Accord never goes through other addons (ADR 0022 point 4, SPEC-19 COM-09), so the prices are Accord's own: the player presses *Scan auction house* while the auction house is open (`C_AuctionHouse.ReplicateItems`, at most one full scan per 15 minutes, a limit the server shares among every addon), and Accord keeps the lowest buyout per unit of each item; when the full scan is refused, the browse and commodity results the player already looks at give the prices. They are kept on this computer only, per realm and faction, each with the time it was seen; never in a record and never sent, so there is no summary and no traffic. Accord never buys, bids, posts or cancels (point 1). Point 4 of ADR 0022 is back to the loot addons alone ([SPEC-17 §5.7](../specs/SPEC-17-guild-economy.md)).
7. **Goals are computed, not written.** Officers write a goal (an item or gold, a target, a start and an end); its progress is the sum of the deposits in the merged bank logs, so two clients with the same logs show the same number, and a goal closes when reached or at its end date without a write.
8. **One new summary kind.** The four new data sets (`orders`, `wish`, `board`, `goals`) are unknown to every released client, so they share a summary kind of their own (`ec`, `ecb`), sent only while the switch `econ` is on (SPEC-02 §4).
9. **Auctions only if the owner asks.** A guild auction run by one officer's client as the host is described in SPEC-17 §9, not planned.
   - *Update 2026-11-28 (owner, SPEC-10 Q49):* auctions are wanted, **peer to peer, without a host**. An auction is a board post with a start price, a minimum raise and an end; bids are synced records stamped with the server time; every client applies one rule (highest amount, then earliest time, then the GUID), counts a bid stamped more than 30 s in the past at its arrival time, and waits 5 minutes after the end before fixing the winner; the seller's *Sold* record then aligns every client, and the deal closes with the two confirmations of the board. No GDKP: only the seller's own items. Its own data set `auction`, summary kind `au` and switch `auctions`. Planned as M13.10 after M14 (SPEC-17 §9).
   - *Update 2026-11-28 (M13.10, done in code for `v0.15.0`):* the 30-second rule judges only the bids heard first hand on `GUILD`; a bid that came by whisper or from an officer's relay keeps its time, and the winner fixed at the end of the settling plus the seller's record cover the rest (SPEC-10 Q78). The item is picked from the seller's unbound bag items.

## Alternatives considered

- **Use the game's crafting orders.** They move gold and reagents through the game, may not run on WoW Forever, and would reach players outside the guild.
- **One record per order written by both sides.** Two writers of one record: a crafter's "ready" and a buyer's "cancel" written together would race, and a forged client could change the other side's word.
- **Share owned counts with the guild** (so others see who has what). It would publish every alt's bags; the wishlist and the board say what a player wants to share.
- **Ship a reagent database with the addon.** Data copied from outside, out of date at every patch; the game gives the reagents itself.
- **Read prices from a price addon's saved variables.** No contract, as ADR 0022 says for FDCP.
- **Read prices through a price addon's public API** (what M13.4 shipped in `v0.13`). Players would have to install another addon for a column of Accord; the owner ruled on 2026-11-28 that Accord never goes through other addons.
- **Scan the auction house by itself when it opens.** It would spend the one full scan per 15 minutes that every addon shares without the player asking; the scan starts only from the button.
- **Progress written by an officer.** One more writer per goal and a number that differs from the logs a member sees.

## Consequences

- Positive: no property is ever at stake in Accord's code; nobody can change another player's side of an order or a deal; owned counts are private; one counting module serves M13 and M17.
- Negative: two records per order or deal (a little more traffic); a member who sees fewer bank tabs sees a lower goal progress; owned counts are only as fresh as each character's last visit to the bank and the mailbox from this computer; nothing is verified in the real client: the fields of the reagent schematic, the bank bag indices, the mailbox functions and the auction house scan on WoW Forever ([SPEC-10](../specs/SPEC-10-risks-open-questions.md) R21–R24).

## Note (2026-12-27, M35.9)

The point that auction prices stay on the computer holds for the shopping list's prices. The *Auction house* page of [ADR 0055](0055-auction-house-data-shared-with-the-guild-reverses-eco-06.md), which amends this decision for that page only, is built (M35) with its switch `auctionhouse` still off; it is turned on only with the owner's word, after the [checks in the game](../checklists/M35.md). Accord still never buys, bids, posts or cancels, and moves no gold or item.
