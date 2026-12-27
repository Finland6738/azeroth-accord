# Interface tour

What the Accord window shows, where each page is, and the controls that work the same everywhere.

> **Not verified in the game yet.** The pictures are design previews, not screenshots. See
> [[What is tested, and what is not|Limits#what-is-tested-and-what-is-not]].

## Ways in

| Open Accord with | What it does |
|---|---|
| the **Accord tab** of the guild window (key `J`), the fifth under the game's four | opens the Accord window in place of the guild window |
| the **minimap button** | a left click opens or closes the window; drag it to move it around the minimap |
| `/accord` | the same; every page also has [its own command](Commands) |
| the **AddOn Compartment**, a broker display or a [key binding](Commands#other-ways-to-open-accord) | the same |

Point at the minimap button to read the sync state, the bank requests waiting and the things to do. At the first login
one line in the chat names these ways in, once for your whole account.

![The guild window with the Accord tab selected: a fifth tab under the game's four, the panel with the navigation rail at the left, the menu of pages, the filters and the Roster](../specs/mockups/previews/accord-tab-roster.webp)

![The same screen with numbered notes: the tab, the sync state, the navigation and the menu of pages, the filters, the sortable columns, a row, and Pop out](../specs/mockups/img/01-accord-tab.webp)

*Design previews, not screenshots: drawn from the addon's own layout and texts with invented characters and items
([all previews](https://github.com/Finland6738/azeroth-accord/blob/main/docs/specs/mockups/previews/README.md)).*

### The Accord tab

- The tab shows while your **guild** is the selected community, and not in the small (minimized) guild window. For
  officers it carries a red badge with the bank requests that wait.
- *Settings → Open Accord inside the guild window* keeps Accord **inside the guild window**, which is smaller. While it
  is open the window around it wears Accord's theme; a click on any of the game's tabs brings the game's look and
  content back.
- It opens and closes in combat too, and never changes how the game's tabs work.
- If a game update changes the guild window so much that the tab cannot be placed, it does not appear: use `/accord`.
  `/accord debug` says why.

## The window

![The standalone window: the panel in a window you can move and resize, here on the Likes of the Reputation view](../specs/mockups/previews/window-standalone.webp)

*Design preview, not a screenshot.*

- **Title bar**: the logo, the sync state (for example *3 guildmate(s) with Accord online · updated 2 min ago*),
  **Search all**, the **language** globe, **Guild window** (goes to the game's guild window), the **bug icon**
  ([Send feedback](#send-feedback)) and the close button.
- **Move** it by the title bar, **resize** it from the bottom-right corner. It opens at 1600 × 720 (smaller on a smaller
  screen), always stays on the screen, and remembers its place and size for each character.
- `/accord resetwindow` puts it back to its default size in the middle of the screen. **Esc** closes it.
- The panel is never in two places: a click on the Accord tab while the window is open moves it there, when Accord is
  set to open inside the guild window. **Pop out** moves it back to its own window.

## The panel

Two levels: the **rail** at the left has one icon for each place, and each place has a **menu of pages** beside it.

### The rail

- Point at an icon for its name; click it to go there. The open one is filled, in the theme's accent.
- The small **arrow** at the top of the rail (or *Settings → Appearance → Names in the side bar*) writes the names
  beside the icons. The guild window keeps the icons alone.
- A small **red number** counts what waits there: the bank requests on *Economy*, the things to do on *Home*.
- **Officers** shows only to officers and the Guild Master. **Settings** is at the bottom.

### The menu of pages

- The **row at the top** says where you are. Its arrow closes the menu to icons and opens it again, for each place.
- In a narrow window, and always in the guild window, the menu is **icons only**; the arrow opens it over the page, and
  it closes when you choose a page, with **Esc** or with a click beside it.
- Places with many pages group them under **headings**: click one to close or open it.
- Some pages have views of their own (the Bank's *Tabs*, *Requests*, *Inbox*…): they show under the open page.
- A **dot** marks a page you have never opened.
- Prefer a row of tabs? *Settings → Appearance → Pages of a section → At the top* shows the icons in a row, with the
  name under your mouse.

Accord remembers, for each character, the last page of each place, the headings you closed and the menus you closed to
icons.

### The places and their pages

| Place | Pages |
|---|---|
| **Home** | [Action Center](Action-Center), [Notices](Action-Center#notices), [Announcements](Announcements), [MOTD history](MOTD-History) |
| **Personal** | *Characters*: [My characters, Search, Timers, Progress, To-do, Collections](Personal); *History*: [Over time, Diary](Personal); *Players*: [Played with, Blacklist](Personal) |
| **Guild** | [Roster](Guild-Roster), [Reputation](Likes-and-Social-Index), [Mentors](Likes-and-Social-Index#mentors), [Guild addons](Guild-Addons), [Guild blacklist](Guild-Blacklist), [Public profile](Guild-Discovery#if-you-are-a-member) |
| **Events** | [Schedule](Events), [Group finder](Groups), [Quests](Quests), [Rallies](Events#pvp-and-world-rallies), [Availability](Availability); for who makes official events also [Templates and repeats](Events#templates-and-repeats) |
| **Professions** | [Recipes, Orders, Shopping list, Levelling](Professions-and-Recipes) |
| **Economy** | [Bank](Guild-Bank), [Market](Professions-and-Recipes#the-market), [Goals](Guild-Bank#guild-goals) |
| **Builds** | [Builds, Talent trees, Equipment, Stats, Guides](Guild-Builds) |
| **Raid** | [Season](Season-Roster) (the page [Raid](Raid-and-Loot-Addons) is hidden for now) |
| **Community** | *Guild life*: [Handbook](Guild-Handbook), [Polls](Polls), [Kudos](Kudos), [Legacy](Guild-Legacy), [Sightings](Rare-Sightings); *Games*: [Bingo](Bingo-and-Bounties), [Quiz and Secret Santa](Quiz-and-Secret-Santa) |
| **Officers** | *Open work*: [To review](Two-Versions#for-officers-to-review), [Queue](Guild-Roster#cleanup-review-and-queue); *Members*: [Inactive, Timeline](Guild-Roster#the-officers-pages), [Attendance, Warnings](Events#attendance-and-warnings-officers), [Security](Guild-Security), [Account links](Guild-Security#account-links-to-check); *Recruitment*: [Applications](Guild-Applications), [Trials](Guild-Roster#trials-officers-only), [Public profile](Guild-Discovery#if-you-are-an-officer) |
| **Settings** | [General](Settings), [What I share](Settings#what-i-share), [Key](Your-Key), [Community](Settings#community), [Info](About); officers also [Bring over](Bringing-Over), the Guild Master also [Officers' keys](Your-Key#for-the-guild-master-officers-keys) |

- *Sightings* shows once you switch the rare sightings on, *Secret Santa* while an event is open (always for officers).
- A character **without a guild** has a short rail: **Guilds** ([Guild discovery](Guild-Discovery)), **Personal** and
  **Settings**.

### At the right of the row

| Control | What it does |
|---|---|
| **Search** | filters the open page, where the page can search |
| **Refresh** | reads the page again and asks the guild at once; it shows an hourglass and can be clicked again after 10 seconds. What you typed or chose stays |
| **?** | says in a sentence what the open page is for |
| **Pop out** (guild window) | moves the panel into its own window |

A page whose data has not arrived yet shows what it already has, and the sync line says *loading this page from the
guild*. If a page ever fails to draw, it shows a short message and the others keep working.

## Search everywhere

**Search all** (the magnifier in the title bar, or at the end of the row at the top in the guild window) searches the
whole addon. Type at least two characters; the results come by kind, at most eight in each.

| Group | Finds | A click opens |
|---|---|---|
| Pages | a page by its name, its place or the words of its **?** sentence | that page |
| Members and alts | a member, or an alt by its own name or its main's | the [Roster](Guild-Roster) on that row, with the member card |
| Recipes | a recipe somebody in the guild can craft, with how many | [who can craft it](Professions-and-Recipes) |
| Guild bank | an item the bank holds, in the tabs your rank sees | the [Guild bank](Guild-Bank) list, filtered on it |
| Open orders | a craft order still open | that order |
| Wishlists | an item somebody wishes for | the Market's wishlists, filtered on it |

**Enter** opens the first result; **Esc**, the cross or a second click on the button close the panel. You never see a
page you may not open. In combat only pages are searched.

## Send feedback

The **bug icon** in the title bar (in the guild window, at the right end of the row at the top) shows the two addresses
to copy: GitHub Issues, the main and faster way, and the comments on CurseForge. The game cannot open a web page: click
an address, press **Ctrl+C** and paste it into your browser. For a bug, add the report of `/accord debug`
([[Reporting bugs and feedback|Reporting-Bugs-and-Feedback]]).

## Lists and tables

| You want to… | Do this |
|---|---|
| sort a table | click a column title; click it again to reverse. Rows with nothing in that column go last |
| sort a list without columns | use its **Sort by** button; the same choice again reverses it |
| open a member's card | **left click** a line that is, or names, a member |
| whisper, invite, or see what else you can do | **right click** the line |
| read a cut text whole | hover it |
| scroll | the mouse wheel, the bar at the right edge, or **Page Up** / **Page Down** with the pointer over the table (not in combat) |

Each list remembers its order for every character. A line that is something else (an order, an auction, a poll, a build)
keeps its own left click. A player who left the guild has no card.

## Dates and times

- **Every time is the realm's time**, the clock of the game calendar, so the whole guild reads the same hour. Hover a
  time to see your own too, when your computer's differs.
- **A date** is a moment you plan or look back on; **an age** (*2 h ago*) says how old a piece of information is.
- Dates follow the order of your language, times use 24 hours. **Fields you type into** always take `YYYY-MM-DD` (and
  `YYYY-MM-DD HH:MM`), and exports use that form too.
- Around a change to or from summer time, a time on the other side of the change can show one hour off.

## Buttons, filters and forms

- **The filled button** is the main action of a page; the others are lighter. The same action has the same icon
  everywhere.
- **What cannot be undone asks first**: the button turns into **Confirm**, and a double click does not count.
- **Filters** are check boxes; a choice of one among a few is a row of chips. What is on is **teal**, in every theme.
- **Menus**: **Up** and **Down** move, **Enter** chooses, **Esc** closes the list alone.
- **Forms**: **Tab** and **Shift+Tab** move between the fields; **Enter** in a one-line field presses the main button,
  except where a click is wanted on purpose (creating a group, for example). **Esc** closes the window.
- **Empty pages** say why they are empty and offer the next step.

## The themes

**Nebula**, the dark default, **Aurora**, a light one, and **Accord**, dark with the green and gold of the logo. Choose
in *Settings → Appearance*: only the colours change, at once.

![The Roster in the light theme Aurora](../specs/mockups/previews/roster-aurora.webp)

![The member card in the Accord theme](../specs/mockups/previews/member-card-accord.webp)

*Design previews, not screenshots, with invented characters.*
