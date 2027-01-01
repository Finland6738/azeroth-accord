# 0065. One form for the names in the files of this computer, with the rule of the shared library

- Status: Accepted (the rule is the owner's, 2026-12-31: on the screen `Name Surname`, in the files `Name-Surname-Realm`, for every addon; built in [M41.2](../roadmap/M41-names-of-players.md)). Not tried in the game. Amends [ADR 0061](0061-comm-then-jobs-of-azeroth-lib.md) for *Client*; completes [ADR 0064](0064-one-reader-for-the-names-without-realms.md)
- Date: 2027-01-01

## Context

The files of Accord keep names as the client gave them, `Anna Bell`. The owner wants one form in the files of all the addons. The
shared library has it since `v0.7.0` (Accord embeds `v1.0.0`, with the same *Client*): `SavedName` of *Client* gives `Anna-Bell-Forever` on a client without realms, and a second
result when it is not sure. Ten tables of Accord keep a name as one text, and three of them have the name as their key. Four more keep the realm beside the name.

## Decision

1. **The rule comes from the library.** `Compat.SavedName` asks `AzerothLib-Client-1.0`. It weighs 50 KB in memory and 2 to 4 ms at the
   load (measured offline; Accord is about 17 MB), and the next correction of the rule comes with the library. Only `SavedName` is used:
   Accord's keys for the player (the GUID) and for the guild do not move.
2. **Two readers, and who wins.** The library and `Compat.ShownName` give the same player whenever the library is sure (a test compares
   them). They differ in two cases, and there:

   | Name | The library | On the screen and in what is sent | In the files |
   |---|---|---|---|
   | `Anna Moss-Lind` (a hyphen in the surname, or a realm after it) | not sure | `Compat`, as before | stays as it is |
   | `Anna`, `Anna-Forever` (a first name alone) | not sure | `Compat`, as before | stays as it is |
   | `Anna-Realm` on a client with realms | takes spaces and hyphens out of the realm | as it is | stays as it is: Accord does not ask the library there |

   So the library decides what is written in a file, and `Compat` everything else.
3. **A name is changed only if it can be read back.** The reader of the files is `Compat.WithoutForever`, which takes both forms. Where
   a saved name is published later (the snapshot of the roster, the names of the bank requests) it must read back as the very same text.
4. **The conversion** is `Data/SavedNames.lua`: ten seconds after the login, when the client has said who the player is, as a job of the
   Executor in slices, never in a fight or an instance.
5. **No mark says "done".** A name in the new form is left alone, so the pass is the same the first time and the tenth, and it goes on by
   itself after a stop, or after the player used `v1.0.4` for a while. A finished file costs one look at each name after a login.
6. **The old names stay for 30 days** in `namesBefore`, inside the table that owns the data, so that they go away with it (an officer
   who is demoted, a partner who left). For the three tables with the name as key the whole old entry is kept. The pass after the 30 days deletes
   them. It is at most about 50 KB for each list of 1,000 names: about 100 KB for an officer of a guild of 1,000.
7. **Two forms of one player become one entry.** They can meet only after going back to `v1.0.4`.

   | Table | The entry that stays | Taken from the other |
   |---|---|---|
   | Requests to a listing | the later one, with its roles | comment, level, GUID, "reads messages", when it has none |
   | Accepted players | the later one | "has joined", if either says so |
   | Declined players | the later time | |

8. **The schema does not go up.** With a higher number `v1.0.4` would open the files for reading only, and save nothing. So it can still
   use them. What the player sees there, until the new version is back: some names as `Anna-Bell-Forever` (the officers' queue and its
   command, *Played with* for who left the guild, the author of an auction scan, who left in the login summary). If somebody leaves the
   guild in those days, the event of the timeline may be published with that form.
9. **The four tables with the realm beside the name have the same form** (Q464, the owner, 2027-01-01; the proposal had been to leave
   them). See below.

## The realm beside the name

| Table | Key | Where else the name goes |
|---|---|---|
| `AzerothAccordDB.chars[realm][GUID].name` | the GUID | the signed record of the account; it also decides the order of its characters |
| `AzerothAccordPersonalDB.chars[GUID].name` | the GUID | the pages of *Personal* |
| `AzerothAccordPersonalDB.inventory[realm][GUID].name` | the GUID | the search in the bags |
| `AzerothAccordPersonalDB.blacklist.list[id].name` | a number | the signed notes of the guild's blacklist, and the fingerprint in their ids |

- **Only the name changes.** The realm stays where it is: it is a key, it groups the lists, and `v1.0.4` needs it.
- **Two functions of their own**, `Compat.PairSaved` and `Compat.PairName`. They go by the realm in the file (`Forever`) and the reader does not
  ask the client, so a record that is signed early in the login has the plain name too.
- **Everything that leaves these tables has the plain name**: the signed record, the notes and their ids, the text of the backup.
- **Not over 48 bytes.** `v1.0.4` refuses an entry with a longer name, and deletes it from *My characters*. The new form has eight bytes more, so a
  name of 41 to 48 bytes stays as it is (possible with accents, in Cyrillic or in Korean).
- **The copy is in each entry**, `nameBefore = { at, name }`, for the same 30 days. It goes with a character that the player deletes.
- **After going back to `v1.0.4`** this costs more than the other tables:
  - that version takes `Bella-Moor-Forever` for a new name of an alt and keeps `Bella`. Within the 30 days the new version gives the surname back from the
    copy; after them it comes back when that character logs in;
  - the guild may read the long form, or the first name alone, for the alts;
  - an entry of the private blacklist **without a GUID is not recognised by name**, so there is no warning for that player. Its note in the guild's list does
    not follow when the entry is changed or removed there.

## Alternatives considered

- **A few lines beside `ShownName`** instead of the library: 50 KB less, and a second copy of a rule that is the same for all the addons.
- **A mark "done" in the file.** It would be wrong after a return to `v1.0.4`, and the two forms would stay.
- **A higher schema.** A player who goes back would lose what the older version writes.
- **Leave the four tables with the realm beside the name.** It was the proposal: two fields already say everything, and going back costs less. The owner prefers one form in all the files.
- **Convert what is sent too.** An older version would read other ids and refuse signed records (ADR 0064).
- **Only write the new form, and let the old one go away with time.** The sums of *Played with* and the last snapshot would keep it for ever.

## Consequences

- Positive: the files of the addons can be compared by name; a name is read in either form everywhere.
- Negative: 50 KB of code of which one function is used; eight more bytes a name; the copies for 30 days.
- What is published, signed, hashed or an id is the same text before and after. A test publishes from the same file twice and compares.
- **Not checked in the game:** all of it. The old files of the tests were written by the code of `v1.0.4` in the simulator.
