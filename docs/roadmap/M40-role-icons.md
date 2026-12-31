# M40 — Role icons from the talents

> **Asked by the owner; rules approved on 2026-12-31.** M40.1 is written. **Nothing of it was tried in the game**, the second set of talents above all.

**Goal:** the icon before a member's name says what the character's talents say, in every language, and nobody has to write it in the public note.

**Exit criterion:** the [checklist](../checklists/M40.md) was done in the game with no open defect.

## The steps

- [x] **M40.1 — The icon from the talents.** The rules ([SPEC-05 §1.2](../specs/SPEC-05-roster-alts-contacts.md#12-the-role-icons-m401), [ADR 0063](../adr/0063-role-icon-from-the-talents.md)) in `Data/RoleIcons.lua`; both sets of talents read by `Data/TalentShape.lua`; the field `ri` in the own `accounts` record; one or two icons in the Roster and on the member card, with the role in words; the reading of the public note removed; the icons `wand_stars` and `bow`; texts in 25 languages.
- [ ] **The checks in the game** (the owner): the [checklist](../checklists/M40.md), and with it the answer to Q461.

## What does not change

- The roles that a player or an officer **chooses**: sign-ups, line-ups, group finder, season, recruitment.
- The Role filter has the same three choices. Wand, bow and swords are damage.
- The sync: no new data set and no new message. Older versions keep accepting the record and do not show the icons.
