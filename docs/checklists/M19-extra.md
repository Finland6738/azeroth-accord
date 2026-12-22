# M19 extra in-game check: Personal pages (played with, blacklist, over time, diary, to-do)

The offline tests prove that the code agrees with our assumptions about the client; this checklist proves that the client agrees with the code. It is the **exit check of the Personal extra** ([docs/roadmap/M19-personal-extra.md](../roadmap/M19-personal-extra.md), steps M19.9 to M19.14; [SPEC-23 §2.6–§2.11](../specs/SPEC-23-personal.md)) and goes with `v0.19.1`. The check of M19 itself (My characters, Search, Timers, Progress, item level) is [M19.md](M19.md): do it first or together.

**Exit criterion of the extra:** in game, on `v0.19.1`:

- a **whisper from a name on the blacklist** gives one notice with the reason, and nothing about the blacklist leaves the computer;
- **time played** is read at login and **prints nothing in the chat**;
- the **Over time**, **Diary**, **Played with** and **To-do** pages show data read from your own characters.

Report the results with the *In-game test report* issue form (or in the table at the end), and tick the M19.15 box in [M19-personal-extra.md](../roadmap/M19-personal-extra.md) with what was seen.

## What you need

- WoW Forever and **one WoW account with at least two characters**: **A**, in a guild with other active players, your usual character; **B**, another character of the same account (any guild).
- **X**, a second account (a guildmate or a friend) that you can ask to whisper you, join your group and answer a group of yours in the group finder. If you can, a third person, **Y**, who is **not** on your list.
- On the PC: `tools/local.ini` with your AddOns folder, then `python -I -X utf8 tools/fetch_libs.py` and `python -I -X utf8 tools/install_addon.py` (again after every update).
- **Close the game completely and start it again** after installing; keep a copy of the `WTF` folder before step 1.
- Everything in this checklist is on in `v0.19.1`: one switch, `personal`, which was already on in `v0.19.0`. There is nothing to turn on. The switch `discovery` (M20) is **off** in this version and its screens are not visible: do not look for them.

`/accord demo` fills the new pages with invented data for the **look** (step 8) when you are alone. Nothing it shows proves anything about the game, and nothing is written.

## What is not known yet (this is what the check is for)

| # | Question | Where to see it | What the addon does if the answer is "no" |
|---|---|---|---|
| 1 | Does the right-click menu of a player get the entry *Add to blacklist* (`Menu.ModifyMenu`, R47, as the *Discover guild* entry of M20)? | step 2 | the page's *Use target* button and `/accord blacklist <name>` still work |
| 2 | What does `playerName` of `CHAT_MSG_WHISPER` carry on Forever: the name with or without surname, with or without realm; is `guid` there? (Q184, Q196) | step 3 | a whisper is recognised by first name only and the notice says *maybe*; no GUID is learned |
| 3 | Does `GROUP_ROSTER_UPDATE` with `UnitGUID` and `UnitName` of `party1..4` / `raid1..40` give the joiner? | step 3 | no notice when a listed player joins |
| 4 | Do `RequestTimePlayed` and `TIME_PLAYED_MSG` answer on Forever, and is the chat line really hidden when Accord takes the event off the chat windows (`NUM_CHAT_WINDOWS`, `UnregisterEvent`)? (Q188, Q199) | step 5 | the line shows in the chat once per login; no data is lost |
| 5 | Does `BOSS_KILL` come inside Forever's raids; is the professions' maximum 300? (Q189, Q200) | step 6 | the first kill is found later from the saved instances; *Alchemy at 300* never shows |
| 6 | Is a `/played` typed by you printed as always and does Accord take its value? | step 5 | the next login reads it |
| 7 | Do the epic items of the bags, bank and worn equipment get a quality (`C_Item.GetItemQualityByID`) without a first-time delay? | step 6 | the entry comes a little later, when the item loads |
| 8 | Do the new pages look right: the graph, the line chart, the side menus, the notices? | step 8 | text cut, lines outside the graph |

## 1. Upgrade from v0.19.0

Install over `v0.19.0` (keep a copy of the saved variables), restart the game, log in with **A**.

1. **No Lua error**; `/accord debug` → *Saved data* `no problems`, still **three files**.
2. *Personal* in the rail now has **nine** pages (My characters, Search, Timers, Progress, Over time, Diary, Played with, To-do, Blacklist), the five new ones with an icon, none cut in the narrow guild window.
3. `/accord debug` has the sections *Partners*, *Blacklist*, *Gold history*, *Played*, *Diary* and *To-do*, counts only, no names. Copy them into the report.
4. No chat line from Accord at login other than the usual ones (in particular no *Time played* line, step 5).

## 2. Blacklist (M19.10)

Open *Personal → Blacklist*. The line above the table says *Only you see this list. It is never sent.*

1. **Add from the page**: *Add*, type the name of **X** (or *Use target* with X targeted) and leave the reason **empty**: *Save* is refused with *Write why you add this player.* Write a reason (up to 120 bytes): saved; the row shows name, reason, date and *Last notice* empty. Adding a character of your own account is refused; adding **X** again says *already on your blacklist* and opens that row.
2. **Right-click menu** (question 1, R47): right-click a player in the world, in the chat, in the group frame and in the guild roster: the menu has **Add to blacklist** (for players of either faction, in a guild or not). It opens the page with the name filled and asks for the reason. For a player already listed it says *On your blacklist* and opens the row. Write down the places where it is missing. If it is missing everywhere, check that *Use target* and `/accord blacklist <name>` work.
3. **Member card**: open the card of a guildmate: *Add to blacklist* is in the row of commands; after adding, the card shows a section **Blacklist** with the mark and the reason in the tooltip. The **Roster** shows **no** mark.
4. **Edit and remove**: select a row, *Edit* changes the reason (never empty), *Remove* (the person-off icon) asks again with a second click. Removing a row removes its notices still in the notice list.
5. The game's **ignore list is not touched** (open the social window: nothing was added), nothing is hidden or refused by Accord.
6. Sorting: every column sorts; the search filters by name and reason; the *Reason* is cut with the whole text in the tooltip.

## 3. Blacklist: the four notices (M19.10, questions 2 and 3)

Put **X** on the list with a reason. Each notice is one line in the chat box and the notice list (module **Personal**, kind **Blacklist**), says the name, *(on your blacklist)* and the reason, and **opens the page on that row** when clicked.

1. **Whisper**: **X** whispers you: *X (on your blacklist) whispered you: reason*. Write down how the name came (question 2: with or without surname). Whisper again within 30 minutes: **no** second notice (one per entry and kind every 30 minutes). The whisper itself shows in the chat as always.
2. **Group**: **X** joins your group: *X (on your blacklist) joined your group: reason* (question 3). Also check it with a raid group, and when **X** was already in the group when you logged in (one notice after login, not two).
3. **Group finder**: create a group in *Groups*; **X** asks to join it: *X (on your blacklist) asked to join your group: reason*, and the request in the group's list has the mark and the reason in its tooltip. Also for a request your client declines by itself (level, role).
4. **Guild roster**: put a guildmate on the list: after the roster loads, **once a day**, *X (on your blacklist) is in your guild: reason*; none in the first 60 seconds after login (it comes with the login digest).
5. **Y**, not on the list, whispers you, joins your group and asks to join: **nothing** is said.
6. **Name recognition** (Q184, Q196): a name written without surname is recognised as *maybe*; after the first sure recognition by GUID, the GUID is in the row and only that one counts.
7. *Settings → Notices* has the kind **Blacklist** (module *Personal*): turn it off and no notice comes; turn it on again. After `/reload` or a new login the old notices are **gone** from the list (session only, Q195).
8. **Nothing leaves**: `/accord debug` → *Sync* and *Transport* before and after: no new message kind; the `/accord backup` text has no name and no reason of the list; **X** sees nothing. Without a guild (a character with none) the notices come as **one chat line** only.

## 4. Gold over time (M19.11)

*Personal → Over time → Gold*.

1. After a day or two with **A** and **B** (or on the day itself: the first value makes a point), the chart has **a line for each character** and the **total**, by **week**; the two chips switch to **month**. A day with no login keeps the last value: the line is flat, nothing invented.
2. Spend or loot some gold on **A**, log out, log in: today's value changes, still one value for the day.
3. The tooltip of a week lists each character and the total, with the difference from the week before. The table below has *Gold today* and the change in 7 and 30 days; every column sorts. The axis labels read like `12k g`.
4. **Hide** a character in *My characters*: its line and its gold leave the chart and the total; *Show hidden* brings them back. **Delete** a character (or skip): its history goes.
5. More than 10 characters: the poorest are summed in a line *Others* (skip if you have fewer).

## 5. Time played (M19.12, questions 4 and 6)

*Personal → Over time → Time played*. **Watch the chat while you log in.**

1. Log in with **A** and stand still 30 seconds: **no** *Total time played* line in the chat 20 seconds after login (question 4). If it appears, write it down; Accord still has the value.
2. After the login the page shows the total hours of **A** and the account; `/accord debug` → *Played* says one read this session.
3. Type `/played` yourself later: the lines **do print** as always, and Accord takes the value.
4. Log in with **B** the same way. After a few days the table shows hours **this week**, the **average of the last 4 weeks** and the total (*~* when estimated, for a character not read this session); a week with no login is 0; the line chart is in **hours**, by week.
5. `/reload` counts as a login (one request). In combat nothing is asked; it is asked after.
6. The other chat windows (if you have more than one) are back to normal after the answer: a later `/played` prints in each of them; the **10 seconds** fallback also puts them back when the game does not answer.

## 6. Diary (M19.13, question 5, 7)

*Personal → Diary*. The page says *The diary starts on <date>*: nothing that happened before is invented.

1. The side menu lists the characters of the account, the logged one first, with **All characters** at the top.
2. Level up a character (or use a low one): *Reached level N* appears, with its age ("a few seconds ago"; the date in the tooltip). Several levels at once with Accord off make **one** entry.
3. **First kill** of a raid boss with a character: *First kill: boss (raid)* (question 5, `BOSS_KILL` inside Forever's raids); killing it again adds nothing. Another character killing it adds its own entry.
4. Receive an **epic** item (loot, a trade, the mailbox) or put one on: *Epic item: [link]* (question 7); moving it between bags and bank adds nothing; the link has the item's tooltip.
5. A profession reaching its maximum: *Alchemy at 300* (question 5: is the maximum 300?); a faction reaching **Exalted**: *Exalted with …*.
6. The chips filter by kind (level, boss, epic, profession, Exalted); the search filters by text; entries are newest first; every column sorts.
7. A hidden character is not in the side menu.

## 7. Played with (M19.9) and To-do (M19.14)

### Played with

Needs a guild whose members played with your characters: `coplay` records exist after some hours of grouping.

1. *Personal → Played with → Partners*: one row per **guildmate account** with *Hours*, *Days*, *Last time* and *With* (which of your characters). **A** and **B** with different partners show **one list** that adds them up. The tooltip gives the partner's characters and yours. The name column is wide enough for the longest name (the rule of 2026-12-01).
2. Click a row: the **member card** of the main opens over the roster (only for a guild you are in now). The search filters by the partner's name or one of your characters.
3. *Graph*: you at the **centre**, the guildmates around, lines **only between you and them**, thicker (1 to 4 points) and shorter with more time together; a click on a node opens the card; the nodes do not overlap; it stays still, it does not wobble. Nothing is drawn between two partners.
4. *Statistics*: hours with the guild in 30 and 90 days, likes **given and received** (never who gave them), kudos received, the hours of the day you play, your social index.
5. A character with no guild: the page says that a guild character is needed for new data and keeps the sums of earlier guilds (a *Guild* menu when there are several).
6. Strangers met in groups are **not** listed (Q172).

### To-do

*Personal → To-do*.

1. **Tasks**: *Add* a task for the whole account and one for **B** only, one with a date **today** (a past date is refused). Tick the account task on **A**, log in with **B**: it is ticked there too. *Edit* and *Remove* (second click) work; a ticked task leaves the list after 30 days.
2. A task with today's date gives **one notice** on that day (*Settings → Notices*, kind **To-do**), none a second time; a task with a day missed says *past* and gives no notice.
3. **Reminders** lists what Accord builds from the registry, also when the kind is off in the notices:
   - **bags** with 4 slots free or fewer: one notice, none again until the slots have been more than 4, at most once a day;
   - a character **not logged in for 30 days** (look at an old character; never for the logged one);
   - **mail** with items that returns or is deleted within 3 days;
   - a **raid lockout** with a boss alive that resets within 24 hours.
4. Each is **one notice** per thing (not again after `/reload`), with a chat line only you see when you have no guild; turn one kind off in *Settings → Notices*: it does not come, and comes after turning it on again. Nothing comes in combat; the first check is 12 seconds after login.
5. A hidden character gives no reminder and no task notice.
6. Nothing of the list or the reminders is sent (`/accord debug` → *To-do*: counts only).

## 7b. Collections (#526, after `v1.0.0`)

Not part of the M19 extra: the check of the page *Collections* ([SPEC-23 §2.13](../specs/SPEC-23-personal.md)), in the same session.

1. Is the page *Collections* in the menu of *Personal* (after *To-do*)? If **not**, the client has none of the three journals: write down which of `/accord debug` → *Collections* says `mounts=`, `pets=`, `toys=` (`journal`, `companion` or `no`).
2. Compare the three counts with the game's own journals (mounts, pets, toys): do the **mounts** match (*N of M*), do the **pets** match by species, do the **toys** match with the toy box on its default filters?
3. Set a filter in the toy box and reload: the foot of *Toys* says the toy box has a filter on; take the filter off again. Accord never changes it.
4. Learn a mount, a pet or a toy: within about 5 seconds the page shows it, with the character that read it in the foot.
5. A second character of the account: does it show the **same** lists (account-wide journals) or its own (per character, Q357)? Write down which.
6. Nothing is sent (`/accord debug` → *Collections*: counts only) and no Lua error, also in combat.

## 8. Look, languages and taint

1. The five new pages (*Over time*, *Diary*, *Played with*, *To-do*, *Blacklist*), their side menus, the graph, the line chart and the notices, in the **three themes**, in **English and Italian**, in the guild window (narrow) and in the Accord window (also at 720 × 460) and at 80% and 130% interface size: nothing cut, no label over another, the lines of the charts inside the chart, the legend readable. The three colour-vision modes keep the lines apart (the *Normal* mode looks as before).
2. `/accord demo` on a character alone: two invented blacklist rows, partners and a graph, a gold and a played chart, a diary, tasks and reminders; `/accord demo` again: the real data come back and **nothing of the demo was written** (look at the personal file after a `/reload`).
3. Use every page in and out of combat, then the game's chat, group frames, the social window, the character window, bags, bank, mailbox and the raid panel: **no "action blocked"**, no Lua error. The right-click menu of a player (step 2) must not break the game's own entries.
4. The pages work on a character **without a guild** (the *Over time*, *Diary*, *To-do* and *Blacklist* pages; *Played with* explains that it needs a guild).

## What to report if something does not work

| Symptom | What to send |
|---|---|
| Lua error or "action blocked" | the error text and what you did |
| No *Add to blacklist* in the right-click menu | where you right-clicked (world, chat, group, roster), `/accord debug` → *Blacklist* |
| No notice for a whisper, a group join, a group-finder request or the roster | which one, how the name looked in the chat (with or without surname), `/accord debug` → *Blacklist* |
| A *Time played* line in the chat after login | the line, how many chat windows you have, `/accord debug` → *Played* |
| A gold or played line missing or flat | the character, the days, `/accord debug` → *Gold history* / *Played* |
| A diary entry missing or doubled | the kind, the character, `/accord debug` → *Diary* |
| A reminder or task notice missing or repeated | the kind, the time, `/accord debug` → *To-do* |
| Partners or graph empty | whether the guild has `coplay` records (`/accord debug` → *Partners*), the number of partners |
| Something badly laid out | a screenshot, the theme, the language, the window, the interface size |

## Result

| Date | Client build | Debug report | Upgrade | Blacklist, menu, card | The four notices | Gold | Time played (no chat line) | Diary | Played with | To-do, reminders | Nothing sent | Look, taint | Remarks |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| | | | | | | | | | | | | | |
