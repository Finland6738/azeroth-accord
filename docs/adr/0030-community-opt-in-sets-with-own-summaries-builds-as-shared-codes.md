# 0030. Community features opt in, one summary kind per set; guild builds with Accord's own code, trees from the client or CC BY data, never applied

- Status: Accepted
- Date: 2026-11-28 ([M15.1](../roadmap/M15-community.md), [SPEC-19](../specs/SPEC-19-community.md))
- Update 2026-11-30 ([ADR 0031](0031-no-player-switches-for-features-and-sharing.md)): decision 1 changes for the player. Legacy, bingo, quiz, Secret Santa and builds have no player switch any more; the rare sightings (and sending them without asking) and sharing the bingo stay a choice; the guild switches stay.
- Update 2026-12-31 ([#994](https://github.com/Finland6738/azeroth-accord/issues/994)): decision 5 changes for the tree shapes. The table of the talentsforever.com data **ships** for all nine classes and **wins over the client**, which only adds spells (tooltips) where it has a talent with the same highest rank in every cell of a tree. Reasons: a build could not be made for a class the client does not give; the client's reading gives nodes the game's window does not show (two on the Hunter, the ones #445 put back on the grid), while the table matches the other 50 cell by cell; and every member must compute the same shape print, whatever their class. The table also holds the **file name** of each talent's icon (the client draws the picture; none is copied). The cost: after a patch that changes the trees, the table must be generated again and released.

## Context

M15 adds optional community features: rare sightings, a guild legacy, a weekly bingo with officer bounties, quizzes, a Secret Santa and, since the owner's decisions of 2026-11-28, a library of guild talent builds. Five things need a lasting decision:

- **Opt-in.** Each feature must be switchable by the guild and by the player, and a sighting must reach only members who opted in. A message on `GUILD` reaches every client of the guild.
- **Summaries.** A client that does not know a set, or has switched it off, must compute the same summaries as the others, or its peers re-send records at every `HELLO` (the lesson of the catalogue and mentors summaries, SPEC-02 §4).
- **Secrets.** A quiz answer belongs to the host; in a Secret Santa only the giver may learn the recipient, and the draw must not be repeatable. Accord has HMAC-SHA256 but no public-key cryptography.
- **Build codes and tree data.** Officers share builds as a code that members copy. Drawing and checking a code needs the shape of every class tree, which must come from the client or from a source whose licence fits GPL-3. The idea came from OneForAll, but the owner decided on 2026-11-28 that it is only inspiration: Accord takes no code, data or format from it, never goes through another addon, and never asks players to install one.
- **Talents.** The client exposes functions that buy and commit talents; Accord must never change a player's talents, and links no website.

## Decision

1. **Every feature has a guild switch and a player switch.** The guild switches are a record `G` written by officers in a new set `community` (not `guildcfg`, which a `v0.14` client rejects for an unknown id). Player switches are per account. Rare sightings and Secret Santa are opt-in. A feature switched off by the guild or the player **leaves the sync** of its set: the client does not send that set's summary field, ignores its records and writes nothing.
2. **One summary kind per set.** `community`, `legacy`, `bingo`, `quiz`, `santa` and `builds` each get a summary kind of their own (`cm`, `lg`, `bg`, `qz`, `ss`, `bd`, with a one-block field in `BHELLO`). They never use the census's `extra` or an existing kind. This is what lets a client leave one set without disturbing the others.
3. **Sightings by whisper to those who opted in.** A sighting carries only the rare's id, name, classification, the zone name, alive or dead and the time; never coordinates or a subzone. It goes by whisper to at most 25 online members whose `HELLO` carries `rs = 1`. It is never relayed and is kept two hours in memory only.
4. **Secrets stay with their owner.** Quiz answers go by whisper to the officer who hosts. In the Secret Santa each participant whispers a random key to the organizer, whose client draws one single cycle once. It publishes each pair as a record named by an HMAC of the giver's key, with the recipient XOR-masked by another HMAC of that key, and then forgets the keys. The draw records are immutable and a second draw is refused by every client.
5. **Builds use Accord's own code.** The code is `ACB1.<CLASS>.<shape print>.<tree 1>.<tree 2>.<tree 3>.<check>`. Each tree lists only the chosen talents, as a base-36 position (row, then column) and a rank digit. The shape print is a hash of the class's tree shapes, so a code made for other trees is recognised. The check catches copying mistakes. Only Accord reads it; there is no compatibility goal with other addons or sites, and no website is linked. The tree shapes come **from the client** (`C_Traits`, `C_ClassTalents`, read only) where the API allows it. Otherwise they come from an open source with a creditable licence, the talentsforever.com data (CC BY 4.0, stated on the site and in the file, checked 2026-11-28, GPL-compatible), turned into a shape-only table by Accord's own tool. No game names or text go in the table, and the attribution with the address is in About and in a licence file, never in the builds view.
6. **No other addon.** Accord assumes no other addon except the loot addons the officers choose (ADR 0022). For every other addon it only takes ideas and writes its own code: it never calls one, never reads its messages, and never asks players to install one (owner, 2026-11-28). No M15 feature uses another addon.
7. **Accord never applies talents.** No module calls a function that buys, refunds, commits, saves, loads, imports or previews a loadout. Tests replace them with stubs that fail the test.

## Alternatives considered

- **One summary kind for all of M15.** Smaller `HELLO`s, but a client that switches off one feature would compute a different summary and be re-sent records forever.
- **Sightings on `GUILD`, dropped by clients that did not opt in.** One message instead of up to 25, but every client would receive members' locations, and a modified addon would read them.
- **A Secret Santa derived from a public seed.** Nobody would need to hold keys, but everyone could compute every pair. A draw that no one learns needs public-key mixing that Accord does not have.
- **A code compatible with another addon or the talent sites.** Members of either could open it, but it would tie Accord to formats it does not own, and the owner ruled out taking formats from another addon.
- **Runtime trees only, no table.** No data licence at all, but if the client gives only the player's own class, the other classes cannot be drawn.

## Consequences

- Positive: every feature can be left by a guild or a player without side effects on sync; no location beyond a zone ever leaves a client; a build code read back gives the same talents byte for byte; no talent is ever changed by Accord.
- Negative: six more summary fields (the `BHELLO` of 1000 authors is measured again, SPEC-10 Q75); a sighting reaches at most 25 opted-in members per sender; the organizer's computer knows the Secret Santa pairs for a moment, as the notary knows likes; a patch that changes the trees needs the tool run again (R28).
