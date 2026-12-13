# M27 — New sync engine: the data

**Goal:** versions, signed lists, deletions and conflicts work and are proven, with no network and no game. The plan and its common rules are in [M26](M26-engine-foundations.md).

**Exit criterion:** 20,000 random histories with crashes, copied computers, old backups, lost files and changes of rank: no data lost, nothing deleted comes back, every client agrees. An independent review that tried to break the rules found nothing open.

**What is already known:** a first version of the rules was wrong, and its own model did not see it; a review did. The corrected rules hold in 4,500 histories of a small model. The model is not the code.

## M27.1 — A version of a record
- Branch: `step/m27-1-revisions`
- Depends on: M26.5 (M26.6 is left for the end)
- Spec: [SPEC-29 §8.1](../specs/SPEC-29-sync-engine.md#81-a-revision)
- Scope: `Engine/Revision.lua`: the fields (set, id, author, writer, stamp, session, names of the versions it replaces, end day, kind, content), one canonical form, the fingerprint. A version never changes.
- Done when:
  - [x] The same bytes in Lua and in Python, and in clients of different languages.
  - [x] Wrong, huge or too deep content is refused with a reason and no error.
- Tests: new `Tests/test_engine_revision.lua`, with vectors in `Tests/fixtures/`.
- Suggested: Opus, high.

## M27.2 — The signed list
- Branch: `step/m27-2-seals`
- Depends on: M27.1, M26.5
- Scope: `Engine/Seal.lua`: one list for each writer and level, divided in pages of 16 entries at most on average, each page with its fingerprint; the sessions the writer knows; the signature. A record that ends does not change the list.
- Done when:
  - [x] One change touches one page. A list is rebuilt from its differences and recognised as right or wrong.
  - [x] Building and checking run in the executor, with a pause after each block of the hash and each page (the 1 ms of a step is for the real client: M26.6).
- Tests: new `Tests/test_engine_seal.lua`.
- Suggested: Opus, high.

## M27.3 — When a version is valid
- Branch: `step/m27-3-validity`
- Depends on: M27.2
- Scope: `Engine/Ledger.lua` (who is listed, allowed, current) and `Engine/Writer.lua` (what this computer writes and signs): the four rules (closed list, listed, authorised, current) and the rule for who signs: a writer leaves out only what **they** replaced. The random histories in the test suite, with a judge that knows what each computer really saw. Each rule is also switched off in a test, to prove that the judge notices.
- Done when:
  - [x] 300 histories at every run, 20,000 before the approval (M27.7): no violation.
  - [x] Every limit is reached by at least one history; a test that never reaches its limit fails (the 16 open lists, the names, the hard cases; the 200 names in `test_engine_revision`).
- Tests: new `Tests/test_engine_validity.lua`.
- Suggested: Opus, high.

## M27.4 — Deletions, end dates, grace
- Branch: `step/m27-4-deletions`
- Depends on: M27.3
- Scope: `Engine/Retention.lua`: a mark lives as long as something it names could come back; what replaces a version ends no earlier than it does; the content of replaced versions and the last list of each day are kept 14 days; sweeps in slices.
- Done when:
  - [x] Clients away for 30, 100 and 400 days and a backup of two years bring nothing back.
  - [x] A sweep of 25,000 records stops after every 20 (the 1 ms of a step is for the real client: M26.6). A permanent mark is under 260 bytes on disk, its entry in the list included: a thousand of them about 250 KB, not the 110 KB first estimated. The histories found a real loss: a gap may be given up only after 400 days, not 30.
- Tests: new `Tests/test_engine_deletions.lua`.
- Suggested: Opus, high.

## M27.5 — Two versions at the same time
- Branch: `step/m27-5-conflicts`
- Depends on: M27.3
- Scope: the five policies of M26.2 (own, append, union, steps, review). In a *review* set both versions stay until a third names them.
- Done when:
  - [x] Every order of arrival gives the same view on every client, and no change to a *review* set disappears (`Engine/Policy.lua`, `Tests/test_engine_policies.lua`).
- Tests: new `Tests/test_engine_policies.lua`.
- Suggested: Opus, high.

## M27.6 — The saved file
- Branch: `step/m27-6-vault`
- Depends on: M27.3
- Scope: `Engine/Vault.lua` and a new saved table, `AzerothAccordVaultDB`; the files of M25 are never written. Version of the format, check at login in slices, a damaged page set aside and asked for again. Plain tables and packed text are compared: size, login, memory, first page.
- Done when:
  - [x] With 5,000 records: file at most 1.5 times today's, memory not over today's, measured the same way; the form is chosen with the numbers (contents as text: 0.89 times the file, 0.79 times the memory, offline).
  - [x] A crash at any point leaves a file that opens.
- Tests: new `Tests/test_engine_vault.lua`, `test_large_guild`.
- Suggested: Opus, high.

## M27.7 — Review and approval
- Branch: `docs/m27-7-report`
- Depends on: M27.4, M27.5, M27.6
- Scope: a reviewer who did not write the rules tries to break them, with scripts; the report for the owner.
- Done when:
  - [x] Every finding is closed or written in SPEC-10. The review of 2026-12-13 found 18: two let any member delete or replace other people's records, eight lost data or brought them back, eight gave a wrong view, locks, endless or slow work. All are corrected, each with its test in `Tests/test_engine_review.lua`; the histories, which had seen none of them, were made harder and found four more.
  - [x] M28 goes on (owner, 2026-12-13: without stopping).
- Suggested: Opus, high, in a session of its own.
