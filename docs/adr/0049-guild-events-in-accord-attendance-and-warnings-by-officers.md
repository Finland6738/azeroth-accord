# 0049. Guild events live in Accord, officers record the attendance and give warnings (replaces 0022 points 5, 6 and 15 at its release)

- Status: Accepted (owner, 2026-12-20, with [SPEC-30](../specs/SPEC-30-guild-events.md)); the records and the places are built with the switch off (M32.2, M32.3), nothing is shown yet
- Date: 2026-12-20 (the owner's decisions of 2026-12-14 in issue [#710](https://github.com/Finland6738/azeroth-accord/issues/710))
- Supersedes, from the release of M32.7: points 5, 6 and 15 of [ADR 0022](0022-integrations-with-raid-and-loot-addons.md), the parts of its points 11, 13 and 14 that speak of the game calendar, and RAID-02 and RAID-05 of [SPEC-14](../specs/SPEC-14-calendar-raids-season.md). **Until that release all of them describe the addon and stay valid.** M32.7b (the switch on, the old page and `raidev` out of the source) is written and waits in an open pull request, merged after the change-over M31.4 and `v1.0.0`; ADR 0022 and SPEC-14 are marked
- Related: [ADR 0001](0001-client-only-addon-guild-only-data.md), [ADR 0023](0023-officer-tools-observe-and-suggest-officer-data-stays-among-officers.md), [ADR 0031](0031-no-player-switches-for-features-and-sharing.md), [ADR 0048](0048-new-sync-engine-immutable-versions-lists-signed-by-each-writer.md)

## Context

ADR 0022 made the game calendar the place of events and sign-ups, so that every addon sees the same answers, and kept attendance out of Accord. On 2026-12-14 the owner decided otherwise for a complete system of guild events, in the way of the Discord bot Raid-Helper:

- officers record the attendance when they confirm the roster, and can change it;
- the game calendar is no longer used to sign up;
- only officers give warnings, and everybody sees only their number, for each player;
- characters sign up, not accounts.

Two facts were checked again for this decision.

1. **The reason of point 6 does not hold.** It says that an answer kept only in Accord would cost a raider a credit in FDCP. Read in FDCP 1.0.4 (`Domain/Absence.lua`): the credit goes to who did not play, with the same amount whether they signed up, did not, or the calendar has no event. Who played never pays. What FDCP loses is a label and a hint for its bench.
2. **Today's engine would not carry this safely.** M25 keeps one of two officers' changes and forgets deletions after 60 days. The new engine keeps both and signs them (ADR 0048). So this is designed on the new one only.

## Decision

1. **Accord is the one place of guild events and sign-ups.** It neither reads nor writes the game calendar for them.
2. **Official events and member runs differ in the name of the record**, which decides who may write it. A member's client cannot make an official one, whatever it shows.
3. **A sign-up belongs to its player.** The organiser decides places, in a record of their own, and may add by hand a member who does not have Accord.
4. **Places, states and the order of the reserve are worked out by each client** from the same records, and never sent.
5. **Officers record the attendance.** Accord prepares a list from the line-up and, only on a click, from the officer's raid group. It saves nothing that an officer did not confirm, and observes nothing by itself.
6. **Only officers give warnings, by hand.** No automatic warning, no automatic measure. A warning is taken back with a reason, not deleted.
7. **Everybody sees a number.** Reasons, events and kinds travel only among officers. The number is the count of small signed marks, one for each warning, so two officers can never overwrite each other's count.
8. **Attendance and warnings end by themselves** (90 and 180 days, SPEC-10 Q296).
9. **FDCP stays as it is**, the source of its own season, line-up, bench, attendance and credits where the officers chose it. Point 1 (one source for each datum), point 2 (read-only) and the "no loot engine" of point 5 of ADR 0022 stay.
10. **The code starts after the change-over** to the new engine (M31.4), and only when every client can keep a list that names a set it does not know (SPEC-30 §6.5; built before it, M32.1). Changed by the owner on 2026-12-21: the code may be written before the change-over, with the switch off; nothing works without the new engine.

## Alternatives considered

- **Keep the game calendar and add the rest beside it** (today's way). The calendar has no role, no order, no reserve and no line-up; its calls from an addon were never confirmed in the game; a member's run would fill it. It would leave two places with different answers. It has one advantage: a member without Accord can answer. For them there is point 3.
- **Write a copy of each event into the calendar for FDCP.** Without answers in it, FDCP would label everybody as *did not sign up*. Writing the answers of others is not possible for a member's client, and doubtful for an officer's.
- **A counter as one record with a number.** Two officers who warn at the same time would both write 1. The marks add up by themselves.
- **Attendance for everybody to read.** More open, but it is a list of who was missing. FDCP keeps its own for officers only, too.
- **Attendance noted automatically** from the raid group during the evening. Less work for officers, but Accord would watch people, and a wrong list would look like a fact.
- **A repeat that writes an event each week.** Two officers online would write it twice, and with no officer online there would be no event. Worked out from one record, neither can happen.
- **Extending the set `raidev`.** Its names put the event before the player, and the new engine reads the first character in a name as the owner.

## Consequences

- Positive: one place for all kinds of events; role, order, reserve and line-up that the calendar cannot hold; no more calls to a calendar that was never confirmed from an addon; about 2,300 lines of today go.
- Negative: members without Accord cannot sign up by themselves; FDCP loses a label and a hint; about 530 more records in an engine whose memory is already over its goal; a login after a week away goes over the limit of one login (measured on 2026-12-21, before any code: 43 to 47 KB for the guild against 10, 34 to 36 with one record for each player, [SPEC-30 §6.4](../specs/SPEC-30-guild-events.md#64-traffic-memory-time); the owner gave that case a limit of its own, 60 KB, [Q338](../specs/SPEC-10-risks-open-questions.md)); officers keep notes about people, which asks for care and an end.
- The number of warnings shows no name, but the saved file of every member holds who signed each mark and when, as for every record of the engine (SPEC-30 §11).
- Not verified: everything. Nothing has run in the game; outside it the records and their rights run in the tests, and the login was measured with invented records.
