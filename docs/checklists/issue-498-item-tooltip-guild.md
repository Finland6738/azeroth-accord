# Issue #498: who in the guild crafts an item and who wants it, in the game

The *Guild crafters*, *Guild wants it* and *Guild needs* lines of the item tooltip ([SPEC-23 §2.3.1](../specs/SPEC-23-personal.md), [Personal](../wiki/Personal.md)). **Nothing here has been tried in the game yet.** It is in `v0.31.0`, not in a published version: install the copy of the repository first.

**You need:** a guild with at least one other member who has the addon and has opened a profession window, and ideally one who put an item on their wishlist.

| | Do | Look at |
|---|---|---|
| 1 | Open your profession window once (it fills the materials cache), then hover an item a guildmate can craft (a potion, a bar) in your bag, the chat or the auction house | **Guild crafters** with up to 3 names, online first, then *+N*; your own characters are not listed |
| 2 | Hover an item nobody makes, wants or needs | no Accord guild line; the game's own lines are untouched |
| 3 | Ask a guildmate to put an item on their wishlist (Market, Wishlist), then hover it | **Guild wants it** with their name; your own wish does not show |
| 4 | Hover the same item twenty times, move the mouse fast over a bag full of items | no slowdown; `/accord debug` → *Item guild*: *build(s)* stays far below *lookup(s)* |
| 5 | Enter combat (a training dummy) and hover an item you did not hover before | **no Accord guild line**, no error, no lag; one you hovered before still shows |
| 6 | Inside a dungeon, hover items | the same: only what was already worked out |
| 7 | `[verify on Forever]` | `TooltipDataProcessor` exists (`/run print(TooltipDataProcessor ~= nil)`); `/accord debug` → *Item search* says `tooltip hook processor` or `script`: with `script` check that the lines appear on the chat link tooltip too |
| 8 | `[verify on Forever]` | no *action blocked by an addon* message and no error from Azeroth Accord after hovering items in combat (`/console scriptErrors 1`) |
| 9 | `[verify on Forever]` | a recipe whose result item the game has not given shows no crafter yet: open that profession once and hover again (the lookup is dropped when the materials change) |
