# M18 — Guild group finder, simple like the game's

**Goal:** the guild group finder of M9 becomes as simple as the game's own *Looking For Group*, for guild members only. It sits in **one tab split in two**:
- **On the left, the active groups.** Each row shows the activity, the leader, the role slots filled or empty, and **Request to join**.
- **On the right, Create group.** You choose the activity, your role and whether you lead; the size and the roles wanted follow on their own. Once your group is listed, the create part shrinks to a short summary of your group, and the space it frees shows the **join requests**.

When a player asks to join, the leader gets a notice. The leader accepts and invites, or declines, and can add a message to either answer. The player gets a notice with the answer and the message.

The owner asked for it on 2026-11-27 and simplified it on 2026-11-30, after the game's finder (below). It builds on M9:
- the `groups` set, its requests (GAPP) and the late ask (GASK) of `Data/Groups.lua`;
- the instances and their sizes of `Data/GroupActivities.lua`;
- the private listing in the game's finder of M9.8.

`v1.0.0` was planned after M18; on 2026-11-30 the owner moved it to the end, after M22 (M23 since the renumbering of 2026-12-01; [ADR 0020](../adr/0020-one-version-per-milestone.md), update of 2026-11-30).

**Switched off until complete.** The new finder ships behind a new switch `groupfinder` in `AzerothAccord/Core/Features.lua`. The M9 finder stays as it is until the last step turns the new one on.

**Exit criterion:** in game:
- a leader creates a 5-player dungeon group as healer;
- a tank slot and three damage slots are then wanted, without the leader choosing them;
- a member of the right level sees the group, requests to join as tank with a message, and the leader gets a notice;
- the leader accepts; the invite goes out on the leader's click, and the member gets a notice;
- another member's request is declined with a message, which the member reads in their notice;
- a player outside the activity's level band sees the request switched off;
- a *Flex* group takes any role;
- a member still on an older Accord sees the group as a simple listing.

## Owner's decisions (2026-11-30): simple like the game's

These replace the earlier per-role design of 2026-11-27. Its level range per role, recommended classes and three-step form are dropped.

1. **One tab split in two.**
   - **Left:** the list of active groups.
   - **Right:** *Create group*.
   - **Once the player's group is listed** (owner, 2026-11-30), the create part **shrinks** to a compact summary of the group: the activity, the size, the slots filled or empty, *Edit* and *Delist*. The space it frees shows the **join requests**, with Accept and Decline, newest first.
2. **Like the game's finder.** The owner's screenshots of the game's *Looking For Group* are the model:
   - the player's roles as icon toggles on top;
   - a category, then the activities with their level band;
   - *Show all level ranges* (Accord's *Fits my level*, off);
   - a dense list of groups with the leader, the activity and the role icons.

   Accord improves on it with the request and answer below, the notices, and the guild-only scope.
3. **Request and answer.**
   - The player requests to join with **one role** (from the role toggles) and an **optional message**.
   - The leader gets a **notice** and sees the request in the right half. **Accept** marks it accepted, and the game's invite goes out on the leader's click, as in M9: no auto-accept, no auto-invite. **Decline** closes it.
   - Both answers can carry an **optional message**. The player gets a **notice** with the answer and the message.
4. **Creating a group:**
   1. the **activity**: category and instance, with its level band filled in from `Data/GroupActivities.lua`;
   2. **your role**;
   3. **whether you lead**. The leader receives the requests and sends the invites. The case of a creator who does not lead is SPEC-22's (M18.1), with the proposed answer: allowed only in a party whose leader runs Accord, who then receives the requests;
   4. an optional note.
5. **The size is automatic.** It is chosen among **5, 10, 20, 40** or **Flex**:
   - a dungeon gets 5;
   - a raid gets its own size from the game (10, 20 or 40);
   - any other activity starts at 5, and the leader can pick another size.
   - Each fixed size has its **roles template**, which fills the wanted roles minus the leader's role and the party already present:
     - 5: 1 tank, 1 healer, 3 damage;
     - 10: 2 tanks, 2 healers, 6 damage;
     - 20: 2 tanks, 4 healers, 14 damage;
     - 40: 4 tanks, 8 healers, 28 damage.
   - **Flex** varies from 2 to 40 with **no role rules**: any role may request, and the leader may change the count.
   - The leader may move a slot between roles. The exact templates are SPEC-22's, with the numbers above as the proposal.
6. **Level.** A group has the activity's level band, which the leader can narrow. Outside the band the request is switched off; *Show all level ranges* shows those groups anyway.

   There are no recommended classes and no specs: a wish such as "feral druid" goes in the leader's note.
7. **Filters** (decided on 2026-11-29, still valid):
   - the chips **All**, **Dungeon**, **Raid**, **Quest** and **PvP**;
   - **Fits my level** with its icon (`person_check`);
   - the three role buttons **Tank**, **Healer** and **Damage** (`role_tank`, `role_healer`, `role_damage`). They are the same toggles as the player's roles of point 2: one row of buttons both filters the list and sets the role of a request.
   - The detailed kinds (elite, farm, professions, help, other) show under All, and the create form keeps them under *Other*.
8. **Notices.**
   - Notice of the leader, on a request; of the player, on the answer.
   - The "new group for you" notice: on by default, only for a **new** group that fits the player's level and role, never on a change, and quick to mute.
9. **Compatibility.** Clients on an older Accord get and show a **simple listing**, so nobody is cut out.

The look follows the Material 3 rules of [ui-style §9](../specs/ui-style.md#9-the-material-3-rules-adr-0027): filter chips, icon toggles for the roles, a dense list with role icons, and the right half as a fixed side panel.

## M18.1 — Specification
- Branch: `step/m18-1-spec`
- Scope: a new SPEC-22 ("Cercagruppi di gilda"), in Italian, covering:
  - **The listing record.** The size (5, 10, 20, 40 or Flex) and the roles template; the leader's role and the "leads" flag; the level band. How a Flex listing stays valid for an M9 client, which reads `size`, `need` and `have`. The size limit.
  - **Request and answer.** GAPP gains an optional message on accept and on decline, with its length limit and the text rules of M9 (no control characters, no `|`).
    - What an older client does with the new field.
    - The wait before asking a group that declined again (M9's `DECLINE_WAIT`).
  - **The trust rules.** Only the leader writes the listing and answers. A request is checked against the band and a free slot on the leader's client too.
  - **The creator who does not lead** (decision 4.3).
  - **The views.** The split tab: the list on the left; *Create group*, or your own group with its requests, on the right. Plus the role toggles, the filters, the empty states and an accessibility review.
  - **The notices:** the request, the answer with its message, the new group for you, and how to mute each.
  - **What the game allows on Forever:** the invite on the leader's click; the private listing of M9.8.
  - **The traffic,** in the budget of SPEC-09 §7.
  - New SPEC-10 questions for what is still open, each with a proposed answer. Playstyle (the game's *Relaxed*, *Learning*, *Competitive*) is one, with the proposed answer: an optional chip of the listing.
- Done when:
  - [x] SPEC-22 is linked from the spec index; `tools/check_docs.py` passes.

## M18.2 — Sizes, roles templates and answers in the data
- Branch: `step/m18-2-data`
- Spec: SPEC-22
- Scope:
  - **The size.** Chosen from the activity (dungeon 5, raid from the game) or by the leader. The roles templates fill `need` minus the leader's role and the party; Flex has no role rules.
  - **The leader's role and the "leads" flag** in the listing.
  - **GAPP's optional message** on accept and decline.
  - **The simple M9 listing** for older clients, Flex included.
  - **The checks on a request:** the band, and a free slot for the role (any role in Flex).
- Done when:
  - [x] A dungeon listing gets 5 with 1/1/3 less the leader's role; a request outside the band or for a full role is refused on the leader's client too; an older client's tests still see the listing.

## M18.3 — The split tab and the group list
- Branch: `step/m18-3-list`
- Spec: SPEC-22; ui-style §9
- Scope:
  - **The tab split in two:** the list on the left, the right half kept for M18.4 and M18.5.
  - **The role toggles on top** (Tank, Healer, Damage), shared by the filter and the request.
  - **The chips** All, Dungeon, Raid, Quest and PvP, and *Fits my level*.
  - **One dense row per active group:** the activity and its band, the leader in their class colour, the size, the role slots as filled or empty icons (a count for Flex), the age, and **Request to join**.
  - **Request to join** asks for the role (preset from the toggles) and an optional message. It is switched off outside the band or with no free slot for the player's roles.
- Done when:
  - [x] *Fits my level* and the role toggles show only groups with a free slot for the player's level and roles; a request reaches the leader with its role and message.

## M18.4 — Create group, and your group's requests
- Branch: `step/m18-4-create`
- Spec: SPEC-22; ui-style §9
- Scope:
  - **The right half when the player has no listed group:** *Create group*, on one screen:
    - the activity (category, then instance, with its band);
    - your role;
    - *I lead*;
    - the size, set on its own and changeable to 5, 10, 20, 40 or Flex, with the roles it will look for;
    - the optional note;
    - "also list in the game's finder (private)" (M9.8).
  - **The right half when the player's group is listed:** the create part shrinks, and the requests take the space.
    - **On top, a compact summary** of the group: the activity, the size, its slots by role as filled or empty icons (members' class and level in the tooltip), *Edit* (which opens the create part again, filled in) and *Delist*.
    - **Below, the join requests**, newest first. Each shows the role, level, class and message, with **Accept** and **Decline**, each with an optional message. An empty state says that no request has come yet.
  - **The invite** goes out on the leader's click only.
  - **Raids of 20 and 40** stay readable: slots grouped by role, with counts.
- Done when:
  - [x] A dungeon group, a 40-player raid and a Flex group can be created.
  - [x] An accepted player appears in their slot.
  - [x] Accept invites only on the leader's click.
  - [x] A declined player receives the leader's message.
  - [x] With a listed group, the create part is a one-block summary and the requests fill the rest of the right half.
  - Checked by the offline tests only; the real client waits for M18.6.

## M18.5 — Notices
- Branch: `step/m18-5-notices`
- Spec: SPEC-22; SPEC-13
- Scope:
  - **The leader's notice** on a request: who, the role and the message, plus a button that opens the right half. The toasts of [SPEC-13 §3.7](../specs/SPEC-13-action-center-notices.md#37-toasts-turned-on-for-those-who-already-play-schema-5) carry this already; it now shows the message.
  - **The player's notice** on the answer: accepted or declined, with the leader's message.
  - **"New group for you":** on by default (done early, owner 2026-11-28). It fires only when a new group fits the player's level and roles, never on a change.
  - Each notice can be muted from the notice itself and from Settings.
- Done when:
  - [x] A change to an existing group sends no notice; muting stops the next ones; the answer's message shows in the player's notice.
  - Checked by the offline tests only; the real client waits for M18.6.

## M18.6 — In-game check and `v0.18.0`
- Branch: `step/m18-6-release`
- Scope:
  - `docs/checklists/M18.md`, and the switch `groupfinder` turned on: the M9 view gives way to the new one;
  - the full release check of `docs/checklists/release.md`, run again over everything;
  - the full test suite and CI back on (ADR 0012 point 9);
  - the wiki and both READMEs complete.
- Done when:
  - [x] The checklist exists ([docs/checklists/M18.md](../checklists/M18.md)); the switch `groupfinder` is on.
  - [ ] The in-game checks pass and the owner tags `v0.18.0`.
  - The full release check and `v1.0.0` moved to M22.7 (owner, 2026-11-30), then to M23.7 (2026-12-01).
  - *Released (2026-11-30):* `v0.18.0` was tagged before the in-game checks, under the owner's standing approval for milestone tags (ADR 0020 update of 2026-11-25). The full suite and CI ran again in M18.6; four traffic limits of the simulator (and two CI-only reds) are still red, as before M18.6, and are listed in [the M18 checklist](../checklists/M18.md). `v1.0.0` comes after M23 (owner, 2026-11-30; renumbered 2026-12-01).
