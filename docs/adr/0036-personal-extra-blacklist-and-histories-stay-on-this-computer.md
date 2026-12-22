# 0036. Personal extra: the blacklist and the personal histories stay on this computer

- Status: Accepted; point 1 replaced for the blacklist by [ADR 0051](0051-blacklist-notes-shared-with-the-guild-one-by-one.md) since M33.4 (2026-12-22)
- Date: 2026-12-01 (M19.8; owner's choices of 2026-12-01, SPEC-10 Q170–Q172)

## Context

On 2026-12-01 the owner asked for more pages in **Personal** ([docs/roadmap/M19-personal-extra.md](../roadmap/M19-personal-extra.md), M19.8–M19.15, released as `v0.19.1`):

- who the account's characters played with, with a graph;
- a private **blacklist** with a required reason and notices;
- gold and time played over the weeks;
- a diary per character;
- a to-do list with reminders.

[ADR 0032](0032-personal-section-own-file-never-sent-except-item-level.md) already keeps the Personal section in its own file, `AzerothAccordPersonalDB`, and sends nothing but the item level. Three things are new here:

- the blacklist holds data about **other people**: a name, maybe a GUID, and a reason the player writes;
- the play partners come from the guild's **co-play records**, which leave the store after 90 days;
- the time played can only be asked for with `RequestTimePlayed`, and the game prints the answer in the chat.

The owner chose that the blacklist notices are on, as notices of their own kind (Q170), that there is one list for the whole account (Q171), and that the partners are only guildmates, from the co-play data the guild already collects (Q172).

## Decision

1. **No new exception to ADR 0032.** (**For the blacklist, replaced by [ADR 0051](0051-blacklist-notes-shared-with-the-guild-one-by-one.md) since M33.4, 2026-12-22**: an entry is sent to the guild only when the player clicks *Share with the guild*; every other entry, and every one written before, stays as this point says.) The partners' roll-up, the blacklist, the gold and time-played histories, the diaries, the to-do list and the reminders live only in `AzerothAccordPersonalDB`. They are in no record, message, summary, personal backup or export. Nothing new is sent (0 B/min).
2. **The blacklist observes and tells; it never acts.**
   - One list per account, with a required reason (1–120 bytes).
   - A notice of kind `blacklist` (module *Personal*, switchable in *Settings → Notices*, no separate switch, [ADR 0031](0031-no-player-switches-for-features-and-sharing.md)) when a listed player joins the group, whispers, asks to join one of the player's groups, or is in the guild roster.
   - Accord never touches the game's ignore list, never hides a whisper, never declines an invitation or a request.
   - A marker shows only on the player's own screen (member card, group finder request), never in the roster, never to anyone else.
3. **Partners from the guild only.** *Played with* reads the `coplay` records the client already has (the maximum over observers, NET-13). It keeps one compact local sum per guild and partner for the days older than 80, each day counted once. It never starts recording strangers met in groups.
4. **Time played without a chat line.** One `RequestTimePlayed` per login. `TIME_PLAYED_MSG` is unregistered from the chat frames until the answer, or for at most 10 seconds, and `ChatFrame_DisplayTimePlayed` is never replaced (taint). A `/played` typed by the player prints as usual.
5. **Histories from what Accord already reads.** The gold, the diary and the reminders come from the parts of the registry (ADR 0032). The diary invents no past: the first read is its base.
6. **Same switch.** The extra stays behind `personal`, already on; each step ships complete.

## Alternatives considered

- **Use the game's ignore list as the blacklist.** It has no reason, it blocks instead of telling, and it is per character. The owner wanted a reason and notices.
- **Share the blacklist with officers or the guild.** That would spread unverified accusations; the owner asked for a private list.
- **A blacklist per character.** The owner chose one list for the account (Q171).
- **Record strangers met in groups for *Played with*.** Accord does not record them today, and the owner left them out (Q172).
- **Replace `ChatFrame_DisplayTimePlayed` while asking.** Simpler, but replacing a global function of the chat frames risks taint.
- **Fill the diary from the past** (current level, items already owned). It would invent dates; the diary starts at the first read.

## Consequences

- Positive:
  - the player gets partners, a private blacklist, histories, a diary and reminders with no new traffic;
  - nothing about another player leaves the computer.
- Negative:
  - the personal file grows by a few hundred KB at most for a large account (R43);
  - the blacklist is only as good as the names Forever gives in its events (Q184, [verify] in game);
  - the hidden `/played` line depends on the chat frames' events (R51);
  - notices of a character without a guild are a chat line only, since the notice history is per guild (Q186).

## Amendment (2026-12-03): to-dos and the blacklist in the personal backup

The to-do list and the blacklist are the only hand-written personal data that a new computer could not get back (review I-28, issue #523). The owner decided on 2026-12-03 that both go into the personal backup (M7.5), with a warning that the text holds data about other people. This changes point 1 for the backup only:

- The backup text carries the to-do list (not what the reminders said) and the blacklist (not when each player was last noticed). The other histories of this ADR stay out.
- Nothing new is sent: the text leaves the computer only if the player copies it. While the blacklist is not empty, the Backup card and the export box say that it holds data about other people.
- The two parts sit beside the existing ones and do not raise the backup format: an older addon imports the rest and leaves them out.
- An import keeps every local entry and adds the missing ones ([SPEC-11 §4.5](../specs/SPEC-11-data-trust.md#45-preview-and-application)).

Consequence: whoever gets a backup text can read the blacklist and its reasons, besides the account token it already held.
