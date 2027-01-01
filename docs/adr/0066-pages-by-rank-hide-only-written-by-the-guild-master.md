# 0066. Pages by rank: a guild choice that only hides, written by the Guild Master, in a set of its own

- Status: Accepted (owner, 2027-01-01: [SPEC-10](../specs/SPEC-10-risks-open-questions.md) Q465 to Q472); not built, M42 waits for the owner's yes
- Date: 2027-01-01 ([M42](../roadmap/M42-pages-by-rank.md), [SPEC-34](../specs/SPEC-34-pages-by-rank.md))

## Context

The owner wants a page in Settings that sets, per guild rank, which pages of Accord a member sees; the guild bank tabs go on following the game's rank permissions ([ADR 0009](0009-guild-bank-snapshots-and-officer-approved-requests.md)).

Facts that bound the design:

- The game gives addons a guild channel and an officer channel. There is nothing per rank, so a page cannot be kept secret from some members of the guild.
- The rank choices that exist (handbook writers, event ranks) are records of `guildcfg`, written by officers, that name a rank by number and name.
- A client that does not know a new id of `guildcfg` refuses it and remembers the refusal for 30 days, also after it is updated. A client that does not know a whole set keeps it in the lists and asks for the contents after the update ([SPEC-29 §9.8](../specs/SPEC-29-sync-engine.md#98-a-set-of-a-later-version-m321)).

## Decision

1. **The choice hides pages and does nothing else.** No data is sent, kept or collected differently, and no page appears that would not appear today. The interface says that it keeps no secret.
2. **It is stored as the hidden pages**, per rank, so that the default, and any page added later, is shown.
3. **Only the Guild Master writes it**, and it counts only while the writer is the Guild Master in the reader's roster. The rule lives in the module; the engine sees an officers' setting.
4. **A data set of its own, `pageranks`** (number 55), one record per rank, on the shelf `now`.
5. **A rank is its number and its name**, as for the handbook and the events: a renamed or moved rank is no longer hidden from anything until the Guild Master confirms.
6. **One place decides**, the shell's answer to whether a view or page shows; every way in asks it.
7. Settings, the Action Center, Personal and the pages of a player without a guild can never be hidden.

## Alternatives considered

- **Officers write it too**, like the handbook writers. Their rights survive a demotion through the confirmations that exist, and a guild whose Guild Master plays little can still change it. Left out in the recommendation: a choice that takes pages from officer ranks would be undone by any of them, and the game leaves rank permissions to the Guild Master (Q465).
- **A record of `guildcfg`.** No new set, but older clients would ignore the choice for up to 30 days after updating.
- **A lowest rank for each page** (*from Raider up*), as the bank's rule and the rank for member runs. Shorter to set, but it cannot express a rank set apart (a banker rank, a trial rank between two others), and the owner asked for a choice per rank.
- **Store the shown pages.** Every page of a later version would be hidden until somebody looks at the setting.
- **Do not ask for, or delete, the data of a hidden page.** It would look like protection and is not: the messages reach the computer anyway, and officers keep everything.
- **Follow a renamed rank by number.** Inserting a rank moves the numbers, and a choice would then hide pages from the wrong members.

## Consequences

- Positive: a guild can show a new or low rank fewer pages; nothing changes for a guild that does not use it; older versions are not disturbed.
- Negative: it is easy to take for a protection, and it is none: the text on the page is the only remedy. A member with an older version sees everything.
- Negative: when the guild changes Guild Master, or renames a rank, pages show again until the choice is made again.
- Negative: work that only one page shows (applications, changes to review) waits for somebody whose rank sees it.
- Every new page has to be put in one of two lists; a test says when one is forgotten.
- Assumed, to be checked in M42.1: that the rule "the writer is the Guild Master now" can make a record wait without the engine remembering a refusal, with nothing added to `Engine/` but the line of the set.
