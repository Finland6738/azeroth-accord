# SPEC-18: Board, polls and kudos

Specification of milestone M14 ([roadmap](../roadmap/M14-board-polls.md)): the **announcements board** that the writers chosen by the guild publish, pin to the top and let expire; the shared **guild message history** (MOTD), so that whoever was offline also sees the old messages; the officers' **polls** with a closing time, **one vote per account** through the like notary ([SPEC-07 §2](SPEC-07-reputation-social.md#2-likes)) and only the totals in view; **kudos**, a short optional reason that goes with a like, travels in a whisper to the recipient and stays only with them. Each section names the step that delivers it (M14.2–M14.5; M14.6 is the trial and the `v0.14.0` release). The choices that belong to the owner are in [SPEC-10](SPEC-10-risks-open-questions.md) (Q57–Q62), with a proposal that the code applies until the owner answers. The architecture decision is [ADR 0029](../adr/0029-board-motd-history-polls-through-the-notary-kudos-kept-by-the-target.md).

**Exit criterion** (M14.6, in the game): an officer opens a poll; two characters of the same account can vote only once; every client shows the same totals.

Code names, fields and interface texts are in English (with the Italian translation in `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). Record times are server times in seconds (`Compat.ServerTime()`); a **day** is the UTC day written `YYYYMMDD`, as in [SPEC-12](SPEC-12-officer-tools.md). Lengths are in UTF-8 **bytes** (an Italian accented letter counts 2). Every text written by a player goes through the cleaning of [SPEC-15 §4.4](SPEC-15-guild-handbook-loot.md) (no `|` and no control characters); line breaks are valid only where the section says so.

## 1. Principles

The trust rules of [ADR 0005](../adr/0005-trust-first-hand-records-and-officer-relays.md) apply, and so does what always stays out ([SPEC-00 §3](SPEC-00-vision-scope.md#3-what-stays-out-always)). In addition:

| # | Rule | What it means here |
|---|---|---|
| BUL-01 | **The game stays the source of the MOTD** | Accord **reads** the guild message and keeps its history; it never changes it (`GuildSetMOTD` is not called in any M14 module: the test replaces it in the fake client with a function that fails the test if called) |
| BUL-02 | **One vote per account, who voted is not visible** | a poll vote goes through the like notary like a like: it travels in a whisper to an officer, never on `GUILD`; the published record holds a **pseudonym per poll**, never a name or a GUID; the interface shows only the totals (§5) |
| BUL-03 | **The reason of a kudos belongs to the recipient** | the text travels only in a whisper, never on `GUILD` or in a record; only the computer of the person who receives it keeps it; the sender's name is not shown unless they sign it (§6) |
| BUL-04 | **Everyone writes their own record** | an announcement is written only by the account of its author; officers do not change another person's text, they **remove** it with a record of their own (§3.3); the poll ballots are written by the notary (NET-12), like the like ledger |
| BUL-05 | **No invented data** | the MOTD history contains only texts that a client read from the game; when a client does not know the exact time of a change it says so ("between … and …"), it does not guess |
| BUL-06 | **Shared traffic does not rise** | M14 adds four small sets written by clicks (or by a MOTD change) and two whisper messages (§9); the limit of [SPEC-09 §7](SPEC-09-quality-release.md#7-shared-traffic-budget-m10) stays what it is today |

## 2. Modules, switch, local data

### 2.1 The `bulletin` switch

All of M14 sits behind a new switch, **`bulletin`**, in [`Core/Features.lua`](../../AzerothAccord/Core/Features.lua), **turned on** by M14.6 (off in steps M14.2–M14.5). Off: nothing of M14 is visible (neither the *Announcements* and *MOTD history* pages of Home, nor *Polls* and *Kudos* of Community, nor the reason field in the like confirmation, nor the Action Center and *What I share* rows); the commands `/accord news`, `/accord motd`, `/accord polls` and `/accord kudos` answer like unknown commands; the sets `news`, `motd`, `polls` and `ballots` are not written, not accepted and not sent (`feature = "bulletin"` in the `Net/Store.lua` definition); the `bt` digest is not sent (§9.2); the `BALLOT` and `KUDOS` messages are not sent and incoming ones are ignored; the MOTD is not recorded. The like stays what M4 made it.

`bulletin` does **not** turn on other switches (no entry in `Features.IMPLIES`): the Action Center rows and the notices also need `actions`. Like the other switches, the modules ask `Features.On("bulletin")` when they act, never once only at load time. The tests turn it on and off (`Tests/test_features.lua` and the tests of each step, §11).

### 2.2 New files

| File | Content | Step |
|---|---|---|
| `Data/News.lua` | the `news` set (announcements, writers, removals), the *read* state, the notices (§3) | M14.2 |
| `UI/News.lua` | the *Announcements* page of Home and the *New announcement* window | M14.2 |
| `Data/MotdHistory.lua` | reading the MOTD, the `motd` set, who records and when (§4) | M14.3 |
| `UI/MotdHistory.lua` | the *MOTD history* page of Home | M14.3 |
| `Data/Polls.lua` | the `polls` and `ballots` sets, the vote (`BALLOT`), the notary's part, the totals, the Action Center provider (§5) | M14.4 |
| `UI/Polls.lua` | the *Polls* page of Community and the *New poll* window | M14.4 |
| `Data/Kudos.lua` | the like reason, the `KUDOS` message, the received kudos (§6) | M14.5 |
| `UI/Kudos.lua` | the *Kudos* page of Community; the reason field in the like confirmation (`UI/Reputation.lua`, `UI/MemberCard.lua`) | M14.5 |

`Data/Board.lua` and `UI/Board.lua` are already the buy/sell board of M13 ([SPEC-17 §6](SPEC-17-guild-economy.md#6-the-buysell-board-m135)): so as not to confuse them, the M14 board is called **Announcements** in the interface and `news` in the code.

**The views** (registered like the others, `Shell:RegisterView`, with the map destination of [ui-style §9.11](ui-style.md#911-navigation-two-levels-owner-2026-11-27)):

| View (`Config.VIEWS`) | Destination | Page | Command |
|---|---|---|---|
| `news` | **Home** | *Announcements* / *Annunci*, after the Action Center and the Notices | `/accord news` |
| `motd` | **Home** | *MOTD history* / *Storico del MOTD*, after *Announcements* | `/accord motd` |
| `polls` | **Community** | *Polls* / *Sondaggi*, after the Handbook | `/accord polls` |
| `kudos` | **Community** | *Kudos*, after *Polls* | `/accord kudos` |

No new icon in the bar: M14 adds **pages** to two destinations that already exist (ui-style §9.11: "a new milestone adds pages to a destination, not icons"). With four pages the Home row and the Community row may not fit in the narrow panel of the Guild window: the last ones go behind *More* as they do today.

### 2.3 Bus events

`NEWS_CHANGED(id)`, `MOTD_CHANGED(text)` (the game has a MOTD different from the one read before), `MOTD_HISTORY_CHANGED()`, `POLLS_CHANGED(id)` (a poll or a ballot arrived or written; `id` nil = several polls), `KUDOS_RECEIVED(entryId)`. They are added to the header of `Core/Bus.lua`.

### 2.4 Local data

No schema migration: the new keys are added where missing, on first use.

| Key | Content | Section |
|---|---|---|
| `GuildKey:Data().bulletin` | `{ next, read, notified, motdSeen, motdAt, voted, pending, kudosOut, kudos }`: the announcement id counter; the announcements read (`read[id] = rev`); the notices ledger; the last MOTD this account read from the game and when (`motdSeen`, `motdAt`, to say "between … and …"); the polls voted by this account with the choice (`voted[pollId] = { o, at }`); the votes queued for the notary (`pending`); the queued reasons (`kudosOut`); the received kudos (`kudos`) | §3–§6 |

`GuildKey:Data()` is shared by all the characters of the account on the same computer (like `likes`, SPEC-07 §2.2): a vote given by one character hides the button on all the others. The choice of a vote and the received kudos exist **only here** (BUL-02, BUL-03). *Delete guild data* (M6.1) removes `bulletin`. The received kudos go into the personal backup (M7.5, [SPEC-11 §4.2](SPEC-11-data-trust.md#42-content)) because no other computer has them; the rest of `bulletin` does not (the *read* state and the queue are rebuilt, the sets come back from synchronisation).

## 3. The announcements board (M14.2)

### 3.1 The `news` set

A set synchronised on `GUILD`, with three record types:

| Record | Id | Fields | Who writes | `maxBytes` |
|---|---|---|---|---|
| Announcement | `N:<author GUID>:<n>` | `title` (1–60 bytes), `body` (0–600 bytes, at most 12 lines: line breaks are valid), `pin` (`true` or absent: pinned to the top), `until` (expiry day), `created`, `edited` (time of the last text change, if any), `state` = `open` \| `withdrawn` | the author's account, if it is a **writer** (§3.2) | 1024 |
| Writers | `W` | `r` = from 0 to 10 ranks `{ i = rank index, n = rank name }` | officers and Guild Master | 768 |
| Removal | `X:<announcement id>` | `why` (0–80 bytes, optional: only the author and the officers see it) | officers and Guild Master | 256 |

The sizes are estimates from `Config.EstimateSize`, which also counts the field names, confirmed in M14.2 with the fields at their maximum (`Tests/test_news.lua`; the `W` record with 9 ranks with 32-byte names exceeds the 512 estimated in M14.1: 768). The number `n` grows per author (`bulletin.next`, never below the highest one kept). `until` is from 1 to `News.MAX_DAYS` = 60 days after the day of `created`, `News.DAYS` = 14 by default: every announcement expires (the M14.2 criterion).

### 3.2 Who writes

The **writers** are the Guild Master, the officers (the same roster `officer` that NET-12 uses) and the **ranks chosen** by the guild in the `W` record, with the same form and the same rules as the handbook writers ([SPEC-15 §3.3](SPEC-15-guild-handbook-loot.md)): a rank counts only if, in the roster of whoever receives it, the index `i` still has the name `n`. Without a record the officers and the Guild Master count: the default is **a single constant**, `News.WRITERS = "officers"` (SPEC-10 Q57). `News.IsWriter(member)` is the only point that decides, for the interface and for the trust rules. The rank choice is at the bottom of the page, for officers only (*Who can post*).

The choice lives **in the `news` set**, not in `guildcfg`: a `v0.13` client rejects a `guildcfg` record with an id it does not know (reason `owner`, [SPEC-03 §8](SPEC-03-data-model.md#8-guild-settings-guildcfg)) and would count it against the officer who sends it; an unknown set instead is ignored without being counted (SPEC-02 §6).

### 3.3 Trust rules (NEWS-01…NEWS-05)

- **NEWS-01 Writers only.** An announcement is accepted if the author is a writer according to the roster of whoever receives it and it arrives first-hand (their account, NET-10), or if an officer relays it (NET-11) with the author's content. The id must begin with the author's GUID (`owner`): an announcement is modified and withdrawn only by the character who wrote it (SPEC-10 Q63). The author may have lost the rank afterwards (`authorAny`): the announcement stays valid until it expires, but a new revision of it arrives from a non-writer and is rejected (`authority`). This is the M14.2 criterion ("only writers chosen by the guild can post").
- **NEWS-02 Form.** Fields and limits of §3.1; `until` between the day of `created` and 60 days after, not already past at the first write; `created` not after the record's `time`; no field beyond those of §3.1. Otherwise `owner`.
- **NEWS-03 Transitions.** The author changes `title`, `body`, `pin` and `until` (always within 60 days of `created`); `created` does not change (`locked`). `open` → `withdrawn`, never back (`locked`): to republish, a new one is written.
- **NEWS-04 Removal.** An `X:` record is accepted only from an officer or the Guild Master (NET-12, `authorAny`), with the id of an announcement (even one that has not arrived yet: it applies when it arrives). An announcement with its `X:` is shown to nobody, except the author and the officers, who see "Removed by an officer" and the reason. Nobody changes another person's text (BUL-04). `W` and `X:` from a non-officer: `authority`.
- **NEWS-05 Pace and limits.** At most `News.MAX_OPEN` = 10 open announcements per author (with their account) and 20 revisions per hour per author (`rate`); `News:Post` refuses beyond that (`limit`). In view at most 30 announcements, the most recent; at most **3 pinned** at the top (the most recent among those with `pin`; the others are shown like normal announcements, and the author knows it in the window).

### 3.4 Expiry and retention

- An announcement **disappears by itself** the day after `until`, on every client, from the date and without writing anything (the M14.2 criterion, "expired posts disappear").
- The record of an announcement is deleted **7 days after the end of the `until` day**, even if it is withdrawn or removed: until then it stays (hidden), so that a client that was offline does not bring it back to life. An `X:` is deleted 70 days after its `time`, longer than any announcement it can name (even one that has not arrived yet). `W` does not expire.
- An author who leaves the guild: their announcements stay until they expire, with the name dimmed.

### 3.5 New, read, notices

- **New** is an open announcement that this account has not read, or read in an older `rev` ("Updated"). It is marked read when its card stays in view for 2 seconds or with *Mark all as read*. The first time `bulletin` is turned on, announcements created more than 7 days ago count as read.
- The badge of the *Announcements* tab counts the new ones; the bar adds up the badges of the Home pages (ui-style §9.11).
- **Notice** `news.new` (level `normal`, once per announcement, key `<id>`; type switch `notify.news.off.new`): "New announcement from Alice: <title>". An edit does not repeat it. With `actions` off a line goes to chat. There is no Action Center provider (an announcement does not ask for an action).

### 3.6 The *Announcements* page

A list of **cards** (not a table: every announcement has a long text), therefore with the **Sort by** menu of [ui-style §9.9](ui-style.md#99-always-sortable-tables-owner-2026-11-27) (`Widgets.SortMenu`: *Newest*, *Expires soon*, *Author*; ascending or descending; pinned ones stay on top in every order). Each card: the title (Title medium), the `push_pin` icon if pinned, a *New* or *Updated* badge, the author in class colour, the date and "Expires in 5 days", the text. The panel search filters title, text and author.

- **Writers**: *New announcement* (the page's filled button) opens the window with *Title*, *Text*, *Pin to the top*, *Expires after* (segmented 3, 7, 14, 30 days, or *Other* with a number of days up to 60) and *Post* (filled). On their own card *Edit* and *Withdraw* (text buttons; *Withdraw* asks for **Confirm**).
- **Officers**: on every card *Remove* (text button, with an optional reason and **Confirm**); at the bottom *Who can post* (the ranks, like the handbook's *Writers*).
- Without announcements: an empty state ("No announcements yet." and, for the writers, the button).

## 4. The MOTD history (M14.3)

### 4.1 Reading from the game

The guild message is read with `C_GuildInfo.GetMOTD()` (in the Forever dump: returns `motd`, a string), otherwise with `GetGuildRosterMOTD()` (global, in the dump without a signature), through `Compat.Guild.Motd()`. The change arrives with the `GUILD_MOTD` event (in the dump, with `motdText`). Who changed it the game **does not say**: the dump has no API that gives it, and the guild event log ([SPEC-16 §5.1](SPEC-16-recruitment-trials-mentors.md#51-who-is-new), R19) does not list MOTDs. The history therefore says **when** a client saw each message, not who wrote it. **[to verify]** in M14.6: whether `GUILD_MOTD` also arrives at login (many clients send it to show the message in chat) and to all online members together.

- **Change seen live**: a `GUILD_MOTD` more than 60 s after login with a text different from `bulletin.motdSeen`. The time of the change is the event's time.
- **Change discovered at login**: 120 s after the first exchange of digests (so that the others' history has already arrived) the client reads the MOTD; if it differs from `motdSeen`, the change happened between `motdAt` (the last time this account saw the old text) and now.
- A `GUILD_MOTD` in the first 60 s is compared only later: until the login check is done, `motdSeen` and `motdAt` stay those of the previous session (otherwise a change that happened while the account was away would be lost). At the end of the first minute a client without events reads the message (without writing anything), so that a later change has something to be compared with.
- After the login check every read updates `motdSeen` and `motdAt`, also at logout (`PLAYER_LOGOUT`, if the text is the one already seen). An empty text is a MOTD that was **cleared** and is recorded as such ("(cleared)"); a client that reads an empty text without ever having seen anything records nothing.

### 4.2 The `motd` set

| Record | Id | Fields | Who writes | `maxBytes` |
|---|---|---|---|---|
| Entry | `M:<8 hex digits of Hash.Fast(text)>:<day of at>` | `text` (0–255 bytes, the text as the game gives it after cleaning: colour and link codes removed, leaving the label, then control characters and `\|`, a single line, cut to 255 bytes), `at` (time the client first saw it), `after` (optional: time before which the text was still the old one, for a change discovered at login) | **every member** with the addon who saw the change (§4.3) | 512 |
| Hidden entry | `X:<entry id>` | none | officers and Guild Master | 192 |

The id comes from the content (like the like entries): two clients that see the same change on the same day write **the same id**, and the store keeps **one** (`Store.Compare`: with equal `rev` the most recent `time`, then the greater author GUID; the same on every client). This is the M14.3 criterion ("two clients that saw the same change keep one entry").

### 4.3 Who records and when

A change is seen by all online members together: so that the guild does not write fifty identical entries, everyone waits and writes only if nobody else has already done so.

1. **Live**: an officer waits 2–10 random seconds, a member 20–90 s; if in the meantime an entry with the same id arrives, they write nothing. Two crossing writes give the same id (§4.2).
2. **At login**: the client writes only if the text differs from `motdSeen` and no entry it holds has the same text with `at` in the last 30 days; the entry has `at` = the time of the read and `after` = `motdAt`, after the same wait as in point 1. Whoever was online when it changed has already written the exact entry, which arrives through synchronisation before the read. A computer without `motdSeen` (new member, new computer) does not write if the most recent entry it holds already has that text.
3. **First time**: a client that holds no entry records the MOTD of that moment, without `after` if it had not seen a different text before; the history starts from there (Accord knows nothing about earlier messages, and the page says so with "History since …").
4. A client that already has 3 entries of its own for that day (MOTD-03) does not write more: the others would reject them, and another client that waits longer writes them.

An equal text written on two different days (the same message put back, or a change straddling UTC midnight seen later by a client) gives two entries: the page shows **a single row** for two consecutive entries with the same text, with the first time, and the tooltip tells both. The rule belongs to the interface: the data stay the same on every client.

### 4.4 Trust rules (MOTD-01…MOTD-04)

- **MOTD-01 Every member.** An entry is written once (`rev` 1) and its text does not change (`locked`). An entry is accepted first-hand from any member (NET-10) or relayed by an officer (NET-11); the id must be the one that the text and the day of `at` give (`owner`). Whoever writes it is the **author** of the record: the page says so in the tooltip ("Recorded by Carol"), not as the person who changed the message.
- **MOTD-02 Form.** `at` not after the record's `time` and not more than 24 hours before; `after` before `at`; no other field (`owner`). A text that contains `|` after cleaning does not exist: the cleaning removes it before computing the id, the same way on every client.
- **MOTD-03 Pace.** At most 3 entries per day and 10 per hour per author (`rate`): an honest client writes one per change.
- **MOTD-04 False entries.** A member with a modified addon can write a text that the game never showed. This cannot be excluded offline (the game gives no history); for that reason (SPEC-10 Q58): the row of the current MOTD is marked *Current* when the text is the one the game shows; an entry that this client also saw has *Seen here too* in the tooltip; an officer **hides** a false entry with an `X:` record (NET-12, `authorAny`), which applies on every client and prevents the same entry from coming back (a client that rewrites the same id already sees it hidden). Hidden entries stay visible, dimmed, only to officers.

### 4.5 Retention

An entry is deleted **180 days** after `at`; the page shows the 100 most recent entries (SPEC-10 Q58). An `X:` is deleted together with its entry (the day is in the id; *Show again* is the same record with `del`, which stays until then). Nothing of the MOTD goes into the backup.

### 4.6 The *MOTD history* page

A sortable `Widgets.DataTable` ([ui-style §9.9](ui-style.md#99-always-sortable-tables-owner-2026-11-27); by date by default, descending): *Date* ("2026-11-12 21:04", or "between 2026-11-10 and 2026-11-12" with `after`), *Message* (the text on one line, in full in the tooltip), *Status* (*Current* in `accent-text` for the current message). The row tooltip: who recorded it, *Seen here too*, the merged entries. The search filters the text. Officers, on the chosen row, *Hide entry* (with **Confirm**) or *Show again*. A row at the bottom says since when the history starts ("History since 2026-11-28") and that Accord does not know who wrote a message.

No notice: the game already shows the new MOTD in chat.

## 5. Polls (M14.4)

### 5.1 The `polls` set

One record per poll, written by the **officers and the Guild Master** (`Polls.WRITERS = "officers"`, a single point, SPEC-10 Q59), like the guild goals (NET-12 with `authorAny`: it stays valid if the author loses the rank):

| Field | Values | Notes |
|---|---|---|
| id | `Q:<n>` | `n` is the creation time in seconds (like `G:<n>` of the goals, [SPEC-17 §7.1](SPEC-17-guild-economy.md#71-the-goals-set)) |
| `q` | 1–120 bytes | the question |
| `o` | 2 to `Polls.MAX_OPTIONS` = 6 choices, each 1–40 bytes, all different | the order is the written one |
| `closes` | time | from 1 hour to `Polls.MAX_DAYS` = 14 days after creation; 3 days by default |
| `results` | `end` \| `live` | when the totals per choice are visible (§5.4); `end` by default |
| `created` | time | |
| `state` | `open` \| `cancelled` | *closed* is not written: it is so after `closes` |

`maxBytes = 768` (confirmed in M14.4: a poll with 6 choices of 40 bytes and the 120-byte question fits). Two polls opened in the same second by this client take the next free second (`created` may precede the write by a few seconds); two officers who open them in the same second give the same id and one remains, as for the goals. At most `Polls.MAX_OPEN` = 5 open polls per guild (`Polls:Create` refuses beyond that, `limit`). Wrong form: `owner`; a sender who is not an officer: `authority`. After creation only `closes` (only later, up to 14 days from creation, and only before closing) and `state` (`open` → `cancelled`, never back) change; `q`, `o`, `results` and `created` stay as they are (`locked`): a wrong question is cancelled and a new one is written. Two writes of the same `rev` follow `Store.Compare`.

**Retention**: a poll and its ballots are deleted **30 days** after `closes` (or after cancellation); the page shows among the closed ones those of those 30 days.

### 5.2 The vote, through the notary

The vote follows the like's path ([SPEC-07 §2.2](SPEC-07-reputation-social.md#22-votes-and-book-datalikeslua-m42)), with a message of its own, **`BALLOT`**, so that a `v0.13` notary does not mistake it for a like:

1. **Voter's queue.** `Polls:Vote(pollId, option)` puts the vote in this computer's queue (`bulletin.pending`, shared by the account's characters) and hides *Vote* on all the account's characters. Every 15 s the queued votes go by `WHISPER` (`BALLOT`, `k = "v"`, `p` = poll id, `o` = the choice, `n` = random vote number) to the notary chosen by `Notary:Choose`, **among the officers who speak M14 only** (their `HELLO` carries the `bt` field, §9.2). None available: the vote waits (*pending*). A `BALLOT` lives 40 s and is not saved for the next login (the queue is). A vote still in the queue at closing is removed, and the row says so ("The poll closed before an officer could count your vote").
2. **Notary checks** (POLL-03): sender in the roster; known account (its `accounts` record with the token); known poll (otherwise `unknown`, retry), open and not cancelled according to the notary's time (`closed`); choice among those of the poll (`option`); no ballot of the same account for that poll (`dup`, below); no character outside the voter's account publishing the same token (`conflict`, like the likes); at most 20 votes per minute per sender (`rate`). An officer with a salt acts as notary for their own votes, without messages. The code is that of the likes: `Notary:Choose` (with a filter: only peers whose `HELLO` carries `bt`, `Sync:Peers()` → `bulletin`), `Likes:AccountChars`, `Likes.TokensOf` and `Likes:TokenConflict`.
3. **Receipt.** The notary answers by `WHISPER` with `BALLOT` `k = "r"` (`p`, `n`, `r` = outcome). `ok` and `dup` mark the poll as voted by this account (`bulletin.voted`); `closed`, `option` and `conflict` remove the vote from the queue and say so; `unknown`, `nosalt` and `rate` retry later (the same waits as the likes). A receipt counts only if it comes from an officer of one's own roster and carries the vote number. With `dup` the choice is not known here (another character of the account voted from another computer): the row says "Your account already voted, from another computer". **Without a receipt** within 45 s the vote goes back **once to the same notary** (`Polls.SAME_NOTARY = 2`) before moving to the next one: the vote may have arrived and the receipt been lost, and another notary would not see that ballot before publication (point 4) to say `dup` (found by the measurement of §9.3).
4. **Publication.** The notary puts the ballot in its `Store` and sends it on `GUILD` as a `REC` of the `ballots` set, **collected with the others and with a random delay of 60–300 s** (`publishDelay = { 60, 300 }` in the `Net/Store.lua` definition, which `Net/Sync.lua` respects for local writes; the `time` is set by `stamp`, §5.3; not immediately: whoever watches the messages on `GUILD` does not link a ballot to someone who just entered the game).

The vote **cannot be changed or withdrawn** (SPEC-10 Q59), like a like: the ballot ledger is append-only.

### 5.3 The `ballots` set

| Field | Values | Notes |
|---|---|---|
| id | `B:<n of the poll>:<a>` | `a` = the first 16 hex digits of `HMAC-SHA256(salt, "poll:" .. pollId .. ":acct:" .. account key)`; the account key is the smallest GUID among the account's characters proven by the mutual list (`Accounts:AccountKey`) |
| `poll` | poll id | |
| `o` | 1–6 | the choice |
| `p` | 32 hex digits | `HMAC-SHA256(salt, "poll:" .. pollId .. ":tok:" .. voter's token)` |
| `t` | 16 hex digits | `HMAC-SHA256(salt, "poll:" .. pollId .. ":char:" .. GUID of the character who votes)` |

The record's `time` is the poll's `created`, not the time of the vote (so not even the record says when it was voted). `maxBytes = 256`. Author = the notary. The salt is the ring's current one (SPEC-07 §2.1).

- **Pseudonyms per poll.** `a`, `p` and `t` contain the poll id: the ballots of the same account in two different polls are not linked to each other, nor to the like entries.
- **Double vote** (the M14.4 criterion, "a second vote from an alt is refused"). The notary compares, with **every** salt of the ring, the account's `a`, the `p` of each token of the voter's characters and the `t` of each of their characters with the ballots of that poll that it holds: one that matches is `dup`. So an alt, another computer (a new token) or an account that a character joined later cannot vote twice.
- **Two notaries together.** A main and an alt voting at the same moment toward two different notaries give **the same id** (the account key is the same): every client keeps one of the two, and the same one. Under M25's sync it was the ballot of the author with the **greater** GUID (same `rev` 1, same `time`), even if the other arrived first. On the new sync engine (M30.3, [SPEC-29 §5](SPEC-29-sync-engine.md), the set is *append*) the rule is the engine's, the one of the likes: the version with the first stamp counts, and of two at the same stamp the one first in the order of the leaves; nothing replaces it, and a new one names nothing. It is the same on every computer, so the totals are equal; which of the two notaries it is does not matter, and `Tests/test_polls.lua` no longer says (it said the greater GUID, and held only when the draw of `math.random` gave it: red on CI, 2026-12-23).

### 5.4 Trust rules (POLL-01…POLL-06)

- **POLL-01 Polls only from officers.** As §5.1 (`authority`, `owner`, `locked`).
- **POLL-02 Ballots only from officers.** The `Store` accepts a ballot only from an officer (NET-12; the author may no longer be one, `authorAny`), only with `rev` 1, with the id beginning with the number of its `poll` and `a` of 16, `p` of 32 and `t` of 16 hex digits (`owner`); apart from the two-notaries rule (§5.3), it never replaces a ballot it has (`immutable`).
- **POLL-03 Notary checks**: those of §5.2. Closing is checked by **the notary**, with its time: whoever receives a ballot does not judge it by the arrival time (an offline client receives it days later and must count like the others).
- **POLL-04 A ballot that arrives before its poll** waits (`wait`, at most 10 minutes and 200 records, not counted against the sender, like ORD-05). A ballot with a choice beyond those of the poll: `owner`. The ballots of a cancelled poll stay until deletion but are not counted.
- **POLL-05 The totals.** For each choice, the number of the poll's ballots with that `o`. Same records, same numbers: with the converging store, **every client shows the same totals** (the exit criterion). A ballot counts even if the voter left the guild afterwards (it is not known who they are).
- **POLL-06 Who sees what** (SPEC-10 Q59 and Q60): the **number of voters** is always visible; the totals per choice with `results = "end"` only after `closes` (for everyone, officers included); with `live` immediately, but only from **5 ballots** up (with fewer, a changing total says too much about who just voted). **No view** says who voted or what: the voter sees their own choice, kept only on their computer ("You voted: Saturday").

**Known limits** (written in the wiki, as for the likes; SPEC-10 Q60): the notary sees who votes and what at the moment it receives the vote; an officer who has the salt, with a modified addon, can recompute the `a` of every account (the account keys are public GUIDs) and so know who voted what; an officer with a modified addon can invent ballots. A member without the salt links no ballot to anyone. Two officers with a different current salt at the same moment (the ring not yet aligned after a login) can count twice an account that votes with two characters through two notaries at the same instant, or a voter whose receipt got lost twice and who moves to a second notary: rare, and written here. The ring stays misaligned until one of the two officers comes back (the notary asks for the salts after login, SPEC-07 §2.1).

### 5.5 Action Center and notices

- **The `polls` provider** ([SPEC-13 §2.1](SPEC-13-action-center-notices.md#21-the-provider)), registered by `Data/Polls.lua` with `feature = "bulletin"`: every open poll that this account has not voted ("Vote: <question>", urgency 1, with the closing); the row opens the *Polls* page on the poll and disappears with the vote or at closing.
- **The notices** of the `polls` module (level `normal`, switches `notify.polls.off.<type>`): `new` (a new poll, once), `results` (the totals of a poll voted by this account are visible, once, at closing). The first time, everything already there counts as seen.
- The badge of the *Polls* tab counts the open polls not voted.

### 5.6 The *Polls* page

The *Open* and *Closed* chips (filters, ui-style §9.11). A sortable `Widgets.DataTable`: *Question*, *Closes* (or *Closed*, with the date), *Votes* (the number of voters), *You* (*Voted*, *Pending*, *Not voted*; empty for closed unvoted ones). The chosen row opens the **detail** under the table:

- **Open, not voted**: the choices as radio buttons and *Vote* (the page's filled button; asks for **Confirm**: "A vote cannot be changed"); the text says that the vote goes through an officer and that nobody sees who voted what.
- **Voted, or totals visible**: for each choice the text, a `Widgets.ThinBar` (`accent` on `surface-3`; the most voted choice in `ok` once the poll is closed), the number and the percentage in mono; one's own choice has the *Your vote* mark. Totals not yet visible: "Results when the poll closes (in 2 days)" or "Results from 5 votes".
- **Officers**: *New poll* (tonal button in the toolbar; in the window the filled button is *Create poll*: question, 2 to 6 choices with *Add option*, *Closes after* segmented 1, 3, 7 days or a date up to 14, *Show results* segmented *When it closes* / *Live*); on the chosen poll *Extend* and *Cancel poll* (with **Confirm**). If in the last 7 days no other officer with M14 has been heard, the window says so: "Votes are counted by an officer with this version: until another one is online, only you can count them" (R27).

## 6. Kudos: a reason with the like (M14.5)

### 6.1 What they are

A **kudos** is an optional text of at most `Kudos.MAX` = 120 bytes (one line, no line breaks) that accompanies a **new like**: "Thanks for the Onyxia run!". Only the recipient receives it; the like stays what SPEC-07 made it (anonymous, irrevocable, one per account). The recipient sees it **without the name** of the sender, unless the sender chooses *Sign it with my name* (off by default). The reason **never travels on `GUILD`** nor in a record (BUL-03; the M14.5 criterion).

A reason goes only with a like given from M14 onwards (SPEC-10 Q61): a like already given no longer has a button, and a reason without a like would open a channel of anonymous messages.

### 6.2 The path, through the notary

The reason does not go from the voter to the recipient **directly**: a whisper carries the sender's name, supplied by the server, and a modified addon of the recipient would read it. It goes through the **notary**, who already sees the name when it receives the like (SPEC-07, known limits), and reaches the recipient with the notary's name as sender.

1. **With the like.** With `bulletin` on, the like confirmation (the second click of SPEC-07 §2.3) becomes a **dialog** (ui-style §9: confirmations are dialogs), opened by the *Like* button of the Reputation page and of the member card: "A like cannot be taken back", the *Add a reason (only <name> will read it)* field, the *Sign it with my name* switch (off) and *Like*, the filled button. The reason stays in this computer's queue (`bulletin.kudosOut[recipient GUID] = { r, s, n, at, e, next }`) with a random number; the queue is written **before** the like, because an officer with the salt records their own like immediately, without messages (`Kudos:Give`). A `Kudos.Clean` removes `|`, control characters and extra spaces; beyond 120 bytes the dialog says so and does not give the like.
2. **After the receipt.** When the like has the `ok` receipt (the ledger entry, `e`: `LIKE_RESULT` now carries the entry id as third argument), the client sends by `WHISPER` to a notary that speaks M14 `KUDOS` `k = "send"`: `e` = the id of the like entry, `r` = the reason, `s` = `true` if signed, `n` = a random number. With `dup` (like already given) the reason is removed and the confirmation already said so (the button exists only if the like is not given).
3. **The notary checks** (KUD-02): the entry `e` is in its ledger; with a ring salt the entry's pseudonym is that of one of the sender's tokens, or the `tag` that of one of their characters (the like is the sender's); the entry's recipient has an online character with Accord that speaks M14 (heard recently); at most 10 kudos per hour per sender (`rate`). Then it sends to the recipient's online character `KUDOS` `k = "give"`: `e`, `r`, `n` (a number of its own), `l` (the ledger entry, so that the recipient has it at once and checks it like any record) and, only if signed, `s` = the name of the character who voted (the roster one, not written by the sender: an `s` that is not `true` is `bad`). The notary **keeps nothing**: for 30 s, in memory, only the two numbers and the two names to route the answer; never the reason. Without a salt, or without the entry `e` (not yet arrived), it answers `unknown`, and the sender retries after 60 s.
4. **The recipient** answers `KUDOS` `k = "ack"` to the notary (`n`, `r` = `ok` \| `bad`), which answers the sender `KUDOS` `k = "r"` (`n`, `r` = `ok` \| `offline` \| `bad` \| `rate` \| `unknown`). `ok` and `bad` remove the reason from the queue (`bad` says so in chat); `offline` (no character of the recipient online, or the recipient did not answer within 30 s) and `rate` retry after 15 minutes, with any notary, for at most **14 days** from the like; then the reason is removed and the client says so once ("Your note to Bob could not be delivered").

A `KUDOS` lives 40 s and is **not saved** for the next login, not even if it is still queued when leaving the game (`Transport:SaveQueue` skips it: the reason does not enter the saved variables of the sender or of the notary; the sender's `kudosOut` queue does, and retries). Without officers that speak M14 the reason waits like a vote. Without an answer from the notary within 45 s that notary is skipped for 5 minutes and the reason retries after 60 s.

### 6.3 Trust rules (KUD-01…KUD-04)

- **KUD-01 Only from the notary.** The recipient accepts a `give` only from an officer of its own roster; a member who sends a `give` directly is ignored (and counted in `/accord debug`).
- **KUD-02 Only from the one who gave the like.** The notary forwards only the reason of the voter of entry `e` (§6.2 point 3); a member does not attach a reason to someone else's like.
- **KUD-03 One per like.** The recipient keeps **one** reason per ledger entry: a `give` with an `e` it already has is ignored; the entry `e` must exist in its `likes` (if it has not arrived yet the reason waits 10 minutes, then is discarded) and have as recipient a character of its account. So a modified client does not send ten reasons with one like.
- **KUD-04 Form.** `r` from 1 to 120 bytes after cleaning, one line; `s` only a character name from the roster. Otherwise `bad`.

**Known limits**: the notary sees the reason and who sends it while forwarding it; an officer with a modified addon can keep it or invent one (as they can invent a like). The recipient, with a modified addon, reads the notary's name, not the voter's.

### 6.4 Received kudos

`bulletin.kudos[e] = { r, s, day, at }`: at most 100 (the oldest drop out), only on this computer, never in a record or a message. They are deleted one by one (*Delete*) or all. A **notice** `kudos.got` (level `normal`, once per entry) says "Someone left you a note with a like: <text>" (or "Alice left you …" if signed).

### 6.5 The *Kudos* page

A sortable `Widgets.DataTable` of the received kudos: *Date*, *Note*, *From* (*Anonymous* in `text-3`, or the signed name in class colour). Above, a line: "Notes that came with your likes. Only you can see them; they are kept on this computer." On the chosen row *Delete* (with **Confirm**). Without kudos: the empty state with the explanation of how they are given (from the *Like* button of a member card or of the Reputation page).

## 7. Alongside

- The **member card** (SPEC-05) does not change, except for the reason field in the like confirmation (M14.5). No section tells another person's kudos or their votes.
- The **Reputation page** (likes) has the same reason field in the confirmation.
- The **Action Center** has the poll rows (§5.5); announcements have a notice, not a row.

## 8. *What I share*, appearance, diagnostics, demo

- **What I share** ([SPEC-11 §5](SPEC-11-data-trust.md#5-what-i-share-panel-m76)), with `ShareModel.Add` and `def.feature = "bulletin"`:
  - **MOTD history** / *Storico del MOTD* (`motd`): *the whole guild*; "The guild messages this computer saw, with when it saw them.";
  - **Poll votes** / *Voti dei sondaggi* (`ballots`): *one officer (the notary)*; "Your choice goes to one officer, who publishes it without your name. Only you see what you voted.";
  - **Notes with likes** / *Motivi dei like*: *the person you like, through one officer*; "Signed only if you choose.";
  - **Notes you received** / *Kudos ricevuti*: *only on this computer*;
  - for the writers, **Announcements** / *Annunci* (`news`): *the whole guild*; for the officers, **Polls** / *Sondaggi* (`polls`): *the whole guild*.
- **Appearance**: everything according to [ui-style §9](ui-style.md#9-the-material-3-rules-adr-0027) (Material 3, [ADR 0027](../adr/0027-material-3-rules-adapted-to-accord.md)). The pages are tabs of the Home and Community row (§9.11), without a third level: the polls' *Open* / *Closed* are filter chips; the choices (*Expires after*, *Closes after*, *Show results*) are segmented selectors. Every column list is a sortable `Widgets.DataTable` with the chosen row in `secondary-container` (§9.9); announcements are cards with the *Sort by* menu. At most **one filled button** per page or dialog (*New announcement*, *Post*, *Vote*, *Create poll*); repeated actions on cards and rows are text or tonal buttons; the *New* and *Updated* badges are informative (16 % of the `accent` tint), *Current* is `accent-text` text; the totals bars are `Widgets.ThinBar`; confirmations are dialogs. Icons are Material Symbols (§9.10): `push_pin` for a pinned announcement; the empty-state symbols (`campaign`, `history`, `how_to_vote`; for *Kudos* the like's `heart`, already in the atlas, in place of `volunteer_activism`) are confirmed in each page's step and added to the atlas with `tools/make_icons.py` (a new icon needs a game restart, not just `/reload`). `Tests/test_ui_m3.lua` opens the new pages.
- **`/accord debug`**: for `news`, `motd`, `polls` and `ballots` the number of records and the rejections by reason; for the MOTD the last read (time, not the text) and how many entries this client wrote and how many it avoided because they had already arrived; for votes and kudos how many are queued, how many notaries that speak M14 are heard, the receipt outcomes by type; the `give` messages ignored (KUD-01). Never names, GUIDs, texts, choices or pseudonyms (SPEC-09 §6).
- **Demo** (M7.4, `Data/Demo.lua`, only with `bulletin` on): M14.2 four announcements (one pinned, one new, one that expires tomorrow); M14.3 five MOTD entries (one "between", one hidden by an officer); M14.4 three polls (one open and not voted, one open with live totals, one closed with the results); M14.5 three received kudos (one signed). In the demo nothing is sent and no vote goes to a notary.
- **Backup** (M7.5): only the received kudos (§2.4), in `guilds[key].kudos` (a list of `{ e, r, s, day, at }`), with their form rule in the validation of SPEC-11 §4.4. A backup **with** kudos is of format **2** (an older addon rejects it with "newer" instead of saying "unusable"); without kudos it stays format 1, which earlier versions read. An import adds the kudos that are missing and does not change those that exist.

## 9. Traffic

### 9.1 Estimate

For the 50-client guild of [SPEC-02 §4](SPEC-02-network-protocol.md#4-synchronisation):

| Part | Where it travels | Estimate |
|---|---|---|
| *Read* state, one's own vote choice, received kudos, queues | nowhere | 0 |
| `news` | `GUILD`, `bt` digest | an announcement of 150 to 700 B on the wire; a few announcements a week with the edits: less than **1 B/min** per client |
| `motd` | `GUILD`, `bt` digest | an entry about 150–350 B, one per change (at most 2–3 if the waits cross); a few changes a week: negligible |
| `polls` | `GUILD`, `bt` digest | a poll about 400 B; a few polls a month: negligible |
| `ballots` | `GUILD`, `bt` digest | a ballot about 140 B on the wire, collected by the notary into one `REC`; 40 voters = about 6 KB in all per poll, spread over the days: less than **1 B/min** |
| `BALLOT`, `KUDOS` | `WHISPER` | a vote and the receipt about 80 B; a kudos 4 messages of about 100–200 B; once per vote or per like |
| `bt` digest | `HELLO`, `BHELLO`, `DIGEST` | 11 bytes per author who has M14 records (the writers, whoever recorded a MOTD, the notaries), only from whoever has `bulletin` on |

**The first exchange.** The day `bulletin` is turned on no M14 record exists, except the first MOTD entry (§4.3, point 3): they are born from clicks, spread over the following days. M14 **does not add** to the first exchanges of M10–M13 and the limit **does not rise** (BUL-06): with an aligned guild the average is at most **450 B/min** and the busiest client **2 KB/min**; for the first exchange the ceilings accepted with SPEC-10 Q26 and Q39 remain ([SPEC-09 §7](SPEC-09-quality-release.md#7-shared-traffic-budget-m10)).

### 9.2 The `bt` digest

The sets `news`, `motd`, `polls` and `ballots` do not exist for any already released client (up to `v0.13.0`): by the rule of SPEC-02 §4 ("a set that an already released client does not know never enters an existing digest type") they have a **digest type of their own**, a single one for the four (`summary = "bulletin"` in the `Net/Store.lua` definitions; key of `"~" .. GUID`, `Sync.BulletinName`), in `bt` of the `HELLO` and of the `DIGEST` and in `btb` of the `BHELLO` (1 block, `Sync.BT_BLOCKS = 1`). **Never** the census's `summary = "extra"`, nor `econ`: a `v0.13.0` client computes `c` with the census only and `ec` with the M13 sets only, and a digest with the M14 sets inside would never equal its own (the errors fixed with the catalogue and mentors digests, SPEC-02 §4). It is sent only with `bulletin` on (even empty, so that whoever knows the sets is distinguished from whoever does not, and it is the sign that an officer can act as notary for the polls, §5.2); sending, requesting and relaying are those of §4.2 and §4.3 of SPEC-02, as for `ec`. The four sets are born together in `v0.14.0` and are turned on together: the type is born with M14.2 (the first set) and the others join it at their steps.

**The `BHELLO` is full.** In M13.2 a `BHELLO` of 1000 authors with the digests of the time measured **509 B** against the **512 B** limit of [SPEC-11 §6.5](SPEC-11-data-trust.md#65-the-1000-logins-test), and that test did not yet count the mentors' `mnb`. `btb` adds 3 bytes and its name. M14.2 redoes the measurement with **all** the digests (`b`, `cb`, `hbb`, `rcb`, `ecb`, `mnb`, `btb`, `Tests/test_news.lua`). If it exceeds 512 B, the SPEC-10 Q62 proposal applies: the limit goes to **640 B**, still **3 pieces** of AceComm (a 3-piece `BHELLO` carries about 730), with the note in SPEC-11 §6.5 and the risk R25; no existing digest changes form, because a `v0.13` client must keep comparing them.

**M14.2 measurement** (`Tests/test_news.lua`, 1000 authors, all the digests with `mnb` and `btb`): **537 B**, over 512. Q62 therefore applies: the `BHELLO` limit is **640 B**, still 3 pieces.

### 9.3 Measurements

Every step that writes a set measures it in the simulator (`Tests/test_sync_sim.lua`, the M10.8 scenario: 50 clients, 45 minutes, logins and logouts), with a load higher than the real one: M14.2 a new or modified announcement every 5 minutes with the text at its maximum; M14.3 a MOTD change every 10 minutes seen by all online clients (the measurement also says how many entries are written per change: the target is one); M14.4 two polls and 40 votes through the notaries. The test enforces the limits above and checks that a client without `bulletin` (or a fake `v0.13.0`) neither receives nor sends anything of M14 beyond the `REC`s on `GUILD`, which it ignores, and that its `c`, `ec` and `mn` digests stay equal to those of a new client.

**M14.4 measurement** (`Tests/test_polls.lua`, 44 clients with 2 officers, 1 % loss, two polls and 40 votes, one every 15 s, through the notaries, 25 minutes): average **157 B/min** per client, the busiest (a notary) **1716 B/min**; every client counts 20 and 20 voters with the same totals.

**M14.3 measurement** (`Tests/test_motd_history.lua`, 50 clients, 45 minutes, one change every 10 minutes with a text of about 240 bytes): **one entry per change** (5 changes, 5 entries; sometimes two clients write before receiving the other's entry, with the same id, and one is kept); average 230 B/min per client (205 without the changes), the busiest 821 B/min.

## 10. What stays out

- **No MOTD written by Accord** (BUL-01) and no publication of an announcement in the guild chat: whoever wants can copy it by hand.
- **No multi-choice, weighted or changeable-vote polls** in M14 (SPEC-10 Q59); no member polls.
- **No replies to kudos** and no list of kudos given: an anonymous message with a reply would be an anonymous chat.
- **No comments under announcements** (the guild chat already exists).

## 11. Tests per step

| Step | File | Cases |
|---|---|---|
| M14.2 | `Tests/test_news.lua` | only writers publish, even against a forged client, a chosen rank and a renamed one (criterion); an expired announcement disappears by itself on every client (criterion); a withdrawn one does not come back; an officer's removal, even before the announcement; pinned ones at most 3; new, read, updated; the notice once; form, pace, limits; the `bt` digest is born, a fake `v0.13` client sees `c` and `ec` equal to before and receives nothing; the 1000-author `BHELLO` with all the digests (§9.2); traffic; switch off |
| M14.3 | `Tests/test_motd_history.lua` | two clients that see the same change keep one entry (criterion), even with crossing writes; whoever arrives later sees the old entries; the change discovered at login with "between"; a cleared MOTD; a text with `|`; consecutive equal entries in one row; a false entry hidden by an officer and not rewritten; pace; `GuildSetMOTD` never called (BUL-01); retention and maximum; traffic (how many entries per change); switch off |
| M14.4 | `Tests/test_polls.lua` | an officer opens a poll, a member does not (`authority`); a second vote from an alt is refused (`dup`, criterion), even with a new token and from a character joined later; main and alt together toward two notaries: a single ballot on every client; the totals equal on every client, even for one that arrives days later (criterion); no view or record with the voter's name or GUID (criterion); `results` `end` and `live` with the threshold of 5; a vote after closing (`closed`); a `v0.13` notary never receives a `BALLOT`; the queue without officers and closing with the vote in the queue; ballot before the poll (`wait`); locked content; the Action Center provider and the notices; traffic; switch off |
| M14.5 | `Tests/test_kudos.lua` | the reason never travels on `GUILD` or in a record (criterion: all the simulator's messages are inspected); it arrives from the notary without the name, with the name only if signed (criterion); a `give` sent by a member is ignored; a reason for someone else's like is refused; one per like; offline recipient, retry and the 14 days; with `dup` no reason leaves; the received kudos only on this computer and in the backup; switch off |

## 12. What remains to verify in the client

In the M14.6 trial (`docs/checklists/M14.md`):

- the exit criterion: an officer opens a poll; a main and their alt try to vote and the second vote is refused; two other clients show the same totals after closing;
- the MOTD: `C_GuildInfo.GetMOTD` and `GetGuildRosterMOTD` on Forever, whether `GUILD_MOTD` arrives at login and to all online members, how long a game MOTD can be at most, whether the text carries colour codes or links (SPEC-10 R26);
- that the same change seen by two clients gives a single entry, and a change made while a client was offline appears with "between" at its login;
- votes and kudos in whispers between two computers with a `/reload` in between, with the notary on a third; a signed kudos and an unsigned one; the offline recipient and the retry;
- the Home and Community row with four pages in the narrow panel of the Guild window (*More*);
- the look of the four pages and of their windows in the three themes.
