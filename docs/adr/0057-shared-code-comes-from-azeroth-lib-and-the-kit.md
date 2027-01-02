# 0057. Shared code comes from azeroth-lib and the kit, embedded in the package

- Status: Accepted (the owner's decision; the first module adopted is *Comm*, in M38.2, then *Jobs*, in M38.5; which modules, and in which order: [ADR 0061](0061-comm-then-jobs-of-azeroth-lib.md); the kit is fetched since M43.1 and not loaded yet: [ADR 0067](0067-the-kit-enters-fetched-not-loaded-and-not-shipped.md)). Amends points 2 and 3 of [ADR 0018](0018-reuse-azeroth-guild-finder-foundations.md) and point 2 of [ADR 0021](0021-interface-follows-the-ecosystem-style-of-fdcp.md)
- Date: 2026-12-26

## Context

ADR 0018 (foundations from Azeroth Guild Finder) and ADR 0021 (interface from FDCP) chose copies and no shared library, so that the addons could be installed together and evolve separately. Both named the cost: duplicated code to keep in step by hand.

On 2026-12-26 the owner's six addons were compared. The copies have drifted apart, and fixes made in one did not reach the others. The owner wants a change to be made once, in a shared place. The earlier objections were against a shared addon that players install, or against one addon depending on another. Neither is needed: shared code can travel inside the package, as Ace3 already does here.

## Decision

1. **Shared code comes from two repositories** ([azeroth-lib ADR 0003](https://github.com/Finland6738/azeroth-lib/blob/main/docs/adr/0003-one-library-for-everybody-one-kit-for-the-owners-addons.md)):
   - **`azeroth-lib`** (MIT), generic modules that run in the game, each a LibStub library: events, long messages, and in time timers, guarded calls, the player's identity, saved variables, long work and the error report;
   - **the kit** ([`azeroth-kit`](https://github.com/Finland6738/azeroth-kit), GPL-3.0), the interface of the family (theme engine, common themes, motion, widgets, media) and the development tools (mock client, checks, release scripts, workflows). Its interface files are embedded and run in this addon's own namespace, so another addon never changes the look of this one.
2. **The addon stays independent.** Both are embedded at a fixed tag. The player installs nothing more, there is no load order between addons, and no addon comes to need another one because of them.
3. **Our own code stays until its replacement is ready:** the module or the kit part is released, the tests of this addon pass with it, and one pull request makes the change. Only what the addon uses is embedded.
4. **Until then the copies are valid.** A fix found in one copy is carried to the others by hand, and to the shared module when there is one. No new code is copied from another addon when the library or the kit already has it.
5. **What stays here:** the guild protocol and its data, the views, the Accord theme, the settings, and the wrappers of client functions that only Accord uses.

## Alternatives considered

- **Go on with copies.** No work now, and every fix must be repeated in each addon, or is lost.
- **A library addon that players install.** Still rejected, for the reason given before: one more thing to install and update.
- **The interface as a LibStub library.** The newest copy would serve every addon, so a release of one would restyle the others.

## Consequences

- Positive: a fix is written and tested once, and the addons stop drifting apart.
- Negative: this addon must raise its tag and be released to receive a fix, and moving to the shared code is work spread over many steps.
- For `azeroth-lib` the newest copy embedded by any addon is the one that runs in the game, so its released functions must keep working.
- Moved until now: the long messages, to *Comm* of `azeroth-lib` (M38.2, 2026-12-28); the background work, to *Jobs* (M38.5, 2026-12-29). Not verified in the game.
- The kit is in the repository at `v1.0.0` since M43.1 (2027-01-01), fetched and checked; the game does not load it. What it will replace is planned in [M43](../roadmap/M43-the-kit.md). Point 5 changes there in one thing: the Accord theme gives way to *Comet* of the kit, by the owner's decision written in the kit's ADR 0002. The tag was raised to `v1.1.0`, then to `v1.2.0`, on 2027-01-02; nothing else changed.
