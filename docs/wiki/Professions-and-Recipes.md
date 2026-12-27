# Professions and recipes

> Available from the professions version (milestone M3): recipe lists, **who can craft** and **Request craft**.

## Guild recipes

The **Professions** view (`/accord professions`, or the **Professions** icon of the rail, page **Recipes**) opens on the **guild's recipes**: pick a profession in the menu of pages (it opens under **Recipes**, and closes when you choose another page) and you see **every recipe of that profession**, learned by somebody in the guild or not. Each line has the icon of **the item the recipe makes** (a potion for a potion; the recipe's own icon while your game has not told Accord the item yet) and the recipe's name (in your game's language) and **how many guild characters can craft it** ("2 can craft it", or "nobody yet"). Recipes are sorted by name. WoW Forever does not tell addons the skill level a recipe needs, so the view does not show it.

- **The professions** are rows under **Recipes** in the menu at the left (with the pages at the top, a menu beside the page), with the game's icon and the number of recipes of the full list. The professions about which nothing is shared yet are greyed, at the bottom, under a line. In the guild window and in a window narrower than 700 points the menu is not there: a **field** in the place of the title lists the same professions with their number, and its choice is the menu's. In a low window the menu scrolls with the mouse wheel or its bar. The title, the source of the list, **Shopping list** (an icon alone when narrow), the filter and the table are in the page beside it.
- **Click a recipe** to see **who can craft it**, right under it: online characters first, the alts of one player together, with the **Request craft** button (the tools icon) next to them (up to `v0.12.0` only next to the ones who are online). Click it again to close it.
- **Click a member's profession** in the Roster table or on the member card: this list opens on that profession. A click on a character under a recipe opens their **member card**, and a right click a menu with **Whisper** and **Invite** (the member's own recipe list is switched off, see below).
- The list above the table starts on *Somebody can craft it*: at first you see only the recipes somebody in the guild can craft. Choose *All recipes* to see the whole profession, or *Nobody can craft it yet*, or the recipes you know or do not know. Every profession you pick starts again on *Somebody can craft it*, and a click on the **Recipes** page always brings back this list with the menu of the professions. The search box filters by name. While nobody is known to craft anything of the profession, the empty list has an **All recipes** button. The empty lists say that only guildmates who use Accord are counted, and how many of them are online now.
- **Online only**, next to that list, keeps the recipes somebody **online now** can craft; the counts and the characters under a recipe are then only the online ones.
- **Nothing found?** When the search finds nothing in this profession, press **Search all professions** under the message: the same text is searched in every profession and the results show who can craft each recipe (*Guild recipes* brings you back). Your *Online only* choice stays.
- Hover a recipe to see the game's tooltip, right next to its name.
- The line under the title says who shared the full list and how old it is.

The full list comes from the game itself: the first guildmate who opens that profession's window with Azeroth Accord shares it, and it is shared again only when the game shows something new. Until then the view shows only the recipes somebody in the guild knows, and says so. Nothing comes from a list shipped with the addon.

## Opening a member's recipes

> **Switched off for now** (2026-11-27): a click on a member's profession opens **Guild recipes** on that profession, and a click on a character under a recipe opens their member card (the list, when it comes back, is **See their recipes** in the right-click menu). The text below describes the member's own list for when it comes back.

In the **Roster** table, the **Profession 1** and **Profession 2** cells show the profession and its rank (`Alchemy 285/300` when the maximum is known). Hover a cell to see **where the information comes from** (the game, or the member's addon and how old) and click it: the **Professions** view opens on that member's recipe list. The profession lines of the **member card** do the same.

The list is a table with the columns *Recipe*, *Details* and *Status*: an icon and the name of every recipe the member knows, sorted by name, with the game's own tooltip when you hover a recipe. Above it you see the member (in the colour of the class), the profession and the rank, **where the list comes from and how old it is** (for example "Source: shared by the member's addon, 3 d ago"), and how many recipes match. Scroll long lists with the mouse wheel; the list keeps its place when new data arrives.

- **Search**: type in the search box at the top of the panel to filter by recipe name.
- **Category**: the list above the table offers *Recipes I know* and *Recipes I do not know* (compared with your own list of the same profession, once you have opened that profession yourself) and, when the game tells it, the recipe categories. Recipes you know too are marked "you know it".
- **Back to roster** returns to the table.
- The list starts on the recipes the member **learned and can craft**. When the guild has the profession's full list, choose *All recipes* above the table to see every recipe of the profession: the ones the member has not learned are dimmed and marked "not learned".
- **All members** shows the recipes of that profession for the whole guild (see *Guild recipes*), starting with the ones somebody can craft.

![A guildmate's recipe list: the source and age of the list, the search, a category menu, difficulty colours, the game's own tooltip and Request craft](../specs/mockups/previews/professions-recipes.webp)

## When there is no list

If the game does not give the list and the member's addon has not shared it, the panel says why and what to do: nobody who has the list is online (ask the member to open their profession window with Azeroth Accord, it is shared at once), the member does not use the addon, or the list is being requested. When you open a member's recipes and the addon does not have their list yet, it asks for it by whisper (to the member if they are online, else to an officer) and the list appears a few seconds later.

## Your own recipes

Your own recipes are shared when you open your profession window with the addon: Azeroth Accord reads the list a couple of seconds after the window opens (or changes) and publishes it to your guildmates who have the addon. The same reading also gives the guild the profession's **full list** (see *Guild recipes*). A window that shows somebody else's recipes (a profession link from the chat) is never read. It is published again only when something changed (a new recipe, a new skill rank), and at most once every 10 minutes per profession. When you **drop a profession**, your shared list of it is withdrawn at your next login or skill change, so "who can craft" stops naming you; guildmates also skip a list when your character's newer profession levels no longer include it. Cooking, First Aid and Fishing are shared too, so "who can craft" finds your cook; they do not appear in the profession columns of the roster, which show the two main professions.

**Your levels need no window** *(from `v0.15.0`)*. The **level** of your two main professions (as the game's Skills panel shows it, such as *Alchemy 250/300*) reaches your guildmates by itself: Accord sends it when you log in and again after you gain skill (at most every 5 minutes), without opening Accord or any profession window. Your guildmates see it in the profession columns of the roster and on your member card. Only the **recipes** need the profession window, once per profession: until you open it, the [[Action Center|Action-Center]] shows a quiet reminder, *Open your Alchemy window once*. It is not counted on the badge and never writes in the chat; click it to open the window (when the game allows it), or press **Done** to hide it.

## Who can craft

Open the **Professions** view (`/accord professions`, or the **Recipes** page of the **Professions** icon), pick the profession in the menu at the left and **click a recipe**: the characters who can craft it appear right under it, **online members first**, with the characters of one player together. The search box at the right of the row at the top filters the recipes by name; you do not need to know the profession: when nothing is found, **Search all professions** looks in all of them. A click on a member opens their member card; a right click opens a menu with **Whisper** and **Invite** (their own recipe list is switched off for now). The search covers the members **whose recipe list is known**; a member's list arrives when they open their profession window with Azeroth Accord.

## Request craft

> **From `v0.13.0`** the button is shown for every other player's character who can craft the recipe, online or not, and opens the **New order** window of [Craft orders](#craft-orders); *Also whisper* there writes the whisper described below. What follows is how it works up to `v0.12.0`.

Next to every recipe of an **online** member (in their list, or under a recipe of the guild recipes) there is a **Request craft** button: an icon of tools, whose tooltip says its name and what a click does. It opens the chat box with a whisper to that member already written, with the recipe link in it: *"Hello! Could you craft [recipe] for me? Thank you!"*. **Azeroth Accord never sends it**: you read it, change it if you like and press Enter. The button is not shown for offline members (a whisper would not reach them), for your own recipes, or on the recipe's header line. From `v0.9.0` the [[Action Center|Action-Center]] keeps a reminder of the request for 7 days, on your computer only.

## Craft orders

> **New in `v0.13.0`**. Nothing of it has been checked in the real game.

**Request craft** opens a **New order** window instead of only a whisper: choose the crafter (offline ones too: they see the order at their next login), how many, who brings the materials, a price in your own words, a note and, if you like, the day you need it by. *Also whisper* keeps the old message, off by default. The whole guild sees the order.

*(new)* When a crafter chose to share their profession cooldowns (a switch of their **Timers** page, off until they turn it on), the window says under their name, for a recipe that has one, **Cooldown: ready in 14 h** (or *ready*), the crafters' menu says it next to each name, and the **who can craft** lists of this page say it in the detail of the member. It is a hint, not a promise: it is as old as the crafter's last write, and it never stops an order. A crafter who did not choose it shows nothing.

From the **member card**, **Request craft** under a profession opens the same window with that member chosen: choose the recipe in it, from the list known for that profession (type to filter).

The **Orders** page of **Professions** (a mode of the Market view before M13.7) lists the orders, *For me*, *Mine* or *Everyone*, and the closed ones on request. An order goes through **requested, accepted, in progress, ready, delivered**, or ends **cancelled**:

| Who | Steps |
|---|---|
| The crafter | *Accept* or *Decline*, then *Working on it*, *Ready*, *Handed over* (and *Decline* until then) |
| The buyer | *Cancel order* at any time before confirming; *Received* once it is in their bags |

Every step asks for a second click (**Confirm**). An order is **delivered only when both confirm it**: with one confirmation it stays *ready* and says who is missing. Each of the two writes only their own side; nobody else, officers included, can change an order. **Accord never moves gold or items**: you trade or mail them yourself, and the price is only the text you wrote.

An order nobody accepted expires after 14 days; one with a needed-by day, 7 days after it; an accepted one without a day, after 60 days with no step. Closed orders are deleted after 30 days. You can have at most 10 open orders. The [[Action Center|Action-Center]] shows what waits for you. The requests you made before as whispers appear once under *From your earlier requests*, with *Make it an order* and *Dismiss*: nothing is published without your click.

## Wishlist

> **New in `v0.13.0`**. Nothing of it has been checked in the real game.

In the **Market** view (`/accord market`, a page of **Economy**), *Wishlist* in its **Show** menu holds what you would like to get. Add an item by pasting its link, typing its number, or typing the name of an item your game already knows; choose how many and for how many days (14 unless you say otherwise, 30 at most), and a note for the whole list if you like. You can wish for up to 30 items. **The whole guild sees your list**, and each entry goes away by itself after its days.

Below your list are the guild's wishes, by item, with who is online first. *I have some* opens the chat box with a whisper already typed ("Hi! I have Linen Cloth for your wishlist."): **you** send it. The *Yours* column says how many you own (bags, bank, mail and alts, see the [shopping list](#shopping-list)), so you know whether you can help. A wishlist has no price: it is not a sale.

## Material demand

> **New in `v0.13.0`**. Nothing of it has been checked in the real game.

*Demand*, in the **Show** menu of the Market, adds up the materials the open [craft orders](#craft-orders) need (requested, accepted or in progress), one row per material, with how many the guild bank showed at its last visit and how many you own (*Yours*). Point at a row to see which orders ask for it. It changes by itself when an order is ready or closed.

The addon asks the game for a recipe's materials and never guesses them. If a line says some materials are unknown, open that profession once with any of your characters. What the open [[guild goals|Guild-Bank]] in items still miss counts too.

## Shopping list

> **New in `v0.13.0`**. Nothing of it has been checked in the real game.

The **Shopping list** is a page of **Professions**; in the guild recipes, **Shopping list** opens it too, and every recipe has an **Add to list** button, a cart with a **+** (an icon alone: point at it for its name; one more at each click; you do not need to know the recipe). On the page you can also add from a profession and its recipes (the search box filters them), choose **how many times** to craft each recipe (1 to 999; a recipe that makes several pieces says how many come out), use **-**, **+** and **Remove**, or **Clear list**. Up to 50 recipes, of any profession. The list belongs to your computer: every character on it sees the same list.

Accord adds up the materials the game gives for those recipes, one row per material: a bar of **owned / needed**, the numbers (`12 / 40`), what is **missing**, how many the **guild bank** showed at its last visit, and the auction **price** (Accord's own, see below). Missing materials come first. Point at a row to see where you have them, each with its age: your bags, your bank, your mail, and your **alts** on the same realm and faction (as Accord last saw them on this computer; an alt that never opened its bank with Accord says *never read*). If the game has not loaded your bank yet when you open it, Accord keeps the last count and reads it again a moment later, when a bank tab changes and when you close it. The guild bank is never added to what you own.

- **Break down intermediate materials**: a material that a recipe makes (a bolt of silk cloth) is replaced by what it is made of, only for the part you do not own yet. The bolt's row stays, dimmed, with "1 owned, 5 broken down".
- **Missing only**, **Count alts** and **Count mail** change what is shown and counted. Mail is read when you open the mailbox; cash on delivery does not count, and items you mail to an alt count once that alt opens its mailbox.
- The list **updates while you loot and buy**.
- **Ask the guild** puts the missing materials in your [wishlist](#wishlist), after a window that shows exactly what the guild will see.
- **Ask the bank** lists the missing materials the guild bank shows; **Request** opens the bank's request panel already filled in with the item, the amount you miss (no more than the bank shows) and the reason "Shopping list: ...". You check it and press *Send request*, one request at a time.

**Auction prices** are Accord's own, with no other addon:

- With the game's auction house open, press **Scan auction house** at the bottom of the shopping list, or click Accord's **square tab on the right side of the auction house window** (outside it, like the guild window's side tabs; point at it to see what it does). Accord reads every auction once and keeps the **lowest buyout per unit** of each item. It never scans by itself: opening the auction house asks nothing.
- The game allows **one full scan every 15 minutes, for all addons together**. Right after a scan the button and the tab are off, and the tooltip says how many minutes are left. If another addon has just scanned, the game sends nothing and the page says so in one line.
- The results you **browse** or search at the auction house also give prices, newer than the last scan; that is how prices come when a full scan is refused.
- Each price has its age: the tooltip of a material says *seen 3 h ago*, the total says how old its oldest price is, and a price older than 7 days is dimmed. Without any price the page says *Scan the auction house to see prices*.
- Prices stay on this computer, for each realm and faction, and are never sent. Accord never buys, bids or posts.
- **The Market shows the same prices** *(from `v1.0.1`)*, for one piece: in a *Price* column on your own [wishlist](#wishlist) and on [material demand](#material-demand), and in the tooltip of a row on the guild's wishes, the [board](#buy-and-sell-board) and the [auctions](#guild-auctions). The tooltip says when the price was seen; on *Demand* it also says what all the needed pieces would cost. An item without a price shows nothing. It is only a hint: the price of a post is what its author wrote, and Accord writes and sends nothing of yours.

Nothing of the list or of your counts leaves your computer until you press one of those two buttons, and then only what is missing. Accord never buys, mails or moves anything. If a line says the materials of some recipes are unknown, open that profession once with any character of this computer.

## Levelling

> **New in `v0.17.0`**. Nothing of it has been checked in the real game.

**Professions**, page **Levelling** (`/accord level`, or `/accord level tailoring` for one profession), shows how to take a crafting profession to 300. Pick the profession in the **menu at the left**, under **Levelling**: yours come first with their level, the ones you have not learned below a line, greyed.

In the guild window and in a window narrower than 700 points the menu is a **field** at the top of the page, with the same professions and levels. In a small window the chips are behind the **Options** button, the summary is one line (point at it for the warnings and your alts), the tables leave a few columns to the tooltip of the row, and the buttons read **Add missing** and **Whole route**.

- The **route** is a list of steps in order: the skill range, the recipe in the colour it has at the start of the step (with the word; *estimated* until the game has shown all its colours), about how many crafts, the cost, and *Trainer* with the price when you still have to learn it. Between two ranks a step says to train the next one. The **current step** is open and moves on by itself when your skill rises; click another step to look at it.
- Each material of the open step has a bar of **owned / needed**, what is **missing**, the **guild bank**'s count in its own column and Accord's [auction price](#shopping-list). *Owned* is what the shopping list counts: your bags, bank and mail, and your alts. The guild bank is never added to it. Point at a row to see where things are, and whether earlier steps use some of them first.
- **Cheapest** uses what you own first, then the cheapest materials by your own auction prices; without prices, the fewest crafts. What an earlier step makes (bolts, bars and the like) counts for the later steps, so it is not bought again; the materials table still shows what you own now. **Fewest crafts** ignores the cost. The chips **Count alts**, **Count mail**, **Include trainer recipes**, **Break down intermediate materials** (the shopping list's switch) and, for Cooking, **Fishing + Cooking** (only fish you can catch; they cost nothing) change the route.
- **Missing to the shopping list** puts the open step's recipe in the [shopping list](#shopping-list) with its crafts; **Whole route to the shopping list** does it for every step left. A recipe already listed keeps the larger number. From there you can *Ask the guild* or *Ask the bank*.
- **Other recipes** lists recipes of that range that you would have to buy, loot or get from a quest, with where they come from; the route never takes them.
- Open the profession's window once so Accord learns its recipes and colours. A profession you have not learned shows a preview from skill 1 with the trainer recipes seen on this computer. Gathering and the other skills have [their own pages](#gathering-fishing-and-forever-skills).

The route is computed on your computer and nothing of it is sent. Accord never buys, learns or crafts anything from this page.

### The tracker and Create

> **New in `v0.17.0`**. Whether the game lets Accord craft has not been checked in the real game yet.

When you open the window of one of your crafting professions, a small **tracker** opens beside it, even if you never opened Accord. It shows the profession and your level, the **current step** (the recipe in its colour, about how many crafts are left, a bar to the end of the step), its materials as **owned / needed** with how many are **in your bags** (crafting takes only from there), **Possible now** (what your bags allow), the best recipe now when the game's colours suggest another one, and the next step. When your skill rises it moves to the next step by itself.

- **Create** crafts the crafts left in the step that your bags allow; **Shift-click** crafts one. It never crafts by itself, not even the next one, and it is off in combat and while you are already crafting.
- If the game does not let an addon craft, or the recipe needs a target (Enchanting), or your bags do not hold the materials, the button says **Select**: it picks the recipe in the game's window, and you press *Create* there. Once the game has refused, Accord remembers it for that version of the game.
- **Missing to the shopping list** puts the step's recipe in the [shopping list](#shopping-list) with the crafts left; **Open in Accord** opens the Levelling page on that profession.
- Drag the tracker by its top to move it: it remembers its place and comes back inside the screen if the resolution changes. It does not move in combat, and it never appears in the middle of a fight (it waits for the end). The pin (**Keep the tracker visible**) keeps it on screen when you close the profession window, to gather the materials; when it is on, the pin has a filled round background. The **lock** beside the pin fixes the tracker's place: closed, the tracker stays where it is and its top does not drag; open (the default), you can move it. The cross hides it until you close the profession window and open one again. Long lines wrap inside the tracker, and *Missing to the shopping list* and *Open in Accord* are one under the other (in a language where one is too long, only its icon shows: point at it for the name).

### Gathering, fishing and Forever skills

> **New in `v0.17.0`**. Nothing of it has been checked in the real game yet.

Pick **Mining**, **Herbalism**, **Skinning**, **Fishing**, **Lockpicking**, **Camping** or **Merchant's Favor** in the same menu. Above the table, three lines say the **band** of your level, what it holds **now** and what comes **next**. Places are **zone names** only, in your game's language.

- **Mining** and **Herbalism**: one row per ore or herb with the node that gives it, the level it **needs**, its colour for you (from the level it needs: orange, yellow from +25, green from +50, grey from +100) and where it is most common. Accord has no list of node levels: it **learns them as you play**. Point at a node, try one that is too hard, or gather it. Until then the row says **not seen yet**; a node you only gathered says **<= your level**. On the Mining page, open the smelting window to see the best recipe to smelt now.
- **Skinning**: up to which creature level you can skin, and where creatures of each level are.
- **Fishing**: the zones with the skill they start at, the ones you can fish in on top, your chance of a catch (gear and buffs counted) and the fish used in cooking.
- **Lockpicking**: the locked boxes your characters have seen (bags, bank, mail, loot), with the level their tooltip asks.
- **Camping** and **Merchant's Favor** (shown when your character has them): your level, the game's description and **What raised it for you**: what you cast, which window was open and where you were just before each rise, as Accord saw it on this computer. If the page does not appear in your game's language, send `/accord debug`.

What is learned stays **on this computer** and is never sent.

## Buy and sell board

> **New in `v0.13.0`**. Nothing of it has been checked in the real game.

In the **Market** view, *Board* in its **Show** menu holds the guild's *WTS* (selling) and *WTB* (buying) posts. **New post** asks whether you sell or buy, the item (a pasted link, its number, or the name of an item your game already knows), how many, for how many days (3 unless you say otherwise, 7 at most), a price in your own words and a note. You can have at most 10 open posts, and **the whole guild sees them**. A post cannot be edited: to change the price, withdraw it and post again. It disappears by itself when its days are over.

If a post interests you, press **Deal**: the author sees your name (**Whisper** opens the chat box if you want to talk). Then you meet and trade **in the game, by hand**. When it is done, both confirm: the author picks you and presses **Deal done with ...**, you press **Deal done**. The deal is **closed only with both confirmations**; with one, the post stays open for everybody and says who is missing. Until the other one confirms you can **Take back** your confirmation or say **Not interested**. A closed deal stays visible for 7 days. Every step asks for a second click (**Confirm**).

**Accord never trades or moves gold or items**: prices are what the author wrote, so check the trade window. The chips show *Selling*, *Buying* or all, and **Only what I can help with** keeps the items people look for that you own, and the items on sale that are in your wishlist or shopping list. **Hide posts** hides a person's posts on your computer only; *Settings* shows them again. There are no ratings of players and no moderation by officers.

From `v0.15.0` a notice (chat line and on-screen box) tells you when somebody wants your post, when the other side confirms the deal and when your post expires, once each; the switches are in [[Settings|Settings]].

## Guild auctions

> **New in `v0.15.0`**. Nothing of it has been checked in the real game.

The board has a fourth chip, **Auctions**. **New auction** lists the items in your bags that are **not bound** (a bound item cannot be put up, and Accord never sells raid loot for gold: no GDKP), and asks how many, for how many hours (24 unless you say otherwise, from 1 to 72), the start and the minimum raise in whole gold, and a note. You can have at most 3 running auctions, and **the whole guild sees them**. Nobody runs the auction: you do not need to be online while it runs, and every member's addon works out the same winner from the same bids.

To bid, click an auction: the amount is already filled in with the best bid plus the minimum raise; press **Bid** and **Confirm**. Under the question, a line says how much gold **this character** carries; it turns to the warning colour when your bid is higher, but you can still bid (gold on your other characters is not counted). A bid is a promise: it can only go up, never down or back. The **highest bid wins**; with the same amount, the earlier one; with the same second, the character listed first by its game ID. The time of a bid is the realm's clock, and a bid that claims to be older than it is counts from when it arrived, so nobody wins by faking the time. In the **last 5 minutes after the end** the auction says *Closing* and still takes the bids that were on their way; then the winner is fixed. If you were offline when your auction ended, Accord first collects the bids made while you were away and only then shows the winner, so you see the highest bid and not the one you knew when you logged out. You cannot bid on your own auctions or those of your alts, and there is no extension in the last minutes and no automatic bidding.

When it ends, the seller sees the winner and presses **Sold to ...** (or **Not sold**, for example when the winner never pays); from then on everybody sees the seller's winner. After **Not sold**, the seller can still sell to the winner or, with a second **Sold to ...** button, to the **next bidder**, at that member's own bid (never an alt of the winner). It asks you to **Confirm** with the name and the price. If that member does not pay either, press **Not sold** again for the one after them. The next bidder gets the same notice as a winner and confirms with **Deal done** like one. Members with an older version of Accord see it as an ordinary sale. You pay and hand over **in the game, by hand**; then the winner presses **Deal done**. The deal is **closed only with both**, as for the posts of the board. An auction without bids can be withdrawn while it runs. You get one notice when somebody bids on your auction (one per auction until you read it, showing the best bid), when somebody bids more than you, when you win, and when your auction ends, and the Action Center keeps a row for the seller and the winner until the deal is closed. **Accord never moves gold or items**: bids are promises.

## If something is missing

- **The list of a member is not there**: the game does not always give recipe lists, and a member's addon shares theirs only after they open the profession window with Azeroth Accord. The panel says so, and asks for the list by itself while somebody who has it is online.
- **A recipe shows as "Recipe 1234"**: the game has not given its name yet; it appears in a moment.
- **"Who can craft" finds nobody**: it searches the members whose list is known. Ask the members to open their profession window with Azeroth Accord, then search again.

See also the [[FAQ]].
