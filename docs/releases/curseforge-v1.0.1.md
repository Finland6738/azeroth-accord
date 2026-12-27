# Azeroth Accord 1.0.1

A small release for 1.0. It takes the name of your WoW account out of error reports, deletes the likes of players who left the guild, and shows auction prices in the Market.

## Important

- **Versions 1.0.0 and 1.0.1 work together.** Nothing starts again, and your guild does not have to update on the same day.
- **Restart the game after the update.** There are new files, so a `/reload` is not enough.
- Coming from 0.30.0 or older? Read the notes of 1.0.0 first: the whole guild has to update together.

## Fixed

- **The name of your WoW account stays out of error reports.** The errors in the text of `/accord debug` could contain a file path with the account's name in it. If you posted such a report somewhere, look at it again.

## Changed

- **The reputation of players who left the guild is deleted.** When all the characters of a player are out of the guild, the likes they received, the time played together and their mentor offer go at once. A player who comes back starts from zero. The likes they gave to others stay.

## New

- **Auction prices in the Market.** Your wishlist and *Demand* have a *Price* column with what one piece costs at the auction house. On the guild's wishes, the board and the auctions between members the price is in the tooltip. It is your own price, from your scan or from what you looked at, with its age. It is only a hint, and it is never sent to anybody.

## Not yet verified in game

- This version was tested with our offline tests, **not yet in a real game session**.
- If something looks wrong, `/accord debug` shows what Accord is doing. Please report problems on the project's GitHub page.
