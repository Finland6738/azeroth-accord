# 0032. Personal section: the account's characters in their own file, never sent except the item level

- Status: Accepted
- Date: 2026-11-30 (M19.1; owner's decisions of 2026-11-28)

## Context

M19 adds a **Personal** destination where a player sees all the characters of their WoW account, on every realm and both factions, in the guild or not: gold, levels, professions, bags, banks, mail, cooldowns, lockouts, reputations, currencies and quests ([docs/roadmap/M19-personal.md](../roadmap/M19-personal.md), [SPEC-23](../specs/SPEC-23-personal.md)). Addons such as Altoholic, DataStore, BagSync and SavedInstances do this, but they are "all rights reserved" and Accord never goes through other addons ([SPEC-19](../specs/SPEC-19-community.md) COM-09): the owner wants them as inspiration only.

An addon sees only the logged-in character, so the data is gathered while each character plays and kept until it logs in again. Until M19, Accord kept what it knew of the account's characters in `AzerothAccordDB`: the account's list (`chars[realm][guid]`, shared with the guild through the `accounts` record) and the M13.4 inventory (`inventory[realm][guid]`, local).

Two facts of WoW Forever shape the keys: characters have a surname and no realm, and `GetPlayerInfoByGUID` gives the first name without the surname.

## Decision

1. **A registry keyed by GUID** (`Data/Characters.lua`): one entry per character with realm, faction, class, race, level, guild or none and last seen, written only by the character itself at login, level-up, change of guild and logout. Never keyed by name.
2. **Parts with their own time.** Each Personal module keeps its part per GUID with its own `at`, in the registry or in its own table, and registers what it reads and shows; the view shows the age of every part.
3. **Its own SavedVariables file**, `AzerothAccordPersonalDB` (Config scope `personal`, same schema rules as the other two, [ADR 0011](0011-embedded-ace3-savedvariables-and-schema-versions.md)). It is not in the personal backup or the exports (since 2026-12-03 the backup carries its to-do list and blacklist, [ADR 0036 amendment](0036-personal-extra-blacklist-and-histories-stay-on-this-computer.md)), and *Delete guild data* leaves it. The M13.4 inventory moves there in M19.3.
4. **Nothing is sent**, except the average item level in the character's own `accounts` record (field `il`, always on) and a guildmate's full equipment on request, only after that player accepts each time.
5. **Hide and delete.** Hiding a character, a guild or a realm is local. Deleting a character removes it from the registry, from every module's part and from the account's list the guild sees; never the logged-in character.
6. **A switch**, `personal`, off until M19.7 (the rule of the switches, `Core/Features.lua`).

## Alternatives considered

- **Keep everything in `AzerothAccordDB`.** One file fewer, but the personal data of many characters would grow the file that holds every guild's data, and a reset or a backup of one would carry the other.
- **Key by name.** Names change, and on Forever a name read by GUID has no surname: the account's list lost the surnames that way until M19.1.
- **Read DataStore or Altoholic when they are installed.** Against the owner's rule and their licences.
- **Share more with the guild** (gold, professions of characters outside the guild). The owner kept everything local except the item level.

## Consequences

- Positive: one place for the account's characters; the guild data stays as small as before; nothing new travels except a few bytes of `il`.
- Negative: a third SavedVariables line in the TOC; every character must log in once with Accord on, and open its bank, mailbox and profession windows once, before its parts show.
- The two fixes that came with M19.1 apply at once: the bank is read again after it loads, when a tab changes and at the close; a name read by GUID is a rename only when its first name differs.
