# 0033. Pinned addons: one record of the officers, requests sent by hand

- Status: Accepted
- Date: 2026-11-30 (owner)

## Context

The *Guild addons* page shows what members use ([SPEC-13 §8](../specs/SPEC-13-action-center-notices.md#8-censimento-degli-addon-m99)). The owner asked that officers can mark the addons everybody should have, shown first with a star, and that they can remind who lacks one, with a notice and a whisper.

This is new data synced to the whole guild, written by officers only, and a new message that makes another player's screen show something. Released clients must keep comparing the same sync summaries.

## Decision

1. **One record for the whole list** in a new data set `addonpins`: `pins`, at most 20 addons, each with its folder and title. Written and passed on only by officers and the Guild Master (`authority`, `authorAny`: the list stays after its author is demoted). The higher revision wins.
2. **Only addons of the list can be pinned**, with the star of their row: no folder name is typed by hand.
3. **A summary kind of its own** (`pins`: `pn` in HELLO and DIGEST, `pnb` in BHELLO), so a client without the set computes the same summaries as before; it ignores the set and its fields. A HELLO carries `pn` only when its sender holds the list, so a guild that pins nothing adds nothing to it; a client that lacks the list asks for it when it hears such a HELLO. The limit of a BHELLO of a large guild goes from 640 to 660 bytes (still three message pieces).
4. **Nothing happens by itself on a member's side.** A pin marks the row (*You don't have it*) and no notice comes.
5. **Asking is an officer's click:** a new whisper message `APIN { f = folder }` to one online character of a missing account, or to all online ones. The receiving client shows a notice only if the sender is an officer in its own roster, the addon is pinned there and not loaded there, and none came for that addon in the last 24 hours. The message carries no text: the name shown is the pinned one. The player can switch the kind off.
6. **The game's whisper is never sent by the addon:** *Whisper* opens the chat box with a fixed sentence typed in, and the officer sends it.
7. **Names of who lacks an addon** follow the rule of who uses it (SPEC-10 Q11): officers see all, a member only their own entry. Accounts that share no list are never counted as missing.

## Alternatives considered

- **One record per pinned addon.** Two officers pinning at the same moment would both succeed, but unpinning would need tombstones kept long enough for old clients, and the limit of 20 could not be checked on one record. The list changes rarely and its writer sees the result.
- **A new record in `guildcfg` or `community`.** Released clients refuse an id they do not know, and their summaries of that set would never agree with a newer client's.
- **A set outside the summaries, with its own request message.** It saves a few bytes in HELLO and needs a second sync path.
- **A notice by itself when an addon is pinned.** The owner chose officers ask, when they want.
- **Typing a folder name by hand.** A misspelled name would show everybody as missing.

## Consequences

- A change made by two officers within the sync delay loses one of the two; the officer sees the list and pins again.
- A BHELLO (large guilds) grows by about 12 bytes while the switch `census` is on; a HELLO only in a guild with pins. Who logs in later in a small guild gets the list with the next HELLO of a holder, within minutes.
- A member on an older version sees no stars and receives no request notice; it is counted as missing like anybody who shares a list.
