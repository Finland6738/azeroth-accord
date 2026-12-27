# M37 — Observers

> **Asked by the owner on 2026-12-27:** know how many players saw each minute played together and each deposit in the guild bank.

**Goal:** the numbers the guild shares say how many players saw what they are made of.

**Exit criterion:** the owner read the counts of `/accord debug` in the real guild.

The later steps are written when the counts are known.

## Release

No version of its own for M37.1: it goes out with the next one.

## Steps

### M37.1 — Count who saw each minute and each deposit
- Branch: `step/m37-1-observers`. Size: small.
- Depends on: nothing.
- Spec: [SPEC-07 §3.5](../specs/SPEC-07-reputation-social.md#35-how-many-players-saw-each-minute-and-each-deposit-m371).
- Scope: one pure function in `Data/CoPlay.lua` that gives, for each day and pair, the highest value, what a second account saw and the rest; the same count for the deposits of the bank logs; new lines in `/accord debug`, numbers only, computed only when the report is asked for. No number, text or page of the interface changes, no message and no data set.
- Done when: [x] the function answers the same in every order of the records and runs in steps; [x] `/accord debug` shows the minutes and the deposits of the last 30 days; [x] the social index, *Played with* and the group time of the security score are unchanged.
- Tests: `Tests/test_coplay.lua`, `Tests/test_bank_log.lua`.
- Docs: SPEC-07 §3.5, `CHANGELOG.md`.
- Real client: the counts of a real guild and the time they take there.
- Done (2026-12-27). The social index, `Store:MergeMax`, the group time of the security score and *Played with* still work out the highest value by themselves: they were not touched, and a test compares them with the new function on the same records. Offline, on an invented guild of 100 with two raid days a week (3,100 records, 217,000 pair entries), the count takes about 0.1 s in one go, and in steps at most 5 ms a frame; `/accord debug` does not count in combat. Not tried in the game.
