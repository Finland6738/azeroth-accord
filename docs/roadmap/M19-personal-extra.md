# M19 extra — Personal: play partners, blacklist, gold, time and diary

**Goal:** more pages in **Personal**, all about the player's own account and all kept on this computer:
- who the player's characters played with, with the graph;
- a private blacklist;
- gold and time played over the weeks;
- a diary of each character;
- a personal to-do list with reminders about the characters.

The owner asked for the side menu of *Progress*, the play partners with their graph and the blacklist with a required reason on 2026-12-01. They then asked to write the other proposals of that day into the roadmap too. The menu of *Progress* is already done (PR #342); the rest is planned here.

**When:** after M20.5 and **before M20.6** (the owner's order of 2026-12-01): the Personal extra and its release `v0.19.1` come first, then the work goes back to [M20.6](M20-guild-discovery.md) and `v0.20.0`, then M21. Released as `v0.19.1`, like the Builds extra of M18 ([ADR 0020](../adr/0020-one-version-per-milestone.md)). `v0.19.1` already contains the code of M20.1–M20.5 with the switch `discovery` off, so none of guild discovery shows in it.

## Rules for every step

- **Nothing here is sent.** Every page reads what Accord already has or what the game gives to the character logged in. Each page keeps its data in the personal file (`AzerothAccordPersonal`, [SPEC-23](../specs/SPEC-23-personal.md)), per account.
- **Own code only**, as M19 ([never through other addons](../specs/SPEC-19-community.md), COM-09).
- **Interface:**
  - every page is a page of Personal, with a `Widgets.SideMenu` where it has modes, like the Bank and *Progress*;
  - tables follow ui-style §9.9, and name columns follow the rule of 2026-12-01;
  - icons follow [ui-icons](../specs/ui-icons.md), with a new row there for each new icon;
  - strings are in English and Italian, and the wiki is updated in English.
- Each step updates SPEC-23, the CHANGELOG and the wiki page *Personal*.

## Owner's choices (SPEC-10 Q170–Q172, confirmed 2026-12-01)

1. **Blacklist alerts** (Q170): on, as notices of their own kind (*Settings → Notices* can turn them off), not a separate switch ([ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)).
2. **Blacklist scope** (Q171): one list for the whole account, not one per character.
3. **Play partners** (Q172): only guildmates, from the time-played-together data the guild already collects. Strangers met in groups are left out, because Accord does not record them.

## M19.8 — Specification
- Branch: `step/m19-8-spec`
- Scope: a new part of SPEC-23 (in Italian) for each page below, saying:
  - what it reads and when;
  - where it is kept and for how long;
  - what is never sent;
  - Q170–Q172.
- Done when:
  - [x] SPEC-23 has the new pages, and the ADR index and SPEC-10 are up to date (SPEC-23 §2.6–§2.11, [ADR 0036](../adr/0036-personal-extra-blacklist-and-histories-stay-on-this-computer.md), SPEC-10 Q181–Q192 and R50–R51, all applied as proposed).

## M19.9 — Play partners
- Branch: `step/m19-9-partners`
- Scope:
  - a page *Played with*, which reads the own row of the time-played-together graph (`Data/Social.lua`, `coplay`). It shows only the player's account, for every character:
    - one row per guildmate: hours together, days, last time, their main;
    - sortable, with a search;
  - the graph with the player at the centre: the guildmates around, the line as thick as the time together, a click opens their member card. It is built from the code of the group map, not copied from another addon;
  - the other statistics the addon already shows for the guild, for this account only: likes given and received, kudos, the time of day the characters play.
- Done when:
  - [x] Two characters of the account with different partners show one list and one graph that add them up; nothing new is sent (traffic test). (`Tests/test_partners.lua`; SPEC-10 Q193–Q194, applied as proposed.)

## M19.10 — Blacklist
- Branch: `step/m19-10-blacklist`
- Scope:
  - a page *Blacklist*: name and realm, a **required reason** (up to 120 bytes) and the date;
  - add from:
    - the page;
    - the right-click menu of a player (`Menu.ModifyMenu`, [verify] as in M20);
    - the member card;
  - edit and remove;
  - a notice (Q170) when someone on the list:
    - joins the player's group;
    - whispers the player;
    - answers one of the player's groups in the group finder;
    - shows in the guild roster.
  - Kept in the personal file only, never sent, never shown to anyone else; the game's ignore list is not touched.
- Done when:
  - [x] Adding without a reason is refused; a whisper from a listed name gives one notice; the list is in no message and no backup sent to the guild. (`Tests/test_blacklist.lua`; SPEC-10 Q195–Q197, applied as proposed.)

## M19.11 — Gold over time
- Branch: `step/m19-11-gold`
- Scope:
  - one value of each character's gold per day, from the registry of M19.1;
  - a chart of the account's gold by week and by month, with the total and each character;
  - kept a year.
- Done when:
  - [x] Three days of gold for two characters draw one line each and the total; a day with no login keeps the last value. (`Tests/test_gold_history.lua`; SPEC-10 Q198, applied as proposed.)

## M19.12 — Time played
- Branch: `step/m19-12-played`
- Scope:
  - each character's time played, read at login without printing in the chat ([verify]: `RequestTimePlayed` and `TIME_PLAYED_MSG`, the chat line hidden);
  - hours per character and per week, the total of the account.
- Done when:
  - [x] The time played of two characters adds up per week, and the request prints nothing in the chat. (`Tests/test_played.lua`; SPEC-10 Q199, applied as proposed.)

## M19.13 — Character diary
- Branch: `step/m19-13-diary`
- Scope: a time line per character, from what the addon already reads:
  - levels reached;
  - the first kill of each raid boss;
  - epic items received;
  - a profession at its maximum;
  - reputations reaching Exalted.

  Filters by kind, and the age of each entry.
- Done when:
  - [x] A level and an epic item read by two different modules show in one diary, in order. (`Tests/test_diary.lua`; SPEC-10 Q200, applied as proposed.)

## M19.14 — To-do and reminders
- Branch: `step/m19-14-todo`
- Scope:
  - a personal to-do list with ticks, for one character or the whole account, with an optional date;
  - reminders built from the registry:
    - bags almost full;
    - a character not logged in for 30 days;
    - mail about to expire;
    - a lockout about to reset;
  - each reminder is a notice of its own kind.
- Done when:
  - [x] A task ticked on one character shows ticked on another; a character with full bags gives one reminder. (`Tests/test_todo.lua`; SPEC-10 Q201, applied as proposed.)

## M19.15 — In-game check and `v0.19.1`
- Branch: `step/m19-15-release`
- Scope:
  - a checklist in `docs/checklists/M19-extra.md`;
  - the wiki and both READMEs up to date.
- Done when:
  - [x] The checklist exists ([docs/checklists/M19-extra.md](../checklists/M19-extra.md)) and the release is prepared (changelog promoted, version lines in the READMEs, the wiki and the roadmap); the coordinator tags `v0.19.1` after the pull request is on `main`.
  - *Switches:* every page of the extra is behind the switch `personal`, which has been on since M19.7; nothing had to be switched on. The switch `discovery` (M20.1–M20.5 code in this release) stays off.
  - *Released (2026-12-01):* `v0.19.1` is tagged before the in-game checks, under the owner's standing approval for milestone tags (ADR 0020 update of 2026-11-25). The test files of each step passed; the full suite and CI were not run (ADR 0012 point 9). Nothing was checked in the real client.
