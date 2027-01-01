# M44 — The structure of the code, after the library and the kit

> **Asked by the owner on 2027-01-01.** Planned, not started: the owner opens it. **It starts after both:** the code of `azeroth-lib` ([M38](M38-azeroth-lib.md), written) and the whole of `azeroth-kit` ([M43](M43-the-kit.md), its last step included). Before that, part of this work would be done twice.

**Goal:** the code that stays ours is in parts of one job each, each part uses only what is under it, and a check says so when it is no longer true. Patterns are used where they answer a problem that is named here, not for their own sake.

**Exit criterion:** the check of the layers passes with a written list of exceptions; no file named below holds more than one job; the owner decided about the modules loaded on demand; the addon does what it did before.

**Its place in the order:** after M43.15 and before the whole test suite, so that the suite and the session in the game look at the finished code once ([the order](M38-azeroth-lib.md#the-steps)).

## Where the code stands

[M36](M36-code-structure.md) put the layers in order and gave each data set to its module ([ADR 0058](../adr/0058-code-layers-rules-of-a-set-in-its-module-pages-opened-by-name.md)). Read again on 2027-01-01 at c8eeb1a4, by a script that looks at the text of the code (about 8,700 functions in 363 files, comments and languages left out). **Each step counts again before it starts:** the kit will have changed these numbers.

| What | Today | Answer |
|---|---|---|
| Nothing checks the layers. ADR 0058 left that to the library and the kit, and neither has such a check | – | M44.1 |
| Names of a higher layer, the files of ADR 0058 point 2 left out | `Net` names `Data` in 22 places (`Discovery`, `Store`, `AppDelivery`); `Core` names `Data` in 3 (`Role`, `Config`) and a widget in 1 (`Dates`); `Engine` names `Data` in 5, on purpose (ADR 0058, point 7) | M44.2 |
| One file with every call to the game | `Core/Compat.lua`: 2,859 lines of code, 186 KB | M44.3 |
| Modules of data with more than one job | `Data/Groups.lua` 1,559 lines, `Data/SecurityScore.lua` 1,221, `Data/Accounts.lua` 897 with a function of 192 (`Accounts:Rebuild`) | M44.4 |
| Pages that hold data, drawing and actions together | `UI/ProfileEditor.lua` 1,469 lines, `UI/Shell.lua` 1,457, `UI/GroupsCreate.lua` 1,062 with a function of 285 (`buildBlocks`), `UI/GuildPage.lua` 1,034, `UI/Levelling.lua` 1,011 | M44.5 |
| Every page is loaded at the login | about 2.4 MB of compiled code in pages that can be a part of their own ([#1021](https://github.com/Finland6738/azeroth-accord/issues/1021)) | M44.6 |

What is **not** a problem: 19 functions of ours are over 100 lines, and the two longest are the made-up guild of the demo mode and the arithmetic of the signatures. They stay. The long functions of the widgets leave with the kit.

## The patterns, and where each one is used

Most are in the code already. M44.7 writes this table into [SPEC-01](../specs/SPEC-01-platform-architecture.md) with an example from the code for each.

| Problem | Pattern | In Accord |
|---|---|---|
| The game's functions change, or answer secret values | Gateway (one door) | `Core/Compat.lua`; in parts by subject with M44.3, still one door |
| Something happened and several parts want to know | Observer (events) | `Core/Bus.lua` |
| A lower part needs an act of a higher one | Registry, filled by the higher part | `Core/Pages.lua`; the same form for M44.2 |
| A set of data has its own rules | One owner for each set | `Store.Define` in the module of the set |
| A page is hard to test because it draws and decides | Model and view apart | the `…Model.lua` files; completed with M44.5 |
| The parts of the engine must run without the game | What a part needs is given to it | `Engine/` |
| Something happens step by step, with waits and refusals | A table of states | requests, groups, auctions, where the code has it today; where it is hidden in conditions, M44.4 writes it out |

**Not wanted:** classes for things of which there is one (a table with functions is enough, ADR 0058), a container that builds every part, a layer that only passes calls on, and a pattern that adds code without taking a problem away.

## The steps

| Step | What | Model, effort |
|---|---|---|
| M44.1 | A check of the layers | Sonnet, high |
| M44.2 | No name goes up | Opus, high |
| M44.3 | *Compat* in parts, one door | Sonnet, high |
| M44.4 | The large modules of data | Opus, high |
| M44.5 | The large pages and the shell | Sonnet, high |
| M44.6 | Modules loaded on demand: the measure and the choice | Opus, high |
| M44.7 | The rules, written for who adds code | Sonnet, medium |

## Rules of the steps

1. One step, one session, one pull request. A step that is too large is cut by file or by page.
2. **The player sees no change.** No text, no message, no saved data, no order of a page changes. What a step finds wrong becomes an issue.
3. **`Engine/` is not touched**, nor the format of the messages. The lines of the sync stay at 12,000 or less ([SPEC-29 §7.2](../specs/SPEC-29-sync-engine.md#72-simpler-measured)), counted after each step that writes in `Net/` or in the rules of a set.
4. A part that moves keeps its name on `ns`, so that who uses it does not change.
5. The tests of the files touched pass before and after with the same expectations. A test changes only where it names a file that moved, and the pull request lists each one.
6. Code is moved first and changed after, in separate commits while the step is written, so that the reader can tell the two.
7. A new file is listed in the TOC in the order of its layer. New files need a restart of the game, not a `/reload`.

### M44.1 — A check of the layers
*Planned, not started: the owner opens it.*
- Branch: `step/m44-1-layers-check`. Depends on: M38, M43.15.
- Scope: a check beside `tools/check_addon.py`: who names whom, by the layers of ADR 0058, and a function of the game called outside `Compat`. What breaks the rule today goes in a list with its reason; the list can only become shorter.
- Done when: [ ] a name that goes up, added on purpose, fails the check, and a self-test shows it; [ ] each exception has a reason; [ ] the check runs in under ten seconds and with the other local checks.
- Tests: the self-test. Docs: CONTRIBUTING, SPEC-01 §3. Real client: nothing.

### M44.2 — No name goes up
*Planned, not started: the owner opens it.*
- Branch: `step/m44-2-no-name-up`. Depends on: M44.1.
- Scope: the places where `Net` and `Core` name `Data` or `UI`. What is asked is registered by the part that knows it, as with the pages; what is told is an event. The three files of `Net/` carry discovery, the store and the applications: each is done by itself.
- Done when: [ ] the list of exceptions holds only what ADR 0058 wants to stay; [ ] the messages sent in the tests are the same, byte by byte; [ ] the lines of the sync are 12,000 or less.
- Tests: `test_discovery`, `test_legacy`, the files of the applications, the accounts and the store. Docs: ADR 0058, SPEC-01. Real client: a guild found from a character without a guild, an application sent and answered.

### M44.3 — *Compat* in parts, one door
*Planned, not started: the owner opens it.*
- Branch: `step/m44-3-compat-parts`. Depends on: M44.1.
- Scope: one file for each subject (guild, units, items, professions, bank, calendar, chat…) in `Core/Compat/`. `ns.Compat` stays the only name, with the same functions. What the library's *Client* already does is looked at again, and taken only if it gives the same answer.
- Done when: [ ] the list of the functions of `ns.Compat` is the same before and after; [ ] no part names another but the common one; [ ] secret values are met in one place.
- Tests: `test_compat` and one file for each subject. Docs: SPEC-01 §3. Real client: `/accord probe` gives the same answers.

### M44.4 — The large modules of data
*Planned, not started: the owner opens it.*
- Branch: `step/m44-4-data-modules`. Depends on: M44.2.
- Scope: `Groups`, `SecurityScore`, `Accounts`, in this order, one pull request each. Each is cut by job (the records, the rules, the sending, the notices), and a life with states gets its table of states. Cut where a job ends, not at a number of lines.
- Done when: [ ] each new file says its one job in its first lines; [ ] the same saved file gives the same result, compared before and after; [ ] the score of a made-up member is the same number.
- Tests: the files of the groups, of security, of the accounts. Docs: SPEC-01, the spec of each. Real client: a group opened and joined, the page *Security*, the characters of an account.

### M44.5 — The large pages and the shell
*Planned, not started: the owner opens it.*
- Branch: `step/m44-5-pages`. Depends on: M44.2, M43.15.
- Scope: first `Shell.lua`, in the window, the navigation and the list of the pages; then `ProfileEditor`, `GroupsCreate`, `GuildPage`, `Levelling`, one pull request each: what to show in a model without frames, how to draw it in the view. Here the widgets are the kit's already.
- Done when: [ ] each model is tested without the interface; [ ] the previews of each page are the same before and after.
- Tests: `test_ui_shell`, the views changed. Docs: SPEC-04. Real client: each page opened once, its form filled in.

### M44.6 — Modules loaded on demand: the measure and the choice
*Planned, not started: the owner opens it.*
- Branch: `docs/m44-6-modules`. Depends on: M44.5.
- Issue: [#1021](https://github.com/Finland6738/azeroth-accord/issues/1021). **Decided by the owner (2027-01-01):** a player may untick an entry of the menu in the game's list of addons, and only its pages disappear: its data are still collected and passed on.
- Scope: the measure, and no code of the addon: how much of the memory is code and how much is data, read in the game; what one language and one entry of the menu give back, on the code as it is then. With pages by rank ([M42](M42-pages-by-rank.md)), if that is built, one list of the pages serves both.
- Done when: [ ] the numbers are in the issue; [ ] the owner answered [Q480](../specs/SPEC-10-risks-open-questions.md): languages only, languages and entries, or nothing; [ ] the answer is an ADR, and a yes has its own steps after this one, before the whole suite.
- Real client: the line *Memory* of `/accord debug`, before and after `/accord debug gc`. It needs an installation, with the owner's yes.

### M44.7 — The rules, written for who adds code
*Planned, not started: the owner opens it.*
- Branch: `docs/m44-7-rules`. Depends on: the steps above.
- Scope: in SPEC-01 the layers, the table of the patterns with an example from the code for each, and *where does my code go* for the four usual cases: a new page, a new data set, a new call to the game, a new notice. ADR 0058 brought up to date. The numbers of the first table counted again beside the old ones.
- Done when: [ ] each rule that a check can hold is held by one; [ ] the numbers before and after are written here.
- Real client: nothing.

## What is not in it

- The sync engine, the protocol, the saved data.
- New features. They come after this milestone: the guild's *Info* section ([#997](https://github.com/Finland6738/azeroth-accord/issues/997)) and the personal one ([#1009](https://github.com/Finland6738/azeroth-accord/issues/1009)) first.
- Speed. What is slow is measured and repaired by itself.
