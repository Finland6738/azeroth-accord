# M36 — The structure of the code

> **Asked by the owner on 2026-12-27:** put in order what `azeroth-lib` and the kit will not touch. No step changes what a player sees, a message or the saved data.

**Goal:** the modules of data do not name the interface, and each data set has its rules in its own module.

Decision: [ADR 0058](../adr/0058-code-layers-rules-of-a-set-in-its-module-pages-opened-by-name.md).

**Exit criterion:** `Data/` and `Net/` name no module of `UI/`; every test file of the touched modules is green with its expectations unchanged; the owner used the next version for an evening with no new error in `/accord debug`.

## What stays out

The widgets and their long functions, the theme, the bus, the timers, the guarded calls and an automatic check of the layers: they come with the kit and `azeroth-lib` ([ADR 0057](../adr/0057-shared-code-comes-from-azeroth-lib-and-the-kit.md)). `Engine/` is not touched.

## Release

No version of its own: the steps went out with `v1.0.2` (2026-12-27). New and moved files need a restart of the game, not a `/reload`. `v1.0.1` stays the version to try first; a fix for it can start from its tag.

## Rules of the steps

1. One step, one session, one pull request, in this order: they write the same files.
2. **Behaviour does not change.** The tests of the touched modules pass before and after. A test changes only where it names a file or a module that moved, and the pull request lists each such change.
3. A module that moves keeps its name on `ns` (`ns.SettingsModel`), so that its users do not change.
4. Only the test files of the touched modules are run, by hand, by file name, two processes at most.

### M36.1 — What both sides use goes down
- Branch: `step/m36-1-shared-down`. Size: medium. Suggested: Sonnet, high.
- Depends on: nothing.
- Scope: one function in `Core/Compat.lua` for the addon's version, used by all the files that read it today; `SettingsModel`, `Provenance` (the functions, not the widget of the same name), `AttendanceModel`, the money text of the bank and the tier text of the officers, where `Data/` can use them; the atlas check of `BuildsShell` and `TalentTree` through `Compat`; SPEC-01 §3 with the layers and the true list of the direct calls to the game that stay, each with its reason (the addon messages and the inflate of the sync, the auction lane, the measures).
- Done when: [x] the version is read in one place; [x] no line of `Data/` names a model, a format or a text of `UI/`; [x] SPEC-01 says what the code does.
- From the game: nothing.
- Done (2026-12-27). Split, not moved whole: `SettingsModel` (the float icon, the Roster columns and the position of the notices stay in `UI/SettingsModel.lua`) and `AttendanceModel` (only the five states went down: the rest names the calendar views). Also moved, because `Data/` used them: the texts of a bank request and of a bank item, the time left, and the day and countdown of a guild event.

### M36.2 — Pages opened by name, views told by events
- Branch: `step/m36-2-pages-by-name`. Size: medium. Suggested: Sonnet, high.
- Depends on: M36.1.
- Scope: a small registry in `Core/` where `UI/` says how a page opens, and `Data/` and `Net/` ask by name with the same arguments and the same answer as today; the notices (`Notify`), the badges and the refresh of the member card as events; the quick actions of the Action Center and the pages found by the global search given by `UI/`.
- Done when: [x] no line of `Data/` or `Net/` names a module of `UI/`; [x] a test opens every registered page from its notice, and a name asked by `Data/` that nobody registers fails it.
- From the game: a click on notices, on rows of the Action Center and on results of the search.
- Done (2026-12-27). The registry is `Core/Pages.lua`: one opener for each name, registered at the end of the file of `UI/` that owns the page; an act of more than one step (a build notice, a line of the digest, `/accord blacklist`) is one opener with arguments. Six events of the Bus replaced the calls to the notices, the badges and the member card, and are delivered also while the overload guard has paused Accord, as the calls were made then too; an error in one of their listeners is now caught by the Bus. `Tests/test_pages.lua` checks the names asked and opens every notice. Not tried in the game.

### M36.3 — Each set in its module
- Branch: `step/m36-3-sets-in-modules`. Size: medium. Suggested: Opus, medium: it is the way into the sync.
- Depends on: M36.2.
- Scope: `Store.Define(set, rules)`; the entries of `Store.SETS` move to the modules that own the sets, with their comments; the guards for a module that is not loaded go where they can no longer happen; annex A of SPEC-29 says where each set is defined; the lines are counted again, the rules included (ADR 0058, point 6).
- Done when: [x] a comparison made before and after gives the same sets, the same fields and the same plain values; [x] the test files of all the sets and the `engine_*` files that use the store are green; [x] the traffic of the simulator is the same for the same seeds; [x] the count is 12,000 or less; [x] no line of `Engine/` changed.
- From the game: nothing alone; the evening of the exit criterion.
- Done (2026-12-27). 52 sets, 358 fields, in 49 modules. The set of the officers' choices of the guild (`guildcfg`, written by five modules) is in `Data/Integrations.lua`, which checks its records; `ocfg` in `Data/Inactivity.lua`, the ballots with the polls, `gblock` with the applications, `seclabel` with `secwatch`. Only the guards for the own module went; a rule that names another module keeps its guard. `Store:SweepLeft` goes through the sets in the order of `Store.SET_ORDER` and no longer in that of `pairs`, which changes with the order of the calls. The names in `Store.SET_ORDER` and the line of `Engine/Sets.lua` are still to be written for a new set, and `tools/check_data_sets.py` says so. Not tried in the game.
