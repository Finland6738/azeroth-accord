# Azeroth Accord 0.27.0

A small release: fewer freezes when you craft, and more hidden pieces of a new sync engine. Version 0.26.0 was never published: its changes are here.

## Important

- **Every guild member must be on version 0.25.0 or later.** Versions 0.25 and 0.27 work with each other. They exchange no data with version 0.24 or older.
- **Restart the game** after updating: new files were added.

## Professions

- **Opening a profession or crafting no longer freezes the game for a moment.** Accord read the whole recipe list in one go at every change of the window. It now reads a little at a time.
- The profession tracker redraws once after a change, not once for each recipe.

## Likes

- **The guild's secret for the likes is safer.** Officers' addons keep a secret that stops a like from being given twice. A wrong answer of the game, or a login with a character that is not an officer, could delete it. It now goes only when the addon is sure that none of your characters is an officer.

## Under the hood

- We are building a **new sync engine**: more reliable when players are offline, with signed data. This version contains its rules, its signatures and the way it keeps data. **It is not active yet** and changes nothing for you. The whole guild will move to it together, in a later version.

## Not yet verified in game

- These changes were tested with our offline tests and simulator, **not yet in a real game session**.
- If something looks wrong, `/accord debug` shows what Accord is doing. Please report problems on the project's GitHub page.
