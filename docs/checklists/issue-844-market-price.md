# Issue #844: the auction price in the Market, in the game

The rows of the Market that name an item show your own auction price of one piece ([SPEC-17 §8](../specs/SPEC-17-guild-economy.md#8-demand-wishes-and-board-what-is-seen-alongside), [SPEC-10 Q446–Q448](../specs/SPEC-10-risks-open-questions.md)): a column on your wishlist and on *Demand*, the tooltip on the guild's wishes, the board and the auctions.

**You need:** your own character, an auction house nearby, and a wish of your own. Rows 7–9 need a wish, a post and an auction of a guildmate. It is not released: install the copy of the repository first. Take notes of what you see that is not written here.

| | Do | Look at |
|---|---|---|
| 1 | Before any price (a character of a realm or faction never scanned): *Economy → Market → Wishlist*, then *Demand* | one line *Scan the auction house to see prices*, beside *My wishlist* and under the top line of *Demand*; the text of an empty list is still there |
| 2 | Add a wish for something sold at the auction house | the *Price* column is there, empty |
| 3 | Open the auction house and press the side tab *Scan auction house*, with the wishlist open | when the scan ends the price appears by itself, and the line of row 1 goes away |
| 4 | Point at that row | the tooltip says *Auction price: … each (seen … ago)* |
| 5 | Add a wish for something nobody sells | the cell is empty, not 0 |
| 6 | Make the window as small as you can | the item names can still be read; then try with the names beside the rail's icons, and with the largest interface size |
| 7 | Point at a guildmate's wish | the tooltip has the price under the rest |
| 8 | Point at a post of the board that has a price of its own | both: what the author wrote, and under it *Auction price*; no colour or word says which is dear |
| 9 | Point at an auction between members | the price of **one** piece, also when the lot has more |
| 10 | *Demand* with an open craft order | *Price* column; the tooltip adds *All N needed: ~… at auction prices* |
| 11 | Italian, German and Russian | the column title and the price are not cut |
