# M38 — Two modules of azeroth-lib

> **Asked by the owner on 2026-12-28:** Accord adopts the shared library `azeroth-lib`. **On the same day the owner said yes to the code of *Comm*** (Q454) and to the two additions to *Jobs* (Q455). On 2026-12-29 the owner said yes to a third one, the paused groups (Q457). The three are in `v0.6.0` of the library, and *Jobs* is in the code (M38.5). All the code of M38 is written; nothing of it was tried in the game or is in a release. Q456 is open ([SPEC-10](../specs/SPEC-10-risks-open-questions.md)).
>
> **The order, decided by the owner on 2026-12-28:** *first finish all the development and refactoring, then the tests.* All the code of M38 is written first (M38.4, then M38.5); then **one** session in the game checks everything. No release is made before it.

**Goal:** the long messages travel by *Comm*, the long work runs by *Jobs*, and the code they replace leaves the addon. The reasons, the measures and the six modules left out are in [ADR 0061](../adr/0061-comm-then-jobs-of-azeroth-lib.md). Later, M41.2 loads *Client* too, for one function.

**Exit criterion:** the release or releases that carry the two modules were with the players for the agreed time (Q456) with no defect of messages or of the sync.

## The steps

| Step | What | Starts after | Model, effort | Why this model |
|---|---|---|---|---|
| M38.1 (done) | The plan | – | Opus, high | A decision for the whole addon |
| M38.2 (done) | *Comm* sends and receives | the owner's yes (2026-12-28) | Opus, high | Little code, but it carries messages between versions |
| M38.3 (done) | A message to yourself, and the checklist | M38.2 | Sonnet, medium | One small command and a list |
| M38.4 (done) | Three background readings go through the Executor | M38.3 | Sonnet, high | Three times the same change, with existing tests |
| M38.5 (done; not tried in the game) | *Jobs* inside the Executor | M38.4, and `v0.6.0` of the library | Opus, high | The sync depends on it |
| – | **One session in the game for M38 to M41, then the release** | the interface kit and the tests, see below | the owner | |

**M38.5 needed one thing only:** the two additions to *Jobs* (approved on 2026-12-28, Q455) and its paused groups (approved on 2026-12-29, Q457), in a released tag of the library. They are in `v0.6.0` (2026-12-29); `.pkgmeta` names `v1.0.0` since 2027-01-01, with the modules of `v0.7.1` unchanged.

**What stays open.** The code of M38 is done; the session in the game and the release are not. The owner decided the order on 2027-01-01:

1. the interface kit in Accord ([M43](M43-the-kit.md), from M43.2), after the release of Threatwarden with the kit;
2. the structure of the code ([M44](M44-structure-after-the-kit.md)), when the library and the kit are both in;
3. a small step: say when the game refuses the prefixes of the sync and of the auction lane, which do not pass by *Comm*;
4. the whole test suite, once, with the code finished;
5. the run with 1,000 newcomers;
6. one session in the game with the checklists of M38 to M41;
7. the release. There is none before the kit, unless the owner asks for one because of a defect that players feel.

The run, the installations and the release each need their own yes of the owner. This order has one release, with *Comm* and *Jobs* together. Q456 (how long to wait between two releases) matters only if the owner asks for an earlier one. For a release with *Comm* only, commit `0600d531` (M38.3) holds *Comm* without *Jobs* and without the change of M38.4.

## Rules of the steps

1. **One step replaces one thing** and removes the old code in the same pull request.
2. **The player notices nothing**, except what the step says.
3. **The library stays as it is**, at a tag. A change it needs is made there first.
4. The tests named in the step pass before and after. A test changes only when it looked inside the replaced code, and the pull request says which.
5. **Going back** is one `git revert`, or the previous release installed again: no step touches the saved data.
6. **One client and one character** are enough for every check in the game.
7. The session that coordinates reads the diff and runs the tests again before it says a step is done.

## What the library had to change first

All of it is in `v0.6.0`.

| Module | Change | Needed by |
|---|---|---|
| *Jobs* | A limit in ms for one addon, under the common one, that can be changed while playing | M38.5 |
| *Jobs* | While no waiting job may run (a fight, or all of them held), nothing is done in each frame: it sleeps and looks again, at most every half second or when the fight ends | M38.5 |
| *Jobs* | A group of jobs that the addon pauses and lets go on, at no cost in the frames while it is paused (step M6.7 of the library, asked for by M38.5) | M38.5 |
| *Comm* | Nothing | – |

Not needed now, only to look again at a module left out: in *Bus* a listener with no owner kept as the function alone; in *Timers* a repetition on one timer of the client.

## Steps

### M38.1 — The plan
- Branch: `docs/m38-azeroth-lib-plan`. Size: small.
- Depends on: nothing.
- Spec: [ADR 0061](../adr/0061-comm-then-jobs-of-azeroth-lib.md).
- Scope: documents only.
- Done when: [x] every module has an answer with its reason; [x] the changes asked of the library are listed; [x] the owner said yes to *Comm* (Q454) and to the additions to *Jobs* (Q455) on 2026-12-28; Q456 stays open.
- Real client: nothing.

### M38.2 — Comm sends and receives
- Branch: `step/m38-2-comm`. Size: medium.
- Depends on: the owner's yes.
- Spec: [SPEC-02 §5](../specs/SPEC-02-network-protocol.md), [ADR 0061](../adr/0061-comm-then-jobs-of-azeroth-lib.md).
- Scope:
  - `azeroth-lib` in `.pkgmeta` at `v0.5.0`, in `AzerothAccord/Libs/AzerothLib`; `embeds.xml` loads *Comm* only, and `ChatThrottleLib.lua` in place of AceComm; `tools/check_package.py` wants the module and its MIT licence in the package, and none of the library's tests and documents;
  - in `Net/Transport.lua`, `Transport.wire` and `Transport.Frame` keep their arguments and call *Comm*; `Transport:Register` registers the two prefixes with `maxBytes = Codec.MAX_TEXT` and the errors to `Diagnostics`; the markers and the code of the pieces leave;
  - the queue, its lanes, the codec, the engine and the auction lane are not touched.
- Done when:
  - [x] a new test cuts the same texts with AceComm (loaded by the test only) and with *Comm*, and the pieces are equal; what one cuts, the other puts together, both ways;
  - [x] a new test repeats the two long messages of ADR 0061 with a client that limits them, and both arrive;
  - [x] a half message is forgotten, and one over the maximum is dropped;
  - [x] without the library a message fails with `nolib` and nothing raises.
- Tests: the new ones (`test_wire_comm`), `test_transport`, `test_hardening`, `test_mock` (its test of AceComm becomes one of *Comm*), `test_diagnostics`, `test_guild_loss`, `test_legacy`, `test_likes`, `test_kudos`, `test_discovery`, `test_item_level`, `test_mentors`, `test_quiz`, `test_santa`.
- Docs: SPEC-01, SPEC-02 §5, SPEC-09, ADR 0057 (first module adopted), `docs/third-party.md`, the credits if they name the libraries, `CHANGELOG.md`.
- Real client: a long message whole; two versions in one guild.
- What the player could notice: nothing.

### M38.3 — A message to yourself, and the checklist
- Branch: `step/m38-3-self-check`. Size: small.
- Depends on: M38.2.
- Scope: `/accord debug wire` whispers a text of about 6 KB to the player's own character, by the same way as every other message, and prints whether it came back whole and after how many seconds. Only the player receives it. The counters of *Comm* join the section *Transport* of `/accord debug`: numbers only. The checklist `docs/checklists/M38.md`.
- Done when: [x] the command says *whole*, *damaged* or *not arrived in 60 seconds*; [x] it does nothing in demo mode, in a fight or while the chat is closed, and says so; [x] the checklist can be done with one client in about ten minutes (not tried in the game).
- Tests: a new one, `test_transport`, `test_diagnostics`.
- Docs: the checklist, the wiki page of the commands, `CHANGELOG.md`.
- Real client: the command itself; if a whisper to yourself does not come back there, the checklist uses the own message to the guild.

### M38.4 — Three background readings go through the Executor
- Branch: `step/m38-4-one-executor`. Size: small.
- Depends on: M38.3.
- Spec: [SPEC-28 §8](../specs/SPEC-28-sync-v2.md), SYN-51 and SYN-53.
- Scope: `Data/Partners.lua`, `Data/Social.lua` and `Data/ProfRoute.lua` each run a coroutine by themselves, one piece a frame, outside the limit of 2 ms. They become jobs of the Executor, allowed in an instance, and their three loops leave. It needs nothing of the library; it comes before M38.5 so that *Jobs* finds all the long work in one place.
- Done when: [x] the results are the same as before on the same data; [x] a change of guild during the reading drops it, as today; [x] no `coroutine.resume` is left in `Data/`, except the one of the Action Center.
- Tests: `test_social`, `test_social_ui`, `test_partners`, `test_prof_route` (or the files that hold them), `test_executor`.
- Docs: SPEC-28 §8, `CHANGELOG.md`.
- Real client: *Played with*, the group map and the profession route open as before; checked in the one session of M38 ([checklist](../checklists/M38.md)), not tried yet.
- What the player could notice: *Played with* and the social index opened during a fight are filled when the fight ends; today they are worked out during it.

### M38.5 — Jobs inside the Executor
- Branch: `step/m38-5-jobs`. Size: medium.
- Depends on: M38.4 and `v0.6.0` of the library, which has the two additions to *Jobs* and the paused groups.
- Spec: [SPEC-28 §8](../specs/SPEC-28-sync-v2.md), SYN-50 to SYN-54.
- Scope: `Core/Executor.lua` keeps `Run`, `Part`, `Waiting`, `Count`, `Stats`, `SetCap` and `DebugLines`, with the same arguments and answers. Inside, the queues are priorities of *Jobs*, a paused group keeps the work out of an instance, *hold* stops it while Accord is paused, urgent work runs at once as today. The queues, the coroutines, the driver and the second look leave. The limit of Accord stays 2 ms.
- Done when:
  - [x] `Run` gives the same answers, `onStart` and `onDrop` are called in the same cases;
  - [x] at most 2 ms a frame with Accord alone, measured as `test_executor` does;
  - [ ] with 200 jobs waiting, a frame of a fight and one of an instance cost no more than today. **Met for what waits, not for every average.** In an instance the 200 cost nothing, with the paused groups of the library (Q457): 727 instructions a frame with nothing to do (925 before), 3,222 with a short job in each frame (4,379 before). A long job there has 2,600 on average (2,137 before, the highest is lower), and a fight 121 (13 before, the highest is lower): a few thousandths of a millisecond at most, the same with no job waiting. Numbers in [ADR 0061](../adr/0061-comm-then-jobs-of-azeroth-lib.md);
  - [x] an error in a job reaches `Diagnostics` and the next jobs run.
- Tests: `test_executor`, `test_engine_live`, `test_engine_instance`, `test_engine_weight`, `test_roster_paced`, `test_actions_paced`, `test_profession_slices`, `test_ah_scan`, `test_ah_page`, `test_ah_popup`, `test_ah_tree`, `test_ah_lane`. Some of them stop the clock (`test_profession_slices`, `test_engine_weight`) or look at the driver: the pull request says what changed in them.
- Docs: SPEC-01, SPEC-28 §8, SPEC-09, the checklist, `CHANGELOG.md`.
- Real client: an evening with a raid: `/accord debug` before and after, no slow frame of Accord, the sync goes on in the instance and after it; once with Threatwarden installed too.
- What the player could notice: nothing.
