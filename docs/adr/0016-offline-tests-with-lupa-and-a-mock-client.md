# 0016. Offline tests with lupa and a mock client

- Status: Accepted
- Date: 2026-11-18 (the approach of Azeroth Guild Finder, ADR 0019 there)

## Context

The addon runs only inside WoW Forever, which cannot start in continuous integration, and the owner cannot test in the client for every step. Most of the logic (accounts, sync, likes ledger, social index, bank snapshots, request workflow) does not depend on graphics.

## Decision

1. **Runner** `Tests/run_tests.py` with `lupa.lua51` (pinned `lupa==2.8`, Lua 5.1 like the client): it loads the real embedded libraries and the addon files in TOC order, each with the addon name and a private namespace table, like the client.
2. **Mock client** in `Tests/mock/`, one area per file (frames and events, timers and a controllable clock, `C_ChatInfo` addon messages with lockdown, guild roster and `C_Club` members, group roster, trade skills, guild bank), each file citing the dump entries it imitates.
3. **`/reload` simulation** that serializes and restores the SavedVariables declared in the TOC.
4. **Network simulator** `Tests/sim/`: N complete clients in one Lua state, with latency, loss and restrictions, to prove that sync, the likes ledger and the request workflow converge.
5. Every step adds tests for what it builds. The harness starts as a copy of Azeroth Guild Finder's ([ADR 0018](0018-reuse-azeroth-guild-finder-foundations.md)).

## Consequences

- Positive: fast tests in CI; the protocol is proven with many clients.
- Negative: a green test shows that the code agrees with our assumptions about the client, not that the client agrees: the M0 results and the in-game check of each milestone stay necessary.

## Note (the general part is the kit's, M43.3, 2027-01-02)

Point 2 changes in part. Frames, fonts, clock, timers, events and encoding are imitated by the mock client of `azeroth-kit` ([ADR 0067](0067-the-kit-enters-fetched-not-loaded-and-not-shipped.md)): each answer of it comes from a list of facts, most of them seen in the game, and a name the client has and the mock does not is an error, not `nil`. Our files in `Tests/mock/` are loaded after it: the guild, the bank, the roster, the professions, the calendar. `00_kit.lua` and `20_kit_widgets.lua` join the two.

Our old general part is in `Tests/mock/general/`, only for the tests that `Tests/old_client.json` names, each with its reason. A name there that fits no test makes the run fail. M43.4 moved the tests that read inside widgets: they ask `Mock.Look` and the methods the game has. The folder goes when the list is empty, and that waits for the tests that were never run on the kit's client, which take hours ([M43](../roadmap/M43-the-kit.md#m434--the-mock-client-tests-that-read-inside-widgets)).

## Note (speed)

Hot paths of the mock are kept cheap, because the simulator runs thousands of client ticks: the `bit` library of the mock does its bit operations in Python through the runner (`bitop`), `GetGuildRosterInfo` indexes the roster instead of rebuilding it, and the OnUpdate tick walks only the frames that have an OnUpdate script. A full run is about two minutes on a slow Windows machine and about one minute on CI.
