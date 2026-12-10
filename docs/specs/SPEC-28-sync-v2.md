# SPEC-28: Sync v2 (distributed transport, vouched fingerprints, paced work)

**Status: approved by the owner on 2026-12-07 (decisions in §12); milestone [M25](../roadmap/M25-sync-v2.md).** Nothing in this specification is in the code, except what §3 lists as already done. It replaces the parts of [SPEC-02 §4–§6](SPEC-02-network-protocol.md) that it changes, step by step: [ADR 0046](../adr/0046-sync-v2-any-member-transports-vouched-fingerprints.md).

## 1. Why

The owner, Guild Master of a guild of about 70 members with 10–14 Accord clients online, reported stutters that get worse with the length of the session and freezes of a few seconds. Four `/accord debug` reports from the same session on `v0.24.1` (up to 5 h 39 min) say:

| Measure | Value |
|---|---|
| Messages sent by their client | 3635, 2.2 MB (about 6.5 KB/min; the target is about 0.6) |
| of which whispers | 2024 |
| Pushes (`push`) per `HELLO` heard | 130 for 181 (report at 4 h 21 min) |
| Send queue | peak 200, 547 messages dropped on overflow |
| Calls over 50 ms / over 16 ms | 29 / 787 |
| Roster rebuilds | 512, 10.1 s in total, worst 69 ms |
| Message received, the worst | 67 ms |
| Addon memory | 45, 56, 66, then 52 MB |

Two root causes:

1. **A single client works for everyone.** A record by an author who is not online can only be delivered by an officer ([NET-11](SPEC-02-network-protocol.md)), and among the online officers only by the designated one. With one or two officers connected it is almost always the Guild Master.
2. **All the work is done at once.** A message received, a reply, a rebuild all run in full in the frame in which they arrive.

A third cause, found with the measured session of step M25.0 (§1.1):

3. **A difference never closes.** The summary compares one fingerprint per author that mixes all their sets; the Store decides record by record with rules that the summary does not know; a rejection does not go back to the sender. A client that does not take even a single record of an author stays different forever and receives **the whole group** of that author again at every round.

### 1.1 The measured session (step M25.0, 2026-12-07)

The owner, Guild Master (71 members, `v0.24.1+dev`), played from 11:18 to 18:22 with the on-disk diagnostics (#630): 96 samples, one every 5 minutes, in the `AzerothAccordDiagDB` table of the file `<WoW folder>/WTF/Account/<account>/SavedVariables/AzerothAccord.lua`, and two full reports (2498 s, saved at 14:59, and 6011 s, saved at 18:22). Five logins or `/reload`s, 6 h 43 min in total. The 224 s report and the samples from 01:11 to 01:51 come from a test login of the night before: they are not counted, except for the note on `Digest.lua:88` below. The file belongs to a single client: what the others rejected is not visible.

**Traffic** (sum of the five logins; the last column is the session of §1, 5 h 39 min):

| Measure | 2026-12-07 | per hour | §1, per hour |
|---|---|---|---|
| Messages sent | 3155 (1.75 MB, 4.4 KB/min) | 470 | 643 (−27%) |
| of which whispers | 1711 | 255 | 358 (−29%) |
| `REC` sent | 3026 | 451 | 795 (−43%; 3459 in 4 h 21 min) |
| `HELLO` heard; pushes made; equal pushes left out (#628) | 188; 125; 49 | | |
| Send queue | peak 40 in the samples, 49 and 50 in the reports | | peak 200 |
| Dropped on overflow | 0 | | 547 in total |

The heaviest login is the last one (16:42–18:22): 1063 messages, 607 whispers, 1011 `REC`, 68 `HELLO` heard, 34 pushes; between 17:52 and 18:17 (26 `HELLO` in 25 minutes) 619 messages, of which 458 whispers.

**The third cause in the data.**

- 174 push decisions for 188 `HELLO` heard (93%): 125 pushes made and 49 left out because they were equal to the previous two (same author, same two summaries). A push left out means that the recipient, after two pushes, still had the same summary of that author: it had not taken what had been sent to it.
- The two reports name the sets of the pushes left out (3 and 2): every time `accounts, avail, bank, bankreq, contacts, coplay, recipes`. Among the 54 authors in the Store this set belongs to **a single group**, that of an officer who decided on bank requests: the only one with `bankreq` (4 records, two of which opened by other members and passed to them with their decision). The 14 groups with the same sets minus `bankreq` appear in neither list (for the other 44 pushes left out the sets are not known: those logins have no report). The group that stays behind is therefore the one that contains `bankreq`; which record the recipient rejects, and which recipient it is, the Guild Master's file does not say (the rejections per set, `Store.stats.bySet`, are in memory but the report does not print them).
- The same happens on the Guild Master's side: of the records they received only 14% were new (233 out of 1653, 6011 s report) and 19% (36 out of 189, 2498 s report); 82% and 78% they already had (`unchanged`: equal or older); the rest rejected (`owner` 30, `wait` 36; `owner` 4, `wait` 1). In the 6011 s report they gave 19 replies on GUILD and let 96 drop for an author just sent (`ANSWER_SERVED`): whoever had just received that author was still asking.

**The mechanism in the code** (`Net/Sync.lua`, `Net/Store.lua`):

1. The summary has **one 24-bit fingerprint per author** over all their records of eleven sets (`finishGroup`: set, id, `rev`, time), and a client is "ahead" also when the most recent time is the same and the fingerprint is different (`ahead`, `newer`). It does not say which record is missing or who has the right version.
2. The Store decides **record by record** with rules that the summary does not know (`Store:Accept`): first the `rev` and then the time (`Store.Compare`); for `bankreq` first the state (`BankRequests.Compare`), and likewise for `legacy`; `transition`, `immutable`, `admit`; owner rules that depend on the data and on the version of the recipient (the `wait` of the recipe catalogue until the author's list is missing, the four-eyes rule of `bankreq`, `SameAccount` of `recipes` and `contacts`); `IsDropped` (a character who left long ago), which `place` does not apply to the summary of the pusher.
3. **A rejection does not come back**: "same", "older" and "expired" are `QUIET`, are not counted and nobody answers. At the next `HELLO` from the recipient, the pusher still sees it as different.
4. The push and the reply to a request send **the author's whole group**, all sets and all records (`recordsOf`, `onReq`), not what is missing. The memory of #628 (`PUSH_AGAIN`) only stops the same pair of fingerprints after two attempts, for 6 hours: every change of any record of that author, on either side, makes it start again.

`bankreq` shows the case in miniature: every decision by an officer rewrites the request with them as author, so the record moves from the group of whoever opened it to that of whoever approved it and then to that of whoever rejected it; the summary sorts by author and time, the Store by state and `rev`. It is enough for the recipient to hold a different version of just one of those records, or to reject it, for the two fingerprints to no longer match and for the whole group to come back at every round. A median group is 8 records (about 2.5 KB), the largest 35 (about 10 KB): every useless push sends all of it.

**Slow calls** (five logins): 185 over 16 ms (27.6 per hour, −80% against the 139 per hour of §1) and 26 over 50 ms (3.9 per hour, −24% against 5.1).

- The entry that blocks most is **the diagnostics itself**: the sample every 5 minutes (`timer DiagLog.lua:152`) reads Accord's memory with `Compat.Addon.MemoryKB`, that is `UpdateAddOnMemoryUsage`, which walks all the installed addons (the comment in `Core/Compat.lua` says never to call it in a loop). Worst between 36 and 66 ms in every login; 8 of the 10 blocks over 50 ms and 12 of the 81 over 16 ms in the 6011 s report, 3 of the 3 over 50 ms in the 2498 s one. It must be removed before repeating the measurement of §11, or the measurement counts its own blocks.
- The other calls over 16 ms in the 6011 s report: the roster rebuild (62 calls, 19 over 16 ms, worst 32.6 ms) with `ROSTER_UPDATED` (14) and `timer Roster.lua:425` (9), the Action Center (`Actions.lua:253` and `:314`, 5), the draining of the messages held in combat (`Sync.lua:1943`, 2), a message received (1, worst 17.4 ms against the 67 ms of §1). At login: `SKILL_LINES_CHANGED` (up to 61 ms), `GUILD_CHANGED` (up to 59 ms) and the summary at login.

**Memory and collection.** The game's figure for Accord oscillates between 24 and 41 MB, sawtooth-like, in all the logins, and the Lua memory of the whole interface between 190 and 370 MB without rising: it is garbage being collected, not data being held (the save is 1.4 MB). Only at the end of the last login does Accord rise to 51–57 MB, together with the wave of traffic of 17:52–18:17. The entries that allocate most (6011 s report): `timer Security.lua:614` 61 MB in 225 calls, the message received 52 MB in 1714 (about 30 KB each), `timer Timeline.lua:622` 34 MB, `timer Roster.lua:425` 26 MB, `timer Digest.lua:88` 23 MB, the Action Center 21 MB, `GUILD_ROSTER_UPDATE` 21 MB, `timer Progress.lua:223` 19.5 MB: about 260 MB in 100 minutes, 43 KB per second.

**`timer Digest.lua:88`** (the summary at login, `Data/Digest.lua`) is confirmed per call and disproved as growth: 3.4–3.8 MB per call (21.6 MB in 6 in the test report, 28.0 MB in 8, 23.1 MB in 6), worst between 54 and 65 ms; but it only runs in the first 150 seconds after a real login (`RUN_DELAY`, `RUN_MAX`, `CATCH_UP`; not after a `/reload`) and is missing altogether in the logins that were `/reload`s. It does not grow with the length of the session. For M25.1 it does not count, because it is not synchronisation; for M25.2 it is an entry to pass to the paced executor, together with the diagnostics sample and the roster rebuild.

**Recommendation for M25.1**, the smallest fix in the v1 protocol (no new message, no new field):

1. **Push by time, not by group.** When the recipient's summary has an older time for an author, only the records with a time more recent than theirs (`theirs.t`) are pushed, not the whole group. An older hole leaves "same time, different fingerprint" and goes to point 2.
2. **Same time, different fingerprint: the whole group, once only.** This is the case of whoever holds the same most recent record and differs on an older one, almost always a rejection and not a lost message. The memory of the pushes (#628) is tied to the two most recent times (`mine.t`, `theirs.t`), not to the fingerprints, and does not expire after 6 hours: a push starts again only when one of the two parties has a more recent record, that is when there is something new to send. The same for the "same time, different fingerprint" requests to the author's account (`behindOn`).
3. **Count per set.** `/accord debug` prints the rejections per set (`Store.stats.bySet`, already collected) and, for the records received, how many were already held, per set: the session after M25.1 says which record stays behind without guessing.

Expected effect: a group that does not converge costs one push per pair of times, not one at every round; a normal push sends the few new records, not the group. To be measured in the simulator with several seeds (M25.1) and then in the session of §11, after removing the diagnostics sample block.

**Status (M25.1, 2026-12-07): done**, with the three points above and the diagnostics sample without `UpdateAddOnMemoryUsage`. Clarifications with respect to the recommendation:

- "the whole group, once only" is per record: the pair of times changes with every new record of the author, and in the simulator the whole group resent at every change was more than a third of what remained; with "same time, different fingerprint" only the versions of records not yet pushed at that level in the session go;
- the two rules also apply to the pushes after a `DIGEST` and an `OHELLO` (which had no memory at all); the resend of NET-01 always sends the whole group;
- a push is remembered only when it really starts, and a stream interrupted by an instance is forgotten;
- in the simulator, over 5 seeds (`Tests/test_sync_repeats.lua`: 10 clients for 2 hours, each rejecting a few records of the others): the records pushed by whisper drop from 10,654 to 4122 (−61%), those already sent to that client from 8974 to 2040 (−77%) and, of these, those resent by the same sender in the same session from 6724 to 1; the whispers from 5444 to 2863 (−47%, from 713 to 331 KB, −54%) and the traffic on `GUILD` from 441 to 357 KB; everything a client accepts arrives as before. What still repeats comes from another officer or from a new session, which do not know what had already been pushed;
- **still open**, for the measured session: if the rejected record is the **most recent** of an author, the recipient stays "behind for now" and asks for it with `REQ` at every `HELLO` from whoever can deliver it (the reply goes on `GUILD` with the whole group, held back only by `ANSWER_SERVED`). The per-set counters of `/accord debug` say whether it happens.

## 2. Principles

- **SYN-01** Whoever transports a datum is not whoever vouches for its authenticity. Any member can transport; only the author or an officer can vouch.
- **SYN-02** No client is a mandatory step for the data. The Guild Master is a peer like the others.
- **SYN-03** No Accord work occupies a frame beyond its cap, whatever the quantity of data.
- **SYN-04** What is needed is synchronised when it is needed: little always, the rest at the page that asks for it, nothing where the player must not be disturbed.
- **SYN-05** Every choice is measured: the same session, before and after, with the same counters (§11).
- **SYN-06** No public-key cryptography in the first version (§10).

## 3. Already done (December 2026)

| PR | What |
|---|---|
| #623 | Streamed sending of records (4 messages per second, never more than 40 in the queue); Performance section of `/accord debug`; overload protection |
| #624 | Timers that could not be cancelled on WoW Forever: the cause of the 2 fps game after login |
| #626 | Minimum intervals for roster, Action Center and login summary |
| #628, #629 | Push not repeated if it changed nothing; replies to a request in a single stream; roster rebuilt less often and with fewer reads; one shared read of the game roster; slow listeners listed by name |
| #630 | On-disk diagnostics: sample of the counters every 5 minutes, full report, memory allocated per entry, garbage collection measured |
| M25.1 | Cause 3 of §1: pushes of only the newest records, never repeated for the same pair of times; rejections and unchanged records per set in `/accord debug`; diagnostics sample without the addon memory (§1.1) |
| M25.2 | Executor with a per-frame cap (§8): reception, writing to the Store, Sync summary, roster, Action Center, login summary and redrawing of the Bank page, paced (on top of #640) |
| M25.4 | Manifest with 128-bit fingerprints (SYN-10), computed in slices and kept in a separate table (§4, "Status (M25.4)") |
| M25.6 | Provider: 15 s of silence, three attempts then growing waits, at most 2 requests served at once, precedence to whoever has most need (§7, "Status (M25.6)") |
| M25.5, second part | No unrequested push, no designated officer: one provider per request among those holding the newest version, `NACK`, only what is missing (`h`, `f`); vouched rows saved (§6, §7, "Status (M25.5, second part)") |
| After M25.8 | `BHELLO`: if the client chosen for the `DIGEST` is a member, the designated officer also replies, so that whoever has no vouched rows finds a provider for the groups of an absent author (§7) |
| M25.5, first part | New prefix and version 2, v1 prefix read only in the header, `UPGRADE` signal, copy at first start, `/accord sync reset`; `MANIFEST`, vouched rows and holding area: a member can transport (§4, §6, §9, "Status (M25.5, first part)") |

These measures reduce the symptoms. They do not remove cause 1 of §1.

## 4. Trust model: vouched fingerprints

Today the game authenticates the **sender** of every addon message, and all the trust comes from there: a record is accepted from the author (or from one of their alts, [NET-10](SPEC-02-network-protocol.md)) or from an officer (NET-11). v2 keeps the same source of trust and moves it from the record to its fingerprint.

- **SYN-10 Manifest.** For every author and set a client keeps one row: `author, set, number of records, most recent time, fingerprint`. The fingerprint is the SHA-256 of that author's records in that set (id, `rev`, time and content in canonical form), truncated to **128 bits**. Today's 24 bits are enough to notice a difference, not to resist someone who forges on purpose.
- **SYN-11 Who vouches.** A manifest row is **vouched** when it arrives, with the sender authenticated by the game, from: the author; a character of the same account as the author (reciprocal list, NET-10); an officer according to the recipient's roster. These are the same three figures as today.
- **SYN-12 Who transports.** An author's records are accepted from **any member** if, together with those already held, they give a fingerprint equal to a vouched row. Otherwise they are discarded without being written and counted (`fingerprint`, [SPEC-11 §6.3](SPEC-11-data-trust.md)), **never against the sender** (#666, 2026-12-10): the fingerprint "as after the write" mixes the recipient's own copy in, so a mismatch does not prove that the carrier lied (see SYN-19).
- **SYN-13 No new privilege.** Transporting does not give the right to write: the owner rules of every set (who can write what) remain those of [SPEC-02 §6](SPEC-02-network-protocol.md).
- **SYN-14 What does not change.** The sets reserved to officers (NET-12, BANK-02, officer tools, security, applications) travel only between officers as today. The `firstHandOnly` sets are not retransmitted. Co-play remains the observer's (NET-13). The officer channel was measured in M25.9 and stays as it is (SYN-70…SYN-72, §6).
- **SYN-15 Declared limit.** To accept the data of an absent author an officer, or an alt of the author, must be online to vouch for the row. They send a few bytes, not the data. It is the compromise compared with signatures (§10).

The following four rules (owner, 2026-12-07, §12 point 7) say **exactly who vouches and how the guarantee reaches the recipient**, so that a client that forwards never gains authority. They refine SYN-11 and SYN-12.

- **SYN-16 Who vouches and how the guarantee arrives.**
  - *Who.* Only: (a) the **author**; (b) a **character of the same account** as the author, with the reciprocal list of NET-10; (c) an **officer according to the recipient's roster at the moment the row is used**. A row vouched for by someone who is no longer an officer when it is used **lapses**: it no longer counts, and the data already written with it stay where they were (they were accepted while it was valid).
  - *How.* A row is vouched **only if the sender of the message, authenticated by the game, is the voucher themselves**. A row forwarded by anyone else is never vouched: it is only a **hint** about where to ask for the data (SYN-40). **Transporting never gives the power to vouch.** The recipient records with the row who vouched for it and in what capacity (author, alt, officer), and the moment.
- **SYN-17 No steps back.** For every author and set the recipient keeps the **most recent** vouched row (first the most recent time, then the number of records). An older vouched row does not replace a newer one. To be able to lapse an officer's row (SYN-16) without losing the author's, at most **two rows** are kept per author and set: the most recent one vouched for by the author or one of their alts and the most recent one vouched for by an officer; the more recent of the two counts, and if the officer's lapses the other remains.
- **SYN-18 Conflicts.** If the author (or one of their alts) and an officer vouch for **different rows for the same instant**, **the author's counts**. When two vouched rows disagree and neither is the author's (for example two officers), the recipient **does not accept records for that row** and asks the **author's account**, if online (`REQ2` to the author or one of their alts); the records already held are not touched.
- **SYN-19 Holding area.** The records transported by others stay in a **separate holding area, never in the Store**, until the fingerprint computed over **all the records of that author in that set** (those already held plus those waiting, as they would be after the write) equals a valid vouched row. If it does not **within 10 minutes** (proposed value, to be measured in M25.5) from the first record waiting for that author and set, the waiting records are **discarded** and the **rejection is counted** ([SPEC-11 §6.3](SPEC-11-data-trust.md)): reason `fingerprint` if the fingerprint does not match, `timeout` if no vouched row has arrived; like `expired` and `roster` today, **neither** puts whoever transported into quarantine, because neither proves it is their fault (the table of SPEC-11 §6.3 is updated in M25.5). *Correction #666 (2026-12-10):* until then `fingerprint` counted against the carrier, and an honest member was quarantined. A mismatch also comes from the recipient's side: its own copy of that author's set is behind or has a hole (a set it does not sync, overheard on `GUILD`), the answer was partial on purpose (`REQ` `h`), a record of the row has expired at the recipient, the recipient refused one record under a set rule, or the vouched row is an officer's or an alt's own stale copy. A forged or altered record is still never written; the caps of the holding area and the flood limits bound what a forger costs. The area lives **only in memory** (a `/reload` empties it) and has a size cap inside the per-sender budget of §6.3. Nothing is written to the Store before the last check (SYN-31).

**Why only vouched rows count.** 128 bits prevent practicable collisions, but **do not prevent a member from inventing a content and its fingerprint**: the fingerprint of a false content is as valid as any other. What gives trust is not the fingerprint, it is **who** vouched for it and **how** it arrived (SYN-16): that is why a row that is not vouched is never an authorisation.

**Cost constraint (measurement M25.S, §10).** SHA-256 in Lua costs about **4.8 ms per KB** in the real client. The fingerprint is therefore never recomputed over a whole set in a single frame: it is kept **incrementally per author and set** (only the author and set that changed are recomputed), with the work given to the executor in slices under the per-frame cap (SYN-51/52). To be evaluated in M25.4: a cheaper canonical form, or the hash of every record cached and then combined (for example by summing or concatenating the record hashes in order) instead of redoing the hash of the contents.

To be verified in the detailed design: the sets with their own rules (`immutable`, `admit`, `compare`, records that wait for another record) have a fingerprint that depends on what every client holds. For these the fingerprint must be defined together with the rule, or they stay with today's model. **Decided in M25.4** (below).

**Status (M25.4, 2026-12-08): done in the code, not yet used on the network** (`Net/Manifest.lua`).

- **Two-level fingerprint.** Every record has a *leaf*: SHA-256 of `AzAccord/leaf/1`, the set and the **canonical form** of the whole record (therefore also id, `author`, `rev` and time), truncated to 128 bits. An author's row in a set is the SHA-256 of `AzAccord/row/1`, the set, the author, the number of records and the leaves in order, truncated to 128 bits; the row also holds the number of records and the most recent time. A change redoes only the leaf of the changed record and its row: this is the hash of the records cached and then combined that this paragraph proposed. The ordered concatenation, and not a sum of the hashes, because a 128-bit modular sum can be forged with the generalised birthday attack (Wagner) over many records.
- **Canonical form.** Strings with their length; numbers with a single way of writing (integers without exponent, the others with 17 digits); tables with the keys sorted by type and then **by byte**. Never the string comparison of Lua 5.1 (`strcoll`), which depends on the client's language: a Korean client and an English one must give the same fingerprint. The same byte order applies to the leaves of a row. A record that arrived through the network's CBOR gives the same leaf as the author's one.
- **Which sets** (the decision on the paragraph above):
  - *in*: the sets that synchronisation shares with the members and that are active on this client;
  - *out, today's model*: the **officer tools** (`officerTool`: they travel only between officers, SYN-14, and every sender is already a voucher, so the manifest adds nothing; the `OHELLO` summaries per group remain); the **short-lived** sets (`volatile`: first-hand only, never transported); a set with **`admit`** (today only `secwatch`, which is also an officer tool: it keeps only some copies and what it keeps depends on the recipient, so a common fingerprint does not exist);
  - the **officer-restricted** records of a shared set (today the bank sheets read by an officer, `Store.IsRestricted`) have a separate row, set name plus `!` (`bank!`): a member and an officer agree on everything both can hold;
  - **`immutable`** (`likes`), **`compare`** (`bankreq`, `legacy`) and **`stamp`** (`ballots`) are covered as they are: for every id every client holds the same record (a total order), and an author's row lists the records whose held version is theirs. In M25.5 the check of SYN-19 compares the vouched row with the row **as it would be after the write**, that is applying the set's rules (`compare`, `transition`) to the waiting records;
  - the records **that wait for another record** (`wait`: an order, a reply, a vote before their parent record) are not in the Store, so they are not in the manifest until they are written. In M25.5 the holding area of SYN-19 keeps them until the parent record, with the same time limit, and the requests ask for the parent first;
  - a record that **retention** removes (`expires`, a deletion older than 60 days) is out, with the same rule as `Store:Prune`, so a client that has already pruned and one that has not yet done it agree.
- **Where.** A separately saved table, `AzerothAccordSyncDB`, per guild (the leaves with the `rev` and time of their record, and the rows), never in the Store: a login does not redo the hash of the whole Store, and a return to v1 finds the Store as it was (SYN-61). Guilds that the account no longer knows are removed; the demo-mode guild stays only in memory. `Manifest:Invalidate` rechecks every record (the leaves that are still right are kept), `Manifest:Recompute` forgets everything and recomputes from the records: it is the basis of the recovery command of SYN-64 (M25.5).
- **Update.** From `STORE_CHANGED` record by record; after a prune, departed members, an imported backup, demo mode or deleted data (`Sync:Invalidate`) every record is rechecked. A record rewritten while its hash is being computed is redone.
- **In slices** (SYN-51, SYN-52). All the work is an executor job in the `check` queue (key `manifest`): a unit is a record, a 64-byte block of SHA-256 (`Hash.SHA256(msg, yield)` calls `yield` after every block) or a row. A job does at most 10 ms of its own work and then puts the rest at the back of the queue, so the first computation of a large archive does not hold up the other checks. The canonical form of a record remains a single unit: its cost in the real client is not measured.
- **Cost.** With the real client's cost (M25.S: 0.3 ms per block, about 4.8 ms per KB, simulated with a fake clock: the tests' `bit` is Lua arithmetic, about ten times slower) 33 records for 126 KB of canonical text are about 0.6 s of SHA-256 in about 290 frames, no step over the cap of 2 ms by more than one block (the worst 2.1 ms). A 1 MB archive would cost about 5 s of work, that is about 2,500 frames (about 40 s at 60 fps), **only the first time**: afterwards only what changes is redone. In the simulator 4 clients holding the same records have the same manifest, even after an exit and a return (no leaf redone) and after a new revision (`Tests/test_manifest.lua`). **Not verified in the real client.**

**Status (M25.5, first part, 2026-12-08): done in the code** (`Net/Vouch.lua`, `Net/Store.lua`).

- **Guarantee** (SYN-11, SYN-16). The `MANIFEST` message carries rows `{ a, s, n, t, f }`; a row is vouched only if the authenticated sender is the author, one of their alts (reciprocal list) or an officer of the recipient's roster. Every other row is a **hint** (at most 4 per author and set, with who sent it), never an authorisation. A row of the officer-restricted set (`bank!`) is not used: those records are not transported.
- **No steps back and conflicts** (SYN-17, SYN-18). Per author and set at most the most recent row of the author's account and the most recent one of an officer (first the time, then the number of records); the more recent counts, and at equal time the author's. An officer's row lapses when, at the moment of use, none of those who vouched for it is an officer any more; two officers giving different rows for the same time block the row until the author's account vouches (it is asked when online) or a more recent row from an officer arrives. **The vouched rows live in memory**, like the holding area: after a `/reload` the online vouchers are needed again (SYN-15).
- **Holding area** (SYN-12, SYN-19). A record of another author from a member who is not an officer (`Store:Check` → `carry`, only for the sets with rows, not `firstHandOnly`, not restricted) waits in memory, per author and set. With a valid row, an executor job (queue `check`, in slices per SHA-256 block) computes the row **as after the write**: the held records of the author in that row plus the waiting ones that the set's rules would make win (`compare`, `transition`, `immutable`), with the leaves that the manifest already has when it can. If number and fingerprint match, the records are written with `Store:Receive` with the **voucher in place of the sender** (`ctx.voucher`): every owner rule still applies (SYN-13). Two copies of the same version with different content: it keeps the last one to arrive, so a right copy that arrives later is still checked. After **10 minutes** from the first record of that author and set it is discarded and counted: `fingerprint` if a valid row existed and did not match, `timeout` otherwise; neither counts for the quarantine of whoever transported (#666). At most 500 records waiting per sender and 2000 in total. Without a valid row the row is asked for (`MANIFEST` with `q`) from the author's account if online, otherwise from an officer, at most once a minute per author and set; only whoever vouches replies, from their own manifest.
- **Announcement** (SYN-30). After a local write of its own records the client announces on `GUILD` the rows of its own manifest for those sets (3–10 s later, when the manifest is ready).
- **Who transports today.** The exchange is still that of protocol 1 (second part of M25.5): a member replies to a request for a set (`RequestSet`) with what it holds, and `RequestSet` asks a member when no voucher is online but a vouched row is known. In the simulator (`Tests/test_sync_v2.lua`, 3 seeds) a newcomer who lost an author's records receives them from a member, after the author and the officer have left, and accepts them with the row that the author had announced.
- **A hundred transported records** (SYN-52): with a cost per clock read, the check and the write are split over many frames, no step of the check beyond the cap plus one unit.
- **Not verified in the real client.**

## 5. Three levels of synchronisation

| Level | Sets | When |
|---|---|---|
| **Always** | presence of the clients, `accounts`, whatever generates a notice that must arrive (bank requests, applications, raid events, rallies, announcements) | in the background, within 15–30 minutes of login |
| **On request** | recipes, bank, quests, manual, builds, polls, statistics and everything else | when the player opens the page that shows them, and only that set |
| **Never now** | everything except urgent messages | in an instance, on a flight, in a vehicle, in combat (ships and zeppelins no: the client does not report them); resumes afterwards, with a random delay |

- **SYN-20** The pause in an instance is always active, with no switch (owner, 2026-12-04). Extended to flights and transports **if the client reports them reliably**: to be verified on the dump and in the game.
- **SYN-21** A page that waits for its data says so (loading state, [SPEC-09](SPEC-09-quality-release.md)) and shows what it has.
- **SYN-22** A newcomer no longer receives the whole archive: they receive the "always" level and then what they open.

Which sets are in which level is a decision of the owner (§12).

**Status of SYN-21 and SYN-22 (M25.7, 2026-12-09): done in the code, to be tried in the game** (`Net/Sync.lua`, `UI/Shell.lua`).

- **The "always" level** (`Sync.ALWAYS`): `accounts`, `bankreq`, `raidev`, `news`, `motd`, plus `guildcfg` and `community`. These last two are a choice of this step: they are the guild's switches that every module reads, not the data of a page (**to be confirmed by the owner**). Presence is the `HELLO` itself; the rallies (`rally`) are short-lived and go out at once; the applications (`gapp`) are an officer set on `OHELLO`, which the levels do not touch.
- **On request.** Every other set is synchronised only after a page that shows it has been opened in the session (`Sync:Want`, called by the Shell with the `Shell.PAGE_SETS` table), then it stays up to date until the end of the session. The type of a group (base, extra, manual, ...) is derived from the roster: for every member the key of every type. The groups of authors outside the roster are no longer asked for.
- **The format.** For the groups of which only some of the sets are wanted, `REQ` carries `ls` (the sets, once) and `lh[i]` (for group i, the most recent time held for each, in the order of `ls`; −1 none; −2 = whole group). Whoever replies sends only the records newer than the times held for those sets, or `NACK` with `n` ("nothing newer"), which counts as a reply: no following provider, no silence, no repetition until a newer version is heard. A reply for some sets serves for a minute a request for the same sets, as the whole ones already do. The presence reply to a newcomer lists only the groups in which whoever replies has newer "always"-level records. Manual and build kit are asked for only after their page has been opened, without the `HB_REQ_AFTER` wait.
- **The loading state** (SYN-21). While a group of the page's types is still to be asked for, or was asked for less than 60 s ago and nothing has arrived from it, the page shows what it has, the status line says "loading the page from the guild" and the refresh button shows the hourglass (it stays clickable). Two new texts in the nine languages.
- **In the simulator** (`Tests/test_sync_levels.lua`): a newcomer receives the others' `accounts` and none of their `contacts` until the roster is opened, then the `contacts` within a minute; a provider with nothing new says so and nobody counts as silent. In the 50 clients of `Tests/test_sync_sim.lua` (seed 42, the same churn as M25.6) with the levels: **the most loaded officer 1072 B/min instead of 1874** (the open point of M25.6), average 334 B/min instead of 397, steady state 79 B/min; everyone's "always" level converges after the mass login in 956 s (a record waits for an officer or its author: no vouched row), 8.8 KB per login (limit of this variant 10 KB: the window lasts until that record). Earlier drafts of the step, on other seeds: 1152–1173 B/min.
- **The open point of M25.6.** Partly found: with the levels a partial reply marked "filtered" no longer served the others (every newcomer received its own) and the presence reply listed all the groups that differed only in `contacts`, in several parts by whisper; both fixed. An unverified hypothesis remains for the officers' load without levels: whoever hears a member's reply on `GUILD` keeps the records waiting without a vouched row, stays behind and asks an officer (`chooseProvider` without a row chooses only officers).
- **Not verified in the real client.**

**Status of SYN-20 (M25.3, 2026-12-08): done in the code, to be tried in the game.** The rules are in [SPEC-02 §4, point 8](SPEC-02-network-protocol.md#4-synchronisation). The pause in an instance no longer has the switch. In combat nothing is discarded: Sync sends nothing and resumes 3–15 s (random) after the end. On leaving an instance, a flight or a vehicle it resumes after 5–60 s.

Check of the client dump (`../WoW-Addons/docs/api.json`, version 1.60.1, build 70170):

| Case | What the client says | Outcome |
|---|---|---|
| Flight (taxi) | `UnitOnTaxi("player")` (boolean, never nil); events `PLAYER_CONTROL_LOST` and `PLAYER_CONTROL_GAINED` | **paused** |
| Vehicle | `UnitInVehicle("player")`; events `UNIT_ENTERED_VEHICLE` and `UNIT_EXITED_VEHICLE` | **paused** (in today's content there may be no vehicles) |
| Ship, zeppelin | no function and no event says that the player is on a transport | **out** |

Deducing a ship from a position that changes at zero speed is not reliable and is not done. The dump only says that the functions exist: that they answer correctly in the game must be proven by the owner.

## 6. Protocol v2

No compatibility with v1 and no return to v1 when a v2 client meets a v1 one (owner, 2026-12-04: before `v1.0.0` it can be broken). **The upgrade does not rely on a notice**: the version is explicit, incompatible messages are rejected before being read, the local data are not touched, there is a migration phase and a recovery path for those who upgrade late (SYN-33, SYN-34 and SYN-60…SYN-64 in §9).

| Message | Channel | Content |
|---|---|---|
| `HELLO2` | GUILD | version, fingerprint of the whole manifest of the "always" level, capabilities. A few bytes: if it equals the listener's, nothing else happens |
| `MANIFEST` | WHISPER, on request | the manifest rows for a level or a set; only those that the asker does not already have (in blocks, as `BHELLO` does today) |
| `REQ2` | WHISPER | `author, set, expected fingerprint`: one set of one author, not the whole author |
| `REC2` | WHISPER | the records asked for; the recipient verifies the fingerprint before writing (SYN-12) |
| `NACK2` | WHISPER | "I no longer have them" or "I am busy": the asker moves to the next provider |
| `OFFICER…` | OFFICER | the officer tools, as today |
| `UPGRADE` | GUILD, on the **v1 prefix** | header only, no data: makes a v1 client show the newer-protocol notice (SYN-34) |

- **SYN-30** A local change is announced with only the manifest row on GUILD (a few bytes); the records are asked for by whoever needs them. Urgent messages (`ALERT`) stay immediate.
- **SYN-31** The recipient's sequence: shape and size, sender, fingerprint, revisions, set rules, write, update of its own manifest. Nothing enters the Store before the last check.
- **SYN-32** An unrequested push no longer exists: it is announced and the request is awaited. This is what removes the whispers of §1.
- **SYN-33 Explicit version, new prefix.** v2 uses a **new addon prefix**, different from `AzAccord` (today `Codec.PREFIX`, 8 characters; the text of every message begins with `<version>|<type>|`), registered with `C_ChatInfo.RegisterAddonMessagePrefix`: a v1 client does not even listen to it. The dump (`../WoW-Addons/docs/api.json`) describes the function (argument `cstring`, result `RegisterAddonMessagePrefixResult`) but **does not give the length limit**: the client's known limit is 16 bytes, so the prefix (for example `AzAccord2`, 9 bytes) uses at most 16 and M25.5 checks in the game the result of the registration and that the 255-byte limit per message counts the prefix (today `Transport.maxWire` already subtracts it, for prudence). Every v2 message also carries the **protocol version** in the clear header (`2|…`): the recipient reads **only** the header and discards, **before any decoding into data or any write**, a message with a version different from the one it speaks, with an unknown type or with the wrong shape, and counts it (reason `version`, `type`, `shape`).
- **SYN-34 Signal to v1 clients.** Since a v1 client does not hear the new prefix, it would never see the "a newer protocol exists" notice (`PROTOCOL_NEWER`, `UPDATE_NOTE_PROTOCOL`: today it triggers when a message with a version greater than 1 arrives on the `AzAccord` prefix and **it is already in the code**, `Net/Codec.lua` and `Net/Transport.lua`). A v2 client therefore sends, **on the v1 prefix**, in GUILD, a header-only `2|UPGRADE|` message (no data, a v1 client rejects it as "newer" before decoding it) at login and then at most every 30 minutes. It is information, **not a step that security depends on**: it does not change what a v1 client accepts (nothing, SYN-60).

**Status (M25.5, first part, 2026-12-08).** Done: the `AzAccord2` prefix (9 bytes) with `2|` in every message; the discard after the header alone with the reasons `version`, `newer`, `type`, `shape`; the `AzAccord` prefix read only in the header (SYN-60, SYN-62), the `2|UPGRADE|` signal (SYN-34: after login, then only after hearing a v1 client, at most every 30 minutes; never saved in the end-of-session queue); the `MANIFEST` message. Left to the **second part**: `HELLO2`, `REQ2`, `REC2`, `NACK2` in place of `HELLO`, `BHELLO`, `DIGEST`, `REQ` and `REC` for the shared sets, the end of unrequested pushes and of the designated officer (SYN-32), and the measurement of the traffic of §11 in the simulator. **To be checked in the game:** that `C_ChatInfo.RegisterAddonMessagePrefix("AzAccord2")` succeeds (the dump does not give the length limit; the prefix is 9 bytes) and that a v1 client shows the notice at the signal.

**Status (M25.5, second part, 2026-12-08): done in the code** (`Net/Sync.lua`).

- **The names.** The messages keep today's names: the "2" of `HELLO2`, `REQ2`, `REC2` and `NACK2` is the version in the header (`2|HELLO|`, `2|NACK|`), which a v1 client never reads (SYN-60). This way the 34 test files that read them remain valid.
- **No push** (SYN-32). Whoever hears a `HELLO` (or a `DIGEST`) and is ahead sends nothing. Only the presence reply to the **first** `HELLO` of a session carries in `d` the summary entries (11 bytes each, no data) of the groups in which it is ahead: the groups of its own account always, those of others only from the client and from the two officers chosen with a hash of the newcomer (`HI_REPLIERS` = 1, `OFFICER_REPLIERS` = 2: so whoever has no vouched rows immediately knows officers who hold those groups, and its requests are divided among them; the hash of `Hash.Fast` is mixed as in `Sync.BlockOf`, `Sync.Rank`: on its own it ordered the GUIDs of a realm almost identically and a client was chosen by almost everyone); whoever has nothing and is not chosen keeps silent (except whoever takes the rare sightings, SPEC-19 §3.3). As before remain: the `OHELLO`s between officers (SYN-14) and the resend of one's own versions of NET-01.
- **One provider** (SYN-40, SYN-41). Whoever hears a `HELLO`, a `DIGEST` or a presence reply remembers who holds which version of every group (`holders`, at most 12 per group). What it lacks it asks for after 1–5 s, for each group **from only one** of those present who hold the newest version: the author's account first; then, if it holds a vouched row at least that recent for that author (`Vouch:KeyTime`), any member chosen with a hash of itself, of the group and of the member; without a row, an officer who holds that version (their records do not ask for rows), otherwise **nobody for now**: a member's copy could not be checked (the limit of SYN-15), and the group is asked for again when the author or such an officer is heard. The `DIGEST` of a `BHELLO` is sent by a client chosen by hash among all; when the chosen one is a member, the officer designated for whoever sent it also replies (NET-04): without vouched rows the newcomer could not take a member's copy of an absent author, and without that `DIGEST` it would not know any officer who holds it (fix after M25.8, `Tests/test_addons_census.lua`). A request for a set (`RequestSet`) goes to the author's account, then, with a vouched row, to anyone by hash, otherwise to the officers.
- **Only what is missing.** `REQ` carries `w` (the most recent time expected), `h` (the most recent time held; −1 = the whole group) and, for "same time, different fingerprint", `f` = the fingerprints of the rows of its own manifest for that author: whoever replies sends only the records newer than `h` and, for a whole group, only the sets whose row differs. The reply goes on `GUILD` (a single one for all those waiting, NET-04) and is not repeated within 60 s if the last one already contained those records. The same pair of versions (the newest known, the one held) is asked for once only, and again after 10 minutes (`REQ_AGAIN`) only if in the meantime no record of that group has arrived (a lost reply; if the records arrived and the group stays different, the asker rejected them, and it is not asked for any more); the same for "same time, different fingerprint": a record that the asker rejects does not come back at every `HELLO` (cause 3 of §1, in v2).
- **`NACK`** (SYN-42). Whoever no longer holds the group at version `w` replies `NACK` with the keys; the asker tries the next provider, at most 3 per group in 10 minutes, then waits for the next summary. Already here a "busy" `NACK` (SYN-43, in the simplest form): whoever has 10 or more messages in the send queue (`BUSY_QUEUE`) replies `NACK` and does not offer itself to newcomers, so the next provider serves (the build kit, held by a single officer, made it go over the 3072 B/min cap of SPEC-10 Q115). The 15 s silence, the limit of N requests at a time and the precedence to whoever has most need belong to M25.6 (§7, "Status (M25.6)").
- **Vouched rows saved** (decision of this step, on SYN-15 and SYN-64). The vouched rows are kept in `AzerothAccordSyncDB` with the manifest (at most 4000 per guild, the oldest go away), with who vouched for them, in what capacity and when (server time). SYN-16 is checked **at use**: an officer's row counts only while one of its vouchers is an officer in the current roster, so saving them does not give authority back; they serve to check a transported record when no voucher is online, as SYN-15 asks, and for the choice of the provider. `/accord sync reset` forgets them (SYN-64). Hints and holding area stay in memory.
- **A vouched record that waits** for another record (`wait`) is retried as sent by its voucher (`ctx.voucher`, with their name), never by whoever transported it.
- **In the simulator** (`Tests/test_sync_repeats.lua`, 5 seeds, 10 clients with 3 officers, 2 hours of writes, exits and returns, then 40 minutes with everyone online; client 1 is the Guild Master): compared with the same test with the exchange of the first part, the Guild Master sends **96 whispers instead of 556 (−83%)** and **110 `REC` instead of 637 (−83%)**; all the clients together 1101 whispers instead of 2890 and 356 KB on `GUILD` instead of 415; no missing record on any seed. Per seed the whispers drop by 80–85% and the `REC` by 66–90% (one seed in five at −66%): the target applies to the sum of the seeds, as §11 measures a whole evening. The requests go 97% to the author's account (in that test the authors are almost always online), the rest to officers (2%) and members (1%). In the 50 clients of SPEC-09 §2 (exits, returns and lockdown every 30 s, 1% losses) the churn costs 392 B/min per client on average (budget 500) and 1.6 KB/min at most (cap 2 KB); after the mass login everyone aligns in 655 s, 4.0 KB per login. One's own rows are announced no earlier than 5 minutes after login and at most every 10 minutes (collected together), so the login does not weigh more (SPEC-02 §4: a late login with a list of 400 recipes costs 6.1 KB to the whole guild). At equal time with different digests the version of the author's account counts, or the most widespread; the rows are asked for only from whoever asked for the records from a member, collected in one message per voucher every second; a copy that does not match does not make anything else be asked for (it waits its time, then the group goes to the author or to an officer). **Not verified in the real client**: the measurement that counts is the session of §11 (M25.8).

### The officer channel (M25.9, 2026-12-09): measured, left as it is

M25.5–M25.7 brought the members' synchronisation to the v2 model; the officer channel stayed that of SYN-14: every `OHELLO` carries the per-group summaries `s` (the restricted bank sheets, `bank!`), `m` (`timeline`, `absence`, `onotes`, `trials`, `ocfg`), `sc` (`secwatch`, `seclabel`) and `ap` (`gapp`, `gblock`), and the officer designated for whoever sends it pushes by WHISPER the records of the groups in which it is ahead, also at "same time, different fingerprint". It is cause 3 of §1 remaining on this channel. Before building manifest rows, `OMANIFEST` and requests between officers, M25.9 measured how much it weighs.

**Measurement** (simulator, `Sim:watchChannels`: the bytes of every client per channel class, `GUILD`, `OFFICER`, the whispers with officer records or their exchange, the other whispers).

| Test | Most loaded officer | Officer channel (`OFFICER` + officers' whispers) |
|---|---|---|
| `Tests/test_sync_sim.lua`, 50 clients with the levels, seed 42, 45 minutes of churn | 1072 B/min (unchanged) | **4 B/min (0.3%)**: only the `OHELLO`s; GUILD 759, other whispers 309. Without the levels: 1874 B/min, channel 4 B/min (0.2%) |
| `Tests/test_sync_repeats.lua`, new case: 10 clients of which 4 officers who write notes and absences and watch the guild (security on), exits and returns for 2 hours, then 40 minutes with everyone online; 5 seeds | 74–90 B/min | **37–52 B/min** (`OFFICER` 18–25, whispers 14–30); on average per officer 27 out of 62 B/min |

Over the 5 seeds the officers received by WHISPER 139 officer records, 48 of which already held at that version or newer: the waste of cause 3 is about 10 records per officer in 2 hours 40 minutes, because the push memory of M25.1 (§1.1) applies here too. Removing **all** the officers' whispers (the most that the v2 model could remove: the `OHELLO`s and the `REC`s on `OFFICER` of local changes remain) the most loaded officer would save at most 30 B/min, less than 3% of their 1072.

- **SYN-70 The officer channel stays on SYN-14.** `OHELLO` summaries per group, pushes by the designated officer with the memory of M25.1, records only between officers (on `OFFICER` once proven, otherwise by whisper). The v2 model (rows, requests with `h`/`f`, no push, one provider among the online officers) would cost a second exchange to maintain and prove for a gain below the noise of one seed. The question reopens if a measurement shows the officer channel above **100 B/min** for an officer (the new case of `Tests/test_sync_repeats.lua` checks it) or above 10% of the traffic of the most loaded officer in the measured session of §11.
- **SYN-71 `secwatch` stays on today's model.** With `admit` (SEC-24) every officer holds different copies, so a common fingerprint does not exist; the "already seen" fingerprints (the recipient remembers the leaves judged, held or not, and excludes them from requests) would serve only inside the exchange of SYN-70, which is not done. The weeks in progress go out at most once an hour (§6.2 of SPEC-26) and the channel test includes them.
- **SYN-72 Out on purpose.** The short-lived first-hand sets (`groups`, `rally`): GRP-02 forbids retransmitting them, they are small and they expire. The records that wait for another record (`wait`: orders, board, auctions, polls, bingo, secret Santa, season, recipe catalogue): once written they are already in the manifest, and the requests already ask for the parent record first (§4).

## 7. Provider choice

- **SYN-40** Whoever needs `author / set / fingerprint` knows from the manifests heard which clients hold them. It chooses one, not all.
- **SYN-41** Order of preference: the author or one of their alts if online; then a client chosen with a hash of (asker, fingerprint), so different requests spread over different clients without coordinating.
- **SYN-42** A `NACK2` or 15 seconds of silence: the next provider. Three attempts, then a growing wait. It stops as soon as the records arrive from anyone.
- **SYN-43** A client serves at most N requests at a time and replies `NACK2` to the others. N is to be measured; the starting point is 2.
- **SYN-44** Precedence goes to whoever has most need, not to rank. The data of §1 say that officers are those who **send** the most, not those furthest behind.

**Status (M25.6, 2026-12-09): done in the code** (`Net/Sync.lua`). The choice of the author or an alt, then of the hash, and the `NACK` already belonged to the second part of M25.5; here the rest is added.

- **Silence** (SYN-42). After every request a check starts at `REQ_SILENCE` = 15 s: a group still waiting, of which no record has arrived and from which the provider has sent **no** `REC` (a provider that is sending something else is alive), moves to the next provider as for a `NACK`. A late `NACK` from a provider already left for silence does not count against the one asked now.
- **Three attempts, then growing waits** (SYN-42). At the third failed provider the group waits `REQ_BACKOFF` = 300, 600, 900 s (the last one repeats) and then starts a round again with all the providers open again. Before it waited for the next summary. As soon as a record of the group arrives, from anyone, the attempts and the wait end.
- **Service limit** (SYN-43). A client serves at most `SERVE_MAX` = 2 requests at a time. A slot is taken from the start of the reply to the end of its record stream, or, for a short reply, for the time of its messages on `GUILD` (at most 20 s). Requests for a single set (a page that serves immediately) are not affected, nor is whoever already has a slot. Whoever finds the slots taken waits up to `SERVE_WAIT` = 8 s (less than the 15 s of silence), at most 3 waiting; once the time has passed, or if one arrives who has more need, it receives `NACK` and its client moves to the next provider.
- **Precedence** (SYN-44). When a slot frees up it goes to whoever has **most need**: the number of records to send (the request says what it has with `h` and `f`), and at equal need the oldest. The rank of the asker does not enter: an officer who asks for little waits after a member who asks for a lot. The value of N (2) is the starting point; it is measured with `/accord debug` (line "sync v2 limits") and with the session of M25.8.
- **In the simulator** (`Tests/test_sync_providers.lua`: 8 clients online with the data and 4 newcomers after 14 minutes, two seeds): with all the authors online the most loaded serves 4–5 requests against an average of 2.6–3.6; with four authors out, 5 and 4 against 2.8 and 3.5; nobody over double the average, and the newcomers miss nothing. - **Known cost for the officers: to be declared.** In the 50 clients of SPEC-09 §2 (seed 42, exits, returns and lockdown for 45 minutes) the **most loaded** client of the test, an officer, goes from **1554 B/min on `main` to 1874 B/min with this step (+20%)**, under the cap of 2 KB; the average stays 397 B/min per client (budget 500) against 392. In §11 (5 seeds of `Tests/test_sync_repeats.lua`) the Guild Master sends 87 whispers instead of 96 and **118 `REC` instead of 110 (+7%)**.
- **What is known and what is not about the cause.** What is known: with the first choice of waits (30, 60, 120, 300, 600 s) the most loaded client reached 2152–2834 B/min, over the cap (in one case 645 `REC` sent on `GUILD` against the 350 of `main`, 58 replies against 38), even with the service limit disabled or the silence timer switched off: they are not the cause. With waits of 300, 600 and 900 s the effect drops to 1874 B/min. In the test with 645 `REC` the officer's new counters (silences, full slots, `NACK`) were all at zero: those asking it for more were other clients, partly because of the 50 silences out of 382 requests (13%) that make the request move to another provider, which replies again on `GUILD`. **The precise cause is not known**: the number changes a lot from one test to another (any change is enough to move who is the most loaded), so 1874 is a measurement, not a guarantee. **Open point for M25.7**: find out why the requests after a silence or a `NACK` concentrate on the officers, and measure over several seeds (the 50-client test has only one). The officers' traffic must also be watched in the measured session of M25.8.
- **Not verified in the real client.**

## 8. Paced work

- **SYN-50** Three separate queues: messages received, verification of the fingerprints, writing to the Store and notice to the modules.
- **SYN-51** A single executor for all of them, with a time cap per frame: 2 ms outside combat as a starting point, 0 in combat and in an instance. The value is adjusted with the diagnostics.
- **SYN-52** Every unit of work must fit under the cap on its own: a `REC2` of a hundred records is written in groups, and the `STORE_CHANGED` events are emitted in groups. Checking the cap after a 30 ms job is of no use.
- **SYN-53** The roster rebuild, the summary and the Action Center go through the same executor.
- **SYN-54** The overload protection (#623) remains as the last defence.

**Status (M25.2, 2026-12-08): done in the code, to be measured in the game** (`Core/Executor.lua`).

- **The three queues** (SYN-50): `write` (the records written to the Store and the notices to the modules: the roster rebuild, the Action Center, the login summary, the Bank page redrawn after a data change), `check` (the comparison of the `HELLO`, `BHELLO`, `OHELLO`, `DIGEST` summaries and the reading of the summary before a `HELLO` sent; the manifest fingerprints of M25.4, §4), `receive` (the `REQ` requests). They are emptied in this order, each in order of arrival.
- **The cap** (SYN-51): 2 ms of work per frame outside combat, 0 in combat; in an instance, while synchronisation is paused there (SPEC-02 §4.8, always active since M25.3; on a flight and in a vehicle the cap stays the normal one), only the jobs that the raid serves there (the `REC`s written there) run, with the normal cap. A job runs at once, in the frame in which it arrives, as long as nothing is waiting and the frame still has room; otherwise it waits for the following frames. While nothing of what is waiting can run (in combat, in an instance, Accord paused) the executor does not check at every frame but every 0.5 s; so the login summary and the Action Center also wait for the end of combat. `/accord debug cap <ms>` changes the cap for the session (from 0.5 to 16 ms) and the *Executor* section of `/accord debug` reports jobs, waits, queue peaks and the worst step.
- **The units** (SYN-52): a job is a coroutine that calls `yield()` between its units, and `yield()` defers the rest to the next frame only when the cap is reached. The units: a record received, a listener of `STORE_CHANGED`, `ROSTER_UPDATED` and `ACTIONS_CHANGED` (`Bus:EmitPaced`), a roster row, an Action Center provider, a record and a group of the Sync summary, an item or an entry of the Bank page's log. `yield()` is never called inside a `pcall` of the job (Lua 5.1 does not allow it): a function that can stop receives `yield` as an argument, the other callers do not pass it. A guild change stops what remains; the Sync summary read in paced mode is kept only if nothing changed in the meantime.
- **Roster** (SYN-53): a generation counts the changes; one that arrived during the rebuild leaves the old list (`IsStale`) and is not lost, and the rebuild of a reader finished earlier wins over a slower one.
- **Limits** (SYN-54): 300 jobs per queue; the Sync messages waiting up to `DEFER_MAX` (300), of each summary only the sender's last one, the rest left out and counted. The executor does nothing while the #623 protection has put Accord in pause.
- **The Bank page** (session after M25.1, `UI/Bank.lua:512`: worst 113 ms, about 9 MB): the heavy path was the merge of the bank logs (`BankLog:Entries`), redone in full, in pairs, at every call of the page, of the mail suggestions for every request, of the goals and of the summary; the fix #640 does it in a single pass and keeps it until the log records change. On top of it, here: the redraw after a data change is an executor job, with the rows of the mode (*Requests*, log) read in paced mode beforehand; the log rows build their texts at first read (an item that the page does not show is no longer asked of the game); the *Requests* page does not sort twice. In the offline tests (logs of 10 members, 9 sheets, 4869 entries), with the two changes, the redraw of the log drops from 1.3–1.5 s and 28 MB to 25–100 ms and 3.4 MB. The sorting of the table remains a single unit: with thousands of entries it still exceeds the cap.
- **In the simulator** (`Tests/test_executor.lua`): with a fixed cost per unit (a fake clock), a `REC` of 100 records is written in 19 frames, at most 6 records per frame; on the real clock (3 seeds, a Guild Master who logs in with 7 companions who wrote their records) 389 steps, 17 over the 2 ms cap, none over 16 ms, the worst 14 ms. The test machine's clock is a wall clock: with the machine at 100% (the game and other tests running) one round had given 9 steps out of 432 over 16 ms, not repeated afterwards. The measurement that counts remains the session of §11.
- **Outside this step:** the decoding of a message in `Transport` stays in the frame in which it arrives; the `HELLO` asked for by hand (refresh button), the login events (`SKILL_LINES_CHANGED`, `GUILD_CHANGED`) and the timers of `Security.lua`, `Timeline.lua` and `Progress.lua` (§1.1) do not yet go through the executor; the memory allocated per entry does not change. #618 is addressed (Accord's work in a frame has a cap) and stays open until the measured session.

## 9. Migration

- The saved data stay as they are: no record has to be rewritten or re-signed. At the first start with v2 every client computes its own manifest from the records it holds.
- The Store remains `set → id → record`. The manifest is added, recomputable at any moment, **in a separate table** (like `AzerothAccordDiagDB`; since M25.4 `AzerothAccordSyncDB`, §4): a return to v1 finds the Store as it was.
- v2 comes out as a single version, to be installed across the whole guild: as long as v1 and v2 coexist the two groups do not exchange data. This must be written in the release notes.

The notice in the release notes is **not enough** (owner, 2026-12-07, §12 point 7). The following rules make the upgrade safe even for those who do not read it:

- **SYN-60 Explicit version and incompatible messages rejected.** New prefix, version in every message, discard before any decoding or write: SYN-33. A v1 client and a v2 one exchange nothing; a v2 client never replies to a v1 message and does not write its content.
- **SYN-61 No damage to local data.**
  - The Store is not rewritten (above) and the holding area and the manifest are outside the Store.
  - At the **first start with v2**, before changing anything, the client makes **an automatic safety copy** with the personal backup of M7.5 ([SPEC-11 §4](SPEC-11-data-trust.md), `Data/Backup.lua`, `Backup:Export()`): the text is kept in the account's saved variables in a single place (replaced only by another first start of a major version) and is **never sent**. The backup of M7.5 contains only the player's **own** data (not the records of others, which synchronisation brings back): it is the limit of the copy, and it is sufficient because what the player cannot get back elsewhere is exactly this. If the text exceeds the size limit of the saved variables, the client says so and points to the manual backup (the Backup tab of the Settings, SPEC-11 §4.3); it does not block the start.
  - The manifest can be **recomputed at any moment** from the records (SYN-63).
- **SYN-62 Migration phase.** A v2 client recognises those who still speak v1 **by hearing the v1 prefix** (of which, after the upgrade, it reads only the sender and the clear header, never the content, SYN-60): it keeps the list in memory, with the last moment it heard them, and **sends nothing to those clients**. The **officers** see a notice "N members still use the old version" **with the names**, as long as there are any (a notice like the other officer ones, with no new switches, [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md); texts in the nine languages, M25.8). The v1 clients already see the "a newer protocol exists" notice (SYN-34, `UPDATE_NOTE_PROTOCOL`), because a v2 client sends them the header-only signal on the v1 prefix.
- **SYN-63 Whoever upgrades late.** A client that upgrades days later **keeps all its data**, computes its own manifest from its own Store and aligns like any other (the "always" level at the first `HELLO2`, the rest on request, §5): no special step. The changes made while it was still on v1 (its records, changed with v1) are announced with the rows of its manifest like any local change (SYN-30); the records of others that it held and that have changed in the meantime are replaced by the vouched ones, with the usual revision rules.
- **SYN-64 Recovery.** A command (proposed name: `/accord sync reset`) **resets only the synchronisation state**, that is manifest, vouched rows, holding area and provider state (wait counters, list of v1 clients), and **recomputes it** from the records with the executor in slices (SYN-51). It **deletes no data**: neither the Store, nor the settings, nor the outgoing queue, nor the personal data. It says what it did and how many sets it recomputed. It serves whoever has an out-of-sync manifest and whoever wants to start over without reinstalling.

**Status (M25.5, first part, 2026-12-08): done in the code** (`Net/Upgrade.lua`).

- **SYN-61.** At the first start with protocol 2, before synchronisation changes anything (the module starts at login before the manifest and Sync), `Backup:Export` is kept in `AzerothAccordDB.syncBackup` = `{ proto, at, addon, text, length }`, a single copy, redone only at the first start of a higher protocol; never sent, never printed (it contains the account token). If it cannot be done (text too large, error) the reason is kept and a chat line points to the Backup tab; an account without its own data (without a token) has nothing to copy. The Store is not touched.
- **SYN-62.** The list of v1 clients is `Transport:V1Peers()` (names and last time, in memory). **M25.8 (2026-12-09):** to the officers an Action Center row "N members still use the old version of Accord" with the names (six, then "and N others") as long as there are any, and a notice of the *Officers* module about a minute after the first ones are heard, updated (not repeated) when others are heard (`Upgrade:OldClients`, `Upgrade:ActionRows`, `Upgrade:OldNotice`); nothing to members; no new switch. To be verified in the game ([M25 checklist](../checklists/M25.md)).
- **SYN-64.** `/accord sync reset` (`/accord sync` alone explains): `Manifest:Recompute` (in slices), vouched rows, hints and holding area, list of v1 clients, Sync memory (requests, pushes, replies, summary); it says how many sets it recomputes and how many waiting records it discarded. Never the Store, the settings, the outgoing queue, the personal data. In an instance or in combat the recomputation waits like every executor job.
- **Test:** `Tests/test_sync_v2.lua` (copy at first start and only once; the case in which it cannot be done; reset; signal; protocol 1 messages never decoded); `Tests/test_transport.lua` and `Tests/test_codec.lua`. **Not verified in the real client.**

## 10. Digital signatures: out of the first version

Signing the records with a key per account (Ed25519) would also remove the limit SYN-15. It does not enter the first version because:

- the client does not expose, as far as the dump shows, a native signature; a verification in pure Lua 5.1 costs, **measured outside the game**, about 12 ms on a free machine (the initial estimate was tens or hundreds), and this client interrupts scripts that run too long;
- the keys would live in the SavedVariables, which are not synchronised between two computers of the same player and can be lost: export, rotation, revocation and recovery would be needed;
- the data of whoever left the guild would never be re-signed.

**One-day test** (decision in §12, point 2: it is done, in parallel): measure an Ed25519 verification in Lua in the real client. Under 5 ms per verification, with one signed manifest per author and not one record at a time, signatures can be added on top of the same transport. Otherwise the question is closed.

**Status of the test** (2026-12-07). Tool ready: `tools/bench/AccordBench/` (a separate development addon, never in the package; the `README.md` in the folder says how to install and launch it). Measured outside the game, with the Lua 5.1 of the test bench: **about 12-13 ms per verification** of a 200-byte manifest on a free machine, 20 ms and more with the PC busy; the curve alone about 9 ms, the rest is the hash (SHA-512 of 264 bytes: about 1 ms with the `bit` calls at the cost of a native call, 4 ms with the table version used if `bit` is missing); SHA-256 of 2 KB about 4 ms (same estimate). The dump has no native hash, HMAC or signature function: `C_EncodingUtil` has only Base64, hexadecimal, CBOR, JSON and compression, so the SYN-10 fingerprint also remains SHA-256 in Lua (like `Core/Hash.lua`). **Measurement in the real client** (WoW Forever, client 1.60.1, free PC, 2026-12-07, tool launched by the owner with `/accordbench`: 5 series of 50, one of 200, a single verification without slices): Ed25519 verification of a 200-byte signed manifest, **median 15.15-15.36 ms**, mean 15.23-15.44, minimum 14.83, maximum 17.45; the single verification in one go 16.32 ms (the client did not interrupt it). Where the time goes (mean, ms): decoding 0.73, hash 2.3-2.4, table A 0.7, curve 10.8, encoding 0.7. First verification with the base-point table: 15.3-16.6 ms. No wrong answer; the `bit` library is there; the generated code for the field is true. SHA-256 of 2048 bytes: median 9.76-9.88 ms (minimum 9.55, maximum 10.32), that is **about 4.8 ms per KB**; SHA-512 of 264 bytes: median 2.14-2.21 ms. Outcome of the tool: **OVER the 5 ms limit, about 3.0-3.1 times.**

**Conclusion.** By the owner's decision of 2026-12-07 (§12, point 2: under 5 ms, otherwise the question is closed) **digital signatures are closed for M25**; the vouched fingerprints remain (SYN-15).


## 11. How success is measured

Same session as §1 (Guild Master, evening of play, 4–6 hours), with the on-disk diagnostics:

| Measure | Today | Target |
|---|---|---|
| Whispers sent by the Guild Master | 2024 | −70% at least |
| `REC` sent by the Guild Master | 3459 (at 4 h 21 min) | −70% at least |
| Messages dropped on overflow | 547 | 0 |
| Queue peak | 200 | 60 at most |
| Calls over 50 ms | 29 | 5 at most |
| Calls over 16 ms | 787 | −80% at least |
| Records accepted without a vouched fingerprint | — | 0 |
| Share of requests served by non-officer members | 0% | over half |

The targets are proposals, not results. In addition: time for a newcomer to have the "always" level, average number of providers tried per request, maximum time to verify a fingerprint.

The "Today" column is the session of §1, before #628. The measured session of §1.1 (after #628–#630, 6 h 43 min) already gives 0 dropped, queue peak 50 and −80% of calls over 16 ms per hour; per hour the whispers dropped by 29% and the `REC` by 43%. The measurements are compared per hour, because sessions do not last the same. Before repeating the session the diagnostics sample block must be removed (§1.1), or the calls over 50 ms count the measurement itself.

## 12. Owner decisions (2026-12-07)

The owner approved the specification and chose the recommended options throughout.

1. **Trust.** Vouched fingerprints (SYN-10…SYN-15), not per-account signatures. The limit SYN-15 is accepted.
2. **Signature test** (**resolved**, 2026-12-07: in the real client about 15 ms per verification, over 5 ms; signatures closed, see §10). The one-day measurement of §10 **is done, in parallel** with the rest ([M25.S](../roadmap/M25-sync-v2.md)). If the verification of a signed manifest per author costs less than 5 ms in the real client, signatures can be added later on top of the same transport; otherwise the question is closed.
3. **Levels.** In "always" the minimum: the presence of the clients, `accounts` and whatever generates a notice that must arrive (bank requests, applications, raid events, rallies, announcements). Everything else is on request.
4. **Fingerprint.** 128 bits (16 bytes per row).
5. **Pause.** In an instance and in combat always active. On a flight and on transports only if the client reports them reliably, to be verified on the dump (`../WoW-Addons/docs/api.json`) and in the game; otherwise they stay out.
6. **Release.** v2 comes out as `v0.25.0` ([ADR 0020](../adr/0020-one-version-per-milestone.md)), with the notice that the whole guild must upgrade together. `v1.0.0` moves to **after M25**: the protocol break must come before v1.
7. **Clarifications after the specification review** (owner, 2026-12-07, rules proposed and approved). (a) *Who vouches and how:* only the author, one of their alts or an officer according to the recipient's roster at the moment of use, and a row is vouched only if the authenticated sender of the message is the voucher; a forwarded row is only a hint; no steps back; the author wins over the officer; holding area outside the Store (SYN-16…SYN-19). (b) *Upgrade:* the notice alone is not enough; explicit version with a new prefix and incompatible messages discarded before any decoding, no damage to local data with an automatic safety copy at first start, migration phase with the list of v1 clients for the officers, recovery for those who upgrade late and a command that resets only the synchronisation state (SYN-33, SYN-34, SYN-60…SYN-64).

## 13. Step plan

Every step (M25.0…M25.9 in the [milestone](../roadmap/M25-sync-v2.md)) is a PR with its tests; no step starts before the previous one is on the main branch and measured.

| Step | Content | Done when |
|---|---|---|
| 0 | On-disk diagnostics (#630, **done**) and a measured session by the owner (**still to do**) | it is known which sets stay behind between the clients, and why |
| 1 | Fix for the cause found at step 0 in today's protocol | the unrepeated pushes drop towards zero in a session |
| 2 | Executor with a per-frame cap (§8), applied to reception, writing, roster, summary, Action Center | no call over 16 ms in those entries in the simulator and in a session |
| 3 | Pause in an instance always active; flights and transports if verified (SYN-20) | tests; verified in the game |
| 4 | Manifest with 128-bit fingerprint, computed and kept up to date, still without using it on the network | equal between two aligned clients in the simulator |
| 5 | `HELLO2`, `MANIFEST`, `REQ2`, `REC2`, `NACK2`, new prefix and signal to v1 clients, rules SYN-10…SYN-19, safety copy at first start and recovery command (SYN-33, SYN-34, SYN-60, SYN-61, SYN-64); removal of pushes | the tests of §14; the simulator converges with the traffic of §11 |
| 6 | Provider choice and service limits (§7) | in the simulator no client serves more than double the average |
| 7 | "Always" and "on request" levels (§5), with the loading state of the pages | a newcomer in the simulator receives only the "always" level |
| 8 | Release: notes, wiki, coordinated upgrade notice, notice to officers about clients still on v1 (SYN-62) | the session of §11 repeated by the owner |
| 9 | Officer channel on v2 (added on 2026-12-09): first the measurement per channel; build only if the share is not negligible | **measured: negligible, left on SYN-14** (SYN-70…SYN-72, §6) |

## 14. Mandatory tests

| Scenario | Result |
|---|---|
| The author sends their own records | accepted |
| A member forwards records that give the vouched fingerprint | accepted |
| A member forwards modified records | discarded, nothing written, rejection counted |
| A member announces a manifest row for another author | ignored: it is not vouched |
| An officer vouches, a member transports | accepted |
| No voucher online | the records are not accepted; they are accepted when a voucher arrives |
| Record of another guild | discarded |
| Revision older than the one held | discarded as today |
| Officer-restricted set from a member | discarded |
| `firstHandOnly` set forwarded | discarded |
| v1 client towards v2 client | nothing accepted, protocol notice |
| A manifest row forwarded by a member who is not the voucher (SYN-16) | ignored as a guarantee: serves only as a hint about where to ask |
| An officer vouches for a row, then is demoted in the recipient's roster | the row lapses: the records waiting for that row are not accepted; those already written stay |
| A vouched row older than the one held arrives (SYN-17) | ignored: it does not replace the most recent |
| The author and an officer vouch for different rows for the same instant (SYN-18) | the author's counts |
| Two officers vouch for different rows and the author is absent | no record accepted for that row; the author's account is asked when online |
| Waiting records that do not give the fingerprint within the time limit (SYN-19) | discarded, nothing in the Store, rejection counted (`fingerprint` or `timeout`), never against the carrier: an honest partial carry or a stale listener never quarantines it (#666) |
| A member invents a content and also sends its fingerprint | not accepted: no vouched row covers it |
| A message on the v1 prefix reaches a v2 client | never decoded into data nor written (SYN-60); if it is v1 the sender enters the migration list |
| A v2 message with a different version, unknown type or wrong shape | discarded reading only the header, counted |
| A v2 client sends the `UPGRADE` signal on the v1 prefix (SYN-34) | a v1 client shows the newer-protocol notice, once per session |
| An officer with a v2 client hears a v1 client | sees it in the list "N members still use the old version" with the name; nothing is sent to it |
| First start with v2 (SYN-61) | a safety copy made before changing anything; Store unchanged; manifest computed |
| A client goes back to v1 after v2 | finds the Store as it was |
| A client upgrades days later (SYN-63) | keeps its data, announces the changes made in v1 with the manifest and aligns |
| Recovery command (SYN-64) | manifest, vouched rows, holding area and provider state reset and recomputed; Store, settings, queue and personal data unchanged |
| Truncated, oversized, duplicated messages | discarded without errors; per-sender limits of SPEC-11 §6.3 |
| A hundred records in a `REC2` | no unit of work over the cap (SYN-52) |
| Several simulator seeds | the traffic limits hold on all of them, not on just one |

## 15. Outside this specification

- Changing who can write what.
- Changing the game channels used (GUILD, OFFICER, WHISPER).
- Digital signatures, except for the outcome of the test of §10.
