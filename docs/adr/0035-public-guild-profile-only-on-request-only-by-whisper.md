# 0035. Public guild profile: only the public tabs leave the guild, only on request, only by whisper

- Status: Accepted (point 4 amended by [ADR 0038](0038-guild-applications-through-a-discovered-member-to-the-officers.md): `GAPPLY` is also accepted from outside the roster; point 3 amended by [ADR 0044](0044-realm-guild-catalogue-by-proximity-no-channel.md): for guilds that opt in, a guildless player's client asks on its own when it meets a member; still no channel)
- Date: 2026-12-01 (M20.1; owner's decisions of 2026-11-30)

## Context

Until M19, every piece of Accord's data stays inside the guild ([ADR 0001](0001-client-only-addon-guild-only-data.md)): records travel on `GUILD` and `OFFICER` and by addon whisper between guildmates, and a message from a sender outside the roster is dropped.

M20 lets a player **without a guild** discover a guild from one of its members: they right-click that player and see the guild's **public profile**, chosen by the GM and officers ([docs/roadmap/M20-guild-discovery.md](../roadmap/M20-guild-discovery.md), [SPEC-25](../specs/SPEC-25-guild-discovery.md)). That data has to leave the guild.

The owner's earlier addon, Azeroth Guild Finder (same owner, GPL-3.0, [ADR 0018](0018-reuse-azeroth-guild-finder-foundations.md)), spread every guild's listing through a hidden public channel and a shared catalog. OneForAll's public channel was refused by the server and then switched off once many players joined. The owner does not want a channel or a catalog.

## Decision

1. **ADR 0001 stays** for everything Accord has. Roster, notes, accounts, contacts, professions, likes, co-play, bank, events, handbook, quests, groups, builds and every other set stay inside the guild.
2. **Only the public tabs leave the guild.** A new set `gprofile` holds one record per guild, written only by the GM and officers and synced only inside the guild. Each part (identity, about, activity, recruitment, requirements, contact, member statistics) has its own officer switch, and the profile as a whole is off until an officer publishes it. An answer is built by copying the switched-on parts from a closed list of fields, never by removing fields from the record. It carries no member names and nothing of any other set.
3. **Only on request.** The profile is sent only as the answer to a `GPROF` request. There is no public channel, no catalog, no periodic message and no forwarding to anyone else.
4. **Only by whisper.** Request and answer are addon whispers between the two clients: the player asking and the member asked. Only that member answers, with rate limits on both sides. `GPROF` is the only message type accepted from a sender outside the roster, and an answer that was not asked for is dropped.
5. **What is discovered stays on that computer.** The guilds a player discovered are kept in their personal file (`AzerothAccordPersonalDB`) and are never sent.
6. **Behind a switch**, `discovery`, off until M20.6.

## Alternatives considered

- **Guild Finder's hidden channel and catalog.** Every guild visible at once, but it is a public channel, which the owner refused, and the server may refuse or throttle it as it did for OneForAll.
- **Forwarding the request to an online officer.** The player asking only knows the name they clicked, and forwarding would carry that player's name into the guild. The member asked answers alone, from the copy that the guild's sync already gave them.
- **Sending the whole guild data on request.** That would break ADR 0001, so only a closed list of public fields can be sent.
- **No profile, only what the game gives** (guild name and member count). That leaves nothing for the officers to say. The game's data is still shown when no answer comes.

## Consequences

- Positive: guild-less players find guilds in game, and each guild decides what is public. Nothing is sent without a request, and the private data model does not change.
- Negative: a guild can be discovered only from an online member running Accord, so no answer does not prove that the guild has no Accord. The player asking cannot check that the profile was written by an officer: they see what the asked member's client says. The guild name is checked against the game when a unit is available.
- The right-click entry depends on `Menu.ModifyMenu`, which is not in the API dump of WoW Forever. It is verified in game, and the fallbacks are `/accord guild <name>` and a button while a player is targeted ([SPEC-10 R47](../specs/SPEC-10-risks-open-questions.md)).
