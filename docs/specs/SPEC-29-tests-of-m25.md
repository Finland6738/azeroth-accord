# SPEC-29, annex B: the tests of M25

**Status: 2026-12-13, step [M26.2](../roadmap/M26-engine-foundations.md), for [SPEC-29 §12.2](SPEC-29-sync-engine.md#122-the-tests). Closed on 2026-12-22 by M31.5**, which removed M25's sync and the tests of it: the rows *gone* went with their files (`test_sync_sim`, `test_sync_v2`, `test_sync_levels`, `test_sync_migration`, `test_sync_providers`, `test_sync_repeats`, `test_manifest`) or were taken out of the files that stay; the rows *still* and *rewritten* are the engine's tests named in each reason. Since M31.5 every test runs on the engine; `tools/check_data_sets.py` no longer compares this list with the test files, and it is kept as the record of what became of each test.

| Word | Meaning |
|---|---|
| **still** | the behaviour must hold on the new engine (M30.6). The test may need other names for the parts it looks at |
| **rewritten** | the need stays, the rule is another one; the reason says which |
| **gone** | the rule does not exist any more; the reason says why |

The tests of the modules (likes, bank, roster, polls and the others) have no row each: they all are *still*, and run on both engines (`AZACCORD_ENGINE=1`). What had to be written again in them is in the next section.

**290 tests in 15 files: 164 still, 99 rewritten, 27 gone.** (The two tests of the signal to M25's clients were added at the change-over, M31.4.) (The test of the news of `v0.25.0` went with that news at `v0.30.0`.)

## The tests of the modules that were written again (M30.2)

The rule: what the player gets must be the same on both engines, so a test keeps asking for that. Only what looks at today's **messages, counters and numbers** is another thing there. Each of these tests is still whole on today's engine.

| What the test looked at | Where | On the new engine |
|---|---|---|
| a version as `1, 2, 3`, given back by an editor (`base`) | `test_handbook`, `test_builds`, `test_buildkit`, `test_guides`, `test_mentors` | the version that was read is given back: a stamp. On both engines |
| "a client that does not know the set": its summaries, what is pushed to it | `test_news`, `test_board`, `test_auctions`, `test_goals`, `test_mentors`, `test_recipe_catalogue`, `test_buildkit`, `test_addons_census` | it still holds nothing of the set, and who comes later still gets it. The summaries are gone: the guild changes over on one day |
| an officer's relay makes a former writer's record good | `test_news`, `test_store` | refused: who carries proves nothing, an officer's confirmation does (T7) |
| counters in `/accord debug` (`stats.bySet`, `reasons`) | `test_store`, `test_orders`, `test_handbook`, `test_legacy` | the gate has its own, and the report says them by set (M30.5, `test_engine_debug`) |
| the count that `Store:Prune` returns | `test_orders`, `test_addons_census` | they went at the change of day, by the end in each record: the test looks at what is left |
| "older" for a closed record that comes again | `test_news`, `test_guides` | "locked": there is no order of numbers, the state says it |
| of two entries of the guild message with the same text and day the later one stays | `test_motd_history` | the first one, on every client (*append*, annex A) |
| a deletion of nothing (a withdrawal by an old version) | `test_addons_census`, `test_availability` | nothing is kept of it; no old withdrawal comes over (M31, from zero) |
| a deletion that carries the fields of what it deletes | `test_recipe_scan` | a mark has no content, and is judged by what it deletes |
| one whisper that asks the author for one set | `test_recipe_sync` | the shelf of the pages is brought, from whoever has it: `test_engine_members`, *a view that needs one member's records* |
| guides that travel only when a page asks | `test_guides` | they come with the shelf of the pages |
| a table of records emptied or filled by hand | `test_auctions`, `test_store`, `test_left_members`, `test_digest` | a record comes from a computer of its author |
| a set invented by the test | `test_community` | it has no number on the wire; a real one says the same (`test_legacy`, *switched off*) |
| the `HELLO` that says who takes rare sightings | `test_rares` | the own record says it |
| `HELLO`, the types in the queue | `test_instance_pause` | the beacons, and what the queue holds |
| a list that reaches the others in 60 or 300 s | `test_handbook`, `test_addons_census` | a page over a message is asked for after its list (180 s); the key of who leaves at once is confirmed up to 15 minutes later |

### The officers' sets (M30.3)

| What the test looked at | Where | On the new engine |
|---|---|---|
| the text that leaves in a `REC` | `test_trials`, `test_officer_notes` | every message of the engine, before it is compressed; and in every scenario of the simulator anything of the officers' shelf for a member is an error (`Tests/lib/engine_leak.lua`) |
| records put by hand into the table of a demoted officer | `test_timeline` | the records came while they were an officer, and the change of rank was not seen |
| an officer's relay makes a former officer's choice good | `test_inactivity` | refused: a present officer's confirmation does (`test_engine_officers`, *what a former officer chose*) |
| a declared absence is whispered to two officers | `test_inactivity` | to one, and to another when that one does not confirm that it has it (§9.3); from there it goes to the others |
| a listing or a rally that an officer forges in a `REC` | `test_groups`, `test_rallies` | the author of a short-lived record is who sends it: refused for its id |
| a member's forged record in a `REC`, and the records kept aside for a vouched row | `test_bank_requests`, `test_bank_sync` | a version in somebody else's name is signed with a key that does not speak for them: nobody shows it, and an officer's decision goes on from there |
| an officer passes on the decision of a former officer | `test_bank_requests` | refused: a present officer's confirmation makes it count (`test_engine_officers`, *a decision stays*) |
| requests put by hand into the table | `test_bank_requests` | they come from a computer of their author, and each decision is a version |
| a ballot written twice is *immutable* | `test_polls` | the word is *same*; that nobody replaces it is in `test_engine_officers` |
| a notary of `v0.13` | `test_polls` | the guild has one version after the change-over: there that officer is away, and the vote waits all the same |
| the counter of refused records | `test_security_score` | the gate has its own, and the report says them (M30.5, `test_engine_debug`) |

## The handbook (M30.4)

`test_handbook_defaults` and `test_handbook_editor` were not written again: they are green on both engines as they are. What the engine needs besides is in `test_engine_members` (*the handbook on the engine*) and `test_engine_policies` (*what nobody wrote gives way*).

`test_actions` (2 tests): on the new engine an officer has one more provider in the Action Center, *To review*. The list of today is looked at as it is.

## The personal backup, the sizes, the report (M30.5)

Each of these tests is still whole on today's engine. `test_engine_backup` runs on the engine always.

| What the test looked at | Where | On the new engine |
|---|---|---|
| a table of records filled by hand, others' and the account's own | `test_backup` | another player's record comes from that player's computer (`Accept`), the account's own is written (`Put`) |
| the alt's own `accounts` record put back by the import | `test_backup` | nobody writes it but the alt, which does at its login: the text still carries it, and the alt's recipes and contacts come back |
| `rev + 1` after a restored record | `test_backup` | the next version of the record (`Mock.NextRev`): a stamp is not a number to add one to |
| a refusal counted in `stats.reasons` and `stats.bySet` (a record too big, an author that is not a GUID, a time ahead) | `test_hardening`, `test_wishlist` | counted the same, as the refusal that it is: by the harness for what it refuses in place of the wire (`Tests/lib/engine_store.lua`), by the gate for what the engine refuses (`Gate.stats.sets`, `Store:CountRefused`); the report says them (`test_engine_debug`) |
| a forged author carried through a vouched row (`Vouch`), and its time-out | `test_hardening` | nobody carries a record: a version in Bob's name signed with Mallory's key is not shown, and is counted as *relay*; the carrier is not blamed |
| **gone:** the greeting of a big guild is a BHELLO of at most 512 B, one peer answers it with a DIGEST | `test_hardening` (block summary, 2 tests) | the engine has no greeting nor summary: its beacon is one size in any guild and a difference is answered once (`test_engine_discovery`, T1 and *is kept for oneself when two different senders said the same*) |
| a table of bank requests filled by hand for the sizes and the clear | `test_settings` | the record comes from its author's computer (`Accept`), or is written (`Put`); *Clear guild data* empties the file and the harness makes the node again from it (`Tests/lib/engine_store.lua`); the real node is in `test_engine_clear` |

## The whole suite (M30.6)

The simulations of a whole guild (50 clients) had been left out of the runs of M30.1 to M30.5, and ran on the engine for the first time here. Each test is still whole on today's engine.

| What the test looked at | Where | On the new engine |
|---|---|---|
| guides put into the other officers by `Store:Accept`, as if their one message had reached them | `test_buildkit` (the traffic of the kit) | nothing is put into them: no record of today's protocol enters the engine, and the guides travel with the shelf of the pages; the checks and the caps are the same |
| a list of 400 recipes reaches 20 clients within 15 s | `test_recipe_sync` (*one scan of one member*) | within 3 minutes (ENG-N5): a content of this size follows when it is asked for. The bytes are checked as before. **Slower than today** |
| a login with a 400-recipe list to bring costs under 8 KB | `test_recipe_sync` (*a client that logs in later*) | under 10 KB (ENG-N4). **Exceeded: 11.3 KB** ([annex C §5](SPEC-29-m30-report.md)) |
| an unchanged list costs under 1,500 bytes, the `HELLO`s of ten clients | `test_recipe_sync` (*a list that did not change*) | the same guild with and without the events sends the very same bytes |
| a changed build given as one record of `rev` 2 | `test_builds_overview` (the notices) | the version that it changes comes first: a lone version is a new one, whatever its number |
| the version read given back as the number 2, the removed one as 3 | `test_stats` | the number of the record that was read is given back |
| the names of the engine's tables in *Saved data* taken for foreign words | `test_ui_texts` | they are names of saved data, like the sets and tables of today |
| a client with no page open does not get a record written while it is there | `test_engine_members` (*a view that needs one member's records*) | it does (SPEC-29 §9.2, a defect corrected in M30.6): the client that asks comes in after the record was written |
| a mentor joins or leaves at the very step of the login | `test_mentors` (the three simulations of 50 clients) | the modules know their guild some seconds after a login (SPEC-29 §6.5): the mentor acts a step later; the joins, leaves and caps are checked as before |
| a rally called at the very step of the caller's login | `test_rallies` (the traffic of the rallies) | the caller waits some seconds for the guild's data; the nine calls and the caps are checked as before |
| gear sets dated two days back by changing the record after it was written | `test_buildkit` (the traffic of the kit) | the moment of a version is signed: the writer is silent while it writes, every clock then goes two days on and the writer comes in again; the statistics start after that. **The caps are exceeded on the new engine** ([annex C §5](SPEC-29-m30-report.md)) |
| a change is everywhere right after the 5 s batch, written at once after the start | `test_sync_sim` (*a local change reaches the online guildmates*) | the same limit, once the clients have met (two minutes): in the first seconds after a login they do not know each other's keys yet, and the change waits for that |
| a late joiner is in step within 60 s | `test_sync_sim` | within 120 s (ENG-N6): no `HELLO` is answered at once. **Slower than today** |
| the second of two `REC` is lost and asked for at the next `HELLO` | `test_sync_sim` (*a lost record written in the same second*) | the first packet of the engine's data is lost, and the lists bring it back (ENG-F7) |
| after NET-01 the own version has a higher number than the guild's, and the officer sent the records back | `test_sync_sim` | only the content is asked for: versions have no number to pass, and nothing is sent back |

## The checks that looked at the old way (2026-12-30)

A record of a set never passes `Transport:Send` on the engine. A test that looked there for "nothing of this set travels" was green whatever the engine sent. Each one now reads the engine's own messages (`Sim:records`, `Tests/lib/engine_records.lua`) and fails if it sees no record where there must be one.

| What the test looked at | Where | Now |
|---|---|---|
| no `REC` of the set, in the simulator | `test_addons_census`, `test_buildkit`, `test_polls`, `test_orders`, `test_news` | the records in the engine's messages |
| a client with the switch off sends no order and no announcement (50 clients) | `test_orders`, `test_news` | it writes none and shows none; it may hand on those of others ([SPEC-29 §6.5](SPEC-29-sync-engine.md#65-the-facade-todays-calls-m301)) |
| the same with a single client | `test_handbook` (past revisions), `test_polls` (an officer's own vote), `test_rallies` (switch off, expiry, no position), `test_timeline` | in the simulator: the engine of a single client sends nothing, so there it proved nothing |
| "nothing about a pair travels" | `test_mentors` | it was only in the name of the test: now it is checked |
| at most 3 writes per boss, counted as `REC` | `test_legacy` | gone: the versions that the engine holds were already counted beside it |
| **gone:** a `HELLO` without pages gets no page by whisper | `test_handbook` | no client answers a `HELLO` any more |
| **gone:** no `REC` before the officer channel is proven, with a single client | `test_officer_notes`, `test_trials` | the simulator already checks it on every message (*stays on the writer's computer*) |

## `test_sync_levels.lua`

| Group | Test | | Reason |
|---|---|---|---|
| the levels in the simulator (SYN-22) | a newcomer receives only the level "always", then a page's set when the page opens | still |  |
| the levels in the simulator (SYN-22) | a craft order placed while its crafter was offline arrives at login, with no page opened | still |  |
| the levels in the simulator (SYN-22) | a provider with nothing newer in the sets asked for says so, and the asker does not ask again | rewritten | no such answer: equal lines mean silence |
| the levels in the simulator (SYN-22) | without the levels every set comes, as before | gone | the switch was for the tests |
| the level "always" (SPEC-28 §12 point 3) | holds the presence's records, bank requests, raid events and announcements, the guild's switches and what raises notices | still |  |
| the level "always" (SPEC-28 §12 point 3) | every page's sets are real sets, and every set outside the level is on a page | still |  |
| the level "always" (SPEC-28 §12 point 3) | Sync.Wanted: always, or once a page opened; everything without the levels | still |  |
| a page that waits says so (SYN-21) | opening the roster asks for its sets; while they come the sync state and the refresh button say so | still |  |
| a page that waits says so (SYN-21) | a page of local data asks for nothing and never loads | still |  |

## `test_sync_migration.lua`

| Group | Test | | Reason |
|---|---|---|---|
| the officers' notice of members on the old version (SYN-62) | an officer sees a row with the count and the names while they are heard | rewritten | the notices of the change from protocol 2 to 3 |
| the officers' notice of members on the old version (SYN-62) | one notice per burst, again only when more are heard | rewritten | the notices of the change from protocol 2 to 3 |
| the officers' notice of members on the old version (SYN-62) | a guildmate heard on protocol 2 leaves the list; /accord sync reset empties it | rewritten | the notices of the change from protocol 2 to 3 |
| the officers' notice of members on the old version (SYN-62) | past OLD_NAMES the names end with 'and N more' | rewritten | the notices of the change from protocol 2 to 3 |
| a member sees neither | no row, no notice | rewritten | the notices of the change from protocol 2 to 3 |

## `test_sync_providers.lua`

| Group | Test | | Reason |
|---|---|---|---|
| a provider that says nothing (SYN-42) | 15 seconds without a word: the next provider, three in all, then a growing wait, then another round | rewritten | no chosen provider: whoever answers first, others stay silent |
| a provider that says nothing (SYN-42) | records of the group from anybody end the search and the wait | still |  |
| a provider that says nothing (SYN-42) | a provider that is heard from (any record) is not silent | rewritten | no chosen provider: whoever answers first, others stay silent |
| a provider that says nothing (SYN-42) | a NACK of a provider already given up does not count against the one asked now | gone | no NACK |
| requests served at the same time (SYN-43, SYN-44) | answers the first requests and makes the others wait for a place; the one that needs most goes first | rewritten | no chosen provider: whoever answers first, others stay silent |
| requests served at the same time (SYN-43, SYN-44) | a full waiting list: the request that needs more takes the place of the one that needs least; one that needs less is answered NACK | gone | no NACK: a request that nobody serves is asked again with a growing wait |
| requests served at the same time (SYN-43, SYN-44) | a request that waits longer than SERVE_WAIT is answered NACK | gone | no NACK: a request that nobody serves is asked again with a growing wait |
| requests served at the same time (SYN-43, SYN-44) | the same asker does not take a second place, and a place is free again when its answer is sent | rewritten | no chosen provider: whoever answers first, others stay silent |
| requests served at the same time (SYN-43, SYN-44) | a request for one set (a view that needs it now) is not held back | rewritten | no chosen provider: whoever answers first, others stay silent |
| in the simulator (SPEC-28 §7: no client serves more than twice the average) | with the authors online, the load is spread among the authors | still |  |
| in the simulator (SPEC-28 §7: no client serves more than twice the average) | with half of the authors gone, officers and members who hold their groups serve | still |  |
| an inflated summary (#667) | a member's newer claim that nobody may serve does not stop the request to the author's account | rewritten | no chosen provider: whoever answers first, others stay silent |
| an inflated summary (#667) | a time beyond the Store's limit for the future makes nobody a holder | rewritten | no chosen provider: whoever answers first, others stay silent |
| a request round larger than one message (#670) | 1200 groups asked of one officer go in parts the codec takes, every group once, within the provider's rate | rewritten | no chosen provider: whoever answers first, others stay silent |
| a request round larger than one message (#670) | parts over the provider's rate wait for a later round instead of being lost | rewritten | no chosen provider: whoever answers first, others stay silent |

## `test_sync_repeats.lua`

| Group | Test | | Reason |
|---|---|---|---|
| the officer channel (SPEC-28 §6, SYN-70, M25.9) | officers who write notes and absences and observe the guild: what the officer channel costs them | still |  |
| repeated pushes (SPEC-28 §1.1) | a record a client will not take does not make its author's group travel at every round | still |  |

## `test_sync_sim.lua`

| Group | Test | | Reason |
|---|---|---|---|
| the sync between a few clients | a local change reaches the online guildmates after the batch | still |  |
| the sync between a few clients | a late joiner gets everyone's data from the online authors after its HELLO | still |  |
| the sync between a few clients | who has just logged in counts the guildmates with the addon within a minute, also when all are in step | still |  |
| the sync between a few clients | the data of an author who is offline reaches a newcomer from one provider, without pushes | rewritten | nobody is chosen; the missing revisions come once |
| the sync between a few clients | a member's copy of another member's records waits for a voucher, so without an officer the newcomer waits for the author | rewritten | the signature is enough: the newcomer does not wait for the author |
| the sync between a few clients | a client pulls from a HELLO sender who is ahead (REQ), and the answer on GUILD serves everyone | rewritten | the beacon and the lines take the place of HELLO |
| the sync between a few clients | asks the author for a lost record written in the same second as one that arrived | still |  |
| the sync between a few clients | messages held in lockdown go out afterwards and the guild converges | still |  |
| the sync between a few clients | a HELLO summary is 11 bytes per author and survives the codec | rewritten | a line is 14 bytes |
| the sync between a few clients | a client that lost its saved data gets its own records back, so its next write wins | still |  |
| the sync between a few clients | a client that lost its saved data and writes before the first exchange still reaches the guild (NET-01) | still |  |
| the sync between a few clients | an expired record is in no summary, pruned or not (NET-02) | rewritten | an ended record stays in the list that was signed, and is valid for nobody |
| the sync between a few clients | the summary per author of a v0.8 or v0.9 client is not compared (NET-05) | gone | no older client speaks version 3 |
| the sync between a few clients | the summary per author holds exactly the sets released clients put in it (NET-05) | gone | no older client speaks version 3 |
| 50 clients (SPEC-09 §2) | converge after random logins, logouts and lockdown, inside the traffic budget | still |  |
| 50 clients (SPEC-09 §2) | with the levels, converge on the level "always" inside the same budget | still |  |
| the officer tools in the traffic budget (SPEC-12 §1.5, M8.2) | five officers who observe the same 30 changes in six hours stay under 150 B/min each, on OFFICER only | still |  |
| the guild security in the traffic budget (SPEC-26 §10, M21.4) | five officers who share a week of 150 characters stay under 100 B/min each, on OFFICER only; a member gets nothing | still |  |
| the guild security in the traffic budget (SPEC-26 §10, M21.4) | the same with the weeks of format 2: the header and the fields d, pm and rg stay under 100 B/min each (M21.7) | still |  |

## `test_sync_v2.lua`

| Group | Test | | Reason |
|---|---|---|---|
| who vouches (SYN-11, SYN-16) | the author's own records are accepted first hand | rewritten | vouched rows become signed lists |
| who vouches (SYN-11, SYN-16) | a member's carried records that give the author's vouched row are accepted | rewritten | vouched rows become signed lists |
| who vouches (SYN-11, SYN-16) | the records may come first and the row after, within the time limit | rewritten | vouched rows become signed lists |
| who vouches (SYN-11, SYN-16) | an alt of the author vouches like the author | rewritten | vouched rows become signed lists |
| who vouches (SYN-11, SYN-16) | a row forwarded by a member who is not its voucher is only a hint | rewritten | a forwarded list counts, because it is signed |
| who vouches (SYN-11, SYN-16) | a member who invents a content and its fingerprint gets nothing accepted | still |  |
| the holding area (SYN-12, SYN-19) | changed records are dropped after the time limit, nothing written, never counted against the carrier | rewritten | vouched rows become signed lists |
| the holding area (SYN-12, SYN-19) | an honest partial carry is dropped as fingerprint, never against the carrier | rewritten | vouched rows become signed lists |
| the holding area (SYN-12, SYN-19) | a carrier of 60 records of a row of 61 is never quarantined, by WHISPER or overheard on GUILD | rewritten | vouched rows become signed lists |
| the holding area (SYN-12, SYN-19) | a record older than the one held changes nothing and is not counted | rewritten | vouched rows become signed lists |
| the holding area (SYN-12, SYN-19) | checks the row as it would be after the write: the records held count | rewritten | vouched rows become signed lists |
| the holding area (SYN-12, SYN-19) | a record split from its row in two messages waits for the second | rewritten | vouched rows become signed lists |
| the holding area (SYN-12, SYN-19) | the same carried record twice waits once | rewritten | vouched rows become signed lists |
| the holding area (SYN-12, SYN-19) | an officers-only set and a first-hand-only set are never carried (SYN-14) | still |  |
| the holding area (SYN-12, SYN-19) | a record of somebody outside the roster is refused, never held | still |  |
| the holding area (SYN-12, SYN-19) | has a size limit per carrier | rewritten | vouched rows become signed lists |
| rows: no step back, conflicts, lapses (SYN-16…SYN-18) | an older vouched row never replaces a newer one | rewritten | vouched rows become signed lists |
| rows: no step back, conflicts, lapses (SYN-16…SYN-18) | the author's row wins over an officer's for the same time | gone | no officer speaks for an author |
| rows: no step back, conflicts, lapses (SYN-16…SYN-18) | two officers who differ for the same time: nothing accepted, the author's account is asked | gone | no officer speaks for an author |
| rows: no step back, conflicts, lapses (SYN-16…SYN-18) | an officer's row lapses when the officer is demoted; what it wrote stays | rewritten | the endorsement of a former officer (T7) |
| questions and announcements (SYN-30, SYN-40) | asks a voucher for the row of carried records, at most once a minute | gone | the list comes with the data |
| questions and announcements (SYN-30, SYN-40) | an officer answers a question with the rows of its manifest; a member does not | gone | the list comes with the data |
| questions and announcements (SYN-30, SYN-40) | announces its own rows on GUILD after a local write | rewritten | vouched rows become signed lists |
| questions and announcements (SYN-30, SYN-40) | keeps the rows it cannot announce yet and announces them later | rewritten | the beacon says it later |
| work in proportion to what changed (SYN-52, #671) | checks carried records against the author's records, not every record of the set | rewritten | vouched rows become signed lists |
| work in proportion to what changed (SYN-52, #671) | keeps the time of the vouched rows row by row, through a newer one and a lapse | rewritten | vouched rows become signed lists |
| work in proportion to what changed (SYN-52, #671) | lists the rows of one author from an index that follows the rows | gone | an index of M25 |
| an officer answers questions | with the rows of its manifest | gone | the list comes with the data |
| a hundred carried records (SYN-52) | are checked and written in slices under the executor's cap | rewritten | vouched rows become signed lists |
| protocol 1 and the upgrade (SYN-33, SYN-34, SYN-60…SYN-64) | a message on the prefix of protocol 1 is never decoded nor written; its sender is listed | rewritten | the same for protocol 2 |
| protocol 1 and the upgrade (SYN-33, SYN-34, SYN-60…SYN-64) | a v2 message of another version, an unknown type or a wrong shape is dropped on its header and counted | still |  |
| protocol 1 and the upgrade (SYN-33, SYN-34, SYN-60…SYN-64) | the signal reaches a v1 client as its newer-protocol notice, once per session | rewritten | vouched rows become signed lists |
| protocol 1 and the upgrade (SYN-33, SYN-34, SYN-60…SYN-64) | a v2 client sends the signal after login, then only after a v1 client is heard, at most every 30 minutes | rewritten | vouched rows become signed lists |
| protocol 1 and the upgrade (SYN-33, SYN-34, SYN-60…SYN-64) | the new engine's signal tells a client of today's sync of a newer version, and a client of the new engine nothing | gone | written for the change-over (M31.4): it is about M25's clients, and goes with M25 in M31.5 |
| protocol 1 and the upgrade (SYN-33, SYN-34, SYN-60…SYN-64) | with the new engine on, the signal goes on the prefix of protocol 2 too, and again after a client of today's sync is heard | gone | written for the change-over (M31.4): it is about M25's clients, and goes with M25 in M31.5 |
| protocol 1 and the upgrade (SYN-33, SYN-34, SYN-60…SYN-64) | makes a copy at the first v2 start before anything changes; never again for the same protocol | rewritten | the old files are only read; the preview comes first |
| protocol 1 and the upgrade (SYN-33, SYN-34, SYN-60…SYN-64) | says so when the copy cannot be made, and goes on | gone | no copy is made: nothing old is written |
| protocol 1 and the upgrade (SYN-33, SYN-34, SYN-60…SYN-64) | /accord sync reset resets the sync state only, and computes it again | rewritten | the same command on the new state |
| protocol 1 and the upgrade (SYN-33, SYN-34, SYN-60…SYN-64) | /accord sync alone tells how, and the help lists it | still |  |
| the exchange (SYN-32, SYN-40…SYN-42) | pushes nothing to a HELLO it is ahead of; a first HELLO gets only the groups ahead in the presence reply | rewritten | vouched rows become signed lists |
| the exchange (SYN-32, SYN-40…SYN-42) | asks one provider: nobody a voucher could check without a row, an officer, a member with a row, the author first; NACK moves on | gone | no NACK |
| the exchange (SYN-32, SYN-40…SYN-42) | of three holders, one officer among them, only one is asked | rewritten | vouched rows become signed lists |
| the exchange (SYN-32, SYN-40…SYN-42) | gives up a group after three providers said NACK | gone | no NACK |
| the exchange (SYN-32, SYN-40…SYN-42) | a member answers a request for a group it holds, on GUILD, and says NACK for the rest | gone | no NACK |
| kept rows and waiting records (the open points of the first part) | vouched rows are kept across a reload; an officer's still lapses when it is used after a demotion | rewritten | the endorsement of a former officer (T7) |
| kept rows and waiting records (the open points of the first part) | a vouched record that waits for another one is tried again as from its voucher, never its carrier | rewritten | vouched rows become signed lists |
| in the simulator | a member carries what the author vouched while both are gone | still |  |
| the summary read in slices (#669) | a record changed after it was read does not undo the read: it is moved to its group at the end | gone | nothing is read whole: the lists follow the writes |
| the summary read in slices (#669) | an invalidation meanwhile drops the read | gone | nothing is read whole: the lists follow the writes |
| the summary read in slices (#669) | the HELLO after it takes only the changes: no whole read in one frame, no new check of the manifest | gone | nothing is read whole: the lists follow the writes |
| the summary read in slices (#669) | more changes at once than PENDING_MAX: read again by a job of the executor, not by the next reader | gone | nothing is read whole: the lists follow the writes |

## `test_manifest.lua`

| Group | Test | | Reason |
|---|---|---|---|
| the canonical form and the hashes | does not depend on the order of the keys and spells numbers one way | still |  |
| the canonical form and the hashes | sorts strings by bytes, never by the client's language | still |  |
| the canonical form and the hashes | gives the same leaf after the network's CBOR | still |  |
| the canonical form and the hashes | hashes in slices the same as whole | still |  |
| the canonical form and the hashes | combines the leaves in one order whatever order they come in | rewritten | the manifest becomes the signed list |
| the rows of a client | keeps one row per author and set with the count, the latest time and the fingerprint | rewritten | the manifest becomes the signed list |
| the rows of a client | follows the store's writes: only the leaf and the row that changed | rewritten | the manifest becomes the signed list |
| the rows of a client | checks every record again when the store changed under it, and makes again only what changed | rewritten | the manifest becomes the signed list |
| the rows of a client | covers the shared sets only: no officer tool, no short-lived set, officers' records in a row of their own | rewritten | the manifest becomes the signed list |
| the rows of a client | leaves out what retention drops | rewritten | an ended record stays in the signed list |
| the rows of a client | keeps its leaves in a table of its own across a /reload, never in the store | rewritten | the manifest becomes the signed list |
| the rows of a client | does nothing while switched off (the offline tests) | gone | the switch was for the tests |
| the work in slices under the executor's cap | computes a store of big records over many frames, no step over the cap by more than one block | rewritten | the manifest becomes the signed list |
| the manifest in the simulator | is the same on clients that hold the same records | rewritten | the manifest becomes the signed list |

## `test_transport.lua`

| Group | Test | | Reason |
|---|---|---|---|
| Send | rejects a bad distribution, shape, priority and whisper target | still |  |
| Send | rejects what the codec rejects and counts it | still |  |
| Send | hands the message to the wire with its priority, distribution and target | still |  |
| Send | calls onSent once the wire says it went out; a failing callback goes to the error handler | still |  |
| Send | Cancel withdraws a waiting message and the timer stops with an empty queue | still |  |
| pacing | sends one message per gap on each distribution, the distributions side by side | rewritten | the unit is the packet |
| pacing | hands a message in pieces over only after the one before it on its lane has left (NET-03) | still |  |
| pacing | reads the gap as a setting | still |  |
| pacing | sends at most one HELLO every five minutes (NET-04) | rewritten | the beacon has its own pace |
| pacing | gives the HELLO allowance back when the send fails | rewritten | the beacon has its own pace |
| lockdown, restrictions, keys and expiry (NET-05) | holds every message during a chat lockdown and releases them afterwards by priority | still |  |
| lockdown, restrictions, keys and expiry (NET-05) | holds during an active addon restriction (combat, encounter...) | still |  |
| lockdown, restrictions, keys and expiry (NET-05) | the client's restricted flag alone does not hold: the send goes (WoW Forever, 2026-11-27) | still |  |
| lockdown, restrictions, keys and expiry (NET-05) | a send the client refuses as restricted holds the queue (read-only) until the hold ends or the flag drops | still |  |
| lockdown, restrictions, keys and expiry (NET-05) | keeps only the latest message per key | still |  |
| lockdown, restrictions, keys and expiry (NET-05) | drops BULK messages older than ten minutes and honours a caller's lifetime | rewritten | lanes of control and data |
| lockdown, restrictions, keys and expiry (NET-05) | treats a lockdown refusal of the client as a wait, not a failure or a try | still |  |
| lockdown, restrictions, keys and expiry (NET-05) | is bounded: a full queue drops the oldest message of the lowest priority | rewritten | data stop being produced |
| throttle results | retries after the delay and reports success | still |  |
| throttle results | gives up after three retries, and does not retry other errors | still |  |
| throttle results | reports a wire that never reached the client | still |  |
| the guild stamp | drops a message written for a guild the character has left for another | still |  |
| the guild stamp | a message waits while the guild is not known yet | still |  |
| the sleeping queue (#474) | stops the ticker while a lockdown holds the queue, then starts again and sends | still |  |
| the sleeping queue (#474) | sleeps until a retry and until an expiry | still |  |
| the sleeping queue (#474) | wakes at the end of an addon restriction by its event | still |  |
| the sleeping queue (#474) | drops the guild messages of a character without a guild, after a grace | still |  |
| the saved queue (SPEC-02 §5) | a message survives lockdown and /reload and goes out afterwards | rewritten | for direct messages only: shared data are compared again |
| the saved queue (SPEC-02 §5) | keeps the key, so a newer message replaces the restored one | rewritten | for direct messages only |
| the saved queue (SPEC-02 §5) | drops what was written for another guild, what expired and what is too old | still |  |
| the saved queue (SPEC-02 §5) | a saved message older than a day is not sent again | rewritten | for direct messages only |
| the saved queue (SPEC-02 §5) | sends a protocol 1 outbox under protocol 2: the player's own changes, not what is made again | gone | no outbox is carried over: own records are signed again |
| the saved queue (SPEC-02 §5) | ignores a damaged outbox | still |  |
| receive path | decodes a message from the wire and puts it on the Bus with the sender and the distribution | still |  |
| receive path | ignores its own echo and learns from an OFFICER echo that the officer channel works | still |  |
| receive path | an OFFICER message from someone else also proves the channel | still |  |
| receive path | a namesake on another realm is not the player | still |  |
| receive path | drops invalid, unknown and foreign-distribution messages silently | still |  |
| receive path | announces a newer protocol once per session and does not deliver it | still |  |
| receive path | reads only the header on the prefix of protocol 1 and never delivers it (SPEC-28 SYN-60, SYN-62) | rewritten | the same for protocol 2 |
| receive path | sends nothing to a v1 client and forgets it once it speaks protocol 2 | rewritten | the same for protocol 2 |
| receive path | puts the header-only signal on the prefix of protocol 1, never saved (SYN-34) | rewritten | the same for protocol 2 |
| receive path | a v1 client takes the signal as its newer-protocol notice (SYN-34) | rewritten | the same for protocol 2 |
| receive path | never writes the sender anywhere it can be read | still |  |
| through ChatThrottleLib and the mock client | sends GUILD, OFFICER and WHISPER messages with the AzAccord prefix | rewritten | two prefixes |
| through ChatThrottleLib and the mock client | splits a long message and puts it back together | still |  |
| through ChatThrottleLib and the mock client | Frame leaves room for the prefix | rewritten | two prefixes |
| through ChatThrottleLib and the mock client | reports a missing library as a failure | still |  |
| whisper targets and the game's not-found lines (SPEC-02 §1.1) | sends to the spelling the game gave last, never the roster's rebuilt one | still |  |
| whisper targets and the game's not-found lines (SPEC-02 §1.1) | hides the game's line about a refused spelling, counts it by format and tries the roster's spelling next | still |  |
| whisper targets and the game's not-found lines (SPEC-02 §1.1) | leaves every other not-found line visible: a name Accord did not whisper, the player's own whisper, a late line | still |  |
| whisper targets and the game's not-found lines (SPEC-02 §1.1) | holds a character back when no spelling works, until it is heard again | still |  |
| whisper targets and the game's not-found lines (SPEC-02 §1.1) | keeps a refused spelling refused for its own time after the wait, and doubles each wait (NET-08) | still |  |
| whisper targets and the game's not-found lines (SPEC-02 §1.1) | does not trust the roster's online flag, and waits after the client's TargetOffline | still |  |
| whisper targets and the game's not-found lines (SPEC-02 §1.1) | holds whispers a moment after a loading screen, not after the login or a /reload | still |  |
| whisper targets and the game's not-found lines (SPEC-02 §1.1) | never hides or reads a secret line | still |  |
| whisper targets and the game's not-found lines (SPEC-02 §1.1) | shows the formats in /accord debug, never the names | still |  |

## `test_codec.lua`

| Group | Test | | Reason |
|---|---|---|---|
| round trips | (generated) "round trips " .. t | still |  |
| round trips | covers every type of SPEC-02 §2 | rewritten | the eight types of SPEC-29 §9.1 |
| round trips | sends short messages raw and long ones compressed | still |  |
| round trips | is ASCII-safe and has no separator after the header | rewritten | perhaps a denser text form (B-C) |
| round trips | does not modify the fields it is given | still |  |
| round trips | lets a module register its own type | still |  |
| encode errors | refuses unknown types and missing required fields | still |  |
| encode errors | refuses a message a receiver would reject for its size | still |  |
| malformed input | rejects non-strings, empty and oversized texts | still |  |
| malformed input | rejects a text without the header | still |  |
| malformed input | ignores a newer version and an unknown type (NET-01) | still |  |
| malformed input | never reads a message of protocol 1, a well-formed one included (SPEC-28 SYN-60) | rewritten | the same for protocol 2 |
| malformed input | keeps the prefix of protocol 1 apart and its signal header-only (SYN-33, SYN-34) | rewritten | the same for protocol 2 |
| malformed input | rejects bad Base64, a bad flag and broken compression | rewritten | perhaps a denser text form (B-C) |
| malformed input | rejects broken or non-table CBOR and missing required fields | still |  |
| malformed input | survives random garbage | still |  |
| malformed input | flags a newer version once and counts rejections for /accord debug | still |  |

## `test_store.lua`

| Group | Test | | Reason |
|---|---|---|---|
| shape and sender | refuses malformed records | still |  |
| shape and sender | refuses a sender who is not in this client's roster | still |  |
| NET-10: first hand | accepts a character's own account record and puts it on the Bus | still |  |
| NET-10: first hand | refuses an account record that does not list its own character | still |  |
| NET-10: first hand | refuses an account record sent by somebody else (a forged author) | rewritten | a false signature, not a wrong sender |
| NET-10: first hand | proves an account only by mutual listing | still |  |
| NET-10: first hand | an alt may pass on its account's records | rewritten | anybody carries what is signed |
| NET-10: first hand | refuses records written for another account, whoever claims to be the author | still |  |
| NET-11: relays only from officers | an officer may pass on another member's records | rewritten | anybody carries what is signed |
| NET-11: relays only from officers | a member may not | gone | any member carries |
| NET-11: relays only from officers | an officer relay still follows the owner rule of the set | rewritten | the rule of the set holds for every carrier |
| NET-11: relays only from officers | follows the receiver's own roster: a demoted officer relays no more | gone | carrying needs no right |
| NET-12: authority | accepts the likes ledger only from officers; an entry stays valid after its notary stopped being one | rewritten | with an endorsement |
| NET-12: authority | lets a member open and cancel a request, and only officers decide it | still |  |
| NET-12: authority | restricted bank tabs come only from officers | still |  |
| NET-13: co-play observations | accepts an observer who is in an observed pair | still |  |
| NET-13: co-play observations | refuses an observer who is in no pair, or an observation in somebody else's name | still |  |
| NET-13: co-play observations | combines observers with the maximum, never the sum | still |  |
| /accord debug, set by set (M25.1) | counts the refused records and the ones received that changed nothing | still |  |
| versions | keeps the highest rev, ignores older and equal versions | rewritten | the names decide, not a counter |
| versions | breaks a tie of rev by time, then by author, the same way on every client | rewritten | the policy of the set decides |
| versions | Receive takes a batch and counts what it refused | still |  |
| local writes | Put sets author, rev and time and goes on the Bus as local | rewritten | and session, names, end |
| local writes | Put refuses what the owner rule refuses and what is too large | still |  |
| local writes | needs a guild | still |  |
| per guild and retention | keeps the records of each guild apart | still |  |
| per guild and retention | drops old co-play, closed requests, old bank logs and deletions, and keeps the rest | rewritten | the end day is in the revision |
| per guild and retention | refuses a received record that retention would drop at once | rewritten | the end day is in the revision |
| per guild and retention | survives a reload and reports counts without names | still |  |
| review 2026-12-02: network bugs | NET-07: a rev past the cap of its time is refused, and a correction is valid a second later | gone | no counter |
| review 2026-12-02: network bugs | NET-06: a roster not loaded yet refuses nobody for good, and rank permissions are asked again | still |  |
| review 2026-12-02: network bugs | NET-02: an expired record is not counted against its sender | still |  |
| review 2026-12-02: network bugs | NET-02: retention runs every hour and at a change of guild, not only at login | rewritten | the end day is in the revision |
| review 2026-12-02: network bugs | NET-01: this client's own record that comes back with a higher rev keeps its newer content and the next rev | rewritten | the sessions known by the list |
| review 2026-12-02: network bugs | NET-01: a first-hand version that loses by rev but was written later names its author as behind | rewritten | the sessions known by the list |

## `test_executor.lua`

| Group | Test | | Reason |
|---|---|---|---|
| the executor (SPEC-28 §8) | runs a small job at once while nothing waits | still |  |
| the executor (SPEC-28 §8) | puts the rest off to the next frames when the frame is full, and keeps the order | still |  |
| the executor (SPEC-28 §8) | drains write, then check, then receive | still |  |
| the executor (SPEC-28 §8) | runs nothing in combat and everything after it; an urgent job runs at once | still |  |
| the executor (SPEC-28 §8) | in an instance runs only the work the raid needs there | still |  |
| the executor (SPEC-28 §8) | keeps one waiting job per key: the newer replaces it | still |  |
| the executor (SPEC-28 §8) | leaves out a job past the bound of its queue and counts it | still |  |
| the executor (SPEC-28 §8) | reports an error of a job and goes on with the next ones | still |  |
| the executor (SPEC-28 §8) | does nothing while the overload guard has paused Accord (#623) | still |  |
| the executor (SPEC-28 §8) | /accord debug cap sets the cap for the session, and the report shows the queues | still |  |
| received records through the executor (SYN-52) | writes a REC of a hundred records in groups over frames, STORE_CHANGED in groups | rewritten | UNIT in place of REC |
| received records through the executor (SYN-52) | holds the messages of a fight in the executor, a summary per sender, and handles them after | rewritten | nothing is prepared or kept in a fight but the packets |
| received records through the executor (SYN-52) | drops what a change of guild leaves behind | still |  |
| the roster, the Action Center and the login summary through the executor (SYN-53) | rebuilds the roster in slices, and a change during the rebuild is not lost | still |  |
| the roster, the Action Center and the login summary through the executor (SYN-53) | a reader's rebuild that ends first wins over a slower one | still |  |
| the roster, the Action Center and the login summary through the executor (SYN-53) | reads the Action Center through it, one provider at a time | still |  |
| the moved entries in the simulator, on the real clock | the steps of the moved entries fit a frame (16 ms), save rare ones | still |  |

## `test_guild_loss.lua`

| Group | Test | | Reason |
|---|---|---|---|
|  | (generated) name | still |  |
| a known guild that the client does not give for a moment (#683) | (generated) name .. ", then the same guild: nothing changes, the sync and the waiting records stay" | still |  |
| a known guild that the client does not give for a moment (#683) | a loss that only the second read ends is ignored too, without an event of the game | still |  |
| a known guild that the client does not give for a moment (#683) | a loading screen in between starts the reads again | still |  |
| a known guild that the client does not give for a moment (#683) | five losses in a row: not one GUILD_CHANGED | still |  |
| a known guild that the client does not give for a moment (#683) | the guild's messages wait meanwhile, and go out once the guild is back | still |  |
| a known guild that the client does not give for a moment (#683) | the roster, the members' index and the observers keep what they had | still |  |
| a known guild that the client does not give for a moment (#683) | a module that looks before any event of the game starts the doubt by itself | still |  |
| a real change of guild (#683) | a leave, a kick or a disband counts once every read agrees, and resets what it did | rewritten | after EXIT_CONFIRM |
| a real change of guild (#683) | a message written for the guild that was left is never sent | still |  |
| a real change of guild (#683) | another guild counts at once, also during the doubt, and gets its own table | rewritten | after two equal readings and the own character in the new roster |
| a real change of guild (#683) | the next guild without a name yet: the old key goes, nothing is read as the old guild's | still |  |
| a real change of guild (#683) | the same name without the guild's own realm is a partial answer, not another guild | rewritten | also another realm with the same club id |
| a real change of guild (#683) | another character of the account starts from its own guild | still |  |
| a login whose guild arrives late (#683) | is no loss: one GUILD_CHANGED when the name comes | still |  |
| the guild vault while the guild is in doubt (#683) | is not read, then read when the guild is back | still |  |

## `test_background.lua`

| Group | Test | | Reason |
|---|---|---|---|
| a login with no window open | the guild's name is not known at login, and arrives without any view asking for the roster | still |  |
| a login with no window open | saves the character, publishes its record with the alts and the profession levels | still |  |
| a login with no window open | publishes a new level after SKILL_LINES_CHANGED, at most once per PROFS_MIN | still |  |
| a login with no window open | asks the server for the roster now and then, never in combat, and rebuilds it without a view | still |  |
| a login with no window open | reminds the player, in the Action Center, of the own professions whose recipes were never read | still |  |
| a login where only the guild club gives the name (WoW Forever) | learns the guild when the clubs load, without waiting for the roster | still |  |
| the levels of a member's professions in the roster | come from the accounts record when no profession window was read (the club says 1) | still |  |
| the levels of a member's professions in the roster | the recipes record's rank wins when it is newer, the accounts record's when it is | still |  |
| the levels of a member's professions in the roster | shows them on a member without club professions, and ignores what is not a level | still |  |
| two clients, no window open on either | the second client sees the first one's alts and profession levels | still |  |
| the quest log at a login with no window open | publishes the own record without any view, and a change after it | still |  |

## `test_large_guild.lua`

| Group | Test | | Reason |
|---|---|---|---|
| a busy guild of 1000 members | keeps the saved file, the memory and the time of every heavy step inside the budgets | still |  |

## `test_recipe_sync.lua`

| Group | Test | | Reason |
|---|---|---|---|
| the shared list in the lookup | returns the decoded shared list with its source, age, rank and name | still |  |
| the shared list in the lookup | the native answer wins over the shared list, and carries the age of the shared one too | still |  |
| the shared list in the lookup | falls back to the shared list when the native source is off or has no answer | still |  |
| the shared list in the lookup | the player's own list is the own scan and says so | still |  |
| the shared list in the lookup | a record that cannot be read, or was deleted, gives nothing and raises nothing | still |  |
| the shared list in the lookup | decodes a list once per revision | still |  |
| the shared list in the lookup | lists the professions a member shared, by skill line | still |  |
| the shared list in the lookup | tells the views when a record arrives, from the store | still |  |
| a view asks for a list (Ensure) | says what each source did: no native source, nobody to ask for the shared list | still |  |
| a view asks for a list (Ensure) | a shared list that is already here is not asked again, a stale one is | still |  |
| a view asks for a list (Ensure) | asks the native source too when it is usable | still |  |
| a view asks for a list (Ensure) | the own character needs no request | still |  |
| asking for one set of one author (Sync:RequestSet) | sends one small WHISPER REQ to the author when it is online, and gets the author's records of that set only | rewritten | WANT on GUILD, the first who answers |
| asking for one set of one author (Sync:RequestSet) | the same request is not repeated within five minutes, and an unknown set or author is refused | still |  |
| asking for one set of one author (Sync:RequestSet) | with the author offline one guildmate is asked and answers from the copy it holds | still |  |
| asking for one set of one author (Sync:RequestSet) | nobody online that may deliver means nothing is sent, and the next try is not held back | still |  |
| asking for one set of one author (Sync:RequestSet) | a member that is not an officer answers for somebody else's records | still |  |
| asking for one set of one author (Sync:RequestSet) | answers at most 20 set requests per minute to one sender | rewritten | the budget of each sender |
| asking for one set of one author (Sync:RequestSet) | a request for every set ('*') still gets the GUILD answer for everyone | rewritten | WANT on GUILD |
| a recipe list reaches the whole guild inside the traffic budget (M3.3) | one scan of one member reaches 20 clients, in one or two messages and a few KB for the whole guild | still |  |
| a recipe list reaches the whole guild inside the traffic budget (M3.3) | a client that logs in later gets it from the author's account or an officer, inside the login budget | rewritten | from anybody |
| a recipe list reaches the whole guild inside the traffic budget (M3.3) | a list that did not change adds no traffic at all | still |  |
