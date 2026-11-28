# 0029. Board and MOTD history shared on GUILD, polls counted through the likes notary, kudos kept only by the target

- Status: Accepted
- Date: 2026-11-28 ([M14.1](../roadmap/M14-board-polls.md), [SPEC-18](../specs/SPEC-18-board-polls-kudos.md))

## Context

M14 adds a guild board of announcements, a shared history of the guild message of the day (MOTD), officer polls with one vote per account, and kudos: a short note that can go with a like. Four things need a lasting decision:

- **The MOTD has no author.** The game tells every online member that the MOTD changed (`GUILD_MOTD`) but not who changed it, and keeps no history. Every online client sees the same change at the same moment.
- **One vote per account, nobody sees who voted what.** The likes (ADR 0007) already solve "one per account" and "anonymous" with a notary officer and a salt that only officers hold. A poll also has a choice per vote, and every client must show the same totals.
- **A note with a like.** The owner wants the target to read it, nobody else, and without the sender's name unless the sender signs it. A whisper carries the sender's name from the server.
- **Old clients.** A `v0.13` client must not reject, count against an officer, or endlessly re-sync anything new.

## Decision

1. **Announcements are records of their writers.** The set `news` holds posts written only by the writers the guild chooses (Guild Master and officers by default, chosen ranks like the handbook's writers), each with an expiry of at most 60 days; an expired post disappears on every client from its date. Officers remove a post with a record of their own and never edit another author's text. The choice of writers lives in the set itself, not in `guildcfg`, which a `v0.13` client would reject.
2. **The MOTD history is written by whoever saw the change.** Any member's client that sees a change records it after a random wait (officers first), unless the same entry already arrived; the entry's id comes from its text and day, so two clients that saw the same change keep one entry. Accord never sets the MOTD. The history says when a client saw each message, never who wrote it; officers can hide a false entry.
3. **Polls are counted through the likes notary.** Officers create polls. A vote goes by whisper (`BALLOT`, a new type, so a `v0.13` notary never takes it for a like) to an officer who speaks M14; the notary checks one vote per account under every salt of the ring and publishes a ballot whose id is a per-poll pseudonym of the voter's account, with the choice. The ballot's time is the poll's creation, and the notary publishes ballots in batches after a random delay. Ballots are append-only, except that two ballots with the same id (two notaries at once) resolve to the one of the greater author GUID on every client, so totals are equal everywhere. Only totals are shown, by default after the poll closes; the voter's own choice stays on the voter's computer.
4. **Kudos go through the notary and stay with the target.** After a new like is recorded, the voter's client sends the note by whisper to a notary, who checks that the like is the sender's and forwards it to the target's online character; the target sees the notary as the sender and shows the voter's name only if the voter signed. The notary keeps nothing; the target keeps the note on its computer only. A note never travels on `GUILD` and never becomes a record.
5. **One new summary kind.** The four new sets (`news`, `motd`, `polls`, `ballots`) are unknown to every released client, so they share a summary kind of their own (`bt`, `btb`), sent only while the switch `bulletin` is on; never the census's `extra` nor `econ` (SPEC-02 §4).

## Alternatives considered

- **Record the MOTD only from officers.** Fewer forged entries, but a change seen only by members would be lost, and the MOTD is visible to every member anyway.
- **Tallies without pseudonyms** (each notary publishes only its counts). Officers holding the salt could no longer link votes, but two notaries could each count one vote of the same account and no client could tell: the exit criterion (one vote per account) would fail.
- **Kudos by direct whisper to the target.** Simpler, but the target's client receives the sender's name from the server, and a modified addon would show it.
- **Votes that can be changed.** A change needs to find and replace the voter's ballot, which is what an append-only ledger avoids; it would also let the notary watch a vote move.

## Consequences

- Positive: one vote per account with the same totals everywhere; members never learn who voted what or who wrote a kudos; old clients ignore everything new.
- Negative: the notary sees each vote and note at delivery; an officer with the salt and a modified addon can link ballots to accounts, as with likes (documented in the wiki); votes and notes wait while no officer with M14 is online; the MOTD history starts on the day M14 is switched on and cannot prove who saw what.
