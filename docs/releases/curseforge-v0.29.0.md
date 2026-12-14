# Azeroth Accord 0.29.0

Nothing changes for you in this version. It adds more hidden pieces of the new sync engine, which is still switched off.

## Important

- **Every guild member must be on version 0.25.0 or later.** Versions 0.25, 0.27, 0.28 and 0.29 work with each other. They exchange no data with version 0.24 or older.
- **Restart the game** after updating: new files were added.
- If you already have version 0.27.0 or 0.28.0, there is no hurry to update.

## Under the hood

- We are building a **new sync engine**: more reliable when players are offline, with signed data. This version adds how clients find out what they are missing and get it from any guildmate who has it, also after a reload, a crash or a lost message. **It is not active yet.** The whole guild will move to it together, in a later version.

## Not yet verified in game

- This version was tested with our offline tests, **not yet in a real game session**.
- If something looks wrong, `/accord debug` shows what Accord is doing. Please report problems on the project's GitHub page.
