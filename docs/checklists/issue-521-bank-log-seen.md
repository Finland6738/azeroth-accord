# Issue #521: who saw a bank log entry, in the game

The **Log** of the Bank has a last column with an **eye** icon: how many guildmates' addons saw each entry ([SPEC-08 §8](../specs/SPEC-08-guild-bank.md#8-logs-donations-and-money-databankloglua-uibankloglua-m54), [Guild bank](../wiki/Guild-Bank.md#logs-donations-and-money)). **None of it has been tried in the game yet.**

**You need:** part 1 needs your own account, alone. Parts 2 and 3 need **a guildmate with the addon** who opens the guild vault too (marked **M**), and the log must hold entries: both of you open the vault once. It is in `v1.0.0`, not in a published version: install the copy of the repository first. Nothing new is sent: it works with the sync of `v0.30.0` and with the new engine.

## 1. Alone

| | Do | Look at |
|---|---|---|
| 1 | Open the guild vault, wait for the tabs to be read, close it. `/accord bank`, mode **Log** | the table has a last, narrow column headed by an **eye** (no word); every row has a number, **1** (you are the only one who read it) |
| 2 | Point at the eye | a tooltip *Seen by*, and what the column means |
| 3 | Point at a row | *Seen by 1 guildmate(s)*, your own name under it, and *One is normal for a recent entry or a tab that few ranks can read.* |
| 4 | Click the eye | the rows sort by the number (a second click reverses); no row is hidden |
| 5 | Search for a name | the column stays and the numbers do not change |

## 2. With a guildmate (M)

| | Do | Look at |
|---|---|---|
| 1 | **M** opens the vault; wait for the log to reach you (a minute, or `/accord debug` shows the bank records) | the entries both of you read have **2**; the ones only one of you read stay **1** |
| 2 | Point at a row with 2 | *Seen by 2 guildmate(s)*, your name and theirs, in alphabetical order |
| 3 | The numbers of 2 or more are muted, the 1 is in the plain colour | the single one stands out without a colour of alarm, and no text accuses anybody |
| 4 | **M** logs in with a second character and opens the vault again | the number does not grow for the same player: it counts players, not characters |

## 3. A tab that few ranks read (M, of another rank)

| | Do | Look at |
|---|---|---|
| 1 | **M** has a rank that cannot read a tab you can read; both open the vault | in the Log you see that tab's entries with the witnesses of the ranks that can read it, **M**'s view of the same tab has none of them |
| 2 | Look at the **Money** log rows | everybody reads the money log: the numbers are the highest here |

Note what you see that is not in the *Look at* column, with the theme and the size of the window.
