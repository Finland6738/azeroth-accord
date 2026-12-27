# M37 — Observers

> **Asked by the owner on 2026-12-27:** know how many players saw each minute played together and each deposit in the guild bank.

**Goal:** the numbers the guild shares say how many players saw what they are made of.

**Exit criterion:** the owner read the counts of `/accord debug` in the real guild.

The counts of a real guild were read on 2026-12-27; the owner chose to go on.

## Release

No version of its own: M37.1 to M37.4 went out with `v1.0.3` (2026-12-27).

`BankLog.CONFIRM_FROM` (`AzerothAccord/Data/BankLog.lua`) is the day of that release, 2026-12-27 at 00:00 UTC, and does not
change any more. The test that names the date is in `Tests/test_bank_log.lua`.

Open after the release: read the counts of `/accord debug` again, on the data of the new engine, after some evenings of play.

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
- Done (2026-12-27). At this step the social index, `Store:MergeMax`, the group time of the security score and *Played with* still work out the highest value by themselves: they were not touched, and a test compares them with the new function on the same records. Offline, on an invented guild of 100 with two raid days a week (3,100 records, 217,000 pair entries), the count takes about 0.1 s in one go, and in steps at most 5 ms a frame; `/accord debug` does not count in combat. Not tried in the game.

### M37.2 — Time together counts what a second account confirms
- Branch: `step/m37-2-minutes`. Size: medium.
- Depends on: M37.1.
- Spec: [SPEC-33](../specs/SPEC-33-minutes-that-count.md), [ADR 0059](../adr/0059-time-together-counts-what-a-second-account-confirms.md).
- Scope: one function (`CoPlay.Counted`) gives the minutes to the social index (and so the group map, the mentors and *someone new*), to *Played with*, to `CoPlay:Merged` and to the group time of the security score; `Store:MergeMax` is removed; a change of the addon census works the results out again; the demo has two observers for each group. No new data, message or text.
- Done when: [x] every case of SPEC-33 §3 is a test; [x] every reader gives the same minutes; [x] the examples of SPEC-07 §3.2 are unchanged and the profiles of SPEC-26 were checked.
- Tests: `Tests/test_coplay.lua`, `Tests/test_store.lua`.
- Docs: SPEC-33, ADR 0059, SPEC-07, SPEC-26, the wiki pages *Likes and social index*, *Personal* and *Guild security*, `CHANGELOG.md`.
- Real client: the index of a real guild before and after.
- Done (2026-12-27). Not tried in the game.

### M37.3 — Deposits in the guild bank
- Branch: `step/m37-3-deposits`. Size: medium.
- Depends on: M37.1.
- Spec: [SPEC-33 §6](../specs/SPEC-33-minutes-that-count.md#6-deposits-in-the-guild-bank), [ADR 0060](../adr/0060-a-bank-deposit-counts-when-two-accounts-or-an-officer-saw-it.md).
- Scope: a deposit counts in the donations and in the goals when two accounts saw it, or an officer; what waits is given apart by the same functions; deposits before the fixed day count as before; the hints to officers say when only one player saw the entry; the demo has two readers of the open logs. No new data, message or text.
- Done when: [x] every case of SPEC-33 §6 is a test; [x] one deposit that one player saw moves neither the donations nor a goal; [x] a goal reached or ended before the fixed day does not go back.
- Tests: `Tests/test_bank_log.lua`, `Tests/test_goals.lua`, `Tests/test_bank_inbox.lua`, `Tests/test_demo.lua`.
- Docs: SPEC-33, ADR 0060, SPEC-07, SPEC-08, SPEC-17, SPEC-10 Q450 and Q451, the wiki page *Guild bank*, `CHANGELOG.md`.
- Real client: the donations and the goals of a real guild before and after, as a member and as an officer.
- Done (2026-12-27). Not tried in the game.

### M37.4 — Texts and manual
- Branch: `step/m37-4-texts`. Size: medium.
- Depends on: M37.2, M37.3.
- Spec: [SPEC-33 §7](../specs/SPEC-33-minutes-that-count.md#7-what-the-pages-say).
- Scope: what the pages say about the minutes and the deposits, in the 25 languages, and the manual. No new data, message or rule.
- Done when: [x] what waits and what one player saw is shown where the numbers are, and nothing at zero; [x] a player whose deposits all wait is listed, with no place; [x] the texts that had become incomplete are corrected in the 25 tables; [x] the manual says what the pages show.
- Tests: `Tests/test_bank_log.lua`, `Tests/test_goals.lua`, `Tests/test_bank_inbox.lua`, `Tests/test_social_ui.lua`, `Tests/test_coplay.lua`, `Tests/test_locales.lua`.
- Docs: SPEC-33, SPEC-07, SPEC-08, SPEC-17, SPEC-10 Q452, the wiki pages *Guild bank*, *Likes and social index* and *Personal*, `CHANGELOG.md`.
- Real client: the pages with something that waits, as a member and as an officer; the long languages.
- Done (2026-12-27). Not tried in the game. **The milestone is closed**; the fixed day was set with `v1.0.3`.

