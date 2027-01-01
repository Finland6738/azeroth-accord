# 0058. Layers of the code: the rules of a set live in its module, and pages are opened by name

- Status: Accepted (the owner asked for it on 2026-12-27; built in the steps of [M36](../roadmap/M36-code-structure.md)). It does not change [ADR 0057](0057-shared-code-comes-from-azeroth-lib-and-the-kit.md)
- Date: 2026-12-27

## Context

The owner asked whether the project follows design patterns. It does for the most part: about 330 modules, one job each; events between them (`Core/Bus.lua`); classes in the sync engine that are given what they need and tested without the game; one gateway to the game (`Core/Compat.lua`); one kit of widgets.

A reading of the code found where it does not:

- `Data/` names modules of `UI/` in 146 places (66 pairs of file and module). They are of three kinds: open a page, use a text or a pure model that happens to be in `UI/`, tell a view that something changed.
- `Net/Store.lua` holds the rules of all the data sets in one table of about 470 lines, each calling back into the module that owns the set.
- The version of the addon is read in 11 files, each in its own way.
- [SPEC-01 §3](../specs/SPEC-01-platform-architecture.md#3-modules) says that no module calls the game except through `Compat`, and a few do, some with a good reason.

The long functions of the widgets, the event bus, the timers, part of `Compat` and an automatic check of the layers are left out: the kit and `azeroth-lib` bring them (ADR 0057), and work on them here would be done twice.

## Decision

1. **Layers.** `Core` is under `Engine` and `Net`, these are under `Data`, and `Data` is under `UI`. A module names only modules of its own layer or of one below. What goes up goes as an event, or through something the upper layer registered.
2. **The start of the addon and the diagnostics are outside the rule:** `Core/Init.lua`, `Core/Demo.lua`, `Core/Diagnostics.lua` and `Core/DiagLog.lua` exist to put the parts together or to describe them.
3. **What both sides use goes down.** A text, a format or a pure model without frames that `Data/` needs is not in `UI/`.
4. **A page is opened by name.** `UI/` registers how each page opens; `Data/` asks for the name. When nobody registered it, nothing happens, as today when a view is missing.
5. **A data set is defined by the module that owns it**, with one call that gives its rules to the store. `Store.SETS` stays the table the engine and the tests read, with the same content.
6. **The rules of the sets still count for the 12,000 lines of the sync** ([SPEC-29 §7.2](../specs/SPEC-29-sync-engine.md#72-simpler-measured)), wherever they are written. Moving them gives no room.
7. **`Engine/` is not touched**, and neither is the format of the messages or of the saved data. The few names of `Net` and `Data` that `Engine/Live.lua` and `Engine/Calls.lua` use are where the engine is joined to the addon, and stay.

## Alternatives considered

- **Wait for the kit.** It does not cover this code: the views, the data and the protocol stay in this repository.
- **Only events, no opening by name.** An event has no answer, and several callers need to know whether the page opened.
- **Classes for all the modules of `Data/` and `UI/`.** There is one bank and one board in an addon: a table with functions is enough.
- **Leave it.** Nothing is broken for the player, but each new set and each new notice adds one more thread between the layers, and the change to the kit would meet them all.

## Consequences

- Positive: a module of data can be read and tested without the interface; a new set is written in one file, plus its line in `Engine/Sets.lua` and its name in `Store.SET_ORDER`.
- Negative: opening a page goes through one more call, and the rules of the sets are no longer on one screen; [annex A of SPEC-29](../specs/SPEC-29-data-sets.md) stays the list of them all.
- No change for the player is wanted. Not checked in the game until the owner tries the next version.
- Read again on 2027-01-01: neither the library nor the kit brings a check of the layers, and `Net/` and `Core/` still name modules of `Data/` in about 25 places. Both are answered in [M44](../roadmap/M44-structure-after-the-kit.md), after the kit.
