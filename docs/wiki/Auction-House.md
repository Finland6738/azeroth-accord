# Auction house

> **Not available yet.** This page is built into the addon but **switched off**: no released version shows it, reads
> anything for it or shares anything. It is planned for `v1.1.0`, after it has been tried in the game
> ([the checklist](https://github.com/Finland6738/azeroth-accord/blob/main/docs/checklists/M35.md)). What follows is how
> it is designed to work.

A page of **Economy** that shows the items of an auction house the way the game's *Browse* window does: price, name,
level and how many are for sale. It shows your own scans and the ones your guildmates share. **Accord never buys, bids,
posts or cancels.**

Prices for your shopping list work today, without this page: see
[[Auction prices|Professions-and-Recipes#auction-prices]].

![The Auction house page](../specs/mockups/previews/auctions.webp)

*Design preview, not a screenshot, with invented data.*

## Scan

A scan starts only when you press a button, with the auction house open. The game allows one full scan every 15 minutes,
for all addons together.

There are three houses, **Alliance**, **Neutral** (the goblins) and **Horde**, and each keeps its own list and age. A
small card shows the progress; *Cancel* stops the reading and keeps nothing. Combat pauses the work; entering an
instance stops it.

![The progress card](../specs/mockups/previews/auctions-popup.webp)

*Design preview, not a screenshot.*

## Look through the list

- **Categories** at the left, **Search** by name, **Filter** by quality, level or favourites. Click a column to sort.
- The **star** marks a favourite of Accord's own list; the game's favourites are not touched.
- The price is the lowest buyout for one piece. An item with only bids has no price.
- Lists are kept for 14 days. A newer scan of a house replaces the older one.

## What the guild gets

- Pressing a scan button, on the guild's realm, shares **that house's list**: up to 2,500 items, with your name and the
  time. No seller names, no bids.
- Nothing big travels by itself: when somebody has a newer scan, the page shows **Get it**, with its size.
- A signature shows who made a list, not that its prices are true. You can **hide a player's scans** for yourself.

## Delete

*Settings → Saved data → Delete my auction scans* removes your scans, the lists you received and your favourites from
your computer. What the guild was told about a scan expires within 14 days.
