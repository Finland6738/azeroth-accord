# 0034. Builds destination: talent builds stay in their set, gear, stats and guides in one new set delivered like the handbook

- Status: Accepted
- Date: 2026-11-30 (M18.7; owner's decisions of 2026-11-30)

## Context

The owner asked for a **Builds** destination in the navigation rail ([docs/roadmap/M18-builds.md](../roadmap/M18-builds.md), [SPEC-24](../specs/SPEC-24-builds.md)). For every class, spec and content (Raid, PvP, Questing) the officers publish:
- a talent build drawn like the game's talent window;
- a recommended gear set;
- a stat priority;
- guides written in Accord.

Members read them, copy the talent code and see which recommended items they already own. An officer can also import a link of Wowhead's talent calculator for WoW Forever.

The guild builds of M15 ([ADR 0030](0030-community-opt-in-sets-with-own-summaries-builds-as-shared-codes.md), [SPEC-19 §8](../specs/SPEC-19-community.md#8-le-build-di-gilda-m156m157)) are already on released clients `v0.15`–`v0.18`:
- the `builds` set with its own summary `bd`;
- Accord's code `ACB1`;
- a validation that rejects any field or context it does not know.

The `BHELLO` of 1000 authors measures about 650 B against its 660 B limit since the pinned addons ([ADR 0033](0033-pinned-addons-one-officer-record-requests-by-hand.md)).

## Decision

1. **A tenth destination**, *Builds* (`build`), after Community and before Personal, with five pages: Builds, Talent trees, Equipment, Stats and Guides. A class list sits on the left of every page, with content and spec chips on top. The builds page leaves Community while the new switch `buildkit` is on. While the switch is off, the M15 page stays exactly as it is.
2. **Talent builds stay records of the `builds` set**, with the same fields, code and rules, so older clients keep receiving them.
   - The *Dungeon* context gets no new builds. The old ones stay readable under a chip that shows only while they exist.
   - The level of a Questing build is not stored: it is the points spent plus 9.
3. **Gear sets, stat priorities and guides go into one new set, `buildkit`**, with a summary kind of its own (`bk`, `bkb`, author key `"[" .. GUID`).
   - It is one set, not three, because each summary adds a field to the `BHELLO`. The `BHELLO` limit goes from 660 B to 720 B, still three AceComm pieces.
   - A gear set and a stat priority have fixed ids per class, spec and content, so two officers never leave two of them.
   - Records hold item IDs and stat keys only.
   - Guides use the handbook's text format with no links.
4. **The new set is delivered like the handbook from the start.** Peers never push it by whisper: whoever is behind asks, and the answer goes once on `GUILD`. Its worst case (about 150 KB on the wire) is twice the builds measured in M15.6.
   - *Amended in M18.12* ([SPEC-24 §7.7](../specs/SPEC-24-builds.md), SPEC-10 Q123, proposal applied while the owner answers): guides are in no summary. A player who opens the Guides page asks an officer online by whisper, and the officer answers to that player only with the guides it lacks; a guide saved still goes once on `GUILD`. With guides in the waves the typical first exchange went over the caps of SPEC-09 §7. The alternative left to the owner is to keep them in the waves and raise the caps.
5. **Everything shown comes from the client at run time**: talent icons and tooltips, the trees' background art, class and spec icons, item names, qualities, icons and tooltips, slot and stat names. None of it is shipped or sent, so it follows the client's language.
6. **"You have it" stays on this computer.** It comes from the M13.4 inventory and a new local part with the worn items, IDs only.
7. **`C_ClassTalents.InitializeViewLoadout` is allowed to draw other classes' trees.** It is called only for another class, out of combat, once per class per session and never with the game's talent window open. Every other talent call stays forbidden, `ViewLoadout` included, and so does every call that equips or moves an item. M18.14 checks in the game that nothing of the character changes.
8. **A Wowhead talent-calculator link is read once and then dropped.** Accord reads the class and the ranks from it, checks them against the client's tree shape and turns them into an `ACB1` code. The link is never stored, shown or opened. Its format is inferred from example links whose builds the owner checks on the site.

## Alternatives considered

- **New record kinds inside the `builds` set.** Older clients reject unknown ids and fields, and their `bd` summary would differ from newer clients' summary forever.
- **Three new sets, each with its summary.** This is the cleanest split, but it adds three `BHELLO` fields to a message already at its limit.
- **Push the new set by whisper like the builds.** This is simple, but the worst case breaks the first-exchange caps of SPEC-09 §7.
- **Store the Wowhead link next to the build.** It is against the owner's rule that nothing in the addon points to a website, and the build would depend on the site.
- **Keep the view loadout forbidden.** Other classes' trees would then depend on `C_Traits` answering with the character's own configuration, which M15 could not confirm (R29).

## Consequences

- Positive:
  - one place for everything a class needs;
  - released clients keep seeing the talent builds;
  - the new data costs one small summary and travels once per wave on `GUILD`;
  - nothing of what a player owns leaves the computer.
- Negative:
  - a tenth icon in the rail;
  - a `BHELLO` limit raised to 720 B;
  - four new icons in the atlas, so the game must be restarted;
  - the Wowhead import depends on an undocumented format (R45);
  - the view loadout is a new call to watch in the game (R46).
- Supersedes nothing. ADR 0030 stays for the M15 builds; point 7 changes the list of forbidden calls of SPEC-19 §8.6.
