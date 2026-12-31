# SPEC-19: Community

Specification of milestone M15 ([roadmap](../roadmap/M15-community.md)): the **optional** community features. They are the **rare sightings** (only the zone name and the time, never coordinates), the **guild legacy** (one entry per milestone, from game events and from officers), the weekly **bingo** and the **bounties** (recognition only, nothing at stake), the **quizzes** with answers in whisper, the **Secret Santa** (only the giver knows who; the draw is not repeated) and the **guild builds** (talent builds by class, spec and context, written by officers, copied as an Accord code; owner, 2026-11-28). Each section names the step that delivers it (M15.2–M15.7; M15.8 is the check and the `v0.15.0` release). The choices that belong to the owner are in [SPEC-10](SPEC-10-risks-open-questions.md) (Q66–Q75), with a proposal that the code applies until the owner answers. The architecture decision is [ADR 0030](../adr/0030-community-opt-in-sets-with-own-summaries-builds-as-shared-codes.md).

**Exit criterion** (M15.8, in the game): a sighting of a rare reaches only the members who chose it; a weekly bingo card ticks itself from game events; a member copies an officer's raid build for their class, and the code read back by Accord gives the same talents.

Code names, fields and interface texts in English (with the Italian translation in `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). Record times are server times in seconds (`Compat.ServerTime()`); a **day** is the UTC day written `YYYYMMDD`, as in [SPEC-12](SPEC-12-officer-tools.md); a **week** starts on Monday at 00:00 UTC and is written `YYYYWww` (the ISO week, `2026W48`). Lengths are in UTF-8 **bytes**. Every text written by a player goes through the cleaning of [SPEC-15 §4.4](SPEC-15-guild-handbook-loot.md) (no `|` and no control characters); line breaks are allowed only where the section says so.

## 1. Principles

The trust rules of [ADR 0005](../adr/0005-trust-first-hand-records-and-officer-relays.md) apply, as does what always stays out ([SPEC-00 §3](SPEC-00-vision-scope.md#3-what-stays-out-always)) and the economy rules on gold and items ([SPEC-17](SPEC-17-guild-economy.md), ECO-01). In addition:

| # | Rule | What it means here |
|---|---|---|
| COM-01 | **The guild chooses** | every feature has a **guild** switch (chosen by the officers). The **player** chooses only what they send by choice: the rare sightings (joining and sending without asking) and the bingo sharing; the Secret Santa is joined only with *Join* (owner, 2026-11-30, [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md), §2.2) |
| COM-02 | **No position beyond the zone** | a sighting carries the zone name and the time, never coordinates, subzone, map id or direction; no M15 feature sends a player's position |
| COM-03 | **Nothing at stake** | the bingo, the bounties and the quizzes give only **recognition** (a name in a list); no record has a field for gold, items or prizes; Accord never moves gold or items (ECO-01: the test replaces the calls that move them with functions that fail the test if called) |
| COM-04 | **The secret stays with whoever must have it** | the answer to a quiz goes only to the host; in the Secret Santa only the giver knows who they give to, and the draw is done once (§7) |
| COM-05 | **Accord does not touch talents** | a build is shown and its code is copied; Accord never chooses, buys, saves or loads a talent (§8.6) |
| COM-06 | **No linked site** | as in M17: the code of a build is copied, the address of a site is never shown in the views; the address of the data source is only in the credits (§8.4) |
| COM-07 | **Every set has its own summary** | every new set has a **summary type of its own** (§10.2), so a client that does not know it, or has switched it off, compares the same summaries as the others; never the `summary = "extra"` of the census |
| COM-08 | **Shared traffic does not go up** | M15 adds small sets written by clicks or by rare events and a few whispers (§10); the limit of [SPEC-09 §7](SPEC-09-quality-release.md#7-shared-traffic-budget-m10) stays the one of today |
| COM-09 | **No other addon** | Accord takes no other addon for granted, except the loot addons that the officers choose ([ADR 0022](../adr/0022-integrations-with-raid-and-loot-addons.md)); for the others it only takes inspiration and writes its own code: it does not call them, does not read or send their messages, does not take their code, their data or their formats (OneForAll is only an inspiration) and never asks to install one (owner, 2026-11-28; SPEC-10 Q76). No M15 feature uses another addon |

## 2. Modules, switches, local data

### 2.1 The `community` switch

All of M15 is behind a new switch, **`community`**, in [`Core/Features.lua`](../../AzerothAccord/Core/Features.lua), **on** since M15.8 (off in steps M15.2–M15.7). The name is that of the **Community** destination (ui-style §9.11), but the switch covers only the M15 features: the handbook (M11), the polls and the kudos (M14) stay behind their own switches. M15.1 writes it here and changes no code; M15.2 adds it, with the comment line at the top of `Core/Features.lua`.

Off: nothing of M15 is seen (neither the pages of §2.4, nor the rows of the Action Center, of the notices and of *What I share*); the commands `/accord rares`, `/accord legacy`, `/accord bingo`, `/accord quiz`, `/accord santa` and `/accord builds` answer like unknown commands; the sets `community`, `legacy`, `bingo`, `quiz`, `santa` and `builds` are not written, not accepted and not sent (`feature = "community"` in the definition in `Net/Store.lua`); their summaries are not sent (§10.2); the `RARE`, `QUIZ` and `SANTA` messages are not sent and those that arrive are ignored.

`community` does **not** switch on other switches (no entry in `Features.IMPLIES` or in `Features.REQUIRES`): the rows of the Action Center and the notices also want `actions`. The modules ask `Features.On("community")` when they act, never once only at load time; for each feature they then ask `Community.On(feature)` (§2.2). The tests switch it on and off (`Tests/test_features.lua` and the tests of every step, §12).

### 2.2 The guild and player switches

**The guild's.** The officers and the Guild Master switch every feature on and off for the whole guild with the **`G`** record of the `community` set (NET-12, `authorAny`: it stays valid if the author loses the rank). The choice lives in a new set and **not** in `guildcfg`: a `v0.14` client rejects a `guildcfg` record with an id it does not know (reason `owner`, [SPEC-03 §8](SPEC-03-data-model.md#8-guild-settings-guildcfg)) and would count it against the officer (as in [SPEC-18 §3.2](SPEC-18-board-polls-kudos.md#32-who-writes)).

| Record | Id | Fields | Who writes | `maxBytes` |
|---|---|---|---|---|
| Guild switches | `G` | `off` = list of the features that are off, among `rares`, `legacy`, `bingo`, `quiz`, `santa`, `builds` (absent or empty: all on) | officers and Guild Master | 256 |

A name the client does not know is ignored (an older client does not reject the record because of a new feature). Without a record all features are on (SPEC-10 Q66). The choice is at the bottom of the *Community settings* page of the Settings, for officers only.

**The player's.** Since 2026-11-30 (owner, [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)) no feature has a player switch: what remains are their choices about what they send, in the Settings (*Community*), per account (`GuildKey:Data().community.me`):

| Choice | Default | Without it means |
|---|---|---|
| `rares` | **off** (one chooses to join: *Share and receive rare sightings*) | no sighting is sent or received; the `HELLO` does not carry `rs` (§3.3) |
| `raresAuto` | **off** | Accord asks before sending |
| `bingoShare` | **off** until the player answers the question that the *Bingo* page asks the first time | the card is ticked only on the computer |

`legacy`, `bingo`, `quiz`, `santa` and `builds` are always on for the member as long as the guild keeps them on; a `false` saved by a previous version is ignored (it stays in the file). The Secret Santa is joined only with *Join* (§7.3).

**Leaving a set.** A feature switched off by the guild (or, for the sightings, not chosen by the player) **leaves the synchronisation** of its set: the client does not send the field of its summary (§10.2), ignores the `REC`s of that set without counting them and does not write. The records it has stay until they expire and are compared again when the feature is switched back on. That is why every set has a summary of its own (COM-07): with a common summary, a client that switches off the bingo would compute a summary different from all the others and its peers would send it the records again at every `HELLO`. The `community` set never leaves while `community` is on: it carries the guild switches. The only exception: a client that hosts a quiz stays in its set until the game is over.

`Community.On(feature)` is the only point that decides (code, guild and, for the sightings, player), for the interface, for writing and for synchronisation.

### 2.3 New files

| File | Content | Step |
|---|---|---|
| `Data/Community.lua` | the `community` set (`G` record), `Community.On`, the player switches | M15.2 |
| `UI/CommunitySettings.lua` | the *Community* page of the Settings: the player switches of the features already done and, for officers, the guild ones | M15.2 |
| `Data/Rares.lua` | the recognition of a rare, the `RARE` message, the sightings received (§3) | M15.2 |
| `UI/Rares.lua` | the *Sightings* page | M15.2 |
| `Data/Legacy.lua` | the `legacy` set, the automatic entries and the officers' entries (§4) | M15.3 |
| `UI/Legacy.lua` | the *Legacy* page and the *New entry* window | M15.3 |
| `Data/Bingo.lua`, `Data/BingoGoals.lua` | the `bingo` set (cards, progress, bounties), the goals and the events that tick them (§5) | M15.4 |
| `UI/Bingo.lua` | the *Bingo* page (card and bounties) | M15.4 |
| `Data/Quiz.lua` | the `quiz` set, the `QUIZ` message, the local question decks (§6) | M15.5 |
| `Data/Santa.lua` | the `santa` set, the `SANTA` message, the draw (§7) | M15.5 |
| `UI/Quiz.lua`, `UI/Santa.lua` | the *Quiz* and *Secret Santa* pages | M15.5 |
| `Data/TalentShape.lua` | the shape of the trees: from the client, otherwise from the table (§8.4) | M15.6 |
| `Data/TalentTrees.lua` | the generated table of the shape and icon names of the trees of all classes (§8.4, shipped since #994), with `Data/TalentTrees-LICENSE.txt` | M15.6 |
| `Data/TalentCode.lua` | reading and writing of the Accord code (§8.3) | M15.6 |
| `Data/Builds.lua` | the `builds` set (§8.1) | M15.6 |
| `UI/Builds.lua`, `UI/TalentTree.lua` | the *Builds* page, the *New build* window, the read-only drawn tree (§8.7) | M15.7 |
| `tools/make_talent_trees.py` | generates `Data/TalentTrees.lua` from a local copy of an open source (§8.4) | M15.6 |
| `Tests/mock/88_traits.lua` | fake, read-only `C_Traits` and `C_ClassTalents`; the functions of §8.6 fail the test | M15.6 |

### 2.4 The views

Registered like the others (`Shell:RegisterView`), in the **Community** destination of the map of [ui-style §9.11](ui-style.md#911-navigation-two-levels-owner-2026-11-27), which already provides for it for M15. No new icon in the bar.

| View (`Config.VIEWS`) | Page | Command | Visible |
|---|---|---|---|
| `builds` | *Builds* / *Build*, after the Handbook | `/accord builds` | with `builds` on and `buildkit` off (with `buildkit` on it goes to the Build destination, [SPEC-24 §2](SPEC-24-builds.md#2-the-destination-the-switch-the-files)) |
| `legacy` | *Legacy* / *Storia*, after *Kudos* | `/accord legacy` | with `legacy` on |
| `bingo` | *Bingo*, after *Legacy* | `/accord bingo` | with `bingo` on |
| `quiz` | *Quiz*, after *Bingo* | `/accord quiz` | with `quiz` on |
| `santa` | *Secret Santa*, after *Quiz* | `/accord santa` | with `santa` on and an open event, or for officers |
| `rares` | *Sightings* / *Avvistamenti*, at the bottom | `/accord rares` | with `rares` on for the player |

Community reaches nine pages: those that do not fit in the narrow panel of the Guild window go behind *More*, as today; the pages of the features that are off are not seen (SPEC-10 Q74).

### 2.5 Bus events

`COMMUNITY_CHANGED()` (guild or player switches), `RARE_SEEN(id)`, `LEGACY_CHANGED(id)`, `BINGO_CHANGED(week)`, `BOUNTY_CHANGED(id)`, `QUIZ_QUESTION(runId, i)`, `QUIZ_CHANGED(runId)`, `SANTA_CHANGED(eventId)`, `BUILDS_CHANGED(id)`. They are added to the header of `Core/Bus.lua`.

### 2.6 Local data

No schema migration: the new keys are added where missing, on first use.

| Key | Content | Section |
|---|---|---|
| `GuildKey:Data().community` | `{ me, rares, bingo, quiz, santa, notified }`: the player switches; the sightings received (memory only, §3.4: here only the last hours of who sent them, for the pace); the progress of the cards per character (`bingo[week][GUID]`, 5 weeks) and `bingoAsked` (the question about sharing has been answered; the switch is `me.bingoShare`); the question decks of the host (`quiz.decks`; the answers in progress only in memory, §6.3); the Secret Santa (`santa`, §7.4): `keys` (the key of whoever joins), `sent` (whether the organiser received it), `secret` and `got` (the secret and the keys received, only on the organiser's computer and only until the draw), `marked` (*Mark as sent*), `told` (the notices already given); the notice book | §3–§7 |

`GuildKey:Data()` is shared by the characters of the account on the same computer. *Delete guild data* (M6.1) removes `community`. The **personal backup** (M7.5, [SPEC-11 §4.2](SPEC-11-data-trust.md#42-content)) takes only the **quiz decks** (which no other computer has) and the **Secret Santa key** of an event that is not closed (without it, the giver loses the recipient when they change computer), in `guilds[key].community = { decks, santa }`; the rest comes back from synchronisation or is rebuilt. **Never** the organiser's secret or the keys they received: an organiser who changes computer before the draw cannot draw (§7.4) and cancels the event.

## 3. The rare sightings (M15.2)

### 3.1 What a sighting is

A character sees a **rare** (`UnitClassification` = `rare`, `rareelite` or `worldboss`) as a target or with its nameplate (`PLAYER_TARGET_CHANGED`, `NAME_PLATE_UNIT_ADDED`), **outside instances and battlegrounds** (`IsInInstance`). A normal **elite** (`elite`) is shared only by hand: `/accord rares share` with the target, or *Share my target* on the page (elites are too many to do it automatically, SPEC-10 Q67). **[to verify]** in M15.8: that `UnitClassification` and `UnitGUID` of an NPC are not secret values on Forever (`issecretvalue`, R30).

The sighting contains **only**:

| Field | Values | Notes |
|---|---|---|
| `u` | number | the NPC id, from its GUID (`Creature-0-…-<id>-…`); it serves to merge two sightings of the same rare; `0` if the client hides the GUID (R30): then they are merged by name and zone |
| `n` | 1–40 bytes | the NPC name as the game gives it |
| `c` | `rare` \| `rareelite` \| `worldboss` \| `elite` | |
| `z` | 1–40 bytes | the name of the **zone**, `GetRealZoneText()`; never `GetSubZoneText`, coordinates, map id or direction (COM-02) |
| `s` | `alive` \| `dead` | whether it was already dead (`UnitIsDead`) |
| `at` | time | when it was seen |

The criterion of M15.2 ("no position beyond the zone name is ever sent") is proved by `Tests/test_rares.lua` by looking at every message of the simulator: no field beyond these, no number that is not `u` or `at`, never the subzone; and the calls that say where one is fail the test if used.

### 3.2 Asking before sharing

By default Accord **asks**: when it recognises a rare, a notice of the `rares` module (level `normal`, key `<u>|<zone>@<time>`, so a rare seen again after 15 minutes is a new notice) says "Rare: <name> in <zone>" with the *Share* button (valid 2 minutes) on the panel, which stays 20 seconds; the same button is on the page, and `/accord rares share` does the same. A rare seen dead while waiting goes out as `dead`. If another player sends it in the meantime, it is not asked any more. In the Settings *Share rares without asking* (off) sends it at once. The same rare (same `u` and same zone) is not asked about or sent more than once every 15 minutes, not even if another player sent it (§3.4).

### 3.3 Who gets it: only those who chose it

A sighting **never goes on `GUILD`**: a message on `GUILD` reaches every client of the guild, even those who did not choose, and a modified addon would read it. It goes in **`WHISPER`** (`RARE` message) to the online members who chose it:

1. Whoever has `rares` on says so in their own `HELLO` or `BHELLO` and in the presence reply to whoever has just come in ([SPEC-02 §4](SPEC-02-network-protocol.md#4-synchronisation)) with the field **`rs = 1`** (a `v0.14` client ignores it); a message of those without the field removes the peer. Whoever chooses to join in the middle of a session is known to the others at their next `HELLO` (at most 20 minutes). The sender keeps in memory the peers heard with `rs` in the last 2 hours and still online in the roster. The new sync engine (switched off until `v1.0.0`) has no greeting: there `rs` is a field of the character's own `accounts` record, written when the player chooses ([SPEC-29 §6.5](SPEC-29-sync-engine.md#65-the-facade-todays-calls-m301)).
2. The sender sends the `RARE` to the most recent ones up to `Rares.FANOUT` = **25** recipients (SPEC-10 Q67); in a guild with more members who chose, the others do not receive it from them. A recipient who receives a sighting **does not forward it**: a forward would bring the message to someone the sender did not choose.
3. The `RARE` lives 60 s, priority `BULK`, and is not saved for the login afterwards. It respects the silence during bosses ([SPEC-14 §10](SPEC-14-calendar-raids-season.md#10-silence-during-bosses)).

### 3.4 Trust rules (RARE-01…RARE-04)

- **RARE-01 Only among those who chose.** A `RARE` is accepted only with `rares` on for the player and for the guild, from a sender in one's own roster. With `rares` off the message is discarded without showing or saving it (and counted in `/accord debug`).
- **RARE-02 Form.** Only the fields of §3.1, within their limits; `at` not more than 10 minutes before the receiver's time and not more than 60 s after; otherwise it is discarded.
- **RARE-03 Pace.** At most one sighting every 2 minutes and 6 an hour per sender (outgoing, the client does not exceed them, and the times of the sends stay saved so a `/reload` does not reset the count; incoming, the others are discarded, with 60 s of tolerance because a `RARE` can wait in the queue as long as its life).
- **RARE-04 Merged.** Two sightings with the same `u` and the same `z` within 15 minutes are **one row**, with the first who saw it and "also seen by Bob"; a `dead` after an `alive` changes the state of the row.

The sightings received are **only in memory** for 2 hours (not in the saved variables, not in the backup, never retransmitted, and a `RARE` in the queue does not go into the saved queue): a rare from yesterday is of no use to anyone, and a saved list would say where a player was. Their notices are not saved either: the `rares` module declares them as of the session (`session`, [SPEC-13 §3.2](SPEC-13-action-center-notices.md#32-modules-kinds-and-switches)), and the history removes them at logout and after 2 hours. A player who switches the feature off loses them at once.

### 3.5 The *Sightings* page

A sortable `Widgets.DataTable` ([ui-style §9.9](ui-style.md#99-always-sortable-tables-owner-2026-11-27); by default by time, descending): *Rare* (the name, with the classification icon), *Zone*, *Seen* ("4 min ago"), *By* (in the class colour), *State* (*Alive*, *Dead* in `text-3`). Above, *Share my target* (tonal) and the *Share and receive rare sightings* switch. A `rares.seen` notice (level `normal`, respects quiet hours) for every new row, which can be switched off (`notify.rares.off.seen`). Off for the player: the page is not seen, and the Settings say what is sent and to whom. No Action Center provider.

## 4. The guild legacy (M15.3)

### 4.1 The `legacy` set

A chronology of the guild's **firsts** and **milestones**. One record per milestone:

| Record | Id | Fields | Who writes | `maxBytes` |
|---|---|---|---|---|
| Automatic entry | `L:<type>:<key>` (§4.2) | `t` (game text: the name of the boss, profession or achievement, for `max` the character name, 1–60 bytes), `who` (1 to 40 names of guild characters present, at most 48 bytes each; only one for `max` and `prof`), `at` (when it happened), `lvl` (the level or score reached: mandatory for `max` and `prof`) | a guild member who was there (§4.3) | 3072 |
| Officers' entry | `O:<n>` | `title` (1–60 bytes), `text` (0–400 bytes, at most 6 lines), `day` (the day of the fact, even in the past), `who` (optional, up to 10 names) | officers and Guild Master | 1536 |
| Hidden entry | `X:<id>` | `why` (0–80 bytes, only officers see it) | officers and Guild Master | 256 |

The `n` of the officers' entries is the creation time in seconds (like `G:<n>` of the goals, [SPEC-17 §7.1](SPEC-17-guild-economy.md#71-the-goals-set)). The sizes are confirmed in M15.3 with the fields at their maximum (`Tests/test_legacy.lua`): the estimates of `Config.EstimateSize` with 40 names ask for 3072 bytes for an automatic entry and 1536 for an officers' one (on the wire, compressed, much less).

### 4.2 What is recorded automatically

| Type | Key | When | Who sees it happen |
|---|---|---|---|
| `boss` | the encounter id | the **first kill** of a **raid** boss or a world boss (`ENCOUNTER_END` with `success = 1`, or `BOSS_KILL`) in a **guild group**: at least half of the group's members in the guild (SPEC-10 Q68) | the guild members in the group |
| `max` | the account key (`Accounts:AccountKey`) | the first character of an account that reaches the maximum level (`PLAYER_LEVEL_UP`) | the client of that character |
| `prof` | the profession id | the **first** in the guild to reach the maximum of a profession, **300** **[to verify]**: their client sees it go from less than 300 to 300 while playing (`SKILL_LINES_CHANGED`); a profession already at the maximum at the first reading is not recorded | the client of that character |
| `ach` | the achievement id | a game achievement announced in the guild chat (`CHAT_MSG_GUILD_ACHIEVEMENT`), the first time for the guild; the arrival of the announcement says the game has it. From the link in the line only the id and the name are read (the line is not kept); someone not in the roster does not count **[to verify]** in M15.8 | every online client of the guild |

The id comes from the content: two clients that see the same achievement write **the same id**, and the store keeps **one** (the criterion of M15.3, "the same achievement seen by many clients is one entry"). A legacy begins on the day the guild switches `legacy` on: the kills from before are written by an officer (`O:`), and the page says so ("Recorded since …").

### 4.3 Who writes and when

Like the MOTD ([SPEC-18 §4.3](SPEC-18-board-polls-kudos.md#43-who-records-and-when)): after the event every client that saw it waits a random time between 5 and 60 s (the character of the `max` or `prof` milestone writes at once, first hand) and writes only if in the meantime no entry with the same id has arrived. The time is **distributed towards the end** (`Legacy.Wait`: `5 + 55 · max(0, 1 + ln u / ln n)`, with `u` random and `n` = 40 for a boss, 200 for an achievement): few clients draw a short time and their entry, which leaves with the 5 s group of `Net/Sync.lua`, stops the others. With a uniform time 6–7 of them wrote per boss. During an encounter nothing is written (silence during bosses): the wait starts from `ENCOUNTER_END`. A client does not write a `boss` it already has, nor a `prof` or an `ach` that the guild already has.

### 4.4 Trust rules (LEG-01…LEG-05)

- **LEG-01 The first stays first.** Two entries with the same id and `rev` 1: every client keeps the one with the **oldest `at`**, then the one of the author with the greater GUID (the same on every client). It is the only exception to `Store.Compare` in this set (like the two-notaries rule of [SPEC-18 §5.3](SPEC-18-board-polls-kudos.md#53-the-ballots-set)), and it serves "first" of the guild. An automatic entry is written once (`rev` 1) and does not change (`locked`).
- **LEG-02 First hand.** A `max` or `prof` entry is written by the character itself: it is the author of the record, `who[1]` is their name, and it is accepted only from their account (NET-10) or retransmitted by an officer (NET-11). The `max` key is the author or a character of the same account; whoever does not yet know that account leaves it **pending** (not counted against who sends it) and takes it up again at a later exchange. A `boss` or `ach` entry from any member that the receiver's roster has (the writer puts themselves in `who` if they were there). Form: the names in `who` are characters of the writer's roster (the receiver shows the ones they do not know dimmed); `at` not after the `time` of the record and not more than 24 hours before; otherwise `owner`.
- **LEG-03 Officers' entries.** `O:` and `X:` only from officers and Guild Master (NET-12, `authorAny`); an `O:` can be edited (text, day, names), an `X:` hides any entry, even one that has not arrived yet. A false entry (a modified addon can write a first that never happened, like a false MOTD) is hidden by an officer; once hidden, it does not come back (the same id finds it already hidden). The hidden ones stay visible, dimmed, only to officers.
- **LEG-04 Pace.** At most 5 automatic entries an hour and 20 a day per author (`rate`): a raid writes one per boss, with the wait only one in the guild.
- **LEG-05 Limit.** The legacy does not expire: at most `Legacy.MAX` = **500** entries (SPEC-10 Q68). At 500 the client writes no more entries, neither automatic nor officers', and the page says so to officers; the hidden entries count, so hiding some does not free space. The limit belongs to the writer: the receiver does not reject because of the count, which would otherwise differ from one client to another. An own entry replaced by an older one before leaving is not sent (`ownOnly`: from the others it would be a rejected forward).

### 4.5 The *Legacy* page

A list of **cards** in time order (a chronology, not a table: every entry has a text), with the **Sort by** menu (`Widgets.SortMenu`: *Newest*, *Oldest*) and the filter chips *All*, *Raids*, *Levels*, *Professions*, *Achievements*, *Officers*. Every card: the type icon, the title ("First kill: Ragnaros"), the date, the names (in the class colour; "and 23 more" beyond 8). Officers have *New entry* (filled button of the page: title, text, day, names) and on every card *Edit* (only `O:`) and *Hide* (with **Confirm**). The icons are already in the atlas (`swords`, `star`, `construction`, `crown`, `flag`; the empty page `history`). The chips wrap in the narrow window. A `legacy.new` **notice** (level `normal`, once per entry, only for `boss`, `prof`, `ach` and the officers' entries written no more than 7 days ago): "Guild first: Ragnaros", for an officers' entry "Guild legacy: <title>".

## 5. The bingo and the bounties (M15.4)

### 5.1 The card of the week

A **card** of 3 × 3 goals per week, **the same for the whole guild**: the 9 squares are chosen from the deck of `Data/BingoGoals.lua` with a shuffle that depends only on the guild key and the week (`Hash.Fast(GuildKey .. ":" .. week)`), so every client computes it by itself and **no record** carries it. The officers can choose it by hand for a week with a `K:<week>` record (§5.3). A **bingo** is a complete row, column or diagonal; the **full card** is all nine.

Every goal of the deck has an id, a text, a number to reach and the **game event** that ticks it, listened to only on the character's client (the criterion of M15.4: the card "ticks itself from game events"):

| Examples of goals | Event |
|---|---|
| Complete 10 quests | `QUEST_TURNED_IN` |
| Defeat a dungeon boss / a raid boss | `ENCOUNTER_END` with `success = 1`, group of 5 / raid |
| Defeat a dungeon boss with two guildmates | as above, with at least two guild members in the group |
| Finish a battleground | `PVP_MATCH_COMPLETE` or `UPDATE_BATTLEFIELD_STATUS` **[to verify]** |
| Gain a level / gain reputation | `PLAYER_LEVEL_UP` / `CHAT_MSG_COMBAT_FACTION_CHANGE` with one of the client's phrases for a reputation that **goes up** (`FACTION_STANDING_INCREASED…`) **[to verify]** |
| Craft 5 items | `UNIT_SPELLCAST_SUCCEEDED` of the player with one of their recipes (M3) **[to verify]** |
| Deposit to the guild bank | the character's `deposit` entries in the bank log of M5, of the week (counted when the log arrives) |
| Give a like / join a guild group | the like accepted by the notary (M4) / the character's own request to a guild group accepted, once per group (M9) |

The deck has at least **16** goals; a goal the character cannot do (*Gain a level* at the maximum level) has a fixed substitute in the deck, so the card stays the same for everyone. A goal whose event the M15.8 check does not find leaves the deck. The progress is counted **per character** (`community.bingo[week][GUID]`, SPEC-10 Q69): an alt has their own card. It is counted by **event type**, not by square: if the officers choose the card when the week has begun, what has already been done stays counted. The deck of M15.4 has 21 goals of 11 types and two substitutes that are never drawn (*dung3*, *quest15*); the computed card puts **one goal per type**. A goal that is done stays done even if the character could then no longer do it. The computed card uses a shuffle (Park-Miller) with the seed `Hash.Fast(key .. ":" .. week)`. A `K:` with a goal the client does not know (newer deck) is accepted and that client uses the computed card.

### 5.2 The recognition

Whoever has *Share my bingo with the guild* on publishes a `P:` record **only when they make a bingo or complete the card**, never at every square. The page shows, for the week, who made a bingo and who has the full card, and a `bingo.done` **notice** (once per person and week, can be switched off) tells the guild. That is the whole prize (COM-03).

### 5.3 The `bingo` set

| Record | Id | Fields | Who writes | `maxBytes` |
|---|---|---|---|---|
| Chosen card | `K:<week>` | `g` = 9 goal ids of the deck, all different | officers and Guild Master | 384 |
| Result | `P:<week>:<GUID>` | `m` (9 bits: the squares done), `l` (number of bingos), `full` (time of the full card, if any), `at` | the character's account | 192 |
| Bounty | `Y:<n>` | `title` (1–60 bytes), `text` (0–300 bytes, 4 lines), `until` (day, 1 to 30 days after `created`), `max` (1 to 10 winners), `created`, `state` = `open` \| `closed` \| `cancelled` | officers and Guild Master | 768 |
| Claim | `C:<n of the bounty>:<GUID>` | `note` (0–80 bytes), `at`, `state` = `open` \| `withdrawn` | the character's account | 320 |
| Award | `A:<n of the bounty>:<GUID>` | `at` | officers and Guild Master | 192 |
| Hidden | `X:<id>` | none | officers and Guild Master | 192 |

A **bounty** is a task written by an officer ("Kill Azuregos with the guild", "Bring 20 Runecloth to the bank") with a deadline. A member claims it with a record of their own (*I did it*, with a note); an officer chooses the winners (*Award*) among the claims, at most `max`. The **winner's name** in the list is the whole prize: **no field** for gold, items or prizes, and the text says "Rewards are recognition only" (the criterion of M15.4, "no gold or item is ever staked or moved by the addon"). The test replaces the calls of ECO-01 (`SendMail`, `SetSendMailMoney`, `InitiateTrade`, `SetTradeMoney`, `AcceptTrade`, `PickupPlayerMoney`, `DepositGuildBankMoney`, `WithdrawGuildBankMoney`, `PlaceAuctionBid` and the others of SPEC-17) with functions that fail the test if called.

### 5.4 Trust rules (BNG-01…BNG-05)

- **BNG-01 The result belongs to whoever plays.** `P:` and `C:` are accepted only from the account of the character in the id (NET-10) or retransmitted by an officer (NET-11). The card cannot be proved offline: a modified addon can say it made a bingo; an officer hides it (`X:`). Nothing at stake, so no harm beyond a name in a list.
- **BNG-02 Form.** `m` consistent with `l` and `full` for the card of the receiver's week (the receiver counts the rows from their `m`; a different `l` is corrected in the view, not rejected: the chosen card may have arrived afterwards); a `P:` is valid if its `time` falls in its week or the one after, otherwise `owner` (read from the record alone, so a copy that arrives late is the same for everyone and does not cause the exchanges to be repeated). Bounty: limits of §5.3, `until` not in the past at first write.
- **BNG-03 Officers.** `K:`, `Y:`, `A:` and `X:` only from officers and Guild Master (NET-12, `authorAny`); an `A:` is valid only with the `C:` claim of the same character (if it is not there yet it waits 10 minutes, `wait`; if it was withdrawn before the award it is rejected, `claim`) and within `max`, which the writer checks; awards beyond `max` (two officers together) are all shown, and the page says so to officers. A `K:` is written at most until the Wednesday of its week (and at most four weeks before); after that, the squares already done stay.
- **BNG-04 Transitions.** A bounty: `open` → `closed` or `cancelled`, never back; after `until` it is closed by itself. A claim: `open` → `withdrawn`.
- **BNG-05 Pace and limits.** At most `Bingo.MAX_BOUNTIES` = **5** open bounties for the guild, 3 open claims per character, 10 revisions an hour per author (`rate`).

**Retention**: `K:` and `P:` 5 weeks from the Monday of their week; a bounty 30 days after closing (its change, or the end of the last day); claims and awards 61 days from the creation of the bounty (30 + 31), from the id alone, so every client removes them at the same moment. An `X:` follows the record it hides. The limits of 5 open bounties and 3 claims are checked by the writer; the pace of 10 revisions an hour also by the receiver.

### 5.5 The *Bingo* page

The filter chips *Card* and *Bounties*. **Card**: the 3 × 3 grid (every square a small card with the goal text and "7 / 10"; done in `secondary-container` with the `check` mark), below the week's bingos ("Alice — 2 bingos, Bob — full card"), the countdown of the week and the *Share my bingo with the guild* switch. Officers have *Choose this week's card* (tonal). **Bounties**: a sortable `Widgets.DataTable` (*Bounty*, *Until*, *Claims*, *Winners*); on the selected row the detail with *I did it* (filled button; with a note) or *Withdraw*, and for officers *New bounty*, *Award*, *Close* and *Cancel* (with **Confirm**). A `bingo.bounty` notice for a new bounty and `bingo.award` to whoever wins.

## 6. The quizzes (M15.5)

### 6.1 How it is played

An **officer** (`Quiz.HOSTS = "officers"`, SPEC-10 Q70) hosts a live quiz:

1. **The decks** are only on their computer (`community.quiz.decks`: at most 10 decks of 30 questions; each question 1–150 bytes, 1 to 5 accepted answers of 1–60 bytes, a time of 20–120 s, 45 by default). They are not synchronised: the answers never leave the host's computer before the time.
2. **The question.** *Start quiz* and then *Next question* send on `GUILD` the **`QUIZ`** message `k = "q"`: `z` = game id (`<GUID of the host>:<n>`), `i` = question number, `q` = the text, `s` = seconds (not `t`, which in every message is the type), `at`. Every client with `quiz` on shows the question (a non-modal dialog with the answer field and the time going down) and a notice.
3. **The answer** goes in **`WHISPER`** to the host: `QUIZ` `k = "a"` (`z`, `i`, `a` = the text, 1–60 bytes). **One** answer per question and per account: the second (even from an alt) is ignored. The host replies `k = "r"` (`z`, `i`, `r` = `ok` \| `late` \| `dup`): "Answer received", **without** saying whether it is right.
4. **The end of the question.** When the time runs out (plus 3 s for the message delay) the host sends on `GUILD` `k = "e"`: `z`, `i`, `a` = the right answer (the first accepted), `w` = how many answered right, `f` = the name of the first who answered right.
5. **The results.** *End quiz* writes the `R:` record of the `quiz` set (§6.2): so whoever arrives later sees the ranking. A quiz that nobody answered writes nothing.

**Right** is an answer equal to one of those accepted after the same cleaning: lowercase even beyond ASCII (accented letters, Greek and Cyrillic: `Normalize.Lower`, review ECO-03), leading and trailing spaces removed, multiple spaces reduced to one, `.,;:!?'"` removed. One point per right answer; at equal points the one who answered earlier overall wins (the sum of the delays measured by the host). The wrong answers are seen only by the host (in their panel, to correct an accepted answer by hand: *Accept this answer* during the question).

### 6.2 The `quiz` set

| Record | Id | Fields | Who writes | `maxBytes` |
|---|---|---|---|---|
| Result | `R:<GUID of the host>:<n>` | `title` (1–60 bytes), `q` (number of questions), `p` (number of accounts that answered at least once), `top` = up to 10 names and `pts` = their points, in the same order (two flat lists instead of 10 `{ name, pts }` tables: a record that is simpler to check), `at` | the officer who hosted | 768 |

A result is written once (`rev` 1: a `rev` 2 is `owner`, another `rev` 1 is `locked`); it is kept 90 days from the start of the game (`n`, from the id alone), at most 6 results an hour per host (`rate`). No record carries the questions or the players' answers. The host stays in the `quiz` set while the game is in progress (§2.2).

### 6.3 Trust rules (QUIZ-01…QUIZ-05)

- **QUIZ-01 An officer hosts.** A `QUIZ` `q` or `e` is accepted only from an officer of one's own roster; from a member it is ignored (and counted in `/accord debug`). An `R:` only from an officer (NET-12), with the id that begins with their GUID.
- **QUIZ-02 Answers only in whisper.** `k = "a"` is accepted only in `WHISPER`, from a member of the host's roster, during the question's time; the answer never travels on `GUILD` (the test looks at every message of the simulator). The host does not save it beyond the end of the game.
- **QUIZ-03 One per account.** The host counts one answer per question per account (`Likes:AccountChars`); a character whose account they do not know counts on their own.
- **QUIZ-04 One game at a time.** An officer hosts one game at a time; a question of a new game closes the old one on the client that receives it.
- **QUIZ-05 Pace.** At most one question every 20 s for the host and 30 questions per game; at most 3 `a` messages per question per sender (the others are ignored).

### 6.4 The *Quiz* page

For everyone: the game in progress (the question, the time, the answer field and *Answer*, the filled button), then the recent results in a `Widgets.DataTable` (*Quiz*, *Date*, *Players*, *Winner*); the selected row opens the ranking. A row says "Your answer goes only to <officer>; your name can appear in the results". For officers: *Decks* (a chip per deck and *New deck*; the deck is written **as text**, which is also the format to pass it to another officer: the first line `QUIZ1|<name>`, then one line per question `<question>|<seconds>|<answer>[|<answer>…]`; the texts never contain `|`, so it splits without doubt. *Save*, *Delete* with **Confirm**, and *Start quiz*, the filled button of the window); during the game *Next question* (the filled button), a field with *Accept this answer*, *End question* and *End quiz*, and the count of who answered and of the most given wrong answers. A `quiz.start` notice when a game begins (`quiz` module, level `normal`). The page has no new icon (§9).

## 7. The Secret Santa (M15.5)

### 7.1 The problem

Every participant must know **who** they give a present to, and **nobody else** must know: not the recipient, not the other participants; and nobody must be able to redo the draw to see another name (the criterion of M15.5). Without a table where the tickets are drawn, someone has to do the draw: it is the **organiser's** client, which does it **once**, publishes it encrypted for each one and forgets it. It is the same limit as the like notary (SPEC-07, known limits): the computer that does the draw knows it for a moment (§7.6, SPEC-10 Q71).

### 7.2 The `santa` set

| Record | Id | Fields | Who writes | `maxBytes` |
|---|---|---|---|---|
| Event | `S:<GUID of the organiser>:<n>` | `title` (1–60 bytes), `note` (0–300 bytes, 4 lines: suggested budget as text, rules), `join` (closing day of sign-ups, 1 to 30 days after `created`), `gift` (day by which to give, after `join`, up to 30 days), `created` (= `n`), `state` = `open` \| `cancelled`, `cs` = the organiser's **commitment** (32 hexadecimal digits, §7.4) | an officer or the Guild Master | 768 |
| Sign-up | `J:<n of the event>:<GUID>` | `wish` (0–120 bytes: what they like), `at`, `state` = `in` \| `out` | the character's account | 384 |
| Draw | `D:<n of the event>` | `k` (number of pairs), `at` | the organiser | 192 |
| Pair | `P:<n of the event>:<g>` | `c` (48 hexadecimal digits: the encrypted recipient) | the organiser | 192 |

### 7.3 Signing up

*Join* writes the `J:` record and generates on the participant's computer a **key** `x` of 32 random bytes (like the account token, SPEC-07), kept in `community.santa.keys[eventId]` (and in the personal backup until the event is closed). The key goes to the organiser in **`WHISPER`**, **`SANTA`** message `k = "key"` (`e` = event id, `g` = the GUID of the sign-up, `x` = the key in 64 hexadecimal digits: the Base64 function belongs to the client and the tests do not have it); the organiser replies `k = "ok"` (`e`, `g`). A key that arrives before its sign-up stays in memory up to 10 minutes and is taken when the sign-up arrives. If the organiser is not online the key waits in the queue (it retries every 15 minutes until sign-ups close; the row says *Waiting for <organizer>*). **One sign-up per account**: an alt of the same account has no *Join*, and the organiser keeps only one. *Leave* before the draw writes `state = "out"`.

### 7.4 The draw

After `join`, the organiser presses *Draw* (with **Confirm**: "The draw is done once and cannot be repeated"). Compared with the first draft (which shuffled with `math.random`) the draw is **fixed in advance by a commitment** and becomes a pure function (SANTA-07, M15.5): with `math.random` an organiser who does not publish the result could press again and obtain different pairs, and the task of M15.5 asks that nobody, organiser included, can repeat the draw to fish for a name.

1. **The commitment.** *New event* creates on the organiser's computer a **secret** `s` of 32 random bytes (`Hash.RandomBytes`, like the salt of the likes) in `community.santa.secret[eventId]`, and the event carries `cs` = the first 32 digits of `SHA-256(s)`. `cs` never changes (`locked`): `s` is fixed **before** anyone signs up, and only the computer that has `s` with that fingerprint can draw (another computer, or a remade secret, receive `secret`).
2. **The participants.** After the end of the `join` day sign-ups and keys are no longer accepted: the set of participants is fixed. The organiser takes the `in` sign-ups whose key they have, the first per account (SANTA-04), from 3 to 60; the others stay out and the confirmation names them.
3. **The cycle.** `seed = HMAC-SHA256(s, "santa:" .. eventId .. ":draw|" .. list)`, where the list is the `GUID:key` of the participants in GUID order; then a Fisher-Yates shuffle in which every choice comes from `HMAC-SHA256(seed, attempt .. ":" .. i)` (48 bits, modulo), and everyone gives to the **next in the cycle**: a single cycle, like Sattolo, so nobody gives to themselves. If two characters of the same account (of known accounts) fall one after the other, the next attempt is taken (at most 100, then `accounts`). The same `s` and keys **always** give the same pairs, on every computer and at every hour: pressing *Draw* again would change nothing.
4. **The pairs.** For every participant `g` = the first 16 hexadecimal digits of `HMAC-SHA256(x, "santa:" .. eventId .. ":g")` and `c` = the recipient's GUID, padded with zero bytes up to 24 bytes, XORed with the first 24 bytes of `HMAC-SHA256(x, "santa:" .. eventId .. ":c")`, in hexadecimal. A participant with a GUID longer than 24 bytes cannot sign up (`guid`).
5. **Once.** The client writes `D:` and all the `P:` (which go on `GUILD` with synchronisation) and **deletes** at once `s` and the keys received (`secret`, `got`): from that moment the addon can no longer recompute the pairs. It is not, however, a guarantee towards the organiser: from the sign-up until *Draw* the secret and the keys are in clear in their SavedVariables, and whoever reads them or keeps a copy can know the pairs (§7.6). `D:` and every `P:` are written once (`rev` 1) and every client rejects another `D:` or a different `P:` with the same id (`locked`), even from the organiser; a `P:` beyond the `k` of `D:` is `owner`; the page has no *Draw again*.

**The giver** recomputes `g` with their key, finds their own `P:`, removes the mask and reads the recipient's GUID: only they have the key. The others see anonymous pairs that they cannot open, and not even which `P:` belongs to whom; from the records (`S:`, `J:`, `D:`, `P:`) without the keys no pair can be derived, and a key does not open another's pair (`Tests/test_santa.lua` proves it for every pair, and in the simulator with everything each client receives). The page shows the participant "You give a present to **Bob**" with Bob's wish (`wish`). The present is given by hand, by mail or in person: Accord sends nothing (COM-03).

### 7.5 Trust rules (SANTA-01…SANTA-06)

- **SANTA-01 An officer organises.** `S:` only from an officer or the Guild Master (NET-12) with the id that begins with their GUID: only the character who opened it edits and cancels it (like an announcement, [SPEC-18 §3.3](SPEC-18-board-polls-kudos.md#33-trust-rules-news-01news-05)). An event whose organiser leaves the guild, or does not return before `gift`, expires by itself (§7.5, SANTA-06; R31).
- **SANTA-02 The draw is done once.** `D:` and `P:` are accepted only from the author of the event, only after `join`, only with `rev` 1, and are **never replaced**: a second `D:` or a different `P:` with the same id is rejected (`locked`, with the `transition` rule of `Net/Store.lua`), even from the organiser, and a `rev` 2 is `owner`. The `P:` of an event are at most `k` of `D:` and with all different `g`; a `P:` that arrives before its `D:` waits (`wait`, 10 minutes). The interface has no *Draw again*; a drawn event does not return `open`. It is the criterion of M15.5 ("the draw cannot be repeated to fish for a name").
- **SANTA-03 The keys only to the organiser.** `SANTA` `key` is accepted only in `WHISPER`, from the account of an `in` sign-up of that event, and only by the organiser's client; it never travels on `GUILD` or in a record.
- **SANTA-04 One sign-up per account.** The organiser keeps the first sign-up of every account (`Accounts:AccountKey`); the others stay out of the draw and the page says so to their author.
- **SANTA-05 Cancelling after the draw.** The organiser can cancel a drawn event (`state = "cancelled"`, which does not return `open`): the pairs stay closed. For the **30 days** after, the same organiser does not open a new event (SPEC-10 Q71): cancelling and redoing would be a repeated draw. The writer checks it (*New event* answers `cooldown`); the cancelled event stays at least 30 days after the cancellation, so the check finds it.
- **SANTA-06 Limits.** From 3 to `Santa.MAX` = **60** participants; one open event per guild (the writer checks: `busy`); at most 10 revisions an hour per author, the pairs of a draw counted apart (`rate`). The event is deleted 14 days after `gift`; `J:`, `D:` and `P:` from the id alone, 75 days after `n` (30 + 30 + 1 + 14, the latest possible for an event), so every client removes them at the same moment; the local keys 14 days after `gift`.
- **SANTA-07 The draw is fixed.** The cycle is a pure function of the secret committed in `cs` and of the participants' keys (§7.4); only the computer with the secret of that fingerprint draws, and after the draw it deletes it with the keys received. `math.random` does not enter the draw.

### 7.6 Known limits

The organiser's computer receives the keys and computes the permutation: an organiser with a modified addon can know all the pairs (as a notary can know who gives a like), and could also not use the committed secret: the commitment stops the repetition with the real addon, not a falsified one, because nobody outside their computer can check `s` without seeing the pairs. Even without modifying the addon: for the whole sign-up window `secret` and the keys of all the participants (`got`) are in the organiser's SavedVariables, and since the draw is a pure function of that data, whoever opens the file with a text editor (or keeps a copy) can compute or open the pairs, even after the addon has deleted them. Without asymmetric cryptography this limit remains. The organiser therefore knows everything, if they want; Accord in the interface shows them only the number of pairs. A giver can tell anyone who they give to: it is their choice. A participant who leaves the guild after the draw leaves their recipient without a present: the page tells the organiser how many participants have left, not who is left without.

### 7.7 The *Secret Santa* page

The open event: title, notes, the dates, the number of participants, *Join* (filled button, with the *What do you like?* field) or *Leave*; after the draw "You give a present to Bob" and their wish, with *Mark as sent* (only on the computer). For officers: *New event* (window: title, notes, closing of sign-ups, day of the present; *Edit* changes only title and notes), and for the organiser the participants with the state of the key (*key received*, *waiting*; a second character of the same account *left out*), *Draw* and *Cancel event* (with **Confirm**: the first click arms, the second executes, as in M15.4); after the draw the organiser sees only the number of pairs. Notices `santa.open` (a new event) and `santa.drawn` (to whoever takes part, when their pair opens: the name is read in the page, not in the notice), `santa` module, level `normal`. The empty page uses the `celebration` icon, already in the atlas (§9).

## 8. The guild builds (M15.6–M15.7)

**From M18 extra** ([SPEC-24](SPEC-24-builds.md), M18.7): with the `buildkit` switch on the builds page **leaves Community** and goes to the **Build** destination, with the trees drawn like the game's window, the sets, the stat priorities and the guides. What remains of this section is the `builds` set (§8.1), the rules BLD-01…BLD-05 (§8.2), the `ACB1` code (§8.3), the shape of the trees (§8.4) and the names from the client (§8.5); what changes are the contexts (no new builds for dungeons, *Levelling* becomes *Questing*, SPEC-24 §4.1), the list of forbidden calls (§8.6: `InitializeViewLoadout` allowed only to draw) and the page (§8.7, replaced by SPEC-24 §5). With `buildkit` off everything stays as it is here.

Owner's decisions (2026-11-28, [roadmap](../roadmap/M15-community.md)): builds by context, class and spec, written by officers like the handbook pages; Accord never applies talents and links no site. **OneForAll is only an inspiration** (owner, 2026-11-28): Accord makes its own version of the idea and takes no code, data or formats from OneForAll; it does not go through another addon and never asks to install one (COM-09). The code of a build is **Accord's** (§8.3), with no aim of compatibility with other addons or sites. The shape of the trees comes **from the client**, where the API allows it, and otherwise from an open source with a licence that can be cited, generated by an Accord tool (§8.4).

### 8.1 The `builds` set

| Field | Values | Notes |
|---|---|---|
| id | `T:<n>` | `n` is the creation time in seconds (like `G:<n>`); two officers in the same second give the same id and one remains; on the same client the second build takes the next number (`created` stays the time) |
| `cls` | the class token (`WARRIOR`, `PALADIN`, `HUNTER`, `ROGUE`, `PRIEST`, `SHAMAN`, `MAGE`, `WARLOCK`, `DRUID`) | |
| `spec` | the tree key of `Data/Specs.lua` (`ARMS`, `FERAL`…) | the spec of the build: usually the tree with the most points, but the writer chooses it |
| `ctx` | `raid` \| `dungeon` \| `level` \| `pvp` | the owner's contexts (raid, dungeon, levelling, battlegrounds), SPEC-10 Q72 |
| `title` | 1–40 bytes | "Deep Fury, Molten Core" |
| `note` | 0–300 bytes, at most 6 lines | |
| `code` | the Accord code, up to 160 bytes (§8.3) | it also carries the fingerprint of the shape of the trees |
| `created`, `edited` | time | |
| `state` | `open` \| `removed` | a removed build stays 30 days (hidden), so an offline client does not bring it back to life |

`maxBytes = 768`: **measure of M15.6** (`Tests/test_builds.lua`), with all fields at their maximum a record is **684 B**. At most **5** builds per class, spec and context and **100** for the guild (`Builds:Save` rejects beyond, `limit`).

### 8.2 Who writes and trust rules (BLD-01…BLD-05)

- **BLD-01 Officers write.** The Guild Master and the officers (`Builds.WRITERS = "officers"`, a single point, SPEC-10 Q72) create, edit and remove builds, **like the handbook pages** ([SPEC-15 §3](SPEC-15-guild-handbook-loot.md)): every officer edits any build (NET-12, `authorAny`); two edits of the same `rev` follow `Store.Compare`, and an officer who saves over a revision that arrived in the meantime knows it ("Changed by Carol while you were editing", like the handbook conflicts). A member does not write a build: `authority` (the criterion of M15.6, "a member cannot write a build", even against a falsified client).
- **BLD-02 Form.** Fields and limits of §8.1; `cls` among the known tokens and `spec` among its trees; the `code` is a well-formed Accord code (§8.3: the prefix, the class equal to `cls`, the right check) and, if its fingerprint is that of the trees the receiving client knows, it fits within the trees (existing positions, ranks within the maximum, at most 51 points); otherwise `owner`. A code with a **different fingerprint** (trees of another version of the game) is accepted and the build is shown with "Made for other talent trees", without the tree (R28).
- **BLD-03 Transitions.** `created`, `cls` and `ctx` do not change (`locked`): a build of another class is a new build. `open` → `removed`, never back.
- **BLD-04 Pace.** At most 20 revisions an hour per author (`rate`), counted from the record's time: a revision older than an hour always passes. `Builds:Save` already rejects the twenty-first of the hour (`rate`), so the officer knows before the peers reject it.
- **BLD-05 Accord does not apply.** No record, message or click leads to a call that changes talents (§8.6).

### 8.3 The Accord code

A short text code, copied in chat or on Discord, which **only Accord** reads and writes (SPEC-10 Q72). This section defines it; reading and writing are in `Data/TalentCode.lua`.

- **The order of the talents.** A class has three trees, in the game's order (that of `Data/Specs.lua`: Arms, Fury, Protection…). In every tree the talents are numbered from 1 in order of **row**, then of **column** (row 1 at the top, column 1 on the left), from the shape of the trees (§8.4).
- **The shape fingerprint.** 4 hexadecimal digits of `Hash.Fast` over the shape of the class (for each talent in order: tree, row, column, maximum rank, position of the prerequisite). Rows and columns are counted from the first one the tree uses (M15.6), so two sources that put the tree at another point of the screen give the same fingerprint. Two clients with the same trees give the same fingerprint, whatever the source they took them from; an update that changes a tree changes it.
- **A tree** is the list of only the chosen talents, in order: for each one the **position** in one digit in base 36 (`1`–`9`, then `a`–`z`: a tree has fewer than 36 talents) and the **rank** in one digit (from 1 to the maximum). A tree without points is `_`.
- **The code** is `ACB1.<CLASS>.<fingerprint>.<tree 1>.<tree 2>.<tree 3>.<check>`, where `<CLASS>` is the class token and `<check>` is 2 hexadecimal digits of `Hash.Fast` over everything that comes before (a wrong character in copying shows). For example, with invented values: `ACB1.WARRIOR.3f9a.1342.25._.c4` (in the first tree talent 1 at rank 3 and 4 at rank 2, in the second 2 at rank 5). The positions increase in every tree; the sum of the ranks is at most **51** (the points of level 60); a levelling build has fewer, and the page says the level it needs (points + 9). `ACB1` is the version of the format: a new format will have a new prefix, and Accord will keep reading the old one.

Accord reads **only** its own code (an officer pastes it in *New build*; anyone opens it with *Open a code*, §8.7); a text that does not begin with `ACB1.` or has the wrong check is rejected with "This is not an Accord build code" or "The code is damaged". The code is copied with the text field selected and *Ctrl+C* (like the export of M8.6): an addon does not write to the clipboard. **Round trip**: a code written by Accord and read back by Accord gives the same talents and the same text, byte for byte (the criterion of M15.6), for every class. In the editor the game rules that the code does not say (5 points per row in the same tree before the next row, the required talent at maximum rank) are checked with the shape and shown as warnings; a build that breaks them is saved only with *Save anyway*.

### 8.4 The shape of the trees: from the client, otherwise from an open source

To read and draw a code the **shape** of the trees of every class is needed: rows, columns, maximum ranks, prerequisites. `Data/TalentShape.lua` provides it with a single function, `TalentShape.Of(classFile)`, and takes it from two sources, in this order:

**Changed by [#994](https://github.com/Finland6738/azeroth-accord/issues/994) (2026-12-31, [ADR 0030](../adr/0030-community-opt-in-sets-with-own-summaries-builds-as-shared-codes.md)): the order of the two sources is reversed.** `Data/TalentTrees.lua` ships for all nine classes (data of 2026-12-25) and **defines the shape for every character**; the client's reading (point 1) only gives its spells, and its node ids for *Use my talents*, to a tree where it has a talent with the same highest rank in every cell the table uses. Its extra nodes are ignored: the game gives two the Hunter's window does not show (the coordinates of #445). `/accord debug` counts the readings whose print differs. The table is `{ row, column, maximum rank, position of the prerequisite or 0, "icon file name" }`: the icon's file name is a pointer to the client's own picture, not a picture or a text. The text below describes M15.6; where it says the client wins (R28) or the table is not distributed, this paragraph replaces it.

1. **From the client**, where the API allows it. The APIs are in the WoW Forever dump (`1.60.1`, build 70170; to be consulted, never copied, [ADR 0002](../adr/0002-wow-forever-target-and-api-dump.md)), all read-only:
   - for the **character's class**: `C_ClassTalents.GetActiveConfigID`, `C_Traits.GetConfigInfo` (the trees of the configuration), `C_Traits.GetTreeNodes`, `C_Traits.GetNodeInfo` (position, ranks, edges to the required nodes), `C_Traits.GetEntryInfo` and `C_Traits.GetDefinitionInfo` (the spell);
   - for the **other classes**: `C_ClassTalents.GetTraitTreeForSpec` gives the tree of a spec and `C_Traits.GetTreeNodes` its nodes, but `C_Traits.GetNodeInfo` wants a configuration: **[to verify]** in M15.6 whether it answers for the nodes of another class with the character's configuration (R29);
   - rows and columns come from the position of the nodes, rounded to the grid; the three trees from the node's sub-tree or, if missing, from the horizontal position. It is an Accord rule, proved in `Tests/test_talent_shape.lua` with snapshots that Accord itself reads from the client (`/accord debug talents`, M15.6).
   - **Broken positions** (#445): Forever gives some nodes a coordinate ten times too large or off the grid by a few units. `TalentShape.Clean` repairs them before splitting the trees and making the grid (a value beyond 4 times the median is divided by 10 only if that way it falls on a place used by other nodes; values close within a tenth of the usual step become the most used one). `/accord debug talents` shows the positions as the client gives them, even with `none split` (tree 0).
   - **Done in M15.6** (`Data/TalentShape.lua`): the three trees come, in this order, (a) from one tree per spec with `C_ClassTalents.GetTraitTreeForSpec` of the game ids of the specs (`TalentShape.SPEC_IDS`, those of `Specs.GAME`; for the druid Feral) when they are three different trees; (b) for the character's class, from the three trees of the configuration, in their order **[to verify]**; (c) from a single tree, split by sub-tree when there are three, otherwise in the two widest horizontal gaps; the trees from the left. The grid has **one step for the whole class** (the smallest distance between two rows or two columns of any of the three trees), so a column that one tree does not use does not shift the others. From a node `posX`, `posY`, `maxRanks`, `visibleEdges` (the arrival node requires the departure one; with more edges, the first by id), `subTreeID` and the spell of the first entry are taken. A node with `ID` 0 or without ranks is not there: if `C_Traits.GetNodeInfo` does not answer for another class, that class passes to the table (R29). `/accord debug talents` shows in the report box the nodes as the client gives them (numbers only: tree, id, position, ranks, sub-tree, edges, spell) and the fingerprint, to paste into a report; `TalentShape.ParseSnapshot` reads them back in the tests.
2. **Otherwise, from the table** `Data/TalentTrees.lua`, generated by an Accord tool, `tools/make_talent_trees.py`, from an **open source** with a licence that can be cited. The licence check (M15.1, 2026-11-28):

| Source | Licence | Outcome |
|---|---|---|
| The data of **talentsforever.com** (`data.json`, generated on 2026-11-27 from build 1.60.1.70755) | **CC BY 4.0**, declared on the main page, on the *About* page and in the `license` field of the file (`"CC-BY-4.0"`), with the attribution asked for in the `attribution` field. The *About* page also says that the game's texts, icons and images belong to Blizzard and are **not** covered | **valid**: CC BY 4.0 is compatible with GPL-3 (the FSF lists it among the compatible licences); the attribution with the address is needed |

   The tool reads a local copy of `data.json` and writes **only the shape**: per class and tree, in row and column order, `{ row, column, maximum rank, position of the prerequisite or 0, spell id if the file gives it }`, plus the date and the build of the source. **No name, text or icon** of the game enters the file: they are not covered by the data licence, and the client has them (§8.5). The table is needed only for the classes that the client does not give; for the character's class, when both sources are there, they must give the same fingerprint (M15.8 checks it for every class played; a difference means old data: the client wins and the tool is rerun, R28).

   **Done in M15.6** (`tools/make_talent_trees.py`): the tool **downloads nothing**: it reads the copy given with `--source`, rejects a file whose `license` field is not `CC-BY-4.0`, puts the trees in the order of `Data/Specs.lua` (from the name of the tree) and the talents by row and column, and turns the prerequisite (which the file gives with the talent's **name**) into its position; the names are read only for this and do not enter the table. The file has no spell ids (the structure read on 2026-11-29: classes by English name, three trees with `name`, talents with `row` and `col` from 1, `max`, `req`), so the table has none: for another class the icons and tooltips come from `C_Traits` when it answers, otherwise the square shows only the rank (§8.5). It also writes `Data/TalentTrees-LICENSE.txt` and adds the TOC line; `--check` says whether the table is that of the source. **The table is not distributed in M15.6**: no copy of the data was used, and the shape comes only from the client. If it is needed for the classes that the client does not give (M15.8 checks it, R29), the owner saves a copy of `data.json` and the tool is run in a dedicated step.

**Credits** (SPEC-10 Q73): with the table, the *About* page ([SPEC-04 §7](SPEC-04-ui-guild-tab-shell.md#7-information-m615)) adds "Talent tree data from talentsforever.com, CC BY 4.0" (by itself when `Data/TalentTrees.lua` is loaded, `About.TalentData`; also in `/accord about chat`), and `Data/TalentTrees-LICENSE.txt` has the attribution, the address of the data, the link to the licence and what was changed (only the shape, no text). The address appears **only** in the credits and in the licence file, never in the builds page (COM-06): the CC BY asks for it "to the extent reasonable", and the credits are its place. If the client gave the shape of all the classes, the table and its credit would no longer be needed, and M15.6 does not distribute it.

If for a class neither source exists, its builds are shown with the code and the note, without the tree.

### 8.5 Names, icons and descriptions from the client

The client gives the **names, icons and descriptions** of the talents from the spell id, which for the character's class comes from `C_Traits` (§8.4): `C_Spell.GetSpellTexture` for the icon, `C_Spell.GetSpellInfo` for the name (in the game-rule warnings) and the game's tooltip with `GameTooltip:SetSpellByID`, with below the build's rank ("In this build: rank 3/5"). **Changed in M15.7**: `C_Traits.GetTraitDescription` is not needed, the game's tooltip is enough for all classes. Without a spell or without an icon the square has a neutral icon (`account_tree`) and the tooltip says only the rank. **[to verify]** in M15.8 that the tooltip of a talent shows the right rank and that `C_Spell` also answers for the spells of the talents of another class (R29).

### 8.6 Accord does not apply talents

No M15 module calls a function that chooses, buys, refunds, saves, loads, imports or prepares talents: `C_Traits.PurchaseRank`, `C_Traits.TryPurchaseAllRanks`, `C_Traits.TryPurchaseToNode`, `C_Traits.PurchaseAllRanks`, `C_Traits.CascadeRepurchaseRanks`, `C_Traits.RefundRank`, `C_Traits.SetSelection`, `C_Traits.CommitConfig`, `C_ClassTalents.CommitConfig`, `C_ClassTalents.LoadConfig`, `C_ClassTalents.ImportLoadout`, `C_ClassTalents.SaveConfig`, `C_ClassTalents.RequestNewConfig`, `C_ClassTalents.DeleteConfig`, `C_ClassTalents.SwitchToLoadoutByIndex`, `C_ClassTalents.SwitchToLoadoutByName`, `C_ClassTalents.InitializeViewLoadout`, `C_ClassTalents.ViewLoadout`, `LearnTalent`, `LearnTalents`. The last two of `C_ClassTalents` prepare a configuration in the client: they are not needed to draw, and Accord does not call them. **Changed in M18.7** ([SPEC-24 §3.2](SPEC-24-builds.md#32-the-trees-of-the-other-classes-the-view-configuration), SPEC-10 Q116): with `buildkit` on `C_ClassTalents.InitializeViewLoadout` is **allowed only to draw** the trees of another class (only for another class, out of combat, once per class per session, never with the game's talent window open); `C_ClassTalents.ViewLoadout` and all the others stay forbidden. The test replaces them all in the fake client with functions that fail the test if called (the criterion of M15.7, "Accord never changes a talent"). The player chooses the talents in the game, looking at Accord's tree.

### 8.7 The *Builds* page

Built in M15.7 (`UI/Builds.lua`, `UI/TalentTree.lua`). With `buildkit` on (M18 extra) the *Talent trees* page of the Build destination replaces it ([SPEC-24 §5](SPEC-24-builds.md#5-the-talent-trees-page-m188-m189)); off, this one stays.

- **Filter chips** at the top ([ui-style §9.11](ui-style.md#911-navigation-two-levels-owner-2026-11-27)), three rows that wrap in the narrow panel: the context (*Raid*, *Dungeon*, *Levelling*, *PvP*), the nine classes and the class's specs with *All specs*. On opening **the character's class** and the *Raid* context are chosen (the criterion of M15.7, "a member sees the raid builds for their class first"), and the **character's spec** (the tree with the most points, read with `TalentShape.Mine`) **only if it has builds in the chosen context**, otherwise *All specs*: so a member does not find an empty list because the builds are of another spec. Until the player chooses a class or a spec, the default follows the data that arrives; once a class is chosen, the spec returns to *All specs*.
- **One row per build** in a sortable `Widgets.DataTable` ([ui-style §9.9](ui-style.md#99-always-sortable-tables-owner-2026-11-27)): *Build* (the title), *Note* (the note on one line, cut with an ellipsis, whole in the tooltip), *Spec*, *Points* (`21/30/0`, in mono, sorted by the total), *Level* (only with the *Levelling* context), *Updated*, *By*. At the start the order is by *Updated*, the most recent on top.
- **The side sheet** ([ui-style §9.6](ui-style.md#96-components), `Widgets.SideSheet`, 400 points): the selected row opens it **beside** the list; below 880 points of width it covers the page, and the cross returns to the list (**changed in M15.7**: before, the detail was under the list, where the tree did not fit). It has the title, the spec, the context and the author, the note, the points and the level, the **tree drawn read-only** (three columns of squares with the client's icons, the rank `3/5` in every square, the prerequisite lines, the chosen talents in `accent`, the others dimmed; the tooltip is the game's) and *Copy code* (the filled button of the page: it opens the copy box with the Accord code selected and "Ctrl+C to copy; guildmates open it with Open a code"). No button applies, saves or loads talents, and no text names or links a site or another addon (COM-05, COM-06, COM-09).
- **Without a tree** the sheet says so in plain words and still shows note and code: the game does not give the class's trees, the code is of other trees (R28), or it does not fit.
- **For everyone**: *Open a code* (text button) pastes an Accord code and shows its tree, without saving it; a code of another shape or damaged says why.
- **Officers**: *New build* (tonal in the toolbar; the window has class, spec, context, title, note, the code field, the tree that updates as you paste, the game-rule warnings and *Save*, the filled button, which with warnings becomes *Save anyway* and asks for a second click); in a new build the class follows the pasted code and the spec the tree with the most points, until the officer chooses it. On the chosen build *Edit* (class and context fixed, BLD-03) and *Remove* (with **Confirm**). As in the handbook, *Cancel* with changes asks **Confirm**, and if another officer saved in the meantime the window says so and asks *Save over it*; the window does not open in combat. *Use my talents* fills the code with the character's talents, read with `C_Traits` (read-only).
- Without builds: the empty state ("No builds for this class yet.", or "No build for this choice…" if the class has some in other contexts or specs) and, for officers, *New build* under the text. A `builds.new` notice (`builds` module, level `normal`, can be switched off) for a new build of one's own class written by another in the last 7 days.
- The page, at every opening, asks again for the shape of the trees (at login the client may not have them ready yet).

## 9. *What I share*, look, diagnostics, demo

- **What I share** ([SPEC-11 §5](SPEC-11-data-trust.md#5-what-i-share-panel-m76)), with `ShareModel.Add` and `def.feature = "community"`:
  - **Rare sightings** / *Avvistamenti dei rari*: *members who chose to receive them*; "The rare's name, the zone name and the time. Never where you are in the zone.";
  - **Guild legacy** / *Storia della gilda* (`legacy`): *the whole guild*; "Guild firsts you were part of, with your name.";
  - **Bingo** (`bingo`): *the whole guild*, only with sharing on; "Only when you complete a line or the card.";
  - **Quiz answers** / *Risposte ai quiz*: *the officer who runs the quiz*;
  - **Secret Santa** (`santa`): *the whole guild* for the sign-up and the wish; *the organizer* for the key;
  - for officers, **Builds** / *Build* (`builds`), **Bounties** / *Taglie*, **Quiz results**: *the whole guild*.
- **Look**: all according to [ui-style §9](ui-style.md#9-the-material-3-rules-adr-0027) (Material 3, [ADR 0027](../adr/0027-material-3-rules-adapted-to-accord.md)). The pages are tabs of the Community row, without a third level: *Card* / *Bounties* of the bingo and the filters of the builds and the legacy are filter chips. Every list with columns is a sortable `Widgets.DataTable`; the legacy is made of cards with *Sort by*. At most **one filled button** per page or dialog (*Answer*, *Join*, *I did it*, *Copy code*, *New entry*, *Save*); confirmations are dialogs. The icons are Material Symbols (§9.10), to be confirmed in the step of every page and added to the atlas with `tools/make_icons.py` (a new icon needs the game to be restarted): `visibility` (sightings), (the legacy uses icons already in the atlas, §4.5), `grid_view` (bingo), `quiz`, `redeem` (Secret Santa), `account_tree` (builds, added to the atlas in M15.7). M15.4 and M15.5 added no icons: the pages use those already in the atlas (`celebration` for the empty Secret Santa), so the game does not need restarting. The talent tree uses the client's icons, not the atlas. `Tests/test_ui_m3.lua` opens the new pages.
- **`/accord debug`**: for every set the number of records and the rejections by reason; the sightings sent, received, discarded (RARE-01) and the possible recipients; the legacy entries written and avoided because already arrived; for the quizzes the answers received and discarded; for the Secret Santa the keys in the queue. Never names, GUIDs, texts, answers, keys or zones (SPEC-09 §6).
- **Demo** (M7.4, `Data/Demo.lua`, only with `community` on): M15.2 four sightings (one dead); M15.3 ten legacy entries (one hidden by an officer); M15.4 a card with a bingo, three bounties (one with a winner); M15.5 two quiz results and a drawn Secret Santa event; M15.6–M15.7 six builds (two raid ones of the character's class, four of other classes and contexts). In the demo nothing is sent.
- **Backup** (M7.5): the quiz decks and the Secret Santa keys of events not closed (§2.6), in `guilds[key].community`, with their form rule in the validation of SPEC-11 §4.4; an import adds what is missing and does not change what is there. A backup with these fields stays of format **2** (that of M14.5) if a `v0.14` addon ignores a field it does not know; M15.5 checks it, and if the backup were rejected as "unusable" the format becomes **3** (rejected as "newer", as in M14.5). **Checked in M15.5**: the validation of `v0.14` rejects in `guilds` every key it does not know ("unusable", `records` part), so a backup with `community` is of format **3**, and a `v0.14` addon rejects it as "newer"; without `community` it stays 2 (with the kudos) or 1.

## 10. Traffic

### 10.1 Estimate

For the 50-client guild of [SPEC-02 §4](SPEC-02-network-protocol.md#4-synchronisation):

| Part | Where it travels | Estimate |
|---|---|---|
| Player switches, decks, card progress, sightings received | nowhere | 0 |
| `community` | `GUILD`, summary `cm` | one record, rarely written: negligible |
| `RARE` | `WHISPER` to those who chose | about 130 B on the wire per recipient, up to 25: 3.3 KB per sighting from the sender; at most 6 an hour per sender (about **330 B/min** for an active sender, under the limit of the most loaded client); for the guild, with ten sightings an hour, less than **15 B/min** per client |
| `legacy` | `GUILD`, summary `lg` | an entry of 200 to 900 B, one per milestone (at most 2–3 if the waits cross); a few entries a week: negligible |
| `bingo` | `GUILD`, summary `bg` | a result about 150 B, only for a bingo or the full card; a bounty about 500 B: less than **2 B/min** |
| `QUIZ` | `GUILD` (question and end), `WHISPER` (answers and receipts) | a question about 250 B to everyone; 30 answers of about 100 B towards the host and 30 receipts of about 60 B: the host sends about **1.2 KB/min** during a 15-minute quiz, the others about 20 B/min; a result about 500 B |
| `santa`, `SANTA` | `GUILD` (summary `ss`), `WHISPER` (keys) | a sign-up about 250 B; a key about 120 B; the draw of 60 pairs about 9 KB, once per event (a few times a year) |
| `builds` | `GUILD`, summary `bd` | a build of 300 to 900 B; 20 to 100 builds written over the days: negligible with the guild aligned; a new client receives them once (7 to 60 KB) |
| Summaries `cm`, `lg`, `bg`, `qz`, `ss`, `bd` | `HELLO`, `BHELLO`, `DIGEST` | 11 bytes per author who has records of that set, plus the field name; only from whoever is in the set (§2.2) |

**Measure of M15.2** (`Tests/test_rares.lua`, 50 clients, 30 who chose, one sighting every 2 minutes for 45 minutes): a `RARE` is **91 B** on the wire; the sightings cost on average **20 B/min** per client and 46 B/min for the most active sender, with all the traffic at 57 B/min on average and 101 at most.

**The first exchange.** On the day `community` is switched on no M15 record exists: they are born from clicks and events, spread over the following days. M15 **does not add up** with the first exchanges of M10–M14 and the limit **does not go up** (COM-08): with the guild aligned the average at most **450 B/min** and the most loaded client **2 KB/min**; for the first exchange the ceilings accepted with SPEC-10 Q26 and Q39 stay ([SPEC-09 §7](SPEC-09-quality-release.md#7-shared-traffic-budget-m10)). The builds and the legacy are the largest sets to receive for a new client: if the M15.6 measure exceeds those ceilings, they are delivered like the handbook ([SPEC-15](SPEC-15-guild-handbook-loot.md), one reply on `GUILD` for all those waiting for the same author, `g = 1`) instead of by whisper to each one.

### 10.2 The summaries

The M15 sets do not exist for any client already released (up to `v0.14.0`, and not even in the auctions of M13.10 that will come out with `v0.15.0`): by the rule of SPEC-02 §4 ("a set that an already released client does not know never enters an existing summary type") they have a summary type of **their own**. And since every feature switches off by itself for the guild (and the sightings also for the player, §2.2), **every set has its own** (COM-07):

| Set | `summary` in `Net/Store.lua` | Field in `HELLO` and `DIGEST` | Field in `BHELLO` (1 block) | Author key (proposal) | Born in |
|---|---|---|---|---|---|
| `community` | `"community"` | `cm` | `cmb` | `"=" .. GUID` | M15.2 |
| `legacy` | `"legacy"` | `lg` | `lgb` | `"!" .. GUID` | M15.3 |
| `bingo` | `"bingo"` | `bg` | `bgb` | `"*" .. GUID` | M15.4 |
| `quiz` | `"quiz"` | `qz` | `qzb` | `"?" .. GUID` | M15.5 |
| `santa` | `"santa"` | `ss` | `ssb` | `"@" .. GUID` | M15.5 |
| `builds` | `"builds"` | `bd` | `bdb` | `"<" .. GUID` | M15.6 |

The characters of the keys are confirmed at the step among the unused ones (today `+ # % $ & ~ ^`). **Never** the `summary = "extra"` of the census, nor `econ`, `bulletin` or `auction`. Every field is sent **only** if the client is in the set (`Community.On`, §2.2), **even if empty**, so whoever knows it is distinguished from whoever does not; sending, requesting and retransmission are those of SPEC-02 §4.2 and §4.3, as for `bt`. The `HELLO` also carries `rs = 1` (§3.3), which is not a summary. The `RARE` and `QUIZ` (questions) messages are not sets and have no summary: whoever arrives later does not receive them.

**Measure of M15.6** (`Tests/test_builds.lua`, `Tests/test_community.lua`): an officer writes 100 builds while the others are offline; more than an hour later 8 new clients come in and have them all in **105 s**, with **68 KB** in total (66 KB in `WHISPER`, 1.7 KB on `GUILD`); in the 45-minute window of §10.3 it is **151 B/min** on average per client and **1.4 KB/min** for the most loaded, under the first-exchange ceilings of SPEC-10 Q39, so the builds do not need to be delivered like the handbook. A client without `community` receives nothing and has the summaries as before. A `BHELLO` of 1000 authors with all the summaries, `bdb` included, is **617 B** (limit 640).

**Measure of M15.5** (`Tests/test_quiz.lua`, `Tests/test_santa.lua`): a 15-question quiz with 10 players in the simulator (12 clients): **150 answers, all in `WHISPER` to the host**, none on `GUILD`; all the traffic on average **162 B/min** per client and **924 B/min** for the host. A Secret Santa with 5 participants, one who does not sign up and a client without `community`: the 4 keys all in `WHISPER` to the organiser and in no other message; each participant opens a single pair, their own. A `BHELLO` of 1000 authors with all the summaries, `qzb` and `ssb` included, is **605 B** (limit 640). The measure with 40 players and 60 participants of §10.3 remains for M15.8.

**Measure of M15.4** (`Tests/test_bingo.lua`, 50 clients, 5 bounties, 20 results, 30 claims and an award): all the traffic is on average **80 B/min** per client and 90 B/min for the most loaded; a `BHELLO` of 1000 authors with `bgb` is **585 B**.

**Measure of M15.3** (`Tests/test_legacy.lua`): 42 clients, a 40-player raid with 8 bosses: **22 `REC` on the wire for 8 entries** (2.8 per boss, 5.2 KB in total), a single entry per boss on every client; a `BHELLO` of 1000 authors with `lgb` is **573 B**.

**The `BHELLO`.** In M14.2 a `BHELLO` of 1000 authors with all the summaries measured **537 B**, and the limit rose to **640 B** (SPEC-10 Q62, [SPEC-11 §6.5](SPEC-11-data-trust.md#65-the-1000-logins-test)); M13.10 added `aub`. The six new fields add about 7 bytes each. M15.2 redoes the measure with all the summaries (`Tests/test_community.lua`) and every step that adds a field repeats it: in M15.2, with `cmb` and `rs`, **561 B**, so Q75 is not needed for now. If it exceeds 640 B, the proposal of SPEC-10 Q75 applies: the fields of the blocks of sets with few authors (`cmb`, `qzb`, `ssb`) are sent only when they are not empty, like `hb` of the handbook; no existing summary changes shape.

### 10.3 Measures

Every step that writes a set or a message measures it in the simulator (`Tests/test_sync_sim.lua`, the scenario of M10.8: 50 clients, 45 minutes, logins and logouts), with a load higher than the real one: M15.2 a sighting every 2 minutes with 30 clients who chose; M15.3 a 40-player raid with 8 bosses (the measure also says how many entries are written per boss: the goal is one); M15.4 20 results and 5 bounties with 30 claims; M15.5 a 15-question quiz with 40 players and a Secret Santa of 60; M15.6 100 builds received by a new client. The test enforces the limits above and checks that a client without `community` (or a fake `v0.14.0`), or with a feature switched off, neither receives nor sends anything of that set beyond the `REC`s on `GUILD`, which it ignores, and that its earlier summaries stay equal to those of a new client.

## 11. What stays out

- **No position** of players, no guild map (in the backlog, and against "exact positions" of SPEC-00 §3), no sighting with coordinates.
- **No prize** in gold or items, no betting, no gambling (Guild Games with stakes stay out; without stakes they are in the backlog).
- **No timed quiz** with rankings between guilds, no answer in chat read by members without the addon (SPEC-10 Q70).
- **No Secret Santa** with draws between guilds or with the present shipped by Accord.
- **No applied build**, no complete talent planner, no link to sites, no compatibility with the codes of other addons or sites, no talent of another version of the game.

## 12. Tests per step

| Step | Files | Cases |
|---|---|---|
| M15.2 | `Tests/test_community.lua`, `Tests/test_rares.lua` | the `G` record only from an officer, an unknown feature ignored; a feature switched off for the guild or for the player leaves its set (the summary field does not leave, the `REC`s are ignored) and comes back; a sighting reaches only those who chose (exit criterion: the simulator's messages), never on `GUILD`, never forwarded; no field beyond the zone and the time (criterion: every message looked at); inside an instance nothing leaves; *Share* and sending without asking; pace, merging of the same rare, `dead` after `alive`; nothing saved; the `BHELLO` of 1000 authors with all the summaries (§10.2); a fake `v0.14` client sees its summaries equal and receives nothing; traffic; switch off |
| M15.3 | `Tests/test_legacy.lua` | the same milestone seen by many clients is one entry (criterion), even with crossed writes; the first stays first (LEG-01) on every client; the guild group under half does not write; `max` and `prof` only first hand; officers' entry, edit, hidden and not rewritten; nothing during an encounter; pace; the limit of 500; traffic (how many entries per boss); switch off |
| M15.4 | `Tests/test_bingo.lua` | the same card on every client of the guild without records; the card ticks itself from the fake events (exit criterion); the card chosen by the officers; the result only with a bingo or the full card, only with sharing on; bounties, claims and awards within `max`; no call that moves gold or items (criterion: the ECO-01 functions fail the test); retention; traffic; switch off |
| M15.5 | `Tests/test_quiz.lua`, `Tests/test_santa.lua` | quiz: only an officer hosts; the answer only in whisper to the host (never on `GUILD`); one per account; right after the cleaning; the same ranking on every client; *Accept this answer*. Santa: one sign-up per account; the key only to the organiser; single cycle, nobody to themselves or to their own alt; only the giver opens their pair, the others and the recipient do not (criterion); a second `D:` or `P:` rejected, even from the organiser, and no *Draw again* (criterion); the keys deleted after the draw; cancelling and the 30 days; traffic; switch off |
| M15.6 | `Tests/test_builds.lua`, `Tests/test_talent_code.lua`, `Tests/test_talent_shape.lua` | a member does not write a build, even against a falsified client (criterion); a code written by Accord and read back gives the same talents and the same text byte for byte (criterion), for every class; a code with the wrong check, another prefix, positions outside the trees or not increasing, beyond 51 points; a different fingerprint; the shape from the fake client and from the table give the same fingerprint; the limits per class, spec and context; two officers editing the same build; first-exchange traffic; switch off |
| M15.7 | `Tests/test_builds.lua`, `Tests/test_ui_m3.lua` | a member sees first the raid builds of their class and copies one (criterion); no call of §8.6 (criterion: the fake functions fail the test); no text with an address or the name of another addon in the page; *Open a code*; the tree of another class without icons; *Use my talents* read-only; the page in the three themes |

## 13. What remains to verify in the client

In the M15.8 check (`docs/checklists/M15.md`):

- the exit criterion: a sighting reaches a member who chose and not one who did not; a bingo card ticks itself with a quest and a boss; a member copies an officer's raid build and another opens it with *Open a code* on another computer, with the same talents; the shape of the trees from the client for one's own class and for another (R29), equal to the table;
- `UnitClassification`, `UnitGUID` of an NPC and the nameplates on Forever (secret values, R30); the zone name with `GetRealZoneText`;
- `ENCOUNTER_END` and `BOSS_KILL` in a raid and for a world boss, the recognition of the guild group (`UnitIsInMyGuild`), `PLAYER_LEVEL_UP` and `GetMaxPlayerLevel`, the maximum of 300 for the professions, the game's achievements (`CHAT_MSG_GUILD_ACHIEVEMENT`, its link) if Forever has them, the events of the bingo deck;
- the quiz with two computers and a `/reload` in the middle; the Secret Santa with three accounts, a key that arrived with the organiser offline;
- `C_Traits` and `C_Spell` for the talents of one's own class and of another (R29); that no talent changes when opening the page and copying a code; `/accord debug talents` for every class played (how the client puts the trees: by spec, in the configuration or in a single tree; the order of the three trees; whether it answers for another class), with the snapshot in `Tests/test_talent_shape.lua`;
- the Community row with the new pages in the narrow panel of the Guild window (*More*);
- the look of the pages and windows in the three themes.
