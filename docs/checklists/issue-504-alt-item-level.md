# Issue #504: the item level of every character in My characters, in the game

A new *iLvl* column in *Personal, My characters* ([SPEC-23 §6.3](../specs/SPEC-23-personal.md), [Personal](../wiki/Personal.md)). **Nothing on it has been tried in the game yet.** It is in `v0.31.0`, not in a published version: install the copy of the repository first.

**You need:** your own account with two characters, one of them outside the guild if you can.

| | Do | Look at |
|---|---|---|
| 1 | Log in with the first character, wait 15 seconds, open `/accord`, **Personal**, **My characters** | its *iLvl* shows the same number as the game's character sheet `[verify on Forever]`: the second value of `GetAverageItemLevel` is the worn one, and it is not 0 ten seconds after login |
| 2 | The other character's row | *Never read* (grey), not 0 |
| 3 | Log in with the second character (outside the guild, or leave the guild), wait 15 seconds, open the page | its number shows even without a guild; the first character keeps its own with its age |
| 4 | Change a piece of equipment, wait 3 seconds | the number moves (`PLAYER_EQUIPMENT_CHANGED` and `PLAYER_AVG_ITEM_LEVEL_UPDATE` arrive on Forever `[verify]`) |
| 5 | Hover the row | the tooltip lists *Item level* with its age |
| 6 | With a guildmate **(M)**: look at your member card from their side | the item level is still there, same value as before this change (the guild's field was not touched) |
