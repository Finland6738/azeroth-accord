# SPEC-33. The minutes that count

**Status: approved by the owner (2026-12-27), built in M37.2, not tried in the game.** It replaces the *maximum among the
observers* of [ADR 0008](../adr/0008-social-breadth-index-from-co-play.md) point 2 and of NET-13
([ADR 0059](../adr/0059-time-together-counts-what-a-second-account-confirms.md)). The deposits of the guild bank are
counted as before: their step is [M37.3](../roadmap/M37-observers.md).

## 1. Goal

**The time played together that the guild reads rests on more than one player's word, wherever a second player could
speak.** A record is signed, which proves who wrote it, not that what it says is true.

Not a goal: telling whether two accounts are two people, stopping an agreement between two players, or detecting a
modified client (an addon cannot read files).

## 2. Common rules

| ID | Rule |
|---|---|
| MET-01 | A **witness** is an account (`Accounts:AccountKey`), not a character: the records of the characters of one proved account are one witness, with the highest of their values |
| MET-02 | Nothing new is written or sent. The rule only changes how each client **reads** the co-play records: no data set, no message, no rule of the engine |
| MET-03 | The same records, accounts and census give the same answer: it does not depend on the order of the records, nor on who is looking |
| MET-04 | What is not confirmed is never deleted and never called false |
| MET-05 | A record that arrives later (a player who was offline) counts when it arrives: the number then rises by itself (the exception is §5) |

## 3. The rule

For one pair of characters and one day, take one value per witness.

| ID | Rule |
|---|---|
| MET-10 | `confirmed` = the **second highest** value; 0 with one witness |
| MET-11 | `rest` = the highest value − `confirmed` |
| MET-12 | The rest counts too **only when nobody could contradict it**: apart from the witness of the highest value, no account of the pair uses Accord on that day. It is then *seen by one player*. So **counted = confirmed**, plus the rest when it is seen by one player |
| MET-13 | An account **uses Accord on a day** when it wrote a co-play record **on or before that day**, among all the records held (also those older than the days read). An account that never wrote one uses it on every day when its census record (`addons`, [SPEC-13 §8](SPEC-13-action-center-notices.md)) holds a list and has not expired (60 days). No record of that same day is asked for: a player who was offline cannot then be said to have been in the group |
| MET-14 | One function gives the minutes to every reader (§4) |

| The pair A–B on one day | Counts |
|---|---:|
| A says 120, B says 118 | 118 |
| A says 600, B was there and says 20 | 20 |
| A says 600, B uses Accord and says nothing about this pair | 0 |
| A says 120, B has no Accord | 120, *seen by one player* |
| A says 120, C came late and says 30, B has no Accord | 120, of which 90 *seen by one player* |
| A says 600, C says 20, B uses Accord and says nothing | 20 |
| A says 100, B wrote its first record three days later | 100, *seen by one player* |
| A and B both say 600 | 600 |

Two clients that saw the same group count their minutes from different seconds, so the second value is a little lower
than the first: the totals of an honest group are a little lower than before. The index uses **shares** of the time
([SPEC-07 §3.2](SPEC-07-reputation-social.md#32-calculation)), so it hardly moves.

## 4. Who reads it

`CoPlay.Witnessed` (`Data/CoPlay.lua`, pure) gives, per day and pair, the highest value, the confirmed one and whether the
rest is seen by one player; `CoPlay.Counted` gives the minutes that count. Every reader keeps its own window and filters.

| Reader | Days | Own filters |
|---|---|---|
| Social index (`Social.Build`), and from it the group map, the mentors, *someone new*, the member card | 30 | pairs of one account left out; erased characters ([SPEC-07 §4](SPEC-07-reputation-social.md#4-who-left-the-guild-886)) |
| *Played with* (`Partners.Collect`) | all held; a day older than 30 goes once into the personal sum | pairs of this account with another; erased characters |
| Group time of the security score (`SecurityCross.GroupIndex`, [SPEC-26 §3.8](SPEC-26-guild-security.md#38-the-crossed-signals-m213)) | the score window, or one week at its fold | pairs of one account left out |
| `CoPlay:Merged(day)` | one day | none |
| `/accord debug` ([SPEC-07 §3.5](SPEC-07-reputation-social.md#35-how-many-players-saw-each-minute-and-each-deposit-m371)) | 30 | numbers only |

- A day of a pair counts at most 1440 minutes.
- A result is worked out again when a co-play record, an account, a contact or a **census record** changes, at the usual
  times of each reader (the index and *Played with* at most every ten minutes).
- The work that ran in steps still does: about 2,000 pairs a frame, at most 40 records.

## 5. Known limits

- The rule compares what accounts say. An agreement between two of them counts, and a second account that was not proved
  to be the same player counts as another player.
- A member without Accord can be contradicted by nobody: one player's word counts, and is marked inside the calculation
  (no page shows the mark yet: [M37.4](../roadmap/M37-observers.md)).
- Honest time that does not count: the companion has Accord and did not record it (switched off that evening, or the game
  closed before the hourly publication). A record that arrives later raises the number again.
- The newest days are not settled: the companion's record may still be on its way.
- **The sum of *Played with*.** Days already added to the personal file before this version stay as they were. From this
  version a day is added when it is 30 days old, with what counts then; a record that arrives after that does not raise it
  ([SPEC-10 Q449](SPEC-10-risks-open-questions.md)).
- Accounts are those each client has proved; a client knows its own characters at first hand.
- A client of an older version goes on showing its own numbers until it is updated.

## 6. Tests

`Tests/test_coplay.lua`: every row of §3, both halves of MET-13, the same answer in every order, the same minutes for every
reader, and one record that moves neither the index nor the group time of the security score.
