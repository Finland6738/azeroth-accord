# 0048. A new sync engine: versions that never change, lists signed by each writer, any member carries (replaces 0046 at the change-over)

- Status: Accepted (built in M26–M31; on in every copy from `v0.31.0`, M31.4, published on the owner's word)
- Date: 2026-12-13 (the owner chose a new engine in place of more corrections of M25, and signatures for every member's data; and every recommended answer of [SPEC-29 §14](../specs/SPEC-29-sync-engine.md#14-decisions-of-the-owner))
- Supersedes: [ADR 0046](0046-sync-v2-any-member-transports-vouched-fingerprints.md), from the change-over of [M31.4](../roadmap/M31-engine-changeover.md); until then 0046 and [SPEC-28](../specs/SPEC-28-sync-v2.md) stay valid for the published versions
- Reverses: [SPEC-28 §10](../specs/SPEC-28-sync-v2.md#10-digital-signatures-out-of-the-first-version) and SYN-06 (signatures closed)
- Related: [ADR 0005](0005-trust-first-hand-records-and-officer-relays.md), [ADR 0006](0006-account-token-and-always-shared-character-list.md), [ADR 0020](0020-one-version-per-milestone.md)

## Context

The sync of M25 lets any member carry data, but trusts a fingerprint only while somebody entitled vouches for it. An audit at `v0.25.2` found defects that its foundation cannot repair:

- a record missing under a newer one is never recovered without its author;
- a deletion is forgotten after 60 days, and an old computer brings the record back;
- when two officers change the same record, one change disappears without a word;
- a record that expires makes the vouched fingerprint wrong.

A prototype that repaired the first one with the present protocol went over the traffic limits (384 B/min at rest against a limit of 100).

Signatures were closed in M25 because one check costs 15.2 ms in the real client against a threshold of 5 ms. That threshold was chosen for a check that runs whole, once for each author's manifest, at every change heard. On 2026-12-11 the owner asked that officers' changes be signed by their author, and on 2026-12-13 that everybody's data be.

## Decision

1. **A new engine, not a correction.** It is built beside M25, off in every published version, and replaces it on one day (`v0.31.0`). The modules, the pages and the 48 data sets stay.
2. **A version of a record never changes**, and names the versions it replaces. There is no counter and no leader; between two writers the clock only chooses where the policy of the set says so.
3. **Each computer signs the list of its own valid versions**, one Ed25519 signature for each writer and shelf, not one for each record. Work is cut in steps of at most 1 ms.
4. **Who wrote, who carries and who may write are three questions.** The signature answers the first, nobody needs to answer the second, the roster of now answers the third. A former officer's change needs the endorsement of a present officer.
5. **Both versions stay** when two people change the same record, until somebody writes a third that names them, in the sets where officers decide. The other sets follow a fixed rule.
6. **A deletion lasts as long as the deleted record could come back.**
7. **Differences are found with one short beacon**, silent when others already said the same, and only what is missing is asked for, from anybody.
8. **While the guild is not certain, nothing is sent and nothing is deleted.**
9. **Keys:** one for each computer and account, in plain text in the saved file. Members' keys are made in the game if the measures support it; officers' keys outside the game. A key is revoked by the character itself or by who may confirm it, never by the signature of another key alone. Who may confirm: one officer for a member's key, the Guild Master or two officers for an officer's key.
10. **Old data are never shown as signed.** M25's files are only read. Amended on 2026-12-15 (owner): the guild starts from zero, and one officer brings over only the handbook, the guild page and the blocked players, as new versions signed by them ([SPEC-29 §11](../specs/SPEC-29-sync-engine.md#11-the-change-over-from-zero)).
11. **A guild is the number that the game gives it, not its name** (added on 2026-12-20, M31.8, [SPEC-29 §10.2](../specs/SPEC-29-sync-engine.md#102-the-guild)). It is in the signed text in place of the name, so a guild that changes name signs nothing again. Not chosen: a statement signed by the Guild Master, "this guild was K until now", which everybody would have to trust also after weeks away, and which needs a Guild Master with a known key. It rests on every member reading the same number, to be looked at in the game before the change-over.
12. **On for everybody on one day** (added on 2026-12-21, M31.4, [SPEC-29 §11.5](../specs/SPEC-29-sync-engine.md#115-the-change-over-and-the-way-back)). From `v0.31.0` the engine runs in every copy; only a vault file written by a newer Accord keeps it off. The clients of M25 never hear its prefixes, so a client of the new engine sends on M25's prefix only the header `3|UPGRADE|`, which M25 refuses as *newer* and so shows the notice of a newer version that it already has, as M25 did for protocol 1. Not chosen: a switch for each guild or player (two engines for weeks, decision 4 of SPEC-29 §14, and [ADR 0031](0031-no-player-switches-for-features-and-sharing.md)).

The rules are in [SPEC-29](../specs/SPEC-29-sync-engine.md). Point 3 becomes final with the measures of M26.6.

## Alternatives considered

**How a version proves its origin**

| Option | Origin without the author | Cost | Verdict |
|---|---|---|---|
| Fingerprint vouched by who is online (M25) | no: needs an officer at every change, and an officer could invent | low | fails the requirement |
| A signature on each record | yes | 82 s of checks for a newcomer, 64 bytes each | correct, too heavy |
| **A signature on each writer's list** | yes | 1.8 s of checks | **chosen** |
| Shared secret (MAC) | no: whoever can check can also forge | very low | refused |
| Signatures made only of hashes | yes | about 150 ms and 2 KB each | refused |
| Secrets revealed later (TESLA) | only for who listened live | low | fails the requirement |

**How changes are ordered**

- *The newest time wins*: loses changes in silence. Kept only for data with a single owner.
- *A leader or an officer gives numbers*: the work stops when they are away.
- *A log for each author, with numbers 1, 2, 3*: a crash returns the author to an older number, and two different "101" exist. Crashes are normal here, because the game saves only at logout.
- ***"These are the versions I replace"*** (chosen): needs no clock, and what somebody else replaced stays listed, so a refused change never leaves a hole.

**How differences are found**

- *Every client sends its summary every 15–20 minutes* (M25): 79 B/min per client at rest, and it grows with the guild.
- *The newest time of each author*: cannot see holes.
- *Invertible sketches (IBLT)*: hard to write and to check in Lua, useful for thousands of lines where we have hundreds.
- ***One short beacon, silent if somebody already said the same*** (chosen; Trickle, [RFC 6206](https://www.rfc-editor.org/rfc/rfc6206)): 2–13 B/min per client at rest in a model, plus about 4 for the hourly beacon.

**Going on correcting M25**: each defect needs another foundation, and the one prototype already exceeded the traffic limits.

## Consequences

- Positive: data of absent authors can be checked by anybody; an exact list of what is missing; nothing is lost in silence when two officers write together; a deletion holds.
- Negative: about 37 steps in six milestones, and two engines in the source until M31.5; the new engine is larger than M25's sync, not smaller (the owner raised the limit to 12,000 lines on 2026-12-15, [SPEC-29 §7.2](../specs/SPEC-29-sync-engine.md#72-simpler-measured)); at the change-over the guild loses what is not brought over; **the average traffic during continuous logins is higher than today's** and needs a denser text form to stay in the limit (a model says 459–485 B/min against 500); every officer has to paste a key made outside the game; the whole guild updates together once more; after the change-over, going back loses what was written with the new engine.
- Signatures protect from other members, not from another addon on the same computer, which can read the key.
- Not verified: everything. The figures come from small models and from one measure of Ed25519 on one computer. The rules of validity were wrong in their first version; the corrected ones have not had a second independent review (M27.7).
