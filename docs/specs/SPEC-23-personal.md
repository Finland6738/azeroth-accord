# SPEC-23: Personal

Specification of milestone M19 ([roadmap](../roadmap/M19-personal.md)): a **Personal** destination in the navigation bar where the player sees and manages **all the characters of their WoW account**, on every realm, Alliance and Horde, in the guild or not: what they own, what they can do and what they still have to do, without logging in with each one. Accord gathers it in the background while each character plays, and for this reason it never needs its window to be open.

**The owner's decisions of 2026-11-28** (after the analysis of Altoholic, DataStore, BagSync, TradeSkillMaster and SavedInstances):

1. **A Personal section**, the ninth destination of the bar ([ui-style §9.11](ui-style.md#911-navigation-two-levels-owner-2026-11-27)). Everything it contains stays on this computer and is never sent, except the item level (point 2).
2. **The item level, always shared.** The average item level of every character goes in its `accounts` record, always on, for the member card, the season composition (M10) and the group finder (M18). The **full equipment** of a companion is sent only on request and only after the other accepts.
3. **One WoW account only.** The characters stay grouped by account as the roster already does (reciprocal list, `main:` / `alt:` notes). There is no code to link a second account.
4. **After M18**, with two corrections inside M19.1: the bank re-read at closing and when a bank tab changes without `BAG_UPDATE`; nothing relies on the surname from `GetPlayerInfoByGUID`.

Those addons are **only inspiration**: Accord copies no code or data from them and never reads them (they are "all rights reserved", and Accord never goes through other addons, [SPEC-19](SPEC-19-community.md) COM-09). M19 comes out as `v0.19.0`; `v1.0.0` comes after M23 ([ADR 0020](../adr/0020-one-version-per-milestone.md), update of 2026-11-30). The architecture decision is in [ADR 0032](../adr/0032-personal-section-own-file-never-sent-except-item-level.md).

**Exit criterion** (M19.7, in the game), on a character that has never opened Accord:

- the Personal page lists every character of the account, with gold, level, professions and the age of every part;
- the tooltip of an item says how many each character holds, and where;
- a raid lockout of another character shows the time of its reset.

**The M19 extra** ([roadmap](../roadmap/M19-personal-extra.md), M19.8–M19.15, owner 2026-12-01): six more pages, all on the player's account and all only on this computer: **Played with** (the guild companions with whom their characters have played, with the graph), **Blacklist** (a private blacklist with a mandatory reason and its notices), **Over time** (gold and time played over the weeks), **Diary** (the diary of every character) and **To-do** (a list of things to do with reminders). The choices confirmed by the owner: the blacklist notices are on, as notices of a type of their own (Q170); one blacklist for the whole account (Q171); the companions only from the guild, from the time played together that the guild already gathers (Q172). The specification is in §2.6–§2.11 (M19.8), the decision in [ADR 0036](../adr/0036-personal-extra-blacklist-and-histories-stay-on-this-computer.md). The extra comes out as `v0.19.1` (before M20.6, owner's order of 2026-12-01).

Code names, fields and interface texts in English (with the Italian translation in `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). **M19.1** writes this specification, the **character registry** (`Data/Characters.lua`, §3) behind the `personal` switch off, and the two corrections of point 4 (§3.4), which apply at once. **Delivery:** M19.2–M19.6 wrote the pages, the tooltip and the item level behind the switch; **M19.7 switches it on** (2026-12-01) and writes the list of in-game checks, [docs/checklists/M19.md](../checklists/M19.md); it comes out with `v0.19.0`. Of the extra, **M19.9** wrote *Played with* (§2.6) and **M19.10** the *Blacklist* (§2.7), **M19.11** the gold over time (§2.8).

## 1. Principles

| # | Rule | What it means here |
|---|---|---|
| PER-01 | **Only on this computer** | Nothing of the section enters a record, a summary, a message, the personal backup (M7.5) or an export. The exceptions are the `il` field of the `accounts` record (§6), the profession cooldowns of the characters in the guild **only if the player turned on** *Show my cooldowns when guildmates order* on the Timers page (the set `cdown`, [SPEC-17 §3.9](SPEC-17-guild-economy.md#39-the-crafters-cooldowns-issue-522-review-i-27-adr-0052), #522, [ADR 0052](../adr/0052-profession-cooldowns-shared-only-when-the-crafter-chooses.md)), the equipment sent on accepted request (§6.2) and, only in the text of the personal backup that the player copies, the to-dos and the blacklist (#523, [SPEC-11 §4.2](SPEC-11-data-trust.md#42-content)). |
| PER-02 | **No window** | Every part is read from game events while the character plays; no reading waits for the Accord window to open. The parts that the game gives only with one of its own windows open (bank, mail, professions) are read when the player opens **the game's own**. |
| PER-03 | **Every part has its age** | Every part of every character carries the time of its last reading (a reading equal to the previous one renews only the time, without `CHARACTERS_CHANGED`: PER-01 of the revision of 2026-12-02); the view writes "bank seen 3 days ago" or "never read", so the player knows which character to log in with (§5). |
| PER-04 | **By GUID, never by name** | The key is the GUID: a name changes, and on Forever `GetPlayerInfoByGUID` gives the name without the surname (§3.2). |
| PER-05 | **No other addon** | Accord does not read DataStore, Altoholic, BagSync, TSM, SavedInstances or their files; it copies no code or tables from them. |
| PER-06 | **One WoW account** | The section shows the characters of this WoW account's file (the account SavedVariables are already per WoW account). The grouping with the guild stays that of the roster ([SPEC-05](SPEC-05-roster-alts-contacts.md)). |
| PER-07 | **Nothing is moved** | Accord never moves gold or items, sends no mail and does not use the bank (like [SPEC-17](SPEC-17-guild-economy.md) ECO-01). |
| PER-08 | **The demo touches nothing** | In demo mode the section neither reads nor writes; from M19.2 it shows invented characters. |

## 2. The destination and its pages

**Personal** (`Personal`) is the **ninth destination** of the bar (Material Symbols icon `person`, proposal: [SPEC-10](SPEC-10-risks-open-questions.md) Q105), between Community and Officers (from M19.2 just before Officers, after the Build destination of the M18 extra). A member therefore sees 9 icons plus the Settings. The destination appears with its first page (M19.2) and only with the switch on (from M19.7). The page tabs have the icons `person`, `inventory_2`, `schedule`, `trending_up` and, from M19.9, `hub` for *Played with*, from M19.10 `block` for *Blacklist*, from M19.11 `show_chart` for *Over time*, from M19.13 `history` for *Diary* (`Shell.PAGE_ICONS`; *Search* does not use `search`, which in the atlas has no filled variant), and the pages come before Officers also in the list of views (`order` 75–78; Q140; the pages of the extra have `order` between 78 and 80, *Over time* 78.1, *Diary* 78.2, *Played with* 78.3, *Blacklist* 78.5, so *To-do* can sit before it).

| Page | Step | Content |
|---|---|---|
| **My characters** (*I miei personaggi*) | M19.2 | one row per character: level, class, faction, realm, guild, gold, free bag slots, profession levels and recipes read, rest, last login; the account's total gold; sortable columns ([ui-style §9.9](ui-style.md#99-always-sortable-tables-owner-2026-11-27)); a click selects the row and shows *Hide* (or *Show*) and *Delete* (the second click confirms; never the connected character), and the *Show hidden* chip in the toolbar (§2.1) |
| **Search** (*Cerca*) | M19.3 | search in the bags, banks and mail of every character and in the photo of the guild bank (M5) (§2.2) |
| **Timers** (*Tempi*) | M19.4 | profession cooldowns, mail about to return or vanish, saved instances with the bosses killed, time to the daily and weekly resets |
| **Progress** (*Progressi*) | M19.5 | grid of reputations per character, currencies, quest diary |
| **Over time** (*Nel tempo*) | M19.11, M19.12 | two modes in the side menu: *Gold*, the account's gold per week and per month (§2.8), and *Time played*, the time played per character and per week (§2.9) |
| **Diary** (*Diario*) | M19.13 | the diary of every character: levels, first raid bosses, epic items, professions at maximum, Exalted reputations (§2.10) |
| **Played with** (*Giocato con*) | M19.9 | the guild companions of the account's characters: list, graph with the player at the centre, statistics (§2.6) |
| **To-do** (*Da fare*) | M19.14 | two modes: *Tasks*, the to-do list with ticks, and *Reminders*, the registry's reminders (§2.11) |
| **Blacklist** (*Lista nera*) | M19.10 | the private blacklist: name, mandatory reason, date; the notices (§2.7) |

The order of the pages of the extra, their names and their icons are a proposal ([SPEC-10](SPEC-10-risks-open-questions.md) Q181): **nine pages** in all, in the order of the table; every step adds its page with the icon and its row in [ui-icons](ui-icons.md).

### 2.1 The My characters page (M19.2)

View `characters` (`UI/MyCharacters.lua`), data from `Data/MyCharacters.lua`.

| Column | What | Sorts by |
|---|---|---|
| *Character* | the name in the class colour, "(you)" for the connected character, "(hidden)" for a hidden one | name |
| *Level* | `level` of the entry | level |
| *iLvl* | the average item level of what the character wears, read **on this computer** by the character itself (the `il` part, §6.3, #504), with its age in the age colour; *Never read* until the character has logged in with this version; never the guild's value | level |
| *Faction* | Alliance or Horde; "?" for a seeded entry | faction |
| *Realm* | `realm`; without realms the column is not there (M41.1) | realm |
| *Guild* | the name from the guild key; *No guild* for `""`; "?" until it is known | name (without guild at the bottom) |
| *Gold* | the `money` part like the bank (`12g 34s 56c`) | copper |
| *Bags* | the `slots` part: free slots / all, bags 0–5 | free slots |
| *Bank* | free slots / all slots of the character's own bank (not the account bank), kept with the `bank` part by `Data/Inventory.lua` (`bankFree`, `bankSlots`, read with `bankAt`) and shown with the age colour of §5; **never read says *Never read*, never 0** (#514) | free slots |
| *Mail* | the age of the last reading of the mailbox (`mailAt`): "3 days ago", *Never read* until the mailbox was opened with that character (#514) | time |
| *Professions* | the `profs` part ("Alchemy 250 (84) · Herbalism 300"): in parentheses the recipes read (`recipes` part) | level of the first |
| *Rested* | the `rest` part in % of a level; "~" when it is an estimate; "(inn)" if it was resting; *Max level* at the maximum level | % |
| *Last seen* | `seen`; *Logged in* for the connected character | time |

- Above the table: **the total gold** of the rows shown ("Total: 1234g 5s · 4 characters", plus "gold never read for N" when some have no gold). A hidden character does not count, until *Show hidden* shows it.
- **The age** (§5): a cell whose part is more than 7 days old has the warning colour, one never read says *Never read* in the secondary colour; the row's tooltip gives the race and the class, then every part recorded with its age ("Bank: never read. Open the bank with this character.") and the recipes of every profession with theirs.
- **The estimated rest**: for a character that is not connected the percentage read plus the time passed since, at 5 % of a level every 8 hours if it was resting (inn or city) and at a quarter of that rate otherwise, at most 150 % [to verify on Forever]; from an hour after the reading it is marked "~".
- The bar's search filters by name, guild and realm. The **panel** opens, as always, only from a character in a guild (`Shell:OpenView`): the characters outside the guild are seen from a character in the guild (for players without a guild: M20).
- In demo mode the page shows four invented characters (two factions, one without a guild, one with the gold read 40 days ago) without *Hide* or *Delete* (PER-08).

Outside the destination: the **item tooltip** (M19.3, §2.3) and the **item level** on the member card and in the roster (M19.6). *What I share* lists the item level (M19.6).

### 2.2 The Search page (M19.3)

View `search` (`UI/ItemSearch.lua`), data from `Data/ItemSearch.lua`, which reads only what `Data/Inventory.lua` keeps in the personal file (§3.1) and the photo of the guild bank of M5 (`BankRequests:BankItems`): nothing from the game, no window to open (PER-02).

- **The bar's search box** looks for a part of the name (case-insensitive), the item number or its link; without text the page says what to write and lists nothing; at most 200 rows, then "N more not shown" (Q129).
- **One row per item**: *Item* (icon and name), *Total* (characters and the account bank), *Where* ("Aria 27 · Grom 5 · +2", the characters by quantity, then the account bank), *Guild bank* (how many the photo shows). Every column sorts. The row's tooltip is the items' one (§2.3).
- Every realm and faction; **never a hidden character** (§3.6); the guild bank also finds an item that no character holds.
- An item whose name the client has not yet loaded is asked of the game (`C_Item.RequestLoadItemDataByID`) and the page retries after 1 s ("N item names still loading"), at most 5 times for the same text: an item that the client never loads (removed from the game, left in the saved inventory of an alt) does not make the search repeat every second (PER-04 of the revision of 2026-12-02).

### 2.3 The item tooltip (M19.3)

Every game tooltip that shows an item receives, after the game's lines, those of Accord (`Compat.Tooltip.OnItem`: `TooltipDataProcessor.AddTooltipPostCall` for the item type if the client has it, otherwise the `OnTooltipSetItem` script of `GameTooltip`, `ItemRefTooltip` and the comparison tooltips [to verify which on Forever]). Only with the `personal` switch on (Q128):

| Line | Example |
|---|---|
| a character that holds it (name in the class colour), the connected one first, then by quantity | `Aria` — `27 (Bags 20, Bank 7)`; `Grom` — `5 (Bags 3, Mail 2) · 3 days ago` (the age of the oldest reading among the parts that hold it, after a day, §5) |
| beyond 8 characters | `+3 more characters` |
| the account bank | `Account bank` — `40` |
| the total, with at least two rows | `Total` — `72` (characters and the account bank) |
| the guild bank, outside the total | `Guild bank` — `40 · 2 days ago` |
| a material missing from the shopping list (M13.4) | `Shopping list: 6 more needed` |

The lines are kept 10 s per item and are redone when the inventory, the registry, the shopping list or the bank photo change. No line for an item that nobody holds.

#### 2.3.1 Who in the guild crafts it and who wants it (#498)

After those lines the same hook adds, from `Data/ItemGuild.lua`, up to three short lines about the **guild** (not the account). Only what every member already sees; nothing is read that a member could not open on its page, and nothing is sent.

| Line | Source | Example |
|---|---|---|
| *Guild crafters* | the characters that know a recipe the materials cache says makes the item (`Reagents:Makers`, then `Crafters:Who`; PRO-04). The player's own characters are left out | `Bob, Cid, Dan +1` |
| *Guild wants it* | the live entries of the guild's wishlist for the item (`Wishlist:Wanting`, the page of SPEC-17 §4.2). The player's own wishes are left out | `Eve, Ann +2` |
| *Guild needs* | what the **Demand** page sums for the item (open orders' materials and open goals, SPEC-17 §4.1) | `40` |

- At most **3 names** per line, online first and then by name, then `+N`. A line without anyone is not drawn; an item nobody makes, wants or needs adds nothing. A recipe whose result the game has not given yet (the materials cache has no `out` for it) cannot say which item it makes: its crafters appear once the cache knows it.
- **Cache.** The answer is kept per item (at most 300 items) and dropped when the data it reads change (`RECIPES_UPDATED`, `ROSTER_UPDATED`, `REAGENTS_CHANGED`, `WISHLIST_CHANGED`, `DEMAND_CHANGED`, `GOALS_CHANGED`, `ACCOUNTS_UPDATED`, `GUILD_CHANGED`): a tooltip shown 1,000 times over the same item does **one** lookup (`Tests/test_item_guild.lua`).
- **Combat and instances.** In combat or inside an instance nothing is searched: a ready cache still answers, an item without one shows no line.
- **Taint.** Text is only added (`AddDoubleLine`) by a post call; no game function is replaced, no game table written, no protected function called; an item id the game gives as a secret value or not as a number skips the lines; a failing source leaves the tooltip as the game made it (`pcall`).
- No switch of its own (ADR 0031): the lines follow the data's switch (`econ`). It needs a guild.

### 2.4 The Timers page (M19.4)

View `timers` (`UI/Timers.lua`), data from `Data/Timers.lua`. Above the table, the **time to the resets**: "Daily reset in 5 h 20 min · Weekly reset in 3 d 4 h" (`C_DateAndTime.GetSecondsUntilDailyReset`, otherwise `GetQuestResetTime`; `C_DateAndTime.GetSecondsUntilWeeklyReset`), read when the page is drawn, never saved; *unknown* when the game does not say. Then one row for everything that expires, of every character that is not hidden (Q131):

| Column | What | Sorts by |
|---|---|---|
| *Character* | the name in the class colour, "(you)" for the connected character | name |
| *Kind* | *Cooldown*, *Lockout* or *Mail* | kind |
| *What* | the name of the recipe; the instance with the difficulty ("Molten Core (40 Player)"); *Mail returns or is deleted* | name |
| *Ends in* | the time left ("2 d 22 h", "5 h 20 min", "12 min"); *Ready* (`ok` colour) for a finished cooldown; mail with less than 2 days in the warning colour | time |
| *Detail* | "2/3 bosses" (plus "(extended)" for an extended lockout); "3 items" of the mail, with the incoming gold ("3 items · 2g"; only "2g" for a letter of money only, #453) | number |

- The **tooltip** of a lockout lists its bosses, "Lucifron: killed" / "Gehennas: not killed", with "Resets in …"; that of a cooldown "Ready in …" or "Ready to use"; that of mail "N items return to their sender or are deleted in … Open the mailbox with this character."; every tooltip ends with the age of the reading ("Read 3 days ago", §5).
- A **cooldown** stays in the character's list once seen (when finished it says *Ready*); a **lockout** disappears after its reset; **mail** appears when a message with items or gold (#453) returns to the sender or vanishes within **7 days** and disappears after its expiry.
- The bar's search filters by character, name and difficulty. The times update every 30 s while the page is open.
- In demo mode the page shows five invented rows (a ready cooldown, one running, two lockouts, the mail) and neither reads nor writes anything (PER-08).

**The notice of a finished cooldown** (Q132): the notification centre ([SPEC-13 §3](SPEC-13-action-center-notices.md)) receives **one notice** for every finished cooldown of a character that is not hidden, "Transmute: Arcanite is ready on Grom", *Personal* module (type `cooldown`, with its switch in the Settings), which opens the Timers page. The notification centre's periodic round (`check`) controls it, and once sent the cooldown's entry keeps the mark `w`: never twice for the same end, not even after `/reload`; a new cooldown (a different end by more than 2 minutes) removes the mark. **Without a guild** (#465, like Q186): the notice history is per guild, so the notice comes out as **a line in Accord's chat** (local), out of combat; a round of `Data/Timers.lua` every 60 s controls it, because the notification centre's `check` runs only in a guild. If the `cooldown` type is switched off in the Settings it does not come out and is not marked as sent.

### 2.5 The Progress page (M19.5)

View `progress` (`UI/Progress.lua`, icon `trending_up`), data from `Data/Progress.lua`. A side menu (`Widgets.SideMenu`, with the icons of `ProgressView.MODE_ICON`; until the correction of 2026-12-01 a segmented button above the table) chooses one of three **modes** (no third level of tabs, Q135):

| Mode | Rows | Columns |
|---|---|---|
| *Reputations* | one per faction seen by at least one character | *Faction*, then **one character per column, side by side**: the rank ("Honored") in the game's name (`FACTION_STANDING_LABELn`, otherwise Accord's), Hated–Unfriendly in the warning colour, Honored–Exalted in `ok`, "-" for a faction that the character does not know |
| *Currencies* | one per currency | *Currency*, one character per column with its quantity, *Total*: the sum of the characters of the page; a currency shared by the whole account counts once (Q136) |
| *Raids* (#517) | one per raid that any character of the account has been seen saved in (the client's own list, remembered in the `rs` list of the `saved` part, never a table written by hand), one character per column | *Raid*, then **one character per column**: *Saved 6/10* (a running lockout, warning colour), *Free* (`ok` colour) or *Not read* (secondary colour); *Never read* for a character without a `saved` part. See §2.5.1 |
| *Quests* | one per quest of every character's diary | *Character* (in the class colour), *Quest*, *Level*, *Zone*, *State* (*Failed*, *Ready to turn in*, *Daily*, *Elite*, "Group of 5") |

- In the grids **10 characters side by side per page** (`Progress.GRID_CHARS`): the connected one first, then the registry order. With more than ten, under the table are *Previous*, "11-20 of 34" and *Next* (issue #456, which answers Q135: before, the others were not seen). The chosen page applies to both grids, is remembered per account in the personal file (`progressPage`, §3.1) and, if a grid has fewer pages, the last is shown without changing the choice; the demo does not write it. **Only the page on screen** is computed: the lists of the other characters are not traversed. The *Total* of the currencies (Q136) and the search by name apply to the characters of the page, and the tooltip says so. Hidden characters are not there.
- The **tooltip** of a grid row has one line per character: "Grom: Friendly, 1500 of 6000, read 3 days ago" (how far into the rank), "(at war)", "Aria: 1250 (maximum 15000)", "not known"; for a currency the total and, if shared, that the total counts it once. That of a quest: character, zone, state, "From the guild's quest list" when it comes from the `quests` record (§4), and the age of the reading.
- Every column is sortable (a character's column by rank and reputation, or by quantity). The bar's search filters by faction, currency, header, quest or zone; a character's name keeps all rows.
- In demo mode the page shows three invented characters, three factions, two currencies and three quests, and neither reads nor writes anything (PER-08).

#### 2.5.1 The weekly raid grid (#517)

The fourth mode of *Progress*, *Raids* (icon `dragon`, "Raid, everywhere"), answers the question that *Timers* (a list of what *is* locked) cannot: **which of my characters are still free this week**. Data: `Timers:RaidGrid(page, size)` in `Data/Timers.lua` (the `saved` part of §4), which `Progress:Grid("raids")` returns in the shape of the other grids; the view is the grid of §2.5 with the same 10 characters a page, the same sorting and search (a raid's name; a character's name keeps every row). Why *Progress* and not *Timers*: the page already has the grid with one character per column, the pager and its remembered page; *Timers* is a flat list of rows.

- **Which raids**: the union, over the characters not hidden, of the raids in their `saved` list (`raid` true) and of their `rs` memory (`{ n, d }`, at most 40 per character, written at every reading from what the game listed, so the column stays after the lockout ended). A raid never seen saved by any character is not a row.
- **A cell** is *saved* (a lockout of that character that still runs: bosses killed of all, tooltip "resets in …", "(extended)"), *free* only if the character's `saved` part was **read after the last weekly reset** (`C_DateAndTime.GetSecondsUntilWeeklyReset` minus 7 days from now) and the raid was not in it, *stale* otherwise ("not read since the reset, last read 3 days ago"; also when the game does not say the reset time) or *never* (no part). "Free" is never said without that reading.
- Only the weekly reset is used: a raid with a shorter lockout is judged the same way (the cautious answer, Q329).
- Nothing new is read from the game, nothing is sent; the `rs` list is an optional field of the part (old files have none and the grid fills as the characters log in). The demo shows invented rows.

No third level ([ui-style §9.11](ui-style.md#911-navigation-two-levels-owner-2026-11-27)): the filters by realm, faction and guild are chips or a *Show* menu, not tabs.

### 2.6 The Played with page (M19.9)

View `partners` (`UI/Partners.lua`), data from `Data/Partners.lua`. It shows with whom **the characters of this account** have played, only the companions of the connected character's guild (Q172): Accord does not record the strangers met in groups, and this page does not begin to.

**What it reads.** The `coplay` records of the guild ([SPEC-03 §4](SPEC-03-data-model.md), `Data/CoPlay.lua`), which every client already has: minutes per pair of characters and per realm day, **what counts** of the observers' values ([SPEC-33](SPEC-33-minutes-that-count.md), since M37.2; like the social index, never the sum). It keeps only the pairs with **one character of this account** (the registry keys, §3.2) and **one of another account**; a pair between two characters of the account does not count. The characters on the other side become their account as the social index does (`Accounts:AccountKey`, [ADR 0006](../adr/0006-account-token-and-always-shared-character-list.md)), so a companion with three alts is one row.

**Beyond 90 days** (Q182). The `coplay` records last 90 days. Before they leave, the page keeps a compact sum of them in the personal file:

```
AzerothAccordPersonalDB.partners = {
  [guild key] = {
    upto = YYYYMMDD,                                    -- the last day already summed
    p = { [companion GUID] = { m, d, last,              -- minutes, days, last day together
                               n, c,                    -- name and class when summed (M19.9, Q193)
                               w = { [GUID of this account] = minutes } } },   -- for the With column (Q193)
  },
}
```

Every day older than **30 days** (`Partners.ROLL_AFTER`; it was 80 until the revision of 2026-12-02, PER-03: an absence of more than 10 days lost the days that left the records before being summed; with 30 an absence of up to 60 days loses nothing) and newer than `upto` is summed once only (then `upto` advances): so a day never counts twice, and the page sums this table and the days after `upto` still in the records. At most 500 companions per guild (the one with the oldest last day leaves). The sum is done at login (100 s later, `Partners.START_DELAY`), at most once a day, in steps like the social index (SOC-06): the reading of the records is a job of the executor ([SPEC-28 §8](SPEC-28-sync-v2.md), M38.4), in units of 40 records; it waits for the end of a fight. The details that the specification did not say (the days of the sum per character, the guilds of before per character, the late day, the hidden characters) are in Q193.

**The list** (mode *Partners*, key `guildmates`, icon `list`; Q194): one row per account of companions, sortable ([ui-style §9.9](ui-style.md#99-always-sortable-tables-owner-2026-11-27)), with the bar's search:

| Column | What | Sorts by |
|---|---|---|
| *Guildmate* | the account's main (name in the class colour; the names column follows the rule of 2026-12-01) | name |
| *Hours* | the hours together, the sum of all the characters of the two sides | minutes |
| *Days* | the days with at least one minute together | days |
| *Last time* | the last day together ("3 days ago") | day |
| *With* | which characters of this account have played with them ("Aria · Grom") | the first |

A row's tooltip gives the companion's characters with their hours and, for every character of this account, its own. A click opens the main's member card, above the roster as from Reputation, only for the current guild (Q194). The search filters by the companion's name or by a character of this account; under the table, how many companions.

**The graph** (mode *Graph*, icon `hub`): the player at the centre (a single node for the account), the companions around, the line thicker the more time together, the node's radius as in the group map. It is built **from the group map code** (`Data/GroupMap.lua`, `UI/GroupMap.lua`: the same forces, the same deterministic layout, `CreateLine` for the lines), with the player's node fixed at the centre (`g.pinned` of `Data/GroupMap.lua`, which the separation of the points never moves) and a length per line (`distance`: shorter with more time together); the canvas is that of the group map made reusable (`UI/GroupMap.lua`, `Graph` and `View.NewGraph`). **Only the lines between the player and the companions**, never between two companions (Q194); at most **40 companions** (those with the most hours; the others stay in the list, a row under the graph says so). A click on a node opens the member card. It is not copied from another addon.

**The statistics** (mode *Statistics*, icon `analytics`, Q183), only of this account and only from what the client already has:

- the hours with the guild in the last 30 and 90 days, and how many distinct companions;
- the likes **given** by this account (the local queue and registry of likes, `GuildKey:Data().likes`) and the likes **received** (the total of the like registry, already public in the guild); **never who gave them** (likes stay anonymous, [SPEC-07](SPEC-07-reputation-social.md));
- the kudos received (kept only by whoever receives them, [SPEC-18 §6](SPEC-18-board-polls-kudos.md));
- the hours of the day when the account plays: the 168 cells of the availability of M10.8 (`AzerothAccordDB.avail`, [SPEC-14 §8](SPEC-14-calendar-raids-season.md)), drawn as in the *Availability* page;
- the account's social index, as the player already sees it (SOC-04, "not enough data" under 5 hours).

**Without a guild** (the panel opens without a guild only with the home of M20.5) the page says that a character in a guild is needed for the new data; the sums of the guilds of before stay in the file and a *Guild* menu in the bar shows them when there is more than one (Q182). Nothing on this page is sent: it reads records that the client already has, and its sum stays in the personal file (the traffic test of M19.9 measures it).

### 2.7 The Blacklist page (M19.10)

> **Replaced for the sharing of entries by [ADR 0051](../adr/0051-blacklist-notes-shared-with-the-guild-one-by-one.md) and [SPEC-31](SPEC-31-shared-blacklist.md)** (owner, 2026-12-20, issue [#751](https://github.com/Finland6738/azeroth-accord/issues/751); on `main` since M33.4, 2026-12-22, released with `v1.0.0`). The form has two buttons, *Share with the guild* and *Only for me*, and an entry is **shared only when the player clicks the first**: what is written below as *never sent and never shown to anyone else* holds for every entry that is not shared, and for every entry written before the update. The column *Shared* and the page *Guild blacklist* are in SPEC-31. The rest of this section, the notices, the limits and the personal file, is unchanged.

The form has a drop-down of **ready reasons** (owner, 2026-12-21, `View.READY`, [SPEC-31 GBL-08a](SPEC-31-shared-blacklist.md#3-who-reads-it-and-who-wrote-it-q316)): a pick writes the text, the player may change it and saves.

View `blacklist` (`UI/Blacklist.lua`), data from `Data/Blacklist.lua`. A **private blacklist** of the player: who they put in, why, and a notice when that person gets close to them. **One list for the whole account** (Q171), in the personal file, **never sent and never shown to anyone else**. Accord does not touch the game's ignore list (`C_FriendList.AddIgnore` is not called), does not hide whispers, does not refuse invitations or requests: it observes and warns, the player decides.

```
AzerothAccordPersonalDB.blacklist = {
  n = last number,
  list = { [number] = { name, realm, guid, why, at, upd, by, seen = { [type] = time } } },
}
```

| Field | Notes |
|---|---|
| `name` | the name as the game gives it, `Name` or `Name Surname` on Forever, 2–48 bytes; since M41.2 a whole name is saved as `Name-Surname-Forever` and read with `Blacklist.NameOf` ([SPEC-11 §6.6](SPEC-11-data-trust.md#66-names-with-a-space)) |
| `realm` | the realm key (`Forever` on Forever) |
| `guid` | the GUID when known (from the menu, the member card, the group, or learned from the first whisper, Q184); absent otherwise |
| `why` | the **reason, mandatory**: 1–120 bytes after trimming the spaces at the edges; without a reason the addition is **rejected** with *Write why you add this player.* |
| `at`, `upd` | when it was added and the last change |
| `by` | the GUID of the account's character that added it (only for the *Added by* row) |
| `seen` | the time of the last notice per type, for the pace (Q185) |

At most **500** entries (Q192); beyond, the addition is rejected and the page says so. An entry stays until the player removes it.

**Adding** from three places:

- the page: *Add* opens a form with the name (or *Use target*, the current target), the reason and *Save*;
- the **right-click menu** on a player: *Add to blacklist*, with `Menu.ModifyMenu` like the *Discover guild* entry of M20 ([SPEC-25 §8](SPEC-25-guild-discovery.md#8-the-menu-entry), R47: the dump does not have the `Menu` table [to verify on Forever]); the entry opens the page with the form already filled with the name and asks for the reason; the fallbacks are those of M20 (the *Use target* button and the command `/accord blacklist <name>`, which opens the form);
- the **member card**: *Add to blacklist*, with the GUID.

**Editing and removing**: a click selects the row and shows *Edit* (the reason, never empty) and *Remove* (icon `person_off`, a person; the second click confirms).

**The table**: *Player* (name, names column of the rule of 2026-12-01), *Reason* (cut, whole in the tooltip), *Added* (the date), *Last notice* (the last notice and its type); every column is sortable and the search filters by name and reason. Above the table a line says *Only you see this list. It is never sent.*

**Recognising a person** (Q184). By GUID when the entry has it and the event gives it; otherwise by name and realm, without case: the whole name when the event gives it whole, only the first name when it gives it without the surname (`GetPlayerInfoByGUID` and perhaps whispers, §3.2) [to verify on Forever what `playerName` of `CHAT_MSG_WHISPER` carries]. A recognition by first name only says *maybe* in the notice; the first recognition with a GUID writes it in the entry, and from then on only that counts. Battle.net whispers (`CHAT_MSG_BN_WHISPER`) do not carry a character and are not looked at.

**The notices** (Q170): on, of the `blacklist` type of the *Personal* module of the notification centre (`Notify`, level `alert`, the page's icon), which *Settings → Notices* can switch off like every type; no separate switch ([ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)). A notice opens the page on the entry. When someone on the list:

| Case | From where | Text |
|---|---|---|
| **joins the player's group** | `GROUP_ROSTER_UPDATE`: the GUIDs and names of the `party1..4` / `raid1..40` units (`UnitGUID`, `UnitName`), compared with those of the previous round | *X (on your blacklist) joined your group: reason* |
| **whispers them** | `CHAT_MSG_WHISPER` (`playerName`, `guid`) | *X (on your blacklist) whispered you: reason* |
| **answers one of their groups** in the group finder | an M18 request to a group of the player (`Data/Groups.lua`), from the name and GUID of the request | *X (on your blacklist) asked to join your group: reason* |
| **appears in the guild roster** | `GUILD_ROSTER_UPDATE` → `GetGuildRosterInfo` (name and GUID of every member) | *X (on your blacklist) is in your guild: reason* |

The pace (Q185): at most **one notice per entry and per type every 30 minutes** (`seen`); the roster once a day per entry; no notice in the first 60 s after login for the roster (it arrives with the summary, NTF-05). In addition, **only on this computer**: the member card and the group finder request show a mark (the page's icon) with *On your blacklist* and the reason in the tooltip. No mark in the roster, which others can see on the player's screen; the roster stays as it is.

**In demo** the page shows two invented entries and neither reads nor writes anything (PER-08).

**Delivery (M19.10).** `Data/Blacklist.lua` (the list, the recognition, the pace, the `CHAT_MSG_WHISPER` and `GROUP_ROSTER_UPDATE` events, the roster from `ROSTER_UPDATED`, the request from `GROUP_REQUEST_HEARD` of `Data/Groups.lua`), `UI/Blacklist.lua` (the page with the form above the table, the menu entry with the same `DiscoveryMenu.TAGS` of M20.4, the member card section, the request mark in `UI/GroupsCreate.lua`), the command `/accord blacklist [name]` and the *Blacklist* section of `/accord debug` (counts only). The notice type is added to the *Personal* module of `Data/Timers.lua` with `Notify:AddKind`, which gives a type its own `session` and its own `open`. The choices that the specification did not say are in [SPEC-10](SPEC-10-risks-open-questions.md) **Q195** (the notices of the session only, never in `AzerothAccordDB`), **Q196** (the recognition cases) and **Q197** (the menu entry for every player, the card, the request mark, the first round of the group). The recognition does not scan the list for every person (#467): it uses an index by GUID and by name, rebuilt at the first comparison after an addition, a removal, a restore from backup, a learned GUID or the replacement of the table (the change of guild does not touch it: the list belongs to the account); if two entries match equally, the older one counts. Test: `Tests/test_blacklist.lua`.

### 2.8 Gold over time: Over time → Gold (M19.11)

View `overtime` (`UI/OverTime.lua`), mode *Gold* (icon `paid`), data from `Data/GoldHistory.lua`.

- **One value a day per character**: every time the `money` part (§4) is written, the value goes into today's realm day (the same `YYYYMMDD` day of `CoPlay`); the last of the day wins.

  ```
  AzerothAccordPersonalDB.gold = { [GUID] = { [YYYYMMDD] = copper } }
  ```

- **Kept a year** (366 days; the older days leave at login).
- **The chart**: a line of the **account total** and one per character, per **week** (Monday–Sunday, like the availability) or per **month** (two chips in the bar); a week's value is the last known at its end. **A day without a login keeps the character's last value** (the line stays flat, no invented value); before the first reading the character has no line. At most 10 characters have a line of their own (those with the most gold), the others go into an *Others* line; the total counts them all.
- The chart is a new widget, `Widgets.LineChart` (lines with `CreateLine`, axes with labels in gold, `12k g`), with the week's tooltip: every character and the total, the difference from the week before. Under the chart a sortable table: character, gold today, +/− in 7 and 30 days.
- Hidden characters (§3.6) do not count, until *Show hidden* shows them; deleting one removes its history.
- Without a guild the page works (it reads only the personal file).

**Gold in mail (#453).** The mailbox reading (`Data/Inventory.lua`) also keeps the **money of every message** (`money` of `GetInboxHeaderInfo` [to verify on Forever]), except those cash on delivery (C.O.D.): `mailMoney = { { c = copper, x = expiry } }` next to `mail`, with the same time `mailAt`, per character and only in the personal file. The amount of a C.O.D. (to be paid) is never counted; the gold that arrives from a paid C.O.D. is money of a normal message and counts. Sent gold is seen from the first opening of the recipient's mailbox; an expired message no longer counts.

- **My characters** (§2.1): the characters' gold stays the total; next to it, the gold in mail (*Total: 12g (+3g in mail) · 4 characters*); the row's tooltip gives its own and when it was read.
- **The chart**: an *In mail* line, which is **a part of the total** (so the total does not fall for gold in transit); the tooltip names it with its difference. The table below stays on the characters' gold. One value a day per character in `AzerothAccordPersonalDB.goldMail`, of the same shape and with the same rules as `gold` (366 days, deleted with the character), written at every mailbox reading from the first time there is gold; today's value is the one not expired now, the past days keep the last reading.
- The expiry time applies to reminders and the *Timers* page as for items.

**Delivery (M19.11)** ([Q198](SPEC-10-risks-open-questions.md), applied as a proposal):

- the value is written by `MyCharacters:ReadMoney` (`GoldHistory:Record`) every time it writes the `money` part; the deletion of a character goes through the `forget` of the same part;
- at login, 2 s after the reading of `MyCharacters`, `GoldHistory:Tidy` removes the broken entries, **seeds** the registry characters that already have a gold read and no history (the UTC day of that reading), then removes the days outside the 366; if only something older remains for a character, the last value moves onto the first day of the window;
- the chart has a point at the **first value of every character**, at the end of every week or month and today, placed in proportion to the days (so three days are enough to see the lines); the axis starts from 0; *Others* and the total sum the values known on that day;
- in the tooltip the difference from the week (or month) before is, for the total, the sum of the differences of the characters known at both moments: a character just read does not count as gold earned;
- the widget is `Widgets.LineChart` (`UI/Widgets/LineChart.lua`), with the legend above the chart and the graph colours (`graph-*`, the total `graph-text-hi`, *Others* `graph-text`); the Normal colour mode changes nothing of what was there.

### 2.9 Time played: Over time → Time played (M19.12)

Mode *Time played* (icon `schedule`) of the same view, data from `Data/Played.lua`.

**The reading** (Q188). The game gives the time played only with `RequestTimePlayed()` → `TIME_PLAYED_MSG(totalTimePlayed, timePlayedThisLevel)` (in the dump, `SystemInfo` system), and the chat frame prints it (`ChatFrame_DisplayTimePlayed`, in the dump among the globals). Accord:

1. asks **once per login**, 20 s after `PLAYER_ENTERING_WORLD`, never in combat;
2. a moment before it removes `TIME_PLAYED_MSG` from the chat windows (`ChatFrame1`…`ChatFrame<NUM_CHAT_WINDOWS>`, `UnregisterEvent`) and puts it back at the reply or after **10 s** without a reply, so **nothing is printed** [to verify on Forever: that the chat windows are registered to `TIME_PLAYED_MSG` and that `NUM_CHAT_WINDOWS` exists, it is not in the dump]; it never replaces `ChatFrame_DisplayTimePlayed` (it would be a taint);
3. a `/played` written by the player outside those 10 s is printed as always, and Accord takes its value.

```
AzerothAccordPersonalDB.played = { [GUID] = { t, at, est, b, d = { [YYYYMMDD] = seconds } } }
```

`t` = the total in seconds, `at` = the time of the reading; **at logout** the total becomes `t + (time − at)` with `est = true` (an estimate, which the next login's reading corrects). `d` keeps the total at the end of every day with a login, **one year** like the gold.

**The view**: the hours per character and per week (the difference between the last total of the week and the last before), the account's total and the all-time total of each character; the same line chart (§2.8) and a table: character, total (*~* if estimated), this week, average of the last 4. A week without a login is worth 0. Hiding and deleting like the gold.

**Delivery (M19.12)** ([Q199](SPEC-10-risks-open-questions.md), applied as a proposal): `Data/Played.lua` (reading, estimate, weeks), `Compat.Played` (request and chat windows), the *Time played* mode in `UI/OverTime.lua`. `b` is the total from which the first week is counted (the first read; when the old days leave, the newest of them). The deletion of a character goes through the `forget` of the `money` part. `Tests/test_played.lua`.

### 2.10 The Diary page (M19.13)

View `diary` (`UI/Diary.lua`), data from `Data/Diary.lua`. **A timeline per character**, only from what the addon **already reads**: the diary asks nothing new of the game. When a part is written, the module that reads it passes the old and the new value to the diary, and the diary writes an entry for every change that counts:

| Type | From where | When |
|---|---|---|
| `levelup` | the registry entry (`PLAYER_LEVEL_UP`, §3.3) | a new level |
| `boss` | `BOSS_KILL(encounterID, encounterName)` inside a raid (`IsInInstance` → `raid`, `GetInstanceInfo` for the name and difficulty), and the `saved` part of M19.4 as a fallback (a boss that goes to "killed") | **the first kill** of that boss for that character (a set of the bosses already seen per character) |
| `epic` | the `bags`, `bank` parts and the worn equipment of the inventory (M13.4) | an item of **epic or higher** quality (`C_Item.GetItemQualityByID` ≥ 4; an item not yet loaded is asked for with `C_Item.RequestLoadItemDataByID` and retried) that the character **had never had** (a set of the items already seen per character: moving it between bags and bank does not count) |
| `profmax` | the `profs` part (§4) | a profession reaching the game's maximum (300 on Forever [to verify]) |
| `exalted` | the `reps` part of M19.5 | a faction passing to rank 8 (Exalted) |

```
AzerothAccordPersonalDB.diary = { [GUID] = { list = { { k, at, v, n, x, r } }, since, lv, bosses = { [id|name] = true }, nb,
  items = { [id] = true }, ni, pm = { [line] = true }, ex = { [faction] = true }, src = { [source] = true } } }
```

`k` the type, `at` the time, `v` the value (level, number of the boss, of the item, of the line, of the faction), `n` a name (the boss, the profession, the faction), `x` the raid, `r` the profession's rank; the names at most 48 bytes. **At most 300 entries per character** (the oldest leaves); the sets of bosses and items at most 2000 keys each (`nb`, `ni` count them). `since` is the time of the first reading, `lv` the last level seen, `pm` and `ex` the professions at maximum and the factions at Exalted already seen, `src` the sources whose first reading has already been taken as the base (`bags`, `bank`, `worn`, `saved`, `profs`, `reps`); `wait` the items of a base that the client had not yet loaded (at most 2000): when they load they are still base, even after a `/reload` or beyond the 200 requests in memory, so an epic already owned does not become an entry (PER-05 of the revision of 2026-12-02).

**No invented past** (Q189): the first reading of every part after M19.13 is the base, and what was already there does not become an entry. The diary starts from there; the page says so (*The diary starts on <date>*).

**The view**: a side menu with the account's characters (the connected one first; *All characters* at the top), one row per entry from the newest: the type icon, the text (*Reached level 60*, *First kill: Ragnaros (Molten Core)*, *Epic item: [link]*, *Alchemy at 300*, *Exalted with Argent Dawn*), **the age** ("3 days ago", the date in the tooltip). Bar chips per type; the search filters by text. A hidden character is not there.

**Delivery (M19.13)** ([Q200](SPEC-10-risks-open-questions.md), applied as a proposal): `Data/Diary.lua` and `UI/Diary.lua` (view `diary`, `order` 78.2, icon `history`; the type icons in the `DiaryView.KIND_ICON` table, `diary` prefix of [ui-icons](ui-icons.md): `trending_up`, `dragon`, `diamond`, `construction`, `military_tech`, the same as for the same things elsewhere). The diary has no events of its own except the item loading (`ITEM_DATA_LOAD_RESULT`, `GET_ITEM_INFO_RECEIVED`): `Characters:RecordSelf` passes it the level, `Characters:SetPart` the `profs`, `reps` and `saved` parts, `Data/Inventory.lua` the readings of the bags, the bank and the equipment, `Data/Timers.lua` its `BOSS_KILL` with the two arguments. `Compat.Item.Quality` (`C_Item.GetItemQualityByID`, otherwise the quality of `GetItemInfo`) and `Compat.InstanceInfo` (`GetInstanceInfo`). The deletion of a character goes through the `forget` of the `money` part, like the gold and the time played. `/accord debug`, *Diary* section (numbers only). `Tests/test_diary.lua`.

### 2.11 The To-do page (M19.14)

View `todo` (`UI/Todo.lua`), data from `Data/Todo.lua`. Two modes in the side menu.

**Tasks** (icon `checklist`): a personal list of things to do.

```
AzerothAccordPersonalDB.todo = { n, list = { [number] = { t, c, due, done, at, w } },
  told = { [GUID] = { bags = { full, day }, idle = seen, mail = { end, … }, lock = { [raid] = reset } } } }
```

`t` the text (1–120 bytes), `c` the GUID of a character or absent (**the whole account**), `due` an optional date (`YYYYMMDD`), `done` the time of the tick, `at` when it was written, `w` the day whose notice went out; `told` is what the reminders have already said. At most 200 entries; a ticked entry stays **30 days**, then leaves (Q190). The file is one per account, so **an entry ticked on one character is ticked on all**. The table: the tick, the text, the character (or *Account*), the date (in the warning colour when it is today or past); *Add*, *Edit*, *Remove* (`delete`, a content) with the second click; *Show done* chip. On the day of the date, at the notification centre's first round, a notice of the `todo` type (once per entry).

**Reminders** (icon `notifications`): the **reminders** that Accord builds from the registry, computed when needed and never written by hand (Q191):

| Type | When | Text |
|---|---|---|
| `bags` | a character with **at most 4 free slots** in the bags (the `slots` part) | *Grom's bags are almost full (3 free).* |
| `idle` | a character that has not logged in for **30 days** (`seen`) | *Aria has not logged in for 30 days.* |
| `mail` | mail with items or gold (#453) returning or vanishing within **3 days** (the `x` field of the mail, §4) | *Mail of Grom returns or is deleted in 2 days.* |
| `lockout` | a saved raid with **at least one boss alive** that resets within **24 hours** (the `saved` part) | *Molten Core of Aria resets in 20 h (6/10 bosses).* |

Every reminder is **a notice of a type of its own** of the *Personal* module (`bags`, `idle`, `mail`, `lockout`, plus `todo`), which *Settings → Notices* can switch off one by one; each **once** for the same thing (the notice key: character, type and the end or the day, NTF-07), like the cooldown notice (§2.4). The *Reminders* mode lists them all, even those switched off in the notices. Hidden characters give no reminders.

**Without a guild** (Q186): the notice history is per guild, so the notices of §2.4, §2.7 and §2.11 of a character without a guild come out only as **a line in Accord's chat** (local, printed by nobody else), without history; the pages work all the same.

**Delivery (M19.14)** ([Q201](SPEC-10-risks-open-questions.md), applied as a proposal): `Data/Todo.lua` (the entries, the reminders, the notices) and `UI/Todo.lua` (view `todo`, `order` 78.4, icon `checklist`; the modes in the `TodoView.MODE_ICON` table, `todo` prefix; the reminders in `TodoView.KIND_ICON`, `reminder` prefix: `shopping_bag`, `event_busy`, `inbox`, `lock`). The notice types are added to the `personal` module with `Notify:AddKind`; the check belongs to `Data/Todo.lua`, not to the module's `check`, because it applies also without a guild. The deletion of a character goes through the `forget` of the `money` part. `/accord debug`, *To-do* section (numbers only). `Tests/test_todo.lua`.

### 2.12 The account's summary: the icon's tooltip and the digest (#506)

The tooltip of the minimap icon, of the broker display and of the AddOn Compartment entry (`Shell.FillTooltip`, `UI/Shell.lua`: the one that the three share; the older review named `Core/Init.lua`, which only calls it) gets up to four more lines about the characters **not hidden**, so the player sees it without opening the window or logging in with each character:

| Line | From | Example |
|---|---|---|
| gold and its change | the last known value of every character and its difference in 7 days (`GoldHistory:Rows`, §2.8) | *Gold of your characters: 123g 45s (+12g in a week)*; without the difference when no character had a value a week ago or it is 0 |
| cooldowns ready | the *Cooldown* rows of the Timers page that say *Ready* (§2.4) | *2 cooldowns ready* |
| mail about to expire | the `mail` reminders of §2.11 (within 3 days), one per character | *Mail about to expire: 1 character* |
| reminders due | the other reminders of §2.11 (`bags`, `idle`, `lockout`) and the tasks of the To-do page whose date is today or past | *3 reminders due* |

A part with nothing to say has **no line** (no "0"), and with nothing at all the tooltip is as it was. The lines read only what the modules already hold: nothing is asked of the game, nothing is sent.

**Cached** (`MyCharacters:Summary`): the summary is built at the first look and kept until the data behind it changes (`CHARACTERS_CHANGED`, `INVENTORY_CHANGED`, `TODO_CHANGED` of the bus) or `SUMMARY_TTL` = 60 s pass (a cooldown ends and mail expires with time alone); passing the mouse again over the icon computes nothing. `/accord debug` counts the builds.

**The digest** ([SPEC-13 §5.2](SPEC-13-action-center-notices.md)) gets a line *N things wait in Personal* (`personal`, the number of the first three lines of the table without the gold; opens the To-do page) **only when the digest already has another line**: what waits is no change by itself (DIG-03), so this line never makes a digest, a chat line or a card on its own. Nothing is added to the demo.

No new switch and no new setting ([ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)); Personal off or the demo: no line.

### 2.13 The Collections page: mounts, pets and toys of the account (issue #526, review I-31)

View `collections` (`UI/Collections.lua`), data from `Data/Collections.lua`, the one call to the game in `Compat.Collections` (`Core/Compat.lua`). **Read-only counts and lists of what the account has collected**, three kinds: mounts, pets, toys. It asks for nothing that changes the game: no filter is set, no summon, no favourite.

**What Forever really offers** (the API dump, consulted, nothing copied). It is **not proven that the journals are filled on Forever**: the dump has the names, and for the pets and the toys most of them have no signature. So every read goes through `Compat` and none is trusted blind.

| Kind | What the dump has | What is read | How a count is made |
|---|---|---|---|
| mounts | `C_MountJournal.GetMountIDs`, `GetNumMounts`, `GetMountInfoByID` (name, icon, `shouldHideOnChar`, `isCollected`: described) | every mount id; the info of each | collected = `isCollected`; total = the mounts not hidden for this character (`shouldHideOnChar` false) |
| pets | `C_PetJournal.GetOwnedPetIDs` (described), `GetPetInfoByPetID`, `GetNumPets` (names only, **no signature**) | the ids of the pets owned, the species, name and icon of each (the order of the values is the retail one [verify]) | collected = the **species** owned, each once (two of one species count one); **no total** |
| toys | `C_ToyBox.GetNumToys`, `GetToyFromIndex`, `GetToyInfo` and the global `PlayerHasToy` (names only, **no signature**), `C_ToyBoxInfo.IsUsingDefaultFilters` (described) | the id at each index of the toy box, whether the player has it, its name and icon [verify] | collected = the toys the player has among those the toy box lists; total = `GetNumToys` |
| the old calls | the globals `GetNumCompanions` and `GetCompanionInfo` (names only) | for **mounts** and **pets** only when the journal of that kind is missing: `GetNumCompanions("MOUNT" / "CRITTER")` and `GetCompanionInfo` (creature, spell, icon) [verify] | collected only, no total |

**What is shown** (read-only). Three chips, *Mounts*, *Pets*, *Toys*, each with its count; under them one line (*312 of 480 mounts collected*, or *148 pets collected* where there is no total), and a table of what the account has collected of the chosen kind: the game's own icon and the name (the icon in the text, like the Search page), sorted by name, the search of the bar filters by name. The foot says **when it was read and by which character**, and, for the toys, *The toy box has a filter on: some toys may be missing* when `C_ToyBoxInfo.IsUsingDefaultFilters()` is false (the addon never changes a filter). No row is clickable and no row has a button.

**Where it goes.** A page of the Personal destination, in the category *Characters* after *To-do*: view `collections`, `order` 78.6, search on, shown guild-less, icon `diamond` (*collecting*, [ui-icons](ui-icons.md): no new icon in the atlas, because the meaning is the one the icon already has in #397). It draws no card of its own: the shell puts the card around it. **The page is not in the menu when the client has none of the three journals and nothing was ever read** (`Collections.Available()`): the menu of a client without them is as it was.

**What is saved, and that it is personal only.** One table in the personal file, never in `AzerothAccordDB`:

```
AzerothAccordPersonalDB.collections = { by = GUID, at, mounts = { src, at, n, list = { { id, n, i } } },
  pets = { src, at, list }, toys = { src, at, n, f, list } }
```

`src` is `journal` or `companion` (which calls the list came from), `at` the server time of the last reading (a reading equal to the saved one renews only the time and sends no event, PER-03), `n` the total where the game gives one, `f` true when the toy box had a filter, `by` the GUID of the character that read last. An entry is `id` (the mount, the species, the toy's item), `n` the name (at most 48 bytes, whole characters), `i` the icon (a file number); at most 2000 entries per kind. The saved table is what the page shows until a character reads again, so the page is not empty during the first seconds of a login, and it stays after a client that lacks a function; it holds names of the language of the client that read it and is replaced at the next reading. **Nothing is sent**: the table is in no record, set, summary, message, backup or export, and **no line of `Engine/` or `Net/` is added or changed** (the count of the sync code stays 11,990 of 12,000, [SPEC-29](SPEC-29-sync-engine.md)). A guild-wide list (who has this mount) would be a set and is **not** part of this step.

**When it is read.** The reading is made only out of combat and by `Collections:Read` (never from drawing a page that is already drawn):
- once per login, `LOGIN_DELAY` = 25 s after `PLAYER_ENTERING_WORLD` (the journals are slow to fill);
- `EVENT_DELAY` = 5 s after `NEW_MOUNT_ADDED`, `NEW_PET_ADDED`, `NEW_TOY_ADDED` or `COMPANION_LEARNED`, once for a burst (a timer already waiting takes the event);
- when the page opens, if the last reading is older than `MIN_GAP` = 60 s;
- in combat the reading waits for `PLAYER_REGEN_ENABLED`.

A reading that finds **nothing and no total** (a journal not filled yet) is not saved over a list that was there: a total above 0 is a real answer, even with nothing collected. `TOYS_UPDATED` is not listened to: it comes with every change of a filter of the toy box.

**How a client that lacks a function degrades** (SPEC-01 §5): every call is `Compat.Collections.*`, through `pcall`, never a global called straight. A kind whose calls are missing, restricted or in error is **not read**: no chip text invented, no error, no empty line saved over an old one. The chip of a kind that has neither a reading now nor a saved one is shown **off** with the line *This client has no mount journal* (pets, toys alike); with none of the three, the page is not in the menu. `/accord debug` has a *Collections* line with counts only (how many readings, which kinds are readable, how many entries saved): no names.

**Demo.** The page shows a few invented entries per kind (PER-08); nothing is read or written. **Switch**: `personal` (off: nothing is read, written or shown). No new switch ([ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)).

**Open choices**, each with its default already applied: [Q356](SPEC-10-risks-open-questions.md) (the page is hidden where the client has no journal), [Q357](SPEC-10-risks-open-questions.md) (one snapshot for the account, written by the last character that read), [Q358](SPEC-10-risks-open-questions.md) (the toys as the toy box lists them, with its filters), [Q359](SPEC-10-risks-open-questions.md) (pets counted by species, no total), [Q360](SPEC-10-risks-open-questions.md) (the old companion calls as a fallback).

## 3. The character registry (M19.1)

### 3.1 The `AzerothAccordPersonalDB` file

The personal data live in a **SavedVariables file of their own**, `AzerothAccordPersonalDB`, per account, next to `AzerothAccordDB` (`## SavedVariables: AzerothAccordDB, AzerothAccordPersonalDB`; [SPEC-01 §4](SPEC-01-platform-architecture.md#4-savedvariables)). It is the `personal` scope of `Core/Config.lua`, with its own `schemaVersion` and the same rules as the other two: invalid values brought back to the default, a newer version opened read-only ([ADR 0011](../adr/0011-embedded-ace3-savedvariables-and-schema-versions.md)). Why separate (Q107):

- its growth (bags, banks, mail of all the characters) does not weigh on the guild data, and `/accord debug` shows the sizes of the three files;
- *Delete guild data* (M6.1) does not touch it: it belongs to no guild;
- the exports do not carry it and the personal backup carries only the to-dos and the blacklist (#523, PER-01).

```
AzerothAccordPersonalDB = {
  schemaVersion,
  seeded = true,                          -- the seeding (§3.7) has already been done
  chars = { [GUID] = entry },             -- §3.2
  inventory = { [realm][GUID] = { bags, bank, mail, worn, bagsAt, ... }, ["*"] = { bank, bankAt } },   -- M13.4, here since M19.3
  hidden = { guilds = { [guild key] = true }, realms = { [realm key] = true } },
  discovered = { … },                     -- the discovered guilds, M20.5 (SPEC-25 §9.3)
  -- the M19 extra (§2.6–§2.11):
  partners = { [guild key] = { upto, p } },                -- M19.9, §2.6
  blacklist = { n, list },                                -- M19.10, §2.7
  gold = { [GUID] = { [YYYYMMDD] = copper } },            -- M19.11, §2.8
  goldMail = { [GUID] = { [YYYYMMDD] = copper } },        -- #453, the gold in mail, §2.8
  played = { [GUID] = { t, at, est, b, d } },                -- M19.12, §2.9
  diary = { [GUID] = { list, bosses, items } },           -- M19.13, §2.10
  todo = { n, list, told },                               -- M19.14, §2.11
  progressPage = n,                                       -- #456, the Progress page (§2.5)
  collections = { by, at, mounts, pets, toys },           -- #526, the account's mounts, pets and toys, §2.13 (nothing is sent)
  groupTold = { [guid] = { [GUID or name key] = true } }, -- M33.3, who of the blacklists was told of in the group of now (SPEC-31 §7); goes when the group ends
}
```

Growth estimate of the extra (R43), for an account with 10 characters: gold and time played about 40 KB each in a year, the diary at most about 120 KB, the blacklist and the to-dos at most about 70 KB and 25 KB at their limits, the companions a few KB per guild.

The inventory of M13.4 ([SPEC-17 §5.4](SPEC-17-guild-economy.md)) stayed in `AzerothAccordDB.inventory` until M19.3, which **moves it once** into the personal file, `AzerothAccordPersonalDB.inventory`, at the first reading: every realm and character that the personal file does not yet have goes there, what it already has wins, then the account file's table is removed (Q107, Q130). The demo keeps its invented inventory in the copy of the account file; a read-only personal file leaves the inventory where it was. The registry reads its ages and deletes it with the character through the parts (§3.3). From M19.3 the inventory is read with `econ` **or** `personal` on.

### 3.2 A character's entry

| Field | Type | Notes |
|---|---|---|
| key | GUID | `Player-<server>-<hex>`; never the name (PER-04) |
| `name` | string | `Name Surname` on Forever (`Compat.Player.FullName`), as the character itself read it at its last login; at most 48 bytes |
| `realm` | string | `Compat.Player.RealmKey()`: `Forever` on Forever, which has no realms |
| `faction` | `Alliance` \| `Horde` | absent for a seeded entry (§3.7) until the character logs back in |
| `classID`, `classFile` | number, string | from `UnitClass` |
| `race` | string | the English name of the race file (`UnitRace`, 2nd value) |
| `level` | number 1–1000 | from `UnitLevel`, or from the argument of `PLAYER_LEVEL_UP` |
| `guild` | guild key \| `""` | `""` = no guild; absent = not yet known (the guild name arrives late on Forever, correction of 2026-11-28) |
| `guildAt` | server time | when the guild was read |
| `seen` | server time | the last login with Accord (login, level, guild change, logout) |
| `added` | server time | when the character entered the registry |
| `hidden` | `true` | hidden from the pages (§3.6) |
| `parts` | `{ [part] = { at, … } }` | the parts that a module keeps in the registry, each with its own `at` (§3.3) |

Only the connected character writes **its own** entry: an addon sees nobody else. The others stay as their last login left them.

**The surname and `GetPlayerInfoByGUID` (correction 2).** On Forever `GetPlayerInfoByGUID` answers with the name **without the surname**. The registry never asks for it. The account list of `Data/Accounts.lua` asked for it to follow name changes (ACC-04) and so reduced `Altone Wintermane` to `Altone` at every login: from M19.1 a name given by GUID is a name change **only if the first name is different** (`Accounts.Renamed`); then the saved name stays without the surname until that character logs back in.

### 3.3 When it is read, and the modules' parts

| Event | What is read |
|---|---|
| `PLAYER_ENTERING_WORLD`, after 3 s | the seeding (once), the cleaning, then the connected character's entry |
| then after another 10, 30 and 90 s | the guild, while its name is missing |
| `PLAYER_LEVEL_UP` | the level (from the event's argument: `UnitLevel` may still be the old one) |
| `PLAYER_GUILD_UPDATE`, `GUILD_CHANGED` of the bus | the guild |
| `PLAYER_LOGOUT` | `seen`, and all the rest of the entry |

Nothing of this opens or waits for a window (PER-02); the test `Tests/test_characters.lua` fills the registry for two characters of two factions in one login without any view.

**The parts.** Every module of the section declares to the registry what it reads and what it shows: `Characters:RegisterPart(name, { reads, shows, at, forget })`. A module that keeps its data in the registry uses `SetPart(guid, name, data)` (which sets `at`) and `Part(guid, name)`; a module with a table of its own gives `at(guid)` (the time of its last reading) and `forget(guid)` (to delete). `Characters:Ages(guid)` gives the age of every part, `nil` for "never read". In M19.1 the inventory of M13.4 registers `bags`, `bank` and `mail`.

### 3.4 The bank (correction 1)

The game **does not always have the bank loaded when it opens**, and a tab bought or changed does not always send `BAG_UPDATE`. From M19.1 `Data/Inventory.lua`:

- reads the bank at opening and **again 2 s later** (`BANK_SETTLE`), while it stays open;
- if no bank container has slots (tabs 6–14 and container −2), the reading **keeps the last one** and its time, and retries after 2 s (`/accord debug` counts these readings);
- reads again on `BANK_TABS_CHANGED` and `PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED` (in the dump, `Bank` system) while it is open, besides `PLAYERBANKSLOTS_CHANGED` and `BAG_UPDATE_DELAYED`; the bursts of these events are gathered for 0.5 s (`DELAY`) in a single reading (#466);
- reads at closing, as before, with the same protection.

[to verify] that an unloaded bank really answers with zero slots and not with empty slots: in that case the reading after 2 s and the one at closing correct it (R44).

### 3.5 Cleaning broken entries

At login `Characters:Clean()` removes: a key that is not a GUID, an entry that is not a table or without a valid name; and inside a good entry, the fields that are not of the type written by the registry (an unknown faction, a level outside 1–1000, a part that is not a table or with an `at` that is not a number). A time in the future returns to the current time. `Core/Config.lua` already removes at startup what is not a table at the first level. None of these cleanings touches `AzerothAccordDB`.

### 3.6 Hiding and deleting

- **Hiding** a character, a guild (by key) or a realm: it stays in the file, disappears from the pages and the tooltip, comes back with *Show hidden*. Only on this computer: the guild keeps seeing the account's characters as before.
- **Deleting** a character (for one deleted in the game): out of the registry, out of the modules' parts (`forget`), and out of the account list that the guild sees (`Accounts:Forget`, even if it was the chosen main; Q106). Deleting a guild or a realm deletes its characters. **Never the connected character**, which would come back at once.
- Every deletion asks confirmation in the view (M19.2) and cannot be undone; a deleted character that logs back into the game returns to the registry.
- **The extra** (M19.9–M19.14): a hidden character does not count in the charts, in the diary, in the reminders and in the *With* list of the companions; deleting it removes its history of gold, of time played, its diary and the to-dos written for it (not those of the account). The blacklist does not depend on the characters (Q171) and does not change.

### 3.7 The seeding

At the first login with the switch on the registry is filled **once** with what Accord already knew: the account list (`AzerothAccordDB.chars`: name, class, level, guild, last login) and the inventory of M13.4 (name, faction). A seeded entry has no race and often no faction until the character logs back in; the view says so (§5). A character deleted after the seeding does not come back with the later seedings (`seeded`).

## 4. What is read, when and from which events

**At logout** (`PLAYER_LOGOUT`) the client may already answer zero or empty: such an answer never replaces a good reading (gold and history, rest, bags and bank, reputations, currencies, quests, saved instances); gold really at 0 is saved by `PLAYER_MONEY` (#563) [to verify in the game]. The rest without the level's experience is never saved over a good one.

Every row is a part of the registry, of its step. The APIs are all in the Forever dump except where written; "[to verify]" = the behaviour on Forever has not been observed.

| Part | Step | From where | When |
|---|---|---|---|
| entry (§3.2) | M19.1 | `UnitGUID`, `UnitFullName`, `UnitFactionGroup`, `UnitClass`, `UnitRace`, `UnitLevel`, the guild key | §3.3 |
| `money` | M19.2 | `GetMoney` (`Compat.Player.Money`) | login, `PLAYER_MONEY`, logout |
| `slots` | M19.2 | `C_Container.GetContainerNumFreeSlots` and `GetContainerNumSlots` of bags 0–5 (`Compat.Container.BagSpace`): `{ free, total }` | login, `BAG_UPDATE_DELAYED` (after 0.5 s), logout; by itself, without the inventory's `econ` switch |
| `profs` | M19.2 | the levels of the Skills panel (`C_SkillInfo`, like the `profs` field of `accounts`, otherwise `GetProfessions`): primary and secondary, at most five (`Compat.TradeSkill.OwnSkills`); an empty reading does not replace a good one | login, `SKILL_LINES_CHANGED` (after 2 s), logout |
| `recipes` | M19.2 | how many learned recipes the game's professions window shows, read by `Data/RecipeScan.lua`: `{ [line] = { n, at } }`, each profession with its own time; a reading from the filtered list does not lower the number | with that window |
| `rest` | M19.2 | `GetXPExhaustion`, `UnitXPMax`, `IsResting` [to verify]: `{ xp, max, resting, level }` | login, `PLAYER_UPDATE_RESTING`, `PLAYER_XP_UPDATE`, `UPDATE_EXHAUSTION`, `PLAYER_LEVEL_UP`, logout |
| `bags`, `bank`, `mail` | M13.4 (in the personal file since M19.3) | `Data/Inventory.lua`, in its `inventory` table of the personal file, each part with its `bagsAt` / `bankAt` / `mailAt` | bags at login and after `BAG_UPDATE_DELAYED`; bank and mail with their game window (§3.4); with `econ` or `personal` on |
| `cooldowns` | M19.4 | `C_TradeSkillUI.GetRecipeCooldown` of every learned recipe of the game's professions window (`Data/RecipeScan.lua` calls `Timers:CooldownsRead`), then `C_Spell.GetSpellCooldown` (`Compat.Spell.CooldownLeft`) of the recipes already seen with a cooldown [verify both]: `{ list = { { s, n, e, w } } }` (spell, name, end time, notice sent), at most 20; a cooldown under 60 s does not count (Q133). Only the reading with the window shortens a cooldown or gives it as finished; the spell's one confirms or lengthens it (PER-02 of the revision of 2026-12-02: the client may not report it on the spell or may lose its start after a restart) | with that window; login, `SPELL_UPDATE_COOLDOWN` (after 1 s), logout |
| `mail` (expiries) | M19.4 | the `x` field of the mail of M13.4 (the expiry time of every attached item and every sum in `mailMoney`, #453) | with the mail; read by the page, no new part |
| `saved` | M19.4 | `RequestRaidInfo` → `UPDATE_INSTANCE_INFO` → `GetNumSavedInstances`, `GetSavedInstanceInfo`, `GetSavedInstanceEncounterInfo` (`Compat.Instances`, the order of the values of the game's raid panel [to verify]): `{ list = { { n, d, r, raid, x, k, t, b = { { n, k } } } } }`, only the locked or extended instances, at most 40 with 30 bosses each; an empty reading replaces non-expired lockouts only after the server's reply in this session (PER-06 of the revision of 2026-12-02) | login, `BOSS_KILL` (after 2 s a new request), logout |
| resets | M19.4 | `C_DateAndTime.GetSecondsUntilDailyReset` (otherwise `GetQuestResetTime`), `C_DateAndTime.GetSecondsUntilWeeklyReset` (`Compat.Resets`) | computed at reading, not saved per character |
| `reps` | M19.5 | `C_Reputation.GetNumFactions`, `GetFactionDataByIndex` (`Compat.Reputation`) [to verify]: `{ list = { { f, n, h, r, c, lo, hi, w } } }` (faction, name, header, rank 1–8, reputation, rank limits, at war), without the headers (the one with a reputation of its own kept), at most 150; a faction under a closed header keeps the last value, Accord never opens a header (Q134) | login, `UPDATE_FACTION` (after 2 s, at most every 30 s), logout |
| `currencies` | M19.5 | `C_CurrencyInfo.GetCurrencyListSize`, `GetCurrencyListInfo` (`Compat.Currency`) [to verify]: `{ list = { { i, n, h, q, m, a } } }` (currency, name, header, quantity, maximum, account-shared), at most 100; as above for closed headers | login, `CURRENCY_DISPLAY_UPDATE` (after 2 s, at most every 10 s), logout |
| `quests` | M19.5 | the reading of the M16 diary (`QuestLog.Read`: the same rows, the same marks and limits; a quest under a closed header stays as long as `IsOnQuest` says so): `{ list = { { id, lv, g, f, z, n } }, part }`, at most 35; the reading does not shift the pace of the guild records | login, `QUEST_LOG_UPDATE` (after 5 s, at most every 30 s), logout; the page, for a character in the guild, takes the most recent between this part and its `quests` record (Q136) |
| `il` | #504 | the same reading as the row below, kept in the character's own entry: `{ v }` (1–1000), with its own time; only the logged-in character writes it, on every reading (a new `at` for the same value) | with the reading below |
| `il` (the `accounts` field) | M19.6 | `GetAverageItemLevel` (2nd value, the worn one) | a few seconds after login (the equipment links are not ready at login), `PLAYER_EQUIPMENT_CHANGED`, `PLAYER_AVG_ITEM_LEVEL_UPDATE` |

**The M19 extra** (M19.9–M19.14) reads almost only what the parts above already have; what it newly asks of the game:

| Data | Step | From where (in the dump except where written) | When |
|---|---|---|---|
| companions | M19.9 | the guild's `coplay` records (no new API) | at login at most once a day, and with the page |
| blacklist: the group | M19.10 | `GROUP_ROSTER_UPDATE` (`PartyInfo` system), `GetNumGroupMembers`, `UnitGUID`, `UnitName`, `UnitInRaid` | at every group change |
| blacklist: whispers | M19.10 | `CHAT_MSG_WHISPER` (`ChatInfo` system; `playerName` and `guid` among the values) [to verify on Forever what `playerName` carries] | at every whisper received |
| blacklist: the roster | M19.10 | `GUILD_ROSTER_UPDATE`, `GetGuildRosterInfo` (already read by the roster) | with the roster reading |
| blacklist: the menu | M19.10 | `Menu.ModifyMenu` (**not in the dump**, like M20, R47) [to verify on Forever] | at right click |
| gold | M19.11 | the `money` part (`GetMoney`, `PLAYER_MONEY`) | when the part is written |
| time played | M19.12 | `RequestTimePlayed` (`PlayerScript` system), `TIME_PLAYED_MSG(totalTimePlayed, timePlayedThisLevel)` (`SystemInfo` system); the chat windows (`ChatFrame<n>`, `NUM_CHAT_WINDOWS`, **not in the dump**; `FCFDock_GetChatFrames` is among the globals) [to verify] | 20 s after login, once; a `/played` of the player |
| diary: bosses | M19.13 | `BOSS_KILL(encounterID, encounterName)` (`EncounterInfo` system), `IsInInstance`, `GetInstanceInfo` (`Instance` system) | at every boss killed in a raid |
| diary: items | M19.13 | `C_Item.GetItemQualityByID`, `C_Item.RequestLoadItemDataByID`, `ITEM_DATA_LOAD_RESULT` | when the bags, bank or equipment are read |
| the chart | M19.11 | `CreateLine` (`SimpleFrameAPI` system) | when the page is drawn |

An empty reading of `reps`, `currencies` or `quests` in the first minute after login does not replace a part that had something (the lists may not be loaded yet, Q134).

The profession levels respect the order of `GetProfessions` on Forever: first profession, second, first aid, fishing, cooking ([SPEC-21](SPEC-21-professions-assistant.md)). No reading happens in combat: it waits for `PLAYER_REGEN_ENABLED`, like the inventory.

## 5. The age of every part

- Every part has its own `at` (server time); the entry has `seen`.
- The view writes the age like the provenance labels of M7 ([SPEC-11](SPEC-11-data-trust.md)): "now", "5 min ago", "3 days ago"; a part never read says **"never read"** and, where needed, what to do ("open the bank with this character").
- A part older than **7 days** has the warning colour; one never read the secondary colour (Q110).
- The item tooltip (M19.3, §2.3) puts the age next to every character when it exceeds a day.

## 6. The item level (M19.6)

### 6.1 The `il` field of the `accounts` record

| Field | Type | Notes |
|---|---|---|
| `il` | integer 1–1000 | the average level of the **worn** items, rounded down; absent until read. Earlier clients ignore it; whoever reads discards a value out of range |

- **Always on**, without a player switch ([ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)): it is in the record that the character already publishes. Like the whole section it is behind the `personal` development switch (§10), which M19.7 switches on: off, the record has no `il` and whoever reads does not show it (Q137).
- Read (`Data/ItemLevel.lua`, `Compat.Player.ItemLevel`) **10 s after login** and **2 s after** `PLAYER_EQUIPMENT_CHANGED` or `PLAYER_AVG_ITEM_LEVEL_UPDATE`; a 0 (links not yet ready) is not a value. A new publication only when the value read differs from the published one, and at most one every 10 minutes from the last publication (`Accounts.IL_MIN`); the first value after a publication without `il` goes at once (Q108, Q137). The login publication (8 s) carries the already published value until there is the reading.
- Shown on the member card (*Equipment* section, with the provenance label) (no longer in the roster: the *iLvl* column was removed on 2026-12-02 at the owner's request, #411); read by the composition of an M10 event (`[iLvl 123]` next to every person and the raid average) and by the M18 group finder requests (next to the level and class of whoever asks).
- It is the only datum of the section that travels (PER-01); *What I share* lists it, with a line saying that the equipment goes only to whoever asks and only with *Share*.

### 6.3 The local copy: the item level of every alt in My characters (#504)

The `il` field of the `accounts` record only exists for characters that publish a record, and others read it only inside the guild, so an alt outside the guild, or a player without a guild, had no value. Each time `Data/ItemLevel.lua` reads the value (§6.1), the character also writes it in its **own registry entry**, part `il` = `{ v, at }` (§3.3), on this computer only. *My characters* shows it in the *iLvl* column with the age rules of §5 (older than 7 days in the warning colour, never read in the secondary colour: *Never read*, never 0) and the tooltip lists the part with *Play this character for a moment.* when it was never read.

- **Nothing new is sent and the shared field is not touched**: `il` of `accounts` is published, paced and read exactly as in §6.1; the local part is not in a record, a summary, the backup or an export (§7).
- The page never shows the guild's value for a row: a character that has not logged in since this version says *Never read* (a mix would give a value without its age). The part goes with the character when it is deleted (it lives in its entry); the demo writes nothing.
- The reading is the connected character's, 10 s after login and 2 s after a change of equipment (the equipment links are not ready at login, so nothing is read at logout).

### 6.2 A companion's equipment, on request

- From the member card, *Ask for equipment* sends a `GEAR` whisper (`k = ask`) to the character, if they are in the guild, **online** and have Accord (their `accounts` record); otherwise the card says why.
- The other player receives a notice of the notification centre (*Equipment requests* module, without a switch) with the **Share** button, and **accepts or refuses every time**: no "always" (Q109). Closing the box without *Share*, letting it expire, or not answering within **2 minutes** (even when quiet hours hold it back) is a refusal (Q138).
- If they accept, they reply `GEAR` `k = data` with the worn items `g = { { s = slot, i = item, e = enchantment } }` (`Compat.Container.WornItems`: the link of `GetInventoryItemLink`), at most 19 entries, and their `il`; otherwise `k = no`.
- Whoever asks accepts a reply **only to a request of their own** and only from a guild member; they check every entry (slots 1–19 once only, integer numbers) and keep it **only in memory**: the card shows it (slot, item name, *(enchanted)*) and drops it when it closes or moves to another member. At most one request every 10 minutes per recipient, and whoever receives ignores a second request from the same companion within 10 minutes; without a reply within 150 s the card says *no answer*.

## 7. What is never sent

The whole registry and its parts: names, realms, factions, races, levels, guilds, gold, bags, banks, mail, professions read here, cooldowns, lockouts, reputations, currencies, diaries (besides what the M16 `quests` records already share in the guild), and the choices to hide and delete. Neither in a set, nor in a summary, nor in a message, nor in the backup (except the to-dos and the blacklist, #523), nor in an export. The only exceptions are `il` (§6.1) and the accepted equipment (§6.2). No new set, so **no new summary type** ([SPEC-02 §4](SPEC-02-network-protocol.md#4-synchronisation)).

**The extra** (M19.8–M19.15, [ADR 0036](../adr/0036-personal-extra-blacklist-and-histories-stay-on-this-computer.md)) adds no exceptions: the sum of the companions, the blacklist (names, GUIDs, reasons, notices), the gold and time played over time, the diaries, the to-dos and the reminders stay in the personal file. The text of the **personal backup** carries the to-dos and the blacklist (#523): the player copies it, and when the blacklist is not empty a notice says that it contains data about other people ([SPEC-11 §4](SPEC-11-data-trust.md#4-personal-backup-m75)). In particular the **blacklist** goes in no message, no record, no export, not in `/accord debug` (only the number of entries) nor in *What I share*, and is shown to nobody else: not even a mark in the roster (§2.7). **Since M33.4 an entry is the exception only when the player clicks *Share with the guild*** ([SPEC-31](SPEC-31-shared-blacklist.md), [ADR 0051](../adr/0051-blacklist-notes-shared-with-the-guild-one-by-one.md)); the rest of this sentence holds for every other entry.

**The collections** (issue #526, §2.13) add no exception either: the lists of mounts, pets and toys stay in the personal file, and no line of `Engine/` or `Net/` is touched.

## 8. Traffic

- M19.1–M19.5 send nothing: the traffic does not change.
- **The collections** (#526, §2.13) send nothing: **0 B/min**, no new message, no new set.
- **The extra** (M19.9–M19.14) sends nothing: **0 B/min**. M19.9 proves it with a traffic test (two characters of the account with different companions, no new message), M19.10 with a whisper from a name on the list that gives a notice and no message.
- `il` adds about 8 B to every publication of the `accounts` record, plus one publication for an equipment change at most every 10 minutes. Estimate: **less than 5 B/min** on average per client (a typical 400 B `accounts` record republished about once every two hours of play for an equipment change).
- **Measure of M19.6** (`Tests/test_item_level.lua`, 10 clients for 60 minutes, **one equipment change every 20 minutes per client**, far more than normal play): 19.1 B/min on average per client without `il`, 35.5 with, **+16.4 B/min**, that is about 330 B per published change. With a change every two hours of play it is about 3 B/min, within the estimate; the worst possible case (a published change every 10 minutes) would be about 33 B/min. The limit does not go up ([SPEC-09 §7](SPEC-09-quality-release.md#7-shared-traffic-budget-m10)).
- `GEAR` goes only in whisper, on request and acceptance, at most once every 10 minutes per pair: outside the steady state.
- The limit of the average does not go up (450 B/min when this specification was written, 500 since 2026-11-30, [SPEC-09 §7](SPEC-09-quality-release.md#7-shared-traffic-budget-m10)).
- **Measure of M19.7** (2026-12-01, switch on): `Tests/test_sync_sim.lua` 12/12, with the churn at **456 B/min** on average per client (1377 the most loaded client), the mass login at **5.6 KB per login** in 260 s and the steady state at 69 B/min, as in M18.14: the simulator writes the `accounts` records by itself, without the module that publishes `il`, so the field does not enter. The measure of `il` stays that of `Tests/test_item_level.lua` (16/16): +16.4 B/min in the case of a change every 20 minutes per client; added to the churn it makes at most about 472 B/min, under 500.

## 9. What the game allows

- An addon sees **only the connected character**: every character must log in once with Accord on, and open the bank, the mail and the professions windows once for those parts (the view says so with the ages, §5).
- Characters have a surname and no realm; `GetPlayerInfoByGUID` does not give the surname (§3.2).
- The bank is not always loaded at opening (§3.4).
- The equipment links are not ready at login (§6.1).
- `GetProfessions` gives first profession, second, first aid, fishing, cooking (§4).
- The guild name arrives late after login (correction of 2026-11-28): the registry re-reads it (§3.3).

## 10. Switch, files, diagnostics

- **`personal` switch** in `Core/Features.lua`, off until M19.7, **on from M19.7** (`v0.19.0`); it requires no other switches. Off: nothing is read, written, shown or sent. The two corrections of §3.2 and §3.4 do not depend on the switch.
- **Files**: `Data/Characters.lua` (registry), `Data/MyCharacters.lua` (the parts of M19.2 and the page rows), `UI/MyCharacters.lua` (the page), `Core/Config.lua` (`personal` scope), `Core/Compat.lua` (`Player.Race`), `Data/Inventory.lua` (the parts and the bank; from M19.3 its table in the personal file, `Inventory.Root`), `Data/Accounts.lua` (`Renamed`, `Forget`), `Data/ItemSearch.lua` and `UI/ItemSearch.lua` (the search and the tooltip, M19.3), `Core/Compat.lua` (`Tooltip.OnItem`, `Tooltip.ItemID`, M19.3), `Data/Timers.lua` and `UI/Timers.lua` (cooldowns, saved instances, mail, resets and the notice, M19.4), `Core/Compat.lua` (`TradeSkill.RecipeCooldown`, `Spell.CooldownLeft`, `Instances`, `Resets`, M19.4), `Data/Progress.lua` and `UI/Progress.lua` (reputations, currencies and diaries, M19.5), `Core/Compat.lua` (`Reputation`, `Currency`, M19.5), `Data/ItemLevel.lua` (the reading of `il`, `GEAR`, the notice), `UI/ItemLevel.lua` (the *Equipment* section of the card), `Data/Accounts.lua` (`il`, `ItemLevelOf`, `ItemLevelChanged`), `UI/RosterModel.lua` (the `ilvl` column), `Data/Composition.lua` and `UI/Events.lua` (the composition), `UI/GroupsCreateModel.lua` (the requests), `UI/ShareModel.lua`, `Data/Notify.lua` and `UI/Toast.lua` (`dismiss`: the box closed without the button), `Core/Compat.lua` (`Player.ItemLevel`, `Container.WornItems`, M19.6).
- **The extra** (M19.9–M19.14) stays behind the same `personal` switch, already on: every step is complete in its PR, without a new switch. Planned files: `Data/Partners.lua` and `UI/Partners.lua` (M19.9), `Data/Blacklist.lua`, `UI/Blacklist.lua` and the menu entry (M19.10), `Data/GoldHistory.lua`, `UI/OverTime.lua` and `Widgets.LineChart` (`UI/Widgets/LineChart.lua`, M19.11; the reading is called by `Data/MyCharacters.lua`), `Data/Played.lua` (M19.12), `Data/Diary.lua` and `UI/Diary.lua` (M19.13), `Data/Todo.lua` and `UI/Todo.lua` (M19.14); `Data/Social.lua` (`DaysBetween`) and `Data/GroupMap.lua` (`pinned`, `distance`) and `UI/GroupMap.lua` (the reusable canvas) for M19.9; `/accord debug` with the *Partners*, *Blacklist*, *Gold history*, *Time played*, *Diary* and *To-do* sections, counts only.
- **The collections** (#526) stay behind the same switch: `Data/Collections.lua`, `UI/Collections.lua`, `Compat.Collections` in `Core/Compat.lua`, the `personal.collections` line of `Core/Config.lua`, and `/accord debug` with a *Collections* section, counts only. No file of `Engine/` or `Net/`.
- **`/accord debug`**, sections *Characters*, *My characters*, *Inventory* (also how many entries moved into the personal file), *Timers* (readings, notices, request to the server), *Progress* (readings per part, empty readings discarded) *Item search* (searches, tooltips with lines, the hook used) and *Item level* (readings, changes, requests made and received, shared, refused, replies, discarded) (the readings per part and those waiting for the end of combat): counts only (characters, hidden, per faction, registered parts, readings, cleanings), never names or GUIDs ([SPEC-09 §6](SPEC-09-quality-release.md)); the *Saved data* section shows the sizes of the three files.

## 11. Tests per step

| Step | Test |
|---|---|
| #526 | `Tests/test_collections.lua`: the three kinds read from the journals with the counts (total of the mounts without the hidden ones, pets by species, the toys the player has); the old companion calls as the fallback; a client with no function (nothing read, nothing saved, no error); a reading that finds nothing keeps the old list; an equal reading renews only the time; the events with one timer for a burst; never in combat; the page, the chips, the search, the foot with the age and the filter note; the page out of the menu without journals; only in the personal file and nothing is sent (traffic); demo; switch off |
| M19.1 | `Tests/test_characters.lua`: a login without a view fills the registry for two characters of two factions, one outside the guild; the separate file after `/reload`; level, guild and logout; no sending; the guild that arrives late; the parts and the ages; the seeding once; cleaning, hiding, deleting; switch and demo. `Tests/test_accounts.lua`: the surname kept, `Forget`. `Tests/test_inventory.lua`: the unloaded bank, the changed tabs, the closing |
| M19.2 | `Tests/test_my_characters.lua`: a row for a character of the other faction and for one outside the guild, with the gold, and the total that sums them; gold, bag slots, professions, recipes and rest read at login and from events without any view, never in combat, only in the personal file and never sent; the ages and their colours; the estimated rest; every column sortable; hiding, *Show hidden*, deleting with the second click and never the connected character; the search; switch off and demo |
| M19.3 | `Tests/test_item_search.lua`: an item held by two characters of two factions in the game's tooltip with the two places and the total; the search finds it in the bags, the bank and the mail and also in the guild bank, by name, number and link; the parts read without any view, each with its own time; the age after a day; a hidden character excluded; "Shopping list: N more needed"; the page; switch off; nothing is sent. `Tests/test_inventory.lua`: the move into the personal file once, and `personal` alone that reads |
| M19.4 | `Tests/test_timers.lua`: a lockout of a non-connected character with the bosses and the reset; a cooldown that finishes sends one notice only, never twice not even after `/reload`; saved instances read at login and after `BOSS_KILL` without any view; a cooldown seen once re-read from the spell; never in combat; only in the personal file and nothing is sent; a lockout past the reset and the mail about to go away; the page, the sorting and the search; switch off and demo |
| M19.5 | `Tests/test_progress.lua`: two characters side by side for a faction, with the ranks in the grid and in the tooltip; one currency of each with the total, and one shared by the account counted once; the three parts read at login and from events without any view, each with its own time; the pace of `UPDATE_FACTION`; closed headers kept and never opened; the empty reading after login; never in combat; only in the personal file and nothing is sent; the diary of a character outside the guild and the guild's record; the modes, the sorting and the search; switch off and demo |
| M19.6 | `Tests/test_item_level.lua`: the reading 10 s after login and not before, the 0 at login, the change read 2 s later; `il` in the record, the already published value kept before the reading, values out of range discarded; the card (level, provenance, *Ask for equipment*, member not online, oneself), the roster column added once to a saved choice, *What I share*, the M10 average; the notice with *Share*, the second request ignored, an unrequested reply or one from a stranger discarded, the entries checked, who cannot be asked and the 10 minutes; switch off. With more clients: another client sees `il` without any `GEAR`; the equipment arrives only after *Share*, the box closed or no reply refuses it; the card closed drops it; a change arrives once, within 10 minutes; traffic measure (§8) |
| M19.9 | `Tests/test_partners.lua`: two characters of the account with different companions give a list and a graph that sum them; a pair inside the account excluded; the minutes that count of the observers; the sum beyond 80 days once only; the graph with 40 companions; the statistics without who gave the likes; without a guild; demo; **no new message** (traffic) |
| M19.10 | `Tests/test_blacklist.lua`: the addition without a reason rejected, beyond 120 bytes rejected; a whisper from a name on the list gives a notice, a second within 30 minutes does not; the group, the group finder request and the roster; the recognition by GUID, by name and *maybe*; the learned GUID; *Edit* and *Remove*; the list equal on two characters; the list in no message, record or export, and in the backup only in its part (#523, `Tests/test_backup.lua`); the game's ignore list untouched; the notice switched off in the Settings; demo |
| M19.11 | `Tests/test_gold_history.lua`: three days of gold of two characters give a line each and the total; a day without a login keeps the last value; week and month; the 366 days; hidden and deleted; demo |
| M19.12 | `Tests/test_played.lua`: the time of two characters sums per week; the request **prints nothing** in chat (the windows removed and put back, even without a reply after 10 s); a `/played` of the player printed and read; the estimate at logout corrected by the next login; never in combat |
| M19.13 | `Tests/test_diary.lua`: a level and an epic item read by two different modules in a single diary, in order; an item removed and put back does not count again; the first kill of a boss once only, with the saved instances as a fallback and never outside a raid; a profession at maximum and Exalted; the base without invented entries, even at the second login, and an empty reading that is not a base; the 300 entries; the filters, the search and the age; a hidden and deleted character; nothing is sent (traffic); demo; switch off |
| M19.14 | `Tests/test_todo.lua`: an entry ticked on one character is ticked on another; the date and its notice once; the ticked entries after 30 days; a character with full bags gives one reminder only; the four reminders and their notice types; without a guild a line in chat |
| M19.7 | `Tests/test_features.lua`: the switch on as it comes out, the destination after Build and before Officers with its four pages; the tests that had it off switch it off by themselves (`test_characters`, `test_my_characters`, `test_timers`, `test_progress`, `test_inventory`); the roster with the *iLvl* column among the default ones (`test_roster_model`, `test_roster_view`); the bar, the pages and their icons (`test_ui_shell`, `test_locales`); the icon of the *Personal* notice (`test_toast`). The traffic: `test_sync_sim` and `test_item_level` (§8). The in-game check: [docs/checklists/M19.md](../checklists/M19.md) |

## 12. What remains to verify in the client

- That `UnitRace` and `UnitFactionGroup` already answer 3 s after `PLAYER_ENTERING_WORLD`.
- That an unloaded bank gives zero slots (§3.4, R44) and that `BANK_TABS_CHANGED` arrives on Forever.
- That the `AzerothAccordPersonalDB` file is written by the client like the other two (a new TOC line).
- For M19.4: that `C_TradeSkillUI.GetRecipeCooldown` gives the seconds left with the window open and `C_Spell.GetSpellCooldown` `startTime`/`duration` for a recipe (the transmutes, the Mooncloth); that `RequestRaidInfo` answers with `UPDATE_INSTANCE_INFO` and that `GetSavedInstanceInfo` and `GetSavedInstanceEncounterInfo` give the values in the order of the raid panel; that `BOSS_KILL` arrives; that the two resets of `C_DateAndTime` answer on Forever.
- For M19.5: that `C_Reputation.GetFactionDataByIndex` and `C_CurrencyInfo.GetCurrencyListInfo` answer on Forever with the fields of the dump (`reaction`, the rank limits, `quantity`, `isAccountWide`), that closed headers hide the rows as in the dump, that `UPDATE_FACTION` and `CURRENCY_DISPLAY_UPDATE` arrive, that the `FACTION_STANDING_LABELn` names exist.
- For M19.3: which tooltip hook Forever has (`TooltipDataProcessor` or `OnTooltipSetItem`), that the lines appear in the tooltips of bags, bank, mail, chat links and guild bank, and that the tooltip resizes.
- For M19.6: that the second value of `GetAverageItemLevel` is the worn one and is 0 at login on Forever, that `PLAYER_AVG_ITEM_LEVEL_UPDATE` and `PLAYER_EQUIPMENT_CHANGED` arrive, that `GetInventoryItemLink` carries the enchantment as the second number of `item:`, and that the notice box with *Share* appears for the request.
- For the extra: that the menu entry (`Menu.ModifyMenu`) appears as in M20 (M19.10); what `playerName` of `CHAT_MSG_WHISPER` carries on Forever (the name with or without the surname, with or without the realm) and that `guid` is there (M19.10); that `RequestTimePlayed` answers with `TIME_PLAYED_MSG` and that removing the event from the chat windows is enough to print nothing (M19.12); that `BOSS_KILL` arrives inside Forever's raids and that the maximum of the professions is 300 (M19.13).
- The [to verify] of §4, in their steps; for M19.2: that `PLAYER_MONEY`, `UPDATE_EXHAUSTION` and `SKILL_LINES_CHANGED` arrive on Forever, that `GetXPExhaustion` and `IsResting` answer as in the dump, and the pace of rest outside the game (§2.1).

- For #526: that `C_MountJournal.GetMountIDs` and `GetMountInfoByID` are filled on Forever, that `C_PetJournal.GetOwnedPetIDs` and `GetPetInfoByPetID` give the species, name and icon in the retail order of values, that `C_ToyBox.GetNumToys`, `GetToyFromIndex`, `GetToyInfo` and `PlayerHasToy` answer (and whether `GetToyFromIndex` follows the toy box's filters), that `NEW_MOUNT_ADDED`, `NEW_PET_ADDED`, `NEW_TOY_ADDED` and `COMPANION_LEARNED` arrive, whether the collections are per account or per character (Q357), and that `GetNumCompanions` and `GetCompanionInfo` answer for `MOUNT` and `CRITTER` when a journal is missing.

## 13. Open questions

In [SPEC-10](SPEC-10-risks-open-questions.md), each with a proposal already applied pending the answer: **Q105** (place and icon of the destination), **Q106** (deleting a character also removes it from the guild's list), **Q107** (the separate file, outside the backup; the inventory moved in M19.3), **Q108** (the `il` field and its pace), **Q109** (the equipment on request), **Q110** (when a part is old); from M19.2 **Q124** (the place next to Build), **Q125** (*Hide* / *Delete* with the selection), **Q126** (the estimated rest), **Q127** (the page without a guild); from M19.3 **Q128** (what the tooltip says), **Q129** (how the Search page searches), **Q130** (the move of the inventory); from M19.4 **Q131** (what the Timers page shows), **Q132** (the notice of a cooldown), **Q133** (how cooldowns are known); from M19.5 **Q134** (closed headers and the empty reading), **Q135** (what the Progress page shows), **Q136** (the total of the currencies and the diary); from M19.6 **Q137** (`il` behind the development switch and the login publication), **Q138** (how the equipment is accepted or refused), **Q139** (where the item level is seen); from M19.7 **Q140** (the switching on: the *Search* icon, the order of the views, the notice icon, the *iLvl* column in the narrow window). Risks: **R43** (the size of the personal file), **R44** (the unloaded bank).

**The M19 extra**: the owner's choices **Q170** (the blacklist notices on), **Q171** (one list for the account), **Q172** (the companions only from the guild); from M19.8, with a proposal already applied: **Q181** (the pages, their order and the icons), **Q182** (the sum of the companions beyond 90 days and without a guild), **Q183** (the statistics of *Played with*), **Q184** (how a person on the blacklist is recognised), **Q185** (the pace of the blacklist notices and the local-only marks), **Q186** (the notices without a guild), **Q187** (the gold: the day's value, the year, the lines), **Q188** (the time played: the hidden request and the estimate), **Q189** (the diary: no invented past, what counts), **Q190** (the to-dos: limits and ticked entries), **Q191** (the thresholds of the reminders), **Q192** (the limits of the blacklist and the command); from M19.9 **Q193** (the details of the sum of the companions) and **Q194** (what the graph, the modes and the card show); from M19.10 **Q195** (the blacklist notices of the session only), **Q196** (the recognition cases) and **Q197** (the menu entry, the card, the request mark, the first round of the group); from M19.11 **Q198** (the gold cases), from M19.12 **Q199** (the time played cases), from M19.13 **Q200** (the diary cases: the base per source, the empty reading, the bosses, the items not loaded). Risks: **R50** (the blacklist, data about other people), **R51** (the hidden time played line).
