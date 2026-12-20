# Issue #517: the weekly raid grid, in the game

The *Raids* mode of *Personal, Progress* ([SPEC-23 §2.5.1](../specs/SPEC-23-personal.md), [Personal](../wiki/Personal.md)). **Nothing on it has been tried in the game yet.** It is in `v0.31.0`, not in a published version: install the copy of the repository first.

**You need:** your own account with two characters that have been saved to a raid at least once, and the weekly reset passing between two sessions (or a character you have not played since the last reset).

| | Do | Look at |
|---|---|---|
| 1 | Log in with a character saved in a raid, wait 10 seconds, open `/accord`, **Personal**, **Progress**, **Raids** | a row with the raid's name (with its difficulty), your column says **Saved n/m** with the right number of bosses; hover: when it resets |
| 2 | The other character's column | **Not read** (or *Never read*), not *Free*, because it was not read this week |
| 3 | Log in with the other character, wait 10 seconds | its column becomes **Saved** or **Free**; *Free* only if it really has no lockout (`/run RequestRaidInfo()` then the game's Raid Info window) |
| 4 | Next week after the reset, look at a character you did not play | **Not read**, and the tooltip says when it was last read |
| 5 | After the reset play the first character, do not kill anything | **Free**: the raid row stays (Accord remembers it) |
| 6 | `[verify on Forever]` | `C_DateAndTime.GetSecondsUntilWeeklyReset` answers (otherwise nothing is ever *Free*: write down `/run print(C_DateAndTime.GetSecondsUntilWeeklyReset())`); raids with a lockout shorter than a week (Q329) show *Not read* where you may already be free |
