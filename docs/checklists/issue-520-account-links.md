# Issue #520: the officers' account links to check, in the game

The page *Officers → Account links* ([SPEC-05 §7](../specs/SPEC-05-roster-alts-contacts.md#7-account-links-to-check-520), [Guild security](../wiki/Guild-Security.md#account-links-to-check)). **Nothing here has been tried in the game yet.** It is in `v0.31.0`, not in a published version: install the copy of the repository first.

**You need:** an officer (or the Guild Master) character, a guild where most members have Accord, and, for steps 3 to 5, two characters that you can make list each other, or not, with a friend or another account.

| | Do | Look at |
|---|---|---|
| 1 | As an officer open `/accord`, **Officers**, and look at the menu | the page **Account links** (chain icon) after *Security*; `/accord officers:accounts` opens it |
| 2 | As an ordinary member open the same menu | **no such page**; `/accord officers:accounts` is an unknown command |
| 3 | With every alt of every player confirmed by both characters | the empty text *Nothing to check: every link rests on lists that confirm each other.* (a real guild usually has a few rows, see below) |
| 4 | Look at the rows of a real guild, one by one | each row names real characters and says in words what to look at; **no BattleTag, no code, no `Player-…`** in a cell or a tooltip |
| 5 | A player with an old Accord (before `v0.16`) next to a new one with the same BattleTag | a row *Same BattleTag only* listing the two parts of the player's characters, separated by ` / ` |
| 6 | A player who reinstalled the addon or plays on two computers | maybe a row *Two account keys* with *2 different account keys* |
| 7 | A character that lists another which has the addon but does not list it back | a row *One-way link*; the two stay in two groups in the roster (nothing was merged) |
| 8 | Click a row; right click a row | a left click opens the member card of its first character; the right click shows the usual menu; **no button with words** on the row |
| 9 | Hover a row | the tooltip repeats the fact and ends *A thing to check, not an accusation* |
| 10 | The chips and the search box of the Officers tab | the chips keep one kind; the search finds a row by the name of any character on it |
| 11 | `[verify on Forever]` Compare the rows with what you know of your guild | a row is a real doubt, not noise (a guild with many players on the old protocol shows many *One-way link* rows: tell me if that is too many) |
| 12 | `/console scriptErrors 1`, open and close the page, change the roster | no error; the roster and the groups are the same as before opening it |
