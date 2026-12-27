# 0059. Time together counts what a second account confirms

- Status: Accepted (approved by the owner on 2026-12-27; built in [M37.2](../roadmap/M37-observers.md)). Amends [ADR 0008](0008-social-breadth-index-from-co-play.md), point 2
- Date: 2026-12-27

## Context

Since ADR 0008 the co-play minutes of a pair and day were the **highest** value among the players who observed them. A
record is signed, so it is known who wrote it, but not that it is true: one player alone decided the number that the social
index, the group map, *Played with*, the mentor suggestions and the group time of the security score were built on.

The owner asked that one player alone cannot raise a number that others see. A count of a real guild was read before the
change (M37.1): the share of minutes that would not count was over the limit set for going on without asking, most of it
from before players had Accord. The owner was told and chose to go on, with the correction of point 3.

## Decision

1. A witness is an account. For a pair and a day, what counts is the **second highest** value among the witnesses.
2. The rest of the highest value counts too **only when nobody could contradict it**: no other account of the pair uses
   Accord.
3. An account uses Accord on a day when it wrote a co-play record on or before that day, or, if it never wrote one, when the
   addon census lists it. A record of that same day is not asked for.
4. One function in `Data/CoPlay.lua` gives these minutes to every reader. Nothing new is written or sent.

[SPEC-33](../specs/SPEC-33-minutes-that-count.md) has the rules, the cases and the limits.

## Alternatives considered

- **Keep the highest value.** One player alone decides the number.
- **Always require two players.** Time with a member who has no Accord would never count, and honest players would look
  less integrated than they are.
- **Ask for a record of that same day to say that an account uses Accord.** A player could then be said to have been in a
  group while offline.
- **Write a confirmation** (a new record or message). The records already held are enough, and the sync has no room to
  spare.

## Consequences

- Positive: a number that others see needs a second account wherever one could speak; the answer is worked out on each
  computer from the records it already has.
- Negative: honest time that a companion with Accord did not record no longer counts, and the totals of a group are a
  little lower than before. An agreement between two accounts is not covered. Sums of *Played with* already saved are not
  worked out again.
- The deposits of the guild bank are not touched by this decision: they have their own, [ADR 0060](0060-a-bank-deposit-counts-when-two-accounts-or-an-officer-saw-it.md).
