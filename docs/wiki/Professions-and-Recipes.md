# Professions and recipes

Every recipe the guild knows, who can craft it, craft orders, a shopping list, a route to level a profession, and the
guild's market. **Accord never moves gold or items**: what changes hands does so in the game, by hand.

> **Not verified in the game yet.** See [[What is tested, and what is not|Limits#what-is-tested-and-what-is-not]].

## At a glance

| I want to… | Where |
|---|---|
| know who can craft something | *Professions → Recipes*, then click the recipe |
| ask a guildmate to craft it | **Request craft**, the tools icon beside their name |
| add up the materials I need | *Professions → Shopping list* |
| take a profession to 300 | *Professions → Levelling* |
| say what I am looking for | *Economy → Market*, *Wishlist* |
| sell or buy within the guild | *Economy → Market*, *Board* and *Auctions* |

## Guild recipes

*Professions → Recipes*, or `/accord professions`. Pick a profession in the menu at the left: each recipe says how many
guild characters can craft it. **Click a recipe** to see who, online characters first.

![Who can craft: search an item or recipe and see the guildmates who know it, online first](../specs/mockups/previews/professions-who-can-craft.webp)

*Design preview, not a screenshot: drawn from the addon's own layout and texts with invented characters
([all previews](https://github.com/Finland6738/azeroth-accord/blob/main/docs/specs/mockups/previews/README.md)).*

- The list starts on *Somebody can craft it*. *All recipes* shows the whole profession, *Nobody can craft it yet* what
  the guild lacks; you can also see only the ones you know, or do not know.
- **Online only** keeps the recipes that somebody online now can craft.
- **Search** filters by name. When it finds nothing, **Search all professions** looks in all of them.
- Click a character for the member card, right-click for **Whisper** and **Invite**.
- WoW Forever does not tell addons the skill level a recipe needs, so it is not shown.

A member's own recipe list is switched off for now: a click on their profession opens the guild's list.

### Where the recipes come from

- **Your levels** reach the guild by themselves when you log in, and after a skill-up.
- **Your recipes** are shared when you **open the game's profession window** once with Accord, for each profession,
  Cooking, First Aid and Fishing included. They are sent again only when something changed. Until you do, the
  [[Action Center|Action-Center]] reminds you.
- **The full list** of a profession comes from the same window: the first guildmate who opens it shares it. Nothing
  comes from a list shipped with the addon.
- When you drop a profession, your list of it is withdrawn.

### When something is missing

| What you see | What to do |
|---|---|
| A guildmate's recipes are not there | ask them to open that profession window once with Accord |
| *Recipe 1234* instead of a name | wait a moment: the game has not given its name yet |
| Nobody can craft it | only members with Accord whose list is known are counted |

## Craft orders

**Request craft** opens a **New order** window: the crafter (also offline: they see it at their next login), how many,
who brings the materials, a price in your own words, a note and, if you like, the day you need it by. *Also whisper*
adds a whisper for you to send. The whole guild sees the order.

*Professions → Orders* lists them: *For me*, *Mine* or *Everyone*. An order goes through **requested, accepted, in
progress, ready, delivered**, or ends **cancelled**.

| Who | Steps |
|---|---|
| The crafter | *Accept* or *Decline*, then *Working on it*, *Ready*, *Handed over* |
| The buyer | *Cancel order* at any time before confirming; *Received* once it is in their bags |

- Every step asks for a second click. An order is **delivered only when both confirm it**. Nobody else, officers
  included, can change it.
- One that nobody accepts expires after 14 days, or 7 days after the day it was needed by. You can have 10 open orders.
- If the crafter chose to share their profession cooldowns, the window says *Cooldown: ready in 14 h*. It is a hint, as
  old as their last login.

## Shopping list

*Professions → Shopping list*, or `/accord shopping`. Add recipes with the cart icon in the guild recipes, choose how
many times to craft each, and Accord adds up the materials: **owned / needed**, what is **missing**, what the guild bank
showed at its last visit, and the auction price. It updates while you loot and buy.

- *Owned* counts your bags, bank, mail and your alts on the same realm and faction, as last seen on this computer. Point
  at a row to see where things are. The guild bank is never added.
- **Break down intermediate materials** replaces a bolt or a bar you lack with what it is made of.
- **Ask the guild** puts the missing materials in your [wishlist](#wishlist), after showing exactly what the guild will
  see.
- **Ask the bank** lists what the bank has; **Request** opens the [[bank's request|Guild-Bank#requests]] already filled
  in.

The list and your counts stay on your computer until you press one of those two buttons. If a line says that some
materials are unknown, open that profession once with any of your characters.

### Auction prices

With the game's auction house open, press **Scan auction house** on the shopping list, or Accord's **square tab** on the
right side of the auction house window. Accord reads every auction once and keeps the **lowest buyout for one piece**.

- A small card shows the work: the seconds left while the game is asked, the rows read, then how many prices were kept,
  or that the game refused, or that you closed the auction house before the end (nothing is kept). Its cross closes it
  and the scan goes on.
- It never scans by itself. The game allows **one full scan every 15 minutes, for all addons together**.
- What you browse or search there also gives prices.
- Every price has its age, and one older than 7 days is dimmed.
- Prices stay on this computer, for each realm and faction. Accord never buys, bids or posts. The Market shows them too,
  as a hint.

## Levelling

*Professions → Levelling*, or `/accord level tailoring`: a **route** to take a crafting profession to 300, step by step.
Each step has the skill range, the recipe in its colour, about how many crafts, the cost and the materials. The current
step moves on by itself when your skill rises.

- **Cheapest** uses what you own first, then your own auction prices. **Fewest crafts** ignores the cost.
- **Missing to the shopping list** adds the open step, **Whole route to the shopping list** every step left.
- **Other recipes** lists the ones you would have to buy, loot or get from a quest; the route never takes them.
- Open the profession's window once, so that Accord learns its recipes and colours. For a profession you have not
  learned the route is a preview.

The route is computed on your computer, and nothing of it is sent.

### The tracker and Create

When you open the window of a crafting profession, a small **tracker** opens beside it: the current step, its materials,
how many crafts your bags allow, and what comes next.

- **Create** crafts what your bags allow for the step; **Shift-click** crafts one. It never crafts by itself, and it is
  off in combat.
- When the game does not let an addon craft, or the recipe needs a target, the button says **Select**: you press
  *Create* in the game's window.
- Drag it by its top. The **pin** keeps it on screen when you close the window, the **lock** fixes its place, the cross
  hides it until the next time.

### Gathering, fishing and Forever skills

| Page | What it shows |
|---|---|
| **Mining**, **Herbalism** | each ore or herb with the level it needs, its colour for you and where it is most common |
| **Skinning** | up to which creature level you can skin, and where |
| **Fishing** | the zones you can fish in, your chance of a catch, the fish used in cooking |
| **Lockpicking** | the locked boxes your characters have seen, with the level they ask |
| **Camping**, **Merchant's Favor** | your level, and **what raised it for you** |

Accord has no list of node levels: it **learns them as you play**, when you point at a node or gather it. Until then a
row says *not seen yet*. What it learns stays on your computer.

## The market

*Economy → Market*, or `/accord market`. The **Show** menu chooses between the wishlist, the demand, the board and the
auctions.

### Wishlist

What you would like to get: up to 30 items, each for 14 days unless you say otherwise (30 at most). **The whole guild
sees it.** Add an item by its link, its number or its name.

Below are the guild's wishes. *Yours* says how many you own; *I have some* writes a whisper for you to send. A wishlist
has no price: it is not a sale.

### Material demand

The materials that the open craft orders and the [[guild goals|Guild-Bank#guild-goals]] still need, one row for each,
with how many the guild bank showed and how many you own. Point at a row to see which orders ask for it.

### Buy and sell board

The guild's *WTS* and *WTB* posts. **New post** asks for the item, how many, for how many days (3 unless you say
otherwise, 7 at most), a price in your own words and a note. You can have 10 open posts. A post cannot be edited:
withdraw it and post again.

1. If a post interests you, press **Deal**: the author sees your name.
2. Meet and trade **in the game, by hand**. Prices are what the author wrote, so check the trade window.
3. Both confirm. The deal is **closed only with both confirmations**; until then you can take yours back.

**Only what I can help with** keeps the items people look for that you own, and those on sale that you look for. **Hide
posts** hides a person's posts on your computer. There are no ratings and no moderation.

### Guild auctions

**New auction** lists the items in your bags that are **not bound**, and asks how many, for how many hours (24 unless
you say otherwise, 72 at most), the start and the minimum raise in gold. You can have 3 running auctions. You do not
need to be online while one runs: every member's addon works out the same winner from the same bids.

- **To bid**, click an auction, then **Bid** and **Confirm**. A bid is a promise: it can go up, never down or back. You
  cannot bid on your own auctions or your alts'.
- **The highest bid wins**; with the same amount, the earlier one, on the realm's clock. For 5 minutes after the end it
  says *Closing* and takes the bids still on their way.
- **After the end** the seller presses **Sold to …**, you trade by hand, and the winner presses **Deal done**. If the
  winner does not pay, **Not sold** and then **Sold to …** offers it to the next bidder.
- Accord never sells bound raid loot for gold.
