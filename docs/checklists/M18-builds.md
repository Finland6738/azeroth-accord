# M18 extra in-game check: the Builds destination

The offline tests prove that the code agrees with our assumptions about the client; this checklist proves that the client agrees with the code. It is the **exit check of the M18 extra** ([docs/roadmap/M18-builds.md](../roadmap/M18-builds.md), [SPEC-24](../specs/SPEC-24-builds.md), [ADR 0034](../adr/0034-builds-destination-talent-builds-stay-kit-in-one-new-set.md)) and it is **not done yet**: nobody has checked the Builds destination on WoW Forever. It also covers the fixes and usability changes shipped since `v0.18.0`, which went out in the same release, `v0.18.1` (2026-12-01, tagged on the owner's approval before this check). When it passes, the M18.14 box says so and the release counts as checked ([docs/RELEASING.md](../RELEASING.md)). The [release check](release.md) is run again over everything before `v1.0.0`, after M23 (M23.7). (The checks of the earlier versions, [M1](M1.md), [M2](M2.md), [M3](M3.md), [M4](M4.md), [M5](M5.md), [the release check](release.md), [M7](M7.md), [M8](M8.md), [M9](M9.md), [M10](M10.md), [M11](M11.md), [M12](M12.md), [M13](M13.md), [M14](M14.md), [M15](M15.md), [M16](M16.md), [M17](M17.md) and [M18](M18.md), are open too: run those first, or all together. Step 4 of [M15](M15.md), the guild builds, is replaced by this checklist where the two differ.)

**Exit criterion of the M18 extra:** in game,

- a member opens **Builds → Talent trees** on their class and *Raid*, and sees the officers' build drawn like the game's window, with the tree art, ranks and arrows from the client, and the four point counts;
- an officer imports a Wowhead link, and the same talents appear;
- on **Equipment**, the member sees the recommended items with the game's tooltips and a mark on the ones they have;
- **Stats** and **Guides** show what the officers wrote;
- a `v0.18.0` client in the same guild keeps receiving the talent builds and nothing else.

Report the results with the *In-game test report* issue form (or in the table at the end), and tick the M18.14 box in [M18-builds.md](../roadmap/M18-builds.md) with what was seen.

## What you need

- WoW Forever and **two clients** with the addon in the same guild: **O**, an officer (a rank that writes the handbook), and **M**, a member of **another class**. If you can, a third client still on `v0.18.0` (**V**, step 10).
- On **M**: a few of the items of the gear set you will write in step 6, one **worn**, one in the **bags**, one in the **bank**, one in the **mail** and one on an **alt** of the same account, realm and faction (log the alt in once, and open the bank and the mailbox once on each character, so Accord has read them).
- A Wowhead talent-calculator link for WoW Forever of **two classes**, whose ranks you can read talent by talent on the site (SPEC-10 Q113). The owner's druid link of [SPEC-24 §6](../specs/SPEC-24-builds.md#6-importing-a-wowhead-calculator-link-m189) is one.
- On the PC: `tools/local.ini` with your AddOns folder, then `python -I -X utf8 tools/fetch_libs.py` and `python -I -X utf8 tools/install_addon.py` (again after every update).
- **Close the game completely and start it again** after installing: the icon atlas changed since `v0.18.0` (the Builds icons, the requester ranks of the bank, the cart icons, the dragon); a `/reload` is not enough.
- Write down, **before** step 3, on every character you use: its talents (a screenshot of the game's talent window) and its equipment (a screenshot of the character window). Step 11 compares them.

`/accord demo` fills every Builds page with invented builds, gear sets (real game item numbers, so the client names them), priorities and guides: use it for the **look** (step 13) when you are alone. Nothing it shows proves anything about the game, and nothing is sent.

## What is not known yet (this is what the check is for)

| # | Question | Where to see it | What the addon does if the answer is "no" |
|---|---|---|---|
| 1 | Does the client give the **class icons** (the atlas `classicon-<class>`, or the character-creation texture with `CLASS_ICON_TCOORDS`)? | step 2 | Accord's own class badge |
| 2 | Does the client give each tree's **background art** (`background` of `GetSpecializationInfo`, or the tree's `uiTextureKit`)? | step 3 | the theme's surface with the spec's name |
| 3 | Do the talent **icons, tooltips and prerequisite arrows** come out right for the own class? | step 3 | — (M15 already reads the shape) |
| 4 | Does `C_ClassTalents.InitializeViewLoadout` give **another class's tree**, and is `Constants.TraitConsts.VIEW_TRAIT_CONFIG_ID` there (R29, R46, Q116)? | step 4 | the other classes show without a tree, as in M15 |
| 5 | After opening every class's trees, are the character's **talents, loadouts and the game's talent window as before** (R46)? | steps 4 and 11 | the call goes back to the forbidden list (a fix) |
| 6 | Is the game's **talent window** one of `PlayerSpellsFrame`, `ClassTalentFrame`, `PlayerTalentFrame` (Accord never prepares the view while it is shown)? | step 4 | the view could be prepared under the open window |
| 7 | Does a **Wowhead link** read to the ranks the site shows, for two classes (Q113, R45)? | step 5 | the reading of SPEC-24 §6.1 is corrected |
| 8 | Do **item tooltips** and the loading of an item the client has not seen (`RequestLoadItemDataByID`, `GET_ITEM_INFO_RECEIVED`) work? | step 6 | *Loading…* stays |
| 9 | Does **Shift+click** on an item link reach the gear editor's field (`ChatEdit_InsertLink` hook)? | step 6 | the officer types the item number |
| 10 | Are the **slot names** (`HEADSLOT` … `RANGEDSLOT`) and the **stat names** the game's global strings, in the client's language? | steps 6 and 7 | Accord's own words, in English or Italian only |
| 11 | Does a `v0.18.0` client keep the talent builds, ignore the new set and keep **equal summaries**? | step 10 | someone on an older Accord is cut out or keeps asking |
| 12 | The **guides on demand**: does a whisper to an officer bring the class's guides? | step 8 | the page says no officer holding them is online |
| 13 | The look of everything new, never seen in the game | step 13 | text cut or over other text |

## 1. Upgrade from v0.18.0

Install over `v0.18.0` (keep a copy of the saved variables), restart the game.

1. **No Lua error**; `/accord debug` → *Saved data* `no problems`.
2. Everything of the earlier versions is still there (roster, recipes, bank, orders, shopping list, board, quests, levelling, groups, settings).
3. The **rail** has **Builds** (a wrench) right **after Community**. **Community** no longer has a *Builds* page.
4. The talent builds the officers wrote on `v0.15`–`v0.18` are all there, on *Talent trees*, under the same class, spec and content; the old *Dungeons* builds under a **Dungeons** chip.
5. A first install (no saved variables of Accord) starts without an error.

## 2. The destination and the shared choice (M18.8)

1. The rail icon opens **Builds** (the overview); `/accord builds` opens **Talent trees**. Five tabs: **Builds** (`build`), **Talent trees** (`park`), **Equipment** (`apparel`), **Stats** (`analytics`), **Guides** (`school`), each with its icon, filled on the open one.
2. The **class list** at the left: every class in the game's order, with the **class icon from the client** (question 1) and the name in the class colour, the number of builds at the right; classes with nothing written are dimmed but clickable. It opens on **your class**, *Raid* and your spec.
3. The **content chips** *Raid*, *PvP*, *Questing*; **Dungeons** only while a dungeon build exists. The **spec chips** have the client's spec icons.
4. Change the class, the content or the spec on one page, then change tab: the choice stays the same on every page, until you log out.
5. In the **guild window** panel (narrow) and in an Accord window under 700 points wide, the class list is a **menu** with the class icon.
6. With the guild switch *Builds* off (an officer, *Settings → Community*), the destination is gone on every client with this version; on again, it comes back.

## 3. Talent trees, your own class (exit criterion)

On **O**, write (or keep) a *Raid* build for **M**'s class and spec (step 5 shows how), then look on **M**.

1. **Exit:** on **M**, *Builds → Talent trees* on your class and *Raid*: the officers' build is drawn like the game's talent window: the **three trees side by side**, each with the spec's name and its points, the **background art** of the tree from the client, dimmed (question 2).
2. **Exit:** every talent is a square with the **client's icon** and its **rank `n/m`**: the build's talents with an accent border, those at the maximum in the success colour, the others grey `0/m`. The **arrows** go from the required talent to the one that needs it, lit when the build has both (question 3).
3. The pointer on a talent shows the **game's tooltip** with *In this build: rank n/m* under it.
4. **Exit:** under the trees the bar **Level / Available / Spent / Remaining**: 60, 51, the sum of the ranks, Available − Spent. For a *Questing* build, Level is points + 9.
5. The build's title, spec, author and time on top; a **build menu** when the spec has several builds; the note and *Accord never changes your talents: you pick them in the game.* under the bar.
6. **Copy code** gives a code starting with `ACB1`; **Open a code** with that code draws the same build. A damaged code says why.
7. In the guild window, where three trees do not fit, one tree at a time with three spec chips and the hint of *Pop out*.

## 4. Other classes' trees and the view configuration (R29, R46)

1. On **M**, out of combat and with the game's talent window **closed**, open *Talent trees* on **every other class** in turn: each shows its trees with icons, ranks and arrows (question 4). Write down which classes have no tree.
2. `/accord debug` → *Guild builds*: the number of `InitializeViewLoadout` calls (at most one per class this session), the classes read so, and the reasons a call was not made. `/accord debug talents` adds what the client gave for each tree (no names). Copy both into the report.
3. **In combat**, open another class not read yet: no call is made (the page says the tree is not available, or shows it after combat on the next visit).
4. With the **game's talent window open**, open another class not read yet: no call is made (question 6). Write down the name of the game's talent window if `/framestack` shows one.
5. **R46:** close everything, open the game's talent window: **your talents, your loadouts and the spec shown are exactly as in your screenshot**; the game's window shows your own class, not the last class Accord drew. Inspect another player of another class, then reopen your own window: as before. If anything changed, stop and report it (the call goes back to the forbidden list).

## 5. The editor and the Wowhead import (M18.9, exit criterion)

On **O**:

1. *Talent trees* → **New build** opens the editor with the three trees: a **click** adds a rank, a **right click** removes one, with **Shift** all of them. The game's rules apply: 5 points per row in the same tree before the next row, the required talent at its maximum, at most *Available* points; a refused click says why for two seconds. Removing a rank that another talent or a lower row needs is refused.
2. Title, note, content (*Raid*, *PvP*, *Questing*; no new *Dungeons*), spec; for *Questing* a level from 10 to 60 that only sets *Available*. **Use my talents** fills your own talents. Paste an `ACB1` code: it draws, with *Save anyway* when it breaks the rules.
3. **Exit:** paste the **Wowhead link** of the first class into *Import from Wowhead*: the trees show **the same talents as the site**, talent by talent (question 7). Write down any difference. The field empties after reading; a line says what was not read (the order of the points, the site's settings).
4. **Exit:** the same with the link of a **second class**.
5. A damaged link, a link of another game of the site, a link with more talents than the tree, a rank over the maximum or more than 51 points: each says why. In *Edit*, a link of another class is refused.
6. **Save**: the build shows on the page and reaches **M** within a minute. *Edit* → change a rank → *Save*. Two officers editing the same build: the second gets **Save over it**. *Cancel* with changes asks **Confirm**; *Remove* asks **Confirm**. The editor does not open in combat.
7. On **M**, a member: no *New build*, *Edit* or *Remove* anywhere.
8. The link is **nowhere** afterwards: not in the build, not in `/accord debug`, not in the saved variables (search the saved file for `wowhead`).

## 6. Equipment and "you have it" (M18.10, exit criterion)

On **O**, *Equipment* → **New gear set** for **M**'s class, spec and *Raid*:

1. Put items in some slots by **Shift+click on their link** (bags, chat, character window) while a field has the focus (question 9), and by typing an **item number**; two alternatives on a slot; a short note (where to get it). An item of the wrong slot gets a warning. A field that is not an item number says why. *Clear* empties a slot. *Save*.
2. **Exit:** on **M**, the slots in two columns like the character window, the weapons under them: each with the **game's icon** with a border in the quality colour, the **name in the quality colour**, the **slot name** from the game (question 10) and the officer's note.
3. **Exit:** the pointer on a row shows the **game's item tooltip**; on an alternative, its own. An item the client has not seen yet shows *Loading…* and then its name, without reopening the page (question 8).
4. **Exit:** **"you have it"**: a filled check on the item **worn**, the one in the **bags**, the **bank** and the **mail**, with the place in the tooltip (*Equipped*, *In your bags*, *In your bank*, *In your mail*); the item only on the **alt** has another mark (another shape) and *On <alt>* in the tooltip. **You have n of m** at the top counts the slots written.
5. Unequip the worn item, wait two seconds: it moves to *In your bags*; equip it again: back to *Equipped*. Nothing of this is sent (`/accord debug` only counts the items checked).
6. **Shift+click** on a row puts the item's link in the open chat box.
7. On **M**, a member: no *New gear set* or *Edit*.

## 7. Stats (M18.11, exit criterion)

1. On **O**, *Stats* → write a priority for **M**'s spec: six stats or more with *Add stat*, *Move up*, *Move down*, the relations `>`, `≥`, `=` and a short note on one ("up to 9%"). *Save*.
2. **Exit:** on **M**, the stats in the **same order with the same relations**, the stats tied by `=` in one band with one rank, the relation between bands drawn large with its words.
3. **The stat names are the game's own** (question 10): on an **English** client and on an **Italian** client the names are in that client's language (*Strength* / *Forza*, *Critical strike* / the Italian game's word). Write down any stat that shows Accord's word or a key such as `hit`.
4. A member has no edit buttons.

## 8. Guides (M18.12, exit criterion)

1. On **O**, *Guides* → **New guide**: a title, the class, a spec or *All specs*, a content or *All content*, a text with headings, paragraphs and a list; **Preview** shows it as it will read. *Save*.
2. Write `www.example.com` in the text: *Save* turns off and says why. A pasted item link becomes its name in brackets.
3. **Exit:** on **M**, log in after the guide was saved (so it did not arrive live), open *Guides* on your class while **O** is online: the guide arrives (question 12) and reads **the same**, with nothing to click. With no officer online who holds it, the page says so.
4. Edit and remove a guide on **O**; **M** follows. A member has no *New guide*, *Edit* or *Remove*.

## 9. The Builds overview, notices, What I share, debug (M18.13)

1. On **M**, *Builds*: for your class and *Raid*, **one card per spec**, your spec first (*Your spec*), each with four rows: the build's points and title (`+n` with more), *You have n of m* of the gear set, the first three stats with their relations, the guides' titles. A spec without something says so in words.
2. A click on each row opens its page **on that spec**.
3. **Notices:** after the login window (up to 5 minutes), a gear set, priority or guide **new or changed** by **O** for **M**'s class gives **M** one notice (chat line and toast, *Builds pages*), once per revision; a click opens the page on that spec. A changed talent build gives one too; a new talent build keeps M15's notice. *Settings → Notifications* has the module *Builds pages*.
4. On **O**, *Settings → What I share*: a row *Gear sets, stat priorities and guides* with what you wrote; the M15 row *Builds* stays.
5. `/accord debug` → *Builds kit*: the records by kind, the refusals by reason, the items checked for "you have it", the notices of the session. Copy it into the report.
6. `/accord demo` on a character alone: every page is filled (a build per spec of your class and of one other class, a gear set with real item names, a priority, guides, the *Dungeons* chip), *you have it* on two slots. `/accord demo` again: the real data come back.

## 10. A mixed guild with v0.18.0 clients (exit criterion)

Keep **V** on `v0.18.0` online with **O** and **M** for half an hour.

1. No error on any of them. **V** shows its M15 *Builds* page in **Community**.
2. **Exit:** a talent build **O** saves (new and edited) reaches **V**'s Community page. A *Dungeons* build written on **V** shows on **O** and **M** under the **Dungeons** chip.
3. **Exit:** **V** receives **nothing else**: no error, no gear set, priority or guide anywhere; its `/accord debug` → *Sync* and *Store* show no growing refusals and nobody ignored.
4. **V**'s **summaries are equal** to those of **O** and **M** (`/accord debug` → *Sync*, twice, ten minutes apart), and neither side keeps asking the other for records.

## 11. Accord never changes a talent or an item

1. On every character used in steps 3–10: the game's talent window shows **the same talents, loadouts and spec** as the screenshot taken before step 3, and the character window **the same equipment** (apart from what you changed by hand in step 6.5).
2. No button of any Builds page applies, saves or loads talents in the game, or equips an item. No "action blocked" message at any time.

## 12. The fixes since v0.18.0

1. **Colour vision** (*Settings → Appearance*): **Normal** is exactly as before. **Red-green** and **Blue-yellow** change at once, without `/reload`, only the colours that carry a meaning: states (done, careful, wrong) with a check, a triangle or a cross; the quest level colours and the recipe difficulty with **pips** beside them (*Quests* list, the card of who has a quest, the recipe catalogue); the nine colours of the group map. In all three themes the text stays readable. The pips are inline textures: write down if one shows as a square or not at all.
2. **One player per BattleTag:** two characters of one player whose contacts carry the same BattleTag (also on two game accounts) are **one row** in the Roster and in *Reputation → Likes*, with one total; a like to the second character, or from it, is refused; likes given before to both count once.
3. **The group map is a graph** (*Reputation → Bonds*, officers): a dot per player in its group's colour, bigger with more partners, thin grey lines for pairs with an hour or more together; no two dots touch. The wheel zooms towards the pointer, a drag moves the view, − / + / *Fit* work; names fade in close up. The pointer on a dot lights it and its lines in violet, dims the rest, and shows its group and partners; a click opens the member card. The table of the groups stays under it. (`CreateLine` in the game: write down if the lines are missing.)
4. **Roster:** no *Likes* and no *BattleTag* column (a saved choice drops them, a saved sort by them goes back to the name); **Name** and the profession columns are wider, a long name with a surname and a profession with its rank fit at the default size. With the member card open, *Columns* and the export button stay beside the filter lists.
5. **A lost record is asked for again:** after a mass login (a raid night), everybody is in step within about 20 minutes; `/accord debug` → *Sync* shows the repairs.
6. **Bank:** a **menu at the left**, icons only in the guild window and under 700 points. **Requests are made from the items**: every item row has **Request**, which opens a side panel with that item (it can be changed); **New request** opens it empty, for gold or an item the bank does not hold. The **Inbox is for every member**: the open and approved requests, *Only mine* and *Show closed ones too*; a member cancels their own, officers approve, reject (a small window asks the reason) and mark fulfilled; the shopping list's *Ask the bank* opens the panel filled in. Officers see the **requester rank** icon before a name (*New* … *Greeder*, figures in its tooltip), icon and name in the class colour. The bank is read again when the game had not loaded it yet (open the bank right after login: the counts are right, not empty).
7. **Professions:** *Recipes* and *Levelling* have a **menu of the professions** at the left with the game's icons; the levelling page's compact layout in a small window; **cart icons** on the shopping list actions.
8. **Reputation:** a **menu at the left** (Likes, Social, Bonds, Someone new); in *Likes*, hearts, class-colour **badges** by share of the guild, the *BattleTag* and *Discord* columns.
9. **Groups:** the rail icon is two people; the new **Create group** form (a menu with icons, your role in three round buttons, round size buttons) is all on screen at 720 × 460; in a party you do not lead, *Create* is off and says why (proposing to the leader is gone).
10. **Guild addons:** officers **pin** an addon with the star; members who lack it read *You don't have it*; *Has it*, *Missing*, *Notify*, *Notify all online*, *Whisper* (only writes in the chat box).
11. **Availability** (*Raid → Availability → Guild*): green, yellow, orange, red by share, with a legend and the share in the tooltip.
12. **Settings** lay out in up to three columns; the switches are smaller with round ends.
13. **Member card:** a Battle.net friend has no *Add friend* and the box says so; no *game* label at the right of lines read from the game.
14. **Side bar:** a line above *Settings*; in the smallest window and the guild window the icons do not overlap *Settings*. **Raid** has a **dragon**; crossed swords mean only damage.
15. The title bar's **Guild window** button shows to every character in a guild and opens or closes the game's guild window.
16. **Alt names keep their surname** after a login (the account's list and the member card).
17. Nothing of the **Personal** section shows (its switch stays off until M19.7).

## 13. The look and taint

1. The five Builds pages, the editors (talents, gear, stats, guides), the overview cards, the notices, in the **three themes**, in **English and Italian**, in the guild window (narrow: the class menu, one tree at a time) and in the Accord window (also at 720 × 460) and at 80% and 130% interface size: nothing cut, at most one filled button per page, every icon with its text or tooltip, the class and spec icons not stretched.
2. Use the pages in and out of combat, then the game's talent window, the character window, the bags, the guild window and the action bars: **no "action blocked"**, no Lua error.

## What to report if something does not work

| Symptom | What to send |
|---|---|
| Lua error or "action blocked" | the error text and what you did |
| A tree without art, icons or arrows | the class and spec, a screenshot, `/accord debug talents` |
| Another class without a tree | the class, `/accord debug` → *Guild builds* (the view calls and their reasons), `/accord debug talents` |
| Talents, loadouts or the game's talent window changed | **at once**: the screenshots before and after, what you opened in Accord |
| A Wowhead link that reads differently from the site | the link (it holds no personal data) and the ranks the site shows |
| An item stuck on *Loading…*, a wrong tooltip or a wrong "you have it" | the item number, where the item is, `/accord debug` → *Builds kit* |
| A slot or stat name in English on an Italian client | the slot or stat |
| A guide that does not arrive | who was online, the time, `/accord debug` → *Sync* on both |
| The `v0.18.0` client errs, misses builds or keeps asking | `/accord debug` → *Sync*, *Store* on both |
| Something badly laid out | a screenshot, the theme, the language, the window, the interface size |

## Known issues of the offline tests at this step

The traffic of the new set was measured in the network simulator (`Tests/test_buildkit.lua`, [SPEC-24 §12.3](../specs/SPEC-24-builds.md#123-estimate-and-measurements)): the **typical use** (27 gear sets, 27 priorities, 15 guides, one player in five opening *Guides*) stays within the caps of [SPEC-09 §7](../specs/SPEC-09-quality-release.md#7-budget-di-traffico-condiviso-m10); the **worst case** (81 full gear sets, 81 full priorities, 40 guides of one officer) goes over them (164.6 B/min of kit messages, busiest client 5381 B/min). The limits stay as written and the worst case is only measured, waiting for the owner's answer ([SPEC-10 Q115](../specs/SPEC-10-risks-open-questions.md)). The real game will tell whether it matters (the [release check](release.md), step 4, S11).

The numbers of the M18.14 run (2026-12-01, the test files of the Builds work and the traffic simulator, not the whole suite, ADR 0012 point 9) are in the pull request of M18.14.

## Result

| Date | Client build | Debug report | Upgrade | Destination | Own trees (exit) | Other classes, R46 | Editor, Wowhead (exit) | Equipment (exit) | Stats (exit) | Guides (exit) | Overview, notices | v0.18.0 mixed (exit) | Nothing changed | Fixes | Look, taint | Remarks |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| | | | | | | | | | | | | | | | | |
