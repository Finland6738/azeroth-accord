# Backlog

Ideas not yet planned, and what stays out of the addon. Every idea of the first backlog now has a milestone ([M7 to M15](README.md)).

## Where the first ideas went

| Idea | Milestone |
|---|---|
| Raid sign-ups and roster | [M10](M10-calendar-raids.md): events and sign-ups on the game calendar, bench and composition, and the guild's season roster, from Accord or from FDCP |
| Attendance | Not in Accord: attendance belongs to the raid or loot addon (FDCP keeps it per boss), [M10](M10-calendar-raids.md#integration-rules-owner-2026-11-24) rule 7 |
| Loot integration | [M11](M11-loot-handbook.md): no loot engine; the handbook describes the guild's system and names its addon (SPEC-10 Q6); the known Forever loot addons are detected and FDCP is read through its API (SPEC-10 Q10) |
| Guild board and extra notes | [M14](M14-board-polls.md) (board, MOTD history) and [M8](M8-officer-tools.md) (extended officer notes) |
| Craft orders | [M13](M13-economy.md) |
| Guild goals | [M13](M13-economy.md) |
| Polls | [M14](M14-board-polls.md) |
| Availability map | [M10](M10-calendar-raids.md) |
| Officer tools | [M8](M8-officer-tools.md) |
| Kudos with a reason | [M14](M14-board-polls.md) |
| Mentors for new members | [M12](M12-recruitment.md) |
| Shopping list | [M13](M13-economy.md) (owner, 2026-11-27) |
| Guild group finder like the game's | [M18](M18-group-finder.md) (owner, 2026-11-27): role slots with level ranges and recommended classes |
| Profession levelling | [M17](M17-professions.md) (owner, 2026-11-27): computed routes, owned/needed, tracker; no external links |
| Guild quests | [M16](M16-quests.md) (owner, 2026-11-26); later, not in M16: objective progress, who already completed a quest, attunement quests, a login digest line for quests in common |

## Not planned

| Idea | Notes |
|---|---|
| Guild auctions run by one officer's client | Replaced on 2026-11-28 by peer-to-peer auctions, done in [M13.10](M13-economy.md) |
| Guild members on the world map, only for who switches it on (seen in OneForAll, 2026-11-28) | It conflicts with "exact positions of players" below: only the owner can change that rule |
| Sharing a settings profile with another member, who confirms it (seen in OneForAll, 2026-11-28) | Small; a candidate after `v1.0.0` |
| Guild Games, such as Death Roll or Tic Tac Toe (seen in OneForAll, 2026-11-28) | Later. Only without stakes: "gambling and gold stakes" stay out |
| The guild bank sent on request: tab times at login, a tab only to who asks (seen in DataStore, 2026-11-28) | To measure against the current sync (SPEC-08) before deciding |
| Mail sent to a guildmate's alt counted as incoming before they open the mailbox (seen in DataStore, 2026-11-28) | Small; after M19 |
| The cost of a craft from its materials' prices, shown in orders and on the board (seen in TradeSkillMaster, 2026-11-28) | After M19 |
| Where to get each missing material: which character, the guild bank, a vendor (seen in TradeSkillMaster, 2026-11-28) | After M19, with M17's data |
| A personal gold ledger per character (seen in TradeSkillMaster, 2026-11-28) | Low priority |

## Out of scope

These stay out ([ADR 0001](../adr/0001-client-only-addon-guild-only-data.md), [SPEC-00 §3](../specs/SPEC-00-vision-scope.md)):
- companion apps, Discord bots and web dashboards (Discord events come in only by pasting their export, [M10.6](M10-calendar-raids.md#m106--raid-helper-events-from-discord));
- data shared with other guilds, including alliances between guilds;
- exact positions of players;
- gambling and gold stakes;
- separate addon packages.
