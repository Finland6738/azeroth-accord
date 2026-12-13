# 0020. One version per milestone; v1.0.0 after the last milestone

- Status: Accepted
- Date: 2026-11-20

## Context

The first plan had a test version per milestone up to M4 (`v0.1.0` to `v0.4.0`), a `v0.9.0` beta at the end of M5 and `v1.0.0` at the end of M6. After M6 the owner added milestones M7 to M15. They want every milestone to have its own version, and `v1.0.0` only when the whole plan is done.

## Decision

1. Every milestone N is released as **`v0.N.0`** after its in-game check: `v0.1.0` (M1) … `v0.6.0` (M6) … `v0.15.0` (M15). Minor numbers go past 9 (`v0.10.0`): versions are compared number by number, not as text.
2. Fixes to a released milestone raise only the last number, counting that milestone's fix releases: `v0.6.1`, `v0.6.2`.
3. **`v1.0.0`** is released when every planned milestone, up to M15, is done. Before it, [the release check](../checklists/release.md) is run again over everything.
4. Pre-release suffixes (`-alpha.N`, `-beta.N`, `-rc.N`) stay available for a first look at a version.
5. As before, development sessions create no tags; every tag waits for the owner's in-game check ([RELEASING](../RELEASING.md)).

## Consequences

- M5 is `v0.5.0` (no longer the `v0.9.0` beta), and M6 is `v0.6.0` (no longer `v1.0.0`).
- The checklists, `docs/RELEASING.md`, SPEC-09 §4, the roadmap and the READMEs use this scheme.
- The release workflow already accepts any `vMAJOR.MINOR.PATCH` tag; nothing in it changes.
- The "Unreleased" section of the changelog is promoted to `0.N.0` at each milestone release.

## Update (2026-11-25)

The owner changed points 1 and 5:

- The first release is **`v0.8.0`**, tagged before any in-game check; `v0.1.0` to `v0.7.0` are not tagged. The open checks stay open and what they find is fixed in `v0.8.<F>` releases.
- From M9 on, `v0.N.0` is released after each completed milestone; these milestone tags have the owner's standing approval. Any other tag is asked first, and development steps still create none.
- A release carries no half-finished feature: what a later milestone left in the code is switched off in `AzerothAccord/Core/Features.lua` until that milestone is complete.

## Update (2026-11-26)

The owner added milestone **M16** (guild quests, [M16](../roadmap/M16-quests.md)) after M15. Point 3 now reads "up to M16": M15 is released as `v0.15.0`, M16 as `v0.16.0`, and `v1.0.0` follows M16, whose last step runs the full release check.

## Update (2026-11-27)

The owner added milestone **M17** (professions assistant, [M17](../roadmap/M17-professions.md)) after M16. Point 3 now reads "up to M17": M16 is released as `v0.16.0`, M17 as `v0.17.0`, and `v1.0.0` follows M17, whose last step runs the full release check.

The same day the owner added **M18** (guild group finder like the game's, [M18](../roadmap/M18-group-finder.md)) and moved `v1.0.0` after it: M17 is `v0.17.0`, M18 `v0.18.0`, and M18's last step runs the full release check before `v1.0.0`.

## Update (2026-12-07): sync v2 as M25, `v1.0.0` after M25

The owner approved [SPEC-28](../specs/SPEC-28-sync-v2.md): sync v2 is milestone **M25**, released as `v0.25.0`, and the whole guild must update together (the protocol has no v1 compatibility, [ADR 0046](0046-sync-v2-any-member-transports-vouched-fingerprints.md)). `v1.0.0` now follows M25, because the protocol break must come before v1. M25's last step (M25.8) runs the full release check, and the owner then tags `v1.0.0`.

## Update (2026-11-30): `v1.0.0` after M22

After M18 the owner added M19 (personal), M20 (guild discovery), M21 (guild applications) and M22 (nine interface languages), first planned as `v1.1.0` to `v1.4.0`. On 2026-11-30, after `v0.18.0`, the owner decided: "la v1 la facciamo alla fine dopo tutte le milestone". Point 3 now reads "up to M22":
- M19 is `v0.19.0`, M20 `v0.20.0`, M21 `v0.21.0` and M22 `v0.22.0`.
- M22's last step (M22.7) runs the full release check again over everything, with the full tests and CI green, and the owner then tags `v1.0.0`.
- The traffic limits of the simulator that were red at `v0.18.0` ([M18 checklist](../checklists/M18.md)) must be green by then, by reducing the traffic or by the owner raising a limit.

## Update (2026-12-01): guild security as M21, `v1.0.0` after M23

The owner added **guild security** (an alt and spy detector for officers, [M21](../roadmap/M21-guild-security.md)) right after M20. The milestones after it moved by one, and point 3 now reads "up to M23":
- M21 (guild security) is `v0.21.0`, M22 (guild applications, [M22](../roadmap/M22-guild-applications.md)) `v0.22.0` and M23 (nine interface languages, [M23](../roadmap/M23-languages.md)) `v0.23.0`.
- M23's last step (M23.7) runs the full release check again over everything, with the full tests and CI green, and the owner then tags `v1.0.0`. The rest of the update of 2026-11-30 is unchanged.

## Update (2026-12-13): `v1.0.0` after M31

The new sync engine ([ADR 0048](0048-new-sync-engine-immutable-versions-lists-signed-by-each-writer.md)) adds M26–M31. The owner decided that `v1.0.0` comes after its change-over and the removal of M25 (M31.6). M27–M30 have no release of their own, because the engine stays off and a player sees nothing new; M26 has one, because M26.4 corrects a defect; the change-over is `v0.31.0`.
