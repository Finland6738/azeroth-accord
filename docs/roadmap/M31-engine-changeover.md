# M31 — New sync engine: migration and change-over

**Goal:** the guild moves to the new engine in one day, with its data, without trusting old data blindly and without touching the old files. The plan and its common rules are in [M26](M26-engine-foundations.md).

**Exit criterion:** the owner's guild uses `v0.31.0` for 30 days with no lost record, no deleted record back and no slow frame caused by the sync; then the code of M25 is gone.

## M31.1 — The importer
- Branch: `step/m31-1-importer`
- Depends on: M30.6
- Scope: the files of M25 are only read. Own records become signed versions. Records of others enter as *old, unsigned*, apart. Wrong, ended or deleted ones stay out, with a reason. An imported version never wins over a later old one: it opens a conflict. First a preview with numbers, then the import. The version numbers that modules keep beside the records (read marks, drafts, the auctions' book) are translated with them ([SPEC-29 §11.4](../specs/SPEC-29-sync-engine.md#114-special-data), decided in M30.2).
- Done when:
  - [ ] In = out, for each set. Twice gives the same. A cut at any point goes on at the next start. The old files are identical byte by byte.
  - [ ] False records added by hand to a file never become signed by somebody else.
- Tests: new `Tests/test_engine_import.lua`, also with 25,000 records.
- Suggested: Opus, high.

## M31.2 — Old data of absent authors
- Branch: `step/m31-2-old-data`
- Depends on: M31.1
- Scope: an officer confirms, set by set, the old records worth keeping (handbook, likes, notes); the author is shown as *claimed*, with the officer's name. Window of 30 days (decision 5). The salts of the likes are copied, never recomputed.
- Done when:
  - [ ] Two officers with different files end with the same view; the like totals do not change.
- Suggested: Opus, high.

## M31.3 — Side by side on the owner's clients
- Branch: `docs/m31-3-side-by-side`
- Depends on: M31.2
- Scope: the development switch runs both engines on the owner's two clients only: M25 decides, the new one listens and computes, a daily report says where they differ. Preview of the import on a **copy** of the real file.
- Done when:
  - [ ] Seven days with every difference explained; the limits of time, memory and file hold in the game.
- Real client: the whole step.
- Suggested: Opus, medium.

## M31.4 — Change-over, `v0.31.0`
- Branch: `step/m31-4-changeover`
- Depends on: M31.3 **and the owner's word, given for this step alone**
- Scope: the new engine on for everybody; clients of M25 see the notice of a newer version that they already have; checklist, wiki, release notes: *the whole guild updates together*. Written way back: the previous version finds its own file as it was on that day; what was written with the new engine is lost going back.
- Done when:
  - [ ] The owner has a copy of the `SavedVariables` folders, the day is chosen, the guild is told.
  - [ ] Full tests and CI green; `docs/checklists/M31.md` run on two accounts.
- Suggested: Opus, high.

## M31.5 — M25 goes
- Branch: `step/m31-5-remove-m25`
- Depends on: 30 days after M31.4 without serious reports
- Scope: the code of `Net/` that nothing uses, its tests and the development switch; SPEC-28 marked as replaced, SPEC-02, SPEC-03, SPEC-07 and SPEC-11 brought into line. The old saved file stays on the players' computers until the owner decides otherwise.
- Done when:
  - [ ] The sync is smaller than today's 8,992 lines, and no file is over 600.
- Suggested: Sonnet, high.

## M31.6 — `v1.0.0`
- Branch: `chore/m31-6-release-1`
- Depends on: M31.5, decision 7
- Scope: the full release check of SPEC-09 and the tag, on the owner's word.
- Done when:
  - [ ] The release checklist is complete.
