# Issue #516: the player's own line at a ready check, in the game

The module *Before the pull* ([SPEC-13 §12](../specs/SPEC-13-action-center-notices.md#12-the-pre-pull-check-516), [Personal](../wiki/Personal.md#before-the-pull)). **Nothing here has been tried in the game yet.** It is in `v0.31.0`, not in a published version: install the copy of the repository first.

**You need:** a raid group with at least 10 guild members (or half of a smaller raid), and the leader or an assistant who can start a ready check. For the ids of a flask and of food: one of each in your bags.

| | Do | Look at |
|---|---|---|
| 1 | Alone, or in a party of five, start a ready check (`/readycheck`) with a worn item below 25 % | **no line**: it is not a guild raid |
| 2 | In a raid of guild members (10 of them, or half of a small raid), all your gear above 25 %, no flask, start a ready check | **no line** (all is well; the absence of a flask is never said) |
| 3 | The same with one worn item below 25 % | one chat line starting `Accord:` *Before the pull: lowest durability NN%*, with the right number (the lowest one) |
| 4 | Do it **inside the raid instance**, and again in combat (a boss pull in a dummy fight is enough) | inside the instance the line comes out at once; in a fight it waits (and is not said after the check ended). A **bank notice** you cause meanwhile stays held in the instance as before |
| 5 | Break an item (or repair nothing and use a worn-out one) | *an item is broken* |
| 6 | `[verify on Forever]` Read the number of the same item in the game's character window and compare it with the line | the same percent: this confirms that `GetInventoryItemDurability` gives (current, maximum) |
| 7 | `[verify on Forever]` In the raid, before the pull, type `/run print(C_Secrets.ShouldAurasBeSecret())` | `false`: the buffs are readable before a pull. If `true`, the line ends with *flask and food: not readable now* and the flask part can never be seen in the raid |
| 8 | `[verify on Forever]` Drink a flask, then type `/run local a=C_UnitAuras.GetAuraDataByIndex("player",1,"HELPFUL") print(a and a.spellId, a and a.name)` (change the `1` until the flask shows) | the **spell id** of the flask. If it is one of 17626 to 17629, a ready check with less than 10 minutes left says *flask ends in N min*; with more time, nothing |
| 9 | `[verify on Forever]` Eat food that gives a buff and read its id the same way | send me the id: `PrePull.FOODS` is empty until then. With the ids of every flask and food of the game (Q332) *no flask* / *no food* can be said |
| 10 | Open *Actions → Notices* after the ready check | the line is there; after `/reload` it is gone (never kept) |
| 11 | `/accord debug` → *Pre-pull* | counts only (ready checks, in a guild raid, told, silent, not readable), no value of your character |
| 12 | `/console scriptErrors 1`, then repeat step 3 | no error |
