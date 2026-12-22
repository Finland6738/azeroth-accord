# 0051. Blacklist notes may be shared with the guild, one by one, with the author's name (replaces 0036 point 1 for the blacklist at its release)

- Status: Accepted (owner, 2026-12-20, with [SPEC-31](../specs/SPEC-31-shared-blacklist.md)); the notes are built since M33.1; **on since M33.4 (2026-12-22)**, so point 1 of ADR 0036 is replaced for the blacklist from then
- Date: 2026-12-20 (the owner's request of 2026-12-19 in issue [#751](https://github.com/Finland6738/azeroth-accord/issues/751))
- Supersedes, from the release of M33.4: point 1 of [ADR 0036](0036-personal-extra-blacklist-and-histories-stay-on-this-computer.md), **for the blacklist only**. **ADR 0036 described the addon until the switch was turned on (M33.4, 2026-12-22); it now carries a note that points here**
- Related: [ADR 0031](0031-no-player-switches-for-features-and-sharing.md), [ADR 0032](0032-personal-section-own-file-never-sent-except-item-level.md), [ADR 0048](0048-new-sync-engine-immutable-versions-lists-signed-by-each-writer.md)

## Context

On 2026-12-01 the owner asked for a private list, and sharing it was refused "because it would spread unverified accusations". On 2026-12-19 the owner asked for the opposite: a list with the entries of everybody, and a popup with the members' notes when a listed player is in the group.

Three things are different now, and one is not.

- The new engine signs every record, so a note has a certain author. Today's sync could not have promised that.
- What an officer takes away stays away, also from old files.
- A set added later does not harm the clients that do not know it (M32.1).
- **The reason of 2026-12-01 still holds**: the notes are unproven claims about real people. The decision must answer it, not forget it.

Members wrote their lists under the promise *Only you see this list. It is never sent.*

## Decision

1. **A player shares a note by pressing a button, each time.** What is already in the private lists stays private, whatever the version. No switch, no *share all*.
2. **Every note shows who wrote it and when**, to every member. The notes of several members are one row, each with its author, with no score.
3. **The author changes it or takes it back; an officer takes it off with a reason**, which the author reads. Nobody else acts on it.
4. **Nobody who is in the guild is on the list.** A listed player who joins is shown only to officers. The notes of who leaves go with them.
5. **Notes are short and die**: 120 bytes, 10 for each player, about 300 in the guild, 180 days.
6. **Who is who: the GUID, or the whole name.** A first name alone never matches.
7. **One box informs, once for each player and group**, outside combat and instances. Point 2 of ADR 0036 stays: the addon observes and tells, and never acts.
8. **The officers' list of blocked players stays apart**, in data and in words.
9. **It is a new set of the new engine, added after the change-over** (M31.4). The rest of point 1 of ADR 0036 (partners, gold, time played, diary, to-do) does not change.

## Alternatives considered

- **Share everything written from now on.** Nearer to the words of the request and a fuller list. But the private list would end, and a form that promised secrecy would one day publish.
- **Share what is already written.** Breaks a promise. Refused.
- **Only officers read it.** Fewer eyes on an accusation, but the popup is for who forms a group, and that is everybody.
- **Notes without a name.** The signed record has the author anyway, and an accusation without one is worth less and costs nothing to make.
- **Officers approve each note before it shows.** The safest. It is work every day, and a note would wait for an officer: the group is over by then.
- **An officer hides a note, and the text stays.** It could be put back, but the text would stay on every computer. Taken off, it is gone after 14 days, and the author can write a better one.
- **One record with the whole list of a player.** Fewer records, but two computers of one player would overwrite each other, and a change would send everything again.
- **Stay private** (ADR 0036). Costs nothing, and does not give what the owner asked.

## Consequences

- Positive: who forms a group knows what guildmates saw; old entries keep their promise; small: 14 lines of the engine, 0.27 MB of memory for a full list.
- Negative: unproven claims about real people are on the computer of every member. The listed player does not know and cannot answer. Who left the guild, or opens the saved file with another program, reads them, also those about a player who has joined since. The rules above make this smaller; they do not remove it.
- Officers get one more thing to look after.
- Not verified: everything in the game. The costs come from a simulation.
