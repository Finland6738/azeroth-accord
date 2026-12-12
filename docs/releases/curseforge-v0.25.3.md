# Azeroth Accord 0.25.3

A fix release for 0.25. It is about smoothness: fewer freezes, less memory, and a sync that no longer starts over for no reason.

## Important

- **Every guild member must be on version 0.25.x.** Version 0.25 does not exchange any data with version 0.24 or older.
- Versions 0.25.0, 0.25.1, 0.25.2 and 0.25.3 work with each other, but we recommend that everyone updates to 0.25.3.
- Coming from any 0.25 version, a `/reload` is enough. Coming from 0.24 or older, **restart the game**.

## Syncing

- **Accord no longer thinks you left your guild when the game gives no answer for a moment.** It used to restart everything at once, with a short freeze, and the sync started over. It now checks again for about 13 seconds before it decides. Joining another guild is still noticed at once.

## Performance

- **Opening a page no longer rebuilds the whole member list in one go.** The list is refreshed little by little in the background.
- **The Action Center reads its data in small steps**, so it should no longer cause a small stutter.
- **Much less memory for officers.** The guild security page and the timeline now reuse what did not change in the member list.

## Bug reports

- **The `/accord debug` window shows the whole report again.** The last sections were missing from the text you copy.

## Not yet verified in game

- These fixes were tested with our offline tests and simulator, **not yet in a real game session**.
- If something looks wrong, `/accord debug` shows what Accord is doing. Please report problems on the project's GitHub page.
