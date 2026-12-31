# 0062. A client asks only for the pages that are opened, the officers' clients keep everything, and security never stops

- Status: Accepted (the owner, 2026-12-31, Q458, Q459, Q460). Points 1 and 2 are built in M39.1; point 3 is M39.2, not built yet. Not tried in the game, not in a release; this version of M39.1 was never run: its tests are written, and it goes to `main` without them by the owner's choice of 2026-12-31. It amends the pause decided on 2026-12-04 and 2026-12-07 ([SPEC-28 §12](../specs/SPEC-28-sync-v2.md#12-owner-decisions-2026-12-07) point 5) for security only
- Date: 2026-12-31

## Context

On 2026-12-07 the owner decided three levels: always the minimum, and *everything else is on request, when the player opens the page that shows it, and only that set* (SPEC-28 §5). The new sync engine did not follow it. Since M30.1 (2026-12-15) the first page that a player opened brought the contents of **all** 27 sets of the shelf `page`, the open page first and the rest after it. SPEC-29 told it as a fact, and nobody asked the owner.

On 2026-12-31 the owner gave the rule again, and a second one: everything that security needs has to go on *without ever stopping*: on a flight, in an instance, in a fight.

A client that takes less also holds fewer copies for the others. What a member wrote and nobody online has cannot be seen until somebody who has it comes in. The owner asked whether the officers' clients, too, can load less, and otherwise accepted that they keep everything.

**What was measured** (simulator and model, 2026-12-31; nothing in the game):

- **How much of the old contents of offline members somebody online has, with ONE officer online.** Model with 60 members and 20 days (`tools/bench/sync_models/copies_model.py`), three seeds. *Shared*: each writer's contents are kept by three officers, the same three on every client (rendezvous hashing). The rule was fixed before the measure: shared copies only if at least 95% can be seen.

| Officers | Pages that each member opens | Nobody keeps more | Shared by three | Every officer keeps everything |
|---:|---:|---|---|---|
| 5 | 1 | 74, 78, 74% | 81, 85, 84% | 86, 90, 89% |
| 5 | 3 | – | 92, 90, 89% | 93, 91, 90% |
| 10 | 1 | – | 76, 76, 66% | 88, 89, 83% |
| 10 | 3 | – | 82, 91, 70% | 86, 94, 76% |

- **Traffic**: [SPEC-29 §9.3.1](../specs/SPEC-29-sync-engine.md#931-pages-on-request-m391).

## Decision

1. **Pages on request.** A client asks for the old contents of a set of the shelf `page` only after a page that shows or reads it was opened in this session. The card of a member asks for that member's records only. What is written while the player is online still comes, of every set: it travels once for everybody, the notices need it, and it spreads the copies. The signed lists still go to everybody, whole. Nothing that is saved is deleted.
2. **The officers' clients keep everything.** Shared copies never reached 95%, so the rule chose. An officer's client loads the contents of the shelf `page` slowly in the background, at most 30 in a minute, and after the first time only what is new. The page that the officer opens comes first, at full speed.
3. **Security never stops** (M39.2): the sets that security needs go on in flight, in an instance and in a fight, there with at most 1 ms a frame, shared with the other addons of the library. Only the client's own refusal to send stops it, and then security leaves first.

No message, no saved data and no signature changes, so this version works beside `v1.0.x`.

## Alternatives considered

- **The whole shelf at the first page, as before.** The second page was often there already. It cost four times the traffic, and the owner had decided otherwise.
- **Copies shared among the officers.** An officer's client would hold 30% to 60%. With one officer online too much could not be seen (the table above).
- **A few members keep copies**, the same choice on every client. It works in a guild with no officer online, and it is more code and a new kind of fault. Not needed by the owner's answer.
- **Nobody keeps more than what it opened.** With one officer online a quarter of the old contents could not be seen.

## Consequences

- Positive: about a quarter of the traffic in the trial, before the officers' slow loading is added (the finished code was not measured); no more 11 to 32 minutes of loading after the first page; a player's file grows with what is read.
- **A second page loads when it is opened.** Before, it was often there. The state line says that it is loading, as before.
- **Not even with every officer keeping everything is all of it visible**: what was written while no officer was online is only with who was there. The page then says that it is known and missing.
- An officer's client on its first day loads for a long time: 30 contents a minute are about an hour for 2,000. It goes on where it stopped at the next login.
- A page has to name every set that it reads (`Shell.PAGE_SETS`, `Shell.PAGE_READS`), or it shows nothing of it. Before, a set that was forgotten came all the same with the first page.
- An older client that opens a page still asks for everything, and gets what somebody has.
- **Not checked in the game**, all of it.
