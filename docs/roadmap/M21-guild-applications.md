# M21 — Guild applications

**Goal:** a player without a guild sends an **application** to a guild they discovered (M20). The application is a request with a message, sent to the guild's Accord. GM and officers see every application in a **table** in Accord, and from there they whisper the player, invite them, or send a ready-made reply.

The owner asked for it on 2026-11-30, after the M20 design. It reuses Azeroth Guild Finder's applications:
- the application and its delivery by whisper to an online officer, also hours later;
- the officers' inbox kept in sync over officer chat;
- the closing cases.

All of it is restyled in Accord's look ([ui-style §9](../specs/ui-style.md#9-le-regole-di-material-3-adr-0027)). M21 comes after M20, so it ships as `v0.21.0`.

**Switched off until complete.** It ships behind a new switch `applications` in `AzerothAccord/Core/Features.lua`, which the last step turns on. That switch needs `discovery`.

**Exit criterion:** in game, a player without a guild applies with a message to a discovered guild. An officer online, or one who logs in hours later, sees the application in the table. From there the officer whispers the player, invites them, or sends the ready-made reply. A second application from the same player to the same guild is refused. A player who withdraws can apply again only after a week, and a player the officers block can no longer apply.

## Owner's decisions (2026-11-30)

1. **Applications only.** The player looking for a guild contacts it only through an application. The profile never offers to whisper the guild's members (M20).
2. **One application per player** for a guild, and it always carries a **message**. Its structure is designed in M21.1.
3. **The officers' table** in Accord lists every application: who sent it, the message, the other details, the date and the status. Each row has three buttons:
   - **Whisper player**;
   - **Invite to guild**;
   - **Reply**, which sends a ready-made default message by whisper. It serves guilds that have no application system of their own.
4. **User friendly first.** Each new view gets an accessibility review.

## Owner's decisions (2026-12-01)

5. **One application per guild, and it can be withdrawn.** A player applies to the same guild only once. They can **withdraw** the application; after a withdrawal they can apply to that guild again only **one week** later.
6. **Blocking.** The GM and officers can **block** a player who spams applications. A blocked player can no longer apply to that guild.

## M21.1 — Application data and delivery
- Branch: `step/m21-1-data`
- Spec: SPEC-25 (its applications part, written here)
- Scope:
  - **The application.** It holds the character, class, level, roles and the message (required, with a length limit). It may add the language and the play times, as in Guild Finder.
  - **One application per player per guild** (owner's decision 5): the account is checked too, on the applicant's side and on the officers' side.
    - **Withdrawal:** the applicant withdraws a pending application; the officers' copy turns *withdrawn*. A new application to that guild is refused for **7 days** from the withdrawal, and the form says on which day it opens again.
    - After a decline or an expiry: whether a new application is allowed, and after how long, is a new SPEC-10 question with a proposed answer.
  - **Blocking** (owner's decision 6): a list of blocked players, written only by the GM and officers and synced among the officers. An application from a blocked character (and from the account, when known) is dropped and never reaches the table. To decide in M21.1 with proposed answers in SPEC-10: whether the applicant is told, whether the block also stops the answers to their profile requests (`GPROF`, SPEC-25 §6), and whether it expires.
  - **Delivery.** It goes by whisper to an online GM or officer, and is delivered again hours later if none is online (ported from Guild Finder's `Net/Delivery.lua`).
  - **Officers' copies.** They stay in sync over officer chat (from Guild Finder's `Net/InboxSync.lua`), with a summary kind of their own.
  - **Lifecycle.** Statuses, the applicant withdrawing, and expiry.
  - **Closing cases.** The applicant joins → accepted. The profile is switched off → pending applications are declined.
  - New SPEC-10 questions with proposed answers.
- Done when:
  - [ ] A second application of the same player to the same guild is refused; an application sent while no officer is online reaches the first one who logs in.
  - [ ] After a withdrawal a new application to that guild is refused for 7 days; an application from a blocked player never reaches the table.

## M21.2 — Apply: the player's side
- Branch: `step/m21-2-apply`
- Spec: SPEC-25; ui-style §9
- Scope:
  - **Apply**, from the Discover panel: a short form with the message and the details, a confirmation, and a clear limit of one application per guild;
  - **My applications** in the guild-less home, with each status and a **Withdraw** button (with a confirmation that says a new application waits a week);
  - an accessibility review.
- Done when:
  - [ ] The form cannot send without a message; the status follows the officers' answer; after Withdraw the guild's Apply button stays off for 7 days, with the date shown.

## M21.3 — The officers' applications table
- Branch: `step/m21-3-table`
- Spec: SPEC-25; ui-style §9
- Scope:
  - **The table.** It sits in the Officers destination: one row per application with who, class, level, roles, the message, the date and the status. It is sortable, with filters by status.
  - **The buttons:**
    - **Whisper player**;
    - **Invite to guild**, using the game's invite on the officer's click;
    - **Reply**: the ready-made default message by whisper. The officers can edit that message; it has a default text in English and in Italian.
    - **Decline** and **Archive**;
    - **Block**, with a confirmation: the player's applications stop reaching the guild. A **Blocked players** list in the same view shows who blocked whom and when, with **Unblock**.
  - **A toast** for a new application (Notify, on by default for officers).
  - An accessibility review.
- Done when:
  - [ ] Whisper, Invite and Reply act only on an officer's click; a new application raises one toast for the officers online.
  - [ ] Block and Unblock reach every officer's table; only the GM and officers can use them.

## M21.4 — In-game check and `v0.21.0`
- Branch: `step/m21-4-release`
- Scope:
  - `docs/checklists/M21.md`, and the switch `applications` turned on;
  - the wiki and both READMEs up to date.
- Done when:
  - [ ] The checklist exists.
  - [ ] The in-game checks pass and the owner tags `v0.21.0`.
