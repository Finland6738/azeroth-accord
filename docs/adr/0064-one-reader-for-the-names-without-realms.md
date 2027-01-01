# 0064. One reader for the names of players on a client without realms

- Status: Accepted (built in [M41.1](../roadmap/M41-names-of-players.md); the saved files are M41.2, [ADR 0065](0065-names-in-the-saved-files.md)). Not tried in the game
- Date: 2026-12-31

## Context

On WoW Forever a character is `Name Surname`, and there are no realms. The same character comes in with four spellings:
`Anna Bell` (the roster, the sender of a message), `Anna-Bell` (a link in the chat, a unit), `Anna Bell-Forever` and
`Anna-Bell-Forever` (what addons keep in their files; the API of FDCP). `Compat.SplitName` cuts at the last hyphen, so it
takes `Bell` for a realm in the second form and leaves `Anna-Bell` in the fourth. With FDCP as the source of the season,
members who had declared were listed as missing. In other places the addon showed the first name alone: the recruitment
text told people to whisper a name that the game does not find.

A name is also part of ids that are hashed and signed (applications, blocked players). There a different spelling is a
different record.

## Decision

1. **One reader**, `Compat.ShownName`: any of the four forms becomes `Anna Bell`, the form of the roster and of the
   screen. `Compat.SplitName` does not change.
2. **It answers only when there surely are no realms** (`Player.NoRealms`): the client gives none, gave none in this
   session, and the player is in the world. Otherwise a name comes back as it was.
3. **A first name alone is never completed.** `Anna-Forever` is `Anna`.
4. **The roster decides who a name is, by the whole name.** A stranger `Anna-Smith` is not the guild's `Anna Bell`, even
   when there is no other Anna in the guild. Only `Net/Transport.lua` accepts the first name when one member fits, for the senders of
   Accord's own messages, who are members already.
5. **The keys use a narrower function**, `Compat.WithoutForever`: it only takes `-Forever` away from a whole name. Every
   form understood before gives the same key as before, and the two forms with `Forever` give the key of `Anna Bell`.
6. **What is saved, sent, hashed or signed does not change here.** Names are read at the edge and shown at the edge.
   **What acts, stores or looks up gets the stored name; `ShownName` is only for what is shown** (a row of a table keeps both).
7. The realm `Forever` stands for "none": it is not shown, and an export writes an empty realm.

## Alternatives considered

- **Change `SplitName`.** It is used for keys and by the transport; with a realm it is right. The risk is in signed ids.
- **Clean the names in each page.** The rule would be in many places, each a little different, as it was.
- **Match by first name when only one member fits, everywhere.** It would help if the client replaces the surname with a
  realm inside an instance (not seen; [Q463](../specs/SPEC-10-risks-open-questions.md)). It would also open the card of a
  member for a stranger, and count a stranger as present in a raid.
- **Convert the saved names at once.** The shared library defines the saved form in its step M6.8; converting twice is
  worse than waiting.

## Consequences

- Positive: one rule in one place; FDCP's names find their members; everywhere a name that can be whispered.
- Negative: if the client writes `Anna-<realm>` for a guildmate inside an instance, that name finds nobody, as before.
- For M41.2: a name that is published must keep the form `Anna Bell`. An older version computes the key of a name with
  `-Forever` in another way, and would refuse a record whose id was made from it.
