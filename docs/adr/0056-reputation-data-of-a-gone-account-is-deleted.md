# 0056. The reputation data of a gone account is deleted

- Status: Accepted
- Date: 2026-12-26 (issue #886, owner's decision; [SPEC-07 §4](../specs/SPEC-07-reputation-social.md#4-who-left-the-guild-886))

## Context

Players who left or were kicked with all their characters stayed on the reputation pages. [ADR 0007](0007-likes-one-per-account-irreversible-anonymous.md) made the ledger of likes append-only, and records of the sync engine are signed: nobody changes another's.

## Decision

1. When a **complete** roster lists no character of an account, its reputation data is **deleted at once**, with no waiting period: likes received, co-play pairs, mentor offer, local partner sums and queues. History is not touched.
2. A player who comes back starts from zero: the time of the deletion is kept per character, and officers state it in `_left` for the clients that did not see the leaving.
3. Likes **given** by the account stay. (Reading of "a given like is not removed", confirmed by the owner on 2026-12-26, [SPEC-10 Q420](../specs/SPEC-10-risks-open-questions.md).)
4. No new engine rule: records are hidden and refused; their own writers take them back; the disk follows the engine's 14 days of grace.

## Alternatives considered

- **Hide only.** Rejected by the owner.
- **A waiting period.** Rejected by the owner.
- **Deletion marks on others' records.** The ledger of likes is "written once"; a new rule would let one client remove another's records, and older copies of the addon would refuse it.

## Consequences

- Nothing can be undone: the roster must be complete.
- What a writer who never returns signed stays on disk, unread, until it ends; likes have no end.
