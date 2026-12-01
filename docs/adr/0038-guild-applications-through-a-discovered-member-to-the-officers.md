# 0038. Guild applications: delivered through a discovered member to the officers, kept only by officers

- Status: Accepted
- Date: 2026-12-02 (M22.1; owner's decisions of 2026-11-30 and 2026-12-01)

## Context

M22 lets a player **without a guild** apply to a guild they discovered in M20 ([docs/roadmap/M22-guild-applications.md](../roadmap/M22-guild-applications.md), [SPEC-25 §15](../specs/SPEC-25-guild-discovery.md#15-le-candidature-m22)). The application must reach the guild's GM or officers, also when none of them is online, and the applicant must learn what happened to it.

[ADR 0035](0035-public-guild-profile-only-on-request-only-by-whisper.md) made `GPROF` the only message type accepted from a sender outside the roster, and it keeps every member's name inside the guild: the public profile carries no contact names, and there is no channel or catalog. Azeroth Guild Finder (same owner, GPL-3.0, [ADR 0018](0018-reuse-azeroth-guild-finder-foundations.md)) delivered applications by whisper to the officers it heard on its public channel (`Net/Delivery.lua`) and kept the officers' inboxes in step over officer chat (`Net/InboxSync.lua`). Accord has no such channel, so the applicant does not know who the officers are.

## Decision

1. **A second message accepted from outside the roster: `GAPPLY`**, by whisper only, behind the switch `applications`. From outside the roster a client takes only an application, a request for news or a withdrawal addressed to its own guild's name, within limits per sender and per hour. Everything else from outside the roster is still dropped.
2. **Delivered through the member the player discovered.** The application goes to a member the player asked with `GPROF`. That member's client handles it if it is an officer; otherwise it passes it, inside the guild, to an online officer (by whisper, officers only). With no officer online it keeps the application and passes it to the first officer it hears. The officer answers the applicant directly, and from then on the applicant writes to that officer. The applicant learns only the name of an officer who answered, as they would from the officer's whisper later.
3. **Kept only by the GM and officers.** The officers' copies (`gapp`) and the blocked players (`gblock`) are officer tools (ADR 0023): written, held and synced only among officers, on `OFFICER` once the channel is proven, with a summary kind of their own (`ap`). A member's client never stores them; a member who holds an application for an officer keeps it in its guild data until an officer takes it.
4. **Only the applicant's own state leaves the guild**, sent to the applicant: received, accepted, declined, withdrawn, expired, refused with a reason, or *not accepted* for a blocked player. A block is never named to the player.
5. **The applicant's copies stay on their computer** (`AzerothAccordPersonalDB.applications`, for the whole account), never in a backup, an export or a message. A per-guild account token lets one guild see that two applications come from one account, while two guilds cannot match theirs.
6. **The rules are checked on both sides**: one application per player per guild, a 7-day wait after a withdrawal, never again after a decline or an expiry, and the block (no expiry until Unblock) that never touches the answers to `GPROF`.

## Alternatives considered

- **Put the officers' names in the public profile** (Guild Finder's `cont`). The applicant could whisper an officer directly, but every player who asks would get officer names without applying, against DIS-01 and DIS-06.
- **The discovered member answers with the names of the online officers.** It saves one hop, but it hands out officer names to anyone who sends an application, before any officer agreed to answer.
- **A public channel for applications.** Refused for M20 already (ADR 0035): the owner does not want a channel, and the server may throttle it.
- **Store the applications in a set every member syncs.** The message and the applicant's name would reach every member, which the owner's decision 3 does not ask for: only the officers see the table.

## Consequences

- Positive: applications reach the officers without any public channel or catalog, also hours later; the guild's member names stay inside the guild; the officers' table is consistent across officers with the existing sync.
- Negative: an application needs one online member with Accord who was asked before (or, later, an officer who answered). A member who is not an officer holds the applicant's name and message for a while, in its saved guild data. The applicant cannot prove that an answer comes from a real officer: they see what the guild's clients say; the application's random id is known only to the guild.
- The whispers between a player without a guild and a member, the officers' direct answers and the `OFFICER` channel for these sets are verified in game in M22.4.
