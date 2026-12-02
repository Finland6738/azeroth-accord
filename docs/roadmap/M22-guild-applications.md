# M22 — Guild applications

**Goal:** a player without a guild sends an **application** to a guild they discovered (M20). The application is a request with a message, sent to the guild's Accord. GM and officers see every application in a **table** in Accord, and from there they whisper the player, invite them, or send a ready-made reply.

The owner asked for it on 2026-11-30, after the M20 design. It reuses Azeroth Guild Finder's applications:
- the application and its delivery by whisper to an online officer, also hours later;
- the officers' inbox kept in sync over officer chat;
- the closing cases.

All of it is restyled in Accord's look ([ui-style §9](../specs/ui-style.md#9-le-regole-di-material-3-adr-0027)). It was planned as M21; on 2026-12-01 the owner put guild security right after M20 as [M21](M21-guild-security.md), so applications became M22 and ship as `v0.22.0`.

**Switched off until complete.** It ships behind a new switch `applications` in `AzerothAccord/Core/Features.lua`, which the last step turns on. That switch needs `discovery`.

**Exit criterion:** in game, a player without a guild applies with a message to a discovered guild. An officer online, or one who logs in hours later, sees the application in the table. From there the officer whispers the player, invites them, or sends the ready-made reply. A second application from the same player to the same guild is refused. A player who withdraws can apply again only after a week, a player declined (or whose application expired) can never apply to that guild again, and a player the officers block is told only that they were not accepted.

## Owner's decisions (2026-11-30)

1. **Applications only.** The player looking for a guild contacts it only through an application. The profile never offers to whisper the guild's members (M20).
2. **One application per player** for a guild, and it always carries a **message**. Its structure is designed in M22.1.
3. **The officers' table** in Accord lists every application: who sent it, the message, the other details, the date and the status. Each row has three buttons:
   - **Whisper player**;
   - **Invite to guild**;
   - **Reply**, which sends a ready-made default message by whisper. It serves guilds that have no application system of their own.
4. **User friendly first.** Each new view gets an accessibility review.

## Owner's decisions (2026-12-01)

5. **One application per guild, and it can be withdrawn.** A player applies to the same guild only once. They can **withdraw** the application; after a withdrawal they can apply to that guild again only **one week** later.
6. **Blocking.** The GM and officers can **block** a player who spams applications. A blocked player can no longer apply to that guild.
7. **After a decline or an expiry** the player can **never** apply to that guild again.
8. **What a blocked player sees:** a notice in their Accord menu that they were **not accepted**.
9. **The block stops only applications.** A blocked player still gets the guild's public profile when they ask for it (`GPROF`, SPEC-25 §6).
10. **The block does not expire.** It lasts until an officer removes it; after **Unblock** the player can apply again under decisions 5 and 7.

## M22.1 — Application data and delivery
- Branch: `step/m22-1-data`
- Spec: SPEC-25 (its applications part, written here)
- Scope:
  - **The application.** It holds the character, class, level, roles and the message (required, with a length limit). It may add the language and the play times, as in Guild Finder.
  - **One application per player per guild** (owner's decision 5): the account is checked too, on the applicant's side and on the officers' side.
    - **Withdrawal:** the applicant withdraws a pending application; the officers' copy turns *withdrawn*. A new application to that guild is refused for **7 days** from the withdrawal, and the form says on which day it opens again.
    - **After a decline or an expiry** (owner's decision 7): a new application to that guild is always refused, and the form says so.
  - **Blocking** (owner's decision 6): a list of blocked players, written only by the GM and officers and synced among the officers. An application from a blocked character (and from the account, when known) never reaches the table: the officer's client that receives it answers *not accepted*, and a pending application of a player being blocked closes the same way. The applicant gets a notice in their Accord menu that they were not accepted (decision 8). The block:
    - does not stop the answers to their profile requests (`GPROF`, SPEC-25 §6; decision 9);
    - has no expiry: it lasts until **Unblock** (decision 10);
    - does not count as a decline: after Unblock the player can apply again once, with the 7 days after a withdrawal and no new application after a decline or an expiry.
  - **Delivery.** It goes by whisper to an online GM or officer, and is delivered again hours later if none is online (ported from Guild Finder's `Net/Delivery.lua`).
  - **Officers' copies.** They stay in sync over officer chat (from Guild Finder's `Net/InboxSync.lua`), with a summary kind of their own.
  - **Lifecycle.** Statuses, the applicant withdrawing, and expiry.
  - **Closing cases.** The applicant joins → accepted. The profile is switched off → pending applications are declined.
  - New SPEC-10 questions with proposed answers.
- Done when:
  - [x] A second application of the same player to the same guild is refused; an application sent while no officer is online reaches the first one who logs in.
  - [x] After a withdrawal a new application to that guild is refused for 7 days; after a decline or an expiry it is always refused.
  - [x] An application from a blocked player never reaches the table, and the player gets a *not accepted* notice; after Unblock they can apply again; a blocked player still gets the public profile.
- Done: SPEC-25 §15 and [ADR 0038](../adr/0038-guild-applications-through-a-discovered-member-to-the-officers.md); `Data/Applications.lua`, `Data/AppInbox.lua` (the officer sets `gapp` and `gblock`, summary `ap`), `Net/AppDelivery.lua` (the message `GAPPLY`: through the discovered member to an online officer, or held for the first officer who logs in); `Tests/test_applications.lua`. Open questions SPEC-10 Q224–Q229 and risk R56, applied as proposed. Switch `applications` off.

## M22.2 — Apply: the player's side
- Branch: `step/m22-2-apply`
- Spec: SPEC-25; ui-style §9
- Scope:
  - **Apply**, from the Discover panel: a short form with the message and the details, a confirmation, and a clear limit of one application per guild;
  - **My applications** in the guild-less home, with each status and a **Withdraw** button (with a confirmation that says a new application waits a week);
  - an accessibility review.
- Done when:
  - [x] The form cannot send without a message; the status follows the officers' answer; after Withdraw the guild's Apply button stays off for 7 days, with the date shown.
- Done: SPEC-25 §15.8; `UI/ApplyModel.lua` (what the button, the form and the list show, without frames), `UI/ApplyForm.lua` (the Apply area in the guild page's slot under the tags of M20.7, hooked with one call from `UI/Discover.lua`, and the two-step form: message, roles, language, then the confirmation), `UI/MyApplications.lua` (the page *My applications* in Guilds: status with icon and word, what comes next, Withdraw with a confirmation naming the day; the badge of unseen answers); a blocked player reads only *Not accepted*. Icons `assignment` (Apply, the page), `cancel` (Withdraw), `check` (Send application), `arrow_back` (Back). Accessibility review in SPEC-25 §15.8. `Tests/test_apply.lua`. Open question SPEC-10 Q233, applied as proposed. Switch `applications` off.

## M22.3 — The officers' applications table
- Branch: `step/m22-3-table`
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
  - [x] Whisper, Invite and Reply act only on an officer's click; a new application raises one toast for the officers online.
  - [x] Block and Unblock reach every officer's table; only the GM and officers can use them.
- Done: SPEC-25 §15.9; `UI/AppDeskModel.lua` (rows, filters, counts, the buttons that act only with `click`, the reply text, Archive, Block and Unblock, the notice of module `apps`) and `UI/AppDesk.lua` (the page *Applications* of Officers: sortable table, filter chips, six icon buttons, the dialogs of Decline, Block and Reply, the *Blocked players* list); `Compat.Guild.CanInvite` and `Compat.Guild.Invite`; the setting `account.settings.appReply` and the notice outputs `notify.apps` (toast on). Icons in `docs/specs/ui-icons.md`. Accessibility review in SPEC-25 §15.9. `Tests/test_app_desk.lua`. Open questions SPEC-10 Q234–Q236, applied as proposed. Switch `applications` off.

## M22.4 — In-game check and `v0.22.0`
- Branch: `step/m22-4-release`
- Scope:
  - `docs/checklists/M22.md`, and the switch `applications` turned on;
  - the wiki and both READMEs up to date.
- Done when:
  - [x] The checklist exists.
  - [ ] The in-game checks pass and the owner tags `v0.22.0`.
  - *Released (2026-12-02):* `v0.22.0` is tagged before the in-game checks, under the owner's standing approval for milestone tags (ADR 0020 update of 2026-11-25). The switch `applications` is on; the test files it touches and the traffic simulator passed (M22.4); the full suite and CI were not run (ADR 0012 point 9). Checklist: [docs/checklists/M22.md](../checklists/M22.md).
