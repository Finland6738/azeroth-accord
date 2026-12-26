# Auction house

> **Not available yet.** This page is built into the addon but **switched off**: no released version shows it, reads anything for it or shares anything. It is planned for `v1.1.0`, after it has been tried in the game ([the checklist](https://github.com/Finland6738/azeroth-accord/blob/main/docs/checklists/M35.md)). Until then, what you read here is how it is designed to work. The pictures are design previews, not screenshots.

A page of **Economy** that shows the items of an auction house the way the game's *Browse* window does: price, name, level and how many are for sale. It shows your own scans and the ones your guildmates share. **Accord never buys, bids, posts or cancels.**

![The Auction house page](../specs/mockups/previews/auctions.webp)

## Scanning

Scans start only when you press a button, with the auction house open: the tab on the right edge of the game's window, the button on the *Shopping list*, or the button on this page. The game allows one full scan every 15 minutes for all addons together.

There are three houses, **Alliance**, **Neutral** (the goblins) and **Horde**, and each keeps its own list and age, per realm. The house is the one that is open, not your character's faction.

A small card shows the progress. *Cancel* stops the reading and keeps nothing; closing the card stops nothing. A fight pauses the work; entering an instance stops it.

![The progress card](../specs/mockups/previews/auctions-popup.webp)

## Looking through the list

- **Sort** by clicking a column.
- **Categories** on the left, with how many items each holds.
- **Search** by name, and **Filter** by quality, level range or favourites.
- The **star** marks a favourite. It is Accord's own list, kept on your computer; the game's favourites are not touched.
- The price is the lowest buyout for one unit. An item with only bids has no price.

Lists are kept for 14 days. A newer scan of a house replaces the older one; there is no price history.

## What the guild gets

Pressing a scan button, on the guild's realm, shares **that house's list**: up to 2,500 items (item, lowest price, how many, level), with your name and the time. No seller names, no bids. The shopping list's own prices stay on your computer. See *What I share* in the [Settings](Settings).

Nothing big travels by itself. When somebody has a newer scan than yours, the page shows **Get it** with its size and about how long it takes. The newest scan of a house wins, and two scans are never mixed. Nothing is sent inside an instance or during a fight.

A signature shows who made a list, not that its prices are true. Every list carries its author's name and age, a price very different from your own scan is marked, and you can **hide a player's scans** for yourself.

## Deleting

*Settings*, *Saved data*, **Delete my auction scans** removes your scans, the lists you received and your favourites from your computer. What the guild was already told about a scan expires by itself within 14 days.
