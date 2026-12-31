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
- Done when: [x] shared copies were measured against the rule fixed before; [ ] a page asks for nothing outside its sets; [ ] a card asks for one member; [ ] a client of `v1.0.x` that asks for everything still gets it; [x] every page names the sets that it reads; [ ] the traffic before and after is written down (before, and a trial: yes; the finished code: not measured).
- Tests: `Tests/test_engine_pages.lua`, `Tests/test_engine_members.lua`, `Tests/test_engine_transfer.lua`.
- **This version was never run.** The code and its tests are written, and by the owner's choice of 2026-12-31 it goes to `main` without tests. The open boxes are what those tests have to show. One test, of who answers for all of a list, passed on an earlier version; the code of the asking changed after it.
- Docs: ADR 0062, SPEC-28, SPEC-29, SPEC-30, SPEC-10 (Q458 to Q460), the wiki pages *Interface tour* and *Troubleshooting*, `CHANGELOG.md`.
- Real client: with one client, open some pages after a login, look at the state line and at `/accord debug`; the rest needs two and was tried in the simulator only.

### M39.2 — Security never stops
- Branch: `claude/m39-2-security-always`. Size: medium.
- Depends on: M39.1.
- Spec: ADR 0062, point 3; [SPEC-29 §6.6.1](../specs/SPEC-29-sync-engine.md#661-security-never-stops-m392); [SPEC-26 §3.10](../specs/SPEC-26-guild-security.md#310-after-the-overload-guard-m392).
- Scope: the sets of security go on in flight, in an instance and in a fight, with at most 1 ms a frame; no part of that work over 1 ms; the light part of the observation goes on after the overload guard; the documents say *0 in a fight, but for security*. With it, an exception to M39.1 that the owner gave on 2026-12-31: every client asks for `gprofile` and `gcat` without a page; the logo stays on request ([SPEC-29 §9.3.1](../specs/SPEC-29-sync-engine.md#931-pages-on-request-m391)).
- Done when: [ ] a revocation leaves in a fight; [ ] the officers' data go on in flight and in an instance; [ ] a test fails if a part of the work of security takes over 1 ms; [ ] a member that opened no page has the guild's profile, and not its logo.
- Tests: `Tests/test_engine_security.lua`, `Tests/test_light_work.lua`, `Tests/test_executor.lua`, `Tests/test_engine_weight.lua`, `Tests/test_engine_instance.lua`; for the two sets `Tests/test_engine_pages.lua` and `Tests/test_discovery.lua`.
- **Never run.** The code and its tests are written; by the owner's word of 2026-12-31 no test ran. The open boxes are what the tests have to show, the limit of 1 ms above all.
- Docs: ADR 0062, SPEC-10 (Q460), SPEC-26, SPEC-28, SPEC-29, the wiki pages *Settings*, *Guild security* and *Troubleshooting*, `CHANGELOG.md`.
- Real client, with one client, on an officer's character:
  1. **An ordinary fight** of a minute or more: does the game stutter? In the fight, `/accord debug`: what the section *Transport* says after `sending`, and the worst step of `engine care`, `engine security` and `engine sign` in *Executor*.
  2. **A fight with a boss**: the same two things. If the client holds the messages back, security sends after the fight, and no code can change that.
  3. **A flight**: block a player or change a label before it, and look at `/accord debug` on the way: the title bar still says that the sync is paused, and there is no error.
  4. **An instance**: the same, and after it the pages fill as before.
  - That the others get it needs two clients: it is proved in the simulator only, once its tests are run.
