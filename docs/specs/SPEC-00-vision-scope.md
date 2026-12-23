# SPEC-00: Vision, scope and roles

## 1. Problem

The WoW Forever Guild window is bare: a list of names, ranks and notes. It does not say who can do what, whose alt is whose, how to reach a guildmate outside the game, what is in the bank, or whether the guild really plays together or splits into little cliques. Accord adds this information **inside the Guild window**, with one more tab.

## 2. Goals

1. Every member finds in a few seconds **who can craft an item** and asks them to do it.
2. Clicking a character shows **all the characters of the same account** on the realm, without asking.
3. The roster shows the **contacts** (Battle.net and Discord) of those who use the addon.
4. The guild sees the **bank** even away from the vault, with withdrawal and deposit requests and the donation history.
5. Members give each other **likes** (appreciation) and the GM sees a **social index** that says who plays with many different guildmates and whether cliques form.
6. Everything stays **inside the guild**: no external server, no data outside the game ([ADR 0001](../adr/0001-client-only-addon-guild-only-data.md)). From M20 there is one narrow exception: the public profile that the officers choose, sent by whisper to whoever asks for it ([ADR 0035](../adr/0035-public-guild-profile-only-on-request-only-by-whisper.md)).

## 3. What stays out (always)

- No external server, no internet connection, no telemetry.
- No automatic action on the bank or on ranks: the addon shows, proposes and records; withdrawals, deposits, invitations and promotions remain the player's actions in the game.
- No data shared outside one's own guild, except the parts of the public profile that the officers turn on, only on request and only by whisper (M20, [ADR 0035](../adr/0035-public-guild-profile-only-on-request-only-by-whisper.md)); never a public channel and never a guild catalogue.

## 4. Scope by version

### First part: M1–M6 (from `v0.1.0` to `v0.6.0`)

| Area | Content | Milestone |
|---|---|---|
| Accord tab | tab in the Guild window, panel with navigation, standalone window, `/accord` | M1 |
| Extended roster | sortable and filterable table: name, level, class, rank, zone, last online, profession 1 and 2, likes, social index, contacts | M2 |
| Alts | characters of the same account on the realm, main chosen by the player | M2 |
| Contacts | BattleTag and Discord always shared, one-click copy, native BattleTag friend request | M2 |
| Professions | click on a member's profession → list of their recipes; "who can craft X" search; crafting request | M3 |
| Reputation | likes from account to account, irrevocable and anonymous; social index; map of the groups; suggested companions | M4 |
| Bank | snapshot per tab, search, logs, donations, withdrawal/deposit/donation requests with officer approval | M5 |
| Release | settings, English and Italian, package, wiki (also in Italian until 2026-12-01, English only afterwards: ADR 0015), the look of Finland Dragon Credit Points, the About page with the credits | M6 |

### Second part: M7–M25 (from `v0.7.0` to `v0.25.0`, then `v1.0.0`)

| Area | Content | Milestone |
|---|---|---|
| Trust in the data | source and age of every datum, alts' guild outside the guild, demo mode, personal backup, "what I share" panel, defences against misbehaving peers | M7 |
| Officer tools | roster history, inactivity per account, guided cleanup without automatic actions, queue of manual actions, extended notes, export | M8 |
| Action Center | one inbox for what is waiting for the player, notice history, quiet hours, summary at login; guild-only group finder (dungeon, raid, quest, help) with roles and invitations; table of the addons used by members with counts ([SPEC-13](SPEC-13-action-center-notices.md)) | M9 |
| Calendar and raids | season roster of the guild (MS1, MS2, OS, note) from Accord or from FDCP, one source per datum; sign-ups on the game calendar; Raid-Helper events from Discord pasted in the game; bench and composition, availability, gatherings; raid and loot addons recognised; no attendance ([SPEC-14](SPEC-14-calendar-raids-season.md)) | M10 |
| Loot and handbook | guild handbook pages that officers can edit (info, rules, FAQ, raid, roster, loot); loot is described with its addon, recognised on the guild's clients, and FDCP is read from its public API; no loot engine ([SPEC-15](SPEC-15-guild-handbook-loot.md)) | M11 |
| Recruitment | recruitment text from the season's gaps, trials, welcome, mentors ([SPEC-16](SPEC-16-recruitment-trials-mentors.md)) | M12 |
| Economy | crafting orders with states, materials, shopping list with owned/needed, wish list, buy/sell board with double manual confirmation, guild goals; the addon never moves gold or items ([SPEC-17](SPEC-17-guild-economy.md)) | M13 |
| Board and polls | announcements, MOTD history, polls with one vote per account through the notary, likes with a reason that only the recipient reads ([SPEC-18](SPEC-18-board-polls-kudos.md)) | M14 |
| Community | rare sightings with only the zone and the time, guild history, bingo and bounties, quizzes in whisper, Secret Santa with a single draw, guild builds copied with an Accord code; everything optional, no gambling, no talents applied ([SPEC-19](SPEC-19-community.md)) | M15 |
| Guild quests | the active quests in the logs of all the guild's characters, online and offline, one row per quest with the ideal level; who has it, with Whisper and Invite (owner, 2026-11-26; [SPEC-20](SPEC-20-guild-quests.md)) | M16 |
| Professions assistant | a 1–300 path calculated by Accord with open data, materials as owned/needed (bags, bank, alts, mail; guild bank apart), a small window with Create; gathering and skill from Forever; no links to external sites (owner, 2026-11-27; [SPEC-21](SPEC-21-professions-assistant.md)) | M17 |
| Guild group finder | as simple as the game's *Looking For Group*: a tab split in two, the active groups on the left and *Create group* (or one's own group with the requests) on the right; automatic size (5, 10, 20, 40 or Flex) with role templates; request with a role and a message, leader's answer with a message, notices both ways; no level per role and no recommended class (owner, 2026-11-30; [SPEC-22](SPEC-22-group-finder.md)) | M18 |
| Personal | all the characters of the WoW account in one destination, on every realm and faction: gold, levels, professions, bags, banks, mail, cooldowns, lockouts and resets, reputations, currencies and quests, with the age of every datum; item tooltips with who holds them; everything only on this computer, except the item level, which is always shared (owner, 2026-11-28; [SPEC-23](SPEC-23-personal.md)) | M19 |
| Personal extra | the guildmates the account's characters have played with and their graph, a private blacklist with a mandatory reason and its warnings, gold and time played over the weeks, a diary per character, a to-do list with reminders; everything only on this computer (owner, 2026-12-01; [SPEC-23 §2.6–§2.11](SPEC-23-personal.md)) | M19 extra (`v0.19.1`, before M20.6) |
| Guild discovery | for those without a guild: right-click a player to see the public profile of their guild, chosen by the officers, by whisper and only on request; *Discover* and *Discovered guilds* tabs; Guild Finder's announcement, editor and crests redone in Accord's style; no whisper to members from the profile (owner, 2026-11-30; [SPEC-25](SPEC-25-guild-discovery.md)) | M20 |
| Guild security | for officers, an alt and spy detector: a passive analysis of sessions, levels per hour online, zones, time in group and accounts, number of guild chat messages (never the text), alternation with a member, presence during raids; a 0–100 score with a green/yellow/red light and the facts in a tooltip; manual labels; only compact aggregates; it observes and suggests, never acts (owner, 2026-12-01; [roadmap](../roadmap/M21-guild-security.md), [SPEC-26](SPEC-26-guild-security.md), [ADR 0037](../adr/0037-guild-security-officers-observe-compact-aggregates-never-chat-text.md)) | M21 |
| Applications | one application with one message per player and guild, delivered to an online officer; the officers' table with *Whisper*, *Invite* and a ready-made answer (owner, 2026-11-30; [roadmap](../roadmap/M22-guild-applications.md)) | M22 |
| Languages | the interface in 25 languages, English as the base; the game's language or a choice in Settings (owner, 2026-11-30 for the first nine, 2026-12-09 for the 16 more; [M23](../roadmap/M23-languages.md), [M34](../roadmap/M34-25-languages.md)) | M23, M34 |

Every milestone releases `v0.<milestone>.0`; fixes raise the last number; `v1.0.0` arrives when all the milestones are finished ([ADR 0020](../adr/0020-one-version-per-milestone.md)). Unplanned ideas and what stays out: [docs/roadmap/V2-backlog.md](../roadmap/V2-backlog.md).

## 5. Roles

The role is derived from the client and updated at every `PLAYER_GUILD_UPDATE`, `GUILD_ROSTER_UPDATE` and `GUILD_RANKS_UPDATE`.

| Role | How it is recognised | What it adds |
|---|---|---|
| Member | `IsInGuild()` | all the read views, likes, bank requests, crafting requests |
| Officer | `C_GuildInfo.IsGuildOfficer()` | likes notary, approval of bank requests, snapshot of restricted tabs, social index of the whole guild, officer tools (M8, [SPEC-12](SPEC-12-officer-tools.md)) |
| GM | `IsGuildLeader()` | like the officer, plus creation of the guild secret if no officer has it yet |

Without a guild the tab does not appear; `/accord` says "You are not in a guild".

## 6. Decision log

| # | Decision | Source |
|---|---|---|
| D1 | Likes **from account to account**: one like per account towards each other account; the total is shown on all the recipient's characters; never to oneself or to one's own alts | owner, 2026-11-18 |
| D2 | **Anonymous** likes: only the total is shown | owner, 2026-11-18 |
| D3 | List of alts, BattleTag and Discord **always shared** with the guild (no option to turn them off) | owner, 2026-11-18 |
| D4 | Milestone order: roster → professions → reputation → bank | owner, 2026-11-18 |
| D5 | Name **Azeroth Accord**, repository `azeroth-accord`, GPL-3.0 licence | owner, 2026-11-18 |
| D6 | Recording of group play on **from M2**, even though the social index is seen from M4, so that the history exists when the view arrives | proposal, approved with the plan |
| D7 | Proposed technical names: folder `AzerothAccord`, prefix `AzAccord`, commands `/accord` and `/acc` | proposal, to be confirmed (Q1 in [SPEC-10](SPEC-10-risks-open-questions.md)) |
