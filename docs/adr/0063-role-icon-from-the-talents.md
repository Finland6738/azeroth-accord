# 0063. The role icon of a member comes from the talents, and each client says its own

- Status: Accepted (rules approved by the owner on 2026-12-31; built in [M40.1](../roadmap/M40-role-icons.md); how a talent is recognised is [Q461](../specs/SPEC-10-risks-open-questions.md)). Not tried in the game
- Date: 2026-12-31

## Context

The icon before a name in the Roster came from the first role word of the member's public note, else from the declaration
for the season. Few members write their role in the note, the note goes out of date, and it has one language. The game
knows the talents of its own player only: a client cannot read those of a guildmate from a list.

## Decision

1. The tree with the most points decides the icon, with a few exceptions by talent. The rules are in
   [SPEC-05 §1.2](../specs/SPEC-05-roster-alts-contacts.md#12-the-role-icons-m401). There are five icons: wand, bow, swords,
   shield, healer's case.
2. Two sets of talents give two icons, or one when they are the same.
3. Each client works out its own icons and writes only those, one letter each, in the optional field `ri` of its own
   `accounts` record. The talents are not sent.
4. The public note is no longer read for the role, and the declaration for the season is not a second source. Without the
   field the mark is the class square.
5. A talent is recognised by class, tree, row and column in the shipped table (`Data/TalentTrees.lua`), never by its name:
   the names change with the language. Each of the eleven places was confirmed from the talent's name in the source of the
   table.
6. The exceptions count only while every tree they read is the shipped one: the same talents, none more and none less, at
   the same row and column with the same highest rank. With any difference the tree with the most points decides alone,
   with no error, and `/accord debug` says it.

## Alternatives considered

- **Keep the note as a second source.** Two answers for one question, and the wrong one stays when the talents change.
- **Send the talents and let the reader decide.** More bytes, more private data, and every version would read them its own way.
- **Look at each guildmate's talents with the game's inspection.** It works only near the player, one at a time.
- **Recognise a talent by spell id.** The source gives ids only for the spells of the spellbook, so for one of the eleven
  talents, *Holy Shock*. Those of the older game cannot be used: the first rank of *Holy Shock* has another id in Forever.
  The other ten exceptions would be off. The ids of *Holy Shock* are a check in `/accord debug`: they say whether the place
  leads to the right talent.
- **A new data set.** The sync has no lines to spare, and one short field in a record that exists is enough.

## Consequences

- Positive: nobody has to write anything, in any language; the icon follows the talents.
- Negative: a member without Accord, or with an older version, has the square, even with a note that says the role. The
  icon of a member is what that member's client says. If a patch moves a talent in its tree, the shipped table must be
  updated; until then the exceptions of that class do not apply. A test ties the eleven places to the table, so a new table
  that moves one fails it.
