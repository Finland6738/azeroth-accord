# 0052. Profession cooldowns are shared with the guild only when the crafter chooses

- Status: Accepted (the design; confirmed by the owner on 2026-12-20, Q326)
- Date: 2026-12-20 (issue #522, review I-27)

## Context

Accord already reads the profession cooldowns of every character of the account (Personal → Timers, [ADR 0032](0032-personal-section-own-file-never-sent-except-item-level.md), PER-01) and keeps them on this computer. Whoever places a craft order for a transmutation does not know whether the crafter can make it now: *"Transmutation ready in 14 h"* next to the crafter's name would tell. That is new shared data, and ADR 0032 decision 4 says that nothing of Personal is sent except the item level.

[ADR 0031](0031-no-player-switches-for-features-and-sharing.md) removed the switches of the sharing that makes a guild view work, and kept as choices what is off by default and personal. The cooldowns are of that kind: the guild loses nothing when a crafter keeps them, and a player may not want the guild to know when they play or what they craft.

## Decision

1. **A choice of the crafter, off until made.** One switch of the Timers page (*Show my cooldowns when guildmates order*), for the whole WoW account, saved in `account.settings.shareCooldowns`. While it is off nothing is written, queued or sent, not even a withdrawal. The choice is not part of a backup that is restored over another account's.
2. **A new set, `cdown`** (number 53, shelf `page`, writer: the account, [SPEC-29 annex A](../specs/SPEC-29-data-sets.md)): one record for each character of the account that is in this guild and has cooldowns, `{ c = text }`, 512 bytes at most, valid 14 days from its writing, written again when it changes (at most every half hour) and after 7 days. A set of a later version: a client of `v0.30.0`, and a client of the first engine, ignore it without harm ([SPEC-29 §9.8](../specs/SPEC-29-sync-engine.md#98-a-set-of-a-later-version-m321)); it has a summary of its own on today's sync.
3. **Only what the order needs.** The recipes that are on cooldown and when each is ready, the end rounded up to five minutes. A recipe whose cooldown ended is written as *ready*, without the time it ended. No name, no zone, no instance and no lockout.
4. **Taking it back removes it.** Turning the switch off writes a withdrawal for each record of the account at once; the guild's addons then show nothing, and the record ends by itself after 14 days even if the withdrawal never reached somebody. A character that leaves the guild loses its record at once (new engine).
5. **Where it is shown.** Only where a crafter is chosen: the *New order* window (the line under the crafter and the crafters' menu) and the lists of *who can craft* in Professions, and only for the recipe the cooldown belongs to. *What I share* lists the row and says whether it is sent.
6. **What it is not.** The record reaches the addon of every member, like every set; the interface shows it only in the places above, but a modified client can read it. The page and the manual say so. It is not a promise: a crafter who uses the cooldown on a computer without Accord is shown as ready until the record is written again.

## Alternatives considered

- **A field in the `accounts` record, which is sent by every member.** No new set and no engine lines, but a client of `v0.30.0` refuses a record with a field it does not know, so every member of the guild would have lost their identity record to the first one who chose. A new set is ignored instead.
- **Asking the crafter, by a whisper or a request in the guild channel, at the moment of the order.** More private (nothing sits in the guild's data) but needs the crafter online, and a new message. Proposed to the owner as the other answer of Q326.
- **Always on, like the item level.** Rejected: the owner's rule is that what a player may not want shared stays a choice ([ADR 0031](0031-no-player-switches-for-features-and-sharing.md) decision 4).
- **One choice for each character.** More controls for little: the account is the unit of every other choice of this kind.

## Consequences

- Positive: a buyer sees when a crafter can make a recipe with a cooldown; nobody shares more than they chose.
- Negative: ten counted lines of the engine (Store.SETS and Engine/Sets.lua) and one more summary field, `cd`, in a guild where somebody shares.
- It supersedes decision 4 of ADR 0032 only for this set; the item level and the equipment on request stay as they were.
