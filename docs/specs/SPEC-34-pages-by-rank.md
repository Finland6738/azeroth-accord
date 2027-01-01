# SPEC-34: Pages by rank

**Status: proposed (2027-01-01), milestone [M42](../roadmap/M42-pages-by-rank.md). Nothing is built; nothing is built before the owner approves the milestone.** Decision: [ADR 0066](../adr/0066-pages-by-rank-hide-only-written-by-the-guild-master.md). The choices [SPEC-10](SPEC-10-risks-open-questions.md) Q465 to Q472 were **decided by the owner (2027-01-01)**, each with the recommended answer; this text follows them.

The owner, 2027-01-01: the guild bank tabs follow the player's rank as in the game and Accord keeps that; for Accord's own pages, a page in Settings sets, per guild rank, which pages a member can see.

## 1. What it is, and what it is not

A page in Settings, *Pages by rank*: for each guild rank, which pages of Accord are on the screen of a character of that rank.

**It is not a lock on the data.** These limits are part of the feature, and the page says what it hides and what it does not (§8):

- **Hiding a page removes it from the screen only.** The data of the page still reach the computers that receive the guild's messages: the game gives addons a guild channel and an officer channel, nothing per rank. A changed addon, or a look at the saved files, shows them. It keeps no secret.
- **Nothing is sent, kept or collected differently.** Observation, recording and sync go on as before, security included ([ADR 0062](../adr/0062-pages-on-request-officers-keep-everything-security-never-stops.md)). One side effect, which protects nothing: a client asks for the data of a page when the page is opened ([SPEC-29 §9.3.1](SPEC-29-sync-engine.md#931-pages-on-request-m391)), so a page that never opens never asks.
- **It only takes away.** It never shows a page to somebody who would not see it today: the officers' data travel on the officer channel, and no choice here gives them to a member.
- **Guild bank tabs are not chosen here.** They follow the game's rank permissions ([ADR 0009](../adr/0009-guild-bank-snapshots-and-officer-approved-requests.md), [SPEC-08](SPEC-08-guild-bank.md)). That covers who receives what as well as what is shown: an officer's reading of a tab reaches the ranks that may view it ([SPEC-08 §5](SPEC-08-guild-bank.md#5-capture-databanklua-m51)). The whole *Bank* page can be hidden like any other.

## 2. The pages

A **page** is what has a row of its own in the menu of pages (or a tab, with the pages at the top). The views inside a page (the *Tabs*, *Requests*… of the Bank, the professions, the classes of Builds) are not chosen one by one. *Groups* is one choice, although it has one or three pages. The key is the one the shell uses (`view`, or `view:page`).

**Can be hidden** (46 pages):

| Section | Pages (key) |
|---|---|
| Home | Announcements (`news`), MOTD history (`motd`) |
| Guild | Roster (`roster`), Reputation (`reputation`), Mentors (`mentors`), Guild addons (`addons`), Guild blacklist (`gblacklist`), Public profile (`profile`) |
| Events | Schedule (`schedule`), Templates and repeats (`repeats`), Groups (`groups`), Quests (`quests`), Rallies (`rallies`), Availability (`availability`) |
| Professions | Professions (`professions`), Orders (`orders`), Shopping list (`shopping`), Levelling (`levelling`) |
| Economy | Bank (`bank`), Market (`market`), Goals (`goals`), Auction house (`auctionhouse`) |
| Builds | Builds (`build`), Talent trees (`talents`), Equipment (`gear`), Stats (`stats`), Guides (`guides`) |
| Community | Handbook (`handbook`), Polls (`polls`), Kudos (`kudos`), Sightings (`rares`), Legacy (`legacy`), Bingo (`bingo`), Quiz (`quiz`), Secret Santa (`santa`) |
| Officers | to review (`officers:toreview`), `officers:inactive`, `officers:applications`, `officers:queue`, `officers:trials`, `officers:timeline`, `officers:attendance`, `officers:warnings`, `officers:security`, `officers:accounts`, public profile editor (`officers:profile`) |

**Always shown** (Q466):

| Pages | Why |
|---|---|
| All of Settings, *What I share* and *Info* included | what a player shares must always be readable; the way out of a mistake is here |
| Action Center (`actions:inbox`, `actions:notices`) | the player's own things to do and notices |
| All of Personal | the player's own characters and notes, most of it kept only on this computer |
| *Find a guild*, *Discover*, *My applications* | only for a player without a guild, who has no rank |

- A page that this version hides by itself (*Season*, *Raid*) or that has its switch off is not listed. When it comes, every rank sees it.
- The page *Builds* of Community, shown only while the *Builds* section is off, follows the choice of *Talent trees* (the shell already reads the key `builds` as that page).
- A section with no page left has no icon in the side bar, as *Officers* has none for a member today.

## 3. Who changes it, and who is affected

- **Only the Guild Master changes it** (Q465), as only the Guild Master changes the rank permissions of the game. Only the Guild Master's client shows the page in Settings.
- **The Guild Master always sees every page.** Rank 0 is not in the list.
- **Every other rank can be chosen, officers' ranks included** (Q467). The *Officers* pages can be taken from an officer rank; for a rank that the game does not count as officer they are shown greyed, *Officers only*.
- **It is the rank of the character being played** (Q471), as for the bank tabs in the game: an account with an officer and an initiate sees two things.

## 4. The default

**Every page is shown to every rank that could see it today.** With no choice saved, nothing changes: no record is written, nothing is sent. The choice is stored as the **hidden** pages, so a page that a later version adds is shown to everybody until the Guild Master hides it.

## 5. Ranks

A choice is kept for a rank as its **number and its name**, as for the handbook writers ([SPEC-15 §3.3](SPEC-15-guild-handbook-loot.md), [ADR 0025](../adr/0025-guild-handbook-pages-shared-on-guild-revisions-local.md)) and the event ranks ([SPEC-30 EVT-52](SPEC-30-guild-events.md), Q297). It counts only while the rank with that number still has that name (Q470).

| What the Guild Master does in the game | What follows |
|---|---|
| Renames a rank | its choice hides nothing. The page says *this choice was made for the rank …, which was renamed or moved*, with *Apply to …* (the rank with that number now) and *Remove* |
| Adds or moves a rank, so that names change number | the same, for each rank that moved |
| Adds a rank | it sees every page |
| Removes a rank | its choice hides nothing; the page offers to remove it |
| Moves a member to another rank | the member's pages change at once |

## 6. Requirements

| Id | Requirement |
|---|---|
| PGR-01 | A choice MUST only hide. It never shows a page that the officer flag, a feature switch or the code hides |
| PGR-02 | With no choice for the rank, the interface MUST be as without this feature |
| PGR-03 | The Guild Master, and the pages of §2 *always shown*, MUST NOT be affected, whatever a record says |
| PGR-04 | One place decides, the shell's answer to *does this view or page show*: the menu, the tabs, the side bar, the counts, the "new" dots, the first-run steps, links and `/accord <page>` all follow it |
| PGR-05 | A link, button, notice, login digest line or Action Center row whose only use is to open a hidden page MUST NOT be offered (Q468). `/accord <page>` answers *Your guild does not show this page to your rank.* A box that appears by itself with its own buttons (a listed player in the group, an invitation) stays |
| PGR-06 | What **other** pages show of the same data stays (Q469): the member card, the tooltips, the columns of the Roster, the security score included |
| PGR-07 | Until the client knows its own rank, the rank names and who the Guild Master is, it MUST hide nothing |
| PGR-08 | A change applies at once, without `/reload`. If the open page becomes hidden, the first page that shows opens |
| PGR-09 | A page key that this version does not know is ignored, and kept when the record is written again |
| PGR-10 | Every registered page MUST be in one of the two lists of §2; a test fails for a new page that is in neither |
| PGR-11 | The question is asked often while drawing: the answer is worked out when the record, the rank or the rank names change, and then only read |

## 7. The data

**A data set of its own, `pageranks`**, number 55 of `Engine/Sets.lua`, shelf `now` (always in sync), policy *review*, no end. It is not a record of `guildcfg`: a version that does not know a new id there refuses it and remembers the refusal for 30 days, also after the update, while a set that a version does not know is kept in the lists, passed on, and asked for after the update ([SPEC-29 §9.8](SPEC-29-sync-engine.md#98-a-set-of-a-later-version-m321)).

| Part | Value |
|---|---|
| Records | one for each rank with a choice: id `R:<number>` (1 to 9) |
| Fields | `n`: the rank's name; `h`: the list of hidden page keys, possibly empty |
| Largest record | 1,024 B (an estimate, to be measured in M42.1): at most 9 records in a guild |
| Removing a choice | the record is written again with an empty `h`; no deletion mark |
| Who may write | in `Engine/Sets.lua`, `officers`, like every guild setting; the module adds: **the character that wrote it is the Guild Master in the roster of whoever reads it, now** |
| When that is not so | the record waits and counts for nothing. It is never remembered as refused, because a rank can change. Nothing new in `Engine/` beyond the line in `Sets.lua` |
| Signature and transport | as every record of the engine: a version signed by its writer, on the guild channel ([SPEC-29 §10](SPEC-29-sync-engine.md#10-guild-keys-and-rights)). The Guild Master's key counts as soon as the others heard it from the Guild Master |

**A new Guild Master** (Q472). The choices of the previous one stop counting, so every page shows again until the new Guild Master saves: the game cannot prove who was Guild Master on a past day (ENG-X4). The other choice, that the old ones stay, needs the officers' confirmations and is not built.

The row of `pageranks` goes in [SPEC-29, annex A](SPEC-29-data-sets.md) with the code (M42.1): the check of the documents compares that table with `Engine/Sets.lua`.

## 8. The page in Settings

*Settings → Pages by rank* (`settings:ranks`), for the Guild Master only.

- Above: one line on what it is not (§1), one on the bank tabs, one on older versions, and *The Guild Master always sees every page.*
- A selector of the ranks, by name.
- The pages of §2, grouped by section with the names the menu uses, each with a check box *shown*.
- *Save* (one new version of that rank's record, not one for each click) and *Show every page*.
- The choices that no longer apply (§5), each with *Apply to …* and *Remove*.
- Two choices made on two computers at once are both kept and the page says so; saving settles it.

Controls, icons and tooltips follow [ui-style](ui-style.md) and [ui-icons](ui-icons.md); the icon of the page is chosen in M42.3 and added to ui-icons in the same pull request.

## 9. Without a guild, demo, older versions

- **Not in a guild:** there is no rank, nothing is hidden; the guild-less pages are as today. Each guild has its own choices, and leaving a guild takes its choices away with the rest of its data.
- **Demo mode:** the choices of the real guild do not apply.
- **Older versions of Accord:** they show every page, as today, with no error. From `v1.0.0` they carry the new records in the signed lists without reading them, and ask for their contents after the update. A Guild Master on an older version cannot change the choices.

## 10. Other rules it meets

- [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md): no player switch is added. This is a guild choice, and it changes what is on the screen, never what is shared.
- Issue [#1021](https://github.com/Finland6738/azeroth-accord/issues/1021) (modules that a player can untick): the two filters are independent. A page shows when its module is there **and** the guild shows it to the rank. The keys of §2 do not depend on which folder a page lives in. Both remove pages only, never data.
- The officers' switches of the community features stay as they are: a switched-off feature is off for every rank.

## 11. Texts

New keys, in **every** interface language, written with M42.3 (and M42.2 for the message of the command). The names of the sections and pages are the ones the menu already has.

| Key | English |
|---|---|
| `SET_PAGE_RANKS` | Pages by rank |
| `PAGEHELP_SET_RANKS` | Choose which pages of Accord each guild rank sees. Only the Guild Master sees this page. |
| `PGR_NOT_SECRET` | Hiding a page only takes it off the screen. Its information still reaches every computer that receives the guild's messages: this keeps no secret. |
| `PGR_BANK` | Guild bank tabs follow the game's rank permissions and are not chosen here. |
| `PGR_OLD` | Members with an older version of Accord still see every page. |
| `PGR_GM` | The Guild Master always sees every page. |
| `PGR_RANK` | Rank |
| `PGR_SHOWN` | Shown |
| `PGR_OFFICERS_ONLY` | Officers only |
| `PGR_SHOW_ALL` | Show every page |
| `PGR_SAVE` | Save |
| `PGR_STALE` | This choice was made for the rank %s, which was renamed or moved. It hides nothing now. |
| `PGR_APPLY` | Apply to %s |
| `PGR_REMOVE` | Remove |
| `PGR_TWO` | Two choices were saved for this rank. Save again to keep one. |
| `PGR_HIDDEN` | Your guild does not show this page to your rank. |

## 12. Tests and checks

- Data (`Tests/test_page_ranks.lua`): the record's rules; a record of somebody who is not the Guild Master waits and is not refused; rank renamed, moved, added, removed; unknown keys kept; a client without the set carries it.
- Shell: PGR-01 to PGR-08; the classification of PGR-10.
- Traffic: at most nine small records, written seldom; one login with and without them is compared.
- In the game (the owner, a checklist with M42.4): two accounts, the Guild Master and a member of a lower rank.
