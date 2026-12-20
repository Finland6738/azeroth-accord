# Issue #506: the account's summary in the icon's tooltip, in the game

The tooltip of the minimap icon, the broker display and the compartment entry, and the *Personal* line of the login summary ([SPEC-23 §2.12](../specs/SPEC-23-personal.md), [Personal](../wiki/Personal.md)). **Nothing on it has been tried in the game yet.** It is in `v0.31.0`, not in a published version: install the copy of the repository first.

**You need:** your own account with two characters that have played once with this version; one with a profession cooldown seen (transmute) or mail with items, if you can.

| | Do | Look at |
|---|---|---|
| 1 | Point at the minimap icon | under the usual lines: *Gold of your characters: …* and, if you have a week of history, its change *(+12g in a week)* |
| 2 | Add a task in **Personal, To-do** with today's date, point at the icon again | a line *1 reminder due* |
| 3 | Let a profession cooldown end (or one that is *Ready* on the Timers page) | *N cooldowns ready* |
| 4 | Have mail with items under 3 days from expiring on a character, open its mailbox | *Mail about to expire: 1 character* |
| 5 | Move the mouse on and off the icon quickly 20 times, then `/accord debug`, *My characters* | *summaries built* grows by 1 at most, not 20 |
| 6 | A character with nothing waiting and no gold | no extra line at all |
| 7 | Hide a character in **My characters** and point at the icon | its gold and its reminders are not counted |
| 8 | Log out and in again with a guildmate's change (someone joined) and something waiting | the card *Since your last session* has *N things wait in Personal* after the others; with no other change the card does not appear `[verify]` |
| 9 | The broker display of another addon (if you use one) | shows the same lines |
