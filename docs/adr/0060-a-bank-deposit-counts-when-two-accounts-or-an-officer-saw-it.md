# 0060. A bank deposit counts when two accounts saw it, or an officer

- Status: Accepted (approved by the owner on 2026-12-27; built in [M37.3](../roadmap/M37-observers.md)). Amends [ADR 0009](0009-guild-bank-snapshots-and-officer-approved-requests.md): what the donations are counted from
- Date: 2026-12-27

## Context

The bank logs that members read are put together, and every entry of them added to the donations and to the guild goals. A
record is signed, so it is known whose it is, but not that it is true. The same question as for the time played together
([ADR 0059](0059-time-together-counts-what-a-second-account-confirms.md)) had a different answer to find: in many guilds
few members open the vault, and the logs of the game are short.

## Decision

1. A witness is an account. A deposit counts in the donations and in the goals when two accounts have it in their records,
   or one account that is an officer's in the roster of now.
2. Any other deposit stays in the log, and is given apart as what waits. It counts by itself when a second log arrives.
3. The rule holds for deposits from a fixed day on, set by the release. Older ones count as before.
4. The hints to officers stay, and say when only one player saw the entry.
5. Nothing new is written or sent.

[SPEC-33 §6](../specs/SPEC-33-minutes-that-count.md#6-deposits-in-the-guild-bank) has the rules, the readers and the limits.

## Alternatives considered

- **Keep counting every entry.** One player alone decides the number.
- **Always require two players.** Where few open the vault many honest deposits would wait; an officer already decides on
  the bank.
- **The same rule for the old deposits.** Their other witnesses may be gone, and a goal would go backwards.
- **Write a confirmation** (a new record or message). The logs already held are enough, and the sync has no room to spare.

## Consequences

- Positive: an amount that others see needs a second player, or an officer.
- Negative: an honest deposit that only one player read waits until a second one opens the vault in time, or for good when
  nobody does. An item log that an officer read reached officers only when this was decided (since 2027-01-01 it reaches the ranks that may view the tab, [ADR 0009](0009-guild-bank-snapshots-and-officer-approved-requests.md), amendment), so members and officers could see different amounts
  waiting. An agreement between two accounts is not covered.
