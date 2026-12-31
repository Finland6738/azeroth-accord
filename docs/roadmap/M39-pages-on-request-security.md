# M39 — Pages on request, and security that never stops

> **Asked by the owner on 2026-12-31:** a client loads only what its player opens; the officers' clients load less if it can be done; what security needs is always active, in flight, in an instance and in a fight.

**Goal:** the sync asks for the pages that are opened and for nothing else, and never makes security wait.

**Exit criterion:** the session in the game with one client: the pages fill when they are opened, and on an officer's client the frame time in a fight does not change.

The decision, the measures and what was left out: [ADR 0062](../adr/0062-pages-on-request-officers-keep-everything-security-never-stops.md). No version of its own; the release waits for the owner.

## Steps

### M39.1 — Pages on request
- Branch: `claude/m39-pages-on-request-315255`. Size: medium.
- Depends on: the correction for many newcomers ([SPEC-29 §9.5.1](../specs/SPEC-29-sync-engine.md#951-many-newcomers-at-once-2026-12-31)).
- Spec: [SPEC-29 §9.3.1](../specs/SPEC-29-sync-engine.md#931-pages-on-request-m391), [SPEC-28 §5](../specs/SPEC-28-sync-v2.md#5-three-levels-of-synchronisation).
- Scope: a client asks for the sets of the pages opened in this session; a member's card for that member's records; an officer's client keeps everything, slowly; who has a part of a list does not answer for all of it, whether it wants the rest or not. No new message, saved data, signature or text.
- Done when: [x] shared copies were measured against the rule fixed before; [x] a page asks for nothing outside its sets; [x] a card asks for one member; [x] a client of `v1.0.x` that asks for everything still gets it; [x] every page names the sets that it reads; [x] the traffic before and after is written down (the finished code with one seed).
- Tests: `Tests/test_engine_pages.lua`, `Tests/test_engine_members.lua`, `Tests/test_engine_transfer.lua`.
- **What ran** (2026-12-31, after it was on `main`): `test_engine_pages`, 13 tests, all pass. `test_engine_members` and `test_engine_transfer` were not run on this version, nor the whole suite.
- Docs: ADR 0062, SPEC-28, SPEC-29, SPEC-30, SPEC-10 (Q458 to Q460), the wiki pages *Interface tour* and *Troubleshooting*, `CHANGELOG.md`.
- Real client: with one client, open some pages after a login, look at the state line and at `/accord debug`; the rest needs two and was tried in the simulator only.

### M39.2 — Security never stops
- Branch: `claude/m39-2-security-always`. Size: medium.
- Depends on: M39.1.
- Spec: ADR 0062, point 3; [SPEC-29 §6.6.1](../specs/SPEC-29-sync-engine.md#661-security-never-stops-m392); [SPEC-26 §3.10](../specs/SPEC-26-guild-security.md#310-after-the-overload-guard-m392).
- Scope: the sets of security go on in flight, in an instance and in a fight, with at most 1 ms a frame; no part of that work over 1 ms; the light part of the observation goes on after the overload guard; the documents say *0 in a fight, but for security*. With it, an exception to M39.1 that the owner gave on 2026-12-31: every client asks for `gprofile` and `gcat` without a page; the logo stays on request ([SPEC-29 §9.3.1](../specs/SPEC-29-sync-engine.md#931-pages-on-request-m391)).
- Done when: [x] a revocation leaves in a fight; [x] the officers' data go on in flight and in an instance; [x] a test fails if a part of the work of security takes over 1 ms; [x] a member that opened no page has the guild's profile, and not its logo.
- Tests: `Tests/test_engine_security.lua`, `Tests/test_light_work.lua`, `Tests/test_executor.lua`, `Tests/test_engine_weight.lua`, `Tests/test_engine_instance.lua`, `Tests/test_engine_keys.lua`, `Tests/test_engine_revoke.lua`; for the two sets `Tests/test_engine_pages.lua` and `Tests/test_discovery.lua`.
- **What ran** (2026-12-31, after it was on `main`): `test_engine_security` (17 tests), `test_engine_instance` (12), `test_light_work` (4), `test_executor` (27), `test_engine_pages` (13) and `test_discovery` (45): all pass. The first run found one error of the code, corrected: an officers' list told as a whole took the notes along in the pause. On 2027-01-01, on the correction of the pieces over 1 ms: `test_engine_weight` (1), `test_events_view` (33), `test_engine_security` (17), `test_engine_keys` (16) and `test_engine_revoke` (11), all pass; the longest piece in a fight is 0.75 ms. **Not run on that correction:** `test_engine_instance`, the other files of the sync, the whole suite.
- Docs: ADR 0062, SPEC-10 (Q460), SPEC-26, SPEC-28, SPEC-29, the wiki pages *Settings*, *Guild security* and *Troubleshooting*, `CHANGELOG.md`.
- Real client, with one client, on an officer's character:
  1. **An ordinary fight** of a minute or more: does the game stutter? In the fight, `/accord debug`: what the section *Transport* says after `sending`, and the worst step of `engine care`, `engine security` and `engine sign` in *Executor*.
  2. **A fight with a boss**: the same two things. If the client holds the messages back, security sends after the fight, and no code can change that.
  3. **A flight**: block a player or change a label before it, and look at `/accord debug` on the way: the title bar still says that the sync is paused, and there is no error.
  4. **An instance**: the same, and after it the pages fill as before.
  - That the others get it needs two clients: it is proved in the simulator only.
