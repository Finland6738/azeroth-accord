# 0030. Community features opt in, one summary kind per set; guild builds as OneForAll-compatible codes from CC BY tree data, never applied

- Status: Accepted
- Date: 2026-11-28 ([M15.1](../roadmap/M15-community.md), [SPEC-19](../specs/SPEC-19-community.md))

## Context

M15 adds optional community features: rare sightings, a guild legacy, a weekly bingo with officer bounties, quizzes, a Secret Santa and, since the owner's decisions of 2026-11-28, a library of guild talent builds. Five things need a lasting decision:

- **Opt-in.** Each feature must be switchable by the guild and by the player, and a sighting must reach only members who opted in. A message on `GUILD` reaches every client of the guild.
- **Summaries.** A client that does not know a set, or has switched it off, must compute the same summaries as the others, or its peers re-send records at every `HELLO` (the lesson of the catalogue and mentors summaries, SPEC-02 §4).
- **Secrets.** A quiz answer belongs to the host; in a Secret Santa only the giver may learn the recipient, and the draw must not be repeatable. Accord has HMAC-SHA256 but no public-key cryptography.
- **Build codes and tree data.** A build should open in OneForAll and on the two talent sites. Drawing and checking a code needs the shape of every class tree, which must come from a source whose licence fits GPL-3.
- **Talents.** The client exposes functions that buy and commit talents; Accord must never change a player's talents, and links no website.

## Decision

1. **Every feature has a guild switch and a player switch.** The guild switches are a record `G` written by officers in a new set `community` (not `guildcfg`, which a `v0.14` client rejects for an unknown id). Player switches are per account. Rare sightings and Secret Santa are opt-in. A feature switched off by the guild or the player **leaves the sync** of its set: the client does not send that set's summary field, ignores its records and writes nothing.
2. **One summary kind per set.** `community`, `legacy`, `bingo`, `quiz`, `santa` and `builds` each get a summary kind of their own (`cm`, `lg`, `bg`, `qz`, `ss`, `bd`, with a one-block field in `BHELLO`). They never use the census's `extra` or an existing kind. This is what lets a client leave one set without disturbing the others.
3. **Sightings by whisper to those who opted in.** A sighting carries only the rare's id, name, classification, the zone name, alive or dead and the time; never coordinates or a subzone. It goes by whisper to at most 25 online members whose `HELLO` carries `rs = 1`. It is never relayed and is kept two hours in memory only.
4. **Secrets stay with their owner.** Quiz answers go by whisper to the officer who hosts. In the Secret Santa each participant whispers a random key to the organizer, whose client draws one single cycle once. It publishes each pair as a record named by an HMAC of the giver's key, with the recipient XOR-masked by another HMAC of that key, and then forgets the keys. The draw records are immutable and a second draw is refused by every client.
5. **Builds use the shared code format.** A build is one digit per talent rank, in tree, row and column order, trees joined by `-`. Accord writes it as OneForAll's `OFA1:` string and reads that string, the talentsforever and wowforevertalents links and bare digits; a pasted link is read as text and never shown. The tree shapes come from talentsforever.com's data, which is CC BY 4.0 (stated on the site and in the file, checked 2026-11-28) and GPL-compatible. The generating tool takes **only the shape**, no game names or text, and fails if the order differs from OneForAll's `TalentData.lua` (GPL-3). The attribution with the address is in About and in a licence file, never in the builds view. If the licence or the data stops fitting, the alternative is reading the trees from the client with `C_Traits` and shipping no table.
6. **Accord never applies talents.** No module calls a function that buys, refunds, commits, saves, loads, imports or previews a loadout. Tests replace them with stubs that fail the test.

## Alternatives considered

- **One summary kind for all of M15.** Smaller `HELLO`s, but a client that switches off one feature would compute a different summary and be re-sent records forever.
- **Sightings on `GUILD`, dropped by clients that did not opt in.** One message instead of up to 25, but every client would receive members' locations, and a modified addon would read them.
- **A Secret Santa derived from a public seed.** Nobody would need to hold keys, but everyone could compute every pair. A draw that no one learns needs public-key mixing that Accord does not have.
- **Ship OneForAll's `TalentData.lua` as is.** Same order, GPL-3, but it carries talent names (game text), and the original source is the CC BY data it was derived from.
- **Runtime trees only.** No data licence at all, but only the player's own class can be drawn.

## Consequences

- Positive: every feature can be left by a guild or a player without side effects on sync; no location beyond a zone ever leaves a client; build codes open in OneForAll unchanged; no talent is ever changed by Accord.
- Negative: six more summary fields (the `BHELLO` of 1000 authors is measured again, SPEC-10 Q75); a sighting reaches at most 25 opted-in members per sender; the organizer's computer knows the Secret Santa pairs for a moment, as the notary knows likes; a patch that changes the trees needs the tool run again (R28).
