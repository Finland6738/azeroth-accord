# 0043. An opt-in realm guild catalogue: officers announce a summary on a hidden channel (amends 0035)

- Status: Superseded by [ADR 0044](0044-realm-guild-catalogue-by-proximity-no-channel.md) the same day (the owner's answers: no channel, no announcements, the catalogue grows by proximity)
- Date: 2026-12-04 (M24.1, issue #530; the owner decided on 2026-12-04 to build it before v1.0.0)
- Amends: [ADR 0035](0035-public-guild-profile-only-on-request-only-by-whisper.md), point 3 ("no public channel, no catalog, no periodic message")

## Context

[ADR 0035](0035-public-guild-profile-only-on-request-only-by-whisper.md) lets a player without a guild see a guild's public profile only by right-clicking one of its members (*Discover guild*). It rejected the hidden channel and catalogue of Azeroth Guild Finder ([ADR 0018](0018-reuse-azeroth-guild-finder-foundations.md)): the owner did not want a public channel, and OneForAll's public channel was refused by the server and then shut once many players used it.

With that rule a guildless player only finds guilds whose members they already met. Issue #530 asked whether guilds that **choose** it could be listed for every guildless player of the realm, like Guild Finder's *Find a Guild*. On 2026-12-04 the owner decided to build it before v1.0.0. The design is in [SPEC-25 §16](../specs/SPEC-25-guild-discovery.md#16-il-catalogo-delle-gilde-del-reame-m24).

## Decision

1. **Opt-in by the officers.** A guild is in the catalogue only while an officer switch, *List in the realm catalogue*, is on and the public profile is published. The switch is off by default and lives in a new set `gcat` (one record, written by the Guild Master and officers, synced only inside the guild).
2. **Only a summary.** An announcement carries a closed list of fields from the profile's switched-on parts: subtitle, emblem, languages, commitment, activities, days and hours, recruitment and wanted classes, new-player friendly, minimum level and item level, and member counts when the Members part is on. Never the description, the requirements note, Discord, raids, activity numbers, the custom logo, any member name or any other set.
3. **A hidden permanent channel per realm and faction** (`AzAccordGuildsA`, `AzAccordGuildsH`), joined, hidden and moved the way Guild Finder's `Net/Channel.lua` did. Only two kinds of characters join: the Guild Master and officers of a listed guild, and characters without a guild. Members do not join.
4. **Officers announce, guildless players listen.** One announcement per guild about every hour, with suppression between the officers online; one more after a change; at most one every 30 minutes in answer to a guildless player's empty `ask`. One new message type, `GCAT`, is the only type sent or accepted on the channel.
5. **First-hand and unconfirmed.** Nobody forwards other guilds' announcements. A listing is shown as *Not confirmed* until the game shows that its announcer, or a player asked with *Discover guild*, is in that guild. A sender may announce one guild a day. *Apply* stays on the full profile, which is still asked by whisper (`GPROF`, now also to the announcer).
6. **Names stay in memory.** Announcers' names are kept for the session only, to ask the full profile, and are never shown or saved. The catalogue is kept in the personal file and is never sent.
7. **Not Guild Finder's format.** Accord uses its own prefix and message format and its own channel; it ports only the channel handling, the suppression and the integrity and ageing rules.
8. **Behind a switch**, `catalog`, which needs `discovery` and is off until M24.7.

Points 1, 2, 4 and 5 of ADR 0035 stand for the full profile. Point 3 now has this one exception.

## Alternatives considered

- **Keep ADR 0035 as it is.** No channel and no new risk, but a guildless player still cannot find a guild they have not met. The owner chose the catalogue.
- **Reuse Guild Finder's channel and protocol.** Guild Finder is retired, so there is no installed base to serve. Its messages carry contact names and an owner id, and every client re-sends the whole catalogue through an election, which is about 1,000 lines of code and more channel traffic. Two protocols on one channel would also reject each other.
- **Every member announces** (as in Guild Finder). Better coverage when no officer is online, but many more characters on a public channel (OneForAll's failure) and every member visible there. It is left as an option for the owner (SPEC-10 Q271).
- **Catalogue relayed by guildless peers.** A new player would see every guild at once, but relayed listings are second-hand and easy to poison, and relaying needs the election protocol. Saved listings that last 30 days fill the list over a few sessions instead.
- **Signed announcements** (a key shared by the officers). This would prove authorship, but there is no native signature in the client and a pure-Lua implementation is heavy. Confirmation by the game is used instead.

## Consequences

- Positive: guildless players see the realm's listed guilds without meeting a member first, and filter them as today. Each guild decides whether to be listed and what is in the summary.
- Negative: the characters of online officers of a listed guild, and of guildless players with Accord, can be seen in the channel's member list by anyone who joins it. Listings can be faked; they stay *Not confirmed* until the game confirms them. The channel can be refused, throttled or shut by the server (SPEC-10 R59), and low-level characters may not be able to write to it; then only *Discover guild* is left.
- The channel takes one of the client's chat channel slots (10 [verify on Forever]); Accord never leaves a channel of the player's to make room.
- Nothing of this is verified in the real client: joining a permanent channel on Forever, addon messages on `CHANNEL`, per-faction channels, the channel limit and the server's throttling are in the M24.7 checklist.
