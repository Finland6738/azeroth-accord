# Interface tour

## The Accord tab

Open the guild window (default key `J`). Under the four tabs of the game (Chat, Roster, Guild Benefits, Guild Info) there is a fifth one with the Accord logo: **Accord**. Its tooltip says *Azeroth Accord*.

![The guild window with the Accord tab selected: a fifth tab under the game's four, the panel with the navigation rail at the left, the Guild row at the top with the menu of pages under it, the filters and the Roster](../specs/mockups/previews/accord-tab-roster.webp)

![The same screen with numbered notes: the tab, the sync state, the navigation and the menu of pages, the filters, the sortable columns, a row, and Pop out](../specs/mockups/img/01-accord-tab.webp)

*Design previews, not screenshots: drawn from the addon's own layout and texts with invented characters and items, because the addon has not been run in the game yet ([all previews](https://github.com/Finland6738/azeroth-accord/blob/main/docs/specs/mockups/previews/README.md)).*

- Clicking it opens the **Accord window** in the place of the guild window, which closes: the guild window is too small for Accord's wider tables. The Accord window moves, resizes and remembers where you put it. *Settings → Open Accord inside the guild window* brings back the panel described next.
- With that setting on, clicking it shows the Accord panel over the guild window (its list of communities too), in the colours of the theme, and while it is open **the window around it wears the theme too**: a themed frame with the name of your guild, a themed cross, and the five side tabs as rounded tiles (the open one has a soft filled tile). Clicking any of the game's tabs puts the game's own look back and goes back to its content; closing the window closes the panel.
- When officers have bank requests waiting, the tab carries a small red badge with their number.
- The tab shows only while your **guild** is the selected community, and not in the small (minimized) guild window.
- The panel has nothing protected in it: it opens and closes in combat too, and it never changes how the game's own tabs work: the addon only makes the game's window art see-through while the panel is open and puts it back afterwards.
- If a game update changes the guild window so much that the tab cannot be placed, the tab simply does not appear: use `/accord` for the standalone window, and `/accord debug` says why.

## The minimap button

The button with the Accord logo **by the minimap** opens or closes the Accord window with a left click; drag it to move it around the minimap. Point at it to see the sync state, the bank requests waiting and the things to do. A broker display from another addon shows the same entry. *Settings → Appearance → Minimap button* hides it.

At the first login with Accord one line in the chat tells you the ways in: this button, `/accord` and the Accord tab. It is said once for your whole account.

## The panel

The panel has **two levels of navigation**, the same in the guild window and in the standalone window *(from `v0.13.0`)*:

- **The rail** down the left side: one icon per place of the addon. Point at an icon and its name shows beside it, in the icon's colour. Click an icon to go there. The small arrow button at the top of the rail (or *Settings → Appearance → Names in the side bar*) widens the rail and writes **the name beside each icon**; the same button, now pointing the other way, takes you back to the icons alone. The guild window keeps the icons alone. The open one has its icon filled and in the accent colour of the theme (orange in Nebula, blue in Aurora, gold in Accord); a soft rounded shape shows only behind the icon under your mouse. An icon carries a small red number when something waits there (the bank requests on *Economy*, the things to do on *Home*). **Settings** is at the bottom. Officers and the Guild Master also have **Officers**; members do not see that icon.
- *(new)* The pages of each place are in **a menu at its left**, with their icons and names (*Settings → Appearance → Pages of a section*: **At the side**, the default, or **At the top**). A place with many pages groups them under headings, the **categories**: click a heading to close or open it, and a closed one still shows the page you have open. Personal has *Characters*, *History* and *Players*; Community has *Guild life* and *Games*; Officers has *Open work*, *Members* and *Recruitment*; the other places have no headings.
- *(new)* **The row at the top** says where you are: an arrow, the name of the place and the name of the open page. The arrow **closes the menu to icons** and opens it again (it remembers this for each place). In a wide window (the standalone window opens at 1600 × 720) the menu stays open. In a narrower one, and always in the guild window, the menu is **icons only**, a thin line between the categories and the name in the tooltip, and the arrow opens it **over the page**: it closes when you choose a page, with **Esc**, or with a click beside it. A page with views of its own (the Bank's Tabs, Requests, Inbox…, the Reputation's Likes, Social…, Progress, Over time, Played with, To-do, the Market's Wishlist, Demand and Board) shows them in the menu **under the open page**.
- *(new)* While the menu is open, every page sits on **a soft card**. In a narrow page (under about 700 points, and in the guild window) the lists of **Recipes**, **Levelling**, the **Diary** and the steps of the **Public profile** are **a field at the top of the page** (the professions, the characters, the steps) in place of a column of icons.
- **At the top** *(Settings → Appearance → Pages of a section → At the top)*: one row of tabs at the top of each place, as before, but with **the icon alone** and the name under your mouse, and the open page's name after the icons. The place's name comes first; the open page is bright with a short line under it. A narrow window drops the name of the open page, then makes the icons smaller, and then puts the last ones behind **More**. The views of a page are a menu at the left of the page, as in the old versions.
- At the right end of the row, in both forms and always in the same place: the **Search** box on the pages that have one, the **refresh** icon and the **?** button, which says in a sentence what the open page is for (point at it or click it). Inside a page there is never a second row of tabs: what you see in it is chosen with the filters or a **Show** menu. Where a page has a list of what it shows (the professions of Recipes, the characters of the Diary) the list is at its left, or the field at its top in a narrow page.
- A page with a small **dot** is a page you have never opened; the dot goes the first time you open it (a closed category shows the dot, and the number, of the pages it hides). With the tabs at the top, a page behind *More* says *(new)* in its menu.
- The page you opened last is remembered for each character (the Personal pages *Played with* and *Blacklist* too, *(new)*: before, they were forgotten), and the rail opens each place on the page you left it on. The categories you closed, and the places whose menu you closed to icons, are remembered too.

| Icon | Place | Pages |
|---|---|---|
| Home | **Home** | [Action Center](Action-Center), Notices, [Announcements](Announcements), [MOTD history](MOTD-History) (the last two from `v0.14.0`) |
| Person | **Personal** | *Characters*: [My characters, Search, Timers, Progress, To-do, Collections](Personal); *History*: [Over time, Diary](Personal); *Players*: [Played with, Blacklist](Personal) (the first four from `v0.19.0`, the others from `v0.19.1`) |
| Guild | **Guild** | [Roster](Guild-Roster), [Reputation](Likes-and-Social-Index), Mentors, [Guild addons](Guild-Addons), [Guild blacklist](Guild-Blacklist) (from `v1.0.0`), [Public profile](Guild-Discovery) (from `v0.20.0`) |
| Calendar | **Events** (called *Groups* until the next release) | [Group finder](Groups) (from `v0.18.0` one page: the groups and *Create group*), [Quests](Quests), Rallies (Quests from `v0.16.0`), [Availability](Availability) (in earlier versions it was under Raid); **Schedule** comes first: the guild [Events](Events) (list or month, the card, the line-up); officers also have **Templates and repeats** at the end of the menu (from `v1.0.0`) |
| Construction | **Professions** | [Recipes](Professions-and-Recipes), Orders, Shopping list (these two from `v0.13.0`), Levelling (from `v0.17.0`) |
| Bank building | **Economy** | [Bank](Guild-Bank), Market, Goals (the last two from `v0.13.0`) |
| Wrench | **Builds** | [Builds, Talent trees, Equipment, Stats, Guides](Guild-Builds) (from `v0.18.1`; until then *Builds* was a page of Community) |
| Dragon head | **Raid** | [Season](Season-Roster), [Raid](Raid-and-Loot-Addons); the page Events of the game calendar was there up to `v0.30.0`; from `v1.0.0` the guild [Events](Events) take its place in **Schedule** |
| Celebration | **Community** | *Guild life*: [Handbook](Guild-Handbook), [Polls](Polls), [Kudos](Kudos), [Legacy](Guild-Legacy), [Sightings](Rare-Sightings); *Games*: [Bingo](Bingo-and-Bounties), [Quiz](Quiz-and-Secret-Santa), [Secret Santa](Quiz-and-Secret-Santa) (Polls and Kudos from `v0.14.0`; Legacy to Sightings from `v0.15.0`) |
| Shield | **Officers** (officers only) | *Open work*: Queue; *Members*: Inactive, Timeline ([Guild Roster](Guild-Roster)), [Attendance and Warnings](Events#attendance-and-warnings-officers) (from `v1.0.0`), [Security](Guild-Security) (from `v0.21.0`), [Account links](Guild-Security#account-links-to-check) (from `v1.0.0`); *Recruitment*: [Applications](Guild-Applications) (from `v0.22.0`), Trials ([Guild Roster](Guild-Roster)), [Public profile](Guild-Discovery) (from `v0.20.0`) |
| Gear, at the bottom | **Settings** | [General](Settings), What I share, Community (from `v0.15.0`, in a guild), [Info](About) |

- **Search all** *(new)*: one search over the whole addon, see [Search everywhere](#search-everywhere).
- The **?** icon at the right of the row says in a sentence what the open page is for (hover or click).
- The **refresh** icon, left of **?**, reads the open page again now. On a page about the guild it also asks the other players at once (groups, rallies, new records, the recipe list or guides on screen) without waiting the usual time; it shows an hourglass and can be clicked again after 10 seconds. What you typed or chose stays. Answers come only from members online with the addon; a player on an older version may ignore a second request for groups or rallies within 5 minutes. Without a click the addon asks on its own as before.
- At the right of the row: a **Search** box, while the open page can search (what you type goes to that page; the cross empties it), and, in the guild window, the **Pop out** icon, which moves the panel into its own, larger window.
- In the guild window a thin line at the bottom shows the **sync state**, for example *3 guildmate(s) with Accord online · updated 2 min ago* (the standalone window shows it under its title).
- If a page ever fails to draw, it shows a short message instead and the others keep working; clicking its page again tries again.
- **New in `v0.9.0`:** the [[Action Center|Action-Center]], [[Groups|Groups]] and [[Guild addons|Guild-Addons]] views.
- **From `v0.10.0`**: the [[Season|Season-Roster]], [[Events|Events]] and [[Availability|Availability]] views.
- **From `v0.11.0`**: the [[Raid|Raid-and-Loot-Addons]] and [[Handbook|Guild-Handbook]] views.
- **From `v0.12.0`**: no new tab, but the [[recruitment text|Season-Roster]] in the Season view, the **Trials** page of Officers ([[Guild Roster|Guild-Roster]]), the [[welcome checklist|Action-Center]] and the **Mentors** mode of Reputation (a page of Guild from `v0.13.0`) ([[Likes and Social Index|Likes-and-Social-Index]]).
- **From `v0.13.0`**: the guild's economy: the **Orders** and **Shopping list** pages of Professions ([[Professions and Recipes|Professions-and-Recipes]]) and the **Market** and **Goals** pages of Economy ([[Guild Bank|Guild-Bank]]).
- **From `v0.15.0`**: the **Builds**, **Legacy**, **Bingo**, **Quiz**, **Secret Santa** and **Sightings** pages of Community, and a **Community** page in [[Settings|Settings]]. *Secret Santa* shows while an event is open (always for officers), *Sightings* only after you switch the rare sightings on; pages that do not fit the narrow panel are behind **More**.
- **From `v0.16.0`**: the [[Quests|Quests]] page of Groups.
- **From `v0.17.0`**: the **Levelling** page of Professions and the tracker beside the profession window ([[Professions and Recipes|Professions-and-Recipes]]).
- **Not available yet:** the [[Auction house|Auction-House]] page of Economy is built but switched off in every released version.
- **From `v0.18.1`**: the **Builds** destination, with five pages ([[Guild builds|Guild-Builds]]).
- **From `v0.20.0`**: the **Public profile** page of Guild and of Officers, and for a character without a guild a short rail with **Guilds** (**Discover**, **Find a guild**, which was *Discovered guilds* until `v0.23.0`), **Personal** and **Settings** ([[Guild discovery|Guild-Discovery]]).
- **From `v0.19.1`**: five more pages of **Personal**: **Over time** (gold and time played), **Diary**, **Played with**, **To-do** and **Blacklist** ([[Personal|Personal]]).
- **From `v0.19.0`**: the **Personal** destination, with all the characters of your account ([[Personal|Personal]]); the item tooltips list who holds an item.
- **From `v0.14.0`**: the **Announcements** and **MOTD history** pages of Home ([[Announcements|Announcements]], [[MOTD History|MOTD-History]]) and the **Polls** and **Kudos** pages of Community ([[Polls|Polls]], [[Kudos|Kudos]]).
- **The views of the first release, `v0.8.0`**: **Roster**, **Professions**, **Reputation**, **Bank**, **Settings** (officers also have **Officers**, with the inactive players, the queue of actions to do by hand and the roster timeline: see [[Guild Roster|Guild-Roster]]). The **Roster** view comes with the roster version, and the **Settings** view (see [[Settings|Settings]]; the same page is in the game's settings window) with the release version; see [[Guild Roster|Guild-Roster]]. The **Professions** view (a member's recipe list, opened from the roster) comes with the professions version; see [[Professions and Recipes|Professions-and-Recipes]]. The **Reputation** view (likes, one row per player sorted by likes, with the Like button; your social index; the group map for officers; *Someone new* to play with) comes with the reputation version; see [[Likes and Social Index|Likes-and-Social-Index]]. The **Bank** view (the guild bank tab by tab, its money, a searchable list of items) comes with the bank version (officers also see the number of waiting requests on the tab); see [[Guild Bank|Guild-Bank]].

## Search everywhere

With dozens of pages, **Search all** finds things for you. In the standalone window it is the button with a magnifier in the title bar (only the magnifier when the window is narrow); in the guild window it is the magnifier at the end of the row at the top. A panel opens over the page: type at least two characters.

The results are grouped by kind, at most eight in each:

| Group | Finds | A click opens |
|---|---|---|
| Pages | a page by its name, its place in the side bar or the words of its **?** sentence | that page |
| Members and alts | a guild member, or an alt by its own name or its main's | the [Roster](Guild-Roster) on that row, with the member card |
| Recipes | a recipe somebody of the guild can craft, with how many | [who can craft it](Professions-and-Recipes) |
| Guild bank | an item the guild bank holds (the tabs your rank sees) | the [Guild Bank](Guild-Bank) list, filtered on it |
| Open orders | a craft order still open | that order |
| Wishlists | an item somebody wishes for | the Market's wishlists, filtered on it |

**Enter** opens the first result. **Esc**, the cross, a second click on the button or a place of the side bar close the panel. You never see a page you may not open. In combat only pages are searched; the rest comes back when the fight ends.

The **Search** box at the right of a page is another thing: it only filters the page that is open.

## Send feedback

*(after `v0.17.0`)* The **bug icon**, with the tooltip *Send feedback*, is in the title bar of the standalone window, left of the close button; inside the guild window it is at the right end of the row at the top. It opens a small window that says why your feedback matters and gives the two ways to send it:

1. **GitHub Issues**, the main and faster way: `https://github.com/Finland6738/azeroth-accord/issues`
2. a **comment on CurseForge**: `https://www.curseforge.com/wow/addons/azeroth-accord/comments`

The game cannot open a web page: click an address (it is selected), press **Ctrl+C** and paste it into your browser. For a bug, add the report of `/accord debug` ([[Reporting bugs and feedback|Reporting-Bugs-and-Feedback]]). **Esc** or *Close* closes the window. Not checked in the real game.

## Sorting the lists

- **Every list with columns is a table**: click a column title to sort it, click it again to reverse. The sorted title is in the accent colour with an arrow. Rows with nothing in that column go last; columns that hold buttons have no sort.
- **Lists without columns** (the handbook's pages, the suggested mentors) have a **Sort by** button: choose the order in its menu, and choose it again to reverse it.
- Each list **remembers its order for every character**.

## Clicks on the lines of a table

- **Left click** on a line that is a member, or names one: the [[member card|Guild-Roster]] opens (it stands on the Roster page, so the view changes).
- **Right click**: the line's menu, with what you can do with that line, **Open member card**, **Whisper** and **Invite** (the last two for another member of the guild).
- Lines that are something else (an order, an auction, a post, a poll, a build…) keep their own left click: it opens or chooses the line. When such a line names members, the right click offers their cards.
- A player who left the guild has no card: nothing opens. In the officers' **Review** window both clicks on a character open its menu, without the card.

## Dates and times

- **Every time is the realm's time**, the same clock as the game calendar, so the whole guild reads the same hour. Hover a time to see *Realm time*, with **your own time** when your computer's differs (*Realm time — your time: 20:00*). Notices and a few plain lines, which have no tooltip, add *(realm time)* only when the two differ.
- **A date** is used for moments you plan or look back on (events, closings, history, "updated on"). **An age** (*2 h ago*) says how old a piece of information or a request is.
- Dates are written in the order of your language (`2026-12-03`, `03/12/2026`, `03.12.2026`), times in 24 hours. **Fields you type into** always take `YYYY-MM-DD` (and `YYYY-MM-DD HH:MM`), and exports use that form too.
- Around a change to or from summer time, a time on the other side of the change can show one hour off.

## Buttons, filters and rows

The controls look and behave the same in every view (the rules of Google's Material 3, drawn with Accord's themes):

- **Empty pages** show the picture of their module with a sentence in the middle, and, where there is an obvious next step, its button (*Create group*, *Guild recipes*).
- **Destructive actions ask first**: a button that deletes, removes, cancels or resets something you could not redo with one click turns into **Confirm**; click again to do it (a double click does not count).
- **Icons on the buttons**: the same action has the same icon everywhere (a plus for *new*, a pencil for *edit*, a bin for *delete*, a speech bubble for *Whisper*, a box with an arrow for *open*…). *Cancel*, *Close*, *Next* and *Confirm* have none.
- **Buttons**: the one **filled** button, in the theme's accent, is the main action of a view or of a window (for example *Save* or *Send request*); the others are softly filled, outlined or plain text.
- **Filters** you switch on and off look like **check boxes**: a small square box, an icon when the filter has one, and its name, with no background and no border. A filter that is on has its box filled with a **tick**, and its name and icon in **teal**, never the colour of the main actions (*Online*, *Only mine*, *Show closed ones too*). Switching a filter never moves the others in the row.
- A **choice of one** among a few modes or periods (the tabs of the guild bank, *PvP / World*) is a row of flat chips: the chosen one is filled with teal and shows a check mark, or its filled icon.
- **Menus** (*All classes*, *All activities*, a group's kind) open a list that stands out from the page: a flat box with an outline, the chosen line shaded teal with a tick at its right. With the list open, the **Up** and **Down** arrows move along it, **Enter** chooses, and **Esc** closes the list alone (the window stays open). A line too long for the list shows in full in a tooltip.
- **Keyboard in windows and forms**: **Tab** goes to the next text field and **Shift+Tab** to the one before (both go round, and skip fields that are off). **Enter** in a one-line field presses the main button (*Save*, *Post*, *Send*…) when it is on; in a text of several lines it writes a new line. **Esc** leaves the field or closes the window as before. Where a click is wanted, Enter does not stand in for it: creating a group, importing from Raid-Helper (Enter presses *Check*) and the guild profile editor (Enter confirms the field).
- **Tooltips** have one look everywhere: a dark raised box with a thin border; the first line is the title, in the normal text colour. A line that tells something is done, careful or wrong starts with its icon (a tick, a warning sign, an error sign), so the colour is never the only sign. Items and talents show the game's own tooltip, with Accord's lines under it.
- A choice between a few things (the theme, the font) is a row of joined buttons, the chosen one filled with teal and a check mark. They choose; they never move you to another page.
- **Active controls are teal** in every theme: ticked boxes, chosen chips and buttons, switches that are on, an open menu, and the field you are typing in (with the text you select). Teal is no class's colour, so it never looks like it belongs to a class. Fields, boxes and menus have flat, even outlines at every UI scale.
- The **selected row** of a list (the member whose card is open, the group or the handbook page you chose) is filled with a soft colour of the theme.
- A pointer over a control shades it lightly; a control that cannot be used now is faded.
- **Tables** keep a narrow lane at their right edge for the scroll bar, so the buttons and numbers of the last column are never under it. The bar shows only when there are more rows than fit: **drag** its handle, **click** above or below the handle to move one page, use the mouse wheel, or press **Page Up** / **Page Down** with the pointer over the table (not in combat).

## The themes

The panel comes in three themes, chosen in **Settings → Appearance** (see [[Settings|Settings]]): **Nebula**, the dark default, **Aurora**, a light one, and **Accord**, dark with the green and gold of the logo. They change colours only: every view looks the same in all three, and the choice shows at once. On Aurora the item quality colours are darker so that they can be read on white, and a common item is written in the normal text colour.

![The Roster in the light theme Aurora](../specs/mockups/previews/roster-aurora.webp)

![The member card in the Accord theme](../specs/mockups/previews/member-card-accord.webp)

*Design previews, not screenshots: drawn from the addon's own layout and texts with invented characters and items, because the addon has not been run in the game yet ([all previews](https://github.com/Finland6738/azeroth-accord/blob/main/docs/specs/mockups/previews/README.md)).*

## The standalone window

![The standalone window: the same panel in a window you can move and resize, here on the Likes of the Reputation view](../specs/mockups/previews/window-standalone.webp)

`/accord`, the minimap button, the AddOn Compartment entry, a key binding or **Pop out** open the same panel in a window of its own, in the colours of the theme:

- the **title bar** at the top: the round Accord logo, **AZEROTH ACCORD**, the sync state under it, **Guild window**, **Send feedback** (the bug icon, [below](#send-feedback)) and the close button. **Guild window** is there for every character in a guild: it opens the game's guild window if it is closed (not in combat) and closes this one; with *Open Accord inside the guild window* on, the panel goes back into it. (The addon never opens the game's guild window without your click.)
- under it, the same **rail**, **menu of pages**, row at the top and **Search** box as in the guild window;
- drag the title bar to move the window, and the small mark in the bottom-right corner to resize it. It opens at 1600 × 720 with the menu at the side, 1380 × 720 with the tabs at the top (smaller on a smaller screen) and cannot be made smaller than 796 × 460 (720 wide with the tabs); it remembers its place and size for each character. It always stays entirely on the screen and never grows larger than it: pushed against an edge it stops, and follows the pointer back at once. `/accord resetwindow` puts it back to its default size in the middle of the screen. Esc closes it.

Clicking the Accord tab of the guild window while this window is open moves the panel there and closes the window, so the panel is never in two places. See [[Commands|Commands]].
