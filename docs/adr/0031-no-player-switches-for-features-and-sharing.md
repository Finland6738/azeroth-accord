# 0031. No player switches for features and sharing; what is sent by choice stays a choice

- Status: Accepted
- Date: 2026-11-30 (owner)

## Context

Several milestones gave the player a switch that turned a feature, or the sharing that makes it work, off:

- *Record time played together* ([ADR 0008](0008-social-breadth-index-from-co-play.md), added with M7.6).
- *Share my addon list* (M9.9), *Share when I usually play* (M10.8), *Share my quest log with the guild* (M16.2).
- The mentor offer shown as a switch of *What I share* ([ADR 0026](0026-recruitment-copied-by-hand-trials-among-officers-mentors-opt-in.md)).
- One player switch per community feature ([ADR 0030](0030-community-opt-in-sets-with-own-summaries-builds-as-shared-codes.md), decision 1).

Guild views are only as good as their coverage: every member who switches something off leaves a hole in the roster, the availability map, the quest list or the social index.

On 2026-11-30 the owner asked to remove from the Settings the possibility of disabling features: everything must always be active by default. Asked about the cases the request did not settle, the owner chose: remove all switches of *What I share*, including the four that guard data of the player; keep as a choice what is off by default (rare sightings, sending them without asking, sharing the bingo, the mentor offer); keep the officers' guild switches of the community features.

## Decision

1. **Always on, with no switch:** time played together, the addon list, the availability map and the quest log. For a member: the guild legacy, the bingo card and the bounties, the quizzes, the Secret Santa and the guild builds.
2. ***What I share* only shows.** It has no control of any kind.
3. **A choice saved before no longer applies.** `account.settings.shareCoplay`, `shareAddons`, `shareAvailability` and `shareQuests` and the per-account values `legacy`, `bingo`, `quiz`, `santa` and `builds` are ignored. They are not deleted from the saved variables, and a backup that carries one is accepted without it. A record withdrawn (`del`) by an earlier version is published again by the next check. No schema version change is needed.
4. **Still the player's choice:** rare sightings and *send without asking* (off by default), sharing the bingo results (off until chosen), the mentor offer (made and left on the Mentors page), taking part in a Secret Santa (*Join*), answering a quiz, declaring an absence, and every personal preference (look, notices, sounds, quiet hours, columns, filters, window places).
5. **Still the officers' choice:** the guild switches of the community features, and which source (Accord or FDCP) each datum comes from ([ADR 0022](0022-integrations-with-raid-and-loot-addons.md)).
6. **Unchanged:** what each data set carries and who sees it. The names behind the addon and availability counts are still shown only to officers by the interface; deleting one's own data and the exports stay.

## Alternatives considered

- **Delete the stored values with a schema step.** It would clean the file, but removes something the player saved and makes an older version treat the data as newer; ignoring them has the same effect.
- **Turn the opt-ins on too.** The owner kept them as choices.
- **Remove the guild switches too.** The owner kept them.

## Consequences

- Positive: complete guild views; one rule that a player can read on *What I share*; less code.
- Negative: members who had switched something off start sharing it again after the update, with no way to stop it short of disabling the addon. The wiki and the changelog say so.
- Older versions can still withdraw their records; clients accept that, as before. A player who uses two computers with different versions sees the record withdrawn by one and published again by the other.
- This supersedes decision 1 of ADR 0030 for the player switches of legacy, bingo, quiz, Secret Santa and builds. ADR 0008 and ADR 0026 are unchanged in what they share.
