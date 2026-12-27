# Issue #755: the menu of pages at the side, in the game

The pages of each place are in a menu at the left of the page, with a setting that keeps them at the top as icons ([SPEC-04 §10](../specs/SPEC-04-ui-guild-tab-shell.md#10-the-side-menu-of-pages-issue-755), [ui-style §9.11.1](../specs/ui-style.md#9111-the-side-menu-of-pages-issue-755), [Interface tour](../wiki/Interface-Tour.md#the-panel)). **None of it has been tried in the game yet.**

**You need:** your own account, alone. Nothing here needs a guildmate. It is in `v1.0.0`, not in a published version: install the copy of the repository first. Take notes of what you see that is not what the *Look at* column says, with the size of the window if it matters (`/accord debug` writes the size and the version).

The previews of the manual ([the menu open](../specs/mockups/previews/side-menu-personal.webp), [as icons](../specs/mockups/previews/side-menu-icons.webp), [the smallest window](../specs/mockups/previews/side-menu-smallest.webp), [the narrow list](../specs/mockups/previews/side-menu-narrow.webp), [the choice](../specs/mockups/previews/side-menu-choice.webp)) are drawings of what should be there.

## 1. The setting

| | Do | Look at |
|---|---|---|
| 1 | `/accord`, then the **Settings** icon at the bottom of the rail, page **General**, card **Appearance** | a choice **Pages of a section**, *At the side* chosen, above *Names in the side bar* |
| 2 | Choose **At the top** | at once, without `/reload`: the menu goes, a row of **icons** takes its place at the top, with the name of the place first and the name of the open page after the icons |
| 3 | Point at an icon of the row | its name in a tooltip |
| 4 | Choose **At the side** again | the menu comes back, with names and headings. The page you were on is still open |
| 5 | Choose **At the top**, then **Restore defaults** of the Appearance card | the choice goes back to *At the side* |
| 6 | Choose **At the top**, `/reload` | still at the top. Put it back to *At the side* for the next parts |

## 2. The menu, open

Open the standalone window (`/accord`) at its default size, then press **Personal** in the rail.

| | Do | Look at |
|---|---|---|
| 1 | Look at the menu | three headings in capitals, **Characters**, **History**, **Players**, with five, two and two pages, each with its icon and name; the open page in an orange pill; no text cut |
| 2 | Click each of the nine pages | the page opens, the pill follows, the row at the top says *Personal* and the page |
| 3 | Click the heading **History** | its two pages hide, the chevron turns; the page you have open stays in sight under its heading if it was one of them |
| 4 | Click it again | the pages come back |
| 5 | Close **Characters** and **Players**, open **Diary**, go to Guild and back to Personal | the closed headings are still closed; the page you opened did not open them |
| 5b | `/reload` | the closed headings are still closed (they are remembered for the account) |
| 6 | Press **Community**, then **Officers** if you are one | Community has *Guild life* and *Games*; Officers has *Open work*, *Members* and *Recruitment*. A place with fewer pages (Guild, Economy, Raid) has no headings |
| 7 | Press **Economy**, **Bank** | the modes of the Bank (*Tabs*, *Requests*, *Log*, *Donations*, *Money*) are **under the Bank page** in the menu, small, one open; there is no second menu inside the page |
| 8 | Click another mode | the pill moves to it; the Bank page keeps the orange name |
| 9 | Try the same on **Guild → Reputation**, **Personal → Progress, Over time, Played with, To-do** and **Economy → Market** | the views are in the menu under the open page; the page shows only the content |
| 10 | Click the open page again | nothing jumps; a page that failed to draw tries again |

## 3. Closing the menu to icons

| | Do | Look at |
|---|---|---|
| 1 | Click the **arrow** before the name of the place (at the left of the row at the top) | the menu closes to a thin column of **icons**, the page grows; a thin line is between the categories; the views of the open page are smaller icons under it |
| 2 | Point at an icon | the name in a tooltip, and, under it, the name of its category |
| 3 | Click an icon | the page opens |
| 4 | Click the arrow again | the names come back |
| 5 | Close the menu in **Personal**, go to **Guild** | Guild still has its menu open: it is remembered for each place |
| 6 | `/reload` | Personal is still closed to icons |

## 4. A narrow window, and the menu over the page

Resize the standalone window to its smallest (drag the corner; the least is 796 × 460).

| | Do | Look at |
|---|---|---|
| 1 | Make the window narrower than about 1100 points | the menu closes to icons **by itself**, and nothing is written for it: widen the window and the menu is open again |
| 2 | At the smallest size | the page is still readable (the Roster has its columns, nothing is over anything else) |
| 3 | Click the **arrow** | the menu opens **over the page**, with names, above the page and its side panels; the page is dimmed |
| 4 | Click a page of the menu | the page opens and the menu closes |
| 5 | Open it again and press **Esc** | only the menu closes; the window stays. A second Esc closes the window |
| 6 | Open it again and click on the page beside the menu | the menu closes and the click does **not** reach the page |
| 7 | Open it, then click a **heading** | the heading closes or opens, the menu stays |
| 8 | Open it on **Bank** and click a mode | the menu stays open while the page has views (so a mode is one opening), and closes when you choose another page |
| 9 | Open it, then press the magnifier (*Search all*) | (*Search all* was removed on 2026-12-27: skip this row) |
| 10 | Open it, then widen the window past 1100 | the menu is a normal open menu again |

## 5. The guild window's panel

Turn on *Settings → Open Accord inside the guild window*, then open the guild window (default key `J`) and the **Accord** tab.

| | Do | Look at |
|---|---|---|
| 1 | Look at the panel | the rail, the row at the top with the arrow, the place and the page, then the menu as **icons**; the page; the sync line at the bottom. Nothing is cut at the right |
| 2 | Click the arrow | the menu opens over the page (see part 4) |
| 3 | Go through every place of the rail | every one has its menu of icons; the pages with a count or a new dot show it on the icon |
| 4 | Choose **At the top** | the row of icons is at the top of the panel; with too many pages the last ones are behind **More**. Back to **At the side** |
| 5 | **Pop out** | the panel moves to the window with the menu in the form that fits its width |
| 6 | Turn *Open Accord inside the guild window* off again if you like | |

## 6. A list that becomes a field in a narrow page

Narrow means under 700 points of page: the guild window, or the standalone window pulled to about 800 wide.

| | Do | Look at |
|---|---|---|
| 1 | **Professions → Recipes**, wide window | the professions are a column of icons at the left of the page, the title above the table |
| 2 | Narrow the window | the column goes; a **field** at the top says the open profession with the number of recipes; its list has every profession; choosing one changes the table. The shopping button is an icon alone |
| 3 | **Professions → Levelling**, narrow | a field with the professions and the level (*47/75*); the ones you have not learned are dimmed. The smallest window still shows the three steps of the route |
| 4 | **Personal → Diary**, narrow | a field with *All characters* and each character, in the class colour |
| 5 | **Guild → Public profile**, narrow (and **Officers → Public profile** if you are one) | a field with the steps and the number of what is still missing; the form starts under it |
| 6 | In each, type something or open a row, then widen the window | what you typed or chose is still there; the column comes back |
| 7 | At the smallest window | nothing is over anything else; there are never three columns side by side (rail, menu, list) |

## 7. The card around the pages

| | Do | Look at |
|---|---|---|
| 1 | Menu **open**, wide window: **Guild → Roster**, **Personal → My characters**, **Officers → Queue** | the page is on a soft card, the same edge in every place, 14 points of room inside |
| 2 | **Economy → Bank**, **Personal → Progress**, **Professions → Recipes**, **Builds**, **Community → Bingo** | one card only, never a card in a card |
| 3 | **Settings** pages | the cards of the settings as before, no extra card around them |
| 4 | Close the menu to icons, or narrow the window | the cards that the shell added go; the pages fill the space |
| 5 | Go from a page with the card to one without, and back | no jump, nothing drawn twice |
| 6 | At the smallest window with the menu open (1100 wide) | the card does not take the room the page needs |

## 8. The last page

| | Do | Look at |
|---|---|---|
| 1 | Open **Personal → Played with**, close the window, `/reload`, `/accord` | it opens on **Played with** (before it opened on the first page of Personal) |
| 2 | The same with **Personal → Blacklist** | it opens on **Blacklist** |
| 3 | The same with a page of **Officers** and of **Community** | each opens on the page you left |
| 4 | Press another place of the rail, then come back | the place opens on the page you left in it |
| 5 | `/accord bank`, `/accord level`, `/accord motd` | each opens its page, and the pill is on it |
| 6 | A link in a notice or a toast (a bank request, an order) | it opens the page and, for the Bank, the right mode |

## 9. The tooltips

| | Do | Look at |
|---|---|---|
| 1 | Menu open, point at a page whose name is cut (*MOTD history*, or *Guild addons* in Spanish) | the whole name in a tooltip |
| 2 | Menu as icons, point at an icon | the name, and under it the category |
| 3 | Row at the top, point at the arrow | *Close the menu* when it is open, *Open the menu* when it is closed |
| 4 | Tabs at the top, point at an icon with a dot or a count | the name, and *new* or the count in the tooltip |
| 5 | Point at **?** | what the open page is for |

## 10. The three themes, and the numbers

| | Do | Look at |
|---|---|---|
| 1 | *Settings → Appearance → Theme*: **Nebula**, **Aurora**, **Accord**, with the menu open | the pill, the open name, its heading and the row under the mouse are in the accent of the theme (orange, blue, gold); the other rows are quiet; you can read everything |
| 2 | The same with the menu as icons and with the tabs at the top | the same colours |
| 3 | With a colour vision mode (*Settings → Appearance*), in Personal | the menu looks the same: it adds nothing of its own |
| 4 | A number on a page (the Bank's *Inbox*, the Action Center) | the red number is on the row; a closed heading shows the sum of what it hides |
| 5 | *Interface size* 130 % and 80 % | the menu still fits; with many rows it scrolls with the wheel |

## 11. How fast it opens

| | Do | Look at |
|---|---|---|
| 1 | Close and open the window five times | it opens without a pause; no stutter the first time you open a page |
| 2 | Click through ten pages quickly | each answers at once; no flicker of the card or the menu |
| 3 | Switch the setting *At the side* ↔ *At the top* three times | it redraws without a freeze |
| 4 | Fights and raids: open and close the window in combat | it opens and closes as before |
| 5 | If anything feels slow | `/accord debug`, copy the **Performance** section, say how many frames per second you had |

## What to send

The part and row numbers that did not look right, the size of the window, the theme, and the `/accord debug` report. Mark as done, in the issue's comment, only what you saw with your own eyes.
