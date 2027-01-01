# SPEC-33. Minutes and deposits that count

**Status: approved by the owner (2026-12-27), not tried in the game.** The minutes (§§1–5) are built in M37.2: they
replace the *maximum among the observers* of [ADR 0008](../adr/0008-social-breadth-index-from-co-play.md) point 2 and of
NET-13 ([ADR 0059](../adr/0059-time-together-counts-what-a-second-account-confirms.md)). The deposits of the guild bank
(§6) are built in M37.3 ([ADR 0060](../adr/0060-a-bank-deposit-counts-when-two-accounts-or-an-officer-saw-it.md)). The texts
of the pages (§7) are built in M37.4.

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
- The work that ran in steps still does: units of about 2,000 pairs, at most 40 records (jobs of the executor since M38.4).

## 5. Known limits

- The rule compares what accounts say. An agreement between two of them counts, and a second account that was not proved
  to be the same player counts as another player.
- A member without Accord can be contradicted by nobody: one player's word counts, and the member card and the social
  index say how much of the time it is (§7).
- Honest time that does not count: the companion has Accord and did not record it (switched off that evening, or the game
  closed before the hourly publication). A record that arrives later raises the number again.
- The newest days are not settled: the companion's record may still be on its way.
- **The sum of *Played with*.** Days already added to the personal file before this version stay as they were. From this
  version a day is added when it is 30 days old, with what counts then; a record that arrives after that does not raise it
  ([SPEC-10 Q449](SPEC-10-risks-open-questions.md)).
- Accounts are those each client has proved; a client knows its own characters at first hand.
- A client of an older version goes on showing its own numbers until it is updated.

## 6. Deposits in the guild bank

A deposit of the bank logs ([SPEC-08 §8](SPEC-08-guild-bank.md#8-logs-donations-and-money-databankloglua-uibankloglua-m54))
adds to the donations and to the guild goals ([SPEC-17 §7](SPEC-17-guild-economy.md#7-guild-goals-m139)) under the common
rules of §2, read on the bank logs: a witness is an account, nothing is written or sent, what is not confirmed stays in the
log and counts when a second log arrives. The rule of who uses Accord (MET-13) has no part in it.

| ID | Rule |
|---|---|
| MET-20 | A deposit **counts** when the records that have it are of two accounts or more, or of one account that is an officer's: one of its characters has an officer's rank in the roster of now |
| MET-21 | Any other deposit stays in the log as before and **waits**: the donations and the goals give what waits apart from what counts. A player whose deposits all wait has no place in the ranking |
| MET-22 | The rule holds for deposits of a time from a **fixed day** on, one constant, the same on every client (`BankLog.CONFIRM_FROM`, set by the release). Older ones count as before |
| MET-23 | The hints to officers (*looks delivered*, *looks paid*) are offered as before; their data say when only one player saw the entry. An officer decides anyway |
| MET-24 | The bingo square for deposits does not change: a client counts its own |

| A deposit is in the records of | Counts |
|---|---|
| one player who is not an officer | no, it waits |
| two characters of one account | no, it waits |
| two players | yes |
| one officer | yes |

**Readers** (`BankLog:DepositCounter`, `Data/BankLog.lua`):

| Reader | The rule |
|---|---|
| Donations (`BankLog:Donations`), with the ranking and the officers' *Gave* line of a requester | applies; returns the ranked players, each with what waits, and apart those whose deposits all wait |
| Guild goals (`Goals:List`, `Goals:Get`): progress, *reached*, contributors, and from the progress the demand | applies; a row gives what waits (`waiting`) and by whom (`waitingBy`) |
| The hints of the inbox (`BankInbox:Rows`) | does not apply; `suggestionByOne`, `paidByOne` |
| Bank log and money pages, the summary since the last session, the bingo square | do not apply: they tell what the logs say |

- The results are worked out at every read. The pages and the notices are told again when the bank logs, the accounts, the
  contacts or the officers of the roster change.
- A goal that was seen reached stays reached on that computer, with its day ([SPEC-17 §7.2](SPEC-17-guild-economy.md#72-the-progress-from-the-bank-logs)).

**Known limits:**

- Two players who agree, and a second account not proved to be the same player, count as two players.
- The witnesses are the records **a client may show**. An item log that an officer read goes to officers only
  ([SPEC-08 §6](SPEC-08-guild-bank.md)): a member's computer cannot see that the officer saw a deposit of items, and there
  it counts when a second player's log has it. So officers and members can see different amounts waiting, as they can
  already see different entries. The money log is for everybody ([SPEC-10 Q450](SPEC-10-risks-open-questions.md)).
- A record keeps its 150 newest entries. When an entry leaves all the records but one, it waits again unless that one is an
  officer's ([SPEC-10 Q451](SPEC-10-risks-open-questions.md)).
- A deposit that only its own player read waits until another player opens the vault while the game's log still has it.
- A client of an older version goes on counting every deposit until it is updated.

## 7. What the pages say

Nothing is shown when nothing waits and nothing was seen by one player (a zero, or minutes that round to 0.0 h).

| Where | What |
|---|---|
| Member card and social index (`UI/Social.lua`) | under the time with guildmates: *of which seen by one player* (`byOne`, carried by `Social.Build`) |
| Tooltip of the index; empty texts of the index, the group map and *Played with* | say that time counts when two players' Accord recorded it, and *confirmed* group play |
| *Donations* (`UI/BankLog.lua`) | what waits under the gold and the items, with a tooltip on the row; the players whose deposits all wait come last in every order, with no place; a line over the list when the period has deposits and none counts |
| Guild goals (`UI/Goals.lua`), page help and new goal form | what waits, in the tooltip and in the bar |
| Log: the tooltip of an entry | a deposit that waits says so |
| Inbox (`UI/BankRequests.lua`) | the two hints add *seen by one player only*; the officers' tooltip of a requester adds what of theirs waits |

A member receives an officer's item log of the tabs that their rank may view, as far as a member's own reading shows it
([SPEC-08 §5](SPEC-08-guild-bank.md#5-capture-databanklua-m51), [SPEC-10 Q450](SPEC-10-risks-open-questions.md)), so the officer is a witness there too. The
texts of a member speak of the bank logs that reach them, and for gold of an officer.
The other defaults are in [Q452](SPEC-10-risks-open-questions.md).

## 8. Tests

`Tests/test_coplay.lua`: every row of §3, both halves of MET-13, the same answer in every order, the same minutes for every
reader, and one record that moves neither the index nor the group time of the security score.

Deposits: `Tests/test_bank_log.lua` (the cases of §6, the fixed day, the ranking, every order of the records),
`Tests/test_goals.lua`, `Tests/test_bank_inbox.lua` and `Tests/test_demo.lua`.

Texts (§7): `Tests/test_bank_log.lua`, `Tests/test_goals.lua`, `Tests/test_bank_inbox.lua`, `Tests/test_social_ui.lua` and
`Tests/test_coplay.lua`.
