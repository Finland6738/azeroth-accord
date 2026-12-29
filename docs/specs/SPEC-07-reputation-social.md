# SPEC-07: Reputation and social index

**Since M31.5 (2026-12-22):** the likes ledger and the co-play records travel with the new sync engine ([SPEC-29](SPEC-29-sync-engine.md)); its rules replace the relay of NET-11 and the checks of NET-12 and NET-13 that `Net/Store.lua` made on a received record (the same rules, signed: [SPEC-29 §10](SPEC-29-sync-engine.md#10-guild-keys-and-rights) and the policy `append` of the ledger in [annex A](SPEC-29-data-sets.md)). The whispers of a vote, of its receipt and of the salt (§2) go on with `Net/Transport.lua` as before.

## 1. Purpose

Two different signals: the **likes** say how much a player is appreciated by others; the **social index** measures automatically whether a player plays with many different companions or always with the same small group, and the **group map** shows whether the guild is splitting.

## 2. Likes

Decisions D1 and D2, [ADR 0007](../adr/0007-likes-one-per-account-irreversible-anonymous.md).

| ID | Requirement |
|---|---|
| LIKE-01 | An account gives **at most one like** to each other account. The Like button appears on every character of the recipient; after the vote it disappears from all. |
| LIKE-02 | Never to oneself nor to the characters of one's own account. |
| LIKE-03 | **Irrevocable**: there is no "remove like". The one exception is not a vote taken back: the likes **received** by an account that left the guild are deleted (§4). |
| LIKE-04 | **Anonymous**: the interface shows only the total of the recipient account, across all its characters. No view says who voted. |
| LIKE-05 | The vote travels in whisper to an **online officer** (the notary), never on `GUILD`. If no officer is online the vote waits in the queue and the tab shows "pending". |
| LIKE-06 | The notary verifies (sender in the guild, known account, not themselves, not already voted), computes the pseudonym `HMAC-SHA256(salt, voterToken)` and publishes the entry `{pseudonym, target, day}` on `GUILD`. |
| LIKE-07 | The `salt` is created by the first officer or the GM with the addon, travels only on `OFFICER` and stays only in the officers' clients. If the last officer with the salt leaves the guild, a new salt restarts from zero only for the new votes: the old entries remain valid. |
| LIKE-08 | Ranking: Reputation view with the list of accounts sortable by likes; visible to everyone. |
| LIKE-09 | Whoever does not have the addon can receive likes (on the character, which joins their account when they install the addon) but cannot give any. |

Known limits, written in the wiki: the notary sees who voted at the moment it receives the vote; an officer with a modified addon could invent votes (as in the game, officers are trusted); a modified addon that copies another member's token blocks the votes of both (`conflict`) until one of the two stops.

Since M14 ([SPEC-18](SPEC-18-board-polls-kudos.md)) the same notary also counts the **poll votes** (one vote per account, with one pseudonym per poll, §5) and forwards the **kudos**, the optional reason of a new like, to the recipient (§6); the like remains this one.

### 2.1 The secret and the notary (`Data/Notary.lua`, M4.1)

- **Who keeps the salt**: only officers and the GM. A client **uses** the salts (`GuildKey:Data().salts`, per guild) only as long as its character is an officer, and neither answers nor accepts a salt from someone who is not an officer in its **own** roster.
- **When the salts are deleted** (M26.4; owner, 2026-12-12 and 2026-12-13). Nobody can rebuild a salt, and without it a like could be given twice, so no single reading deletes one. The salts belong to the **account**, like the officer data of [SPEC-12 OFF-10](SPEC-12-officer-tools.md): they go only when **no** character of the account in the guild is an officer, seen **twice at least 60 s apart**, with the guild certain (no doubt of #683, no demo mode), the roster whole and the permissions of those ranks told by the client. The first look comes 60 s after the login, or after a change of guild or role, so a demotion that happened while offline is caught too (review DAT-07). "Not known" starts the count over and is asked again after 5, 15, then every 60 minutes. A character of the account whose last login was in this guild and that the roster does not show counts as *not known*: a partial roster gives the same answer as somebody who left. Its salts stay on disk, unused, until that character logs in again. The *Notary* section of `/accord debug` says how many are kept and what the last look gave.
- **No rotation.** The current salt does not rotate ([SPEC-10](SPEC-10-risks-open-questions.md) Q262). A salt = 32 random bytes, written in Base64.
- **Randomness**: the client has no secure random source (no API in the Forever dump). `Hash.RandomBytes` takes the SHA-256 hash of an entropy pool with many fresh reads (the profiler clock in a varying loop, the frame and server clocks, Lua's memory, the addresses of new tables) and with the arrival times of the addon messages collected in the session (`Hash.Stir`); the pool is renewed at every extraction. It is not a cryptographic generator, but the salt cannot be guessed from the time it was born.
- **The hash in the client**: SHA-256 and HMAC-SHA-256 are in pure Lua (`Core/Hash.lua`). WoW Forever's `bit` library is the old BitLib (`band`, `bor`, `bxor`, `bnot`, `lshift`, `rshift`, `arshift`, `mod`) **without** `ror`, `rol` and `tobit` (seen in the game, 2026-11-30): up to `v0.16.0` the hash asked for `bit.ror` and on Forever it did not work, so neither did pseudonyms, likes and kudos through the notary, poll votes and Secret Santa. Now it uses only `band` and `bxor` with two arguments; rotations, shifts and sums are exact arithmetic modulo 2^32, and every `bit` result is brought back into 0 .. 2^32−1 (a BitLib may give them signed). The tests run with Forever's `bit`, with unsigned and signed results. The *Hash* section of `/accord debug` says whether the hash works on this client (SHA-256 of "abc" against the known value) and which `bit` functions there are (R40).
- **Exchange**: `SALT` messages on `OFFICER`. 15–30 s after login (or promotion) an officer asks (`k = "q"` with the fingerprints of the salts they have: 12 hex digits of a hash, never the salt); whoever has salts that the asker lacks sends them (`k = "s"`) after 0.5–3 s, unless another officer has already sent them on `OFFICER`. Whoever hears fingerprints they do not have asks in turn (at most once a minute). `SALT` messages have a 60 s life: they are not saved for the next login.
- **Fallback for S5** **[to verify]**: as long as the client has not seen an addon message on `OFFICER` (capability `officerAddonChannel` other than `available`), every `SALT` message goes **also** in whisper to every officer with the addon heard recently (`Sync:Peers`), and a question that arrived in whisper has the answer in whisper.
- **Creation**: an officer who 45 s after asking still has no salt creates one and sends it. If two officers create one together, **all** are kept (a ring of at most 8, the oldest) and all use the same **current** salt: the oldest by creation date, then by fingerprint. The notary checks the double vote with **every** salt of the ring (M4.2), so two salts do not allow two votes.
- **LIKE-07**: if the last officer who has the salts leaves, the first officer who asks without an answer creates a new one; the old entries remain valid, but the double-vote check for the votes given with the lost salt is no longer there (limit written in the wiki).
- **Choice of the notary**: the client itself if it is an officer with a salt; otherwise the officers with the addon heard recently, in the order of a hash of the officer's GUID and the voter's GUID (always the same for a voter, distributed among the officers), skipping those already tried for that vote (`Notary:Choose`). None available: the vote stays in the queue (LIKE-05).

### 2.2 Votes and book (`Data/Likes.lua`, M4.2)

- **Voter's queue**: `Likes:Give(guid)` puts the vote in a queue kept on this computer for the guild (`GuildKey:Data().likes`, common to all the account's characters, with the list of accounts already voted). Every 15 s the queued votes go in `WHISPER` (`VOTE`, `g` = recipient's GUID, `n` = random number) to the notary chosen by `Notary:Choose`. No officer online: the vote waits (`pending`). A `VOTE` lives 40 s and is not saved for the next login (the queue is).
- **Receipt**: the notary answers in `WHISPER` with `LEDGER` (`g`, `n`, `r` = outcome, `e` = the new entry). `ok` and `dup` (already voted) mark the account as voted and the button disappears from all its characters; `self`, `target` and `conflict` remove the vote from the queue; `nosalt`, `unknown` and `rate` retry later (the same officer after 60 s; one who does not answer within 45 s after 5 minutes, meanwhile the next is tried). A receipt counts only if it comes from an officer of one's own roster and carries the vote's number.
- **Notary's checks** (LIKE-06): sender in the roster, known account (its `accounts` record with the token), recipient a member of the guild and not of the voter's account (`self`), no character outside the voter's account publishing the same token (`conflict`: the token is public and could be copied, and a copy would have the same pseudonym), at most 20 votes a minute per sender (`rate`). An officer with a salt acts as notary for their own votes, without messages.
- **Entry**: `{ pseudonym, tag, target, day }`, author = the notary. `pseudonym` = the first 32 hex digits (128 bits, truncation allowed by RFC 2104) of `HMAC-SHA256(salt, voter's token)`; `tag` = the first 16 of `HMAC-SHA256(salt, "char:" .. GUID of the voting character)`; `day` = realm day. Id = `<first 16 digits of the pseudonym>:<recipient's GUID>`. The entry goes in the notary's `Store` and the synchronisation sends it on `GUILD` as `REC` of the `likes` set, with the same rules as every record.
- **Double vote**: the notary compares, with **every** salt of the ring, the pseudonyms of every token of the voter's characters and the tags of each of their characters with the entries that have as recipient a character of the recipient's account. So a vote given again after a new token (another computer), from an alt, to an alt, or with another officer's salt is also `dup`.
- **Additions only** (LIKE-03): the `Store` accepts a `likes` entry only from an officer (NET-12), only with `rev` 1, only with the id derived from the content, and never replaces an entry it has (`immutable`). The author need not still be an officer: an entry remains valid if the notary left or was demoted (LIKE-07).
- **Total** (LIKE-04): the number of **distinct** `pseudonym`s among the entries whose recipient is a character of the account; characters joined only by a public note (`main:` / `alt:`) do not count. When two characters join later (reciprocal list, or the same BattleTag: [SPEC-05 §3](SPEC-05-roster-alts-contacts.md), correction of 2026-11-30) their likes add up without counting the same voter twice.
- **One per player also with the BattleTag** (correction of 2026-11-30): the voter's account and the recipient's are those joined also by BattleTag. The notary rejects as `dup` a second like to another character with the same BattleTag and a like given by another character with the same BattleTag (even with another token: two game accounts), and as `self` a like between the two; the button disappears from all characters. Likes already given to two now-joined characters count once per voter (distinct pseudonyms). Limit: two likes already registered before the correction from two game accounts of the same player (two tokens, hence two pseudonyms) remain two, because without the salt no member can know they are from the same voter; the new ones are rejected.

### 2.3 Likes interface (`UI/Reputation.lua`, M4.3)

- **Member's card**: a *Likes* section with the account's total ("the same on all characters") and, if one can vote, the **Like** button in the card's top row; the first click asks for confirmation (the button says *Confirm* and below it appears "a like cannot be withdrawn"), the second within 8 s gives the like. Then the row says "waiting for an officer" (LIKE-05) or "you gave the like": in both cases the button is not there, whichever character of the account voted and whichever character of the recipient is viewed (the memory is in the account's saved data on this computer; from another computer the button may reappear and the `dup` receipt removes it); on one's own characters there is no action (LIKE-02).
- **Roster**: no likes column (removed by the owner on 2026-11-30); the row's tooltip says whether the like is given or pending.
- **Reputation view** (LIKE-08), for everyone: one row per account with at least one character in the guild (the main if it is in the guild, otherwise the highest-level character). Columns (owner, 2026-11-30): a **heart** with no background (empty: like not given, a click gives it, with confirmation; full: given; clock: pending; none on one's own account), the **badge** and the **name** in the class colour (with *+n* for the other characters and *(you)* on one's own account), the **BattleTag** and the **Discord** name shared by the account ([SPEC-05 §4](SPEC-05-roster-alts-contacts.md#4-contacts); empty if not shared, one's own read from the game and from the settings), last login of the account (not in the narrow page), total likes. Level and rank are no longer there (owner, 2026-11-30). It sorts from the headers; the panel's search box filters by any character of the account; a click on the row opens the member's card in the Roster. No row says who voted (LIKE-04).
- **Likes badge** (owner, 2026-11-30): the share = likes received / **guild players with at least one character in the first five ranks** (Guild Master and the four below: rank index 0–4), at most 100%. Only the **icon** changes: all badges are **filled** and in the player's **class colour**, like the name (owner, 2026-11-30; replaces the per-level colour of the same day):

  | Share | Icon |
  |---|---|
  | no likes | `heart_broken` |
  | up to 10% | `kid_star` |
  | over 10 and up to 25% | `military_tech` |
  | over 25 and up to 50% | `workspace_premium` |
  | over 50 and up to 75% | `emoji_events` |
  | over 75% | `crown` |

  The badge's tooltip says the share and the number of players. In the light theme the colour darkens like that of the role icons (`RosterView.PaintRoleIcon`). The characters column and the rank column are no longer there.
- A notary's refusal (`self`, `target`, `conflict`) is said in chat. The view has **modes** in a **side menu** on the left of the page, like the Bank (`Widgets.SideMenu`, owner, 2026-11-30; [ui-style §9.11](ui-style.md#911-navigation-two-levels-owner-2026-11-27)): *Likes* `favorite`, *Social* `forum`, *Groups* `hub` (officers only), *Someone new* `person_search`; the open mode sits in a card next to it. In the panel inside the guild window and in a page narrower than 700 the menu shows only the icons. A mode reserved for officers has no row for the others.
- **Look (M6.14, [`ui-style.md`](ui-style.md) §3).** The modes are a row of chips (`Widgets.ChipRow`), hidden when there is only one. The likes: 28 pt rows with the rank (mono), the small square and the name in the class colour, the total in `accent-text` and the secondary **Like** button (the tooltip is the addon's); the header has the `DataTable` style with the sorted column in `accent-text`. The social index sits in a card (H2 titles, dimmed `text-3` rows, a player's rows light up on mouse-over). The group map is a card; each group has a theme colour (`Theme.SERIES`), the points are circles. *Someone new*: 30 pt rows with the class square, secondary *Whisper* and primary *Invite*. No colour is written in the files.

## 3. Social index

[ADR 0008](../adr/0008-social-breadth-index-from-co-play.md).

### 3.1 Recording (since M2, D6)

- SOC-01: every 60 s, if the player is in a party or raid (`IsInGroup`, `GetNumGroupMembers`, `UnitGUID("party1..4"/"raid1..40")`, `UnitIsInMyGuild`) with at least one other guild member, it adds 1 minute to **every pair** of guild members present in the group **[to verify]** S7.
- SOC-02: it also counts inside instances and raids; sending the data waits for the end of the lockdown.
- SOC-03: the data are published once an hour and at disconnection, per day; observers are never summed, and what counts per pair and day is what a second account confirms ([SPEC-33](SPEC-33-minutes-that-count.md)).

Implementation (`Data/CoPlay.lua`, M2.6; no view, only `/accord debug` with the counts):

- A 60 s `C_Timer.NewTicker`, started at login. Each count reads the group (`Compat.Group.Members`), keeps the guild members (`UnitIsInMyGuild`, otherwise the roster) and adds 1 minute to **every pair** among them, the player included. A member with a hidden GUID (secret value) is recognised by name, if readable, through the roster; if the name is also hidden it is **counted as unreadable and left out**, never guessed (`/accord debug` gives the number). When at least one count recognises the members without gaps the `groupGUIDs` capability becomes `available` **[to verify]** S7.
- The day is that of the realm calendar (`C_DateAndTime.GetCurrentCalendarTime`, otherwise the UTC date of `GetServerTime`), as a `YYYYMMDD` number. A pair does not exceed 1440 minutes a day.
- **Publication**: once an hour, at disconnection (`PLAYER_LOGOUT`) and at the first count of the next day (for yesterday). The minutes are kept in memory and go out only when they change; the lockdown delays the sending (Transport), not the counting (SOC-02). After a `/reload` the count restarts from what had been published.
- **Record in pieces**: id = `<observer>:<day>:<n>`, at most 100 pairs per record (a raid of 40 has 780 pairs: 8 pieces, each under the 8 KB limit), each piece with at least one pair of the observer (rule NET-13). Only the changed pieces are rewritten.
- Several observers of the same group are never summed (`CoPlay.Counted`, [SPEC-33](SPEC-33-minutes-that-count.md)): three simulator clients in the same group give 10 minutes, not 30. Retention 90 days (`Store:Prune`).

### 3.2 Calculation

For each account `a` in the window of the last 30 days:

- `m_b` = minutes played with account `b` (sum over the days, alts merged); `M = Σ m_b`
- `p_b = m_b / M`
- **effective companions** `N = exp(−Σ p_b · ln p_b)`
- `A` = accounts active in the window (at least 60 minutes of group play in the guild)
- **index** `= min(100, round(100 · N / (A − 1)))`

| Example (A = 41) | N | Index |
|---|---|---|
| 100 hours always with the same 4 people, in equal parts | 4 | 10 |
| 100 hours, half with 1 friend and the rest spread over 20 people | ≈ 8.9 | 22 |
| 60 hours divided equally among 30 people | 30 | 75 |

- SOC-04: below 5 hours of group play in the guild in the window the index is "not enough data".
- SOC-05: the member's card shows the index, `N`, the number of distinct companions and the 5 main companions with their share.
- SOC-06: the calculation is done locally, at most once every 10 minutes, in pieces so as not to block the client.

Implementation (`Data/Social.lua`, M4.4; the three examples above are numeric tests in `Tests/test_social.lua`):

- **Window**: the 30 realm days ending today, today included (`Social.CutoffDay`, date arithmetic without `time()`).
- **Observers**: per day and pair of characters the minutes that count of [SPEC-33](SPEC-33-minutes-that-count.md) (`CoPlay.Counted`, since M37.2; before, the maximum among the observers), never the sum.
- **Accounts**: characters become accounts with `Accounts:AccountKey` (the characters **proven** by the reciprocal list; a `main:`/`alt:` note joins nothing, as for likes); a pair of two characters of the same account is left out; minutes are summed over the days and the characters.
- **Minutes**: `M` = Σ `m_b` counts the minutes **per companion**: an hour with four guild companions is worth four hours. The pairs do not say how long the player was in a group, only with whom; "5 hours" (SOC-04) and "60 minutes" (for `A`) are measured this way.
- **A** = the accounts with at least 60 minutes in the window; the index exists only with at least 5 hours and `A ≥ 2`.
- **In pieces** (SOC-06): a job of the executor ([SPEC-28 §8](SPEC-28-sync-v2.md), M38.4) that may stop after about 2,000 pairs (at most 40 records), and every 40 accounts, when the frame has no room left; it waits for the end of a fight. It is recalculated only if the data (co-play records, accounts, contacts, addon census) have changed and the last calculation is older than 10 minutes (or if explicitly asked), the first time 90 s after login. Offline measurement: 200 accounts and 30 days (about 3000 pairs) in about 10 ms. The result also keeps the graph of the accounts (minutes per pair of accounts) for the group map and the suggested companions.

Interface (`UI/Social.lua`, M4.5):

- **Member's card** (SOC-05): *Social index* section with the index out of 100, the effective companions out of how many active players, the different companions, the time with guild companions (counted per companion) and the 5 with whom they played most with their share; a **tooltip** on the index row explains what it measures (and that it does not say who is a good player, R7). Under 5 hours: "insufficient data (x h of the 5 h)"; without group play: "no confirmed group play in the last 30 days"; under the time with guild companions, *of which seen by one player* when some of it is ([SPEC-33 §7](SPEC-33-minutes-that-count.md#7-what-the-pages-say)); before the first calculation: "calculating".
- **Roster**: no Social column (removed on 2026-11-27); the index is in the member's card and in the Reputation view, for whoever sees it.
- **Reputation view, Social mode**: one's own index with the same detail; for whoever sees the others, the list of everyone by index (insufficient data at the bottom), a row opens the card.
- **Who sees what** (SOC-12, Q3 **still open**): the proposal of SPEC-10 is in force, everyone their **own** index, officers and GM that of **everyone** (and the map, M4.6). The point to change when the owner decides is only one: `Social.OTHERS_VISIBLE_TO` in `Data/Social.lua` (`"officers"` or `"everyone"`). The calculation remains local and equal for everyone: the rule decides only what is shown.

### 3.3 Group map

- SOC-10: graph of the accounts (weight = minutes together); communities with weighted *label propagation*; **modularity** `Q` as the guild's mixing index ("low: everyone plays with everyone", "high: small groups").
- SOC-11: view with the list of communities (members, internal minutes against minutes towards the outside) and a graph of the players like Obsidian's graph view (owner, 2026-11-30; before, a drawing in circles).
- SOC-12: visible to everyone for the personal index; the complete map is for officers and GM (question Q3 in [SPEC-10](SPEC-10-risks-open-questions.md)).

Implementation (`Data/GroupMap.lua`, `UI/GroupMap.lua`, M4.6):

- **Graph**: that of the social index (minutes per pair of accounts in the last 30 days), computed once per result.
- **Communities**: weighted and deterministic *label propagation*: each account starts with its own label; in rounds, in a fixed order, it takes the label with most minutes among its companions (on a tie it keeps its own, otherwise the smallest); it stops when a round changes nothing (at most 30). Same data, same groups on every client.
- **Modularity** `Q = Σ_c [L_c/m − (d_c/2m)²]` (m = minutes of all pairs, `L_c` minutes inside `c`, `d_c` sum of the minutes of the accounts of `c`); reading: under 0.3 "well mixed", from 0.3 "some groups", from 0.5 "small groups".
- **Graph** (owner, 2026-11-30: "like Obsidian's graph view"): one node per account (its group's colour, radius `6 + 5·√companions` in world units) and a link for every pair with **at least 60 minutes** together. Force layout like Obsidian's (d3 style): centring 0.52, repulsion 10 (exact, all pairs), link strength 1 divided by the smaller degree, distance 250; 300 steps with `alpha` falling to 0.001 and friction 0.4; then up to 60 rounds of **collision** that leave 8 units between the edges of two points. Deterministic: phyllotaxis start, fixed order (group, companions, key), no random numbers; same picture at every opening and on every client. Computed once per result of the index; it runs in steps (`GroupMap.StepLayout`), at most 8 ms per frame, so a large guild spreads it over a few frames (200 accounts: about 2.6 s offline).
- **View** (*Groups* mode of the Reputation view, only for officers and GM while Q3 is open): the summary (reading and value of `Q`, players, groups, hours together), the graph on a graphite canvas ([ui-style §9.14](ui-style.md#914-the-groups-graph-owner-2026-11-30)) and the table of the groups with the players (by minutes together) and the minutes inside the group against those with the rest of the guild (the graph's accessible alternative). On the graph: the wheel zooms towards the pointer (from 0.5 to 8 times the whole view), dragging moves, − / + / *Fit* do the same with the buttons; the names appear fading in between 1.3 and 2 times the whole view. The pointer on a point: the point and its lines in purple, the companions remain, the rest at 15 %; a tooltip in a corner (on the side opposite the point) says group, companions, hours and the first 5 companions with the hours. A click opens the member's card. The lines are `Line` (`CreateLine`, `SetStartPoint`, `SetEndPoint`, `SetThickness`: in the dump, **[to verify]** in the client) attached to the centres of the points, so zoom and dragging do not recompute them.
- Proven offline: two triangles joined by a weak bridge give two groups and `Q = 2·(30/61 − 1/4) ≈ 0.4836`; four small groups give "small groups"; 200 accounts in a few milliseconds; the graph is the same at every calculation, no point touches another, in steps it arrives at the same picture; mouse-over, zoom, dragging and click in the view.

### 3.4 Suggested companions

- SOC-20: box "Play with someone new": members **online now**, of compatible level, with whom the player has played less than 30 minutes in the last 30 days; Whisper and Invite buttons (player's actions).

Implementation (`UI/Suggest.lua`, M4.7): *Someone new* mode of the Reputation view, for everyone. "Compatible level" = at most 5 levels of difference; the minutes are those of the social index graph (all the characters of the two players; with no calculation done yet they are 0); one row per player (their online character closest in level), first whoever has fewer minutes together, then the closest level, at most 12. **Whisper** opens the chat box with `/w Name ` (the addon sends nothing); **Invite** calls `C_PartyInfo.InviteUnit` (in the dump; otherwise `InviteUnit`, **[to verify]**) and says so in chat.

### 3.5 How many players saw each minute and each deposit (M37.1)

The counts of `/accord debug` ([M37](../roadmap/M37-observers.md)). Since M37.2 the minutes of the interface are worked out from the same rule, and since M37.3 the donations and the goals count the deposits by their witnesses ([SPEC-33](SPEC-33-minutes-that-count.md)). Nothing new is written or sent.

**Minutes** (`CoPlay.Witnessed`, `Data/CoPlay.lua`, pure):

- A **witness** is an account (`Accounts:AccountKey`), not a character: the records of the characters of one account are one witness, with the highest of their values.
- For a pair of characters and a day: the **highest** value among the records; **confirmed**, the second highest among the witnesses (0 with one witness; equal to the highest when two witnesses give it); the **rest**, highest − confirmed.
- The rest is **seen by one player** when, apart from the witness of the highest value, no character of the pair belongs to an account that uses Accord on that day; otherwise it is **not confirmed**. What counts is the confirmed value, plus the rest when it is seen by one player.
- An account **uses Accord** on a day when it wrote a co-play record on or before that day (among all the records held), or, if it never wrote one, when its census record (`addons`, [SPEC-13 §8](SPEC-13-action-center-notices.md)) holds a list and has not expired (60 days).
- The answer does not depend on the order of the records. With a `yield` function it runs in steps of about 2,000 pairs.

`/accord debug` shows, for the last 30 realm days, the minutes of every pair and day in all, those confirmed by a second player, those seen by one player and those not confirmed, with their share of all. Pairs of two characters of one account and erased characters (§4) are left out, as in §3.2; the minutes of the social index are the confirmed ones plus those seen by one player.

- The second value of two clients that saw the same group is a little lower than the first (their minutes start at different seconds): that difference is part of *not confirmed* or *seen by one player*.
- A record that has not arrived yet is not counted, so the newest days are not settled.

**Deposits** (`BankLog.Witnessed`; the logs of [SPEC-08](SPEC-08-guild-bank.md)): of the deposits of the last 30 days in the logs this client may see, those seen by two or more accounts, by one officer only (an account with a character of an officer's rank in the roster of now) and by one other player only. The first two count in the donations and the goals, and the third waits, from the fixed day of [SPEC-33 §6](SPEC-33-minutes-that-count.md#6-deposits-in-the-guild-bank); the function that tells them apart (`BankLog.WitnessOf`) is the one of the donations.

The counts are worked out in one go, only when the report is asked for, never in the background, and **not in combat**. Offline, on an invented guild of 100 with two raid days a week (3,100 records, 217,000 pair entries), the minutes take about 0.1 s; the real client is not measured.

## 4. Who left the guild (#886)

Owner's decision of 2026-12-26, [ADR 0056](../adr/0056-reputation-data-of-a-gone-account-is-deleted.md). Code: `Data/Departed.lua`, run by `Store:SweepLeft` after the completeness checks of [SPEC-02 §6](SPEC-02-network-protocol.md#6-trust-and-integrity).

| ID | Requirement |
|---|---|
| DEP-01 | An account is **gone** when a **complete** roster lists neither the character nor a character linked to it (account record, or the same BattleTag). Never from an empty, partial or loading roster, never with a member without a GUID, never this client's own account, never in demo. |
| DEP-02 | What is deleted, at once: the likes **received**, the co-play minutes of every pair that names it, the mentor offer, the partner sums of this computer, the pending like and kudos of this computer. |
| DEP-03 | What stays: the likes it **gave** (they count for those who received them), the kudos already received, the minutes between others, and the historical records (timeline, diary, bank log, officer notes, Q14). |
| DEP-04 | **Back means zero.** Each client keeps the time of the deletion per character (and the characters it saw in the guild); data from before it is refused, also when a client that was away sends it again. An officer's client writes it in `_left` as `<GUID>:<day>` `{ t, day }`, which is not taken back at a return. |
| DEP-05 | Signed records are not changed by others. Every client hides and ignores them at once. The notary takes its own like entries out of its list and each observer writes its co-play records again without the pairs; the contents then leave the disk after the engine's 14 days ([SPEC-29 §8.7](SPEC-29-sync-engine.md#87-retention)). |

Limits, stated: a record of a writer who never comes back (a notary that left, an observer that left) stays on disk, hidden, until it ends (co-play 90 days, mentor 180, likes never). A client that did not see the leaving, in a guild where no officer with the addon saw it either, does not learn the time. A character whose link to a present member has not reached a client yet is treated as gone by that client, and what it deletes of its own does not come back.
