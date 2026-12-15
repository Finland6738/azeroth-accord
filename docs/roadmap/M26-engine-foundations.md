# M26 — New sync engine: rules and measures

**Goal:** the rules of a new sync engine are written and approved, and the facts it rests on are measured in the real client, with commands inside Accord.

**Why a new engine** (owner, 2026-12-13): the sync of [M25](M25-sync-v2.md) is not corrected piece by piece any more. Three of its defects need another foundation: a record missing under a newer one is never recovered without its author, a deletion is forgotten after 60 days, and one of two officers' changes disappears without a word. M25 stays the source of the data and of the lessons. The modules, the pages and the 48 data sets stay.

**The idea in five lines:**

- A version of a record never changes. Each new version names the ones it replaces.
- Every computer has a key and signs **the list** of its own valid versions: one signature for a list, not one for each record.
- Anybody in the guild may carry data. The signature says who wrote them, the roster says who has the right.
- A client compares lists, so it knows exactly what it lacks and asks only for that.
- While the guild is not certain, nothing is sent and nothing is deleted.

**The whole plan:** M26 rules and measures → [M27](M27-engine-data.md) data → [M28](M28-engine-guild-keys.md) guild, keys and rights → [M29](M29-engine-exchange.md) discovery and transfer → [M30](M30-engine-addon.md) the addon on the new engine → [M31](M31-engine-changeover.md) migration and change-over.

**Rules for every step of M26–M31:**

- The new engine is **off** in every published version until M31.4. Until then players notice nothing.
- The owner asked to go on without stopping, and to do the in-game checks all together at the end (2026-12-13): a milestone does not wait for the approval of the one before, nor for the measures of M26.6. What a measure could change is written in its step. Each milestone ends with a report: what was shown, how, and what was not.
- No limit of traffic, time or memory in SPEC-09 and SPEC-02 is raised to make a step pass.
- Tests come before the code. Heavy runs only when the owner is not playing.
- M27–M30 change nothing a player can see. Each milestone has its release all the same, with the engine off (owner, 2026-12-13: *a release every time the milestone changes*). The change-over is `v0.31.0`.

**Exit criterion:** the specification and the ADR are approved; the measures of M26.6 are written down and confirm the signatures, or the owner decided what to do instead.

## Owner's decisions

| # | Question | Answer |
|---|---|---|
| 1 | Sign the data of every member, or only the officers' changes? | **every member** (2026-12-13); final with the measures of M26.6 |
| 2 | A deletion mark lives as long as the deleted record could; for ever only if the record has no end date | **yes** (2026-12-13) |
| 3 | M25 gets no other correction, except the officers' salts (M26.4) | **yes** (2026-12-13) |
| 4 | Change-over of the whole guild on one day | **yes** (2026-12-13) |
| 5 | Old data of absent authors only with an officer's confirmation, for 30 days, labelled as old and unsigned | yes (2026-12-13); **replaced on 2026-12-15: the guild starts from zero**, one officer brings over only the handbook, the guild page and the blocked players ([SPEC-29 §11](../specs/SPEC-29-sync-engine.md#11-the-change-over-from-zero)) |
| 6 | Any officer may settle a conflict | **yes** (2026-12-13) |
| 7 | `v1.0.0` after the change-over | **yes** (2026-12-13) |
| 8 | The key is saved in plain text on the player's computer, where every addon can read it | **accept it and say it in the manual** (2026-12-13) |
| 9 | Who confirms the key of an **officer** who is away? | **the Guild Master, or two officers** (2026-12-13) |
| 10 | How large may the new engine be? | **the limit is raised** (2026-12-15); the number, 12,000 lines with everything counted, was chosen by the session that asked ([SPEC-29 §7.2](../specs/SPEC-29-sync-engine.md#72-simpler-measured)) |

## M26.1 — Specification and ADR
- Branch: `docs/m26-1-engine-spec`
- Depends on: —
- Scope: the approved drafts become one specification ([SPEC-29](../specs/SPEC-29-sync-engine.md)): what is impossible, requirements, components, data, protocol, security, migration, tests. A new ADR ([ADR 0048](../adr/0048-new-sync-engine-immutable-versions-lists-signed-by-each-writer.md)): signatures for every member, against SPEC-28 §10 and SYN-06. SPEC-28 stays valid for M25 until M31.4.
- Done when:
  - [x] Every requirement has the number of the test that will show it; what cannot be guaranteed inside an addon is said first.
  - [x] The owner has answered questions 2–9.
- Suggested: Opus, high.

## M26.2 — The 48 data sets, one by one
- Branch: `docs/m26-2-data-sets`
- Depends on: M26.1
- Scope: one table, checked against `Net/Store.lua`: who writes, who sees, level (always, on a page, officers), what happens to two concurrent versions (own, append, union, steps, review), end date, largest size, today's records in the owner's file (counts only, no names). `secwatch` gets a study of its own. Also: the sets with both members' and officers' records (`bank`) are split, so that the level never depends on the content; what a version is worth after its author left the guild. M25's sync tests are sorted in three lists: *must still pass*, *rewritten* (with the reason), *no longer meaningful*.
- Done when:
  - [x] No set and no test without a row; a script compares the table with the code ([annex A](../specs/SPEC-29-data-sets.md), [annex B](../specs/SPEC-29-tests-of-m25.md), `tools/check_data_sets.py`).
  - [x] The end dates of the sets that have none: the owner asked to proceed without questions (2026-12-13), so **no end was added** where none exists today; it can still be chosen before M27.4.
- Suggested: Opus, medium.

## M26.3 — Measures inside Accord: channel, guild, text
- Branch: `step/m26-3-measures`
- Depends on: M26.1
- Scope: `/accord measure`, hidden from the command list, started only by hand, on its own prefix, with the confirmation of both players where two are needed (the second one types `/accord measure listen`). It measures: real pace and result codes on `GUILD`, `OFFICER` and whisper; whether `OFFICER` reaches only officers; which bytes a message may carry; how long each source of the guild and roster is missing; how far the server clock of two clients differs. Results in `AzerothAccordDiagDB`, with no names.
- Done when:
  - [x] It stops by itself, in a fight and in an instance it does not run, and it never changes guild data (`Core/Measure.lua`, `Tests/test_measure.lua`).
  - [x] The written steps for the owner are in [`docs/checklists/M26.md`](../checklists/M26.md).
- Tests: new `Tests/test_measure.lua`.
- Real client: everything it measures.
- Suggested: Sonnet, high.

## M26.4 — Salts of the likes are never deleted by one wrong reading
- Branch: `fix/m26-4-keep-salts`
- Depends on: — (the owner approved it: decision 3)
- Scope: the only correction of M25. Today one reading "not an officer", or a login with a member character of an officer's account, deletes secrets that nobody can rebuild: a like could then be given twice. They are deleted only when the guild is confirmed, the roster is complete and **no** character of the account is an officer, twice, at least 60 s apart. SPEC-07 §2 says *per account* (owner, 2026-12-12).
- Done when:
  - [x] Losses of 5 to 600 s of each source delete nothing; a real demotion still does (`Tests/test_notary.lua`; not seen in the real client).
- Tests: `test_notary`, `test_guild_loss`.
- Suggested: Opus, medium.

## M26.5 — Signatures in small steps
- Branch: `step/m26-5-ed25519`
- Depends on: M26.1
- Scope: `Core/Ed25519.lua` from the development tool `tools/bench/AccordBench`: check, sign and make a key, cut in steps of at most 1 ms by the executor; strict profile (no cofactor, only canonical values, no point of small order), one check at a time. Nothing uses it yet. `/accord measure` gains the times and the collection of noise for the members' keys.
- Done when:
  - [x] The official vectors pass, and a second implementation in Python gives the same answer on valid, changed and malformed signatures (`Tests/test_ed25519.lua`, `tools/ed25519_vectors.py`). The four examples of RFC 8032 §7.1 are there; an OpenSSL already on the computer gives the same answers on the 73 ordinary ones. **Nothing was downloaded**: the larger public collections (Wycheproof, libsodium) still need the owner's permission, before M31.4.
- Tests: new `Tests/test_ed25519.lua`.
- Real client: the times, on a modest computer too.
- Suggested: Opus, high.

## M26.6 — The owner's measures and decision
- Branch: `docs/m26-6-results`
- Depends on: M26.3, M26.5. **Left for the end** (owner, 2026-12-13): M27 does not wait for it
- Scope: the owner plays two or three normal evenings with the measures on; Claude reads the reports and writes the results.

| Measure | Goes on if |
|---|---|
| packets on `GUILD` and by whisper | at least 0.8 and 2 a second |
| one check, one signature | under 25 and 20 ms; 40 for a check on a modest computer; no step over 1 ms |
| `OFFICER` carries addon messages, only to officers | yes; otherwise whispers between officers |
| noise for the keys | at least 256 bits by a careful estimate; otherwise members' keys are made outside the game too |
| length of the losses of the guild | fixes the wait before an exit is believed (60 s until then) |

- Done when:
  - [ ] Each row has its number, also when it misses the goal; the owner confirms or changes decision 1.
- Suggested: Opus, medium.
