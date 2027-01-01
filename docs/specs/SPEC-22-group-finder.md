# SPEC-22: Guild group finder

Specification of milestone M18 ([roadmap](../roadmap/M18-group-finder.md)): the guild group finder of M9 ([SPEC-13 §6](SPEC-13-action-center-notices.md#6-guild-group-finder-m96m97)) becomes **as simple as the game's *Looking For Group***, for guild members only. A single tab, **split in two**: the active groups on the left, *Create group* on the right; when the player's group is published, the creation part shrinks to a compact summary and the space it frees shows the **requests to join**.

**The owner's decisions of 2026-11-30** ("as simple as the game's", PR #249 and #251) **replace** the per-role design of 2026-11-27: there is no longer a level range per role, no recommended classes and no three-step form. A wish such as "feral druid" goes in the leader's note.

**Exit criterion** (M18.6, in the game):

- a leader creates a group of 5 for a dungeon as a healer;
- a tank and three damage dealers are then sought, without the leader choosing them;
- a member of the right level sees the group, asks to join as a tank with a message, and the leader receives a notice;
- the leader accepts; the invitation starts from the leader's click, and the member receives a notice;
- another member's request is declined with a message, which the member reads in their notice;
- a player outside the activity's level range sees the request disabled;
- a *Flex* group takes any role;
- a member with an older Accord sees the group as a simple listing.

Code names, fields and interface texts are in English (with the Italian translation in `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). M18.1 writes only this specification: **no code changes**. **M18.2** writes the data (`Data/Groups.lua`, `Data/GroupActivities.lua`, `Compat.Group.Roles` and `Compat.Group.Leads`), behind the switch that is off; where the code taught something, the section says so (*In M18.2*).

## 1. Principles

The M9 rules apply as they are: GRP-01…GRP-07 ([SPEC-13 §6.1](SPEC-13-action-center-notices.md#61-principles), §6.5, §6.6) and LFG-01…LFG-07 ([SPEC-13 §7.2](SPEC-13-action-center-notices.md#72-rules)). In addition:

| # | Rule | What it means here |
|---|---|---|
| GFD-01 | **As simple as the game** | to create, the activity and one's own role are enough: the size and the roles sought come by themselves (§3.2, §3.3). No level per role, no recommended class, no specialisation |
| GFD-02 | **Only the leader writes and answers** | the listing is always written by the character who leads the game group (`author`, GRP-02); the answers to requests start only from their client. Whoever does not lead the group does not create (§5) |
| GFD-03 | **The invitation only from the click** | *Accept* invites in the leader's click handler, like GRP-07: Accord does not accept on its own, does not invite on its own and never converts the group to a raid |
| GFD-04 | **An older client is not left out** | every M18 listing stays a **valid** listing for an M9 client: new fields only optional, no new value in the fields M9 checks (`kind`, `status`, `why`, the keys of `need`), a record within the 384 B limit that M9 applies (§3.6); an M9 client shows it as a simple listing (§3.7) |
| GFD-05 | **The leader's client checks again** | a request is also checked on the leader's client: the level range from the game roster, a free slot for the role, the wait after a decline (§4.3); a disabled button on the applicant's client is not enough |
| GFD-06 | **Never through other addons** | like [SPEC-21](SPEC-21-professions-assistant.md) PRF-03: Accord does not read other addons or their messages |
| GFD-07 | **The same traffic** | no new set and no new summary: the `groups` set stays volatile (GRP-03), `GASK` stays as it is; the new fields cost a few bytes (§10) |

## 2. Modules, switch, local data

### 2.1 The `groupfinder` switch

All of M18 is behind a new switch, **`groupfinder`**, in [`Core/Features.lua`](../../AzerothAccord/Core/Features.lua), which **requires** `groups` (`Features.REQUIRES`, as `auctions` requires `econ`). It was **off** in steps M18.2–M18.5 and is **on from M18.6**, when the M9 view gave way to the new one. M18.1 writes it here; M18.2 adds it. The M9 tests (`Tests/test_groups.lua`, `Tests/test_groups_view.lua`) turn it off themselves: they check the M9 group finder, which is that of a client before M18.

- **Off**: the group finder is M9's in every respect. `Groups:Post` writes M9 records; the new fields (`lr`, `fx`, `ps`), and the new fields of `GAPP` (`m`, `w`, `a`) are not sent.
- **Always**, even when off: an M18 client **reads** the new fields of a listing and of a `GAPP` (it costs nothing and lets a client with the switch on be tried among the others).

### 2.2 Files

| File | What changes |
|---|---|
| `Data/Groups.lua` | automatic size, role templates, Flex, `lr`, `ps`, the request checks on the leader's client, the answer messages, the wait after a decline (M18.2); the notices (M18.5) |
| `Data/GroupActivities.lua` | the view categories (*Dungeon*, *Raid*, *Quest*, *PvP*, *Other*) and the size of each instance, as today |
| `Core/Compat.lua` | `Compat.Group.Roles()`: the role of each member of the game group (`UnitGroupRolesAssigned`, in the dump) and its leader (`UnitIsGroupLeader`) |
| `UI/Groups.lua`, `UI/GroupsFinder.lua`, `UI/GroupsModel.lua` | the tab split in two (M18.3 in `GroupsFinder.lua`, which replaces the three M9 pages only with the switch on; M18.4 in `UI/GroupsCreate.lua`, with its model `UI/GroupsCreateModel.lua`); the model remains what is tested without frames |
| `Locales/enUS.lua`, `Locales/itIT.lua` | the new texts |

### 2.3 Local data

| Key | What |
|---|---|
| `char.groups.declined[id][name] = time` | the leader: who was declined for their own listing, for the wait of §4.4; deleted with the listing |
| `char.groups.roles[name] = { r, at, joined }` | the leader: the role with which an accepted applicant joined, for the templates (§3.3) while they stay in the group. *In M18.2*: someone accepted but not yet in the game group keeps their place for `Groups.INVITE_WAIT` (**300 s**), then the place becomes free again; someone who joined (`joined`) and then leaves is forgotten |
| `char.groups.shifts[id] = { t, h, d }` | the leader: the slots moved between roles (§3.3), as a difference from the template; deleted with the listing or on a size change |
| `account.settings.groupFilter.roles` | the roles chosen in the top row (§7.2), as today (no schema step). *In M18.3*: the optional key `chosen` says the player chose them (even «none»); while it is missing and the list is empty the defaults of §7.2 apply, which are not saved |

The names are in the form of the files ([SPEC-11 §6.6](SPEC-11-data-trust.md#66-names-with-a-space)). None of these goes in the backup or travels, like `char.groups.apps` and `char.groups.mine` of M9.

## 3. The listing

### 3.1 The fields

The record stays that of [SPEC-13 §6.2](SPEC-13-action-center-notices.md#62-the-groups-set) (id `<leader GUID>:<n>`, `author` = the leader, `kind`, `act`, `min`, `max`, `size`, `need`, `have`, `note`, `meet`, `created`, `ends`, `status`, `why`), with **three new optional fields** under short keys (the limit of §3.6 counts every byte):

| Field | Type | Rule |
|---|---|---|
| `lr` | string | the leader's role: `t`, `h` or `d`. Written by every M18 listing; missing in an M9 listing |
| `fx` | boolean | `true` for a **Flex** group (§3.4); missing for a fixed size |
| `ps` | string | the play style, optional: `r` (*Relaxed*), `l` (*Learning*), `c` (*Competitive*); missing if the leader does not choose it ([SPEC-10](SPEC-10-risks-open-questions.md) Q99) |
| `la` | string | from issue #382: the leader's **other roles**, 1 or 2 letters among `t`, `h`, `d`, none twice and never `lr` ("hd"); missing if the leader chooses only one. The leader counts in `lr` and moves to one of `la` when the other members already hold all the places of `lr` and one of `la` has a free one (`Groups.PlaceLeader`, [SPEC-10](SPEC-10-risks-open-questions.md) Q250). An older client ignores it |

- **The owner's rule** (`Groups.ValidRecord`) accepts the three fields only with these values; an M9 record without them stays valid. An M9 client does not check them and keeps them as they are (§3.7).
- **The leader** is always the author of a listing (GFD-02): no field says so. (The M18 field `spec.leads` has not existed since 2026-11-30, §5.)
- **`meet`** (the M9 meeting point) is not in the new form: the meeting point goes in the note, as in the game. An M9 listing that has it shows it in the row tooltip.
- **`ends`**: the new form does not ask for the duration. A listing lasts the maximum M9 accepts, **4 hours** from `created`, and closes earlier with *Delist*, when it is full or when the leader leaves (§6.3 of SPEC-13).

### 3.2 The automatic size

The size is one of **5, 10, 20, 40** and **Flex**:

| Activity | Proposed size | What the leader can choose |
|---|---|---|
| dungeon (`dungeon`) | that of the `Data/GroupActivities.lua` table: 5 (10 for Blackrock Spire, which the M9 table has at 10 for the upper part) | the same, or Flex up to that size |
| raid (`raid`) | that of the table, which the game corrects at the first read (`maxNumPlayers` of `C_LFGList`, SPEC-13 §6.4): 10, 20 or 40 | the same, or Flex up to that size |
| quest, PvP and every other activity | 5 | 5, 10, 20, 40 or Flex (2–40) |

- As in M9, an instance does not accept a size larger than its own (`Groups:Post`, reason `size`).
- **An M9 size outside 5/10/20/40** (for example 3 or 15, which an M9 client can still publish) is shown as Flex, with the count (§3.7).

### 3.3 The role templates

Each fixed size has its **template** (proposal of the roadmap, [SPEC-10](SPEC-10-risks-open-questions.md) Q101):

| Size | Tank | Healers | Damage |
|---|---|---|---|
| 5 | 1 | 1 | 3 |
| 10 | 2 | 2 | 6 |
| 20 | 2 | 4 | 14 |
| 40 | 4 | 8 | 28 |

**The computation of `need`** (in `Groups:Post` and at every change of the game group), the same on every client that redoes it:

1. **who is already there**: the leader with their role (`lr`), plus every member of the game group with the role assigned by the game (`UnitGroupRolesAssigned`); for those without one (`NONE`), the role with which they joined from an Accord request (`char.groups.roles`); otherwise the only role of their class (`Groups.CLASS_ROLES`, for example *Hunter* = damage); otherwise damage;
2. for each role `need[r] = max(0, template[r] − present[r])`;
3. the free slots are `size − have`. If the sum of `need` exceeds them (a role has more present than the template), it is removed from damage, then healers, then tanks, until the sum equals the free slots. The sum is never smaller: every free slot has a role.

Example: dungeon of 5, leader healer alone → `need = { t = 1, d = 3 }` (zero keys are not written, §3.6). With a tank and another tank already in the group: present t 2, h 1; free slots 2 → `need = { d = 2 }`.

- **PvP has no tank** (issue #524, [SPEC-10](SPEC-10-risks-open-questions.md) Q328, decided 2026-12-20): for a listing of kind `pvp` the template is one **without tanks**, the tank slots of the table above becoming damage: 5 = 0 / 1 / 4, 10 = 0 / 2 / 8, 20 = 0 / 4 / 16, 40 = 0 / 8 / 32 (`Groups.PVP_TEMPLATES`, `Groups.TemplateFor(kind, size)`). It is read where the table above is: `NeedFor`, `PlaceLeader`, the move of a slot, and the places of the list (`GroupsModel`); a leader who is a tank still takes a damage slot, and may still move a slot to tanks. Nothing is new on the wire (`need` is the same field), so **a client of an older version counts a battleground group with the general template**: the same total of places, a wrong split among the roles.
- **Moving a slot**: the leader can move a slot from one role to another (in *Edit*, §7.7), always with the sum equal to the free slots. The move stays until the leader changes the size again; a change of the game group restarts from the template **plus the moves** of the leader.
- **Accepting** lowers `need` of the accepted role by one and raises `have`, as in M9 (SPEC-13 §6.6); when a member leaves the game group, the computation is redone.
- *In M18.2*: the computation is redone at every `GROUP_ROSTER_UPDATE` and `PARTY_LEADER_CHANGED` and at every cleanup step (60 s), and written only if `have` or `need` change, with the M9 wait (`REWRITE_GAP`). The leader moves slots with `Groups:Update(id, { need = … })`: the sum must equal the free slots, and it is saved as a move from the template (`char.groups.shifts`), so a change of the group keeps it.
- **Raids of 20 and 40**: the same computation; the view groups the slots by role with the numbers (§7.7).

### 3.4 Flex

A **Flex** group has `fx = true` and a size chosen by the leader from 2 to 40 (for an instance, up to its own): **no role rules**. Any role can ask; the leader changes the number whenever they like (*Edit*).

- **For an M9 client**, which reads only `size`, `need` and `have`, `need` stays valid and useful: the free slots `size − have` are divided among the roles, `t = floor(free / 3)`, `h = floor((free + 1) / 3)`, `d = the rest` (1 free: one damage; 2: a healer and a damage; 7: 2, 2 and 3). Thus the sum equals the free slots, the listing shows open while there is room, and an M9 client can ask with every role that has a slot (damage always, healer from 2 free, tank from 3).
- **An M18 client** with `fx = true` does not read the roles of `need`: it shows only the count (*4/10, any role*) and accepts any role while `have < size`. After every acceptance the leader's client rewrites the division.

### 3.5 The level range

A group has the **activity's range**: for an instance `min` and `max` of the table (`max` never above the game's maximum level); for the other activities from 1 to the maximum level. A new listing starts with that range. The leader can **narrow** it (raise `min`, lower `max`).

**From issue #549** (owner, 2026-12-03) in a **dungeon** the leader can also **raise `max` up to 60** (`Groups.DUNGEON_TOP`, never above the game's maximum level; `Groups.Limits`); `min` does not go below that of the table. **Raids stay as they were**: those of the game already end at 60 and are done at the maximum level, so for them there is neither widening nor warning (decision of this step). The rule applies when one writes or changes one's own listing (`Groups:Post`, `Groups:Update`); whoever receives only checks that the levels are between 1 and the game's maximum (`ValidRecord`, as since M9), so **even an older client accepts** a listing with `max` beyond the range: it shows it with those levels, without a warning, and cannot write a similar one.

**The «no experience» warning** (dungeons only; it never blocks anything):

- **the rule** (`Groups.NoXP`): a character gets no experience when even the tallest creatures of the dungeon, taken equal to the `max` of its range, are grey for them. `Groups.GrayLevel(level)` gives the highest creature level that is grey: for the **player's level** the game says so (`UnitQuestTrivialLevelRange("player")`: grey below `level − range`); for the other levels, which the game does not let one ask, the game rule from 1 to 60 (1–5 none; 6–39 `level − 5 − floor(level/10)`; 40–59 `level − 1 − floor(level/5)`; 60 `level − 9`). **[to verify]** on Forever ([SPEC-10](SPEC-10-risks-open-questions.md) Q266). Examples: The Deadmines (23) from level 31, Scarlet Monastery (45) from 57, Blackrock Depths (60) never;
- **where** (`Model.NoXPText`): under the level boxes (in the compact form above *Create*, if there is no other message there) and in the boxes' tooltip, when the chosen `max` reaches it or the leader's level is already beyond; in a row's tooltip; in the *Request to join* box for someone who gets none; for the leader in the tooltip of the request of someone who gets none. For someone beyond it the text speaks of them, to the others it says from which level.

- Outside the range the request is **disabled** (§7.5) and the leader's client declines it (§4.3).
- *Fits my level* (on by default, as today; it is the inverse of the game's *Show all level ranges*) hides the groups outside the range; off, they are shown with the request disabled.

### 3.6 The record size limit

Every client checks a `groups` record with `Config.EstimateSize` against `maxBytes = 384` ([SPEC-13 §6.2](SPEC-13-action-center-notices.md#62-the-groups-set)), both when it writes it and when it receives it (`Store`, reason `size`). An M9 client **rejects** a larger record: it does not see it at all.

**What a listing costs** (computed with the `EstimateSize` rules: a text is worth its length + 2, a number 8, each field 4 more than the key and the value; a GUID of 20 characters):

| Open listing | Without a note | Room for the note (384 minus the rest, minus 12 for the key) |
|---|---|---|
| M9 dungeon (`need` with the three keys) | 324 B | 48 characters |
| M18 dungeon (`lr`, `ps`, the zero keys of `need` removed) | 331 B | 41 characters |
| M18 Flex dungeon (`fx` added) | 344 B | 28 characters |
| written activity of 40 characters, M18 | 363 B | 9 characters |

**A finding of M18.1** ([SPEC-10](SPEC-10-risks-open-questions.md) R41): the M9 form promises a note of 80 characters and a meeting point of 40, but already in M9 a listing with a long note exceeds 384 B and `Groups:Post` answers `size`. The computation is from the code; it was not tried in the client.

M18 rules (proposal, [SPEC-10](SPEC-10-risks-open-questions.md) Q102):

- **The limit stays 384 B** in `v0.18.0` and `v1.0.0`, so every listing also reaches an M9 client (GFD-04).
- **The note gets the room that is left**: `Groups.NoteRoom(spec)` measures the record with `EstimateSize` and gives the characters left (at most `MAX_NOTE` = 80). The note counter (§7.6) shows that number and the form does not write beyond it; `Groups:Post` cuts the note to the room left instead of answering `size`.
- **Bytes are saved** where M9 allows: the zero keys of `need` are not written (M9 reads `need[r] or 0`), `ps` and `fx` only when needed, no `meet`.
- *In M18.2*: an open listing can be rewritten with one more key of `need` (a Flex that empties, a moved slot), and the closing adds `why` (*replaced* costs 19 B). For this `NoteRoom` measures the record **with all three keys** of `need`, and the closing and *full* write an empty `need` (with the switch on; an M9 client does not read `need` of a closed or full listing). So no rewrite exceeds 384 B. The room for the note is then a little smaller than the table above: with a GUID of 20 characters about **38** characters for a dungeon, 27 with the style, 25 for a Flex.
- Raising the limit (for example to 512 B) would cut out of the groups with a long note whoever still has M9: it is a choice for the owner for after `v1.0.0`, when nobody in the guild uses an Accord from before M18 any more.

### 3.7 An M9 client and an M18 listing, and vice versa

| Who reads | What they see |
|---|---|
| **M9 reads M18** | a valid listing: type, activity, levels, `size`, `need`, `have`, note. It ignores `lr`, `fx` and `ps`. A fixed group is seen with the true roles sought; a Flex with the division of §3.4. The M9 client asks with its M9 form (role with `need` > 0, comment), and the M18 leader treats it like every request (§4.3) |
| **M18 reads M9** | a listing without `lr`: the occupied slots are shown without a role (neutral icon, *Role unknown* in the tooltip), the roles sought from `need`; a `size` outside 5/10/20/40 is shown as Flex with the count; `meet` in the tooltip. Requests go to the M9 leader as in M9: its answers have no message |

The protocol version stays 1: the new fields are extra fields, which `Codec` lets through (it checks only the required fields) and which an old client does not read.

### 3.8 Changing the listing

- ***Edit***: reopens the creation part already filled in (§7.6). The size, the slots per role, the range, the note and the style are changed on the **same listing** (`Groups:Update`, which in M18 also takes `size`, `fx`, `lr` and `ps`), with the pending requests staying.
- **Changing the activity** publishes a new listing: the old one closes (`replaced`, as in M9) and the pending requests receive `full`. The button says so beforehand: *2 requests waiting will be closed.*
- ***Delist***: closes the listing (`closed`/`leader`), like M9's *Close*, and removes the game's private listing in the same click (LFG-05).
- **The leader changes**: when the game passes the lead to another (`PARTY_LEADER_CHANGED`, in the dump), the old leader's client closes its own listing (`closed`/`leader`: no new value of `why`, GFD-04) and tells them why (§8). The new leader, if they have Accord, can publish one of their own from *Create group* ([SPEC-10](SPEC-10-risks-open-questions.md) Q100).

## 4. Request and answer

### 4.1 The `GAPP` message

The M9 message ([SPEC-13 §6.5](SPEC-13-action-center-notices.md#65-applications-the-gapp-message)), only in `WHISPER`, priority `ALERT`, with **three new optional fields**:

| `k` | From → to | Fields |
|---|---|---|
| `apply` | applicant → leader | `r` = role (`t`, `h`, `d`), `c` = optional message (0–60 characters), `l` = level, as M9; new `a = 1`: "this client reads the answer's message"; from issue #382 `rs` = **all the roles** of the request in their order ("th"), only when there is more than one: `r` stays the first |
| `cancel` | applicant → leader | — |
| `accept` | leader → applicant | new `m` = optional message (0–60 characters); from issue #382 `r` = the role with which the leader takes a request of several roles (only to whoever sent `a = 1` and `rs`) |
| `decline` | leader → applicant | new `m` = optional message (0–60 characters); new `w` = why, when the decline is the client's and not the leader's: `level` (outside the range), `wait` (declined less than 10 minutes ago), `role` (a role the class does not do) |
| `full` | leader → applicant | as M9 (the listing filled up or closed); new `w = "role"`: the group is open but has no more room for that role |

- **Texts** (`c` and `m`): the M9 rules, the same `Groups.CleanText`: no control characters, no `|` (the game's escape sequences), one space between words, no spaces at the ends, at most **60 bytes** without cutting a character. An `m` that does not follow the rules is cleaned and, if empty, ignored.
- **An unknown `w`** is read as a decline without a reason.
- **Length**: with an id of 23 characters, `apply` and `decline` with a full message stay under the 200 B encoded of M9 (SPEC-13 §6.8).

### 4.2 What an older client does

- **An M9 applicant** receives `accept` or `decline` with `m`: `Codec` accepts the extra fields, and the M9 client reads only `g` and `k`. The answer arrives, **the message does not**. For this the M18 applicant sends `a = 1`: without `a`, the leader's message box stays off with the text *This player's Accord is older: the answer reaches them without a message.*
- **An M9 leader** receives an M18 request with `a`: it ignores it and answers as in M9, without a message. The M18 applicant shows the answer without a message.
- **`w`** never reaches an M9 client as a reason to read: for it, it is a `decline` or a `full` like the others.
- **Several roles** (issue #382, [SPEC-10](SPEC-10-risks-open-questions.md) Q251): an older leader reads only `r`, the first role of the request, and treats it as today; an older applicant sends one role only, which the new leader reads as a one-role request. The new leader accepts a multi-role request if **one** of them fits (the class does it and there is a free slot): it declines with `w = "role"` only if the class does none of them, and answers `full` with `w = "role"` only if none has room. With the switch off only the first role is sent.

### 4.3 The leader's checks (GFD-05)

The leader's client accepts a request only if all the M9 rules hold (GRP-06: sender in the roster and of another account, own and open listing, 10 `GAPP` per minute per sender, 40 pending requests per listing) **and in addition**:

1. **the range**: the sender's level in the game roster (the game's datum wins over the `l` field of the message, which stays as a fallback when the roster does not have it) is between `min` and `max`; otherwise `decline` with `w = "level"`, with no notice for the leader;
2. **the role**: it is one of those the sender's class (from the roster) can do (`Groups.CLASS_ROLES`); otherwise `decline` with `w = "role"`, with no notice;
3. **a free slot**: for a fixed size `need[r] > 0`; for Flex `have < size`; otherwise `full` with `w = "role"` (fixed) or `full` (Flex);
4. **the wait**: the sender has not been declined for this listing in the last 10 minutes (§4.4); otherwise `decline` with `w = "wait"`, with no notice.

The automatic answers of 1, 2 and 4 do not count among the pending requests and never carry a message from the leader.

*In M18.2* (`Groups:CheckRequest`): first of all the listing must be open (otherwise `full`, as M9); a level or a class that neither the roster nor the message gives does not block the request; a request already pending that changes to a role that no longer fits is removed, with the automatic answer. The leader writes the message only to whoever sent `a = 1` (`Groups:CanMessage`); without it, `m` is not sent.

### 4.4 The wait after a decline

M9's `Groups.DECLINE_WAIT` (**600 s**) stays: after a `decline` the applicant does not ask again for the **same listing** for 10 minutes (the button stays off with the time left), counted from when they received the answer. In M18 **the leader also counts it** (`char.groups.declined`, §2.3), from their click on *Decline*: a request within the wait receives `decline` with `w = "wait"`. A new listing by the same leader is another listing: the wait does not apply.

### 4.5 Accepting and declining

- ***Accept*** (with the optional message): the checks and the invitation of GRP-07 in the same click handler (`Compat.Group.CanInvite`, place in the game group, *Convert your party to a raid first.* for a group of 5 with `size` > 5, then `Compat.Group.Invite`); if the game refuses the invitation (`ADDON_ACTION_BLOCKED` / `_FORBIDDEN`, `Compat.Protected`, [SPEC-01 §5.1](SPEC-01-platform-architecture.md#51-protected-actions-and-the-whisper-and-invite-gateway-review-m-02-m-03-issue-455)) `Groups:Accept` answers `blocked`: no `GAPP accept` is sent, the request stays and a chat line says why and what to do (issue #455); otherwise `GAPP accept` with `m`; the computation of §3.3; `char.groups.roles[name]` = the accepted role.
- ***Decline*** (with the optional message): `GAPP decline` with `m`; `char.groups.declined[id][name]` = now.
- The message is written in a box under the request, which opens with the button (*Accept…* and *Decline…* open the box, *Send* answers; a direct click with Shift answers without a message). The invitation starts **only** from the click on *Send* or from the click with Shift: always a click of the leader.

*In M18.4*: in the *Accept* box the Enter key does **not** invite (it says *Click Send to invite.*); in the *Decline* one Enter sends, like *Send*. Esc closes both. The box is one at a time, the text stays while other requests arrive.

## 5. Creating without leading

**It is not possible** (owner, 2026-11-30): a player who is in a game group and does not lead it sees the form with ***Create*** disabled and the reason written above (*Only the group leader can list it.*). Alone, the player always leads.

Until `v0.18.0` (M18) whoever did not lead sent the leader with Accord a **proposal** (message `GPRO`, notice `groups.proposal`, *Review* / *Dismiss* band, *I lead* switch in the form; decision 4.3 and [SPEC-10](SPEC-10-risks-open-questions.md) Q100). All this was removed: nobody sends `GPRO` any more and the type is not registered, so a new client ignores the `GPRO` of an old client, like every unknown type; whoever sent it from `v0.18.0` stays pending until they withdraw it or it expires after an hour. `char.groups.proposal` left in the saved data is not read.

## 6. The trust rules, in brief

| What | Who | Where it is checked |
|---|---|---|
| writing, changing, closing the listing | only the leader, first hand (GRP-02, GFD-02) | the owner's rule and `firstHandOnly` of `Store`, on every client |
| answering a request | only the `author` character (GRP-05) | the applicant's client accepts an answer only from them and only for a request it sent |
| the range and the slot | the applicant before sending, the leader on receiving (GFD-05) | §4.3 |
| the invitation | the leader's click (GRP-07, GFD-03) | `Groups:Accept` only from the click handler |
| another player's texts (note, messages) | anyone | `Groups.CleanText` before showing them; no `|` ever reaches the screen |

## 7. The view

A single tab, *Groups* in the **Events** destination (id `groups`, renamed on 2026-12-19) ([ui-style §9.11](ui-style.md#911-navigation-two-levels-owner-2026-11-27), row 4): with the switch on the three M9 pages (*Groups*, *Post a group*, *My group*) become **a page split in two**. The style follows the Material 3 rules of [ui-style §9](ui-style.md#9-the-material-3-rules-adr-0027): filter chips, icon toggles for the roles, a dense list with the role icons and the right half as a fixed side panel.

### 7.1 The split page

- **On the left (about 60%)**: the roles row, the filters and the list of active groups (§7.2–§7.4).
- **On the right (about 40%)**, a fixed side panel with its own background (`surface-container`):
  - without a published group: ***Create group*** (§7.6);
  - with one's own group published: the compact **summary** at the top and the **requests** below (§7.7).
- **Narrow window** (below the width at which the right half drops under 280 px): the right half becomes a second tab of the page (*Find* / *My group*), with the number of pending requests on the name, like the M9 tabs.

*In M18.3*: the right half is there but empty (M18.4 fills it). It takes 40% of the page, never so much as to leave the list less than 480 points; when it would be left with less than 280 (page under 772 points) it is not drawn and the list takes the whole width. The second tab *Find* / *My group* arrives with M18.4, when it has something to show. `ShowMine`, `Compose` (Quests page) and the `form` and `mine` pages lead to the single page; the activity written by `Compose` waits for the M18.4 form.

*In M18.4*: the right half is full, and in a narrow window a row of two chips, *Find* and *My group* (with the number of requests), chooses which half is seen. The empty page with no groups offers *Create group*.

### 7.2 The roles at the top

Three icon toggles, **Tank**, **Healer** and **Damage** (`role_tank`, `role_healer`, `role_damage`, filled when on), each with its tooltip, like the roles row of the game's *Looking For Group*. A single row does two things (owner's decision 7):

- it **filters** the list: with at least one role on, the groups with a free slot for one of the roles on are shown (Flex: every role);
- it **sets the role of the request** (§7.5).

All three are there for every class (owner, 2026-11-29); a role the class does not do stays on for filtering but is not offered in the request ([SPEC-10](SPEC-10-risks-open-questions.md) Q103). The default, at first opening: the roles saved in the game's Group Finder (`C_LFGListRoles.GetSavedRoles`), otherwise those of the class. They are saved in `account.settings.groupFilter.roles`.

From issue #382 the three toggles are **round, in the colours of the game's roles** (blue tank, green healer, red damage, `Assets.ROLE_COLORS`, [SPEC-10](SPEC-10-risks-open-questions.md) Q252): off the colour is dimmed, on it is full with the white icon; the role icon remains the sign that does not depend on colour (colour modes included; Normal mode does not change).

### 7.3 The filters

As decided on 2026-11-29: the chips ***All***, ***Dungeon***, ***Raid***, ***Quest*** and ***PvP***; ***Fits my level*** with the `person_check` icon; the roles row of §7.2.

**From issue #382** (owner, 2026-12-02): no more *All* and no *All activities* menu. The types are **check filters with their icon** (*Dungeon* `skull`, *Raid* `dragon`, *Quest* `menu_book`, *PvP* `swords`, like `groupkind` in [ui-icons](ui-icons.md)), several can be ticked together and **no tick shows everything**; *Fits my level* is a filter of the same kind. The control is the shared chip (`Widgets.Chip`), which issue #390 makes a tick without background or border across the addon. The activity chosen for the session stays in the model (*Show all* uses it), with no menu to show it. The detail types (*Elite*, *Farming*, *Professions*, *Help*, *Other*) are seen with *All*; in the form they sit under *Other*. The text search and the chosen activity are valid for the session, as in M9.

### 7.4 The list

A dense row per active group, the most recent at the top:

- the **activity** (type icon and name) and its **range** (*13–18*);
- the **leader** in their class colour, with the name written (never the colour alone);
- the **size** and the **slots per role**: a filled icon per slot, white if free and in the role colour if occupied (issue #557), grouped by role; for a 20 or a 40 one icon per role with the number (*Healer 3/8*); for Flex the count (*4/10*) with *Any role*;
- the **style** (*Relaxed*, *Learning*, *Competitive*), if there is one, as a small chip;
- the **age** (*12 min*);
- ***Request to join***, or the state of one's own request: *Requested as tank, waiting* with *Withdraw*, *Accepted: watch for the invitation*, *Declined* with the time of the wait.

The row tooltip has the note, the meeting point of an M9 listing and the members already present with class and level when the leader has them in the group. Closed ones stay grey for 10 minutes, as in M9, **except those taken off the list** (`closed`/`leader`: *Delist*, or the group lead passed to another): they leave every list at once, from the leader and the other clients as soon as the closing arrives (issue #548, owner 2026-12-03). The record stays 10 minutes, so the closing propagates; whoever had a pending request receives the `groups.answer` notice (§8).

*In M18.3*: the row is a `Widgets.DataTable` row 44 high, on two lines of text: above the activity with the range, below the leader, the style, the age and the state. The sortable columns are the activity, the slots (by free slots) and the age; the age has its own column when the table is at least 580 points wide, otherwise it sits below, after the leader. With roles on, only open listings with a slot for one of them remain, **plus** one's own and those to which one asked to join (so the answer stays visible; *Fits my level* does not remove them). From issue #557 a free slot is the role icon filled and **white**, an occupied one is filled in the role colour, on a dark background; only in the colour vision modes is the free slot also empty ([ui-style §9.10](ui-style.md#910-icons-material-symbols-owner-2026-11-27)). The occupied slots per role are the template minus the roles sought, adjusted so that they sum to `have`. An M9 listing of 20 or 40, or of a size without a template, shows the numbers of the roles sought. The listing does not carry the member list: the tooltip shows them only when one's own client is in that game group; the leader has class and level there.

### 7.5 *Request to join*

The click opens, under the row, a small box:

- the **role**, already chosen: the first role on at the top that the group has free and the class can do; it is changed among the free roles the class can do (Flex: all those of the class);
- the optional **message** (0–60 characters, with the counter);
- ***Send***; Esc closes.

The button is **disabled**, with the reason in the tooltip, when: the level is outside the range (*Your level is outside 13–18.*); there is no room for any role the class does; it is the group of one's own account; the leader is offline; the wait after a decline is not over (*You can ask again in 6 min.*); there are already 3 pending requests (M9).

*In M18.3*: the box is a card that floats under the row (above, near the bottom), also with *Cancel*; the focus goes to the message, so Enter sends and Esc closes. If the row leaves the screen or no longer accepts requests, the box closes (and says why).

**From issue #382**: the request can offer **several roles** (*I can tank or heal*). In the box the offered roles are toggles in the role colours that are switched on and off one by one (the last one on stays); already on are those on at the top that the group has free, otherwise the usual preference. The message carries `rs` (§4.1); the row says *Requested as Tank / Healer, waiting* and, after acceptance, *Accepted as Healer*.

### 7.6 *Create group*

On a single screen, from the top (as since 2026-11-30, owner's requests):

1. **the activity**: a **menu with icons** for the category (*Dungeon*, *Raid*, *Quest*, *PvP*, *Other*), then the instance with its range (the instances suited to the player's level at the top, as in M9); for the other categories a text of 1–40 characters (for *Other* also the menu, with icons, of the detail type);
2. **one's own role**: **three round buttons** (*Tank*, *Healer*, *Damage*) in the colours of the game's roles; from issue #382 **more than one can be switched on** when the class does them (the last one on stays; the leader counts in the first, the others go in `la`, §3.1); those the class does not do are **off** and the tooltip says so in red (*Your class cannot take this role.*); the names of the chosen ones are written beside;
3. **the size**, already chosen (§3.2), in **round buttons**, with the roles it will seek (*Looking for 1 tank, 3 damage*); it is changed among those allowed;
4. the **range**, already that of the activity, which can be narrowed; for a dungeon the maximum can be raised up to 60, with the «no experience» warning (§3.5, issue #549);
5. the **style**, optional: *Relaxed* (`local_cafe`), *Learning* (`school`), *Competitive* (`emoji_events`), none on, a second click removes it; where the three chips with icon and name do not fit in a row they become round buttons with the name of the chosen one beside;
6. the optional **note**, with the counter of the room left (§3.6);
7. *Also list privately in the game's Group Finder* (M9.8, with the tooltip of LFG-06), only for dungeons and raids with a game activity and only for whoever leads;
8. ***Create*** (§5).

**The form is always on screen**: no scrolling and no *More below* button. It takes the first shape that fits in the right half: with the title and the block names; without the title; **compact**, even at the minimum window (720×460): without the names (they stay in the tooltips and in the text of the note box), role and range on the same row, the roles sought next to the size (in figures with the number where words do not fit), style in round buttons, the game's Group Finder as a round button (`group_eye`) next to *Create*, and in a half at least 440 points wide category and activity on the same row. The answer to a click takes the place of the row above the button.

With *Edit* (§3.8) the same screen returns filled in, with ***Save*** and ***Cancel***, and in addition the slots per role: three counters in a row, with the sum equal to the free slots (*1 slot left to place*).

**From issue #382**: the category and the activity sit **on the same row** as soon as the half is at least 300 points wide (the category takes about a third, between 112 and 170 points, the activity the rest) and widen with the panel, without the fixed width of 256; the instance menu **filters as you type** (a field at the top of the menu takes the keyboard when it opens, Enter takes the first choice, Esc closes: `Widgets.Select` with `filter`). From the Quest page (issue #383) *Find a group for this quest* opens the form with the type *Quest*, the quest as the activity, the quest's ideal range (inside that of the activity) and the character's role: only *Create* remains to be pressed.

*In M18.4* (superseded on 2026-11-30, below): a single role, among those of the class. *I lead* is an always-locked switch, which says what happens (on when alone or as leader, off otherwise): there is nothing to choose. When the window is low the form **does not** use a scrolling frame (it would cut the menus): the wheel or the *More below* / *Back to top* button moves it one block at a time, and the *Create* button stays fixed at the bottom with the reason written above when it is off. Changing the activity in *Edit* turns *Save* into *Replace my group*, with the warning and the number of requests that close. The proposal of §5 is a band above the right half (*Review*, *Dismiss*; for whoever sent it *Withdraw*, then *OK* after the decline). *Compose* of the Quests page fills the form even over a published group, with *Cancel* to go back.

**PvP: the battlegrounds of the client (issue #524, review I-29).** For the *PvP* category the activity row has, beside the typed text, a **menu with filter** (*Pick a battleground*) of what the client lists: `GetNumBattlegroundTypes` and `C_PvP.GetBattlegroundInfo(index)` (both in the Forever dump: `name`, `maxPlayers`, `mapID`, `gameType`, `isRandom`), read when the form is drawn, in the client's order and language, nothing added by Accord (`GroupActivities:Pvp()`). A pick writes the **name as the activity text** and sets the size: the battleground's `maxPlayers` when it has a role template (10, 20, 40: the roles of §3.3), otherwise **Flex** with that number (15); the leader may change it as for any other activity. The typed text stays editable and is used as it always was; a client that lists no battleground has no menu and the form is the one before. Nothing is new on the wire: the record is the same `kind = "pvp"` with `act` the name, so **a client of an older version shows the listing as the typed text**; and whether a listing is valid (`Groups.SizeAllowed`) still does **not** depend on the list of the client that checks it: any size with a template or Flex. **Arenas** are offered only if the client lists them among the battlegrounds (`gameType`); nothing else is assumed [to verify in the game: whether Forever lists arenas or training grounds there, and with which `gameType`]. **A battleground group has no tank** (SPEC-10 Q328, decided by the owner on 2026-12-20): its roles come from the template of §3.3 without tanks, healers and damage only.

### 7.7 One's own group and the requests

When the player's group is published, the creation part shrinks to **one block** at the top:

- the activity and the range, the size;
- the **slots per role**, coloured if occupied and white if free, as in the list (§7.4; class and level of the members in the tooltip); for a 20 or a 40 grouped by role with the numbers; for Flex the count;
- ***Edit*** and ***Delist***, plus the button of the game's private listing (M9.8).

Below, the space that remains is for the **requests**, the most recent at the top. Each shows the name in the class colour, the role icon and name, the level, the class, the message and the age, with ***Accept*** and ***Decline*** (§4.5). From issue #382 a request of several roles shows them all (*Tank / Healer*) and the *Accept* box asks with which to take it, among those that still have a slot (the first of the request that has one already chosen); the chosen role goes to the applicant with `accept` (§4.1). The number of pending requests also sits on the destination's name, as in M9, and in the Action Center (provider `groups`, one row per request).

*In M18.4*: the request is a card with name, role with icon, level and class, the message on at most two lines (whole in the tooltip), the age and the two buttons; the wheel scrolls the list, and when they do not all fit a count (*1-2 of 5*) says where one is. Under 360 points of height the summary is **compact** (without the slot icons and without the note, which goes in the tooltip) and, if the answer box does not fit, it takes its place while open. The place of whoever is accepted is seen at once, even while the rewrite of the listing waits for M9's 10 seconds (`Groups:Pending`). The summary tooltip lists the leader, the members of the game group and whoever is invited and not yet in, with class, level and role. A full group stays in view (filled `group` icon, *Create another*) until the leader creates another or the listing leaves the list.

### 7.8 The empty pages

With the icon, a line of text and, where there is one, the action (the empty-pages scheme of the usability round):

| Where | Text | Action |
|---|---|---|
| list with no groups | *No guild groups right now.* | *Create group* (moves the focus to the right) |
| list with no groups because of the filters | *No groups match your filters.* | *Show all* (switches off the filters, not *Fits my level*) |
| list with *Fits my level* and only groups of other levels | *No groups for your level. Switch off Fits my level to see all.* | — |
| requests of one's own group | *No requests yet. Members who ask to join will appear here.* | — |
| before the `GASK` answer | *Asking the guild for open groups…* (at most 5 s) | — |

**Loading (#556)**: in the seconds of the query, and only if the page has no listing, the list shows the hourglass (`hourglass_top`, which pulses; still with animations off) and the *Create group* form does not appear yet; in the narrow window the *My group* half shows the same sign. One's own group and a form requested from another page do not wait. The form waits only when the page opens, never after it has appeared. No later redraw closes an open menu or changes what the player is choosing.

*In M18.3*: the *Create group* action of the empty page arrives with M18.4, which puts the form on the right. *Show all* also clears the chosen activity and the search.

### 7.9 Accessibility (review of M18.1)

- **Never colour alone**: the leader and the applicants have the name written besides the class colour; an occupied and a free slot differ by colour (white or role colour) and, in the colour vision modes, also by **shape** (filled or empty icon); the numbers are also written (*2/5*); the state of the request is a sentence.
- **Never the icon alone**: every role, type and style icon has a tooltip; in the requests the role has icon **and** name; the buttons have text.
- **Contrast**: the colours come from the theme tokens of [ui-style §9.1](ui-style.md#91-colour-roles), with the checks of `Tests/test_theme.lua`; the grey text of the closed ones stays above the theme's minimum contrast.
- **Targets**: the role toggles and the buttons of a row have at least the small height of Accord's buttons (`Widgets.HEIGHT.small`), with space between one and the other, even in the dense list.
- **Keyboard**: in the message boxes Enter sends, Esc closes, Tab moves to the next field; the focus returns to the row after sending.
- **Text**: the rows follow the text size chosen in Settings; long names are cut with dots and read whole in the tooltip.
- **Notices**: a notice stays in the history after the toast, the toast stops under the mouse ([ui-style §9.12](ui-style.md#912-on-screen-notices-owner-2026-11-29)), and the message of a notice is read whole in the history.
- **Motion**: no animation beyond those of the theme.

**Review of M18.3** (on the list, in tests; not in the game):

- **contrast**: the texts use `text-1` and `text-2` (grey `text-3` only in the closed ones) and `on-secondary-container` on the chosen row, where the tonal button has a ring to stand out from the background; the tokens are those `Tests/test_theme.lua` checks in the three themes;
- **targets**: chips, row buttons and box buttons 32 high, rows of 44 (12 points between two buttons);
- **tooltips**: the row (slots in words, style, note, the leader's message), the three roles, *Fits my level*, and the reason on a disabled *Request to join*, which answers to the mouse even when disabled;
- **keyboard**: Enter and Esc in the box; with the view closed, the focus is released;
- **empty pages**: the four of §7.8;
- **small windows**: at the minimum width (about 608 points of page) the list has the whole page, the filters wrap and the box, which floats, can cover them.

**Review of M18.4** (on the right half, from the code and in tests; not in the game):

- **contrast**: texts in `text-1` and `text-2` on `surface-1`, `surface-2` and `surface-3`, warnings in `warn`: theme tokens checked by `Tests/test_theme.lua`; `text-3` only in the empty page icon;
- **targets**: chips, buttons, plus and minus icons and toggles at least 32 high; only one filled button (*Create* or *Save*): the *Send* of *Request to join* became tonal;
- **never colour or icon alone**: the roles have icon and name, the slots the numbers, the icon-only buttons a tooltip;
- **reasons**: a disabled *Create* always says why, in words, above the button;
- **keyboard**: Enter and Esc in the boxes (Enter does not invite), the focus on the message at opening. There is **no** Tab order between the form fields nor mouse-free use of chips and buttons, as in the rest of Accord;
- **small windows**: at the panel's minimum width (256 useful points) the rows wrap; below the right half's threshold the two halves are the *Find* and *My group* tabs with the number of requests. That the longest Italian texts fit is **[to verify]** in the game.

### 7.10 The icons (owner, 2026-11-30)

The owner chose these icons on 2026-11-30, all from **Material Symbols Rounded**, like every Accord icon ([ui-style §9.10](ui-style.md#910-icons-material-symbols-owner-2026-11-27)). They are all already in the atlas: `group_eye`, `group_remove` and `person_cancel` arrived with the usability round, the others were already there (`tools/make_icons.py`, empty and filled).

| Where | Icon | Notes |
|---|---|---|
| the group finder (*LFG*): its notices and its toasts | `group_eye` | since 2026-11-30 the destination on the sidebar had `group`, so as not to repeat the group finder icon; since 2026-12-19 it is called Events and has `calendar_month` ([ui-style §9.11](ui-style.md#911-navigation-two-levels-owner-2026-11-27), row 4) |
| *Create group* (§7.6): the title of the right half and the *Create* button | `group_add` | |
| a list row with a published and open group (§7.4), and the summary of one's own group (§7.7) | `group` **empty** | |
| a **full** group (`full`), in the list and in the summary | `group` **filled** | |
| *Delist* (§3.8), that is, removing one's own group from the list | `group_remove` | |
| *Accept*, which **invites** (§4.5) | `person_check` | |
| *Decline* (§4.5) | `person_cancel` | |

- **Never the icon alone** (§7.9): every button has the text beside the icon, and a full row also says *Full* in words. The difference between an open and a full group is not entrusted to the icon fill alone.
- **Two points to confirm** ([SPEC-10](SPEC-10-risks-open-questions.md) Q104):
  - the two `group` entries (a published group and a full group) have the same name in the owner's list: here they are read as empty = published and filled = full;
  - `person_check` is also the icon of the *Fits my level* chip (§7.3, decision of 2026-11-29). Proposal: both are kept, because the chip and the *Accept* button sit in different parts of the tab and each has its own text.
- `person_add` (adding a friend from the Battle.net or Discord contacts) does not belong to the group finder: it belongs to the contacts of [SPEC-05](SPEC-05-roster-alts-contacts.md).

## 8. The notices

The types of the `groups` module of `Notify` ([SPEC-13 §3.2](SPEC-13-action-center-notices.md#32-modules-kinds-and-switches), §6.10), with the toasts of [SPEC-13 §3.7](SPEC-13-action-center-notices.md#37-toasts-turned-on-for-those-who-already-play-schema-5) and of [ui-style §9.12](ui-style.md#912-on-screen-notices-owner-2026-11-29):

| Type | To whom | When | Text (English) | Default |
|---|---|---|---|---|
| `groups.queue` | the player | a battleground or arena **queue is ready** (`UPDATE_BATTLEFIELD_STATUS`, `GetBattlefieldStatus(index)` says *confirm*; once for each match that becomes ready, #524, `Data/QueueNotice.lua`) | *Your queue for Warsong Gulch is ready: accept it or leave it in the game.* No button: the game's own popup is where it is answered | on (`alert`); the **sound is the module's output, off by default** |
| `groups.applicant` | the leader | a new request, or one that changes role | *Bob wants to join as healer: "can stay two hours"* (without a message, without the second part); the toast button is *Open*, which opens the right half | on (`alert`) |
| `groups.answer` | the applicant | the leader's answer | *Ann accepted you: "meet at the gate"*, with *Watch for the invitation.*; *Ann declined: "we need more damage"*; with `w`, the reason (*Your level is outside the group's range.*); if the listing is taken off the list with the request pending, *Ann's group was taken off the list.* (also with `groupfinder` off) | on (`alert`) |
| `groups.match` (*New group for you*) | anyone | a **new** group that suits the level and has a slot for one of the roles on at the top (among those of the class); **never** for a change | *New group for you: The Deadmines (Ann)* | on (from migration 5) |
| `groups.leader` | the old leader | the game passed the lead to another (§3.8) | *You no longer lead the group: your listing is closed.* | on (`normal`) |
| `groups.game` | the leader | as M9.8 | as M9.8 | on |

- **The message** of another player is shown in quotation marks, cleaned with `Groups.CleanText`, whole in the history and, if needed, cut with dots in the toast.
- ***New group for you*** looks at a listing only once, when it sees it open (as M9: the first time only the snapshot, at most one every 5 minutes, held during quiet hours and in combat). If the roles at the top are all off, the class roles apply.
- **Muting**: every notice is muted **from the notice itself** and from **Settings**:
  - the toast and the history row have an icon button (crossed-out bell, with the tooltip *Stop these notices*) that switches off that type (`settings.notify.groups.off.<type> = true`) and says so with a short toast: *Group notices of this kind are off. Settings can turn them on again.*;
  - in Settings, the notices section has a switch for every type of the table, as today.
  A type that is off stays in the history as *muted* (NTF-01); `groups.match` off does not count in the login summary (`optIn`, as today).

*In M18.5* (all behind `groupfinder`; with it off the notices are M9's):

- **Texts**: `applicant` without a message stays the M9 sentence. `answer` without a message and without `w` as well; the reason is *Ann's group: your level is outside the group's range.* (and similar for `role` and `wait`). A `full` with `w = "role"` also notifies the applicant (*Ann's group: no free slot for your role any more.*); a `full` without `w` (full or closed listing) does not, except the listing taken off the list (§8, above). Every answer is a notice of its own (the key has the time).
- ***New group for you*** reads the slots like the list (Flex: every role). The saved type chips and the limit of one every 5 minutes apply as in M9. If the roles on are only roles the class does not do (chosen by the player), it does not notify. An *Edit* that changes the activity publishes a new listing (§3.8), which can therefore notify.
- **Muting**: the button is there for every type of the `groups` module, on the toast and in the *muted* column of the *Notices* row (icon `notifications_off`, new in the atlas: the game must be restarted). The notices of the same type still pending, even held or grouped after login, become *muted* and their boxes disappear. In Settings the `leader` switch is seen only with `groupfinder` on.
- **Window closed**: the notices originate in `Data/Groups.lua` and do not depend on the view; *Open* and the click open the window on the right half.
- After login the NTF-05 window applies ([SPEC-13 §3.5](SPEC-13-action-center-notices.md#35-flood-protection)): in the first minutes even a request comes out grouped at the end of the window.

## 9. What the game allows on Forever

| What | Forever 1.60.1 dump | Use in M18 |
|---|---|---|
| inviting | `C_PartyInfo.InviteUnit`, `C_PartyInfo.CanInvite`, `UnitIsGroupLeader` (in the dump; the old global `InviteUnit` is not) | only from the leader's click (GRP-07); whether it works from an addon and inside an instance during the chat lockdown **[to verify]** (M9.10 checklist, again in M18.6) |
| converting to a raid | `ConvertToRaid` | **never** called: the text *Convert your party to a raid first.* |
| the group's roles | `UnitGroupRolesAssigned` (in the dump) | the present of §3.3; whether in Forever's game a hand-made group has assigned roles, or only `NONE` **[to verify]** (R42) |
| the leader change | `PARTY_LEADER_CHANGED`, `GROUP_ROSTER_UPDATE` (in the dump) | §3.8 and the computation of §3.3 |
| the applicant's level and class | `GetGuildRosterInfo` (in the dump), Accord's roster | §4.3 |
| from where no experience is gained (issue #549) | `UnitQuestTrivialLevelRange` (in the dump), only for a present unit: for one's own level | §3.5; for the other levels the game rule 1–60, **[to verify]** (Q266) |
| the game's private listing | `C_LFGList.CreateListing` with `isPrivateGroup` (M9.8) | as M9.8, LFG-01…LFG-07 unchanged: from the click on *Create* or on the summary button; for raids of 10, 20 and 40 the game activity with the same `mapID` |
| the play style | `LfgListingCreateData.playstyle` and `generalPlaystyle` (types `LFGEntryPlaystyle`, `LFGEntryGeneralPlaystyle`, the values are not in the dump) | it is **not** sent to the game: LFG-01 wants a game listing with nothing but `isPrivateGroup`. The style is only an Accord field (`ps`) |

The requests that arrive from the game's Group Finder are handled in the game's window, as in M9.8: Accord sees only `have`.

## 10. Traffic

Within the budget of [SPEC-09 §7](SPEC-09-quality-release.md#7-shared-traffic-budget-m10): **the average limit does not rise for M18.**

- **Listings**: every write costs at most ~35 B more (`lr`, `fx`, `ps`) and a few bytes less (the zero keys of `need`, no `meet`). The pace stays M9's (one rewrite every 10 s at most, merged); the computation of §3.3 after a change of the game group goes through the same wait.
- **`GAPP`**: answers with a full message cost ~62 B more; the automatic answers of §4.3 are one per wrong request, within the M9 limits (10 per minute per sender).
- **`GASK`**: unchanged; with records ~10% bigger the answer with 49 open listings goes from 12.6 KB to about 14 KB for the whole guild, under the 16 KB limit of SPEC-13 §6.8.
- **Estimate**: in the M9.6 simulator (`Tests/test_groups.lua`, 50 clients) listings cost 62 B/min on average during logins and logouts and 4 B/min at steady state; M18 adds less than 10%, that is less than 7 B/min. **M18.2 measures it** with the same simulator and writes the number here; if it does not fit the limit, it is first reduced (fewer rewrites), then the owner is asked.
- **Measurement of M18.2** (the same simulator, 50 clients, 50 open listings, the same random sequence; all the group finder traffic, requests and `GASK` included): in the 45 minutes of logins, logouts, rewrites and requests the average goes from **134 to 146 B/min** per client (+12 B/min, +9%), the busiest client from 206 to 286 B/min; at steady state it stays **35 B/min** on average and 62 for the busiest; an answer to `GASK` with 49 listings goes from 12.6 to **13.3 KB** for the whole guild. All under the test limits (400 and 2048 B/min in motion, 100 and 200 at steady state, 16 KB for `GASK`): **the limit does not rise**. The +12 B/min exceed the estimate of 7 because the listings of the measurement have longer notes (the room that is left) and more automatic answers; they stay under 10%.

## 11. Tests per step

| Step | Test |
|---|---|
| M18.2 | `Tests/test_groups.lua`: size from instance and from choice; the templates and the computation of §3.3 (leader alone, group with one more role, members without a role); Flex and its division for M9; `ValidRecord` with `lr`, `fx`, `ps` (and wrong values); the limit of §3.6 and `NoteRoom`; `GAPP` with `m`, `w`, `a` and a simulated M9 client that ignores them; the checks of §4.3 and the leader's wait; whoever does not lead does not publish; the switch off writes M9 records; the traffic simulator |
| M18.3 | `Tests/test_groups_view.lua`: the split page, the roles row that filters and sets the role, the chips, *Fits my level*, the row of a fixed group, of a 40 and of a Flex, *Request to join* disabled with the reason |
| M18.4 | *Create group* for a dungeon, a raid of 40 and a Flex; *Create* disabled in a group not led; the whole form at the minimum measures; the summary and the requests; *Accept* that invites only in the click (hardware mock); *Decline* with the message; an applicant without `a` |
| M18.5 | `Tests/test_groups_view.lua`: no notice for a change; muting from the toast and from *Notices*; the message in the notice text; `groups.leader`; the window closed; the switch off |

**The queue notice and the sound (issue #524).** Accord only **tells**: it calls neither `JoinBattlefield` nor `AcceptBattlefieldPort` nor `LeaveBattlefield` nor any function that changes a queue, and never enters a battleground (the test puts failing versions of them in the client and runs the flow). The game has a popup of its own for the ready match, and its default UI has the handlers (`PVPHelperFrame_OnEvent`, `PVPReadyDialog_Display` are in the Forever dump) that, in the game's code, play a sound **[to verify in the game: that Forever plays it, and that it is heard with the game's sound settings]**. So Accord adds **no second sound**: the notice has the usual outputs of the `groups` module (a chat line, a toast and the module's sound), the sound **off until the player turns it on** in Settings → Notices, like every module. A match that is ready while the player fights or is in an instance is held by the quiet hours of [SPEC-13 §4](SPEC-13-action-center-notices.md) and, once the popup is gone (`still`), not told; the notice has no *Open* button.

## 12. What remains to verify in the client

- Battlegrounds: that `GetNumBattlegroundTypes` and `C_PvP.GetBattlegroundInfo` give the battlegrounds of Forever (and whether arenas and training grounds are among them, with which `gameType`), and that `maxPlayers` is the size of the group (10, 15, 40) (#524).
- The queue: that `GetBattlefieldStatus(index)` says `"confirm"` for a match that is ready and `UPDATE_BATTLEFIELD_STATUS` fires once; whether the game's popup already plays a sound (#524).
- The invitation from an addon and inside an instance (GRP-07), as in M9.10.
- `UnitGroupRolesAssigned` in a hand-made group on Forever (R42).
- `PARTY_LEADER_CHANGED` when the leader passes the lead or leaves.
- The limit of §3.6 with a real Forever GUID (its length changes the room for the note).
- The game's private listing for raids of 10, 20 and 40.
- A member with `v0.17.0` sees an M18 fixed listing and a Flex and asks to join (exit criterion).

## 13. Open questions

In [SPEC-10](SPEC-10-risks-open-questions.md), with the proposed answer, applied so until the owner answers:

- **Q99** the play style: an optional chip of the listing;
- **Q100** who creates without leading (closed by the owner on 2026-11-30: not possible, §5) and the leader who changes;
- **Q101** the exact role templates;
- **Q102** the size limit and the room for the note;
- **Q103** the view details (roles the class does not do, duration, *Edit* that changes the activity);
- **Q104** the icons: `group` empty and filled, `person_check` in two places.

New risks: **R41** (the 384 B limit already cuts the M9 note) and **R42** (the roles of the game group on Forever).
