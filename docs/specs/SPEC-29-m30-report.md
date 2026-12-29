# SPEC-29, annex C: the report of M30

**Status: step [M30.6](../roadmap/M30-engine-addon.md).** What the whole suite, the random histories and the measures showed with the new engine under the whole addon. Everything here is **offline**: nothing of the engine has run in the game. The list of what to look at there is [`docs/checklists/M30.md`](../checklists/M30.md).

**In short.** The modules run on the engine and no history loses data. Five defects were found and corrected. The engine is **worse than today's sync in memory, in the wait at a login, and in the traffic of a large publication**, and three limits that the tests enforce are exceeded (§5.2). No limit was raised and no tuning was done. **On 2026-12-16 the owner accepted them as they are for `v0.30.0`, which has the engine off; the limits stay.** On 2026-12-20 the owner asked to make the engine lighter before the change-over: what that gave, and a mistake in the memory measured here, are in [§9](#9-after-m317-2026-12-20). The numbers of §4 to §7 are those of 2026-12-16.

## 1. The whole suite on the new engine

One process for each of the 228 test files, `AZACCORD_ENGINE=1`, without the long tests.

The last pass ran on the final code (2026-12-16); one file that was red only because it expected defect 2 of §6 was corrected and run again.

| Result | Files | Why |
|---|---:|---|
| **green** | 217 | – |
| **red, a real finding** | 2 | `test_buildkit` (1 test): the traffic of a large publication. `test_recipe_sync` (1 test): the cost of one login. Both in §5.2 |
| **red, not applicable: today's protocol** | 3 | `test_sync_sim` (4 tests), `test_sync_v2` (19), `test_sync_levels` (1): every one is a row *rewritten* or *gone* of [annex B](SPEC-29-tests-of-m25.md), with its reason |
| **red, not applicable: the harness** | 6 | `test_hash` (3 tests), `test_ed25519` (8), `test_engine_seal` (2), `test_engine_keys` (1), `test_engine_revision` (1), `test_manifest` (3: one hashes in slices, two are rows *rewritten*). With `AZACCORD_ENGINE=1` the harness puts a fake SHA-256 and fake signatures in place of the real ones. The six files are green without it, as CI runs them |

5,082 tests passed and 43 failed with the engine switched on. Every file that was changed in this step is green with the engine off.

**Not applicable:** the long tests (`--long`), see §8.

**Written again in this step,** each with its reason in [annex B](SPEC-29-tests-of-m25.md#the-whole-suite-m306): tests of `test_buildkit`, `test_mentors`, `test_rallies`, `test_recipe_sync`, `test_sync_sim`, `test_sync_v2`, `test_sync_levels`, `test_builds_overview`, `test_stats`, `test_ui_texts` and `test_engine_members`. None was given a looser limit than the specification's.

## 2. The list "must still pass"

Every row marked *still* in [annex B](SPEC-29-tests-of-m25.md), against the result of that test on the new engine.

164 rows. **163 pass with the engine switched on.** The last one, *hashes in slices the same as whole* (`test_manifest`), counts the calls of the real SHA-256, which the harness replaces; it passes with the real one.

| File of M25 | Rows *still* | Passed with the engine on |
|---|---:|---:|
| `test_transport` | 42 | 42 |
| `test_store` | 19 | 19 |
| `test_recipe_sync` | 18 | 18 |
| `test_executor` | 15 | 15 |
| `test_guild_loss` | 13 | 13 |
| `test_codec` | 12 | 12 |
| `test_sync_sim` | 11 | 11 |
| `test_background` | 11 | 11 |
| `test_sync_levels` | 7 | 7 |
| `test_sync_v2` | 6 | 6 |
| `test_manifest` | 4 | 3 (and 1 with the real SHA-256) |
| `test_sync_providers` | 3 | 3 |
| `test_sync_repeats` | 2 | 2 |
| `test_large_guild` | 1 | 1 |

## 3. Random histories

6,500 new histories on the final rules of validity, with the judge that knows what each computer really saw (`Tests/lib/engine_world.lua`):

| Seeds | With keys | Histories | Broken |
|---|---|---:|---:|
| 900001 to 902000 | yes | 2,000 | 0 |
| 950001 to 953000 | no | 3,000 | 0 |
| 960001 to 961500 | yes | 1,500 | 0 |

No data lost, no replaced version back, every history ended. The corrections of §6 are outside what the histories run (they are in the facade, the node and the exchange, not in the rules of validity).

## 4. How long a change takes to reach who is online

30 clients with the whole addon, all online and known to each other, 1% of the deliveries lost, a change a minute for 40 minutes, three seeds (3,480 deliveries). The same scenario on both engines.

| | Today's sync | New engine |
|---|---:|---:|
| half of the deliveries | 6 s | 6 s |
| 90% | 7 s | 6 s |
| 99% | 13 s | **81 s** |
| the slowest | 468 s | 275 s |
| later than 30 s | 0.72% | 1.35% |
| later than 180 s | 0.20% | 0.14% |
| later than 300 s | 0.06% | 0% |

- **In the ordinary case nothing changes:** a change of one's own goes out at once, 5 s after it was made, with its content.
- **About one delivery in a hundred is slower:** the one whose packet was lost takes a minute or more, where today it takes some ten seconds. The slowest ones are shorter than today's.
- The three minutes of ENG-N5 are the ceiling of the specification, not what usually happens.
- **Two cases wait longer.** In the first seconds after a login the two computers do not know each other yet. A content over 420 bytes of a set that pages show (recipes, handbook, builds, guild logo) is not sent unasked: who is here asks for it, some tens of seconds later.

### What a player notices, feature by feature

| Travels | Features | Difference |
|---|---|---|
| **First hand, as today** | group listings and applications, rallies; whispers between two players (a like, a vote or a kudos **as the player gives it**, craft requests, applications to the guild); the raid's sets inside an instance (raid events and sign-ups, season, officers' choices, legacy) | none |
| **Through the lists** | auction bids; board posts and deals; crafting orders; bank requests and their decisions; announcements; raid events outside an instance; the totals of likes and polls; officers' notes and trials | none in the ordinary case; one delivery in a hundred takes about a minute or more |
| **Through the lists, long content** | recipes, handbook pages, builds and gear sets, guides, quest logs, guild logo | asked for, so within about a minute; what was written before one came in waits for a page to be opened; a large first exchange is much slower (§5) |

The sign-up to an event on the game's own calendar does not go through Accord at all.

**Can a feature give a wrong result, not only a late one?** One could, and is corrected: an auction bid (§6). The others decide with the same rules of their modules as today (which state of a request or an order wins), and the engine's tests show that every computer comes to the same one. Two officers who act on the same request before seeing each other can both act, as today.

**Two effects of the correction of the auctions** (from the code, not run):

- A bid clicked in time but **sent late**, held by a fight or a boss encounter, now counts at the moment of the click. Today it counts when it arrives, after the end.
- A **modified addon** that puts back the signed time of its bid by more than 25 s (before the correction: 120 s) is not counted at its arrival any more, and keeps the earlier time it claims.

**Announcing a change at once.** It is already done: 5 s after it was made, and its cost is inside every number here. The only content that waits to be asked is the long one of the sets of the pages. Sending it with the announcement was not tried. **ESTIMATE:** whoever is here asks for it anyway and it goes once on the guild channel, so the bytes would be about the same, less the question, and it would arrive some tens of seconds sooner. The owner's choice.

## 5. Measures against today's engine

### 5.1 Time, memory, file, login

One client with 400 authors and 5,336 records of real module shapes, offline on the owner's PC, **one run**. The native work that the test does not do is added to the clock as the client would need it (ENG-V5): an **ESTIMATE**. Memory is what Lua counts over an empty client.

| | Today | New engine | Limit |
|---|---:|---:|---|
| saved file | 3.60 MB | 4.36 MB (1.21 times) | at most 1.5 times (ENG-N8): **held** |
| memory over an empty client (**wrong**, see §9: 20.1 and 8.2) | 8.9 MB | **35.5 MB** (4 times); 22.5 MB with the file loaded and the engine not started | not over today's (ENG-N7): **missed** |
| wait before the modules know their guild | none | **19 s** of play at 60 frames a second | none set |
| slowest step at a login | 3 ms | **146 ms** (the check of the file, once) | 2 ms a frame (ENG-N1): **missed** |
| slowest step when the Roster opens | 47 ms | 47 ms | – |

The specification estimated about twice today's memory (§7.1): it is four times. A way out that was not tried is written there.

**A newcomer** to a guild of 60 authors with 5,379 records and three members online has the first page whole after **280 s** (450 s with one member, 220 s with five), against a goal of 2 minutes (ENG-N6).

### 5.2 Traffic

**Held.** The ordinary traffic, with the whole addons on the engine for the first time (`Tests/test_sync_sim.lua`, 50 clients, one seed):

| B/min for each client | Today | New engine | Limit |
|---|---:|---:|---:|
| people come and go, average | 334 | 402 (276 with the levels) | 500 |
| the busiest client | 1,072 | 714 (490) | 2,048 |
| one login when everybody logs in, KB | 8.8 | 2.3 (2.2) | 10 |

(Today's column is the measure of M25, [SPEC-29 §9.5](SPEC-29-sync-engine.md#95-traffic).) The short form of the engine's own test, after the corrections of §6: 246 B/min with 50 clients and one seed; 171, 233 and 315 with 20 clients and five seeds (any day, ordinary records, first day); 99% of the changes everywhere within 95 s.

**The long test with 50 clients on five seeds was not run**: it needs the owner's word, and the box of M29.6 stays open.

**Missed: a large publication of one officer.** The first exchange of the gear sets (`Tests/test_buildkit.lua`, 50 clients, SPEC-10 Q115), the same scenario on both:

| | Today | New engine | Limit |
|---|---:|---:|---:|
| average, typical kit (27 sets) | 489 | **629** | 620 |
| busiest client, typical kit | 2,766 | **4,342** | 3,072 |
| online clients with every set, typical | 26 | 26 | at least 10 |
| average, fullest kit (81 sets) | 615 | 694 | – |
| online clients with every set, fullest | 25 | **0** after 45 minutes | at least 10 |

With eight clients the fullest kit shows the same: after 45 minutes the others have between 22 and 43 records of 162, today all of them. The engine asks for long contents of the pages' sets and they come a few at a time.

**Missed: one login that has a list of 400 recipes to bring** (`Tests/test_recipe_sync.lua`, 20 clients): 11.3 KB sent by the whole guild, against 10 KB (ENG-N4) and today's 8.

### 5.3 Size

11,851 lines with everything counted, of 12,000 (§7.2): `Engine/` 8,540. **149 lines are left.**

## 6. Defects found and corrected

| # | Defect | Found by | Correction | Test that fails without it |
|---|---|---|---|---|
| 1 | **A bid made just before the end of an auction was lost** when its packets got lost: asked for again, it came from the bidder 90 s later, the engine took it for the bidder's live word, and the rule against a clock set back counted it after the end. The seller saw no winner, the bidder saw themself winning | looking for wrong results | a version is live only within 25 s of its writing (`Facade.LIVE`, was 120) | `test_engine_live`, *a bid made in the last minute* |
| 2 | **A change of a page's set did not reach who had no page open**, so the notices of polls, likes, the handbook or gear sets did not come. [SPEC-29 §9.2](SPEC-29-sync-engine.md#92-finding-who-lacks-what) says it arrives at once in any case | `test_sync_levels` | what was written since the client came in is taken and asked for, page open or not (5 lines) | `test_engine_live`, *a change of a page's set*; `test_sync_levels` |
| 3 | Two first versions of one record had different numbers on two computers, by the order of arrival; a page opened on one did not notice the other version | `test_sync_repeats`, seed 29 | the number changes when the second one comes (1 line) | `test_engine_facade`, *two first versions* |
| 4 | A Lua error on a client that gives no GUID | `test_states` | the own character is not noted without one | `test_states` |
| 5 | The two buttons *Keep this one* of *To review* were drawn as one recommended and one not | the owner's list | both the same | `test_engine_states` |

**A fault of the published version, not corrected here.** Today a packet of a bid that gets lost in the last minutes comes back with the next greeting, some minutes later (408 s in the run that shows it), after the auction has settled (300 s): the bid is lost for the seller, in the same way as defect 1.

## 7. Where the new engine is worse

1. **Memory:** four times today's (§5.1).
2. **The wait at a login:** 19 s of play in which the pages are empty and a write is refused. Today there is none.
3. **A stutter at a login:** one step of about 0.15 s, offline.
4. **A large publication** reaches the others slowly and costs more (§5.2).
5. **One delivery in a hundred** takes about a minute or more, where today it takes some ten seconds (§4).
6. **A long content of the pages** comes when it is asked for: a list of 400 recipes reaches 20 clients in 28 s, today within 15.
7. **The first page of a newcomer** misses its goal (§5.1).
8. **The code** is larger than today's sync by about a quarter (§7.2 of the specification).

What is better: the busiest client and the logins in ordinary play, the longest delays, nothing lost that a client once had, two officers' changes both kept, and officers' changes signed.

## 8. Not verified

- **Nothing in the game.** The list is in [`docs/checklists/M30.md`](../checklists/M30.md).
- **The long tests** (50 clients on five seeds, 1,000 logins): not run, the owner's word is needed.
- **The time of hashes and signatures** is added from the figures of one computer ([ENG-V5](SPEC-29-sync-engine.md#4-the-real-constraints)), not measured.
- The measures of §5.1 are one run each on one PC.
- In the simulator a wait for the engine after a new login does nothing when its step is 0.5 s: the simulations that write at a login wait for themselves (annex B).

## 9. After M31.7 (2026-12-20)

The owner asked to make the engine lighter before the change-over. Offline, on the owner's PC, nothing in the game. *Before* was measured again the same day, with the scripts of M30.6.

| | Before | After | Limit | |
|---|---:|---:|---|---|
| slowest step of the engine at a login | 146 to 173 ms | **7 ms**; 2.1 ms without the pauses of the machine | 2 ms a frame (ENG-N1) | **held**, but for the pauses (below) |
| the look at the keys, every minute, for an officer of a guild of 400 | 20 ms | 3 to 4 ms | the same | **held**, the same |
| wait at a login before the modules know their guild | 19 to 20 s | **7 s** | none set | – |
| memory over an empty client, 5,336 records | 35.5 MB as measured then; **20.1 MB** measured right | **17.3 MB** | today's: 8.9 MB, or 11.6 with the fingerprints of sync v2 (ENG-N7) | **missed**: 1.5 times |
| the same with the file loaded and the engine not started | 22.5 MB; 8.2 measured right | 8.2 MB | – | – |
| saved file | 4.36 MB | 4.36 MB | 1.5 times today's (ENG-N8) | **held** |
| gear sets, first exchange, average; the seed of the test | 629 B/min | **618** | 620 | held on this seed, **not on others** (below) |
| the same, busiest client | 4,342 B/min | **1,767** | 3,072 | held on this seed |
| the same, online clients with every set | 26 | 26 | at least 10 | **held** |
| fullest kit (81 sets), online clients with every set after 45 minutes | 0 | **25** | at least 10 | **held** |
| the same, average and busiest client | 694; – | 843; 3,200 | – | it costs more because it arrives |
| one login with a list of 400 recipes in the guild | 11.3 KB | **8.3 KB** | 10 (ENG-N4) | **held** |
| a list of 400 recipes to 20 clients: time, bytes | 28 s; 3.3 KB | 23 s; 1.5 KB | 180 s; 4 KB | **held** |
| ordinary traffic (`test_engine_traffic`, short form), 50 clients | 246 B/min | 246 | 500 | **held**, unchanged |
| first page of a newcomer, one member online | 450 s | 450 s | 2 minutes, with three (ENG-N6) | **missed**, not worked on |
| size, everything counted | 11,860 lines | 11,892 | 12,000 | 108 left |

**The mistake in the memory.** The script of M30.6 kept a name of the client before the `/reload`, and with it a whole second copy of the addon: 15.5 MB. And today's side was measured with the fingerprints of sync v2 switched off, as the offline tests have them: 2.7 MB. The engine never used four times today's memory: it was 1.7 to 2.3 times.

**The pauses.** The steps over 2 ms that are left are the garbage collector and the clock of the test, which counts whole milliseconds; what the engine itself asks for at once is 2.1 ms. The Action Center still has one step of 45 ms when it first reads everything, with today's sync as with the new engine: it is not the engine's.

**What changed.**

| Cause | Correction |
|---|---|
| The lists were read in one piece when the guild was opened | in slices (`Node.New`, `Ledger:Load`) |
| Two thirds of the wait: the fingerprints of everybody's lists, before anything was shown | only of the own ones; the others' right after the opening, in the background ([SPEC-29 §8.8](SPEC-29-sync-engine.md#88-what-is-saved)) |
| Half of the rest: the order of the keys of every content was checked again at each reading | only when a content comes in |
| Two indexes that nobody needed; an entry beside the version that says the same | gone ([§7.1](SPEC-29-sync-engine.md#71-cost)) |
| Who answered two players by whisper silenced who was about to answer everybody | `CLAIM` says that it is a whisper ([§9.3](SPEC-29-sync-engine.md#93-getting-a-revision)) |
| Messages filled by the size before the deflate left half empty; a content over 1.4 KB always alone | by what they weigh deflated |

**The gear sets on three seeds.** Who comes and goes changes with the seed, and one seed had hidden how much that counts. The scenario of `Tests/test_buildkit.lua`, the typical kit, average and busiest client in B/min:

| Seed | Today's sync | Before | After |
|---|---:|---:|---:|
| 42, the one of the test | 489; 2,766 | 629; 4,342 | 618; 1,767 |
| 43 | 529; 4,287 | 783; 1,955 | 752; 3,494 |
| 44 | 491; 2,876 | 726; 2,936 | 629; 2,428 |
| average of the three | 503; 3,310 | 713; 3,078 | **666; 2,563** |

So the average is **better and still over its limit of 620** on two seeds of three, and the busiest client goes over on one, as with today's sync. The reason is not waste any more: the guides of the kit (15 of 1.8 KB) are on the shelf of the pages, which a client takes whole when a page is open; today only who opens the page *Guides* asks for them. A kit costs each player about 10 KB, once. To go under the limit the guides would have to be a set of their own, asked for by their page alone. The limit is not raised.

**The owner's decision (2026-12-20):** the two limits still missed, the memory and the average of this first exchange, are accepted as they are. The guides stay with the gear sets. The limits do not change.

*Note of 2026-12-29:* the owner raised the limit of this average from 620 to **670 B/min**, on the average of the three seeds ([SPEC-10 Q115](SPEC-10-risks-open-questions.md)). The numbers above are those of 2026-12-20.

**The format.** Nothing saved or signed changed. One thing on the wire: one bit more in `CLAIM`. A copy of before M31.7 does not know it and ignores it, so the two understand each other.

**Not verified.** Nothing in the game: the 7 s are of this PC, and the game's Lua may be slower. The recipes and the fullest kit on one seed. `Tests/test_sync_sim.lua`, the whole addon with 50 clients, one seed: 440 B/min against 402 on 2026-12-16 (270 against 276 with the levels), inside the 500; the short form of the engine's own test gave the same numbers as before, so it is not known whether the 440 are the seed or the earlier start of the clients. The whole suite and the long tests were not run.
