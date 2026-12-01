# M19 — Personal: all my characters in one place

**Goal:** a **Personal** destination in the navigation rail where a player sees and manages all the characters of their WoW account, on every realm, Alliance and Horde, in the guild or not. It shows what each one owns, knows and still has to do, without logging in on each of them again. Accord collects it in the background while each character plays, and never needs its window open for that.

The owner asked for it on 2026-11-28, after an analysis of Altoholic, DataStore, BagSync, TradeSkillMaster and SavedInstances. Those addons are **inspiration only**: Accord copies none of their code or data and never reads them (they are "all rights reserved", and Accord never goes through other addons, [SPEC-19](../specs/SPEC-19-community.md) COM-09). M19 comes **after M18**, so it ships as `v0.19.0`; `v1.0.0` comes after M23 (owner, 2026-11-30; renumbered 2026-12-01) ([ADR 0020](../adr/0020-one-version-per-milestone.md)).

## Owner's decisions (2026-11-28)

1. **A Personal section.** Everything about the player's own characters goes in one new destination, **Personal**: a 9th destination of the rail ([ui-style §9.11](../specs/ui-style.md)). Everything in it is kept on this computer and never sent, except the item level (point 2).
2. **Item level, always shared.** Each character's average item level goes with its own `accounts` record, always on, for the member card, the season composition (M10) and the group finder (M18). A guildmate's **full equipment** is sent only on request and only after the other player accepts.
3. **One WoW account.** A player rarely has two WoW accounts, so characters stay grouped per account as the guild roster already does (mutual listing, `main:` / `alt:` notes). There is no code to link a second account.
4. **After M18**, two fixes included in M19.1:
   - the bank read again on close and when a bank tab changes without `BAG_UPDATE`;
   - nothing relies on `GetPlayerInfoByGUID` giving the surname.

**What the game allows.** An addon only sees the character that is logged in. So each character must log in once with Accord on, and visit its bank, mailbox and profession windows once, for those parts. Every value shows its age ("bank seen 3 days ago", "never read") so the player knows which character to log in.

**Exit criterion:** in game, on a character that never opened Accord:
- the Personal page lists every character of the account, with gold, level, professions and the age of each part;
- an item tooltip shows how many each character holds, and where;
- a raid lockout of another character shows its reset time.

## M19.1 — Specification, character registry and fixes
- Branch: `step/m19-1-spec`
- Scope:
  - write a new spec ("Personale"), in Italian, with:
    - the destination and its pages;
    - what is read, when and from which events;
    - the age of each part;
    - what is never sent;
    - the item-level field;
    - the SPEC-10 questions still open;
  - a **character registry** (`Data/Characters.lua`, own code):
    - one list of the account's characters, keyed by GUID, with realm, faction, class, race, level, guild or none, last seen;
    - each Personal module keeps its part per GUID with its own timestamp, and registers what it reads and shows;
    - clean-up of broken entries, and deleting or hiding a character, a guild or a realm;
    - personal data apart from the guild data, possibly in a SavedVariables file of its own;
  - the two fixes of point 4, and ui-style §9.11 for the 9th destination.
- Done when:
  - [x] The spec is linked from the spec index; a headless-login test fills the registry for two characters of two factions without any view.

## M19.2 — My characters
- Branch: `step/m19-2-characters`
- Scope:
  - one row per character: level, class, faction, realm, guild, gold, bag slots free, profession levels and the recipes read, rested state, last seen;
  - the account's total gold;
  - sortable columns (ui-style §9.9).
- Done when:
  - [x] A character of the other faction and one outside the guild are listed with their gold, and the total adds them up (`Tests/test_my_characters.lua`; the page opens, like the whole panel, from a character in a guild).

## M19.3 — Search and item tooltips
- Branch: `step/m19-3-search`
- Scope:
  - a search over the bags, banks and mail of every character and over the guild bank snapshot (M5);
  - item tooltips with how many each character holds and where;
  - "Shopping list: N more needed" for a missing material (M13.4).
- Done when:
  - [x] An item held by two characters shows both in its tooltip with their places; the search finds it on the guild bank too.

## M19.4 — Cooldowns, mail and lockouts
- Branch: `step/m19-4-timers`
- Scope:
  - **profession cooldowns** per character, with one Action Center notice when one is ready;
  - **mail** about to return or be deleted;
  - **saved instances** per character, with the bosses killed (`GetSavedInstanceInfo`, `GetSavedInstanceEncounterInfo`, `RequestRaidInfo`);
  - the time to the daily and weekly **resets** (`GetQuestResetTime`, `C_DateAndTime.GetSecondsUntilWeeklyReset`).
- Done when:
  - [x] A lockout of a character not logged in shows its bosses and its reset; a cooldown that ends sends one notice.

## M19.5 — Reputations, currencies and quests
- Branch: `step/m19-5-progress`
- Scope:
  - a grid of reputations per character (`C_Reputation`);
  - currencies per character (`C_CurrencyInfo`);
  - each character's quest log, from the guild quests of M16 for the characters in the guild and from the same reading for the others.
- Done when:
  - [x] Two characters' standing with one faction shows side by side; a currency of each is listed with its total (`Tests/test_progress.lua`).

## M19.6 — Item level and equipment
- Branch: `step/m19-6-gear`
- Scope:
  - the average item level in the own `accounts` record, always on, read a few seconds after login (equipment links are not ready at login);
  - shown on the member card and the roster, and used by M10 and M18;
  - a guildmate's full equipment on request, only after the other player accepts;
  - *What I share* lists the item level.
- Done when:
  - [x] Another client sees the item level without asking; the equipment comes only after the accept.

## M19.7 — In-game check and `v0.19.0`
- Branch: `step/m19-7-release`
- Scope:
  - `docs/checklists/M19.md`;
  - the switch of M19 turned on;
  - the wiki and both READMEs up to date.
- Done when:
  - [x] The checklist exists ([docs/checklists/M19.md](../checklists/M19.md); the switch `personal` is on since M19.7).
  - [ ] The in-game checks pass and the owner tags `v0.19.0`.
  - *Released (2026-12-01):* `v0.19.0` was tagged before the in-game checks, under the owner's standing approval for milestone tags (ADR 0020 update of 2026-11-25). The test files the switch touches and the traffic simulator passed (M19.7, PR #327); the full suite and CI were not run (ADR 0012 point 9). `v1.0.0` comes after M23.
