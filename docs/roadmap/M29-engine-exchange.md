# M29 — New sync engine: discovery and transfer

**Goal:** a client finds out what it lacks and gets it from anybody who may give it, with little traffic, through any interruption. The plan and its common rules are in [M26](M26-engine-foundations.md).

**Exit criterion:** in the simulator, on five seeds: at most 500 B/min per client while people log in and out, 2,048 for the busiest, 100 at rest, 10 KB for a login; a change reaches everybody in 3 minutes with 1% of the packets lost; any missing part is recovered with the author away.

**The weak point, known before starting:** in a small model the traffic at rest is far below today's, but **the average during continuous logins is higher**: 381–404 B/min with small records, 518–644 with ordinary ones, against today's 334 and the limit of 500. A denser text form brings the second back to 459–485. So M29.1 comes first, and if the limit is exceeded after two rounds of tuning the work stops and comes back to the owner.

## M29.1 — Packets
- Branch: `step/m29-1-wire`
- Depends on: M28.6
- Scope: `Engine/Wire.lua`: two new prefixes, one for control and one for data; the packet of 255 bytes as the unit; no message over 6 packets; fixed binary forms for lists; a text form denser than Base64, if it gains at least 15%; pace, lockdown, fight and instance as today.
- Done when:
  - [x] Every byte form survives the round trip; the gain is written down.
- Tests: new `Tests/test_engine_wire.lua`.
- Real client: the bytes allowed, from M26.6.
- Suggested: Opus, high.

## M29.2 — Who lacks what
- Branch: `step/m29-2-discovery`
- Depends on: M29.1
- Scope: `Engine/Gossip.lua`: one short beacon for all the writers, silent if two others already said the same; the answer lists only the differences; growing waits. A difference that cannot be solved is remembered and wakes nobody. What a client chose not to download never looks like a difference.
- Done when:
  - [x] Clients in step send only rare beacons, and their cost does not grow with the guild.
  - [x] One client that can never accept one writer leaves the guild silent.
- Tests: new `Tests/test_engine_discovery.lua`.
- Suggested: Opus, high.

## M29.3 — Asking, answering, resuming
- Branch: `step/m29-3-transfer`
- Depends on: M29.2
- Scope: `Engine/Exchange.lua`: one request for everything that is missing; only differences travel, and long lists by pages; each version is checked and written alone; the rest is asked for again after any cut. One answer on `GUILD` serves everybody; a page is answered by whisper, from several providers.
- Done when:
  - [x] Cut after every 7 packets, with a `/reload`, a crash or the provider gone: the rest arrives, nothing is asked for twice without a growing wait. (Not after every single one: a login alone takes more.)
  - [x] Any part of 100 versions missing, author and officers away, one member online: complete.
- Tests: new `Tests/test_engine_transfer.lua`.
- Suggested: Opus, high.

## M29.4 — Officers' data, short-lived data, direct messages
- Branch: `step/m29-4-services`
- Depends on: M29.3
- Scope: the officers' lists and beacons only on `OFFICER` (or the way chosen in M26.6); a member's own record for the officers (a declared absence) by whisper to one officer, until it is confirmed; the short-lived sets (group listings, rallies) first hand; the messages between two players (votes, receipts, applications, quiz, equipment) on the new packets.
- Done when:
  - [x] No officers' byte on `GUILD` or to a member in any run of the simulator.
- Tests: new `Tests/test_engine_services.lua`.
- Suggested: Opus, high.

## M29.5 — Floods and large guilds
- Branch: `step/m29-5-limits`
- Depends on: M29.4
- Scope: every queue, cache and waiting area has a limit and drops what can be asked for again; budgets for each sender; false beacons, false lists, invented writers; 1,000 clients logging in together.
- Done when:
  - [x] Each limit is filled by a test, and the others go on.
  - [ ] The long test of the 1,000 logins is inside its limits (written, not run: the owner deferred the long tests). With 80 it is.
- **Corrected on 2026-12-31** (`fix/many-newcomers-sync`): with 700 newcomers at once the engine was slow, with 1,000 it stood still. Four causes, each with a short test in `test_engine_limits`, and the smallest correction, with no change of messages or of saved data: [SPEC-29 §9.5.1](../specs/SPEC-29-sync-engine.md#951-many-newcomers-at-once-2026-12-31). Measured with 200, 400 and 700 newcomers, only in the simulator, not in the game. The box above stays open until the run with 1,000 is inside its limits.
- Tests: new `Tests/test_engine_limits.lua`, the long tests.
- Suggested: Opus, high.

## M29.6 — Traffic, comparison, approval
- Branch: `docs/m29-6-report`
- Depends on: M29.5
- Scope: the 50 clients of SPEC-09 §2 with the two engines, same scenario, five seeds; a newcomer with 5,379 records and one, three and five providers; the size and number of lines against M25.
- Done when:
  - [x] The table is written, also where the new engine is worse ([SPEC-29 §9.5](../specs/SPEC-29-sync-engine.md#95-traffic)).
  - [ ] **The limits hold.** Not yet: after the two rounds of tuning the averages are inside the limit of 500 B/min (235, 400, and 460 on the first day of a guild), but one seed of fifteen is at 513. The work stopped here on 2026-12-14, as the rule at the top asks.
  - [x] The owner decided (2026-12-14): **accepted as it is**, `v0.29.0` is published without a third round. The limit stays 500, and the box above stays open: the measure comes back in M30.6, with the whole addon on the engine.
- Suggested: Sonnet, high.
