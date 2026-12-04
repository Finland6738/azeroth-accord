# 0044. The realm guild catalogue grows by proximity: guildless players ask on their own, no channel (supersedes 0043)

- Status: Accepted (design; built in M24)
- Date: 2026-12-04 (M24.1, issue #530; the owner's answers to SPEC-10 Q270–Q278 the same day)
- Supersedes: [ADR 0043](0043-opt-in-realm-guild-catalogue-on-a-hidden-channel.md)
- Amends: [ADR 0035](0035-public-guild-profile-only-on-request-only-by-whisper.md), point 3 (a request may leave on its own, for guilds that opt in)

## Context

ADR 0043 designed the catalogue of issue #530 as a hidden channel per realm and faction. The officers of listed guilds would announce a summary there, and guildless players would listen. The owner then answered the open questions:
- nobody announces;
- there is no channel;
- the list grows **by proximity**: when a guildless player with Accord meets a guild member with Accord, the two clients talk peer to peer, as *Discover guild* already does ([ADR 0035](0035-public-guild-profile-only-on-request-only-by-whisper.md));
- a guild already in the list is updated at most once a day, then sleeps for 24 hours;
- no limit except the faction.

"Meeting" is any unit the game gives: target, mouseover, party or raid.

## Decision

1. **Opt-in by the officers.** An officer switch, *List in the realm catalogue*, is off by default and saved in a new set `gcat` (one record, written by the Guild Master and officers, synced only inside the guild).
2. **Automatic requests from units.** On a guildless player's client, a target, mouseover, party or raid unit of the same faction triggers a request, if that player is in a guild that is not in the list, or that was updated more than 24 hours ago. The request is the same `GPROF` `ask` of ADR 0035, with a flag `a`. Nameplates do not count.
3. **One guild a day, one request at a time.** After an automatic request, answered or not, that guild sleeps for 24 hours. Automatic requests leave one at a time, at least 5 seconds apart. They never count against the limits of manual requests. Nothing else limits the list: no maximum and no expiry, only the faction.
4. **Only listed guilds answer.** A member answers an automatic request only when their guild has `gcat` on and a published profile, and the answer carries `c = 1`. Otherwise the member stays silent. The asker keeps an automatic answer only with `c = 1`, so a member with an older Accord cannot list a guild that did not choose it. The answerer's limits of ADR 0035 stay.
5. **The same answer as *Discover guild*.** The whole public profile, only its switched-on parts, no member names. It is always confirmed by the game, because the request comes from a unit. There is no summary and no unconfirmed state, and *Apply* works as from *Discover*.
6. **One page.** *Discovered guilds* becomes *Find a guild*, with the segment *All · Discovered · Catalogue*. What is found stays on this computer and is never sent.
7. **Behind a switch**, `catalog`, which needs `discovery` and is off until M24.7.

ADR 0035 stands: no public channel, no periodic message, whisper only, only the asked member answers. Point 3 now allows a request that the player did not click, only for guilds that chose it.

## Alternatives considered

- **The hidden channel of ADR 0043.** Every listed guild is seen at once, but it needs a public channel, which the server may refuse or shut (OneForAll). The characters of officers and of guildless players are also visible in the channel. The owner chose proximity.
- **Guildless players share their lists on a channel.** The list fills faster, but the copies are second-hand and it brings the channel back. The owner refused it.
- **Nameplates as meetings.** Many more meetings, and many more whispers to players without Accord. The owner refused it.
- **No limit on automatic requests at all.** A mouseover in a capital touches dozens of guilds a minute. The 5-second spacing and the 24-hour sleep keep the whispers low without capping the list.

## Consequences

- Positive:
  - there is no channel and no announcement, so nothing new is public;
  - every copy is confirmed by the game and complete, so fake guilds are not possible;
  - without meetings there is no traffic.
- Negative:
  - a guild appears only after the player meets one of its members with Accord, so the list fills while they play, not at once;
  - a guildless player tells each guild member they meet, once a day per guild, that they use Accord and have no guild; the answerer's client neither shows nor saves it;
  - a member with Accord up to 0.23 answers automatic requests with data that the asker drops, until they update.
- Not verified in the real client: `UPDATE_MOUSEOVER_UNIT` with `GetGuildInfo("mouseover")` for players of other guilds, and many short addon whispers in a capital. Both are in the M24.7 checklist.
