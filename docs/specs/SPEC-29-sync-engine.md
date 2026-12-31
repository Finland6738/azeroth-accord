# SPEC-29: The new sync engine (immutable versions, signed lists)

**Status: approved by the owner on 2026-12-13 (decisions in §14), step [M26.1](../roadmap/M26-engine-foundations.md). The addon still runs on the sync of M25: what is ready of the new engine (M26 to M29) is in the code and switched off until M31.4.** A new engine replaces the sync of M25, and the data of every member are signed: this point becomes final with the measures of M26.6. The values marked PROPOSAL are still to be measured or approved in their steps. The reasons and the alternatives are in [ADR 0048](../adr/0048-new-sync-engine-immutable-versions-lists-signed-by-each-writer.md).

[SPEC-28](SPEC-28-sync-v2.md) stays valid for the published versions until the change-over of [M31.4](../roadmap/M31-engine-changeover.md).

**How sure each statement is:**

| Label | Meaning |
|---|---|
| **FACT** | read in the code, measured, or documented by the source named |
| **MODEL** | result of a small Python model of this design (`tools/bench/sync_models/`), not of addon code |
| **ESTIMATE** | computed from measured numbers |
| **PROPOSAL** | a value to approve or to measure |
| **[game]** | only the real client can answer |

**Identifiers** all start with `ENG-`: `X` impossible, `C` conflict between requirements, `V` constraint, `F` function, `N` limit, `D` invariant of the data, `P` property of the exchange, `S` invariant of security, `T` test, `R` risk. The measures in the game are `B-…`.

## 1. The design in short

- A **revision** is one version of a record. It never changes.
- Every computer has its own **key**. It signs one **seal** for each group of its records: "these are my valid revisions". One signature covers the whole list, not one record.
- Anybody in the guild may **carry** seals and revisions. The signature proves who wrote them, so the author and the officers may be away.
- A seal lists every revision. A client therefore knows **exactly which ones it lacks**, and asks only for those, from whoever has them. An interrupted transfer asks for what is still missing.
- Each revision names the ones it replaces. Two officers who change the same record leave two revisions, and both stay until somebody writes a third that names them.
- The roster of the game says who is an officer. A signature says who wrote. The two questions are never mixed.
- While the guild is not certain, the engine waits. It sends and deletes nothing.

| Word | Meaning |
|---|---|
| **Record** | a thing the players know: a note, a page, a recipe list. Identified by set and id |
| **Revision** | one version of a record |
| **Writer** | a key, so one computer of one player. It speaks for one or more characters |
| **Session** | one run of the game on that computer: a random number of 3 bytes, new at every login or `/reload`, different from every session the saved file knows |
| **Shelf** | the group of sets that a seal covers: `now` (always in sync), `page` (when a page needs it), `officer` |
| **Seal** | the writer's signed list of their valid revisions on one shelf |
| **Leaf** | the fingerprint of a revision |
| **Line** | one writer and one shelf, as seen in the discovery (§9.2) |

## 2. What no addon can guarantee

Each line says what is promised in its place. ENG-X3, X4, X5 and X8 decide the shape of the design; the others only need honest words in the interface.

| # | Impossible | Why | What is promised |
|---|---|---|---|
| **ENG-X1** | Clients that are never online together end with the same data | There is no server. Data move only between clients online at the same time, directly or through a chain of others | They agree as soon as such a chain exists. If the last copy of a revision is lost, the gap is **shown** ("known, missing") |
| **ENG-X2** | No write is ever lost | The game writes SavedVariables only at logout or `/reload`. A crash loses everything since login | A write is safe once the file was saved **or** another client received it and saved it. After a crash a client takes its own data back from the others |
| **ENG-X3** | No deleted record ever returns, **and** clients may be away for ever, **and** deletion marks are thrown away | Whoever throws a mark away cannot recognise the old record | Two of the three: a mark is kept as long as the deleted record could come back (§8.6) |
| **ENG-X4** | Proof that somebody was an officer on a past date | The server signs nothing, and the roster shows only the present | Rights are judged on the roster of now. Older changes need the **endorsement** of a present officer (§10.4) |
| **ENG-X5** | Trust with no first contact | A newcomer must learn once which key belongs to whom, and only the game's sender name proves it | Once for each key: its owner, or who may confirm it, has to be online together with the newcomer. Not at every change, as in M25 (SYN-15) |
| **ENG-X6** | Noticing at once that somebody shows two different histories | It can be noticed only when the two meet | Both stay, the fork is reported |
| **ENG-X7** | Protection from the computer itself | Every addon reads every other addon's data, SavedVariables are plain text, the player can change the addon | Signatures protect from other **members**, not from the owner of the computer or from an addon installed there |
| **ENG-X8** | Provably strong random keys | The client documents no cryptographic source | Keys, officers' too, come from noise collected in the game, mixed with the BattleTag (owner, 2026-12-16; until then officers' keys were made outside the game, 2026-12-11). Whether that is enough is the measure B-K, **not measured yet**: nothing claims that the keys are strong. A key equal to one known in the guild is made again (§10.3). A weak member's key harms that member's data; a weak officer's key harms the officers' data until it is taken back. If B-K fails, officers make their keys outside the game again (`tools/officer-key.html`, which stays as an optional way) |
| **ENG-X9** | Never more than 2 ms in a frame | Lua cannot interrupt a native call (inflate, CBOR) or the garbage collector | Each unit of **our** work is bounded and tested, native calls are bounded by the size of their input, overruns are counted by name |
| **ENG-X10** | Deleting data on other people's computers, or hiding officers' data from a former officer who already has them | The copies are theirs | Honest clients delete; new data are not sent |
| **ENG-X11** | Exactly-once delivery, or a change of several records at once | Messages may be lost, doubled, late | Every operation may be repeated without harm; a record is the unit of change |
| **ENG-X12** | Noticing a member who hides data, if they are the only one online | Silence and "I do not have it" look the same | Found out at the next honest peer |
| **ENG-X13** | Knowing how another player's key was made | The receiver sees only 32 bytes | Nobody checks it: since 2026-12-16 a key made in the game and a pasted one have the same rights (until then our client refused a key made in the game for an officer's change). A modified client can make a weak key, and harms the trust in its own officer only |

## 3. Requirements that conflict

| # | Conflict | Way out |
|---|---|---|
| **ENG-C1** | Old backups must not bring data back, **and** the file must stay small | A revision carries its own end date, and a mark lives only as long as what it deletes. One's own records need no mark: the writer's next list is enough. A permanent mark (under 260 bytes on disk) remains only for a record without an end date whose writer never comes back |
| **ENG-C2** | All the concurrent revisions are kept, **and** queues and files have a limit | One writer normally has one open revision per record, because their later one replaces their own: the number is limited by the people allowed to write it. **Never a cut in silence**: in the model a cut brought deleted records back |
| **ENG-C3** | The origin can be checked, **and** the work stays in the frame's cap. One check takes 15.2 ms (FACT, real client), seven times the cap | Lists are signed, not records: 120–600 checks in place of 5,379. The work is cut in slices. What arrives first hand is shown at once and checked later |
| **ENG-C4** | Any peer may give data, **and** officers' data are confidential | Any member for members' data, only officers for officers' data |
| **ENG-C5** | Everybody ends with the same view, **and** the right to write is read from the roster of now. Two clients that saw a demotion at different moments would accept different changes | An officer's endorsement settles it. Until then everybody shows the earlier version, and officers see the change under *to review* |
| **ENG-C6** | M25 gets no more corrections, **and** data can be lost today: one wrong reading may delete an officer's saved salts (FACT, offline) | Decision 3 of §14, step M26.4 |
| **ENG-C7** | Simpler than M25, **and** strict guarantees for 48 data sets with rules of their own | One rule of validity for all the sets and five named policies. The engine must end smaller than today's (§7.2) |

## 4. The real constraints

| # | Constraint | Kind |
|---|---|---|
| **ENG-V1** | Lua 5.1. Whole numbers are exact up to 2^53. No threads. A coroutine cannot pause inside a native call or a `pcall` | FACT |
| **ENG-V2** | 255 bytes per packet. For each prefix a reserve of 10 messages that refills by one a second; whispers outside instances are free of this rule; the server may change the numbers | FACT ([Warcraft Wiki](https://warcraft.wiki.gg/wiki/API_C_ChatInfo.SendAddonMessage)), **[game]** for Forever |
| **ENG-V3** | The game tells who sent a message, by name. The GUID comes from the roster | FACT |
| **ENG-V4** | SavedVariables are read at login and written only at logout or `/reload` | FACT |
| **ENG-V5** | SHA-256 costs 4.8 ms per KB, 0.3 ms for each block of 64 bytes. One Ed25519 check costs 15.2 ms ([SPEC-28 §10](SPEC-28-sync-v2.md#10-digital-signatures-out-of-the-first-version)) | FACT, real client, one computer |
| **ENG-V6** | Native: Base64, CBOR, Deflate. Not native: hashes, signatures, secure randomness | FACT, API dump |
| **ENG-V7** | No unique id of a guild is documented. A missing reading happens in normal play (#683): on `v0.25.3` one was seen after a loading screen, 0.1 s long | FACT, one session |
| **ENG-V8** | In an instance or a fight addon messages may be refused, and the player must not be disturbed | FACT / owner |
| **ENG-V9** | Trial accounts cannot send addon messages | FACT (Warcraft Wiki) |
| **ENG-V10** | The same player may use two computers, with separate saved files | FACT |

**The channel is slower than M25 assumes.** M25 paces *messages*, one a second, and a message of 2.5 KB of records is five to ten packets. With ENG-V2 the real speed on `GUILD` would be about **180 useful bytes a second** for each sender. It would fit the 547 messages dropped in the session of SPEC-28 §1 (HYPOTHESIS). The plan for newcomers rests on this number, so M26.3 measures it first.

| Giving 1 MB (about 5,000 records, compressed) to a newcomer | ESTIMATE |
|---|---:|
| one provider on `GUILD` | 95 minutes |
| one provider by whisper | 35 minutes |
| five providers by whisper | 7 minutes |

So: one whisper stream for each provider, several providers at once, and the little that everybody needs first.

## 5. Requirements

### 5.1 Scope

**New:** everything between a module's "save this record" and the same record on another computer: identity of the guild, keys, rights, discovery, transfer, checks, storage, deletions, conflicts, pace, diagnostics.

**Kept:** the modules and their pages, the rules of the 48 data sets, the roster, the interface. They use the same calls as today (`Store:Put`, `Get`, `Records`, the event `STORE_CHANGED`): 77 files outside `Net/` use the Store (counted at `v0.25.3`), and changing them too would double the risk.

**Out:** the group finder of the realm and the applications of players without a guild keep their own messages; they use only the new transport.

**Not wanted:**

- no server, no elected leader, no client that the others need;
- no home-made cryptography, no cut of a list that decides what is valid;
- no switch for the player to turn the sync off ([ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md));
- no secrecy from other addons on the same computer (ENG-X7).

M25 is evidence, not a model: a part is taken over only if a requirement asks for it.

### 5.2 Functions

The tests are those of §12.2.

| # | Requirement | Met | Tests |
|---|---|---|---|
| **ENG-F1** | The author, who carries, and who authorises are three separate roles. Carrying gives no right | fully | T3, T26 |
| **ENG-F2** | Every revision shows who wrote it and that nobody changed it, also when its author is away | fully, inside X5, X7, X8 | T3, T16, T26 |
| **ENG-F3** | A missing revision can come from any peer allowed to hold it | fully | T2, T3 |
| **ENG-F4** | A client away for any time ends with the same data as the others | fully, inside X1 | T5, T15, T18, T34 |
| **ENG-F5** | A deleted or replaced record does not come back from an old computer or backup | fully, inside X1; some marks are permanent | T5, T8, T34 |
| **ENG-F6** | Concurrent changes are both kept until somebody settles them | fully for the sets with policy *review*; the others follow a fixed rule (§8.5) | T6 |
| **ENG-F7** | A cut transfer goes on with what is missing, and asks less and less when nothing can be had | fully | T2, T4 |
| **ENG-F8** | The guild is *unknown*, *confirmed*, *uncertain* or *none*. Nothing is deleted outside *confirmed* | fully | T9, T10 |
| **ENG-F9** | A refused revision is not asked for again | fully | T17 |
| **ENG-F10** | Two clients with the same seals, revisions, endorsements and roster show the same data, whatever the order of arrival | fully | T6, T19, T20, T34 |
| **ENG-F11** | Officers' data never go to a member or on `GUILD` | fully, inside X10 | T27 |
| **ENG-F12** | What is brought over from M25 is a new version of the officer who brings it, signed by them, never shown as signed by somebody who did not sign (§11) | fully | T29 |
| **ENG-F13** | The engine says the state of a record: only here, on other computers, newer version missing, in conflict, waiting for an officer | fully | T28 |

### 5.3 Limits

The traffic and time limits that the tests enforce today stay. None is raised for this work. ENG-N4a was added for a case that ENG-N4 never measured (§9.5).

| # | Measure | Limit | From | Tests |
|---|---|---|---|---|
| **ENG-N1** | Our work in a frame | 2 ms; 0 in a fight, but for security: at most 1 ms a frame, shared with the other addons that use the library (owner, 2026-12-31, Q460). One unit at most 1 ms in the real client | today; the unit is PROPOSAL; for security in a fight the offline test measures at most 0.75 ms (§6.6.1), the game was not measured | T33 |
| **ENG-N2** | Sent per client at rest, average / busiest | 100 / 200 B/min | today | T30 |
| **ENG-N3** | Sent with logins and logouts, average / busiest | 500 / 2,048 B/min | today | T30 |
| **ENG-N4** | Cost of one login for the guild, when many log in together | 10 KB | today | T30 |
| **ENG-N4a** | Cost for the guild of one login alone, after days away, with the guild events of [SPEC-30](SPEC-30-guild-events.md#64-traffic-memory-time) | 60 KB with up to 40 members online, and 0.5 KB more for each one over 40 (80 KB with 80). Measured: 43 with 40, 60 to 66 with 80 | owner, 2026-12-21 (SPEC-10 Q338, Q339) | `events_traffic` (M32.3) |
| **ENG-N5** | A change reaches everybody online | 99% within 3 minutes with 1% of the packets lost | PROPOSAL; today up to 25 minutes | T30 |
| **ENG-N6** | A newcomer sees the data of the pages they open first | 2 minutes with three peers online | PROPOSAL | T31 |
| **ENG-N7** | Memory of the engine with 5,000 records | not over today's, measured the same way. **Missed: 1.5 times** (§7.1), accepted by the owner on 2026-12-20 | PROPOSAL | T12 |
| **ENG-N8** | Saved file | at most 1.5 times today's, without the 14 days of grace and the old data kept for safety | PROPOSAL | T12 |
| **ENG-N9** | Queues, caches, waiting areas, peers | each has a number (§6.4) and a test that fills it | owner | T13, T14, T24 |
| **ENG-N10** | Guild size: full comfort / still correct | 100 / 1,000 members | owner / today | T12, T35 |
| **ENG-N11** | Calls over 16 ms caused by the engine in a 4-hour evening | 0 planned; native calls counted apart | PROPOSAL | T36 |
| **ENG-N12** | The auction lane, beside the engine and only when a member presses *Get it* ([SPEC-32 §10.3](SPEC-32-auction-house.md#103-the-limit-of-the-lane-eng-n12-q405-approved)) | one request at a time for each holder; 2 packets a second by whisper, 1 on `GUILD`; 150 KB an hour; nothing in an instance, a battleground or a fight. It does not raise ENG-N2 to ENG-N4a, which leave it out | owner, 2026-12-26 (SPEC-10 Q405); built with the switch off and held offline by M35.5 (40 and 80 online, five seeds), not tried in the game | `ah_lane`, `ah_lane_traffic` |

### 5.4 The defects of M25 as requirements

| Defect of M25 | Requirement | Tests |
|---|---|---|
| The vouched row of an author is wrong after a record expires | F3, F10: an expiry never changes or breaks a seal | T5, T34 |
| Deletions are forgotten after 60 days | F5 | T5, T8 |
| One of two officers' changes disappears in silence | F6 | T6 |
| A record missing under a newer one is never asked for, or only from its author | F3, F7 | T2, T3 |
| A cut transfer is not resumed | F7 | T4 |
| One refused record blocks its whole batch | F9 | T17 |
| An honest carrier is blamed (#666) | F1: blame only for a signature that is false | T26 |
| A missing reading resets the sync, or records are written under another guild | F8 | T9, T10 |
| Data deleted, or members judged, on one reading | F8 | T9 |
| The work falls on whoever reads first (#684–#686) | N1, N11: no read builds anything | T32, T33 |

## 6. Architecture

### 6.1 The parts

Every computer is the only one that can speak for what was written on it, and everybody can repeat what it said.

```mermaid
flowchart LR
  APP["Modules and pages"] --> FAC["Facade<br/>same calls as today"]
  FAC --> REV["Revisions<br/>and policies"]
  REV --> VAULT[("Vault")]
  REV --> SEAL["Seals"]
  SEAL --> VAULT
  GAME["Game API"] --> GUILD["Guild session<br/>and roster picture"]
  GUILD --> AUTH["Authority<br/>keys and rights"]
  WIRE["Wire"] --> GATE["Gate<br/>checks in order"]
  AUTH --> GATE
  GATE --> REV
  GATE --> SEAL
  SEAL --> GOSSIP["Gossip<br/>who lacks what"]
  GOSSIP --> EXCH["Exchange<br/>ask and answer"]
  EXCH --> WIRE
  GOSSIP --> WIRE
```

Nothing calls back up: a lower part reports with a typed event that says *what* changed. The executor of SPEC-28 §8 and the diagnostics serve all the parts.

"Never" is the rule that a test checks (T32). The interfaces are PROPOSAL.

| Component | Responsibility | Interface | Never |
|---|---|---|---|
| **Guild session** | one state of the guild, with proofs (§10.2) | `State()`, `May(action)`, `Key()` | deletes; acts on one reading |
| **Roster picture** | one numbered, unchangeable picture of the members, built in slices | `Current()`, `Member(guid)` → *officer / member / unknown / gone* | is built by whoever reads it |
| **Authority** | keys, which character each key speaks for, rights of now, endorsements | `WriterOf(key)`, `MayWrite(writer, set, revision)` → *yes / no / not known* | takes the sender for the author |
| **Revisions** | order of versions, concurrent versions, the policy of each set | `Write(set, id, body)`, `Heads(set, id)`, `View(set)` | chooses in silence in a *review* set |
| **Seals** | builds and checks the signed lists | `Sign(shelf)`, `Listed(writer, shelf)`, `Missing(writer, shelf)` | says anything about another's revisions |
| **Vault** | keeps revisions, seals, marks; versions of the saved file | `Put`, `Read`, `Iterate(budget)` | knows the network or the game |
| **Retention** | end dates, compaction, limits of each set | `Sweep(budget)` | runs outside *confirmed* |
| **Gate** | the only way in: shape → signature → key → right → policy | `Offer(message)` → *taken / wait (reason) / refused (reason)* | writes before the last check; asks for data |
| **Gossip** | beacons and lines: finds who lacks what | `Differences()` | sends records |
| **Exchange** | asks, answers, resumes; one answer for many | `Want(list)`, `Serve(want)` | trusts what it carries |
| **Peers** | who is here, what each one costs or owes | `Present()`, `Budget(peer)` | gives trust |
| **Wire** | packets, prefixes, pace, lockdown | `Send(type, data, lane)` | reads the content |
| **Facade** | today's calls on top of the new parts | `Store:*`, `STORE_CHANGED` | has rules of its own |
| **Copy of the change-over** | three things of M25, once, by one officer (§11); removed later | `Preview()`, `Copy()` | writes the old tables |

Two small services share Wire and Gate: **Ephemeral** (short-lived data sent first hand, as the group listings and the rallies) and **Direct** (a whisper with a receipt: a member's record for the officers; the messages of the modules stay on their own road, §9.3). They have no seals, because nobody carries them.

### 6.2 Four things with four lifetimes

| Lifetime | What | Guild in doubt | Change proven |
|---|---|---|---|
| **Player** | key, own revisions | kept, nothing sent | kept with the guild they were written in |
| **Guild** | seals, revisions, marks, endorsements | kept, read only | parked untouched |
| **Peer** | presence, budgets, failures | kept | dropped |
| **Transfer** | open requests, partial answers | paused | dropped: the next comparison finds the gap |

### 6.3 The four main paths, and the rules of all

- **A player writes.** Revision created and shown at once → after 5 s one seal for all the changes of that shelf → sent together with the new revisions.
- **A revision arrives.** Shape and size → is it in a seal already checked? → right → policy → Vault → event. If it came first hand and this client is inside an instance (§6.6), it is shown while its seal is still to come; nobody else believes it before that.
- **A client comes back.** One beacon → the others say which lines differ → seals of the changed lines → list of the missing revisions → asked for, the most useful first.
- **The guild is uncertain.** The Wire holds, the Exchange pauses, writes go on locally. At the return: one beacon.

Rules that hold everywhere:

1. **Any message may be dropped, at any point, with no harm but time.** So every queue may be limited, and the answer to overload is always to drop and compare again later.
2. Absence in a *peer's* data proves nothing. Only the writer's own signed list says what is valid.
3. What can be computed is never sent as a fact and never compared between clients. M25 compared fingerprints that depended on each client's own rules: the origin of three of the defects of §5.4.
4. A question has three answers: yes, no, not known yet. "Not known" waits; it never refuses and never deletes.
5. Every refusal has a reason, a counter and a decision: ask again or never.

### 6.4 Limits of every queue and cache

As they are in the code since M29.5. "Full" says what goes; the last column is the test that fills it (`Tests/test_…`).

| What | Limit | Full | Test |
|---|---:|---|---|
| Messages whose parts are not all here | 100; 8 per sender; 30 s | the new one is not taken | `engine_wire` |
| Work waiting for a frame | the executor's queue, 300 jobs | what came from others is left out: it comes again; what this client has to do itself (show, write, sign, join) is tried again a second later | `engine_live` |
| Long contents being written | no limit: they are the player's own clicks, in memory for about a second | a logout writes them at once | `engine_facade` |
| Lists being checked | 16 per sender | the next one waits for another time | `engine_gate` |
| Lists half here, in pieces | 40, 256 KB; 6 per sender; 3 minutes, saved | the sender's oldest, if it has waited 15 s for a piece; otherwise the new one is not taken | `engine_limits` |
| Contents half here, in slices | 20; 2 per sender; 10 minutes | the new one is not taken | `engine_limits` |
| Direct messages half here | 20; 2 per sender; 2 minutes | the new one is not taken | `engine_services` |
| Revisions waiting for their list | 1,000 or 512 KB, saved | oldest first; asked for again later | `engine_gate` |
| Own changes not sent yet | no limit: they are saved records | – | – |
| Send queue, control / data | 20 / 60 packets | data stop being produced | `engine_wire` |
| Lists named by others and not here | 500 | one of the sender that named most | `engine_transfer` |
| Lists told lately | 1,000 | oldest: told once more | `engine_limits` |
| Writers that speak for nobody known | 400; 100 an hour from one sender | the new one is not taken | `engine_gate` |
| What each sender did | one hour after the last word | forgotten | `engine_limits` |
| Open seals of one writer and shelf | 16 | the others wait, reported, until the writer joins them; none is dropped | `engine_validity` |
| Sessions known by a writer | 500 | the oldest are taken as known (§8.4) | `engine_review` |
| Names in a revision | 200 | the change is refused with a reason; **never cut** | `engine_revision` |
| Active keys per character | 4 heard in the last 30 days | an officer has to confirm a fifth; only the last one that asks is kept, and an officer's client confirms one a day (§10.3) | `engine_keys`, `engine_revoke` |
| Refused revisions remembered | 1,000 per guild | oldest: one more request | `engine_gate` |
| Unsolved differences remembered | 500 | oldest: one more exchange | `engine_discovery` |
| Short-lived data and direct messages from one sender | 30 a minute; 200 senders counted | the new one is not taken | `engine_services` |
| Content kept for grace | 14 days, 1 MB | oldest first | `engine_deletions` |
| Entries in one seal, those of unknown sets (§9.3) included | 2,000, in pages of 16 at most on average | the change is refused with a reason; a list over it is refused whole | `engine_seal`, `events_unknown_set` |

### 6.5 The facade: today's calls (M30.1)

`Net/Store.lua` asks `Engine/Facade.lua` for records while the engine runs, and the modules do not know the difference. The switch is `run = "on"` in the engine's own file, and it counts only in a development copy (`Config.DEV`): a published package cannot have it.

| Call | Answer |
|---|---|
| `Records(set)`, `Get`, `Count` | tables that are kept up to date, the same table for the whole session. `rev` is 1 for a first version and then the stamp: it grows, and it counts nothing |
| `Put(set, id, fields)` | the record at once, or today's words for a refusal (`set`, `id`, `player`, `guild`, `immutable`, `size`, `owner`, `authority`) |
| `STORE_CHANGED(set, id, origin, what)` | `what` is *new*, *changed*, *deleted* or *gone*. What comes from others is told in slices, and the listeners of one event may be spread over frames |
| `State(set, id)` | what today's calls cannot say: other current versions, a conflict, a version that is missing, one that waits. The pages show it from M30.4 |

Rules of the facade, each with a test (`engine_facade`, `engine_live`); what the engine asks about a version that comes is in `Engine/Rules.lua`:

- **A long content is written in slices.** Its fingerprint costs about 5 ms for each KB. Up to 600 bytes it is worked out in the frame of the click; over that the record is shown at once and written a moment later, one after the other. When a list was begun or another version came meanwhile, the revision is made again, or that list would say that it is out. A logout writes at once what is left.
- **What is shown does not go back while a version is missing.** The list that names a newer version comes before its content. Until the content is here, the version before stays, and `State` says that one is missing. This is the only case in which what is shown depends on what was shown before; it ends when the content comes, and at the next login.
- **"Not known yet" is never a no.** Many rules ask whether two characters are one player's. While the list of characters that could say so is not here, the record waits. A *no* for that reason is kept like one about a right, and looked at again when such a list changes; before, it was remembered for 30 days.
- **A deletion mark has no content.** Where a module judges a deletion by the fields of the record, it gets those of what the mark deletes.
- **The modules learn the guild when its data can be read:** the guild's number given (§10.2), the lists read, every record ready, the first picture of the roster there and a key to write with. Without one of the last two it goes on after 60 seconds. This work is also done inside an instance, so that a `/reload` in a raid does not leave the player without the guild's data. Nothing is written into today's tables meanwhile. ESTIMATE for 5,379 records: 3 to 4 seconds of work, about half a minute at 2 ms per frame. Today there is no such wait. **Measured offline in M30.6: 19 s; since M31.7 about 8 s** ([annex C §9](SPEC-29-m30-report.md#9-after-m317-2026-12-20)): the fingerprints of the others' lists, two thirds of that wait, are compared after it (§8.8).
- **A bid is heard live only if it comes at once** (M30.6). The auctions count a bid heard from its own bidder more than 30 s after the click at its arrival (AUC-05). A version counts as heard live only if it comes within 25 s of its writing (`Facade.LIVE`): a packet that got lost and was asked for comes later, and must not turn a bid made in time into one made after the end. Until M30.6 the limit was 120 s, and such a bid was lost for the seller. **Today's engine can lose it too:** there a lost packet is recovered after some minutes, past the settling of the auction. **The cost:** a modified addon that dates the signed time of its bid back by more than 25 s (120 s before M30.6) is no longer counted at its arrival, but at the time it signed, so a bid made after the end can pass as one made in time. A date moved back by 25 to 120 s was caught before M30.6 and is not now.
- **A feature that is switched off here** writes nothing and shows nothing on this client, but its engine may pass on the records of others (owner's decision, 2026-12-30: the engine stays as it is). It takes them with their signed lists without asking the switch, so they reach the guild also when their writer is offline. The rule of the module is not asked while the switch is off; who receives them asks it as always. The switches of `Core/Features.lua` belong to the build, not to the player: in a release all are on except `auctionhouse` and `memberRecipes`. Found in the simulations of the orders and the news with 50 clients, one in ten with the switch off.
- **An error in the rule of a module** costs the record that it was about; the others are shown.
- **Records that wait for each other** (a sold auction for the bid that won it, and that bid for its auction): a module that asks for a record that is here and waits for another one gets it. Who comes later sees both.
- **A set is judged whole.** When its table is made, what waits for another record of the set is looked at again, and the ends that depend on another record (an order and the crafter's part of it) are judged when all of them are there. `Store:Prune` asks the facade every hour, as today.
- **The events of today's sync that the modules wait for:** `SYNC_HELLO` once the guild was told what is here (a beacon) and the modules know the guild; `SYNC_RECEIVED` once a second for the sets that brought something; `SYNC_LOADING` from the pages. The rules of silence are today's: a fight and the pause after it, a boss encounter; an instance, a flight and a vehicle but for the raid's sets (§6.6).
- **What many see at the same moment** (the first kill of a boss) waits 1 to 5 minutes on each computer, and goes out only if nobody else's came. "The same" is an entry that is earlier, or at most 5 s later: an entry that is really earlier is always written, so the first stays the first (LEG-01). What only one character can write (its level, its profession) does not wait. At a logout what still waits is written at once, or who logs out after the kill and comes back days later would have lost it.
- **Two who change a page at the same time:** the module is told, with the event of the change, whether the version it replaces is still there *beside* the new one. With that the handbook tells the writer whose text lost, and nobody else (HBK-04). Today it compares numbers. What came before the modules knew their guild, in the first half minute of a login, is told right after it (M30.4, `TellBeside`); the module knows what it was told before, so a text that its writer dismissed is not brought up again.
- **A stamp is not a number to read.** The list of a page's revisions numbers them 1, 2, 3 as this computer saw them (M30.4).
- **What a greeting says today** (`HELLO`) and the modules need is in a record: who takes rare sightings is the field `rs` of each one's own `accounts` record, written only while the engine runs. It costs one change when the player chooses, and nothing afterwards.
- **"The one I opened".** `rev` is 1 only for a first version that is alone: two first versions written at the same time show the stamp, so that a page that keeps the number it opened sees that the record changed. A write names the version that the player had before them, also when the right to it is not known here at that moment.

### 6.6 Inside an instance (M30.2)

**The same as today** ([SPEC-02 §4](SPEC-02-network-protocol.md#4-synchronisation) point 8): in a dungeon, a raid, a battleground, on a flight and in a vehicle the exchange rests, and the sets that a raid needs while it plays go on: `raidev`, `events` (M32.2), `season`, `guildcfg`, `legacy` (`raid` in `Engine/Sets.lua`, the same list as `Sync.INSTANCE_SETS`; a test compares them) and the short-lived ones. In a fight, in the pause after it, during a boss and while the client holds messages back, everything waits. **Security is the exception to both rules since M39.2 (§6.6.1).**

| Inside | What happens (`Engine/Away.lua`) |
|---|---|
| beacons, lines, questions, claims, `WHO` of others | dropped at their type, not decoded |
| own beacons, questions, answers to others | none; what was planned or waiting in the lanes when the instance began is dropped |
| a list of somebody (`UNIT`) | the client looks only where its contents begin. Without a content of the raid's sets: dropped, with no hash and no signature checked |
| a content of the raid's sets | taken **first hand**, only from the player who wrote it (the server says who sends, the key is known as that player's); right, module and pace are asked as always. It is shown without its list |
| an own change in the raid's sets | signed and told as always, after 5 s. Its list names every change of that shelf, so those go along. The changes of the other shelf wait |
| what the player asks for by hand (the recipes of a member, the guides) | one question, again every 35 s while nothing comes; for 2 minutes the answers about those writers are taken. With a new list, one question more |
| a member's absence, messages between players | go on |
| what the modules are told | the raid's sets only; the rest is worked out after the instance |

- **First hand is today's trust**, and it lasts until the list comes: from then on the list alone decides (§8.3). A content whose writer has a newer list here that leaves it out is refused. What was heard is saved, so a `/reload` in the raid keeps it.
- **Why not the lists.** A list is told as the differences from the one before. Who looked only at the lists that bring something of the raid would miss the ones in between, and would have to ask; and in a raid of everybody who is online nobody could answer. Looking at all of them costs a signature (15 ms) for each change of anybody.
- **A content that does not fit in a message** (a line-up of 3 KB) follows its list in slices, without being asked for: who is inside cannot ask. Outside this costs nothing more, because the question is spared.
- **Afterwards** each client goes on at a moment of its own, 5 to 60 s later, like today.
- **What gets lost inside** (1 packet in 100) comes with the lists after the instance, like today.

#### 6.6.1 Security never stops (M39.2)

The owner, 2026-12-31 (Q460, [ADR 0062](../adr/0062-pages-on-request-officers-keep-everything-security-never-stops.md)): everything that security needs is done without ever stopping, on a flight, in an instance and in a fight. It is an exception to the pauses of 2026-12-04 and 2026-12-07, for these sets only (`always` in `Engine/Sets.lua`): `secwatch`, `seclabel`, `gapp`, `gblock` and the officers' confirmations of the officers' shelf (`_endorse!`), on OFFICER; the keys confirmed and revoked and the officers' confirmations (`_bind`, `_revoke`, `_endorse`), on GUILD.

| | In an instance, on a flight, in a vehicle | In a fight, after it, during a boss |
|---|---|---|
| the officers' channel | beacons, lines, questions and answers as always, but only the contents of these sets are asked for and given, also with a list that is told: of the others it brings the entry. The timeline, the notes and the trials rest: they are asked for afterwards | the same |
| a key taken back (`REVOKE`) | said and heard | the same |
| the three sets on GUILD | first hand, like the raid's sets above | the same; the message is also kept for the end of the fight, and then read as always |
| the look at the keys, every minute | as always | the same |
| an own change in these sets | signed and told after 5 s | the same, and what else waits on that shelf is signed with it |
| everything else | as above | waits, as before |

- **The client's own refusal** (a lockdown, a restriction: `Transport.Blocked`) stops security too: nothing can be sent then. What waits is told first when it ends, before every other message of its lane, and a lane that is full of others has room for it. Whether the client refuses in an ordinary fight or only with a boss is not known ([to look at in the game](../roadmap/M39-pages-on-request-security.md#m392--security-never-stops)). Where it does, security can check and save, and no code can make it send.
- **The work in a fight** is in jobs marked `always` (`Core/Executor.lua`), which the library lets run in a fight with at most 1 ms a frame for all the addons together; the others stand still. `engine show`, `engine records`, `engine roster` and `engine leaves` are not marked: in a fight the data are checked and saved, and **the pages and the notices show them after it**.
- **One unit of that work at most 1 ms.** `Tests/test_engine_weight.lua` measures every unit in a fight, for an officer of a guild of 400, and fails over 1 ms. The look at the former officers' changes gives way more often than before for this. **Its first run found a real excess**, corrected on 2027-01-01: the records of `_bind` and `_revoke` were hashed in one go (a unit of 1.15 to 1.20 ms). Now they are hashed in pieces, and because of the pauses the rank, the key and the confirmations of others are read again before each one is written. Read in the code, not measured: the name of a signed list, which a key taken back asks for, is hashed in pieces too and only once; the records of a list that goes are taken out 20 at a time.

  Measured on 2027-01-01, the longest unit in ms. *All* is the best of five looks, on the clock of the wall, with the Lua of the test computer and 0.3 ms for each block of a hash; *native* is only what the hashes and the signature checks are taken to cost:

  | Job | A blocked player: all | native | A key taken back, with the 36 good lists that one record can name: all | native |
  |---|---|---|---|---|
  | `care` | 0.497 | 0.300 | 0.475 | 0.300 |
  | `sign` | 0.641 | 0.300 | 0.748 | 0.300 |
  | `security` | 0.041 | 0 | 0.042 | 0 |

  Each look at a key taken back is another member's, of 32 records each. **In the game nothing was measured**: `/accord debug` says the worst step there.
- **Two jobs on one list.** A job of security may change a list while an ordinary job that works it out stands still. `Ledger:Relist` sees it and begins again; without that, a list whose key was revoked in the fight could come back after it. The same for the contents that waited for their list (`Gate:Retry`), for a closed list that is made again (`Retention:Back`), and for the daily sweep (`Retention:Sweep`): what it looked at before a pause is looked at again after it, and it does not stop in the middle of a table from which security takes something out.
- **A login or a `/reload` in the middle of a fight:** the engine reads its file after the fight, so security begins then.
- **What is not done in a fight:** a key announced in it is checked after it (its signature costs 15 ms, in slices), so what that key says first counts only then. Who missed a `_bind` or a `_revoke` on GUILD asks for it afterwards; the officers' channel asks at once.
- **A member's record for the officers** (§9.3) is handed whole, whatever its set: who hands it could not notice that something of it is missing there.
- **Run in the simulator** on 2026-12-31, for the first time: `Tests/test_engine_security.lua` (17 tests) and `Tests/test_engine_instance.lua` (12), all pass. The first run found one error: an officers' list told as a whole took the notes along in the pause. On 2027-01-01, with the hashes in pieces: `Tests/test_engine_security.lua` (17), `Tests/test_engine_keys.lua` (16) and `Tests/test_engine_revoke.lua` (11), all pass. Nothing was tried in the game.
- **Different from today:** a question by hand made in the middle of a fight goes out after it, not at once.

**Cost**, measured in `Tests/test_engine_instance.lua`: while the others write 60 records of other sets in 20 minutes and one comes in and asks for them, the client inside sends nothing and starts no job; each record of the raid's sets, and each message in which an officer confirms keys (M39.2), is one job (a fingerprint, about 5 ms for each KB, in slices).

## 7. Cost and size

### 7.1 Cost

ESTIMATE from ENG-V5, for a guild of 60 authors with 5,379 records. 2 ms per frame at 60 fps give 120 ms of work a second.

| Work | Amount | Work time | Elapsed |
|---|---|---:|---:|
| First complete check of the seals | 120 × 15.2 ms | 1.8 s | 15 s |
| The same with one signature for each record | 5,379 × 15.2 ms | 82 s | 11 min |
| Fingerprints of all the records, once | 8 blocks each | 13 s | 108 s |
| Lists inside the seals | 170 KB | 0.8 s | 7 s |
| A changed line, for everybody else | one check and its list | 16–20 ms | about 10 frames |
| Steady: 5 changed lines a minute in the guild | | 0.1 s a minute | 0.2% of the time |

Memory and disk, ESTIMATE: 31 bytes per record in the lists, about 90 bytes per seal and up to 1.5 KB of known sessions per writer, about 100 bytes per record for its version. The saved file does not grow (0.89 times today's, measured offline in M27.6), plus at most 1 MB of grace. During the safety period the old data stay beside it.

**The facade adds the records as tables** (§6.5), which is what today's whole store is: for 5,374 records about 12 MB in memory beside the 10 MB of the engine, so nearly twice today's (ESTIMATE from the two measures of M27.6, not measured together). That misses the goal of M30, *memory not worse than today's*. **M30.6 measured it: about four times** (35.5 MB against 8.9 for 5,336 records, offline; [annex C §5.1](SPEC-29-m30-report.md#51-time-memory-file-login)). 

**The four times were a mistake of the measure** (found in M31.7, 2026-12-20): the script kept a whole second copy of the addon alive, 15.5 MB. The right number of that day is 20.1 MB, and today's is 11.6 when the fingerprints of sync v2, which the test had switched off, are counted too. **Since M31.7: 17.5 MB against 11.6, 1.5 times** (`Tests/test_engine_weight.lua`):

| What | MB |
|---|---:|
| the records as tables, as today's store | 8.0 |
| the contents as text (§8.8) | 2.9 |
| the versions around them | 2.3 |
| the signed lists | 1.8 |
| the indexes: who lists what, where a record is, which version is shown (4.5 before M31.7) | 0.8 |
| the rest | 1.7 |

M31.7 took out what was there twice: an entry of a list is the version itself while its content is here, a record with one version has no table of its own in the index, and two indexes that nobody needed are gone. **The way out of the text was looked at and not taken:** a content that is shown as a table could be made into text again at the logout. It would save 2.9 MB and leave the goal missed (14.6 MB), and from then on the signed content would depend on a table that every module holds: one that adds a field to a record of its own would change what its author signed, and the check would throw the record away. The goal stays missed, and the owner accepted it on 2026-12-20.

### 7.2 Simpler, measured

Today `Sync`, `Store`, `Vouch`, `Manifest`, `Transport`, `Codec` and `Executor` are 8,992 lines (counted at `v0.25.3`), with cycles between them and one state table of about 60 fields. Targets, PROPOSAL:

- at most 6,500 lines for the same job, signatures included; no file over 600;
- no cycle (T32);
- each component can be tested alone, with fakes for its neighbours;
- one way in, one rule of validity for all the sets.

If M29.6 ends over these numbers, the design failed its own purpose, and that is said openly. **On 2026-12-14: 6,503 lines without the facade of M30, and one file of 1,167** (§9.5). **On 2026-12-15, with the facade: 7,961, the longest file 580.** The goal of 6,500 lines is missed; the one for a file and the other three hold. **On 2026-12-15, with the rules of the members' sets and the instances (M30.2): 8,443**, the longest file 555. It is under today's 8,992, the limit of §12.5, by 6%.

**On 2026-12-15, with the officers' sets and the group finder's messages (M30.3): 8,532**, counted as before (`Engine/` 8,029 and `Core/Ed25519.lua` 503), the longest file 555. The rule of §12.5 did not say what is counted, so on 2026-12-15 the owner was asked, and asked to raise the limit.

**After M30.4: 11,846**, with `Engine/` at 8,535 (longest file 579): 154 lines are left for M31. `Data/OwnKey.lua` (152 lines), what the page *Key* asks, is outside the count like the other `Data/` modules.

**After M30.6: 11,851**, with `Engine/` at 8,540: 149 lines are left.

**After the officers' keys in the game (2026-12-19): 11,850**, with `Engine/` at 8,539: 150 lines are left. Taking out the refusal of keys made in the game saved more lines than the BattleTag, the comparison and the stop of a copied file cost; the pages, the checks and the Guild Master's list are in `Data/OwnKey.lua` and `UI/`, outside the count like the other modules.

**After the copy of the three things (M31.1, 2026-12-19): 11,850**, with `Engine/` at 8,539: no line was added to it. The copy and its page are in `Data/Changeover.lua` and `UI/Changeover.lua`, outside the count like the other modules, and go when the change-over is over (§11).

**After the side by side mode (M31.3, 2026-12-19): 11,860**, with `Engine/` at 8,549 (longest file 580): 140 lines are left. The mirror, the comparison and the report are in `Data/SideBySide.lua` (492 lines), outside the count like the other modules; it goes with M25 in M31.5, and so do the 10 lines.

**After the lighter engine (M31.7, 2026-12-20): 11,892**, with `Engine/` at 8,581 (longest file 567): 108 lines are left. The check after the opening, the pauses and the fuller messages cost more lines than the indexes and two functions that nobody called gave back.

**After the sets of a later version (M32.1, 2026-12-20): 11,902**, with `Engine/` at 8,591 (longest file 567): 98 lines are left. The line that counts them in `/accord debug` is in `Core/Diagnostics.lua`, outside the count.

**After the guild that changes its name (M31.8, 2026-12-20): 11,916**, with `Engine/` at 8,605 (longest file 567): 84 lines are left. What moves the modules' own tables to the new name is in `Data/GuildKey.lua`, outside the count.

**After the notes of the shared blacklist (M33.1, 2026-12-21): 12 lines more**, 1 in `Engine/Sets.lua` and 11 in `Store.SETS`: 11,937 on what `main` had that day, **11,942 with M31.4**, so 58 are left. The module is `Data/GuildBlacklist.lua`, outside the count.

**After the change-over (M31.4, 2026-12-21): 11,942**, with `Engine/` at 8,610 (longest file 567), `Net/Codec.lua` at 201 and the table `Store.SETS` at 510: 58 lines are left. Between M31.8 and M31.4 other steps added 21 lines (19 to `Store.SETS`, 2 to `Engine/`), the 12 of M33.1 among them; M31.4 adds 3 to `Engine/Live.lua` (on for everybody, and the hidden values of the game never compared in its handler of addon messages) and 2 to `Net/Codec.lua` (the signal of §11.5, step 3). The signal itself is sent by `Net/Upgrade.lua`, outside the count, and goes with M25 in M31.5.

**The limit since 2026-12-15: 12,000 lines, with everything counted.** The owner's decision is to raise it; the number was chosen by the session that asked. The limits of time per frame, memory and traffic (§5.3) are not raised: more lines are more to read, not more work in a frame.

| What is counted (`wc -l`, at `cf2c0a06`, M30.5) | Lines |
|---|---:|
| `Engine/` | 8,049 |
| the signatures: `Core/Ed25519.lua` 503, `Core/Field25519.lua` 217 | 720 |
| `Core/Executor.lua` | 385 |
| `Net/Transport.lua` 1,516 and `Net/Codec.lua` 199: the messages between two players and those of players without a guild go on using them (§9.3), so they stay after M31.5 | 1,715 |
| the table `Store.SETS` of `Net/Store.lua`: the rules of the 48 sets | 491 |
| **All of it** | **11,360** |

**After the records of the guild events (M32.2, 2026-12-21): 12 lines more**, 1 in `Engine/Sets.lua` and 11 in `Store.SETS`: **11,954 with M31.4**, so 46 are left. The module is `Data/GuildEvents.lua`, outside the count.

**After the officers' register of the guild events (M32.8, 2026-12-21): 6 lines more**, 1 in `Engine/Sets.lua` and 5 in `Store.SETS`: **11,960 with M31.4**, so 40 are left. The module is `Data/GuildEventLog.lua`, outside the count.

**On `main` with M31.4 (2026-12-22): 11,961**, with `Engine/` at 8,612 (longest file 567), `Net/Codec.lua` at 201 and the table `Store.SETS` at 527 (`Net/Store.lua` lines 357 to 884): 39 lines are left. The one line more than the sum above came with the steps merged on `main` meanwhile.

**After M25 went (M31.5, 2026-12-22): 11,999**, counted as the table above says and as this section said M31.5 would: `Engine/` 8,591 (longest file 567), the signatures 720, `Core/Executor.lua` 385, `Net/Transport.lua` 1,516, `Net/Codec.lua` 201, the table `Store.SETS` 478 (`Net/Store.lua` lines 232 to 710: 49 lines of fields that only M25's sync read went, the summaries, groups and bulks) and the door of the facade 108 (the part *Storage* of `Net/Store.lua`, lines 713 to 821: `Records`, `Get`, `Put`, `OnEngine`, `IsWaiting` and the tables of the short-lived sets and the demo). So 1 line is left. `Engine/` lost 21 lines with the side by side mode and the calls that only M25 answered. **Outside the count, and said here so that nobody has to guess:** `Net/Sync.lua` (143 lines: the pause of SPEC-02 §4.8 that the engine asks, and what the modules get when the engine does not run) and the rest of `Net/Store.lua` (666 lines: who is who in the roster, the rules that check a short-lived record, the retention of the own tables, the members who left). With them the sync would be 12,808; whether they should be counted, or moved to modules of their own, is [SPEC-10 Q353](SPEC-10-risks-open-questions.md).

**After the old page Events went (M32.7b, 2026-12-22): 11,990**: the set `raidev` left the table `Store.SETS`, now 469 (`Net/Store.lua` lines 232 to 701), 9 lines less; its line in `Engine/Sets.lua` stays, so that its code number is never given to another set. Everything else as after M31.5. So 10 lines are left; with `Net/Sync.lua` and the rest of `Net/Store.lua` (still 666 lines) the sync would be 12,799.

**With the shared blacklist switched on (M33.4, 2026-12-22): 11,990, unchanged.** The step touched no line of `Engine/` or `Net/` (`Engine/` 8,591, the signatures 720, `Core/Executor.lua` 385, `Net/Transport.lua` 1,516, `Net/Codec.lua` 201, `Store.SETS` 469, the door of the facade 108); the set `bnotes` was counted by M33.1. So 10 lines are left.

**The reputation data of who is gone (#886, 2026-12-26).** #886 had added 67 lines to `Engine/` (66 in `Engine/Left.lua`, 1 in `Engine/Facade.lua`) without counting them here: `main` stood at **12,057**, over the limit. The same day the code moved, with no change of behaviour, to `Data/Departed.lua`, which uses what the engine already offered; like the other `Data/` modules it is outside the count. **After it: 11,990**, with `Engine/` at 8,591 (longest file 567), the signatures 720, `Core/Executor.lua` 385, `Net/Transport.lua` 1,516, `Net/Codec.lua` 201, `Store.SETS` 469 and the door of the facade 108. So 10 lines are left.

**After the claim of an auction scan (M35.4, 2026-12-26): 6 lines more**, 1 in `Engine/Sets.lua` and 5 in `Store.SETS`: **11,996** (`Engine/` 8,592, the signatures 720, `Core/Executor.lua` 385, `Net/Transport.lua` 1,516, `Net/Codec.lua` 201, `Store.SETS` 474, the door of the facade 108). **So 4 lines are left**: a set takes 6 at least, so the next one needs the owner to raise the limit or lines taken out elsewhere. The module is `Data/AuctionHouse/Share.lua`, outside the count.

**After the lane of the auction boards (M35.5, 2026-12-26): 11,996, unchanged.** The step touched no line of `Engine/` or `Net/`: `Data/AuctionHouse/Lane.lua` has its own prefix and its own queue, and asks `Net/Transport.lua` only whether the client may speak now and how a name is written for a whisper. So 4 lines are left.

**With the rules of each set in its module (M36.3, 2026-12-27): 11,996, unchanged.** The table `Store.SETS` is no longer written in `Net/Store.lua`: each module of `Data/` gives the rules of its sets with `Store.Define` ([annex A](SPEC-29-data-sets.md) says which one). **They still count, wherever they are written** ([ADR 0058](../adr/0058-code-layers-rules-of-a-set-in-its-module-pages-opened-by-name.md), point 6): 472 lines in the 52 calls and 2 in `Net/Store.lua`, 474 as before. The rest is as after M35.4. `python -I -X utf8 tools/check_data_sets.py` prints this count since then, so that nobody has to do it by hand. So 4 lines are left.

**With the background work in *Jobs* of the shared library (M38.5, 2026-12-29): 11,923**, 73 lines less, all in `Core/Executor.lua` (312). The library is embedded and not counted, like Ace3. So 77 lines are left.

**After the correction for many newcomers (§9.5.1, 2026-12-31): 11,997**, 74 lines more, all in `Engine/` (8,666). So 3 lines are left.

**With pages on request (M39.1, 2026-12-31): 11,993**, 4 lines less: `Engine/` 8,663, `Net/Codec.lua` 200. The order that held the rest back went away, and two functions that only the tests called (`Writer:SealAll`, `Services:Direct`) are in the tests. So 7 lines are left. The role icons (M40.1), for which 3 of them were kept, took none.

**With security that never stops (M39.2, 2026-12-31): 11,997**, 4 lines more: `Engine/` 8,674, the signatures 713, `Core/Executor.lua` 314, `Net/Transport.lua` 1,514. About 40 lines are new. The others were made free: a function and a constant of the signatures and a rate of `Net/Transport.lua` that nothing used any more, and lines of comment that were no longer true (*the engine is off*) or said nothing (*on since M31.4*). So 3 lines are left.

**With the pieces of 1 ms (M39.2, 2027-01-01): 11,996**, 1 line less, all in `Engine/` (8,673): the new lines are paid with shorter comments. 4 are left.

**Like with like, the new engine is larger than today's sync.** The 8,992 lines of M25 have `Transport`, `Codec`, `Executor` and the whole `Store` in them, and no signatures. Against them stand these 11,360, or 10,640 without the signatures: about a quarter and a fifth more. The earlier counts of this section (6,503, 7,961, 8,443, 8,532) left `Transport`, `Codec`, `Executor`, `Store.SETS` and, by mistake, `Field25519` out, and so compared a part with the whole. The first goal, 6,500 lines, is missed whichever way it is counted. What M31.5 leaves of `Net/Store.lua` besides the table is the door of the facade; that step counts it too.

**No file over 600 lines** holds for `Engine/` (the longest is 555). It cannot hold for `Net/Transport.lua`, which stays.

## 8. The data

### 8.1 A revision

| Field | Bytes | Content |
|---|---:|---|
| `set`, `id` | – | the record |
| `author` | 9 | GUID of the character that acts |
| `writer` | 9 | first 9 bytes of SHA-256 of the key |
| `stamp` | 5 | server time in 1/64 s; always higher than the writer's previous one |
| `session` | 3 | |
| `names` | 9 each | **the revisions it replaces**: the first 9 bytes of their leaves |
| `ends` | 2 | day after which it is valid for nobody; 0 = no end |
| `kind` | 1 | value or **deletion mark** |
| `body` | – | the module's fields, as today, kept as their canonical text |

Its **leaf** is SHA-256 of the canonical form of all these fields, cut to 16 bytes.

- Canonical form: one way only of writing numbers, text and keys, in byte order, the same on every client language (`Engine/Revision.lua`, and a second implementation in `tools/engine_vectors.py`). Numbers that are not whole are a mantissa and a power of two: the decimal text of the C library differs between systems.
- In memory and on disk fingerprints are text (Base64 without padding), so 9 bytes are 12 whole characters: the reason for 9 and not 8.
- *Why 16 bytes are enough:* to forge another's revision one must match a given leaf (2^128 attempts). Two own revisions with the same leaf need 2^64, and would only deceive about oneself. A name of 9 bytes that hits another's revision by design needs 2^72 attempts, and gives no more than a deletion would: the right to write that record is needed anyway.
- Nobody can name a revision that does not exist yet. So a writer can neither block future changes nor make two revisions replace each other.
- No field is derived by the receiver: two clients never compute different leaves.

**Which revisions are named.** Those the writer sees as current, those they name, and what these name in turn, as long as some seal may still list them. **What is not known counts as still listed**: only the own list of a revision's writer can say that it is out, and a computer that saw only half would otherwise bring the first version back. In practice one for each key that changed the record and did not come back to it. A name that no list holds any more stays 400 days, the newest 50 of them: the list that left the revision out may be lost by everybody who had it (an old file, a crash, a transfer that never arrived) while an older one is still around, and an officer's confirmation from an old file could do the same. Not in the records that one account writes for itself (policy *own*, but for those that need a rank): there the newest counts, whatever comes back, and they are rewritten all the time. **Still not covered:** a revision replaced more than 400 days ago, one with more than 50 newer names without a list, and a deletion whose mark is already gone (§8.6). Then the old version is shown until somebody writes the record again. **The names of what a list here still holds are never cut**: over 200 of them the client refuses the change and says why.

### 8.2 A seal

| Field | Bytes | Content |
|---|---:|---|
| guild, shelf, writer | 9 + 1 | the guild (its number, not its name: §10.2) is in the signed text, not on the wire |
| `stamp`, `session` | 8 | the seal's own moment |
| `count`, pages | 3 | |
| signature | 64 | Ed25519 on all of it, on one fingerprint of the list pages and on one of the sessions known |

**The list.** One entry of 31 bytes for each revision: set, record tag (4), leaf, stamp, session, end day. It is kept as it was signed. A record that ends does not change it, so a seal never becomes wrong with time.

- It is divided in **pages**, chosen by the first bits of the leaf: 2^k pages, the fewest that hold 16 entries or less on average, so that the largest still fits in one message. Each page has its own fingerprint: a long list is sent, checked and resumed page by page, and one change touches one page, until the list doubles.
- The record tag tells *which* record is missing, when a revision is listed and nobody has it.

**The sessions known.** 3 bytes for each earlier session whose final file this computer loaded: it is *complete*. For a session seen only through the others (a crash, a copied computer), also the last moment seen. Up to 500.

A seal **knows** a moment if it belongs to a complete session, to a seen one up to that moment, or to its own; or if it is before the moment up to which the writer gave the old sessions up.

**What is known is kept for each shelf.** After a crash the list of one shelf may come back an hour before the other's: the first must not say that the second was seen. What was written and not signed yet is saved too, and signed at the next login. If the saved list of one's own is damaged, what it knew is forgotten, so that the next one does not close the good one that others hold.

### 8.3 When a revision is valid

Four rules, the same for all the sets.

1. **A seal is closed** when a newer seal of the same writer and shelf knows its moment.
2. **A revision is listed** when an open seal **of its own writer** lists it, as it is, and no other open seal of that writer that knows it leaves it out; or when a present officer endorses it and its writer is no longer an officer (§10.4). In both cases only until its end day. Of one writer the newest 4 revisions of a record count: normally there is one.
3. **It is authorised** by the rule of its set and the roster of now, or by that endorsement. **Never by the memory** of having accepted it.
4. **It is current** when it is listed, authorised, and no other listed and authorised revision names it.

And one rule for who signs:

> A writer leaves out of their list only what **they** replaced or ended. A revision replaced by **somebody else** stays listed.

So if the other's change turns out not to be authorised, the earlier version is still there. The price is one entry and one name, 40 bytes.

**A change that was replaced, deleted or ended before any list had it** is in no signed list, so no later list can say that it is out. The computer that wrote it takes it out of its own entries when it signs. Otherwise its deletion mark, which names only an own revision and goes with the next list, would leave it alone there, and the list after would bring it back.

**An entry is only a claim until the content is here.** Anybody can sign a list that names another's revision, or that says a set, a record or a day that are not true. What counts is what the revision's own writer says, on the shelf of its set, when it agrees with the content.

| Event | What happens |
|---|---|
| Crash: the computer is back at yesterday's file, others hold today's seal | The new seal does not know the lost session. Both stay open. The computer takes its data back and signs one list with both |
| A backup of a year ago is put back | The others' newer seal knows the old sessions and leaves the deleted things out: they do not return |
| The saved files are copied to a second computer, with the key | Two sessions that do not know each other: both stay, then they are joined |
| The file is lost | New key, announced by the character. The right belongs to the character, not to the key |
| A change by somebody who was demoted at once | Not authorised without endorsement: the previous version is current again |

### 8.4 How these rules were tried

**MODEL** (`tools/bench/sync_models/validity_model.py`): random histories of five players, with logouts, crashes, copied computers, old backups, lost files, long absences, promotions, demotions and 20% of the transfers lost; then everybody meets. The judge uses what each computer really knew, which the rules never read.

| Rules | Histories | Result |
|---|---:|---|
| the first version | – | refused by an independent review: it lost data and brought deletions back in cases its own model could not see |
| the second, before its last two corrections | 4,500 | replaced revisions back in 4: old confirmations by an officer with a file from long ago |
| **the rules of §8.3 and §8.6** | 4,500 | **no violation** |
| with the names cut to two | 100 | replaced revisions back in 33 |
| with every deletion mark dropped at the next seal | 100 | replaced revisions back in 18 |
| with acceptance by memory | 100 | clients disagree in 40 |
| with replaced revisions left out of the list | 100 | data lost in 1 |

The last four show that the judge sees the mistakes. The model proves nothing about the code: its histories became T34 (`Tests/test_engine_validity.lua`, M27.3), which runs them on `Engine/Ledger.lua` and `Engine/Writer.lua`; there too each rule is switched off to prove that the judge notices. **Not in the model:** revocation of keys, the 500 sessions, the 90 and 14 days, sizes, real messages.

**The second independent review** (M27.7, 2026-12-13) was given the code and the histories, and broke them in 18 ways: two let any member delete or replace other people's records, eight lost data or brought them back, the rest gave a wrong view, locks or endless work. All are corrected, each with a test of its own (`Tests/test_engine_review.lua`). The histories had seen none of them, so they were made harder: lists that arrive one shelf at a time, changes not signed yet, records on two shelves, two computers in the same second, every list verified as a stranger would, and confirmations that must come to rest. Run that way they found four more faults, corrected too.

**8,000 more histories, with the keys and ranks of §10** (before `v0.27.0`, 2026-12-13) broke in 21: a change replaced before it was signed came back (14, see §8.3), and computers that did not know the key of a confirmation showed less without saying so (7, see §10.4). Both are corrected, each with a test (`Tests/test_engine_deletions.lua`, `Tests/test_engine_policies.lua`). The next run of new histories broke one: two computers of one key took back and wrote the same confirmation for ever (see §10.4); corrected and tested too. The run after that broke one without keys: every copy of the list that had dropped a replaced version was lost, and the old version was shown beside the new one. The rule of §8.1 was the limit, not the code: names without a list now stay 400 days in every record that more than one account writes.

**4,200 new histories with keys and ranks** (before `v0.28.0`, 2026-12-14), the first with `Engine/Authority.lua` as it is on `main`: no fault. 3,300 ran before the change of the revocations (§10.3), 900 after it. The histories make no revocation: that is tested apart, in `Tests/test_engine_keys.lua`.

**Two losses accepted openly:**

- If everybody who held a revision loses it, it is lost (ENG-X1). The seal still names it. The page shows the previous version if it is still here, marked "a newer one exists, nobody has it". After 400 days of play (not of the calendar: who comes back after a year meets the others first) its writer's computer takes it out of the list. (It was 30 days: the histories of M27.4 showed that a change was lost when its writer had crashed and the only other holder was away for longer.)
- Beyond 400 sessions with changes (months of daily play), the oldest hundred are given up: the seal carries a moment up to which every session counts as known. A crashed session that met nobody in all that time would then count as seen.

### 8.5 Concurrent revisions

Two revisions are concurrent when neither names the other. Each set has one **policy**. "First" and "newest" are always by `stamp`, then by leaf, never by arrival, or two clients would disagree.

The 48 sets of `Net/Store.lua`, by policy. [Annex A](SPEC-29-data-sets.md) has one row for each, with the shelf, who writes, the end and what happens after the author left; where a set holds more than one kind of record, the annex says the policy of each kind.

| Policy | Rule | Sets |
|---|---|---|
| **own** | one account owns the record: the newest of its revisions counts | `accounts`, `contacts`, `recipes`, `coplay`, `bank`, `addons`, `avail`, `wish`, `gstats`, `cdown`, `bnotes`, `quests`, `mentor`, `timeline` |
| **append** | written once: the first valid one counts, and a new one names nothing: of two who wrote without knowing of each other the first is right, not the last to arrive | `likes`, `ballots`, `quiz`, `motd`, automatic entries of `legacy` |
| **union** | the contents are joined | `recipecat` |
| **steps** | fixed order of states, as today | `bankreq`, `orders`, `board`, `auction`, `gapp`, `trials` |
| **review** | all stay, the interface says so, an officer settles | `onotes`, `handbook`, `guildcfg`, `ocfg`, `goals`, `news`, `polls`, `raidev`, `events` (but the sign-ups: own), `eventlog`, `season`, `builds`, `buildkit`, `gprofile`, `glogo`, `gcat`, `community`, `bingo`, `santa`, `addonpins`, `absence`, `seclabel`, `gblock` |
| none | `secwatch` is *own*, and each client shows the best three copies of a week, by a common rule ([annex A §4](SPEC-29-data-sets.md#4-study-secwatch)); `groups` and `rally` are short-lived and use Ephemeral | `secwatch`, `groups`, `rally` |

- In a *review* set one revision is shown until the choice is made, the same on every client (newest), **with a mark that there is another**. A change made while somebody else deleted the record is shown, and asks for a choice: a deletion never hides it. The same content written twice is no conflict.
- **What the pages say** (M30.4, `Engine/States.lua`, `UI/RecordState.lua`): one of four states, for a record and, as a line with the numbers at the foot of the page, for the sets that the page shows.

| State (ENG-F13) | When it is said |
|---|---|
| *two versions* | `conflict`: at once |
| *a newer version is missing* | a list names it and its content is not here; after 5 minutes, and not while contents were coming in during the last minute |
| *waiting for an officer* | a version waits for a key or a rank (not for another record); after 5 minutes, as above |
| *only on this computer* | an own version that nobody else is known to have heard of: no beacon and no line of another client said the same own list since (`Node:Held`, saved). After a minute with nobody online, after 25 with somebody |

  What lasts a moment is not said: a newcomer lacks thousands of records in the first minutes, and that is *loading*. So the states are looked at all together, every 30 seconds or a second after a change, in slices, and the pages hear one event for each set that says something else (`RECORD_STATE_CHANGED`). Not inside an instance. What waits in `later` (a ballot and its random pause) is not named.
- **To review** (M30.4, `UI/Review.lua`): the officers' page with every conflict and every late change of a former officer (§10.4 point 5). Both texts side by side, what differs bright; one click on the row, one on *Keep this one*. The version that is kept is written again by who chose it, and its author is then that officer. *Open its page* is for a third text. Where the module lets only the author write (an announcement from two computers), the page says so.
- To settle is to write a revision that names all of them. Choosing one, joining them by hand and deleting are the same operation.
- **What nobody wrote gives way** (M30.4): a default page of the handbook, as the addon makes it, loses to any other version and to a deletion, also when neither names it, and asks nothing. The module of the set says which versions are so (`blank`). Its writer's client then takes it out of its list. Without this a page that the officers had deleted came back when somebody created the default pages late.
- In the *steps* policy the losing revision is also kept until a later one names it.

The annex also fixes, for each set:

- **the shelf.** It is fixed by the protocol version. `bank`, whose sheets may be for officers only, is two sets in the engine, so that the shelf never depends on the content;
- **the end.** A set whose records are closed or removed by somebody else has an end from the start, counted from the last step: what replaces a revision ends no earlier than it (§8.6), so an open record without an end could be closed only for ever;
- **what a revision is worth after its author left the guild**: it stays until its end, it goes some days after the leaving, or it needs an endorsement;
- a member's own record for the officers (`absence`) travels as in §9.3.

### 8.6 Deletions

| What is deleted | How | Cost |
|---|---|---|
| one's own revision, same key | the next list leaves it out | nothing |
| another key's, also one's own older computer | a **deletion mark** that names it | under 260 bytes on disk, about 110 on the wire |

**A mark lives as long as something it names is still listed by somebody else and has not ended** (in the sets whose writers need a rank, 400 days more); what is not known counts as still listed. Then nobody can bring the record back, and the mark goes by itself.

- If the deleted record has an end day, the mark goes that day.
- If its writer comes back and changes their list, the mark goes.
- If it has no end and its writer never returns, the mark stays for ever. 1,000 of them are about 250 KB on disk (measured offline). The owner's data have none today ([annex A §3](SPEC-29-data-sets.md#3-marks-that-stay-for-ever)).

**What replaces or deletes a revision ends no earlier than it does.** Otherwise the old one would reappear. Our client applies it when writing; a modified client that breaks it harms that record, visibly.

| Question | Answer |
|---|---|
| A client away for 400 days | brings the old revision; the mark, the end day or the newer list refuses it |
| An old backup of *everybody's* data | the same, for each writer |
| The mark arrives before the record | kept: it names the revision, not a place |
| Nobody online has the mark or the newer list | the record is shown until one of them returns (ENG-X1) |

The sets that have no end today keep none (annex A): nothing is thrown away unless the owner says so. An end can still be added before M27.4.

### 8.7 Retention

- **A listed revision that has not ended keeps its content**, also when somebody else replaced it: if that change turns out not to be allowed, this one counts again.
- **14 days of grace.** A revision that its writer left out, or that ended, keeps its content for 14 days. So do the first and the last closed seal of each day, and every one closed by a seal of less than half its length, as the differences from the one that closed it: a thief who signs many times in a day leaves the good one. The last ten lists that each long one closed are kept too, in memory only, for who is a few lists behind (§9.3).
- Over 1 MB of such contents the oldest of the writer who has most of them go first, so that nobody can push out another's. This makes a stolen key repairable (§10.3) and lets a page show the previous version.
- "The character left" is a statement signed by an officer, with a date. Each client's own observation would differ by hours and make the views disagree. From that date the retention of each set applies (today 30 days for accounts, contacts, recipes; the quest logs go at once).
  - **In the code** (`Engine/Left.lua`, M30.2): who left is worked out by `Store:SweepLeft` as today, only on a whole roster and never while another character of the same player is here. An officer's client writes the day in `_left`, after a random wait of 30 s to 15 minutes, if nobody said it before; the day of that statement counts for everybody. **Where no officer has the addon, each client counts from its own first whole roster without them**, as today: no rule is lost for such a guild. At a return the statement is deleted, and the next leaving has its own day.
  - Their contents leave the disk after the days of grace. Their lists stay, because a line must not depend on what a client dropped (§9.2): what they name is neither missed nor asked for.
  - **Reputation data** (#886, [SPEC-07 §4](SPEC-07-reputation-social.md#4-who-left-the-guild-886)) goes at once: hidden and refused by every client, its writer leaves it out of its list (`Data/Departed.lua`), and the officer's statement `<GUID>:<day>` in `_left` is kept also after a return.
- Officers' notes stay ([SPEC-12 §5.1](SPEC-12-officer-tools.md#51-format)).
- The data of a guild the player left stay parked and untouched.

### 8.8 What is saved

One new file, `AzerothAccordVaultDB` (PROPOSAL). The engine does not write the present files.

```text
vault = { format = 1,
  key = { secret, public },                       -- plain text (ENG-X7)
  guilds = { [the guild's number] = {                -- "#123": §10.2
    seals   = { [writer] = { [shelf] = { open seals with their lists } } },
    revs    = { [leaf] = revision },
    writers = { [writer] = { public key, characters, how it is known } },
    refused = { [leaf] = reason },
    waiting = { ... }, grace, meta } } }
```

- `format` grows with each change; a newer format is opened read only by an older addon, as today. A new set is no change of the format: an older addon opens the file and keeps the lists (§9.8).
- At login the lists are checked against their own signed fingerprints, in slices. A damaged page is set aside, counted and asked for again; the rest works. **Since M31.7** only the own lists are compared before the modules know their guild; of the others' the shape is looked at (what would stop who reads the file), and their fingerprints are compared in the background right after it, with the contents. So a list damaged on disk is believed for about a minute, and then goes like before. The own ones cannot wait: what a damaged one knew must not be signed again (§8.2).
- The saved tables are always up to date: at logout only small counters are copied.
- **The form** (measure B-D, M27.6): plain Lua tables whose **contents are one text each**, the same canonical text that is hashed. With 5,374 records of the kinds and sizes of the owner's file, offline: today's form 4.96 MB of file and 12.4 MB of memory; contents as tables 1.01 and 1.46 times; contents as text **0.89 and 0.79 times**, the lists and their indexes included. A content is opened when somebody looks at it, and the fingerprint of a saved revision needs no new spelling.

### 8.9 Invariants

| # | Invariant | Tests |
|---|---|---|
| **ENG-D1** | A revision with the same leaf has the same content everywhere | T20, T26 |
| **ENG-D2** | What is current depends only on seals, revisions, endorsements, end days and the roster; never on the order of arrival, on who delivered, or on what this client accepted before | T6, T7, T34 |
| **ENG-D3** | A seal speaks only for its own writer | T26 |
| **ENG-D4** | Content leaves the Vault only when its grace is over after its writer left it out or it ended, or if it is refused by a right that is *known* | T9, T22 |
| **ENG-D5** | Two current revisions in a *review* set are always shown as two | T6, T28 |
| **ENG-D6** | No client ever re-signs another's content as its own without saying so | T29 |
| **ENG-D7** | No list that decides what is valid is ever cut in silence | T24, T34 |

## 9. The protocol

### 9.1 On the wire

- **Two prefixes**, `AzAccord3` for control and `AzAccord3d` for data (names are PROPOSAL). The rule of one packet a second is for each prefix, so a long transfer never delays a question. Not more than two: the Wiki warns that too much data on several prefixes can disconnect the client.
- **The unit of cost is the packet of 255 bytes**, not the message. Everything that repeats fits in one packet. No message is over 6 packets: losing one packet loses the message.
- Header in clear: the version `3`, one letter for the type, the number of the message and of the part: an unknown type or version is dropped before decoding.
- Everything in a fixed binary form; a content is its canonical text (§8.1), so it needs no CBOR. The whole message is deflated when that is shorter, and then written as text with nearly every byte as it is: every byte is moved by 97 first, and only four of the 256 take two characters, never the zero, which numbers are full of. Which bytes the client really carries is measured in M26.6; the way back is Base64.
- In a fight, as today, but for security (§6.6.1): control and data wait, nothing is prepared, and the answers that were planned are dropped. In an instance the same, but for what a raid needs (§6.6). (The first code went on preparing them: they went out minutes later, when somebody else had said the same.)
- **What can be worked out is not sent.** A content that travels with its list has no entry in the message: the receiver makes it from the content, and the signature says whether it is right (but for the sets of a later version, §9.8). The same for the names of what it replaces, for the GUID in the id of what a player writes about themselves, for the writer, and for every count that is zero. That is about a quarter less for a change.

**In the code** (`Engine/Wire.lua`, M29.1): the text is **23.6% shorter than Base64** on 3,000 random bytes (the goal of B-C was 15%; the bytes that the client carries are still to be measured in the game). Each prefix rests by itself for 2 s when the client refuses a packet, and control goes first, so a transfer that the client slows down never stops a question. What waits for a player who went offline is dropped at the first refusal. The numbers of the messages begin anywhere at each login: with numbers that begin at zero, the half message of before a `/reload` and the first one of after it could be put together.

| Message | Channel | Content | Size |
|---|---|---|---:|
| `INTRO` | `GUILD` | public key, character, version, signature of "this key speaks for this character in this guild" | 1 packet |
| `WHO` | `GUILD` | the first bytes of keys whose contents are here and whose character is not known: their owners announce them again | 1 packet |
| `BEACON` | `GUILD`, `OFFICER` | 40 sums of 3 bytes over the lines of that audience: on `GUILD` 20 for the shelf `now` and 20 for `page`, the officers' shelf only on `OFFICER`; and whether a page is open here | 1 packet |
| `LINES` | `GUILD`, `OFFICER` | for the sums that differ: writer (4), shelf, newest stamp, short hash (3) | 13 B per line |
| `WANT` | `GUILD`, `OFFICER` | lines or single revisions that are missing, and what is held | 1 packet, normally |
| `UNIT` | `GUILD`, `OFFICER`, whisper | seal, changes of its list or whole pages of it, revisions, or a slice of one large revision | 1–6 packets |
| `CLAIM` | `GUILD`, `OFFICER` | "I answer this request": before every answer by whisper and every long one, and whether the contents go by whisper. The later one counts; at the same moment the lower GUID goes on | 1 packet |
| `EPHEM` | `GUILD`, whisper | short-lived data; by whisper to who asked | 1–2 packets |
| `DIRECT` | whisper | messages between two players; one that does not fit goes in parts, at most 8, about 8 KB deflated | 1–48 packets |
| `REVOKE` | `GUILD` | "this key of mine is not good any more" (M30.4): the writer, the moment, the names of its last good lists. Only after a click of the player, and again to who comes in, until enough officers wrote it down | 1 packet, normally |

Ten types, in place of the summaries and requests inside `HELLO`, `BHELLO`, `DIGEST`, `REQ`, `REC`, `NACK`, `MANIFEST` and `OHELLO`.

### 9.2 Finding who lacks what

A **line** is one writer and one shelf: the newest stamp and a hash of the open seals. All the clients know all the lines of their audience, also of shelves whose content they do not hold. So **what a client chose not to download never looks like a difference**.

A line must not depend on what one client happens to know:

- it needs a seal whose signature is right, **not** a key already confirmed. A newcomer that cannot judge a writer yet still has the line; only the view waits;
- the public key travels with the seal when it is asked for;
- refused revisions, rights and choices never change a line, and neither does a writer whose character is not known here: clients that hold the same lists would differ for ever.

```mermaid
sequenceDiagram
  participant N as Newcomer
  participant G as Everybody on GUILD
  N->>G: BEACON
  Note over G: those who differ wait a random time;<br/>whoever hears the answer stays silent
  G->>N: LINES of the sums that differ
  Note over N: now it knows every writer it lacks,<br/>and the others know what only N has
  N->>G: WANT, all in one message
  G->>N: UNIT, each from whoever answers first
  N->>N: checks seals, compares the lists
  N->>G: WANT, only the single revisions still missing
```

**An announcement is one packet, and can get lost.** Then a client has contents and does not know whose they are, or does not count what an officer confirms, until the next login of that player. So it asks with `WHO`, with waits that double up to 6 hours, and the owner announces the key again. (Found by a test with 20% of the packets lost: without it 3 guilds of 8 never came in step.)

**The shelf `page` is in less of a hurry.** (Here it is about the lists. Which contents a client then asks for: §9.3.1.) While nobody has a page open, its differences are talked about once in five minutes by the whole guild, so that one answer serves all who came in meanwhile. Who opens a page says so in the beacon and is answered at once; going from page to page says it once in five minutes, because the beacon is the same for all the pages. A change made while one is here arrives at once in any case.

**A message of lines says whole sums**, so what is not in it is known to be missing. A sum with more than 80 lines goes in parts, and each says from which line to which it speaks. (In the first code such a sum did not fit in a message and was never said: a member who invents writers could have closed a twentieth of the guild that way.)

Four rules keep it quiet:

1. **Silence if somebody already said it.** A client sends its beacon at a random time, and not at all if it heard two equal to its own from two *different* senders. The interval grows from 2 to 20 minutes while nothing changes, and returns to 2 when something does (Trickle, [RFC 6206](https://www.rfc-editor.org/rfc/rfc6206)).
2. **Random waits of exponential shape** before an answer: few answer early, the others hear it and stop.
3. **One question for everything**, after a short wait to collect; what is to be asked in the next moments goes with it; who hears somebody else ask the same counts it as asked, and waits for that answer.
4. **An answer is made one message at a time, as late as possible**, and leaves out what somebody else said meanwhile. Who asks for a list that everybody was told in the last 10 seconds gets no other answer: the question was already on its way. Each provider makes at most four long answers at a time, and the next one free takes the next. A list of four entries at most is always told whole: it costs the same as its differences, and serves everybody.

**A difference that was talked about and not solved is remembered**, and waits 5 minutes, then 10, then 20, up to 6 hours. It wakes nobody meanwhile. But who comes in again after a crash looks exactly as before, and all who come for the first time look the same: so the first two beacons of a login say that they are, and then the difference is talked about as if it were new, once in two minutes for each sender. (Found in M29.4: without it a client that had crashed a few times waited for hours.)

After an hour without a beacon of its own a client sends one anyway (less often over 100 members, so that the guild stays under two a minute): nobody can keep the others silent with false beacons. This hourly beacon is **not** in the model; it adds about 4 B/min per client at rest (ESTIMATE).

| Wait (PROPOSAL, from the model) | Value |
|---|---:|
| first beacon after a login | 10–30 s |
| before `LINES` | up to 25 s |
| before `WANT` | up to 20 s |
| before `UNIT` | up to 50 s on the channel, 15 s by whisper |
| between the claim of a long answer and its first message | 3 s: two who claim at the same moment hear each other first |
| ask again if nothing came | 40 s, then doubled up to 20 min; about a list that somebody only named, 6 times |
| a list that was told, told again unasked | 60 s, then doubled up to 6 h |
| an officer's client, before it confirms a new key | 30 s to 15 min: the others hear the first two and stop. At most 30 keys at one look, about once a minute, those that waited longest first (§9.5.1) |

### 9.3 Getting a revision

- The seal comes first. It is small, and from then on the client knows the full list: what is missing has a name.
- **Only differences travel:** "from the list you have, take out these, add these". The signed fingerprints of the pages tell whether the result is right; if not, the whole list is asked for. When the list that the other has is not kept here any more, what was written after it is sent: nearly always that is all.
- **A long list is not told to who did not ask.** Who finds that others lack it only names it (`LINES`); who lacks it asks, and one or two askers get it by whisper, four times as fast as on the channel. While what was asked for is coming, nothing is asked again.
- **A whole list over one message goes in pieces**: a head (key, signature, sessions known, the fingerprints of the pages), then its pages, one message each, when the lane has room. A page has 16 entries on average at most, the largest seen with 2,000 entries under 1,100 bytes. Every page can be checked alone, so it counts whoever sent it, and an invented one spoils nothing; only who sent the head answers for the signature. The pieces are saved, for three minutes, so a `/reload` in the middle goes on. At most 40 lists half here, 6 of one sender, 256 KB; when a sender has six, the one that has waited longest for a lost piece makes room. (In the first code the pages were all put in the lane at once and those that found no room were never sent: a list of 600 entries, or one with 390 sessions, reached nobody.)
- **What only an officer's confirmation holds** (§10.4) is in no list of its writer. It is asked for and given like the rest of that writer's shelf. (In the first code nobody asked for it: a newcomer would never have seen a page that a former officer had taken out.)
- `now` shelf: answers on `GUILD`, one serves everybody.
- **Who lacks a part of a list does not answer a question for *all* of it** (§9.5.1): it would give what the asker has already, and its claim would silence who has the rest. When two questions for *all* brought nothing (nobody here has everything, or an older version answers), the next ones name what is missing, 60 at a time: only who has some of it answers a name.
- **When something that was missing comes, the rest is asked for within 5 minutes at most** (§9.5.1): somebody here has it. Within 40 s was tried: about the same time to be in step, and twice the traffic.
- **Only what is missing is asked for and sent** (owner, 2026-12-31). *All* is asked for only when more than half of a list's contents are missing; otherwise by name, 60 at a time. Who has an older list gets the differences. When they do not fit in one message, they go **list after list, as the writer signed them** (the last ten are in memory), each in one message on the channel, after a claim, so that only one client answers. The whole list goes to who has none, and to who is further behind than those ten.
- `page` shelf: `WANT` on `GUILD`, the first to answer says `CLAIM`, the data go by whisper. With three askers or more, on `GUILD`. **A claim by whisper does not silence who is about to answer on `GUILD`** (M31.7: one bit more in `CLAIM`): who got a content late had heard two askers only, said that it answers them, and stopped the one who would have answered eighteen; these asked again a minute later.
- **A message of contents is filled by what it weighs deflated** (M31.7), not by the size of the contents: up to five times the room of a message is tried, and from then on as much as fitted the last time. Contents that are like each other (the gear sets) go many at a time; a content goes in slices only when it does not fit even so. The form of the message is the same.
- **A set that this version does not know** (M32.1): what travels of it, and what happens to its list, is in §9.8.
- A list that waits for its packet here is not sent when somebody else has just said the same one to everybody (M31.7).
- `officer` shelf: everything on `OFFICER`, or by whisper between officers if the measure B-O fails.
- **A member's own record for the officers** (today a declared absence) is a revision on that member's `officer` shelf. The member can neither hear `OFFICER` nor announce the line on `GUILD`, so the client hands seal and revision by whisper to one officer of the roster, and repeats, with growing waits, until that officer's client confirms with a `DIRECT` receipt. From there it is officers' data like the others. The client looks in the roster, at that moment, that who receives it is an officer. What does not fit in one message goes the next time: the receipt says that the first part is there. A record that the officer cannot take now gets no receipt, and is handed again.
- **Short-lived data** (group listings, rallies) are said once by their author, and by whisper to who asks for what came before them: the questions and the limits are today's (`GASK`, [SPEC-13 §6.7](SPEC-13-action-center-notices.md); `RASK`, [SPEC-14 §9](SPEC-14-calendar-raids-season.md)). Nothing of them is kept in the engine: they are in `Net/Store.lua`, with the rules and the ends of their modules. (Until M30.3 the engine said them again every 10 minutes and to who came in, and did not answer the questions: the refresh button brought nothing, and each login brought everybody's answer to a rally on `GUILD`.)
- **The messages between two players** (a vote and its receipt, the answer to who wants to join a group, the quiz, an application) stay on the road of today, `Net/Transport.lua`: its saved queue, the spelling of a name that works, the hidden *not found* lines of the game. Decided in M30.3, in place of `DIRECT`. So two roads leave a client, and one order matters: who was accepted in a group must not read first that it closed. What is said to everybody about a listing therefore waits for the answers (`GAPP`) that are still in that queue, 10 seconds at most. The engine's own whispers use the same spelling and hide the same lines. `DIRECT` carries a member's record for the officers.
- **A content over one message** (about 1.4 KB: a catalogue, a page of the handbook, a logo, a tab of the bank) is deflated and goes in slices, one in each message, at most 24. The receiver puts together the slices of one sender, at most 2 contents of each sender and 20 in all, and only of contents that a signed list names and that are missing here; then it checks the content like any other. When some slices are lost the next question brings them all again, and those that are here stay. (Missing in the first code, where such a content never travelled. The tests of the modules found it.)
- A newcomer takes different lines from different peers, at most one stream from each.
- Order: keys and endorsements, then `now`, then the pages that were opened; newest first. The order has no effect on correctness. (From M30.1 to M39.1 the first page brought the rest of the shelf after it, and an order held that rest back. There is no rest any more: §9.3.1.)

**Each revision can be checked alone:** its leaf is in a signed list. It is written at once, without waiting for the rest.

#### 9.3.1 Pages on request (M39.1)

**The owner's rule** (2026-12-07, again on 2026-12-31): a client loads what its player opens, and nothing else. [ADR 0062](../adr/0062-pages-on-request-officers-keep-everything-security-never-stops.md) has the reasons and what was left out.

| What | When it is asked for |
|---|---|
| The signed lists of every writer, both shelves | always, as before: a list is signed whole, so it cannot be asked for in part |
| The sets of the shelf `now` | always, as before |
| The old contents of a set of the shelf `page` | after a page that shows it (`Shell.PAGE_SETS`) or reads it (`Shell.PAGE_READS`) was opened in this session |
| `gprofile` and `gcat`, the guild's profile and its choice of the catalogue | always, by every client, without a page (`everybody` in `Engine/Sets.lua`; the owner, 2026-12-31). The logo, `glogo`, stays on request |
| The same, for the card of a member | only what the keys of that member's account wrote |
| What is written while this client is online | at once, of every set (`node.fresh`): it goes once to everybody, and the notices need it |
| Everything on the shelf `page`, on an officer's client | slowly: at most 30 contents in a minute, always by name, and only what no page of the officer asks for |

- **The two sets that everybody asks for** (M39.2). A player without a guild asks **one** member about the guild ([SPEC-25 §6.2](SPEC-25-guild-discovery.md#62-who-answers)), and only that member can answer: without the profile it keeps silent, and without the choice of the catalogue it answers no automatic question. They stay on the shelf `page`, which the protocol fixes. They are no opened page: their lists are in no hurry, and the page *Profile* still asks and says that it loads. An officer's client, which keeps everything anyway, names them before the rest and does not wait for them: a profile that nobody online has would stop the slow loading of that writer.
- **What is here stays.** Nothing saved is deleted, and a set that is not opened in the next session is not asked for again.
- **A page names every set that it reads.** Before, a forgotten one came all the same.
- ***All* is asked for only when all of it is wanted** (§9.3). A question for *all* is answered with every set of that writer's shelf. Who lacks something that it does not want asks by name, 60 at a time, also for more than half of a list.
- **The names go round.** When the contents that were named did not come, the next question about a page names the ones that follow the last named, also in a short list and when an officer's client names only 30: what nobody online has would hide what somebody has. Who asks and who hears another one ask use one rule for what is named (`toName`).
- **Who lacks a part does not answer for *all*, whether it wants that part or not.** Nearly every client now holds a part of each list and does not miss the rest. If it answered, its claim would silence the one who has everything. (Proved by a test that failed before the correction.)
- **An older client beside this one** (`v1.0.x`) asks for *all* of a page for ever, and perhaps nobody online has everything. The third time in an hour that the same one asks for a list, who has a part of it answers with that part.
- **"The guild has none"** is said of a set only when no list names one that is missing here (`Sync:Lacks`). Of a set whose page was not opened, only some minutes after the login.

**No message, saved data or signature changed.**

**Traffic**, in a guild where people come and go: 30 clients, three of them officers, who know the lists already; officers and one member in four hold all the contents. For 30 minutes somebody logs in or out all the time, and who logs in opens one page after half a minute (`Tests/test_engine_pages.lua`).

| Seed | B/min on average, everything after the first page | Only the page | The page is here for half of them / for 9 in 10, before | Only the page |
|---|---:|---:|---|---|
| 1 | 8,240 | **2,486** | 30 s / 210 s | 90 s / 180 s |
| 2 | 6,844 | **2,869** | 90 s / 300 s | 90 s / 210 s |
| 3 | 5,559 | **1,137** | 30 s / 210 s | 30 s / 120 s |

In all 2,477 KB instead of 9,557, 74% less. The busiest client sent less on two seeds (10,036 and 5,714 B/min instead of 21,914 and 19,559) and more on one (22,777 instead of 17,036).

**These are the numbers of the trial, not of the finished code.** The right columns were measured on the engine as it was, with the test's clients asking for the sets of one page only: so without the officers' slow loading, which adds to them, and without the names that go round.

**The finished code**, measured on 2026-12-31 with seed 1 only: **1,070 B/min** on average, 3,517 for the busiest client, 652 KB in all, of which 534 by whisper. 30 pages were opened and 26 were whole at the end; half were here after 30 s, 9 in 10 after 120 s.

**Not measured:** the finished code with the other two seeds; the memory of the last lists (`Retention.recent`) with real sizes; anything in the real client. `Tests/test_engine_pages.lua` passes (13 tests, 2026-12-31); `Tests/test_engine_members.lua` and `Tests/test_engine_transfer.lua` were not run on this version.

### 9.4 Interruptions

| What happens | Effect |
|---|---|
| Provider gone, packet lost, `/reload` of the receiver | What arrived is kept. The next `WANT` names only the rest |
| A revision that is in no list here | Dropped, **with no blame**: the sender may have another list, or the packet with the seal was lost |
| A seal with a false signature | Dropped and counted against the sender: nobody honest forwards a seal without checking it |
| Nobody has a revision | It stays "known, missing", with its own doubling wait up to 20 minutes, also when new peers come. After 400 days its writer takes it out |
| The same refused revision comes again | Known as refused: not asked for, not checked again |
| An officer's right is not known yet | The revision waits, saved. No new transfer when the right is known |
| Queue full | Dropped. The next beacon finds it |

No acknowledgement, no negative answer, no list of who holds what, no chosen provider (the receipt of §9.3 is the one exception, because nobody else can notice that gap). The state of a transfer is the list minus what is held, so it survives anything.

**A request ends** when the revision is taken, refused for a lasting reason, replaced, or ended. Repetitions without a result double their wait.

### 9.5 Traffic

**MODEL** (`tools/bench/sync_models/gossip_model.py`), in the scenario of `Tests/test_sync_sim.lua`: 50 clients, 45 minutes with a login or logout every 30 seconds, a mass login, 25 minutes at rest; 1% of deliveries lost, 1 packet a second. A changed line weighs about 110 bytes of seal and list, plus for each changed revision 30 bytes of heading and its content: the tiny records of that test give about 260–310 bytes, ordinary ones 310–450.

| Measure, B/min | Limit | M25 (FACT, its own simulator) | 310 bytes, 5 seeds | 450 bytes, 3 seeds |
|---|---:|---:|---:|---:|
| churn, average | 500 | 334 | 381–404 | **518–644** |
| churn, busiest client | 2,048 | 1,072 | 667–780 | 976–1,273 |
| mass login, KB per login | 10 | 8.8 | 2.0–3.5 | 3.1–5.8 |
| everybody in step after it | 25 min | 956 s | 35–393 s | not noted |
| at rest, average | 100 | 79 | 2–3 | 5–13 |

| Other runs | MODEL |
|---|---|
| A change reaches all 50, 1% lost | half in 49 s, 99% in 109 s, worst 177 s |
| the same, 5% lost | half in 52 s, 99% in 154 s |
| One client can **never** accept one writer, at rest | 2 B/min on average, 21 the busiest. Without the memory of unsolved differences: 45 and 254, over the limit |
| 5% lost, 310 bytes, churn | 488–550: at the limit and over |

**What this says:**

- At rest, for the busiest client and after a mass login the design is clearly better than M25.
- **The average during continuous logins is worse than today's, and with ordinary records it goes over the limit.** It is the price of the signature (64 bytes for each changed line) and of the list entries. It is the weakest point of the design (ENG-R5).
- A denser text form than Base64 takes about 20% off: 310 bytes then cost 303–323, and 450 cost 459–485, inside the limit. So the measure B-C is **needed**, not a refinement.

The model was **not** a fair race with M25: it has no lockdowns, no officers' channel, no codec, and everybody wants everything.

**MEASURED on the real code** (M29.6, 2026-12-14; `Tests/test_engine_traffic.lua` with `--long`, allowed by the owner): the same scenario, two records written at each change, five seeds for each row. Each client leaves every ten minutes: no real guild does.

| Sent per client while people come and go, B/min | Limit | M25 | New engine, average of 5 seeds | Each seed |
|---|---:|---:|---:|---|
| any day, tiny records, as M25 was measured | 500 | 334 | **235** | 240, 248, 213, 230, 243 |
| any day, ordinary records (about 250 bytes more) | 500 | not measured | **400** | 338, 420, 476, 446, 319 |
| **the first day of a guild** (no key was ever seen) | 500 | has no such day | **460** | 443, 469, 441, 435, **513** |

| Other measures, the worst of the 15 runs | Limit | M25 | New engine |
|---|---:|---:|---:|
| the busiest client, B/min | 2,048 | 1,072 | 1,392 on a first day; 730 on any other |
| one login, when everybody logs in within two minutes, KB | 10 | 8.8 | 2.9 |
| everybody in step after it | 25 min | 16 min | 11 min |
| at rest, average, B/min | 100 | 79 | 1.5 |
| a change reaches everybody, 1% of the packets lost (30 clients, 3 seeds, 3,600 deliveries) | 99% in 3 min | up to 25 min | **99% in 95 s**, the last after 6 min |

**One login alone, after days away, is another case and costs more** (measured on 2026-12-21 for M32, 40 clients, two seeds): 2 KB when nothing was written meanwhile, **9 to 12 KB when 30 members changed one small record each**. Nobody else asks at the same time, and every list that changed has its signature to bring. The table above is about logins together. What the guild events add: [SPEC-30 §6.4](SPEC-30-guild-events.md#64-traffic-memory-time); the owner gave this case a limit of its own (ENG-N4a, Q338).

**The verdict: one seed of fifteen is over the limit (513, on a first day).** The criterion of M29 asks for every one of the five, and the two rounds of tuning are used. The work stopped, and the owner accepted it as it is for `v0.29.0` (2026-12-14). **The limit is not raised:** it stays 500, and it is measured again in M30.6.

| Round | First day | Any day, ordinary records | Any day, tiny records | What changed |
|---|---:|---:|---:|---|
| before | 672 | 508 | 372 | – |
| first | 530 | 460 | 284 | what can be worked out is not sent (§9.1); nothing is prepared in a fight |
| second | 460 | 400 | 235 | zeros cost one character, empty fields nothing; longer waits (§9.2); no answer to a question that was already on its way |

**A newcomer, 5,379 records of 60 authors, about 1.4 MB sent** (`Tests/test_engine_newcomer.lua`, one seed, whispers at 4 packets a second, which M26.6 still has to measure):

| Members online who have them | All the lists | The first page (300 records) | Everything |
|---:|---:|---:|---:|
| 1 | 438 s | 528 s | 36 min |
| 3 | 234 s | **252 s** | 14 min |
| 5 | 182 s | 206 s | 10 min |

That run wanted the first page **only**, and the rest afterwards, which is what the addon does since M39.1 (§9.3.1). From M30.1 until then a page opened the whole shelf, so M30.1 measured that, with the same seed:

| Members online who have them | First page, without an order | First page, in the order of §9.3 | Everything |
|---:|---:|---:|---:|
| 1 | 1,920 s | **450 s** | 32 min |
| 3 | 748 s | **280 s** | 14 min |
| 5 | 586 s | **220 s** | 11 min |

**Where the new engine is worse than today's, or misses its own goals:**

- **The goal ENG-N6 is missed**: with three members online the first page is whole after 4 minutes, not 2. The lists of all the authors come first, and they alone take nearly 4. It is the goal of a guild with 90 records for each author; the limit was a PROPOSAL. **Still missed after M30.1** (280 s with three members, in the order of §9.3): only fewer or shorter lists would help.
- **The first day of a guild** costs twice an ordinary one, and is at the limit. It happens once, at the change-over of M31.4, when everybody is online together.
- **The busiest client** sent more than with M25 in one run of fifteen: the one that answers the newcomers of a first day.
- **The size** (§7.2): 6,000 lines in `Engine/` and 503 for the signatures are already at the 6,500 that were the goal, and the facade of M30 is still to come. `Engine/Exchange.lua` has 1,167 lines against the 600 for a file. Today's sync has 8,992 without signatures. **With the facade (M30.1): 7,961 lines, signatures included: the goal is missed by a fifth.** No file is over 600 any more: `Exchange.lua` is three files (what is asked for, `Answers.lua`, `Incoming.lua`), the facade two (`Rules.lua`).
- **Ordinary records** cost more than the tiny ones of M25's measure; M25 was never measured with them, so nothing is claimed here.

**Not measured:** 1,000 clients that log in together (in M29 a long test that was not run; for what came of it see §9.5.1); M25 again in these same runs (its numbers are those of `v0.25.0`); anything in the real client.

**M30.6, the whole addon on the engine** ([annex C](SPEC-29-m30-report.md)): the ordinary traffic holds (402 B/min, one seed of 50 clients); **a large publication of one officer and one login with a long recipe list exceed their limits**, and no round of tuning was spent on them. The owner accepted that for `v0.30.0` (2026-12-16); the limits stay. The long test on five seeds was not run again.

**M31.7, the two that exceeded their limits** (2026-12-20, [annex C §9](SPEC-29-m30-report.md#9-after-m317-2026-12-20)): one login with a long recipe list costs 8.3 KB (limit 10), and the fullest kit of gear sets arrives. **The first exchange of the gear sets is better and still over its limit on average**: 666 B/min on three seeds (618, 752, 629; 713 before), limit 620; the busiest client 2,563 (3,078 before), limit 3,072. What is left is the guides of the kit, which every client with a page open takes: about 10 KB for each player, once. **Accepted by the owner on 2026-12-20**, with the memory (§7.1): the guides stay in the same set, the limit does not change. *Since 2026-12-29 the limit is 670 B/min, on the average of three seeds (owner's decision, [SPEC-10 Q115](SPEC-10-risks-open-questions.md)).*

#### 9.5.1 Many newcomers at once (2026-12-31)

**Measured only in the simulator, not in the game.** The scene: 20 members who know each other, three of them officers; the others (200, 400, 700 or 1,000) are newcomers who log in one every half second. Every newcomer has a key that the officers have to confirm (§10). *In step*: every client holds the same lists and the same contents.

**What was wrong**, each cause proved with small runs of its own:

1. **It stood still.** A question for more than 60 missing contents says *all*. Who lacked the same contents answered it too, with what everybody had already, and its claim silenced the only one who had the rest. With 60 clients and a list of 300, half of it missing, the author sent nothing more while the others sent the same contents thousands of times.
2. **It was slow.** An officer's client wrote all the confirmations that were due at once, about once a minute. Over 43 new entries the differences do not fit in one message, so the whole list went out in pieces, every minute, and was out of date before it was whole. The other officers did not see it in time and confirmed the same keys again. With one officer and 20 clients everybody follows at 20, 30 and 40 confirmations a minute; at 50 and 60 nobody does until it ends.
3. **The last ones waited up to 20 minutes.** To hear the question of another doubled one's own wait. Who then lost a part of the answer waited for a long time without having asked anything.
4. **Whole lists went to who lacked a little.** A question about contents also says which list the asker has. Who was two or three lists behind got the whole one, in pieces, by whisper, often from two clients: 86 whole lists in five minutes with 400 newcomers, and 419 when the rest was asked for sooner. In a small run, three lists of 30 behind cost 27 KB; now 1.1 KB.

**The correction** changes no message and no saved data:

- who lacks a part of a list does not answer a question for *all* of it (§9.3);
- after two questions for *all* that brought nothing, the next ones go by name, 60 at a time, and one that was heard from somebody else counts too (§9.3);
- when something that was missing comes, the rest is asked for within 5 minutes at most (§9.3);
- only what is missing is asked for and sent: contents by name, lists one after the other (§9.3);
- an officer's client confirms at most 30 keys at one look (§9.2).

**Before and after** (1% of the messages lost; looked at every 300 s after the last login, so 1,200 s means between 900 and 1,200). Two confirmations for each key are enough; what is over that is written in vain.

| Clients | Seed | In step, before | In step, after | Confirmations, before | after | KB for each newcomer, before | after |
|---|---|---|---|---|---|---|---|
| 220 | 13 | 1,200 s | 1,200 s | 446 | 443 | 0.6 | 0.6 |
| 420 | 13 | 1,200 s | 1,200 s | 848 | 854 | 2.3 | **0.6** |
| 420 | 14 | 1,200 s | 1,200 s | 867 | 851 | 1.8 | **0.7** |
| 420 | 15 | 1,200 s | 1,200 s | 854 | 846 | 2.4 | **0.6** |
| 720 | 13 | 3,600 s | **1,200 s** | 2,019 | **1,485** | 2.6 | **1.3** |
| 1,020 | 13 | never: still at about 1,758 of 2,825 | not run yet | 2,825 | – | 2.5 after 3,300 s | – |

With 720 clients an ordinary client had about 520 confirmations from 300 s to 1,200 s before; now it has 745 of 747 after 300 s and 1,173 of 1,197 after 600 s.

**One newcomer, or five, with 40 members** (three seeds each): the first and the second confirmation come at the same second before and after, and the traffic is the same within 0.1 KB. (In one of the six runs the second one did not come while it was watched, before and after alike.)

**Not measured here:** the run with 1,000 newcomers after the correction (a long test); clients of `v1.0.x` and of this version together (by reading the code: they understand the questions by name, but an officer's client of an older version still confirms everything at once); anything in the real client.

### 9.6 Failure and attack on the discovery

| Case | Answer |
|---|---|
| False beacon, to make the others speak | Each sender's beacons count once in 25 s (an honest client leaves 30 s between two), one more when it opens a page, and an unsolved difference waits. Nobody is ignored for it: an honest newcomer looks the same |
| False beacon equal to ours, to keep us silent | Two different senders are needed; the hourly beacon goes anyway |
| A line with an invented time | Not believed: a line enters only with a seal whose signature is right. It is asked for 6 times; after 20 names that came to nothing in an hour, that sender's are not believed until the next one. Who says a later and later moment for the same line changes nothing in the waits |
| A member who invents many writers | A writer that speaks for nobody known counts among at most 400, 100 an hour from one sender; after 30 days they go. (One an hour, as first written, would have stopped a newcomer, who meets all the writers of the guild at once.) They enter the sums like the others: all the clients hold them |
| Flood of `WANT` | 10 a minute from one sender; the same question not answered twice in 30 s |
| Claims of everything, again and again, to keep the others silent | When who asked comes back and lacks as much as before, the claim came to nothing; after two of them that sender's claims about that line are not believed for the rest of the hour. A claim by whisper never counts |
| 500 invented lines, to fill the place of the honest ones | When the 500 places are full, one of the sender that named most makes room |
| Flood of false seals | Each costs 15 ms: cheap checks first, 16 waiting per sender, 10 false ones = ignored for 10 minutes |
| Two halves of the guild that do not hear each other | Both work; the first common client joins them |
| 1,000 members logging in together | The same beacon for all, so nearly all stay silent. **Measured with 80 newcomers and 20 who know: 1.0 KB each; in step after 365 to 1,105 s** in the runs of M29.5. With 1,000 it stood still until 2026-12-30: the causes, the correction and what is measured are in §9.5.1 |

### 9.7 Properties to prove

| # | Property | Tests |
|---|---|---|
| **ENG-P1** | Two clients in step send nothing but rare beacons | T1 |
| **ENG-P2** | If one client online holds a valid revision that another may hold and wants, it arrives in a bounded number of rounds, with any cut in between | T2, T3, T4 |
| **ENG-P3** | No cycle of messages without a change of state: every repeated request **and every unsolved difference** has a growing wait | T17, T21 |
| **ENG-P4** | Losing any single message changes only the time | T4, T11 |
| **ENG-P5** | The cost at rest does not grow with the number of clients | T1, T35 |

### 9.8 A set of a later version (M32.1)

A new version of Accord may add a data set. Who has the older one meets its **number** in signed lists and in messages, and not its name. Until M32.1 such a list was refused **whole**, with all that its writer says on that shelf ([SPEC-30 EVT-43](SPEC-30-guild-events.md#65-a-client-that-does-not-know-a-set)). Now:

| What comes | What the older client does |
|---|---|
| An entry of an unknown number, from 1 to 255 | The signature, the pages, the order, the stamps and the number of entries are checked as always. The entry is kept as it was signed, saved, passed on with its list and counted in `/accord debug`. Its content is never asked for. So the signature holds, and the line and the sums of the beacon are those of everybody |
| The number 0, which no set has; a known set on another shelf; a short-lived one | Refused whole, as before: *not known* is not *not valid* |
| A content of an unknown set, alone or among others | Skipped, and what comes after it is read. Nothing of it is kept: its fingerprint is made with the name of the set, which is not known here, so it could not be checked |
| A member's record for the officers of which a content is unknown | No receipt: the member hands it to another officer, until a newer client takes it |

**What the newer client does for the older ones.** `Sets.Later` says which sets they may not know: all the numbers but 1 to 49 and 60 to 64, those of `v1.0.0`. For these sets only:

- the entry of a content that travels with its list **is said too** (31 bytes more for each change). The others work it out from the content (§9.1); who does not know the set cannot, and would be left without the list;
- what is missing is **asked for by name**, 60 at a time, never with *all*. Also an older client has an answer to *all*: it would claim it, give again and again what the asker has already, and keep silent who has the rest.

**The cases that are easy to miss**, each with its test in `Tests/test_events_unknown_set.lua`:

- **The older client is updated.** What is saved is the number, so at the next login the entries have a name, and what was skipped is asked for at once, with no word of the author. With nobody who has it the questions grow rare, at most 12 in two hours, and it comes when somebody comes who has it.
- **Back to the older version.** The own list keeps its entries. The contents of the unknown sets leave the file, and after the next update they come back from the others. One that nobody else had is lost, and its writer takes it out after 400 days of play (§8.7).
- **Deletions, ends, a former officer, who left the guild.** A list changes only with its writer: an unknown entry goes when the writer takes it out, like a known one whose content is missing. Nothing else is worked out from it, and the rest of the list counts as before. Nothing grows: a new version of a record takes the place of the one before.
- **Invented numbers.** They count in the 2,000 entries of a list. They cost a place in the memory, no question, no traffic but their list, and give no right: a right is asked of a content, and none comes in.
- **A list that breaks the rule of the shelf in an unknown set** (an officers' set on `now`) cannot be noticed here. Who knows the set refuses the list, so its writer loses, with them, what is on that shelf. Only a modified client does it.

**Rules for who adds a set.** Take the next free number from 50 to 59, then from 65. Never change or take out a line of `Engine/Sets.lua`, also of a set that is not used any more: the lists of the older clients name it, and their contents travel without the entry. The shelf is one of the three.

**The same question elsewhere in the exchange**, looked at in M32.1:

| Not known | What happens |
|---|---|
| A type of message, a form of `UNIT`, a short-lived set | Dropped, nothing else is lost |
| A shelf, a flag in the head of a list or of a content | The message is refused. Right: the shelves and these forms are the protocol, and a new one needs a new version of it |
| **A new kind of record in a known set** (an id that begins with another letter) | **Not solved.** The module of the older client says no, and the refusal is remembered for 30 days, also after the update. Who adds a kind to a set that is out (M32.10 does, if M32.2 does not know the kinds of the second release) must make the updated client forget what it refused before. That can be done in the version that adds it: nothing is needed now |

## 10. Guild, keys and rights

### 10.1 Where trust comes from

Only two things are certain, and both come from the game's server: **who is sending** this message, now; and **who is in the guild and with which rank**, now. Everything else is built on them, in one step each.

```mermaid
flowchart LR
  SRV["Server: sender, now"] -->|"first hand"| BIND["This key speaks<br/>for this character"]
  ROS["Server: roster, now"] --> OFF["This character<br/>is an officer"]
  OFF -->|"one step only"| CERT["An officer confirms<br/>the key of somebody away"]
  BIND --> CERT
  BIND --> AUT["Who wrote it"]
  CERT --> AUT
  OFF --> RIGHT["May it be accepted"]
  AUT --> RIGHT
```

| Question | Answered by | Never by |
|---|---|---|
| Who wrote this? | the signature | who delivered it |
| Is it whole? | the leaf in the signed list | the number of records |
| Does this key belong to this character? | the character itself, through the server; or an officer who heard it | the character's friends; the key itself |
| May they write this? | the rule of the set and the roster of now | the date in the revision |
| They are no longer an officer: is the old change good? | the endorsement of a present officer | the date in the revision |

### 10.2 The guild

**A guild is its number** (M31.8): the id that the game's server gives to the guild's club (`C_Club.GetGuildClubId`). The key of the engine's file and the guild in every signed text come from it. The name is only what the modules and the pages call it. How a change of name goes is at the end of this section.

| Reading, with guild K known | State | It ends |
|---|---|---|
| K, by its number; or no number and the same name with its realm | confirmed | – |
| in a guild, no name, or another name and no number | uncertain | never by time: it is never an exit |
| not in a guild | uncertain | *none* after `EXIT_CONFIRM` with every source agreeing |
| another number, also with the same name | uncertain | another guild, after two equal readings and the player's own GUID in the new roster |
| K's number and another name | uncertain | **the same guild with a new name**, after the same two proofs |
| the client gives two names at once (its two sources disagree) | uncertain | as the two rows above, after 60 s instead of 5 |
| K's number, the same name with another realm | confirmed | connected realms: nothing changes |

With no guild known yet in this login the state is *unknown*.

| Action | confirmed | unknown, uncertain | none |
|---|---|---|---|
| send, answer, take in | yes | no: waits, or is dropped and asked for later | no |
| write own data | yes | uncertain: yes, under K, sent at the return. Unknown, with no K yet: refused with a reason, as today | no |
| act as an officer | if the roster says so | no | no |
| delete, sweep, judge others | yes | **no** | no: K is parked untouched |

`EXIT_CONFIRM` is 60 s, PROPOSAL, to be set from the losses measured in M26.6. The roster answers *officer, member, unknown, gone*; "gone" needs two complete pictures at least 60 s apart.

**In the code** (`Engine/Guild.lua`, M28.1): "two equal readings" are 5 s in a row with the same answer, another answer in between starts the count again, and so does a loading screen. The first name of a login is believed at once, because there is no known guild to protect. `Engine/Live.lua` calls it at each event of the guild, and every second while it is not certain.

`Engine/Roster.lua` (M28.2) builds the picture 10 rows at a time. A picture is **complete** when the client gave every row it counts, each member once, the player's own among them; one with less than 90% of the members before is believed only when a second one says the same 60 s later. "Gone" also needs that no picture between the two has the member.

**A guild that changes name** (M31.8, built; ENG-R8). Until M31.8 the guild's **name** was in every signed text, so a rename would have made every seal worthless, and authors who are away could not sign again.

*What is known, and what is not.* The API of WoW Forever has the rename: the functions `RequestGuildRename`, `RequestRenameNameCheck`, `RequestRenameStatus` and `RequestGuildRenameRefund`, the events `GUILD_RENAME_STATUS_UPDATE`, `GUILD_RENAME_REQUIRED` and the results of each request, and the structure `GuildRenameStatus` with `isNameChangeEnabled`, `nextRenameTime`, `refundEligibleEndTime` and `oldGuildName`. So the game may allow it, with a price, a refund and, it seems, also a forced one. Whether it is switched on in Forever has **not** been tried. Accord calls none of these functions: the answers about a rename go to who asked for it, not to every member, and the number below says more.

*The decision: sign with the number, not with the name.* The first idea (M28.1) was a statement signed by the Guild Master, "this guild was K until now". It is dropped, because it would have needed an answer to each of these, and the number needs none:

| With a statement | With the number |
|---|---|
| who may say it, also when the Guild Master has no key or changed on the same day | nobody says anything: the server gives the number to each client |
| how somebody who was away for weeks, or a new member, can trust it | they read the same number, and the old seals are good as they are |
| a chain of statements after two renames, or a rename and its refund | one number from the first day to the last |
| another guild that claims the old name, or takes it when it is free | it has another number: its signatures are not good here, and ours not there |
| a guild closed and founded again with the same name | another number: another guild. Nothing of the old one is taken |
| every old list checked against two names | one text, one check, as before |

The form on the wire and in the file does not change: the same 9 bytes in the signed text, made from `#<number>` instead of `<realm>/<name>`. It costs nothing to change it now, because no guild has data of this engine yet; after M31.4 it would.

*During the change.* Who reads the new name first and who still reads the old one go on exchanging everything: for the engine nothing happened. No list is signed again, no file is made, moved or swept. A client that sees the new name holds its messages for about five seconds (a minute, if its two sources of the name disagree), until the same answer has lasted and its own character is in the roster. A `/reload`, a crash or a first login in the middle finds the same file under the same number.

*The player's own data of the guild* (settings of the modules, notes, read marks, the bank's history, drafts; `AzerothAccordDB.guilds[<realm>/<name>]`) are kept by the name, because the modules of today's sync do it so. While the engine runs, `GuildKey.Follow` keeps the number beside them (`club`) and moves the table to the new name in one step, with what the account and the character that plays keep by that name elsewhere: the guild of the own characters, the hidden guilds and the partners of the Personal section, the draft of the guild page. If the new name is already taken there by another guild, that one's table goes aside with its number in its key, and comes back when that guild is met again.

*What does not follow:* a personal backup made before the change (its text has the old name: it is restored under the old name); the draft of the guild page on a character that does not play at that moment; a whisper that was waiting to be sent in those seconds; the card of the bingo, which is drawn from the name, so the week's card changes once for everybody.

*Who leaves for another guild* has another number, so nothing of K is shown, sent or moved. For some moments after a change of guild the client may give the new name with the old number: then its two sources of the name disagree, and a minute of the same answer is asked before anything is believed. If even that were wrong, the tables are put right by their numbers as soon as the right one is read: nothing is deleted at any point.

*When the number is missing.* A login waits for it as it waits for the name. After 60 s with the name alone, the guild is the one that had this name on this computer last; a computer that never knew the guild goes on waiting, and says so in `/accord debug`. During a session the name alone is enough.

**[game] Not tried, and the design rests on it:** that every member of a guild reads the same number, and that a rename keeps it. The first is likely: the game's own structures carry a club's id from one player to another (`RecruitingClubInfo.clubId`, `CalendarGuildEventInfo.clubID`), and Accord reads the guild's name and members through it on Forever since 2026-11-27. It has to be looked at **before the change-over**, and needs no new addon: two members type `/run print(C_Club.GetGuildClubId())` and compare ([the checklist](../checklists/M31-side-by-side.md#1-before-you-begin)). `/accord debug` shows a mark of the number, the same on every client of a guild. If it were not the same, the engine would exchange nothing, and the key goes back to the name in one function (`GuildKey.Number`). The second can be seen only at a real rename. If the number changed, the guild would start from zero as at the change-over, with the old data parked and not deleted.

### 10.3 Keys

| Moment | Rule |
|---|---|
| **Birth** | one key for each saved file, so one per computer and account, **made in the game for members and officers** (owner, 2026-12-16), when enough noise was collected, with the BattleTag mixed in; never equal to a key known in the guild. An officer may paste one made outside the game instead, with the same rights. A member who is promoted keeps the key: from then on it needs the confirmation of an officer's key (the Guild Master or two officers) |
| **Announcement** | `INTRO`: public key, character, guild, and a signature of exactly that text. Without the signature somebody could claim another's key and pass for their alt |
| **Same account** | two characters announced first hand with the same key are the same account. For two computers today's mutual list stays (NET-10) |
| **Confirmation** | a normal record of the internal set `_bind`, on the `now` shelf: key, character, day. Used by whoever never heard the owner. A **member's** key needs one officer; an **officer's** key needs the Guild Master or two officers (decision 9 of §14). The confirmer must be known first hand: one step only, never a chain |
| **Lost** | nothing to recover: a new key is made and announced. The new key has the character's rights, so it may replace the old records |
| **Stolen or unknown** | at login a client lists the keys confirmed for its own characters. One it does not know is shown to the player, who can revoke it |
| **Revoked** | a record of the internal set `_revoke`. It counts when it is heard **from the character itself** (the game's sender name), or when it is signed by who may confirm that key. **The signature of another key of the same character is not enough**: the stolen key could revoke the good one. It names the key, the moment, and its **last good seals**, normally one for each shelf (9 bytes each, of the SHA-256 of the whole signature). Only those stay valid, with their lists. Without a good seal nothing of the key is valid. **The moment alone is not enough:** who has the key can date a new list back and empty everything again after the revocation (found in the code of M28.4 before `v0.28.0`). The names come from the computer that revokes, so at least one has those lists |
| **Member left** | the key stays known, to check old data. It gains no new revisions |

Officers' clients confirm on their own the keys and the revocations that they heard first hand.

**Why the 14 days of grace matter.** A thief can sign one empty list and so take out everything of the victim, on every computer. The content and the last seal of each day are kept for 14 days, so a revocation within that time brings it back. After it, what only the victim had written is lost unless their own computer still has it. An unusually empty list (more than half of at least ten revisions gone) is shown to the player and to the officers at once.

**Private keys are never exported, sent or put in the personal backup.** A lost key costs one new signature, so there is nothing to gain in copying it.

**In the code** (M30.5, `Data/Backup.lua`): the text of the personal backup keeps today's format (1 to 3). The own records of the present guild are read from the engine (`accounts`, `contacts`, `recipes`, no deletion mark, `rev` always 1: the engine's own is a stamp of ten digits); nothing else of the engine is in it, so there is no key and no record of the officers, also in an officer's backup. An import does not touch the key. It writes a record back, as a new version by this computer, only when the engine holds nothing for it **as late as the text's**: a version, or the mark of a deletion, with the same or a later time stays (ENG-F5: a text of a year ago brings back no deleted record and no older version). A mark in the text deletes only a version that is alive and earlier. `rev` says nothing, so a text of today's addon (1, 2, 3) opens as one of the engine. The records come after the account was made again: a recipe of an alt is written by this character for the alt, and the module accepts it only when both `accounts` records say that the two characters are one player's; the alt's own `accounts` record is the alt's to write, and it does at its login. While the engine has not read the guild's file yet (`Live.Opening`) nothing is exported or imported: "not known yet" is never "none".

**Clear guild data** (M30.5, `Data/GuildKey.lua`, which empties the file, and `Engine/Live.lua` `Clear`, which stops and begins again what runs on it): for the guild asked, and for it only, the saved file loses everything (`seals revs writer keep writers refused waiting half later left heard demoted`, and any other table of the guild), the node and the facade that ran on it are stopped after what waited was written, and the node is made again from nothing. The data come back from the guild like those of a computer that lost its file (§8.3: the guild's lists of this key are met and their sessions taken in). Today's tables of the guild go as before, except what only this computer knows (`KEEP_ON_CLEAR`). **The own key stays.** It is in the file's own table, not in a guild's, it is the same for every guild, and the guild knows it already; deleting it would cost an officer's confirmation again (the Guild Master's or two officers' for an officer's key, §10.3 *Lost*), the notice of an unknown key on the player's own character, and what the old key wrote would stay under it with no new list to replace it. A player who wants a new key has the way of *Lost*, not this button. What this computer wrote and the guild never got (own records still in `later`, or only in this file) goes with the file: the same as today's tables. There is no button in the game for it since #377; `SettingsModel.ClearGuildData` is the function.

**The sizes and *What I share*** (M30.5): with the engine on, the guild's line is the saved tables of today's addon without `store` plus the engine's file. The file is shown by data set (the bytes of its versions in the file, and the records shown: for a set that holds nothing the line is not there), the engine's own sets together as `_engine`, then `seals`, `writers`, `writer`, `keep`, `refused`, `waiting`, `half`, `later`, `left`, `heard`, `demoted` when they hold something. *What I share* says too how many records the lists signed by this computer name, with no content. Nothing that is shown today goes.

**In the code** (M28.3, M28.4): `Engine/Keys.lua` makes, reads and announces the key; `Engine/Authority.lua` knows who speaks for whom and what is revoked. The small program, optional since 2026-12-16, is `tools/officer-key.html`: one page, no network, with the browser's secure random source. The texts for the player and the wiki page on keys came with M30.4.

**Who sends a revocation: decided on 2026-12-14, M30.4.** A revocation begins with a choice of the player, who sees an unknown key on their own character and says from when on it is not theirs; nothing of the exit criteria of M29 needs it, and without that page nobody would call it. **Built in M30.4** (`Engine/Revoke.lua`, `Data/OwnKey.lua`), with the page: one more message on `GUILD` (`REVOKE`: the writer, the moment, the names of `Retention:GoodNames`), heard as `Authority:HeardRevocation`, said again to who comes in like the short-lived data while its author is here; and the record `_revoke` that an officer's client writes on its own after it heard one first hand, beside the confirmations of `Node:Care`. Receiving such a record works already (M28.4).

- **The page** is *Key* in Settings (`UI/KeyPage.lua`), there only while the engine runs. *The key of this computer*: what it is for, in plain words, that it is in plain text on the computer (decision 8), while it is made a bar and *Make it now* (some seconds of mouse movement fill it), and *Make a new key* for members and officers. *Key made outside the game*, for officers, optional: the five steps with `tools/officer-key.html`, the box, and what never to do with the text. *Other keys of your character*: *unknown* (*It is mine* / *It is not mine*), *your other computer*, *old key of this computer* (*Take it back*), with since when and which officer confirmed it. A key has a short name, six characters of its public fingerprint, so that two people can compare it.
- **The pasted text** leaves the box before anything else is done with it, whatever the answer, and also when the page closes. It goes to `Keys:Paste` and nowhere else: not in the log, the report, a backup or a message (`engine_revoke`, `engine_keypage`).
- **An unknown key on one's own character** is told with one notice and stays in the Action Center, with the highest urgency, until the player answers. The notice is one of *New versions*: a module of notices of its own would be a new switch in Settings, also with the engine off (ADR 0031). Who plays with a key that was taken back, and whose key a character of another player announced, have a row too.
- **What the player says** is a moment before the theft: one of *1, 3, 7, 14 days ago*, or *it was never mine* (moment 0: nothing of the key stays). Not a longer time, because the closed lists are kept for 14 days (§8.7). Before the last click the page says how many records of the key stay (`Node:Stays`).
- **Never the key that this computer has now**: a new one comes first, or the player would be left without one. The old one goes on speaking for the same characters until it is taken back.
- **How long it is said:** once at the click, and to who comes in (at most once a minute), from the saved table `revoked`, until enough present officers say it in a record: the Guild Master or two for an officer's key, one for a member's. With no officer who has the addon it is said for ever, when somebody comes in.
- **The officers' records** name the character that was heard. Each client waits 30 s to 15 minutes, as for a key, and writes only while fewer than two officers did. An earlier moment heard later is written again.

**A new key in the place of the old one** (M30.4, `Data/OwnKey.lua`): made in the game from new readings while the old one goes on, for members and officers; or pasted. The private part of the old one is deleted. What the old key had written and not signed yet is written again with the new one; its sessions mean nothing to the new one and are forgotten. The file keeps the names of the keys that this computer had (`old`) and of those that the player said are theirs (`mine`), so that they are not shown as strange.

**Officers' keys are made in the game** (owner, 2026-12-16; it replaces the decision of 2026-12-11 and the refusal of M30.4). Each officer makes the own key on the own computer, like a member: by itself in some minutes of play, or on the page *Key* with *Make it now* and some seconds of mouse movement, while a bar fills (each new position of the pointer is one of the `Keys.NEED` readings). The private part never leaves that computer and is never in a log, a report or `/accord debug`. It counts for an officer's changes at once: the answer *officer key* of `Store:Put` is gone. The confirmation does not change and is not weakened: the Guild Master's client, or two officers' clients, confirm the key by themselves (decision 9). The Guild Master never makes or sees anybody's secret. `tools/officer-key.html` and pasting stay as an optional way, with the same rights.

How random the game's readings are is **not measured** (B-K, 50 logins: the owner's measure). Nothing here claims that the keys are strong (ENG-X8, ENG-R2). If B-K fails, officers go back to the page outside the game.

**The BattleTag in the seed.** The seed is the SHA-256 of the readings, of everything `Hash.RandomBytes` gives and of the BattleTag (`AzAccord/seed/4`). It keeps two players from getting the same key from poor readings. The BattleTag is public in the guild, so it is **no protection against anybody**. A key that is ready waits for it at most 120 s of the session (`OwnKey.TAG_WAIT`), then it is made without it; the comparison below holds either way.

**No key twice in the guild** (owner, 2026-12-16), for members and officers. A new key is compared with every key that this computer knows in the guild (`Authority.writers`, or the saved `writers` before the node runs). It is *taken* when the guild heard it first hand from a character that is not the player's, or knows it on nobody yet, or when it is a key that this computer has or had. Not the player's characters: this one, those that played with this file and that BattleTag (`key.chars`), those of the account's list (`Accounts:OwnChars`), and any whose account is not known yet: *not known yet* is no *no*, and alts and a second computer share a key on purpose (NET-10). A taken key is dropped and the next one waits for **new** readings; after `Keys.TRIES` (5) in one session the page says it in plain words and nothing more is tried until a `/reload`. **Looked at again later:** every 5 s the client looks whether a character that is not the player's announced the own key; the likely cause is a file copied between two people. Then a new key is made at once and a row of the highest urgency asks to take the old one back; the other owner sees the same and makes one too. Every equal key is counted for B-K (`key.equal`: *when made* and *announced later*) and said in `/accord debug` as two numbers, with no key in the text. Two guilds may hold the same key: nobody could check it, and the owner does not mind.

**Whose file this is** (owner, 2026-12-16). Beside the key, only on this computer, a fingerprint of the BattleTag (9 bytes of a SHA-256, `key.tag`) and the characters that played with it (`key.chars`). At login, and every 5 s until there is an answer (`OwnKey.Verify`):

| What the game says | What happens |
|---|---|
| no BattleTag or no character yet | wait: never a mismatch |
| the same BattleTag, or none kept yet | kept; the character is added |
| another BattleTag, on a character of `key.chars` | the player changed it: the new one is kept, with no question |
| another BattleTag, on a character that the file does not know | a **copied file**: the engine stops (no key is announced or made), and Accord shows nothing but one window, with no tabs: *this copy of Accord belongs to another player*, and the button *Start again* |

*Start again* asks for a confirmation (the button becomes *Confirm*). Only the second click empties, on this computer, `AzerothAccordDB`, `AzerothAccordPersonalDB`, `AzerothAccordDiagDB` and `AzerothAccordSyncDB`, and replaces `AzerothAccordVaultDB` with its format and the development switch alone; then the interface loads again and a new key is made. `AzerothAccordCharDB` of the character that plays now is this player's and stays; the files of the other player's characters are not read. The window never tells the player to delete the addon: the saved data are in the `WTF` folder and would stay. It says what to do after a change of BattleTag: log in once with a character played before on this computer. **Known limit:** who changes the BattleTag and then logs in first with a character that this file never saw gets the window; *Start again* would then delete their own data, so the window says it before the button.

**The Guild Master's page *Officers' keys*** (Settings, for the Guild Master only, `UI/OfficerKeys.lua`). Each officer of the roster with each key that this computer heard from them first hand or that is confirmed for them: *confirmed by the Guild Master*, *by N officers*, *waiting for a confirmation*, *taken back*, or *no key heard yet*, and how many of each. It says what it cannot know: an officer who has not been online with Accord together with the Guild Master since making the key shows as not heard yet, and may have one. *Take back* opens the dialog of the page *Key*, with its moments and a text for the Guild Master, and asks for a confirmation. It writes a record `_revoke` signed by the Guild Master, which counts at once for everybody (who may confirm the key may revoke it), and the officer makes a new key.

**Who loses the saved file again and again** (M30.4). A character had at most four keys, old ones never ended and a fifth was not even remembered, so nobody could confirm it: after four lost files the player was locked out for good (shown by a test on the code of M30.3). Now:

| Case | What happens |
|---|---|
| the four keys were not all heard in the last 30 days | the new one counts at once. An old key keeps what it wrote and takes no place |
| a fifth in the same 30 days | it speaks for nobody yet. The clients that heard it remember it, only the last one for each character, and an officer's client confirms it by itself like any other key |
| a flood of announced keys | none that counts is pushed out, each character has one place for the asking ones, and an officer's client confirms one a day for each character |
| the key of this computer | always speaks for its player on this computer |

A guild where no officer has the addon has nobody who can confirm: there the fifth key of a month waits until the oldest of the four has been silent for 30 days.

### 10.4 Officers' changes

1. The change is signed by its writer. The character must be an officer **in the roster of whoever looks at it, now**.
2. When its writer is an officer no more, the change counts only with an **endorsement**: each present officer's client keeps a signed list of the good changes of former officers (internal set `_endorse`). The endorsement is on the **same shelf** as what it endorses, so that a member never sees even the leaf of an officers' record.
3. An officer's client endorses by itself only what it saw as valid while the writer was an officer, confirmed by a complete roster read **after** the change arrived and at least 60 s later. It judges everything again at each login, so an officer who was away for long confirms like the others. What it remembered in a file older than 400 days does not count.
   - It confirms also what the former officer took out of the list after the demotion: the last thing a demoted officer could do is to sign an empty list.
   - Whether a change needs a confirmation is asked without the own one, or it would come and go for ever. A confirmation is taken back only on a known answer, never because something is not known for a moment.
   - **Two computers of one key sign the same confirmations.** One may know whose the version that replaced the page is, and take the confirmation back, while the other does not know it. The other then does **not write it again** until it knows: it would go on for ever. A **first** confirmation never waits for such an answer, or anybody could make a former officer's page disappear with a version by an unknown key.
4. Until the endorsement arrives, every client shows the earlier version. Nobody relies on "I had already accepted it": with that rule 40 histories in 100 ended with clients that disagreed (MODEL).
5. A change that reaches the officers only after the demotion is endorsed by nobody alone. They see it under *to review*: endorse or delete. **Built in M30.4** (`Facade:Review`, `Confirm`, `Refuse`): *Accept the change* is an endorsement by hand; *Leave it out* writes again what is shown now with the late change among its names, or a deletion mark when nothing is shown, so that nobody is asked again.
6. A former officer cannot spoil their old work: if they leave it out of their list after the demotion, the endorsement holds it.
7. The endorsement never hides who wrote: "by A, confirmed by B". When A's own seal no longer lists the change, that A wrote it rests on B's word, and the page says so.
8. If the endorser is demoted as well, the remaining officers' clients endorse again. With a single officer who leaves, the new one's client endorses what it saw as valid as a member.

**Who is an officer no more keeps nothing of the officers** (OFF-10, [SPEC-12 §1.6](SPEC-12-officer-tools.md), M30.3, `Engine/Demoted.lua`). The data belong to the account, so they go when no character of it in the guild is an officer. Nobody may be able to give them back, so there are two looks at the engine's own picture of the roster, and what is not known is never a *no*:

| Look | When | What happens |
|---|---|---|
| first | the guild is confirmed, and **every** character of the account is known to be a member, or gone (two whole pictures, §10.2) | nothing of them is shown any more, and the player is told, as today. Nothing is deleted |
| second | at least 60 s later, or at a later login | *member*: deleted. *Officer*: everything is shown again. *Not known* (a rank not told, half a roster, a guild lost for a moment): it waits |

Deleted are the contents of the shelf `officer`, the lists of everybody else on it, and all that the saved file holds about them: what waits for a list, lists half here, closed lists, confirmations, names of older versions, changes not written yet, refused fingerprints. The own declared absence stays. **Of the own list the entries stay, without a content** (which set, a fingerprint of the record and of the version, when: about things that this player wrote). A list without them would say to everybody that the writer deleted their notes, and after a promotion that would count. After one, the contents come again from the other officers. Until then they are no gap (§8.7).

**Before the officers' channel was seen to carry messages nothing of them leaves** (OFF-07, as today): a content or a list for `OFFICER` is not even put in the lane, and the beacons, which show that the channel works, tell the others afterwards what they lack. A client takes nothing of that shelf from `GUILD` or a whisper, whoever sends it.

With no officer online, a newcomer cannot judge old changes (ENG-X4, X5). They wait, and the state of the record says so. That holds also for a change that only a confirmation keeps, when the key of who confirms is not known yet, or whether its writer is an officer: it is neither listed nor refused, it **waits**, with its content here or not. It is not counted when a good version names it: then nothing depends on it.

### 10.5 Algorithms

| Need | Choice | Why |
|---|---|---|
| Fingerprint | SHA-256, 16 bytes in the lists, whole in the signed text | already written and tested in Accord |
| Signature | Ed25519 ([RFC 8032](https://www.rfc-editor.org/rfc/rfc8032)), strict profile: no cofactor, only canonical values, no keys or points of small order, one check at a time | small (64 bytes), signing needs no randomness, official test vectors, already measured in the game. No faster home-made variant, no checks in groups |
| Separation of meanings | each signed text begins with its purpose: `AzAccord/seal/3`, `AzAccord/intro/3` | a signature of one kind is worth nothing as another |
| Secrecy | none added | the channel decides who hears. Encryption would not protect from the other addons of the same computer (ENG-X7) |

**Randomness.** The key needs 32 unpredictable bytes, once.

- `Hash.RandomBytes` mixes clocks, table addresses, the frame rate and `math.random` in a few milliseconds. Its quality cannot be shown, so it is **not** accepted as it is.
- Proposal: collect for minutes the fine times of movements, clicks and frames, count each as very little (at most half a bit), and make the key after at least 512 of them.
- The measure B-K saves the raw readings of many logins, and tells how much they really vary.
- This is for members only. If it is not convincing, their keys are made outside the game too, like those of the officers.

### 10.6 Who may attack, and what happens

| Attacker | Attempt | Result |
|---|---|---|
| Member with a modified addon | writes in another's name | no signature: refused, counted against the sender |
| | takes another's key for their own | `INTRO` fails |
| | carries old data | nothing changes: newer seals are known, or the next peer brings them |
| | hides data | another peer gives them; alone online, not noticed (ENG-X12) |
| | dates a change in the past | dates do not decide who may write: the names and the rights do. In an *append* set an earlier date wins: `likes`, `ballots` and `quiz` are written only by officers, `motd` carries its day in the id, and the automatic entries of `legacy` can be dated back as today, until an officer hides them |
| | dates it in the future | over 5 minutes ahead it is not taken into the lines (PROPOSAL) |
| | makes a thousand keys | four per character; unknown keys do not enter the lines beyond the limits of §9.6 |
| | a change that claims to replace everything | counts only with the right to write that record: it can do no more than a deletion would |
| | floods | budgets per sender and full queues lose only time |
| Officer who cheats | confirms a false key for a member who is away | possible; for an officer's key two would be needed. The owner's client notices at its return, and the interface names the officer who confirmed it |
| | deletes or changes officers' data | it is their right. The name stays; undo is a new revision |
| Former officer | goes on writing | refused by the roster of now |
| | keeps what they had | not preventable (ENG-X10) |
| Other addon on the same computer | reads the key | not preventable (ENG-X7). It can write as that player, or empty their list, until the key is revoked; 14 days to repair it |
| | speaks as the character, while it is online | not preventable either: it can announce and revoke keys like the player. An officer's confirmation of the right key settles it |
| Outsider | anything | not in the roster: dropped on arrival |

Only one thing is blamed: a false signature. A revision that is in no list proves nothing, because lists travel at different moments: it is dropped with no penalty, or defect #666 would return.

A list entry for an officers' set inside a seal of another shelf makes the whole seal invalid.

**In the code** (`Engine/Gate.lua`, M28.6): the cheap questions come first, so a list that is here already, is revoked or comes from a sender of ten false signatures (not heard for ten minutes) costs no check. What waits for its list is saved (the limits of §6.4) and enters with it; what is refused is remembered for 30 days and not asked for again, unless the ranks, the keys or an officer's confirmation change the answer. An officer's client keeps also what has no right now, so that the officers can look at it.

### 10.7 Privacy

- A seal shows how many records a writer has on a shelf, with no content. Officers' data have their own shelf, heard only on `OFFICER`.
- A key links the characters of one account: the guild sees that already today ([ADR 0006](../adr/0006-account-token-and-always-shared-character-list.md)).
- Votes stay anonymous: the officer who counts them signs the book, never the voter.
- Reports hold no name, key or leaf.

### 10.8 Invariants

| # | Invariant | Tests |
|---|---|---|
| **ENG-S1** | Nothing enters the Vault as signed if its signature was not checked | T26 |
| **ENG-S2** | Carrying, forwarding or answering never changes a right | T3, T26 |
| **ENG-S3** | "Not known" never becomes "no" | T9 |
| **ENG-S4** | No deletion outside *confirmed* | T9, T10 |
| **ENG-S5** | A revision keeps the name of its real writer through every carrier and endorsement; what is brought over (§11) carries the name of who brought it | T7, T29 |
| **ENG-S6** | The officers' shelf never goes out on `GUILD`, nor in a whisper to somebody the roster does not call an officer | T27 |
| **ENG-S7** | A right is judged on the roster of now and on endorsements, never on this client's memory | T7, T23, T34 |
| **ENG-S8** | No key takes away another key of its character by its signature alone | T25 |

## 11. The change-over from zero

**Decided by the owner on 2026-12-15** (§14, decision 5): the guild starts from zero. One officer brings over, once, **only** the handbook, the guild page (profile and logo) and the blocked players. There is no importer of M25's data, no class *old and unsigned* and no window of 30 days: those were the plan of 2026-12-13, and the state *old and unsigned* of ENG-F13 went with them. The small code of the copy is apart from the engine and is removed when it is no longer needed.

### 11.1 Principles

1. **The old files are only read.** `AzerothAccordDB` and `AzerothAccordSyncDB` are never written by the copy or by the engine. The modules go on writing in `AzerothAccordDB` what is not synced, as settings.
2. **Nobody uninstalls anything and nobody deletes a file.** The engine's own file starts empty, and the old one stays where it is until the owner says otherwise.
3. The same copy twice changes nothing.
4. First a look, with numbers: what would be written, page by page and name by name. Then the click.

**Why from zero.** What M25 can prove is nothing durable: a record has the GUID of an author, but no signature, and the check made when it arrived was not kept with it. A record of somebody else is *what this computer holds*, not *what the author wrote*. An importer would have had to carry that doubt for every set, and a record deleted more than 60 days ago, whose mark M25 has thrown away, could have come back from anybody's file. With three things, looked at by one officer, no old, false or deleted record can enter.

### 11.2 What one officer brings over

| What | Set | Rule |
|---|---|---|
| the handbook | `handbook` | the pages that the officer's client shows on that day, with title, text and order (a template stays a template; at most the 20 pages that the client shows); a default page that was deleted stays deleted: the record `seeded` goes with the copy, so *Create the default pages* is never offered again. A mark cannot do it: the engine has no version of that page to name, and a mark that names nothing is not written (M31.1) |
| the guild page | `gprofile`, `glogo` | the profile and the logo as they are shown |
| the blocked players | `gblock` | every player blocked now, with the name and the account token when it is known (a block has no reason of its own) |

- **They are new versions, written and signed by that officer**, on that day. The page shows their name. Who wrote a page before is not claimed by anybody: it was never proven.
- **Only an officer** can do it, with a key that the guild knows (made in the game or outside, §10.3), or the versions would count for nobody.
- **Once.** If a second officer does the same, the same content twice is no conflict (§8.5); a page that differs is shown as two versions, and an officer chooses. What is here already in the new engine is never written over.
- **Not the declined applications** (`gapp`; owner, 2026-12-16, [SPEC-10 Q290](SPEC-10-risks-open-questions.md)). The guild forgets its declines. The applicant's own computer does not: it keeps its copies in another file, which the change-over leaves alone, and goes on refusing (APP-04, both sides). So who was declined can apply again only from another computer, or after losing that file. Whom the officers never want they block before the day.

**The page (M31.1).** *Bring over* in Settings, for officers only and only while the engine runs (`UI/Changeover.lua`, `Data/Changeover.lua`, outside the count of §7.2). First the preview: each page, the profile, the logo and each blocked player, with *will be written*, *here already, not written over* or *switched off on this computer*, the officer's name and the short name of the key. Then one click, which writes the new rows with `Store:Put`, as every write of the officer: their author, time and signature are the officer's, and no author, time or number of an old record is copied. A record that is here already is never written over; a template or a `seeded` that nobody wrote gives way, as it does in the engine (`blank`). The old records are read straight from the saved table, so that not even the date of a visit is written in the old file. The vault of the guild keeps `copy` { by, at, todo, done, n }: while `todo` is there, the next start of the same key goes on by itself (it writes what is not here yet: the old data did not change), and it ends when every row is here and nothing is still being written.

### 11.3 What is not brought over

Everything else of the guild. Part of it comes back by itself, part has to be written again, part is over.

| What happens | Data |
|---|---|
| **comes back by itself** while people play | each one's characters, main and contacts (`accounts`, `contacts`: their own settings stay), addons, quest logs, statistics, item level, when they usually play (measured on each computer); recipes when a profession window is opened, and the recipe catalogue with them; the bank's tabs at the next visit, and what the game's own bank log still shows |
| **is set or written again by the officers** | who may write the handbook and the news, the sources of raid and loot, the officers' settings and the pinned addons (`guildcfg`, `ocfg`, `addonpins`), the choices of the community page, the switch of the realm catalogue (`gcat`), builds and build notes, goals, news, the raid calendar and the season |
| **is set again by each member** | wish lists, mentor offers, answers to events, season entries |
| **is lost**, and stays readable only in the old version of the addon | likes received, co-play, the applications that were answered, the timeline of the roster, officers' notes, trials, security weeks and labels, history of the guild message, the guild's firsts (`legacy`), polls and their results, bingo, quiz and Secret Santa, the older part of the bank's log |
| **must be closed or noted down before the day** | bank requests, crafting orders, board posts, **auctions with bids**, polls, raid events with their answers, group listings, applications that wait for an answer, trials and declared absences that are running |

What is the player's and not the guild's is not touched: settings, the kudos received (they are kept only on this computer), the Personal section, to-dos, the blacklist, the backup text (its own recipes and contacts can be put back with it, §10.3).

### 11.4 What this computer remembers of the old data

The modules keep a few things beside the records, on this computer only. After the change-over some of them would speak of records that are gone. They are put back to nothing **once for each guild**, when the new engine first opens it; this writes only in the tables of the modules, as they do every day, never in the old tables of the sync.

| Remembered | Where | Rule |
|---|---|---|
| likes given or waiting, kudos that wait to be sent, polls voted | `likes.given`, `likes.queue`, `bulletin.kudosOut`, `bulletin.voted`, `.pending`, `.dropped` | goes: otherwise nobody could like a second time a player whose count starts again from zero. The kudos received (`bulletin.kudos`) stay |
| what was read or told | `handbook.read`, the read marks of `news` (`bulletin.read`, `.notified`), `bulletin.pollsTold`, the book of the notices (`notify.seen`), with what `BuildKit` told | goes: a page that was brought over is a first version (`rev` 1) and would look read. The book of *New versions* (`notify.seen.update`) stays: it speaks of versions and keys, not of records |
| the version that an editor started from | `handbook.draft.base` | the text of the draft stays; `base` becomes 0, and the editor says that the page changed |
| what was seen of requests, orders, posts and auctions | `bank.seen`, `econ.auc`, `econ.goalSeen` | goes. The counters of the own ids (`econ.next`, `.aucNext`, `.boardNext`) and the players hidden on the board (`econ.hidden`) stay: they are the player's, not about a record |
| the past versions of a page | `handbook.revs` | stay: they are only on this computer, they are compared only with each other, and an old number is lower than every stamp. The notice of an old conflict goes (`open`; the text stays, marked `lost`) |
| the salts of the likes | `salts` | stay: nobody can rebuild them, and they say nothing about a count |
| who left the guild, and since when | `store.left` | not copied: in the new engine there is no record of anybody who left |

*Once* is `forgot` in the vault of the guild (M31.1): set when the engine opens the guild's file for the first time, before the modules learn the guild. A table is emptied in place, because a module may hold it. *Clear guild data* empties the vault, and the next opening puts them back again, which then changes nothing.

**The numbers of versions are not translated any more** (decided in M30.2 for the importer, replaced on 2026-12-15): with no old record beside a new one there is nothing to translate. The only numbers that are kept are those of `handbook.revs`, for the reason above.

### 11.5 The change-over and the way back

```mermaid
flowchart LR
  A["Side by side<br/>new engine listens and computes,<br/>M25 decides"] --> B["Before the day<br/>close what is open,<br/>note down the rest"]
  B --> C["Change-over<br/>the whole guild,<br/>one version, from zero"]
  C --> D["One officer brings over<br/>handbook, guild page,<br/>blocked players"]
  D --> E["M25 code removed,<br/>old file kept"]
```

1. **Side by side**, only on the owner's test clients: both engines run, the new one on its own prefixes. Every day a report compares what they would show, record by record (below; built in M31.3, not yet tried in the game).
2. **Before the day** the guild closes what is open and notes down what it wants to keep (§11.3, the checklist of M31.4).
3. **Change-over** (decision 4). New prefix: the two engines cannot hear each other. A version-3 client sends on the old prefix only the "newer version" notice that M25 already understands, as M25 did for its own predecessor.
4. **One officer brings over the three things** of §11.2.
5. Members who have not updated see their last data and the notice. What they change in the meantime stays in their file and **does not come over** when they update: the reason for doing it all on one day.

| Going back | How |
|---|---|
| While side by side | turn it off. Nothing depends on it |
| After the change-over | install the previous version: it finds its own file **as it was on the day of the change-over** |
| What is lost going back | everything written with the new engine. It cannot be turned into M25 records of *others*: M25 would refuse them. Own records can be written again |

So the change-over is the one step with a price, and it needs the owner's word given for that step alone.

**The change-over, as built (M31.4, built 2026-12-21, on `main` since 2026-12-22 in the owner's final run to `v1.0.0`, without a release of its own; not tried in the game).**

- **On in every copy.** `Live.Mode()` is `"on"` in a package and in a development copy alike (`Live.AUTO`); nil only when the vault file was written by a newer Accord (`Vault.DB` says *newer*), which is then neither read nor written. Since M31.5 there is no development switch and no side by side: the offline tests start the real engine where a test writes `run = "on"` in the vault file, and feed a single client's engine by hand otherwise (`Tests/lib/harness.lua`, `Tests/lib/engine_store.lua`).
- **The notice to M25's clients** (step 3). Once 20 to 60 seconds after the guild is known, and again after a message of M25's sync was heard (at most once in 30 minutes), a client of the new engine sends on GUILD, on M25's prefix (`AzAccord2`), the header `3|UPGRADE|` and nothing else (`Codec.ENGINE_TEXT`, sent by `Net/Upgrade.lua` beside the signal to protocol 1). A client of `v0.25.0` to `v0.30.x` refuses it as *newer* and shows its notice *A newer version of Azeroth Accord is used in your guild*, once for its own version. A client of the new engine refuses it as *engine* and is told nothing. The messages that M25's prefix still carries between two players (§9.3) keep protocol 2.
- **Nothing is written in the old files**, as in §11.1: going back finds them as they were on the day. The vault file stays when going back: `v0.30.0` lists it among its saved variables and never opens it.
- The checklist of the day, the gates in order and the way back: [docs/checklists/M31.md](../checklists/M31.md).
- **The side by side was not run for seven days** (§12.5, rule 5). On 2026-12-20 its report showed 5 *really different* records at 20:49, all *the new engine is behind* (`secwatch` 2, `coplay` 1, `gstats` 1, `timeline` 1), back to 0 at 23:25. The owner chose not to look into them; it is written here as the owner's choice, against rule 5.

**Side by side, as built (M31.3; removed with M25 in M31.5, 2026-12-22, with `Data/SideBySide.lua`, `/accord measure side` and its checklist).** `AzerothAccordVaultDB.run = "side"`, in a development copy only; `/accord measure side on | off` writes it, and it counts from the next `/reload`. `Data/SideBySide.lua` and the [checklist](../checklists/M31-side-by-side.md).

- **M25 decides.** The modules get no record and no event of the new engine, no page of it is there, the memories of §11.4 are not touched, and a copied file stops the engine without its window. The rules of the modules that *do* something (a notice of a text that lost, the arrival of a bid, the hourly counters, what waits, the trimming of copies) are not given to it. A rule that asks the Store by itself, and not the one it is handed, still gets M25's record.
- **What the two share** cannot be taken apart: the time of a frame (the jobs of the new engine use at most half of the waiting queue), the game's limit on what an addon sends, and the spelling of a name for a whisper.
- **The trial's data are nobody's.** The guild has another name there (`Live.Named`: the key and *side by side*), in the saved file and in the signatures. So nothing of the trial is in the table that the real change-over opens, and a client with the engine on refuses it. The key of the computer is the same: it stays (§10.3).
- **The mirror.** What this character writes in M25 is written into the new engine. Once in a login also what the engine lacks of it or has older. From the second login on that is counted, because it may be a loss; what a cut logout left is counted apart.
- **The comparison**, 10 minutes after the first data and then every 30, some records in each frame. Absent, deleted and ended are the same. Each record is the same; *on the way* (under 20 minutes); by an author without the new engine (no key speaks for them); by an author who was away (no 20 minutes of both clients together since it was written, instances and flights left out); of a page not opened (M25 asks for those sets only then, SPEC-28 SYN-22); or **really different**: only in the old one, only in the new one, other content, other author, with the reason when it is known.
- **The report.** One row a day, 14 days, in the saved file: the counts, the most real differences of the day, what was written again or refused, the slowest step, the size of the trial's table, the wait at login. `/accord debug` shows it with *day N of 7*: numbers and labels, no name, GUID, id or content, and a member reads no name of an officers' set. `/accord measure side` compares now and lists the differences with their ids on the own screen only.

## 12. Tests and measures

### 12.1 Rules

- A test exists **before** the code it checks, and is seen to fail. The number of the requirement is in its name.
- An estimate is never reported as a measure. What was not run is said.
- Traffic is judged on at least five seeds, time in the real client.
- Heavy runs only when the owner is not playing.
- No limit of §5.3 is raised to make a test pass.

| Level | What | Runs |
|---|---|---|
| L1 Units | one component with fakes for its neighbours | at every change |
| L2 Vectors | canonical form, SHA-256, SHA-512, Ed25519, seals: the same bytes in Lua and in a second implementation in Python | at every change |
| L3 Histories | the random histories of the model, on the real Lua code, with the judge that knows what each computer really saw; each rule is also switched off, to prove that the judge notices | 300 at every change, 20,000 before each approval |
| L4 Cuts | every path stopped after each step: message lost, crash, `/reload`, guild in doubt | at every change |
| L5 Simulator | complete clients, 4 to 50; 1,000 in the long tests | before each approval |
| L6 Real client | two or more accounts, with written steps | M26.6, M28.1, M30.4, M31.3, M31.4 |

### 12.2 The tests

`ENG-T…`, cited above without the prefix. All the files are new, except `test_large_guild` and `test_sync_sim`.

| # | Scenario | Passes if | Step | File `Tests/test_…` |
|---|---|---|---|---|
| **T1** | Two clients in step, then fifty | only beacons, and no more for a larger guild | M29.2 | `engine_discovery` |
| **T2** | Any part of 100 revisions missing, also old ones under new ones | exactly those travel | M29.3 | `engine_transfer` |
| **T3** | Author and officers away, one member online | complete, for members' data | M29.3 | `engine_transfer` |
| **T4** | Cut after every packet | the rest arrives, nothing twice, inside the traffic limits | M29.3 | `engine_transfer` |
| **T5** | Away 30, 100, 400 days; records that ended meanwhile | same view as the others, every seal still right | M27.4 | `engine_deletions` |
| **T6** | Two officers change the same record, in every order of arrival | both are shown to all, until a third revision | M27.5 | `engine_policies` |
| **T7** | Officer demoted: changes before, after, dated back | §10.4, and the same view on all | M28.5 | `engine_authority` |
| **T8** | Deletion before the record; a backup of two years | does not come back | M27.4 | `engine_deletions` |
| **T9** | Roster or guild missing, partial, without rights, for 5 to 600 s | nothing deleted, nobody judged | M28.1, M28.2 | `engine_guild`, `engine_roster` |
| **T10** | Change of guild, exit, return | data apart; the return finds all | M28.1 | `engine_guild` |
| **T11** | `/reload` and crash at every step | nothing lost that another client had; the file opens | M27.6, M29.3 | `engine_vault`, `engine_transfer` |
| **T12** | 500 members, 25,000 records; 5,000 for memory and file | limits N1, N7, N8 | M27.6, M30.6, M31.7 | `engine_vault`, `large_guild`, `engine_weight` (5,300 records of 400 authors) |
| **T13** | Broken, huge, too deep, unknown messages | dropped with a reason, no error | M28.6, M29.1 | `engine_gate`, `engine_wire` |
| **T14** | Floods of each type | the others go on; queues inside their limits | M29.5 | `engine_limits` |
| **T15** | Copied computer with the same key, both online; a session number that the file already knows | both sets of data stay; the number is drawn again | M27.3 | `engine_validity` |
| **T16** | Key lost, key revoked, unknown key on one's own character | §10.3 | M28.3, M28.4, M30.4 | `engine_keys`, `engine_revoke`, `engine_keypage` |
| **T17** | One refused revision in each position of a group | the others enter; never asked for again in two hours | M29.3 | `engine_transfer` |
| **T18** | Guild split in two halves, then one common client | all the same | M29.2 | `engine_discovery` |
| **T19** | Clock of a client wrong by one day | its data wait or keep their order; nothing of others is lost | M28.6 | `engine_gate` |
| **T20** | Mixed addon languages, Lua and Python | same leaves | M27.1 | `engine_revision` |
| **T21** | A client that can never accept one writer | the guild stays silent at rest | M29.2 | `engine_discovery` |
| **T22** | A stolen key signs an empty list; revoked after 1 and 13 days | everything is back | M28.4 | `engine_keys` |
| **T23** | An officer's confirmation from a file of a year ago | brings nothing back | M28.5 | `engine_authority` |
| **T24** | Every limit of §6.4 reached and passed | what the table says, and a counter; a test that never reaches its limit fails | M29.5 | `engine_limits` |
| **T25** | The stolen key signs a revocation of the good one, carried by others | refused; the same words from the character itself are taken | M28.4 | `engine_keys` |
| **T26** | Forged author, changed content, another's key claimed, a signature used for another purpose, an honest carrier of refused data | refused at the Gate; only the false signature is blamed | M28.6 | `engine_gate` |
| **T27** | Every byte sent in every run of the simulator | no officers' data, line or leaf on `GUILD` or to a member; a member's absence reaches the officers; each officers' set by itself, also in the saved file of a member | M29.4, M30.3 | `engine_services`, `engine_officers` |
| **T28** | The states of ENG-F13 on a page | the right words for each, in the nine languages | M30.4 | `engine_states` |
| **T29** | The change-over from zero (§12.3) | all its checks | M31.1 | `engine_changeover` |
| **T30** | 50 clients of `test_sync_sim`, both engines, five seeds | limits N2–N5 | M29.6 | `engine_traffic` |
| **T31** | A newcomer with 5,379 records and one, three, five providers | limit N6 | M29.6 | `engine_newcomer` |
| **T32** | The source itself: who refers to whom, who writes in the Vault, what a read does | one way, one entrance, no read that builds | M28.6, M30.1 | `engine_gate`, `engine_facade` |
| **T33** | Every job of the engine on a fake clock with the costs of ENG-V5 | no unit over the cap, also with 25,000 records | every step | each file |
| **T34** | Random histories (L3) | no data lost, nothing deleted back, every client agrees | M27.3, again in M28.5 | `engine_validity` |
| **T35** | 1,000 clients logging in together | the limits of the long test; its causes in small (§9.5.1): a part of a list, two halves, a lost part of an answer, nobody with everything, who is three lists behind, who lacks a third of the contents, an officer with 200 keys | M29.5 | `engine_limits`; the 1,000 only in the long tests |
| **T36** | An evening of 4 hours with the engine on | limit N11, read in `/accord debug` | M31.3 | real client |
| **T37** | Clients of two versions, the newer with two sets more: lists, contents, an update, a way back, forged numbers | §9.8: the same sums everywhere, everything else arrives, nothing asked in vain | M32.1 | `events_unknown_set` |
| **T38** | The guild changes name: half of the clients first, one away since before, a new member with an empty file, `/reload`, crash, a late number, the refund, two in a row; who leaves; another guild with the old name; a modified client that claims the name or the number | the same lists and files, nothing signed, deleted or written twice; the own data under the new name; nothing of one guild in another | M31.8 | `engine_rename`, `engine_guild` |

**Property checks in every simulator run:** at the end all the clients that may see a shelf agree; no record of another guild; nothing signed whose signature was not checked; no officers' data on `GUILD`; no request repeated without its wait.

M25's tests are sorted one by one in [annex B](SPEC-29-tests-of-m25.md): *still* (must hold on the new engine), *rewritten* for a new rule (with the reason), *gone* (with the reason). None disappears without a line.

### 12.3 Checks of the change-over

Built in M31.1 (`Tests/test_engine_changeover.lua`, whole addons in the simulator, with the engine on and off):

- What is written is what the preview said: the pages, the profile, the logo, the blocked players, and nothing else. Every other set is empty.
- The old files before and after, byte by byte: the old records (`AzerothAccordDB.guilds[key].store`) and `AzerothAccordSyncDB` around the copy, and the whole of `AzerothAccordDB` around the preview. The modules go on writing their settings in `AzerothAccordDB` as every day (§11.1), and §11.4 writes only the memories of its table.
- Second run: no change. A cut at any point: the next start goes on or starts again, with the same result.
- A file with false records added by hand: what the officer brings over carries the officer's name, never that of the author the file claims.
- Who is no officer cannot do it, and nobody counts what they write.
- A default page that was deleted does not come back with *Create the default pages*.
- Two officers who both do it: the same view on both; a page that differs is shown as two versions.
- The memories of §11.4 are put back once, and only those: a like can be given again, a draft is still there.

### 12.4 Measures

The measures in the game are commands inside Accord (`/accord measure`, M26.3 and M26.5), started only by hand.

| Id | Question | Where | Decides | Goes on if (PROPOSAL) |
|---|---|---|---|---|
| **B-W** | real pace on `GUILD`, `OFFICER`, whisper; result codes; bytes allowed | **game**, 2 accounts | the whole plan of transfer | at least 0.8 packets a second on `GUILD`, 2 by whisper |
| **B-O** | does `OFFICER` carry addon messages **only** to officers? That it carries them is known: on the owner's client its own message comes back (FACT, `/accord debug`) | **game**, 3 characters | officers' shelf | yes; otherwise whispers |
| **B-V** | Ed25519 check cut in steps: longest step, total | **game**, also a modest computer | signatures | total under 25 ms (40 on the modest one), each step under 1 ms |
| **B-S** | signing, key creation | **game** | the 5 s batch | signing under 20 ms |
| **B-K** | how much the noise for the key really varies | **game**, 50 logins; analysis outside | how keys are born | at least 256 bits by a careful estimate; otherwise members' keys are made outside too |
| **B-G** | what is missing, and for how long, when the guild is lost; club id; server clock | **game**, some normal evenings | `EXIT_CONFIRM`, time rules | measures for each source |
| **B-D** | tables or packed text: file, login, memory, first page | offline, then **game** | form of the Vault | the better one on two of three measures, and none over N7–N8 |
| **B-C** | CBOR + Deflate + Base64 against a denser text form | offline, then **game** | coding | gain over 15% with no unit over 1 ms. **Needed** for N3 |

**The report of the engine** (M30.5, `Core/Diagnostics.lua`, section *New sync engine* of `/accord debug`): the main tool of the checks in the real client, and the text that is pasted in an issue, so it is short (about 20 lines) and holds counts and labels only: no name, no key, no leaf, no content, nothing that tells who voted or liked (§10.7); a member is told nothing of the officers' shelf (the sets refused, the records that wait, the officers' channel). With the engine off the section is not there and the report is as it was. In order:

| Line | What it says |
|---|---|
| guild session, roster picture | `Guild:DebugLine`, `Roster:DebugLine`: confirmed or in doubt, how many doubts, whether the picture is whole |
| key and first data | the key is here or not made yet; the first data are ready, and **how many seconds after the login** (from the opening of the file, after a change of guild or a clear), or how long they have been waited for |
| file | lists, versions, KB, keys known |
| waits | versions that wait for a list; records that wait for a right or a key, that have a version missing, that have two to choose from |
| gate | what was taken, waited for and refused, by reason (`Gate:DebugLines`), and **refused by set and reason**; the same counts go to the Store's (`Store:CountRefused`, with today's words *authority* and *owner*), so that the lines of the modules and *Store* say them too |
| exchange | for each channel: asked, heard, useless, and what was ignored by reason (`Exchange.stats.ignored`) |
| slowest steps | the three jobs of the engine with the worst step |

### 12.5 Stop rules

The work stops and comes back to the owner if:

1. B-V or B-K fails: the signatures fall back to ENG-R1;
2. after two rounds of tuning a traffic limit is still exceeded;
3. a random history shows lost data and no rule explains it;
4. the new engine ends over **12,000 lines, with everything counted** (§7.2). Until 2026-12-15 the rule said *larger than the old one*, 8,992 lines: the owner asked to raise it;
5. the two engines side by side show differences that cannot be explained one by one (§11.5: those called *really different*).

## 13. Risks not settled

| # | Risk | Found out by | If it goes badly |
|---|---|---|---|
| **ENG-R1** | Signatures are too slow on modest computers, or cannot be cut in small steps | B-V, B-S | The same engine with today's kind of guarantee (a seal counts only when an officer or the author said it): F2 becomes partial, and ENG-X5 returns at every change |
| **ENG-R2** | The randomness of the keys is weak | B-K (50 logins, the owner's measure, not run yet), and a review by somebody who knows the subject | Officers make their keys outside the game again (`tools/officer-key.html`), and members too |
| **ENG-R3** | `OFFICER` also reaches members on Forever | B-O | Officers' data by whisper between officers, with more traffic |
| **ENG-R4** | A mistake in our own signature code | Official test vectors, a second implementation (M26.5) | No signature is trusted before that |
| **ENG-R5** | **Traffic while people log in and out all the time** (§9.5) | B-C first, then T30 | The gates stop the work; the choice is then the owner's: fewer sets in `now`, or longer waits |
| **ENG-R6** | A rewrite loses rules that M25 learned in the field | The lists of [annex B](SPEC-29-tests-of-m25.md) | M27 does not start |
| **ENG-R7** | Months with two engines in the source | The milestones have an end for the old one | Stop and compare the costs at each milestone |
| **ENG-R8** | A guild that is renamed, or closed and founded again with the same name. **Answered in M31.8:** the guild is known by the number of its club (§10.2). What is left: that the number is the same for every member, and that a rename keeps it | **[game]**: two members compare it before M31.4; the second at a real rename | Not the same for all: the name again, in one function. Changed by a rename: the guild starts from zero, the old data stay parked |
| **ENG-R9** | The rules of validity. The first version was wrong, and its own model did not see it | T34, and the review of M27.7 | M28 does not start |
| **ENG-R10** | Officers have no key, or none that is confirmed, and their changes do not count where they were not heard | the Guild Master's page *Officers' keys*, and the checklist of M31.4 with the roster beside it | The change-over waits until every active officer has a confirmed key |

## 14. Decisions of the owner

| # | Question | Answer | What the other answer would have cost |
|---|---|---|---|
| 1 | Sign the data of every member, or only the officers' changes? | **Every member** (owner, 2026-12-13); final with the measures of M26.6 | the members' data could not be checked with their author away. If the measures fail: ENG-R1 |
| 2 | How long does a deletion mark live? | **As long as the deleted record could; for ever only if it has no end date** (owner, 2026-12-13) | always for ever: a larger file. A fixed time: deleted records can return (ENG-X3) |
| 3 | Does M25 get other corrections? | **Only the officers' salts (M26.4), because nobody can rebuild them** (owner, 2026-12-13) | none: a copy of the SavedVariables by hand |
| 4 | How does the guild change over? | **Everybody on one day** (owner, 2026-12-13) | two engines side by side for weeks: double traffic |
| 5 | What of the old data comes over? | **The guild starts from zero. One officer brings over, once, only the handbook, the guild page (profile and logo) and the blocked players**, as new versions signed by them (owner, 2026-12-15; §11). It replaces the answer of 2026-12-13: *old data of absent authors only with an officer's confirmation, for 30 days, labelled as old and unsigned* | an importer for every set: more work, and the risk that old, false or forgotten deleted records come back |
| 6 | Who settles a conflict? | **Any officer** (owner, 2026-12-13) | only the Guild Master: conflicts wait for one person |
| 7 | When does `v1.0.0` come? | **After the change-over** (owner, 2026-12-13) | before: a version 1 with a protocol about to be thrown away |
| 8 | The key is saved in plain text on the player's computer, where every addon can read it | **Accept it and say it in the manual** (owner, 2026-12-13) | there is no alternative inside an addon: without it, no signatures |
| 9 | Who confirms the key of an **officer** who is away? | **The Guild Master, or two officers** (owner, 2026-12-13) | one officer: simpler, but one dishonest officer can invent another |
| 10 | How large may the new engine be? | **The limit is raised** (owner, 2026-12-15). The number, **12,000 lines with everything counted**, was chosen by the session of M30.3 that asked, not by the owner (§7.2). The limits of time per frame, memory and traffic are **not** raised | the old limit, 8,992: M30.4 and M31 could not be finished without taking functions away |
| 11 | Are the **declined applications** brought over too? | **No, only the three things** of decision 5 (owner, 2026-12-16; §11.2) | one more set to look at and to sign; with them nobody who was declined could apply again, from any computer |

The steps are in the milestone files: [M26](../roadmap/M26-engine-foundations.md) rules and measures, [M27](../roadmap/M27-engine-data.md) data, [M28](../roadmap/M28-engine-guild-keys.md) guild, keys and rights, [M29](../roadmap/M29-engine-exchange.md) discovery and transfer, [M30](../roadmap/M30-engine-addon.md) the addon, [M31](../roadmap/M31-engine-changeover.md) migration and change-over.
