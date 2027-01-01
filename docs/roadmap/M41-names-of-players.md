# M41 — The names of players

> **M41.1 and M41.2 are written; nothing of them was tried in the game.**

**Goal:** on WoW Forever a character is `Name Surname`. Accord knows a player by any form of the name that comes in, and shows `Name Surname` everywhere, with no realm.

**Exit criterion:** the [checklist](../checklists/M41.md) was done in the game with no open defect, and the saved names have one form.

## The steps

- [x] **M41.1 — Read every form, show the whole name.** One reader in `Core/Compat.lua` ([SPEC-11 §6.6](../specs/SPEC-11-data-trust.md#66-names-with-a-space), [ADR 0064](../adr/0064-one-reader-for-the-names-without-realms.md)) for `Anna Bell`, `Anna-Bell`, `Anna Bell-Forever` and `Anna-Bell-Forever`; used at the edge of FDCP and wherever a name looks for a member; the whole name on the screen, in the recruitment text and in the exports; no realm `Forever`. No saved data and nothing that is sent, hashed or signed changes.
- [x] **M41.2 — The saved files.** One form of the name, `Name-Surname-Forever`, in the ten saved tables where it is one text and in the four that have the realm beside it (Q464), with the rule of the shared library `azeroth-lib` (since its `v0.7.0`; `v1.0.0` is embedded) ([ADR 0065](../adr/0065-names-in-the-saved-files.md), [SPEC-11 §6.6](../specs/SPEC-11-data-trust.md#66-names-with-a-space)). What is there is converted after the login, out of fights and instances, and the old names stay in a copy for 30 days.
- [ ] **The checks in the game** (the owner): the [checklist](../checklists/M41.md), with one client and one character, and with it the answer to Q463.

## What does not change in M41.1

- Clients with realms: every name is read and shown as before. So is every name until the player is in the world, because a realm may still come.
- The keys inside signed ids (`Applications.FormKey`, `Blacklist.NameKey`), for every form that they understood before.
- What is published: accounts, bank, requests, timeline, quiz, notes, applications, blocks, kudos.
- `Net/Transport.lua` and the engine: they had their own rule for the senders of Accord's messages, and keep it.

## What does not change in M41.2

- Clients with realms: nothing is converted, and names are saved as before.
- Everything that is sent, signed, hashed or part of an id, also what waits to be sent (the outboxes, the events of the timeline that wait, the applications), and the commands for the chat (`/gpromote Anna Bell`).
- Sentences already written for the screen: the notices.
- The names of Discord, and the number of the schema: `v1.0.4` can still use the files.
