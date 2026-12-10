# Azeroth Accord 0.25.2

A fix release for the new sync system introduced in 0.25. It makes syncing more reliable, brings back the notices about what happened while you were offline, and removes some causes of stutter.

## Important

- **Every guild member must be on version 0.25.x.** Version 0.25 does not exchange any data with version 0.24 or older.
- Versions 0.25.0, 0.25.1 and 0.25.2 work with each other, but we recommend that everyone updates to 0.25.2.
- Coming from 0.25.0 or 0.25.1, a `/reload` is enough. Coming from 0.24 or older, **restart the game**.

## Notices and offline updates

- **Craft orders, auctions, the announcement board and guild goals are loaded at login again.** You are told again about what happened while you were away: a new order for you, an auction where you were outbid or that you won, an answer on the board, a goal reached. The Action Center and the login summary show them too.

## Syncing

- **A guildmate who passes on other members' data is no longer muted by mistake.** This could happen for 10 minutes, during which their likes, groups, rallies and requests were ignored.
- **One member can no longer block an update for the whole guild.** In some cases, data that nobody could confirm stopped everybody else from asking for it.
- **Large requests are no longer stuck** (large guilds). A request that was too big was never sent. It is now split into smaller parts.
- **Changes you make during a raid or a long catch-up are no longer left unannounced.** Accord now announces them as soon as it can, for example when you leave the instance, even after a `/reload` or a logout inside it.
- **Updating from 0.24:** your changes that were still waiting to be sent are no longer thrown away at the first login.

## Performance

- **Fewer stutters while syncing.** Reading your data in the background is no longer restarted from scratch every time something new arrives.
- **Less work in a single frame** while data passed on by other members is checked.

## Polls

- **Poll results are no longer left incomplete.** If your game missed some votes, Accord now asks for them again.

## Not yet verified in game

- These fixes were tested with our offline tests and simulator, **not yet in a real game session**.
- If something looks wrong, `/accord debug` shows the sync status. Please report problems on the project's GitHub page.
