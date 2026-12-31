# SPEC-12: Officer tools

Specification of milestone M8 ([roadmap](../roadmap/M8-officer-tools.md)): officers see what happened in the roster over time, which **accounts** are inactive (counting alts) and prepare a list of actions to do **by hand** in the game window. The addon does not promote, demote, kick or change notes: it observes and suggests ([ADR 0023](../adr/0023-officer-tools-observe-and-suggest-officer-data-stays-among-officers.md)). Each section names the step that delivers it; steps M8.2–M8.6 have no design choices to make beyond these.

Code names, fields and interface texts are in English (with the Italian translation in the language file `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). Times are server times in seconds (`Compat.ServerTime()`); a **day** is the UTC day, written as the number `YYYYMMDD` (the same format as the co-play ids).

## 1. Who sees what and where officer data goes

### 1.1 Roles

"Officer" has the same meaning as today ([SPEC-00 §5](SPEC-00-vision-scope.md#5-roles)): for the own character `Role:IsOfficer()` (officer or GM), for the others the rank in the roster with "listens to officer chat" (`Compat.Guild.RankIsOfficer`, rule NET-11). The GM is an officer; no M8 feature is GM-only.

| Data | Officers and GM | Members | Where it is saved |
|---|---|---|---|
| Roster history (§2) | yes: Timeline page and member card | no | guild store, set `timeline` |
| Inactivity per account (§3), tiers | yes: Inactive page | no (not even their own) | computed, never saved; the tiers in the set `ocfg` |
| Declared absence (§3.4) | yes, of everyone | only the **own** (the one declared by their own account) | set `absence` |
| Guided review and manual action queue (§4) | yes, the **own** queue | no | only on this computer (`GuildKey:Data().officer`) |
| Extended notes (§5) | yes | no, never | set `onotes` |
| Exports (§6) | yes | no | none: text in a box to copy |
| Trials of new members and their notes (M12.3, [SPEC-16 §4](SPEC-16-recruitment-trials-mentors.md#4-trials-m123)) | yes: Trials page and member card | no, never (not even whoever is on trial) | set `trials` |

The visibility choices are those **decided by the owner** (2026-11-24, [SPEC-10 Q13](SPEC-10-risks-open-questions.md#2-open-questions-for-the-owner)): history, inactivity, queue, extended notes and exports only for officers and the GM; a member sees their own absence but not their own tier; the absence is only a return date; the tiers are chosen by any officer and apply to everyone. They are in a single point, `Officer.VISIBLE_TO` (table `{ timeline, inactivity, absences, notes, export, trials }` → `"officers"` or `"members"`), like `Social.OTHERS_VISIBLE_TO` for Q3.

### 1.2 Officers-only sets

M8 adds four sets to `Store.SETS` (at the end of `Store.SET_ORDER`, in the order `timeline`, `absence`, `onotes`, `ocfg`). They are all **restricted** (`restricted` true for every record, like the bank tabs read by an officer, BANK-02) and carry the new definition field `officerTool = true`:

| Set | Id | Content | Author allowed | `maxBytes` | Retention |
|---|---|---|---|---|---|
| `timeline` | `<observer GUID>:<day>:<p>` (`p` = 1–4) | events observed by an officer in a day (§2.2) | the observer themself (`author == observer`), an officer | 8192 | none: kept forever (Q14) |
| `absence` | `<character GUID>:self` or `<character GUID>:off` | absence with return date (§3.4) | `:self` the character's account; `:off` an officer | 256 | 30 days after `until` (or after `time` if `until = 0`) |
| `onotes` | `<character GUID>` | extended note (§5) | an officer | 1280 | the deletion (empty text) expires after 60 days |
| `ocfg` | `tiers` | inactivity tiers (§3.3) | an officer | 256 | none |

Trust rules (in addition to [SPEC-02 §6](SPEC-02-network-protocol.md#6-trust-and-integrity)):

- **OFF-01** A client that is not an officer's rejects every record of these sets from whoever it arrives (`restricted`), except the **own** `absence` `:self` that it writes itself (§3.4).
- **OFF-02** An officer accepts a record of these sets only if the **sender** is an officer in their own roster; the author must have been an officer when they wrote it but need not be one still (`authorAny = true`: the observed history, a note and the tier choice stay valid after the demotion of their author). Only exception: an `absence` `:self` is also accepted first-hand, from a sender of the character's account (NET-10), only in `WHISPER`.
- **OFF-03** The owner rule of each set checks shape and fields (§2.2, §3.3, §3.4, §5.1); a record that does not respect it is rejected (`owner`).
- An earlier client ignores a set it does not know (SPEC-02 §6): it does not keep these records and does not count them as rejected.
- From M12 a fifth set with the same rules, `trials` (the trials of new members and the officers' notes on them, [SPEC-16 §4](SPEC-16-recruitment-trials-mentors.md#4-trials-m123)), with a `trials` group in the `m` summary (§1.5) and the deletion of OFF-10 (§1.6).
- From M21 two more sets with the same rules, `secwatch` and `seclabel` (guild security, [SPEC-26 §6](SPEC-26-guild-security.md#6-officer-only-sets-and-synchronisation)), with a summary per group of their own, the field `sc` of `OHELLO` (they do not enter `m`), and the deletion of OFF-10.

### 1.3 Where they travel

- **OFF-04** The records of these sets travel **only** on `OFFICER` or in `WHISPER` to a character that is an officer in the sender's roster. Never on `GUILD`, never in `WHISPER` to a member. Only exception: a member's `absence` `:self` goes in `WHISPER` from their account to an officer (§3.4): they are the member's own data, not the officers'.
- **OFF-05** The check is done twice: when `Sync` prepares the message and when `Transport` really sends it (option `officerOnly = true`): if at that moment the distribution is `GUILD`, or the whisper recipient is not an officer in the roster (for example demoted while the message waited in the queue), the message is discarded and counted as `officerOnly` in `/accord debug`. An `officerOnly` message is not saved in the outgoing queue on disconnect (`AzerothAccordCharDB.outbox`): synchronisation repairs it at the next session.
- **OFF-06** These records **do not enter** the `HELLO`/`BHELLO` summary on `GUILD` nor the `s` summary of `OHELLO` (which stays that of the restricted bank tabs, so an officer with an earlier client sees no differences they do not understand). They have a summary of their own, the new field **`m`** of `OHELLO` (§1.4).
- Personal backups (M7.5) never contain them; the "What I share" panel (M7.6) lists them (§7).

### 1.4 The officer channel not yet proven (S5)

The `OFFICER` channel is **proven** when the client, in this session, has seen an addon message arrive on `OFFICER` (its own echo or another's): the `officerAddonChannel` capability of `Compat` is `available` ([SPEC-02 §5](SPEC-02-network-protocol.md#5-queue-and-lockdown)). The proof holds for the session: at every login it is redone (the officer's first `OHELLO`, 10–130 s after login, gives it with its echo).

- **OFF-07** Until the channel is proven, the data of these sets **stay on this computer**: they are written to the guild store (`AzerothAccordDB`, so the other officer characters of the same account see them too) and do not leave. **No fallback** on `WHISPER` between officers (unlike the like salt, [SPEC-07 §2.1](SPEC-07-reputation-social.md#21-the-secret-and-the-notary-datanotarylua-m41)) and never on `GUILD`. Only exception: the `absence` `:self` that a member sends to an officer in whisper (§3.4), which does not depend on S5.
- **OFF-08** The `m` summary leaves anyway in every `OHELLO` (it is a summary of hashes, it contains no data); the records leave only from a client with the channel proven. Whoever receives an `OHELLO` received it on `OFFICER`, so has the channel proven: they can answer in whisper with the records the sender is missing (§1.5).
- **OFF-09** The local changes made before the proof are **not** all resent at the proof: they enter the `m` summary and reach the other officers with the comparison of summaries (§1.5), like any other difference.
- The interface text, next to every datum of these sets written by this client: `Only on this computer until the officer channel works.` / `Solo su questo computer finché il canale degli ufficiali non funziona.` The Inactive page and the member card show the channel state (`Officer channel: working` / `no message seen yet`).

### 1.5 Synchronisation between officers

Officers can pass each other every record of these sets (NET-11), so the `m` summary is not per author but per **group**:

| Set | Group | Groups at most |
|---|---|---|
| `timeline` | `timeline:<YYYYMM>` (the month of the record's `day`) | 13 |
| `onotes` | `onotes:<n>`, `n` = `Hash.Fast(character GUID) % 32` | 32 |
| `absence` | `absence` | 1 |
| `ocfg` | `ocfg` | 1 |

- Each group is an entry of 11 bytes like those of the per-author summary ([SPEC-02 §4](SPEC-02-network-protocol.md#4-synchronisation)): key = 32-bit hash of the group name, digest of its records (set, id, `rev`, `time`) and time of the most recent record. At most 47 entries, about 520 B: the `OHELLO` stays small. `Sync:Groups` keeps a third class of groups next to `[false]` and `[true]`, updated record by record like the others (M7.7).
- An officer who receives an `OHELLO` with `m` and is **ahead** in a group sends in `WHISPER` to the sender all the records of that group, only if they are the **designated officer** for that sender (today's rule: the smallest hash of the officer's GUID and the sender's GUID among the recently heard officers), after 0.5–3 s, queue key `O|<sender>`, `officerOnly`. The records are split into `REC`s of at most about 2.5 KB (`Sync.REC_BYTES`; a bigger `timeline` record goes alone, under the 16 KB of the codec).
- An `OHELLO` without `m` (earlier client) never receives records of these sets.
- **Transfer limit** (not a deletion). Without expiry (TL-07) the history grows forever and a new officer, or one promoted again, receives it all. The transfer is already in pieces (`REC`s of about 2.5 KB in `WHISPER`, one every 0.25 s, after the 0.5–3 s delay) and restarts at every `OHELLO`, so it blocks nothing. If the measurement of [SPEC-10 R12](SPEC-10-risks-open-questions.md#1-risks) says it weighs too much, the limit will be: the designated officer sends in one answer **at most 3 groups** (months), **the most recent first**, and the rest arrives in the following answers, one per `OHELLO` (every 15–20 minutes); the new officer sees the last months at once. A group behind stays "ahead" for the one answering, so nothing is lost and nothing is deleted. **Not implemented in M8.2**: today the answer sends all the groups that are behind; it will be implemented only if the measurement asks for it.
- The local changes of an officer with the channel proven leave as `REC` on `OFFICER`: `onotes`, `absence` and `ocfg` after the usual 5 s (`Sync.BATCH`); `timeline` at most **once every 10 minutes** (`Timeline.PUBLISH_EVERY = 600`), because the day's record grows with every event and is resent whole.
- **Budget** (added to the simulator in M8.2, `Tests/test_sync_sim.lua` with 5 officers observing 30 events a day): the traffic of these sets stays under **150 B/min on average per officer** and the busiest client stays within the 2 KB/min of SPEC-02 §4; no record of these sets passes on `GUILD` or in whisper to a member (the simulator checks it on every message). Measured in M8.2 (`Tests/test_sync_sim.lua`, 5 officers observing the same 30 changes in 6 hours, four times the pace of 30 a day): 11 B/min on average per officer, 16 at most, 31 events written for 30 changes on Windows and 39 on CI Linux (whoever writes within the 5 s of the first has not yet received its record, and at reading the duplicates merge), nothing on `GUILD` nor to the member.

### 1.6 A demoted officer

- **OFF-10** Officer data belong to the **account** (the guild store in `AzerothAccordDB`). They are deleted when **no** character of the account in the guild is an officer any more: at the role change (`ROLE_CHANGED` from officer to member) and at every login, after the roster has arrived complete, the client looks at the characters of the account present in the roster (`Accounts:OwnChars()` with `inGuild`); if for each of them `RankIsOfficer` says `false` (not `nil`: an unreadable rank means wait), it deletes the records of `timeline`, `onotes`, `ocfg`, `trials` (from M12.3), `secwatch` and `seclabel` (from M21, with the open sessions of [SPEC-26 §6.4](SPEC-26-guild-security.md#64-a-demoted-officer)), the `absence` `:off` and those `:self` of other accounts, the roster snapshot and the queue (§2.1, §4). Only the `absence` `:self` of the own account stay. A line in chat, once: `You are no longer an officer: Accord removed the officer data from this computer.` / `Non sei più ufficiale: Accord ha tolto i dati degli ufficiali da questo computer.`
- A non-officer character of an account that still has an officer in the guild **does not see** these data (the views check the role of the connected character) but does not delete them.
- An officer demoted and then promoted again restarts from zero: the roster snapshot restarts (§2.1) and the rest, **the whole history**, comes back from the other officers with `OFFICER` synchronisation, if the channel is proven (in pieces, §1.5).
- **Why it is deleted locally.** The owner decided (2026-11-24, [SPEC-10 Q14](SPEC-10-risks-open-questions.md#2-open-questions-for-the-owner)) that "a demoted officer cannot see the information and texts from when they were an officer". Hiding the data in the interface would not be enough: the save file (`AzerothAccord.lua` in the WTF folder) would stay on the disk and could be read outside the game. For this reason the client really deletes, and there is nothing to "restore" by hand: if the officer is promoted again, the history comes back to them from the other officers. Data that had already been shown or copied outside (an export, §6) cannot be recalled.
- Guild change: nothing to delete, the data are per guild (`GuildKey`).

## 2. Observed history (M8.2)

### 2.1 Observation

Only the clients of **officers** observe (a member saves nothing). Every officer account keeps a **snapshot** of the roster in `GuildKey:Data().officer.snap`:

```
snap = { at = <time of the last complete reading>, m = { [GUID] = { n = name, r = rankIndex, rn = rank name, l = level, p = public note } } },
gone = { [GUID] = <time of the first complete reading without that character> }   -- kept forever (Q14)
```

- **TL-01** A roster reading is **complete** when `Compat.Guild.RosterCount()` gives a total equal to the number of rows read and every row has a GUID. It is observed at every `GUILD_ROSTER_UPDATE`, with a 5 s wait (they arrive in bursts) and at most one reading every 30 s (`Timeline.READ_DELAY`, `Timeline.READ_MIN`), and without depending on an open view: `Roster` rebuilds the list only while a view looks at it, so the history reads the roster itself (`Compat.Guild.Roster()`) and asks the server for it every 15 minutes (`Timeline.POLL`, always with the limit of ROS-03); an incomplete reading changes nothing. A reading equal to the snapshot only moves `snap.at` on, and one with changes keeps the entries of the members that did not change (#684: 172 KB per reading of 73 members before, 11 KB after, offline).
- **TL-02** The first complete reading of an account (no `snap`) is the **base**: it produces no events. This way installing the addon does not "make the whole guild join".
- **TL-03** Every following complete reading is compared with the snapshot: for every difference an event is born with `a` = `snap.at` (the last time the client saw the old value) and `b` = the time of this reading (the first time it sees the new one). Then the snapshot is updated.
- **TL-04** **Mass changes**: if a reading would make more than 10 characters leave **and** more than 25% of the snapshot, the reading is not applied and the snapshot stays; it is applied only if a second complete reading, at least 120 s later, gives the same set of departures (defence against a roster half-loaded by the server). The same holds for rank changes beyond the same thresholds (a deleted rank moves many members).
- Only a connected officer character observes, outside the demo. Events are not written at once: they wait **60–300 s at random** (`Timeline.WAIT`) in `officer.pend`, saved with the guild data (a `/reload` does not lose them, `Timeline:Flush` writes them at expiry), then they are discarded if an equal event (§2.3) is already in the store from another observer (the first to write wins, the others count only a local confirmation, `confirmed`). This way, with the channel proven, two officers online together usually write a single event.
- A name change of a character (same GUID) is not an event: the snapshot takes the new name and the history shows the current name.

### 2.2 Events and records

| `k` | When | Extra fields |
|---|---|---|
| `join` | a GUID in the reading that the snapshot does not have | `r`, `rn`, `l` at the time of observation |
| `leave` | a GUID of the snapshot absent from the reading (left or kicked: the client cannot tell) | `rn`, `l` from the snapshot |
| `rank` | different `rankIndex` | `f`, `t` = old and new indices; `fn`, `tn` = rank names |
| `level` | different level | `f`, `t` = old and new levels |
| `note` | different public note | `f`, `t` = old and new texts (`""` = empty) |

Every event: `{ k, g = character GUID, n = name (with `-Realm` if from another realm), a, b, ...extra fields }`. Shape limits: `n` 1–48 characters, `rn`/`fn`/`tn` up to 32, note texts up to 64 bytes (cut), `a ≤ b`, `b` within the record's day, levels 1–200, rank indices 0–19.

- **TL-05** An observer writes their events in records of their own in the `timeline` set: `id = "<observer GUID>:<day>:<p>"`, fields `{ observer, day, ev = { event, ... } }`, `author = observer`. A record holds at most **60 events** and 8192 B estimated (`Config.EstimateSize`); when it is full the next part is opened (`p` from 1 to 4). Beyond the fourth part the day's events are lost and counted (`dropped`, `/accord debug`): 240 events a day per observer are enough even for a big cleanup, and another officer can observe them.
- **TL-06** **Grouped levels**: an observer has at most one `level` event per character and day. A new level change of the same character on the same day updates that event (`t` and `b` new; `f` and `a` stay). This way a character who goes from 20 to 27 in one evening is a single event.
- **TL-07** **Retention**: **no age limit**. The history is kept forever, with the old and new text of public notes, and so is `gone` (owner's answer to [SPEC-10 Q14](SPEC-10-risks-open-questions.md#2-open-questions-for-the-owner), 2026-11-24). A record does not expire and `Store:Prune` does not touch it; the size limits of §2.2 stay (60 events and 8 KB per part, 4 parts a day). What makes it disappear is only OFF-10 (the demoted officer), never time. The endless growth is the risk [SPEC-10 R12](SPEC-10-risks-open-questions.md#1-risks).
- **Size** (estimate tested in M8.2): a guild of 200 members with 15 events a day keeps about 1.8 KB a day, about 650 KB in a year, with a single observer per event. The M8.2 test measures 1000 members, 365 days and 40 events a day and writes the number in [SPEC-10 R6](SPEC-10-risks-open-questions.md#1-risks); without expiry the number grows by that amount every year (R12).

### 2.3 Two observers of the same change

Two officers see the same change at different moments: whoever was online when it happened has a narrow interval `[a, b]`, whoever logs in the next day a wide one. The real change lies inside **both** intervals.

- **TL-08** **Identity**: two events are the same change when they have the same `k`, the same `g`, the same values (`join`/`leave`: none; `rank`: `f` and `t`; `note`: `f` and `t`; `level`: only `t`, because an absent observer may have seen 20→27 where another saw 22→27) **and** their intervals, widened by **τ = 300 s** per side (`Timeline.TOLERANCE`), overlap.
- **TL-09** **Merge** (at reading, `Timeline:Events(guid)`): equal events become one, with `a` = the maximum of the `a`s, `b` = the minimum of the `b`s (if because of the tolerance `a > b`, then `a = b`), the observers = the union (in the order of the oldest `b`), and for `level` `f` = the minimum. If an event is equal to several different events (a long-absent observer has an interval that covers many), it merges with the one whose `b` is closest to its own.
- It is also done at the time of writing: an event that, after the wait of §2.1, is equal to one already in the store is not written.

### 2.4 Interface

- **Member card** (officers only): section `Timeline` / `Cronologia` with the events of **all the characters of the account** in the guild (from the most recent, with the character's name), the last 10 rows and `Show all` which opens the filtered Timeline page. The row `Member since <date>` / `Membro dal <data>` uses the oldest known `join`, otherwise `Member since: unknown`.
- **Timeline page** of the `Officers` tab (§8): all the guild's events, filters by type and period (7, 30, 90, 365 days; default 30), search by name. The `Officers` tab and this page arrived with M8.3 (`UI/Officers.lua`): `Show all` opens the page on the member's account, with the 365-day period, and the `Only <name>` filter is removed with a click. Since #376/#380 the name is in the **class colour** (as in the Roster; `text-2` for whoever is no longer in the guild) and the event has **one icon per type** before the text, in the type's colour (`OfficersView.TIMELINE_ICONS`, `TIMELINE_TOKENS`): joined `group_add` in `ok`, left `group_remove` in `err`, rank `swap_vert` in `accent-2`, level `trending_up` in `accent-text`, note `edit_note` in `text-2`; the icon is the second sign, so colour is never the only one. Values are written with `->` (the game's fonts do not have the `→` arrow). A click on the row opens the character's **member card**, if still in the guild (revision U-06).
- Text of a row: the date of `b` (`2026-11-24 21:10`); if `b - a` exceeds 24 hours, `between <date a> and <date b>` / `tra il <data a> e il <data b>`. Texts: `joined the guild` / `è entrato nella gilda`, `left the guild` / `è uscito dalla gilda`, `rank Member → Veteran`, `level 20 → 27`, `public note: "x" → "y"`. The tooltip says the observers (names from the roster or `a former officer` / `un ex ufficiale`, never the GUID) with the provenance (M7.2, source `shared` or `own`).
- Note texts and names go through the contact cleaning (no control characters, `|` doubled).

Tests (`Tests/test_timeline.lua`): base without events; every type; two observers with narrow and wide intervals give one event; grouped levels; incomplete reading and unconfirmed mass change produce no events; 60 events per part and 4 parts; no record is deleted for age (years after its day); a member rejects every record; nothing on `GUILD`.

## 3. Inactivity per account (M8.3)

### 3.1 Last login of a character

For each character, the most recent source among these (all, not the first that answers):

| Source | For whom | Value | Label (M7.2) |
|---|---|---|---|
| roster: online now | characters in the guild | now | `native` |
| roster: `lastOnlineHours` (`GetGuildRosterLastOnline` **[to verify]**, or the club field) | characters in the guild, offline | `ServerTime() - hours × 3600` (months of 30 days, years of 365, like `Compat.LastOnlineHours`) | `native` |
| `seen` of the `accounts` record (M7.3) | characters outside the guild listed by an account with the addon | the start of day `seen` (`Accounts.AltGuildOf`, the entry with the highest `seen`) | `shared` |
| `AzerothAccordDB.chars[realm][GUID].seen` | the characters of the own account | `seen` | `own` |

A character with none of these is **unknown**.

### 3.2 Account

- **INA-01** The account is the group of `Accounts:GroupOf(guid)` (mutual list, listed characters outside the guild, and the characters joined by a public note `main:`/`alt:`, ACC-05). A member without a group is an account on their own. Unions from a note count (they reduce false inactives) but the row says so (`linked by note` / `unito da nota`), because nobody verifies them.
- **INA-02** **Last login of the account** = the most recent of its characters; the days of inactivity are `floor((ServerTime() - last) / 86400)`. An online character makes the account active (0 days). The account is **unknown** if all its characters are.
- An account appears once, with the name of the **main** (`Accounts:MainOf`) and the character that gave the last login (`last seen on <alt>`). The computation is repeated lazily after `ROSTER_UPDATED` and `ACCOUNTS_UPDATED`, one pass for the whole guild. Measured in M8.3 (`Tests/test_inactivity.lua`, which fails above 100 ms): 1000 members, 200 accounts of three characters, 3–4 ms offline on Windows, excluding the rebuilding of roster and groups. The computed list is kept at most 60 s.

### 3.3 Tiers

- **INA-03** Four thresholds in days, increasing, each from 1 to 365: default **14 / 30 / 60 / 90**. An account with `d` days is in the highest tier whose threshold is ≤ `d`; below the first it is active.

| Tier | Default | Text |
|---|---|---|
| 1 | 14–29 days | `14+ days` / `14+ giorni` |
| 2 | 30–59 | `30+ days` |
| 3 | 60–89 | `60+ days` |
| 4 | 90 and over | `90+ days` |

- **INA-04** The tiers are chosen by **an officer** (or the GM), in the Inactive page (`Tiers…`), and apply to all officers: a record of the set `ocfg`, id `tiers`, `{ tiers = { n1, n2, n3, n4 } }` (owner rule: four increasing integers from 1 to 365). The most recent write (`rev`) wins. Without a record the defaults apply. Until the channel is proven the choice stays on this computer (OFF-07). `Reset to defaults` writes the record with the default values.

### 3.4 Declared absences

- **INA-05** An absence is `{ char = GUID, from = day, until = day }` in the set `absence`. Two ids per character, so member and officer do not override each other's revisions: `<GUID>:self` written by the character's account, `<GUID>:off` written by an officer. `until = 0` deletes the absence. Owner rule: `from` is today or a past day at the time of writing, `until` from `from` to `from` + **180 days**. No reason and no free text.
- **INA-06** For an account the `absence` record **most recently written** (`time`) among those of its characters applies. An account with a valid absence (`until` ≥ today) **is not inactive**: the Inactive page hides it (with the filter `Show away` / `Mostra assenti` it shows it as `Away until <date>` / `Assente fino al <data>`) and the guided review does not propose it. From the day after `until` it counts normally again, with the row `away until <date>` for 14 days.
- **The member** declares it in the **Absence** / **Assenza** card of Settings (return date, `Save`, `Clear`) or with `/accord away <YYYY-MM-DD>` and `/accord away off`. The card shows only the absence of the own account (`:self`); the member does not see the one written by an officer.
- **The member's sending**: at every write, and once per login 60–120 s after the first `HELLO` as long as there is a valid absence, the client sends its own `:self` records in `WHISPER` (`REC`, `officerOnly`) to **up to two online officers** chosen by hash as in `Sync:RequestSet` (`Sync.ASK_OFFICERS`). If no officer is online it sends nothing and retries at the next login. The officers then pass it to each other on `OFFICER` (§1.5).
- **The officer** sets it from the member card or the Inactive page (`Set absence…`) for any character of the guild: `:off` record.
- **In the Events view** an officer also sees who has an absence that covers the chosen event's day (`Absence:Covering`, [SPEC-14 §5.6](SPEC-14-calendar-raids-season.md#56-who-has-not-answered-and-who-is-absent-499-review-i-04), #499).
- **Retention**: a record is deleted 30 days after `until` (or 30 days after `time` if `until = 0`).

### 3.5 Inactive page

One row per inactive or unknown account (the active ones no), sorted by descending days: main, number of characters in the guild, highest rank among its characters, days and tier, last login with the character and the provenance, absence, extended note (an icon with the text in the tooltip). Filters: minimum tier (default 1), `Show away` (off by default), `Show unknown` (on by default: the unknown have a row, at the bottom). A left click on a row opens the member card; a right click a menu with `Set absence…`, `Clear absence` (if the account is away), `Open member card`, `Whisper` and `Invite` ([ui-style §9.17](ui-style.md#917-clicks-on-table-rows-issue-487-review-u-06-2026-12-03), #487). Accounts with an officer character have the `officer` mark and are never proposed by the guided review (§4.1), but stay in the list. Buttons: `Review…` (§4), `Tiers…`, `Export` (§6).

Tests (`Tests/test_inactivity.lua`): a player active only on an alt in the guild or outside the guild (`seen`) is not inactive; an account with all characters unknown is unknown; the edges of every tier; custom tiers and invalid record; an absence hides up to and including the return day; the most recent record between `:self` and `:off` wins; a member does not see the page.

## 4. Guided review and manual action queue (M8.4)

### 4.1 Guided review

- **OPS-01** **No protected action**: the addon never calls the functions that change the roster, neither directly nor with a macro or a command written in chat: `GuildPromote`, `GuildDemote`, `GuildUninvite`, `GuildSetLeader`, `SetGuildMemberRank`, `GuildRosterSetPublicNote`, `GuildRosterSetOfficerNote`, `C_GuildInfo.Promote`, `C_GuildInfo.Demote`, `C_GuildInfo.Uninvite`, `C_GuildInfo.RemoveFromGuild`, `C_GuildInfo.SetNote`, `C_GuildInfo.SetLeader`, `C_GuildInfo.SetGuildRankOrder`, `RunMacroText`, `ChatEdit_SendText`. A static test (`Tests/test_officer_ops.lua`) looks for these names in `AzerothAccord/**/*.lua` and fails if it finds one outside the list itself. The permissions can be **read** (`CanGuildPromote`, `CanGuildDemote`, `CanGuildRemove`, `C_GuildInfo.CanEditOfficerNote`, `CanEditPublicNote`, **[to verify]**) to disable an action the officer could not do.
- **Step 1, choice**: the minimum tier (default the 4th) and two boxes: `Include accounts reviewed in the last 30 days` (off) and `Include unknown` (off). Away accounts (§3.4) and those with an officer character never enter.
- **Step 2, review**: one account per row (main, characters in the guild with rank, level and last login, the extended note, the last 3 history events). For each account an action is chosen: `Keep` / `Tieni` (default), `Remove` / `Rimuovi`, `Demote` / `Retrocedi`, `Promote` / `Promuovi`, `Edit note` / `Cambia nota`. The action applies to **all** the account's characters in the guild; a per-character menu allows changing it. `Promote` and `Demote` propose the rank above or below and let one choose a rank among those **below** one's own; `Edit note` asks which note (`public` / `officer`) and the new text (at most 31 characters, the limit of the game window **[to verify]**).
- **Step 3, summary**: `Add <N> actions to the queue` / `Aggiungi <N> azioni alla coda`. Nothing else happens. `Keep` marks the account as **reviewed** for 30 days (`officer.reviewed[<account key>] = time`, local only, the key is `Accounts:AccountKey`).

### 4.2 The queue

The queue belongs to **this officer account** and stays on this computer (`GuildKey:Data().officer.queue`); it is not synchronised with the other officers (an action done by another officer is ticked anyway, because it is ticked from the roster). An entry:

```
{ n = number, g = GUID, name, op = "promote" | "demote" | "remove" | "note",
  fromRank, toRank, noteKind = "public" | "officer", text,
  created, by = officer GUID, status = "open" | "done" | "gone" | "expired" | "cancelled", closed }
```

- At most **200** open entries; a new entry for the same character and the same `op` replaces the open one.
- Every open entry shows what to do by hand: the name (selectable, to copy) and, for `remove`, `promote` and `demote`, the game command to type, `/gremove <name>`, `/gpromote <name>`, `/gdemote <name>` **[to verify]** that they exist on Forever, in a read-only box; for `note`, the text to paste in the game window. A button opens the guild window (as the Accord card already does). The command is **not** executed: the officer types it.
- **OPS-02** **Tick from the roster**: at every complete reading (§2.1, TL-01), for every open entry:

| `op` | Ticked (`done`) when | Other outcomes |
|---|---|---|
| `promote`, `demote` | the character's `rankIndex` is `toRank` | the character is no longer in the roster → `gone` |
| `remove` | the GUID is not in the complete reading (left or kicked: for the queue it is done) | — |
| `note` `public` | the public note equals `text` (spaces at the ends removed) | no longer in the roster → `gone` |
| `note` `officer` | the officer note (`officerNote`) equals `text`; checked only if `CanViewOfficerNote()` | without that permission the entry closes only by hand (`Mark done` / `Segna fatta`) |

  The tick does not depend on the history (it works even if the event was discarded as a duplicate) and also holds for an action done by another officer; the mass change of TL-04 does not block the tick.
- **OPS-03** **Expiry**: an entry open for **14 days** becomes `expired`. Closed entries (`done`, `gone`, `expired`, `cancelled`) stay visible, dimmed, for **7 days** from closing, then are deleted. `Cancel` / `Annulla` closes an entry by hand.
- The Queue page of the `Officers` tab shows the open entries (the oldest first) and the closed below; the tab title shows the number of open ones.

Tests (`Tests/test_officer_ops.lua`): no OPS-01 name in the code; every `op` ticked from the simulated roster; `gone`, expiry at 14 days, cleanup at 7; replacement of the open entry; 200 entries; the action done "by another" (the roster changes without the queue) is ticked.

## 5. Extended notes (M8.5)

### 5.1 Format

- **ONT-01** One note per **character**: `onotes` record with `id` = the character's GUID, fields `{ char = GUID, text }`, `author` = the officer who wrote it last. The highest `rev` wins (two officers writing together: the most recent `time` wins, the usual rule); the interface shows who wrote the last version and when.
- **ONT-02** **Limit**: at most **500 characters** and **1000 UTF-8 bytes**, at most **20 lines**; no control characters except the line break. The game box stops writing at the limit (`maxLetters` 500, the bytes checked at saving with the message `Too long: <n> / 1000 bytes.`). The `|` is doubled in the display.
- **Deletion**: `Delete` writes `text = ""` (a new revision, so the deletion reaches all officers); the empty record expires after **60 days**.
- **Former members**: the extended note of whoever leaves the guild is kept **forever** (owner's answer to [SPEC-10 Q14](SPEC-10-risks-open-questions.md#2-open-questions-for-the-owner), 2026-11-24): no client deletes it because the character is outside the roster, and whoever returns finds their history. It is deleted only by an officer's `Delete` (above) or by OFF-10. `gone` (§2.1) serves to say "left on" next to the note, not to delete it.

### 5.2 Where it is seen and where it travels

- In the member card, officers only: section `Officer notes` / `Note degli ufficiali` with the character's note (editable) and below, read-only, the notes of the other characters of the account (with the character's name). Provenance label (M7.2): the author and the age. An icon in the row of the Inactive page and in the guided review.
- **ONT-03** They travel **only on `OFFICER`** (and in whisper between officers as an answer to an `OHELLO`, §1.5) and only with the channel proven; until it is, they stay on this computer (OFF-07). Never on `GUILD`, never in whisper to a non-officer (OFF-04, OFF-05): the M8.5 test sends a note from an officer with the channel proven and with it unproven and checks every message of the simulator.
- **ONT-04** A demoted officer loses them (OFF-10); a member never receives them (OFF-01) and an earlier client ignores them.
- Extended notes are not the game's officer note (31 characters, read with `CanViewOfficerNote`): Accord does not change it (OPS-01) and shows it separately, as today.
- **Implementation (M8.5).** `Data/OfficerNotes.lua` (format, limits, writing and deletion), `UI/OfficerNotes.lua` (the card section, order 7.4, and the multi-line window with the count `<n> / 500 characters · <n> / 1000 bytes`). The text is cleaned before saving (line break `\n`, tabs as spaces, other control characters removed, spaces at the ends removed). The icon of the Inactive page and of the review is the book of the addon's icon sheet (`Assets.IconText("book")`); in the review the main's note (otherwise the first character that has one) is on one row, cut at 90 characters. The "What I share" panel counts the notes written, never the text. Test: `Tests/test_officer_notes.lua`.

## 6. Exports (M8.6)

### 6.1 What and how

Three exports, each in **CSV** or in **text for Discord**: `Roster`, `Inactive accounts` / `Account inattivi`, `Timeline` / `Cronologia`. The `Export` button of the Inactive and Timeline pages and of the Roster view (officers only) opens a read-only multi-line box with the text already selected (the backup box of M7.5, `UI/CopyBox`), with a selector `CSV · Discord`. It exports what the page shows with its filters. Above the box: `This text leaves the game: share it only with your officers.` / `Questo testo esce dal gioco: condividilo solo con gli ufficiali.`

- **EXP-01** **Never** the account token, **never** a GUID (not even as the account key: an account is identified by the name of its main), never the guild key, never the officer notes (the game's and the extended ones, owner's answer to [SPEC-10 Q15](SPEC-10-risks-open-questions.md#2-open-questions-for-the-owner)). The test searches every export of a full demo guild for `Player-`, every token held by the client and every extended-note text.
- **Limit**: 256 KB like the backup; beyond, only whole rows are kept and the box says `<n> rows left out: narrow the filters.` / `<n> righe escluse: restringi i filtri.` (outside the exported text).

**Implementation (M8.6).** `Data/Export.lua` (columns, escape, parts for Discord, limit) and `UI/ExportBox.lua` (the box, with the same multi-line field as the backup: `CopyBox.Area` in `UI/CopyBox.lua`, used by both). The box remembers the format chosen for the session (`CSV` at the start) and closes by itself at demotion and at guild change. In the Roster grouped by account the export also includes the alts of closed accounts (`RosterModel:Entries`). `Roster`: `class` is the value of `classFile` as it is (`MAGE`); `last_seen_date` and `days_inactive` are the character's, `tier` and `away_until` the account's (`away_until` only while the absence is valid). A character of another realm in the columns without `realm` (`main` of the Roster, `characters`, `last_seen_character`) is written `Name-Realm`. In the Discord text headers, title and events are in the interface language (the CSV stays in English), `Last seen` is a date and an away account has no tier, as in the page. Test: `Tests/test_export.lua`.

From M10.4 the same box also exports the season roster ([SPEC-14 §4.6](SPEC-14-calendar-raids-season.md#46-export), columns there).

From M32.8, only while the switch `schedule` is on, also the attendance of the guild events ([SPEC-30 §7.1](SPEC-30-guild-events.md#71-attendance)): `attendance` (`name, realm, class, evenings, present, late, stood_in, excused, did_not_come`) and `evening` (`name, realm, class, answer, lineup, attendance`).

### 6.2 CSV columns

Header in English, fixed (not translated, for whoever reads the file with a program). Dates in UTC: `YYYY-MM-DD` (`_date`) or `YYYY-MM-DD HH:MM` (`_utc`).

| Export | Columns, in order |
|---|---|
| `Roster` (one row per character in the guild) | `name`, `realm`, `main`, `class`, `level`, `rank`, `last_seen_date`, `days_inactive`, `account_days_inactive`, `tier`, `away_until`, `public_note`, `has_addon` |
| `Inactive accounts` (one row per account) | `main`, `realm`, `characters`, `highest_rank`, `days_inactive`, `tier`, `last_seen_date`, `last_seen_character`, `last_seen_source`, `grouped_by_note`, `away_until` |
| `Timeline` (one row per merged event, §2.3) | `date_utc`, `since_utc`, `event`, `name`, `realm`, `from`, `to`, `observers` |

Values: `class` the class name in English (`classFile`); `rank` the rank name; `main` empty if the character is the main or has no group; `tier` 0–4 (0 = active) or empty if unknown; `days_inactive` empty if unknown; `has_addon` and `grouped_by_note` `yes`/`no`; `characters` the names of the characters in the guild separated by `; `; `last_seen_source` `game`, `shared` or `you`; `event` `join`, `leave`, `rank`, `level`, `note`; `from`/`to` the rank names, the levels or the note texts (empty for `join`/`leave`); `observers` the number of observers. `realm` empty for the player's realm, and on a client without realms (M41.1).

### 6.3 CSV escape

- **EXP-02** RFC 4180 with the separator `,` and rows separated by `\n` (the game box does not keep `\r`): a value that contains `,`, `"`, a line break, or spaces at the ends goes between quotes, with every `"` doubled. UTF-8, without BOM.
- **EXP-03** **Formulas**: a text value that starts with `=`, `+`, `-`, `@`, tab or `\r` gets an apostrophe `'` in front (before the quotes), so a spreadsheet does not execute it as a formula. Numbers are not touched.
- **EXP-04** The `|` (the escape character of the game's texts) is written `||` in the box, which shows and copies it as one **[to verify]**; the tests read the logical text, before this step.
- Tests (`Tests/test_export.lua`): every export round-trips with an RFC 4180 CSV reader of the tests (`Tests/lib/csv.lua`): same rows, same columns, same values, even with commas, quotes, line breaks, `=`, `-`, `@`, accents and names with a space; no token, GUID or extended note.

### 6.4 Text for Discord

- **EXP-05** A code block (three backticks) with a title row (`Inactive accounts · <guild> · 2026-11-24`) and the columns aligned with spaces: inside a code block Discord does not interpret markdown and sends no mentions (`@everyone` stays text). Backticks in values become `'`; long values are cut with `…` (name 24 characters, note 30).
- Columns: Roster `Name, Lvl, Class, Rank, Last seen, Days`; Inactive `Main, Chars, Rank, Days, Tier, Last seen, Away`; Timeline `Date, Name, Event` (with `from → to`).
- **Parts**: Discord accepts 2000 characters per message; the text is split into parts of at most **1900** characters, each a complete code block with `(1/3)` in the title, without splitting a row. A blank line separates the parts in the box.

## 7. "What I share" and diagnostics

- The M7.6 panel adds with `ShareModel.Add`: `Absence` / `Assenza` (to whom: `officers only`, the content: the return date, no switch: it is deleted with `Clear`) for everyone; for officers `Officer tools` / `Strumenti per ufficiali` (history observed by this character: events per month; extended notes written; tiers), to whom: `officers, on the officer channel` and, until the channel is proven, `only on this computer`.
- `/accord debug`, section `Officer tools`: channel state, number of records per set, events waiting, `confirmed`, `dropped`, `officerOnly` discarded, queue entries per state, estimated size. Never names, GUIDs or texts (SPEC-09 §6).
- **Demo** (M7.4): the invented guild receives 60 days of history observed by two invented officers (with merged events), 3 absences, 5 extended notes, default tiers and a queue of 4 entries; every M8 step adds its part to `Data/Demo.lua`. In the demo nothing is observed or sent (§2.1, M7.4).

## 8. Interface: the Officers tab

An `Officers` / `Ufficiali` tab after the other views, visible only when `Role:IsOfficer()` (and in the demo), with three pages in the selector: `Inactive · Queue · Timeline`. The pages follow the style of [`ui-style.md`](ui-style.md) (tables, filters, buttons like the other views). The officer sections in the member card (history, extended notes, absence) appear only for officers. A member sees neither the tab nor the sections; they only see the Absence card in Settings.

**To review** (M30.4, `UI/Review.lua`): a page that is there only while the new sync engine runs, which no published version does ([SPEC-29 §8.5, §10.4](SPEC-29-sync-engine.md#85-concurrent-revisions)). The list at the left has the records with two versions and the late changes of former officers, the right side both texts with who wrote them and when; what the other one does not have is in `text-1`, the rest in `text-3`, so the difference is of lightness and not of colour. *Keep this one* under each; for a late change *Leave it out* and *Accept the change*. One row for each in the Action Center, and their number on the page's tab and on the Officers icon.

## 9. What remains to verify in the client

- `GetGuildRosterLastOnline` on the Forever servers and its precision (hours, days) for a member offline for months (M8.3); without it, a member without the addon is unknown ([SPEC-10 R11](SPEC-10-risks-open-questions.md#1-risks)).
- That a fully loaded roster always gives `GetNumGuildMembers()` equal to the rows read, and how often a half roster arrives after login (TL-01, TL-04).
- S5: that a plain member does **not** receive addon messages on `OFFICER` ([SPEC-09 S5](SPEC-09-quality-release.md#1-technical-spike-m0)); Accord rejects the records anyway (OFF-01).
- The commands `/gremove`, `/gpromote`, `/gdemote` on Forever, the 31-character limit of the game's notes, and the permissions `CanGuildPromote`, `CanGuildDemote`, `CanGuildRemove`, `CanEditPublicNote`, `C_GuildInfo.CanEditOfficerNote` (M8.4).
- The multi-line box of the extended notes (`maxLetters` 500, line break, scroll wheel) and the book icon drawn inside a text (`|T…|t`) in the table of the Inactive page (M8.5).
- Copy and paste of `|` from the export box (EXP-04) and of a 1900-character text into Discord (M8.6).
