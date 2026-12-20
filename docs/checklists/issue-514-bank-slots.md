# Issue #514: free bank slots and the age of the mail, in the game

Two columns of *Personal, My characters* ([SPEC-23 §2.1](../specs/SPEC-23-personal.md#21-the-my-characters-page-m192), [Personal](../wiki/Personal.md)). **Nothing on it has been tried in the game yet.** It is in `v0.31.0`, not in a published version: install the copy of the repository first.

**You need:** your own account with two characters; one of them has opened its bank and its mailbox at least once.

| | Do | Look at |
|---|---|---|
| 1 | Log in with a character that never opened its bank. Open `/accord`, **Personal**, **My characters** | its *Bank* and *Mail* cells say *Never read* (not 0) |
| 2 | Open the bank with it, close it, look at the page again | *Bank* shows `free/all` of **its own bank**; compare with the game's bank window `[verify on Forever]`: the number of slots, and whether the account bank is left out |
| 3 | Open the mailbox with it, close it | *Mail* says "now" (or a few minutes) |
| 4 | Move an item into or out of the bank, close it | the free slots change by the same amount |
| 5 | Log in with the other character and look at the first one's row | its values stay, with their age growing; after 7 days they take the warning colour |
| 6 | Hover the row | the tooltip still gives the age of the bank and the mail with what to do |
| 7 | A character that bought a new bank tab: open the bank | the total slots rise by the tab's size `[verify on Forever]` |

Say if the bank's total is 0 or the number of tabs is wrong: the reading uses the same containers as the item count (tabs 6-14, otherwise container -2).
