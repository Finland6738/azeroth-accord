# SPEC-29, annex A: the data sets of the new engine

**Status: 2026-12-13, step [M26.2](../roadmap/M26-engine-foundations.md), for [SPEC-29 §8.5](SPEC-29-sync-engine.md#85-concurrent-revisions).** One row for each data set of the addon, with the module that defines it (M36.3). `tools/check_data_sets.py` (part of `tools/check_docs.py`) compares the table with the code: a set without a row, a row without a set, another module, another largest size, or a shelf that contradicts the code fails. Who adds a set takes a number from 50 to 59, then from 65, and no line of `Engine/Sets.lua` is ever taken out ([SPEC-29 §9.8](SPEC-29-sync-engine.md#98-a-set-of-a-later-version-m321)).

The end dates come from what the modules do today. **Where a set has no end today, none was added**: the owner chose to proceed without questions (2026-12-13), and no end means that nothing is thrown away. An end can still be put before M27.4, set by set; §3 says what it would save.

## 1. The table

| Column | Meaning |
|---|---|
| **Shelf** | `now`: always in sync. `page`: when a page needs it; `gprofile` and `gcat` without one ([SPEC-29 §9.3.1](SPEC-29-sync-engine.md#931-pages-on-request-m391)). `officer`: officers only |
| **Writes** | who may write, as today (NET-10 to NET-13 and the rules of each module) |
| **Policy** | what happens to two concurrent revisions ([SPEC-29 §8.5](SPEC-29-sync-engine.md#85-concurrent-revisions)) |
| **End** | the day after which a revision is valid for nobody. "After the last step" is counted from the stamp of the revision |
| **Author left** | *stays*, *goes* some days after the officer's statement of the leaving, or *endorsement*: the rule of a former officer ([SPEC-29 §10.4](SPEC-29-sync-engine.md#104-officers-changes)) |
| **Max** | the largest record, bytes (`maxBytes`) |
| **Defined in** | the module that owns the set: its rules are there, in one call of `Store.Define` ([ADR 0058](../adr/0058-code-layers-rules-of-a-set-in-its-module-pages-opened-by-name.md)). `Store.SETS` is the table of them all while the addon runs |
| **Today** | records / writers / largest, in the owner's saved file on 2026-12-13 (guild of 77 members, 63 with the addon). Sizes are estimates of the text form. Empty: none |

| Set | Shelf | Writes | Policy | End | Author left | Max | Defined in | Today |
|---|---|---|---|---|---|---:|---|---|
| `accounts` | `now` | the character | own | none | goes 30 days after the leaving | 4096 | `Data/Accounts.lua` | 63 / 63 / 1336 |
| `contacts` | `page` | the character's account | own | none | goes 30 days after the leaving | 512 | `Data/Contacts.lua` | 63 / 63 / 166 |
| `recipes` | `page` | the character's account | own | none | goes 30 days after the leaving | 8192 | `Data/Recipes.lua` | 178 / 56 / 404 |
| `recipecat` | `page` | any member who has the profession | union | none | stays | 12288 | `Data/RecipeCatalogue.lua` | 13 / 12 / 1007 |
| `coplay` | `page` | the observer | own | 90 days | stays until its end | 8192 | `Data/CoPlay.lua` | 162 / 42 / 914 |
| `likes` | `page` | officers, as notaries | append (stamp, then leaf) | none | endorsement | 512 | `Data/Likes.lua` | 15 / 1 / 214 |
| `bank` | `page`; `officer` for an officer's restricted sheets | who opened the vault | own | 90 days; logs 365 | stays until its end; a restricted one by endorsement | 12288 | `Data/Bank.lua` | 96 / 26 / 4276 |
| `bankreq` | `now` | the requester opens and cancels, officers decide | steps | 90 days after the last step | stays until its end; a decision by endorsement | 1536 | `Data/BankRequests.lua` | 9 / 3 / 417 |
| `guildcfg` | `now` | officers | review | none | endorsement | 768 | `Data/Integrations.lua` | 1 / 1 / 97 |
| `timeline` | `officer` | the observing officer | own | none (owner, SPEC-10 Q14) | endorsement | 8192 | `Data/Timeline.lua` | 36 / 5 / 6092 |
| `absence` | `officer` | the member (handed to an officer), or an officer | own for `:self`, review for `:off` | 30 days after `until` | stays until its end | 256 | `Data/Absence.lua` |  |
| `onotes` | `officer` | officers | review | none (owner, SPEC-10 Q14) | endorsement | 1280 | `Data/OfficerNotes.lua` |  |
| `ocfg` | `officer` | officers | review | none | endorsement | 256 | `Data/Inactivity.lua` |  |
| `groups` | none (Ephemeral) | the leader | – | the listing's own | dropped | 384 | `Data/Groups.lua` |  |
| `addons` | `page` | the character's account | own | 60 days | stays until its end | 6144 | `Data/Census.lua` | 63 / 63 / 4063 |
| `addonpins` | `page` | officers | review | none | endorsement | 3072 | `Data/AddonPins.lua` |  |
| `season` | `page` | officers the season, each member the own entry | review for `S:`, own for `E:` | 730 days after the last change; the view shows the current and three before | entry: stays until its end; season: endorsement | 512 | `Data/Season.lua` |  |
| `avail` | `page` | the character's account | own | 30 days | stays until its end | 256 | `Data/Availability.lua` | 57 / 57 / 137 |
| `rally` | none (Ephemeral) | the caller, each member the own answer | – | the rally's own | dropped | 384 | `Data/Rallies.lua` |  |
| `handbook` | `page` | officers and the ranks they chose | review | none | endorsement | 6144 | `Data/Handbook.lua` | 7 / 1 / 206 |
| `trials` | `officer` | officers | steps for `T:`, review for notes | none (owner, SPEC-10 Q35) | endorsement | 1280 | `Data/Trials.lua` |  |
| `mentor` | `page` | the member; officers remove | own; a removal is an officer's version, not a mark | 180 days, written again while the offer lasts | stays until its end (the page lists only members); a removal: endorsement | 384 | `Data/Mentors.lua` | 2 / 2 / 159 |
| `orders` | `now` | buyer the order, crafter the own part | steps | 90 days after the last step | stays until its end | 512 | `Data/Orders.lua` |  |
| `wish` | `page` | the character's account | own | 30 days after the last entry ends | stays until its end | 2560 | `Data/Wishlist.lua` | 1 / 1 / 304 |
| `board` | `now` | author the post, each member the own answer | steps | 7 days after `until` | stays until its end | 448 | `Data/Board.lua` |  |
| `auction` | `now` | seller the auction, each member the own bid | steps | 7 days after the end and the settling | stays until its end | 416 | `Data/Auction.lua` |  |
| `goals` | `now` | officers | review | 90 days after the end of the goal | endorsement | 448 | `Data/Goals.lua` |  |
| `news` | `now` | the ranks that the officers chose; officers remove | review | 7 days after `until`; `W` none | endorsement | 1024 | `Data/News.lua` |  |
| `motd` | `now` | who sees the change first; officers hide | append; hiding is review | 180 days after the day in the id | stays until its end | 512 | `Data/MotdHistory.lua` | 12 / 10 / 299 |
| `polls` | `page` | officers | review | 30 days after the closing | endorsement | 768 | `Data/Polls.lua` |  |
| `ballots` | `page` | officers, as notaries | append (stamp, then leaf) | with the poll | endorsement | 256 | `Data/Polls.lua` |  |
| `community` | `now` | officers | review | none | endorsement | 256 | `Data/Community.lua` |  |
| `legacy` | `page` | a member the automatic entries; officers write and hide | append by the date of the event, then leaf; the rest review | none | automatic: stays; an officer's: endorsement | 3072 | `Data/Legacy.lua` | 8 / 7 / 159 |
| `bingo` | `page` | a member the own card and claim; officers bounties and awards | own for cards and claims, review for the rest | 30 days after the week; a bounty 180 days after the last change | own: stays until its end; officers': endorsement | 768 | `Data/Bingo.lua` | 1 / 1 / 124 |
| `quiz` | `page` | the officer who hosted | append | 90 days | endorsement | 768 | `Data/Quiz.lua` |  |
| `santa` | `page` | the organiser (an officer) the event, the draw and the pairs, each member the own joining | own for `J:`, append for the draw and its pairs `P:`, review for the event | as today: from the number of the event (at most 62 days) | own: stays until its end; officers': endorsement | 768 | `Data/Santa.lua` |  |
| `builds` | `page` | officers | review | none | endorsement | 768 | `Data/Builds.lua` |  |
| `quests` | `page` | the character's account | own | none | goes at the leaving | 6144 | `Data/QuestLog.lua` | 60 / 60 / 2896 |
| `buildkit` | `page` | officers | review | none | endorsement | 4096 | `Data/BuildKit.lua` |  |
| `gprofile` | `page` | officers | review | none | endorsement | 2560 | `Data/GuildProfile.lua` | 1 / 1 / 809 |
| `glogo` | `page` | officers | review | none | endorsement | 15360 | `Data/GuildLogo.lua` | 1 / 1 / 7596 |
| `gcat` | `page` | officers | review | none | endorsement | 128 | `Data/GuildCatalog.lua` |  |
| `gstats` | `page` | the character | own | 60 days | stays until its end | 384 | `Data/GuildActivity.lua` | 46 / 46 / 208 |
| `secwatch` | `officer` | the observing officer; totals by any officer | own for the weeks, steps for the totals (§4) | 56 days after the week; totals none | endorsement | 8192 | `Data/SecurityScore.lua` | 13 / 5 / 7681 |
| `seclabel` | `officer` | officers | review | none | endorsement | 512 | `Data/SecurityScore.lua` |  |
| `gapp` | `officer` | the officer who received it; any officer decides | steps | 90 days after the last step; a decline none (owner, APP-04) | endorsement | 1536 | `Data/AppInbox.lua` |  |
| `gblock` | `officer` | officers | review | none until *Unblock* | endorsement | 256 | `Data/AppInbox.lua` |  |
| `events` | `now` | official events, their line-ups, repeats and templates: officers and the chosen ranks; a member's run and its line-up: the creator's account, or an officer who says so; a sign-up: the character's account; a mark of the counter: officers (M32.2, [SPEC-30 §6.1](SPEC-30-guild-events.md#61-two-new-sets)) | review; own for the sign-ups | 10 days after the first day of the event (in the name of its records) or the last of the repeat; template 400, mark 90 days | stays until its end; an official one, or an officer's change: endorsement | 2048 | `Data/GuildEvents.lua` |  |
| `eventlog` | `officer` | officers: the attendance of an official event; a warning, from M32.9 (M32.8, [SPEC-30 §6.1](SPEC-30-guild-events.md#61-two-new-sets)) | review | attendance: 180 days after the first day of the event (in its name); warning: 180 days after it was given | endorsement | 2048 | `Data/GuildEventLog.lua` |  |
| `bnotes` | `now` | the member's account; officers take off (M33.1, [SPEC-31 §9.1](SPEC-31-shared-blacklist.md#91-one-new-set)) | own; taking off is an officer's version, not a mark | 180 days | goes at the leaving; a taking off by a former officer: endorsement | 512 | `Data/GuildBlacklist.lua` |  |
| `cdown` | `page` | the character's account, only a crafter who chose it (#522) | own | 14 days | goes at the leaving | 512 | `Data/CooldownShare.lua` |  |
| `ahscan` | `now` | the character that scanned an auction house; another character of its player may only take it back (M35.4, [SPEC-32 §7.2](SPEC-32-auction-house.md#72-where-it-travels-the-engine-carries-the-claim-a-lane-carries-the-payload-q404)) | own | 14 days after the scan | goes at the leaving | 160 | `Data/AuctionHouse/Share.lua` |  |

In all 908 records, about 0.6 MB of text, no deletion mark. The lists of the engine would weigh about 27 KB.

**`raidev` left with M32.7b** ([SPEC-30 §12](SPEC-30-guild-events.md#12-switch-versions-what-becomes-of-the-old)): the old events and sign-ups of the game calendar are out of `Net/Store.lua`, so the set has no row here. Its line in `Engine/Sets.lua` stays (code 18, `now`, 12288, review for `F:`, `H:`, `C:`, own for the rest), so that its number is never given to another set.

Besides these, the engine has three internal sets, on the `now` shelf unless said otherwise: `_bind` (keys confirmed; none; goes with the key), `_revoke` (keys revoked; none) and `_endorse` (good changes of former officers, on the shelf of what they endorse; until the endorsed revision ends). And one statement, `_left` (a character left the guild, with the day; written by an officer's client; 400 days).

## 2. What changed from the first proposal, and why

- **Every set whose records are closed or removed by somebody else has its end from the start.** [SPEC-29 §8.6](SPEC-29-sync-engine.md#86-deletions) says that what replaces a revision ends no earlier than it. An open request without an end could be closed only by a record without an end, for ever. So the end is a fixed time after **the last step**: every later step ends later by itself. What a page shows does not change: a module may hide a closed record earlier, as today.
- **`bankreq`: an open request that nobody touches for 90 days ends.** Today it stays open for ever. The same holds for `orders` (today 60 days without a step close it, 30 more delete it) and for an open `bingo` bounty (180 days).
- **`gapp`:** today an answered application goes 60 days after its answer, an open one 90 days after it came, and a decline stays. 90 days after the last step for both; the decline stays. **Built in M30.3 with today's ends** (`AppInbox.Expired`): the registry had ended a decline too after 90 days, and the player could have applied again.
- **`season`** today keeps the current season and the three before it. An end may not depend on other records, or two clients would disagree: 730 days after the last change, and the view goes on showing four seasons.
- **`mentor`:** an offer had no end, so its removal would have been a mark for ever. 180 days, and the client writes it again while the player keeps it on.
- **`bank` is two shelves.** An officer's restricted sheets go on `officer`, as a set of their own in the engine (`bank` and `bank!`), so that the shelf never depends on the content. The end is the module's (90 days, the logs 365): the registry ended the logs too after 90 (corrected in M30.3).
- **`motd`, `quiz`, the draw of `santa` and its pairs** are written once: *append*, not *review*. Two entries of `motd` with the same text and day: the first one stays, where today the later one does; the player sees the same text on the same day.
- **Corrected in M30.2, when the modules' tests ran on the engine:** the pairs of `santa` were given to the members, but the organiser writes them; the removal of a `mentor` offer was no officer's right.
- **`absence`:** the member's own declaration and the officer's are two records with two ids, as today.
- **Append sets and false dates** ([SPEC-29 §10.6](SPEC-29-sync-engine.md#106-who-may-attack-and-what-happens)): `likes`, `ballots` and `quiz` are written only by officers. `motd` carries its day in the id. The automatic entries of `legacy` can still be dated back by a member with a modified addon, as today (LEG-01); an officer hides them.

## 3. Marks that stay for ever

They can appear only in the sets with no end where somebody else may replace or remove: `onotes`, `trials` (notes), `handbook`, `builds`, `buildkit`, `seclabel`, `gblock`, `recipecat`, `legacy`, and the single-record sets (`guildcfg`, `ocfg`, `addonpins`, `community`, `gprofile`, `glogo`, `gcat`), which are replaced and never removed. The owner's file has **none** today. A guild that removes 100 of them a year for ten years would keep 1,000 marks, about 250 KB on disk, if their writers never came back.

## 4. Study: `secwatch`

Each officer's client observes the whole guild and writes one record for each week and part (at most 8 KB), and somebody folds the old weeks in the totals. Today each client keeps only the three best copies of a closed week (SEC-24), so two honest clients hold different records and no common fingerprint exists: the reason why M25 left the set out of its model (SYN-71).

In the new engine this is no obstacle. A line and a list say what its **writer** holds valid, never what a client holds (SPEC-29 §9.2). So a client may know of ten copies and fetch three, and nothing looks like a difference.

| Point | Rule |
|---|---|
| Weekly records | policy *own*: one writer, one record for each week and part |
| Which copies to fetch | each observer also writes a small record for the week, `h:<observer>:<week>` with the coverage (about 60 bytes). Every officer fetches all of these, orders them by coverage, then by GUID, and fetches the parts of the first three. Same data, same choice on every client |
| The week in progress | all the copies, as today: their coverage still grows |
| Limit | eight weeks × three copies × at most 8 KB for each part; the measured file has 13 records, 55 KB |
| Totals | policy *steps*: the state is the last week folded (SEC-20). The highest wins, then the leaf |
| End | 56 days after the week, as today; the totals have none |
| Officer demoted | nothing more is fetched, and the data are deleted as today (OFF-10) |

This needs one new kind of record in `Data/SecurityScore.lua`. **Not built in M30.3:** every officer fetches all the copies of a week, and each client shows and counts the same best three (`Score.Admit`). Nothing that an officer sees depends on it. The price is room on the disk and traffic on `OFFICER` in a guild with more than three observing officers: at most 8 KB for each part, week and further observer, for eight weeks. To be decided with the measures of M30.6.
