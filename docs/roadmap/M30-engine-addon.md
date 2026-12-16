# M30 — New sync engine: the addon on top of it

**Goal:** every page and module of Accord works on the new engine, without being rewritten, and says clearly what is in conflict, waiting or missing. The plan and its common rules are in [M26](M26-engine-foundations.md).

**Exit criterion:** the list *must still pass* of M26.2 is green on the new engine; no function is lost; time per frame, memory and file are not worse than today's.

## M30.1 — The same calls as today
- Branch: `step/m30-1-facade`
- Depends on: M29.6
- Scope: `Store:Put`, `Get`, `Records`, `Count` and the event `STORE_CHANGED` answered by the new engine, chosen by one switch of development. The event says what changed, and its listeners run in slices.
- Done when:
  - [x] The facade answers every module with no change in the modules, and their tests run on it (`AZACCORD_ENGINE=1`, 89 files). Every failure that came from the facade is corrected, with a test.
  - [ ] The same tests are green with both engines. On 2026-12-15 50 of the 89 files are (in `test_accounts` and `test_bingo` one test each was left out: they simulate six and 45 days), and 39 are not. The others are red for the rule of one set (M30.2, M30.3), for a function that still empties or reads only today's tables (M30.3, M30.5), or because the test looks at today's protocol. This box is closed with those steps.
- Found for M30.2: today the raid's sets travel inside an instance (`Sync.INSTANCE_SETS`), and the engine was silent there. Done in M30.2 as today ([SPEC-29 §6.6](../specs/SPEC-29-sync-engine.md#66-inside-an-instance-m302)).
- Not measured in the game: how long the modules wait for the guild's data at a login, and the memory ([SPEC-29 §6.5, §7.1](../specs/SPEC-29-sync-engine.md)).
- Tests: `test_store` and the modules' tests with the switch on.
- Suggested: Opus, high.

## M30.2 — Members' sets
- Branch: `step/m30-2-member-sets`
- Depends on: M30.1
- Scope: the sets every member sees, in the order of M26.2: accounts, contacts and recipes; co-play, activity and quests; calendar, season and availability; orders, board and auctions; handbook, news, polls and community.
- Done when:
  - [x] Each set has its row of M26.2 in the code, its rules and its tests green. On 2026-12-15 the 23 test files of this step are green on both engines. What had to be written again in them, and why, is in [annex B](../specs/SPEC-29-tests-of-m25.md#the-tests-of-the-modules-that-were-written-again-m302).
- Done with it: the raid's sets inside an instance, as today ([SPEC-29 §6.6](../specs/SPEC-29-sync-engine.md#66-inside-an-instance-m302)).
- Left to others: the numbers of versions that the modules save (M31.1; since 2026-12-15 nothing is translated, [SPEC-29 §11.4](../specs/SPEC-29-sync-engine.md#114-what-this-computer-remembers-of-the-old-data)); a conflict of the handbook that came in while the client was still opening the guild's file is in `State`, and nobody is told of it until the page shows it (M30.4).
- Suggested: Opus, high. It may be shipped in more than one pull request.

## M30.3 — Officers' sets, likes and votes
- Branch: `step/m30-3-officer-sets`
- Depends on: M30.2
- Scope: timeline, notes, absences, trials, security, applications; bank requests with their fixed steps and the four-eyes rule; likes and polls, anonymous as today, signed by the officer who counts them.
- Done when:
  - [x] The same totals on every client; nobody can tell who voted; nothing of the officers reaches a member. On 2026-12-15 the 10 test files of this step are green on both engines, and `Tests/test_engine_officers.lua` shows the three sentences between whole clients. What had to be written again, and why, is in [annex B](../specs/SPEC-29-tests-of-m25.md#the-officers-sets-m303).
- Done with it: what a demoted officer's computer deletes (OFF-10), the officers' channel seen to work before anything leaves (OFF-07), the group finder's messages and questions ([SPEC-29 §9.3, §10.4](../specs/SPEC-29-sync-engine.md)).
- Left: the messages between two players stay on `Net/Transport.lua`; an officer fetches every copy of a security week ([annex A §4](../specs/SPEC-29-data-sets.md#4-study-secwatch)); how the lines of §12.5 are counted (decided on 2026-12-15: 12,000 with everything counted, [SPEC-29 §7.2](../specs/SPEC-29-sync-engine.md#72-simpler-measured)).
- Tests: the modules' tests, `test_likes`, `test_polls`, `test_bank_requests`.
- Suggested: Opus, high.

## M30.4 — What the player sees
- Branch: `step/m30-4-states`
- Depends on: M30.3
- Scope: in the pages: *two versions, choose*, *waiting for an officer*, *a newer version is missing*, *only on this computer* (*old and unsigned* is no state any more: the guild starts from zero, owner 2026-12-15); for officers the list *to review*; the notice of an unknown key on one's own character. The page where an officer pastes the key of `tools/officer-key.html`, with the words that say what to paste and where (from M28.3). The **sending of a revocation**, which no code does yet (decided in M29.4, [SPEC-29 §10.3](../specs/SPEC-29-sync-engine.md#103-keys)): the message `REVOKE` from the player's own click, and the record `_revoke` of the officers' clients that heard it. No new switch for the player (ADR 0031).
- Done when:
  - [x] An officer settles a conflict in two clicks and sees both texts; every text in the nine languages; icons from `ui-icons.md`. On 2026-12-15 `test_engine_states`, `test_engine_revoke` and `test_engine_keypage` show it between whole clients, and that with the engine off nothing of it is there.
- Done with it: a default page of the handbook that was deleted does not come back (a function that would have been lost), readable revision numbers, a conflict that came in at the login; the limit of four keys, which locked out who lost the saved file four times; an officer's change needs the officer key, as [SPEC-29 §10.3](../specs/SPEC-29-sync-engine.md#103-keys) asks and nothing enforced.
- Left to M30.6: `test_builds_overview` and `test_stats`, one test each, red on the new engine (small numbers as `rev`).
- Docs: wiki pages on conflicts and keys, mockup images.
- Real client: the look of each state.
- Suggested: Opus, high.

## M30.5 — Backup, settings, diagnostics
- Branch: `step/m30-5-around`
- Depends on: M30.3
- Scope: the personal backup on the new data, without the private key; sizes and *What I share*; `/accord debug` with the state of the guild, lists, waits, refusals by reason and the slowest steps, with no names.
- Done when:
  - [x] A backup of today's addon still opens; one of a year ago brings no deleted record back and no older version over a newer one; the text never holds the private key nor the officers' data (`Tests/test_engine_backup.lua`, SPEC-29 §10.3). On 2026-12-15 the four red files of M30.3, `test_backup`, `test_settings`, `test_hardening` and `test_wishlist`, are green on both engines; what had to be written again in them, and why, is in [annex B](../specs/SPEC-29-tests-of-m25.md#the-personal-backup-the-sizes-the-report-m305).
- Done with it: *Clear guild data* empties the engine's file of that guild and starts the node again; **the own key stays** (decided here, SPEC-29 §10.3); the sizes and *What I share* say the file's real numbers; `/accord debug` has a section *New sync engine* (SPEC-29 §12.4), and the refusals by set are counted again.
- Tests: `test_backup`, `test_report`, `test_settings`, `test_hardening`, `test_wishlist`, `test_engine_backup`, `test_engine_clear`, `test_engine_debug`.
- Suggested: Sonnet, high.

## M30.6 — The whole suite and approval
- Branch: `docs/m30-6-report`
- Depends on: M30.4, M30.5
- Scope: every test with the new engine, one process for each file; the comparison of time, memory, file and traffic.
- Done when:
  - [ ] *Must still pass* is green; each rewritten test has its reason; the owner has seen the pages and approves M31. On 2026-12-16 every test file ran on the engine, five defects were corrected and each rewritten test has its reason ([annex C](../specs/SPEC-29-m30-report.md)). Open: two limits of traffic (and so two tests that are not green), and the owner's word. What to look at in the game is one list, [`docs/checklists/M30.md`](../checklists/M30.md).
- Suggested: Sonnet, high.
