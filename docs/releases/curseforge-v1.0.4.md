# Azeroth Accord 1.0.4

A small release for 1.0. It brings back the progress of the auction house scan, corrects two pages, and makes the window simpler.

## Important

- **Versions 1.0.0 to 1.0.4 work together.** Nothing starts again, and your guild does not have to update on the same day.
- **Restart the game after the update**: a `/reload` is not enough.
- Coming from 0.30.0 or older? Read the notes of 1.0.0 first: the whole guild has to update together.

## Fixed

- **Auction house scan.** The scan showed nothing on screen while it was running. A small card now shows the wait for the server, the rows read, and how the scan ended. You can close the card and the scan goes on.
- **What I share** (in the settings). The page could stay empty with a Lua error. Now a card that cannot be read says so, and all the others are shown.

## Changed

- **Schedule opens on all events.** Events in progress come first, then the ones to come, then the past ones. An event that has just ended no longer disappears from the list.
- **The Raid entry is hidden for now**, with the season roster. Nothing is deleted. While it is hidden, nobody can declare a spec for the season.
- **The Guild window button** is now an icon, with its name in the tooltip.

## Removed

- **Search all**, the search across the whole addon. The pages with a search field keep it.

## Not yet verified in game

- This version was tested with our offline tests, **not yet in a real game session**.
- If something worked in 1.0.3 and does not work here, please tell us on the project's GitHub page. `/accord debug` shows what Accord is doing.
