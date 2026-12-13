# M25 — Sync v2

**Goal:** no client is a mandatory pass-through for the guild's data and no work of Accord holds a frame beyond its cap. Any member carries a record; only the author, an alt of the author or an officer vouches for it, through a 128-bit fingerprint. Three sync levels (always, on request, paused). One work executor with a per-frame time cap. Protocol v2, with no compatibility with v1.

It comes from the owner's session of 2026-12 (guild of about 70, 10–14 clients online, up to 5 h 39 min): 3635 messages sent by the Guild Master's client, 2024 of them whispers, 547 messages dropped by queue overflow, 787 calls over 16 ms. The design is [SPEC-28](../specs/SPEC-28-sync-v2.md) (Italian) and [ADR 0046](../adr/0046-sync-v2-any-member-transports-vouched-fingerprints.md); the owner approved it on 2026-12-07. M25 ships as `v0.25.0`, and then the owner tags `v1.0.0`.

**Exit criterion:** the owner repeats the measured session of SPEC-28 §11 (Guild Master, an evening of 4–6 hours, diagnostics on disk) and:
- whispers and `REC` sent by the Guild Master are down by at least 70%;
- no message is dropped for overflow and the send queue peaks at 60 at most;
- calls over 50 ms are 5 at most, calls over 16 ms are down by at least 80%;
- no record is accepted without a vouched fingerprint, and more than half of the requests are served by members who are not officers.

## Owner's decisions (2026-12-07, SPEC-28 §12)

1. **Trust:** vouched fingerprints (SYN-10…SYN-15), not signatures. The limit of SYN-15 is accepted.
2. **Signatures:** the one-day Ed25519 measurement of SPEC-28 §10 is done **in parallel** (M25.S). Under 5 ms per verification of one signed manifest per author in the real client: signatures may be added later on the same transport; otherwise it is closed.
3. **Levels:** *always* is the narrowest: client presence, `accounts`, and what raises a notice that must arrive (bank requests, applications, raid events, gatherings, announcements). Everything else is on request.
4. **Fingerprint:** 128 bits.
5. **Pause:** in an instance and in combat, always on. In flight and on transports only if the client reports them reliably (checked in the dump `../WoW-Addons/docs/api.json` and in game); otherwise left out.
6. **Release:** `v0.25.0` ([ADR 0020](../adr/0020-one-version-per-milestone.md)), with the notice that the whole guild must update together. `v1.0.0` moves to after M25 (since 2026-12-13: after M31, [ADR 0048](../adr/0048-new-sync-engine-immutable-versions-lists-signed-by-each-writer.md)).

7. **Vouching and upgrade rules** (added 2026-12-07, owner-approved, SPEC-28 §4 and §9): only the author, an alt or an officer of the receiver's roster vouches, and only when the authenticated sender of the message is the voucher (SYN-16…SYN-19); the upgrade does not rely on a notice: new addon prefix, explicit version, incompatible messages dropped before parsing, an automatic backup at the first v2 start, a migration phase, recovery for late updaters (SYN-33, SYN-34, SYN-60…SYN-64).

Rules for every step: one pull request, with its tests; no step starts before the previous one is on `main` and measured (SPEC-28 §13). No new player switch ([ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)). The new texts go in the nine locale tables. Stored data is never rewritten (SPEC-28 §9).

## M25.0 — Measured session (step 0 of SPEC-28)
- Branch: none (the owner's session); findings in `docs/specs/SPEC-28-sync-v2.md` §1 or an issue
- Status: **done (2026-12-07).** The owner played 6 h 43 min as Guild Master (five logins or reloads, 11:18–18:22) with the on-disk diagnostics (#630); the findings are in [SPEC-28 §1.1](../specs/SPEC-28-sync-v2.md): the third cause, the traffic, the slow calls, the memory and the M25.1 recommendation.
- Scope: the owner plays a normal evening with `v0.24.1` or later and sends the saved report and samples (`/accord debug save`, `/reload`); Claude reads them and names which sets stay behind between clients, and why.
- Done when:
  - [x] The cause of the clients that stay behind and receive the same pushes every round is written down (the third cause of SPEC-28 §1), with numbers. **Result:** the summary keeps one 24-bit digest per author over all its sets, the Store accepts record by record with rules the summary does not know, a refusal never goes back to the sender, and a push or an answer sends the author's whole group; so one record a receiver will not take keeps that author different for ever. 174 push decisions for 188 HELLOs heard (125 pushes, 49 identical ones left out by #628); the left-out pushes named in the reports are all of the one group that holds `bankreq` (a set ordered by status, whose records change author at each officer decision); 82% and 78% of the records the Guild Master received were already held. Also found: the diagnostics sample itself (`UpdateAddOnMemoryUsage` every 5 minutes) causes 8 of the 10 calls over 50 ms in the long report, and `Digest.lua:88` allocates 3.4–3.8 MB per call but only in the first 150 s after a real login.
- Suggested: Opus, high (reading data, no code).

## M25.1 — Fix the cause found in step 0, in today's protocol
- Branch: `step/m25-1-<cause>`
- Depends on: M25.0
- Scope: the smallest fix of the cause found, in the v1 protocol. Recommended by M25.0 (SPEC-28 §1.1): push only the records newer than the receiver's newest time for that author; when the newest times are equal and the digests differ, push the whole group once and bind the push memory of #628 to the two newest times instead of the digests, with no 6-hour expiry (the same for the equal-time requests of `behindOn`); print the Store refusals per set (`Store.stats.bySet`) and the records received that were already held, per set, in `/accord debug`. Before the next measured session, the diagnostics sample must stop calling `UpdateAddOnMemoryUsage` on its 5-minute tick.
- Done when:
  - [x] Repeated pushes fall towards zero in a session (compare several simulator seeds, never one). **In the simulator** (`Tests/test_sync_repeats.lua`, 5 seeds): records sent again by the same sender in the same session from 6724 to 1, all records sent again −77%, whisper messages −47%. The measured session of the owner stays open.
- Tests: the sync and traffic test files you touch (`test_<file>` filters).
- Suggested: Sonnet, medium.

## M25.2 — Work executor with a per-frame cap
- Branch: `step/m25-2-executor`
- Depends on: M25.1
- Spec: SPEC-28 §8 (SYN-03, SYN-50…SYN-54)
- Status: **done in code (2026-12-08)**, the measure in the game open. `Core/Executor.lua`; what moved, the Bank page and what stays out are in [SPEC-28 §8](../specs/SPEC-28-sync-v2.md) ("Stato (M25.2)").
- Scope: three queues (received messages, fingerprint checks, Store writes and module notices) and one executor with a per-frame budget (start 2 ms out of combat, 0 in combat and in instances, adjustable from diagnostics); every unit of work fits the cap on its own (a message of 100 records is written in groups, `STORE_CHANGED` is emitted in groups); roster rebuild, summary and Action Center go through the same executor; the overload protection of #623 stays.
- Done when:
  - [x] No call over 16 ms in those entries in the simulator and in a session. **In the simulator:** with a cost per unit (fake clock) a REC of 100 records is written over 19 frames, at most 6 records a frame, and the roster rebuild is cut too; on the real clock (`Tests/test_executor.lua`, 3 seeds, the Guild Master logging in to 7 guildmates) 389 steps, 17 over the 2 ms cap, none over 16 ms, the worst 14 ms (an earlier run on a fully loaded machine had 9 of 432 over 16 ms; the test clock is a wall clock). **The session in the game is open** (the owner's measured session, SPEC-28 §11).
- Tests: new `Tests/test_executor.lua`, plus the files of the entries moved.
- Suggested: Opus, high (cuts across modules).

## M25.3 — Pause in instances and combat; flight and transports if reliable
- Branch: `step/m25-3-pause`
- Depends on: M25.2
- Spec: SPEC-28 §5 (SYN-20), §12 point 5
- Status: **done in code (2026-12-08)**, the check in the game open. Always on in instances, in combat (nothing dropped; sends again 3–15 s after the fight), on a flight path and in a vehicle. Boats and zeppelins left out: the client has no function for them ([SPEC-28 §5](../specs/SPEC-28-sync-v2.md)).
- Scope: the pause in an instance and in combat is always on, with a random delay after it; check in the dump `../WoW-Addons/docs/api.json` whether the client reports flight and transports (taxi, vehicle, boat, zeppelin) reliably, and in game; add them only if it does, and write the result in SPEC-28 either way.
- Done when:
  - [x] Tests for the pause and the delayed resume; the dump check is written down. **Claude cannot verify flight and transports in game: that stays open for the owner.**
- Suggested: Sonnet, medium.

## M25.4 — Manifest with 128-bit fingerprints
- Branch: `step/m25-4-manifest`
- Depends on: M25.3
- Spec: SPEC-28 §4 (SYN-10), the open point on sets with their own rules; SYN-61 and SYN-64 (the manifest lives in a table of its own, outside the Store, and is recomputable at any moment)
- Scope: per author and set a row `author, set, record count, latest time, fingerprint` (SHA-256 of id, `rev`, time and canonical content, cut to 128 bits), kept up to date and recomputable at any moment; defined for the sets with `immutable`, `admit`, `compare` or waiting records, or those sets stay on today's model (decide and write it in SPEC-28). Not used on the network yet. **Cost note (M25.S):** SHA-256 in Lua costs about 4.8 ms per KB in the real client, so fingerprints are kept incrementally per author and set (recompute only what changed), computed through the executor in slices under its per-frame cap, never over a whole set in one frame; weigh a cheaper canonical form or caching per-record hashes and combining them.
- Done when:
  - [x] The manifest is equal on two aligned clients in the simulator; computing it respects the executor cap. **Done (2026-12-08):** `Net/Manifest.lua`, saved apart in `AzerothAccordSyncDB`; equal on 4 clients in the simulator, also after a logout and a new revision; no step over the cap by more than one SHA-256 block; the sets with rules of their own are decided in SPEC-28 §4 ("Stato (M25.4)").
- Tests: new `Tests/test_manifest.lua`.
- Suggested: Opus, high.

## M25.5 — Protocol v2
- Branch: `step/m25-5-protocol`
- Depends on: M25.4
- Spec: SPEC-28 §4, §6, §9 (SYN-11…SYN-19, SYN-30…SYN-34, SYN-60…SYN-64), §14
- Scope: `HELLO2`, `MANIFEST`, `REQ2`, `REC2`, `NACK2`; acceptance only when the records give a vouched fingerprint (author, an alt, an officer of the receiver's roster); officer-only sets, `firstHandOnly` sets and co-play as today (SYN-14); no unrequested push (SYN-32); no v1 compatibility. **Vouching (SYN-16…SYN-19):** a row is vouched only when the game-authenticated sender is the voucher (author, alt, or an officer of the receiver's roster at the moment of use; a row from someone no longer an officer lapses); a forwarded row is only a hint; the newest vouched row per author and set is kept and an older one never replaces it; the author beats an officer on conflict; carried records wait in a holding area outside the Store (in memory, time limit proposed at 10 minutes) until their fingerprint matches, else they are discarded and counted (`fingerprint`, `timeout`). **Upgrade (SYN-33, SYN-34, SYN-60…SYN-64):** a new addon prefix and the protocol version in every message, anything incompatible dropped after reading the header only; the `UPGRADE` header-only signal on the v1 prefix so that a v1 client still sees the newest-protocol notice (`PROTOCOL_NEWER`, already in the code); v1 peers recognised from the v1 prefix and sent nothing; an automatic backup (`Backup:Export`, M7.5) at the first v2 start before anything changes; the recovery command `/accord sync reset` that resets and recomputes only the sync state, never data. Rejected senders counted (SPEC-11 §6.3); update SPEC-02 §4–§6 and SPEC-11 (§6.3 reasons `fingerprint` and `timeout`).
- Status: **done in code (2026-12-08)**, in two parts; the measured session in the game stays open. *Second part:* no unrequested push (SYN-32), no designated officer, one provider per request among the holders (the author's account first, any member with a vouched row, an officer without), requests that carry the newest time held (`h`) and the row fingerprints (`f`), `NACK`, vouched rows kept in `AzerothAccordSyncDB`, a waiting vouched record retried as from its voucher ([SPEC-28 §6, §7](../specs/SPEC-28-sync-v2.md), "Stato (M25.5, seconda parte)"). *First part:* Done: the new prefix `AzAccord2` with the version in every message, the old prefix heard header-only (v1 clients listed, never sent anything), the `UPGRADE` signal, the copy at the first v2 start, `/accord sync reset`, the rejection reasons `version`, `type`, `shape`, `fingerprint`, `timeout`; `MANIFEST` (vouched rows and questions), the vouching rules SYN-16…SYN-18 and the holding area SYN-19, so any member may carry and nothing carried is written without a vouched row ([SPEC-28 §4, §6, §9](../specs/SPEC-28-sync-v2.md), "Stato (M25.5, prima parte)"). The messages keep their names on the wire: the "2" of `HELLO2`, `REQ2`, `REC2`, `NACK2` is the version in their header, so the 34 test files that read them were left as they are.
- Done when:
  - [x] Every test of SPEC-28 §14 passes and the simulator converges with the traffic limits of §11. **In the simulator:** the §14 tests pass (`Tests/test_sync_v2.lua`); 5 seeds of `Tests/test_sync_repeats.lua` (10 clients, 3 officers, 2 hours of writes, logouts and logins, then 40 minutes all online), against the same test on the exchange of the first part: the Guild Master sends **96 whispers instead of 556 (−83%)** and **110 `REC` instead of 637 (−83%)**; all clients together 1101 whispers instead of 2890; nothing missing on any seed. Per seed the whispers fall 80–85% and the `REC` 66–90% (one seed of five at −66%): the target holds on the sum of the seeds, as §11 measures a whole evening. The 50 clients of SPEC-09 §2 stay inside their budget (churn 392 B/min per client on average, budget 500; 1.6 KB/min at most, cap 2 KB). The measured session in the game (M25.8) is still open.
- Tests: new `Tests/test_sync_v2.lua`, the network and trust test files you touch.
- Suggested: Opus, high (the largest step).

## M25.6 — Choice of provider and service limits
- Branch: `step/m25-6-providers`
- Depends on: M25.5
- Spec: SPEC-28 §7 (SYN-40…SYN-44)
- Scope: one provider per request (the author or an alt if online, then a hash of requester and fingerprint); `NACK2` or 15 s of silence moves to the next, three tries then growing waits; a client serves at most N requests at a time (start 2, to measure); priority to who needs most, not to rank.
- Done when:
  - [x] In the simulator no client serves more than twice the average. **Done (2026-12-09):** `Net/Sync.lua`; silence of 15 s, three providers then waits of 300, 600 and 900 s, at most 2 requests served at a time with the one that needs most first ([SPEC-28 §7](../specs/SPEC-28-sync-v2.md), "Stato (M25.6)"). In the simulator (8 clients with the data, 4 newcomers, 2 seeds) the busiest serves 1.4–1.5 times the average. The value of N is to be measured in the game (M25.8). **Cost for officers, stated plainly:** in the 50-client simulation the busiest officer goes from 1554 B/min on main to 1874 B/min (+20%, cap 2048) and the Guild Master sends 118 `REC` instead of 110 in §11; the root cause is **not found** (see SPEC-28 §7, "Stato (M25.6)").
- Tests: new `Tests/test_sync_providers.lua`.
- Suggested: Sonnet, high.

## M25.7 — Sync levels and loading state
- Branch: `step/m25-7-levels`
- Depends on: M25.6
- Spec: SPEC-28 §5 (SYN-21, SYN-22), §12 point 3
- **Open point from M25.6:** find why requests after a silence or a `NACK` concentrate on officers (busiest officer +20% in the 50-client run, 645 vs 350 `REC` in one run), and measure it on several seeds, not one.
- Scope: the level *always* (client presence, `accounts`, bank requests, applications, raid events, gatherings, announcements) within 15–30 minutes of login; every other set only when the page that shows it opens; a page that waits says so and shows what it has ([SPEC-09](../specs/SPEC-09-quality-release.md)); a newcomer no longer receives the whole archive. New texts in the nine locale tables.
- Done when:
  - [x] A newcomer in the simulator receives only the *always* level; each page shows its loading state. **Done (2026-12-09):** `Net/Sync.lua` (`Sync.ALWAYS`, `Sync:Want`, `Sync:Loading`, REQ `ls`/`lh`, NACK `n`), `UI/Shell.lua` (`Shell.PAGE_SETS`, the hourglass and the sync line), two texts in the nine languages ([SPEC-28 §5](../specs/SPEC-28-sync-v2.md), "Stato di SYN-21 e SYN-22"). `Tests/test_sync_levels.lua` passes. 50 clients with the levels (seed 42): busiest officer 1072 B/min instead of 1874, average 334 instead of 397. `guildcfg` and `community` are in "always" by this step's choice: to confirm. Not verified in the real client.
- Tests: new `Tests/test_sync_levels.lua`, `Tests/test_locales.lua`.
- Suggested: Opus, medium.

## M25.8 — Release `v0.25.0`
- Branch: `step/m25-8-release`
- Depends on: M25.7
- Scope: `docs/checklists/M25.md`; release notes with the **notice that the whole guild must update together**; the **migration notice for officers** ("N members still use the old version", with the names, from the v1 peers heard on the v1 prefix, SYN-62; texts in the nine locale tables); wiki, both READMEs, `docs/RELEASING.md`; the update notice for coordinated updates; the full test run per file (4 at a time) and CI.
- Done when:
  - [x] The checklist exists and the docs are up to date. **Done (2026-12-09):** [docs/checklists/M25.md](../checklists/M25.md); the officers' list of old clients (`Net/Upgrade.lua`, an Action Center line and one notice, five texts in the nine languages, `Tests/test_sync_migration.lua`); the news of the release; wiki, READMEs, `docs/RELEASING.md`. Not verified in the real client.
  - [x] `v0.25.0` is published. **Tagged on the merged `main` commit (2026-12-09)**, before the in-game check like the milestones before it; the full test run per file is in the changelog section of `0.25.0`: 190 of 191 files pass; `Tests/test_addons_census.lua`, *works with block summaries too*, fails since M25 (a newcomer in a guild of more than 200 authors does not get an offline author's census list; open). The other failures M25 caused are fixed in this step (the guild's firsts in a raid, the refresh button, a silent provider skipped for good).
  - [ ] The owner repeats the measured session of SPEC-28 §11 and the exit criterion holds. **Claude cannot run it: it stays open.**
  - [ ] Then the full release check runs, with the full tests and CI green, and `v1.0.0` is tagged (since 2026-12-13 the tag comes after M31).
- Suggested: Sonnet, medium (docs), Opus for the review of the numbers.

## M25.9 — Officer channel on sync v2 (measure first)
- Branch: `step/m25-9-officer-v2`
- Depends on: M25.8
- Spec: SPEC-28 §6, "Il canale degli ufficiali" (SYN-70…SYN-72), SYN-14
- Why: M25.5–M25.7 moved the members' sync to the v2 model, but the officer channel stayed on SYN-14. Every `OHELLO` carries per-group summaries (`s`, `m`, `sc`, `ap`), and the designated officer pushes the records of a group by whisper whenever it is ahead, also at "same time, different digest". So cause 3 of SPEC-28 §1 still lives there, for `timeline`, `absence`, `onotes`, `trials`, `secwatch`, `seclabel`, `gapp`, `gblock`, `ocfg` and the restricted `bank!` records.
- Scope: first measure, per channel, what the busiest officer spends on `OFFICER` and the officers' whispers against `GUILD` (50 clients, and several seeds). If the share is negligible, write the finding and stop. Otherwise:
  - manifest rows for the officer classes;
  - an `OHELLO` with rows;
  - `REQ`/`REC`/`NACK` with `h`/`f` between officers, with no pushes;
  - the M25.6 provider choice among online officers.

  `secwatch` (`admit`) would need "seen" fingerprints. Left out on purpose: `groups`, `rally` (GRP-02) and the `wait` records.
- Done when:
  - [x] The per-channel breakdown exists and the decision is written. **Done (2026-12-09): measured negligible, nothing built.** `Sim:watchChannels` in `Tests/sim/sim.lua` counts each client's bytes per channel class (`GUILD`, `OFFICER`, whispers with officers' records, other whispers).
    - 50 clients with the levels (seed 42): the busiest officer stays at **1072 B/min**, and its officer channel is **4 B/min (0.3%)**, the `OHELLO`s only.
    - New case in `Tests/test_sync_repeats.lua`: 4 officers of 10 clients write notes and absences, observe the guild, and log out and in for 2 hours; 5 seeds. The busiest officer of a seed sends 74–90 B/min, of which **37–52 B/min** go on the officer channel (`OFFICER` 18–25, whispers 14–30). Of 139 officers' records received by whisper, 48 were already held. Removing every officer whisper (the most v2 could remove) would save at most 30 B/min, under 3% of 1072.
    - Decisions in SPEC-28 (SYN-70…SYN-72): the officer channel stays on SYN-14, and the question opens again above 100 B/min for one officer (the new case checks it) or above 10% of the busiest officer in the measured session of §11. `secwatch` stays on today's model. `groups`/`rally` and the `wait` records are left out on purpose.
    - No officer misses a note or an absence in the new case.
    - Not verified in the real client: the owner's measured session (§11) will show the real share.
- Tests: `Tests/test_sync_repeats.lua` (new case), `Tests/test_sync_sim.lua` (breakdown in the log).
- Suggested: Opus, medium.

## M25.S — Ed25519 measurement (SPEC-28 §10), side step
- Branch: none, or `chore/m25-s-ed25519-bench`; runs in parallel with M25.0–M25.8 and blocks none of them
- Scope: measure one Ed25519 verification in pure Lua 5.1 in the real client, for one signed manifest per author (not one per record).
- Done when:
  - [x] The cost is written in SPEC-28 §10. **Result (owner's run in the real client, 2026-12-07): about 15.2 ms per verification, 3.0–3.1 times the limit, so the question is closed: no signatures in M25.** SHA-256 costs about 4.8 ms per KB (see M25.4). **Under 5 ms:** signatures may be added later on the same transport (a new ADR and step then). **Otherwise:** the question is closed.
- Suggested: Opus, high.
