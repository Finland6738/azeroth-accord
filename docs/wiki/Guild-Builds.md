# Guild builds

> **New in `v0.15.0`**, and a destination of its own, **Builds**, from `v0.18.1`: before it the builds were a page of **Community**, as described at the end. Nothing of it has been checked in the real game yet (the [in-game check](https://github.com/Finland6738/azeroth-accord/blob/main/docs/checklists/M18-builds.md) is open), and the pictures below are design previews, not screenshots.

Officers keep the guild's advice for every class and spec, for each content (**Raid**, **PvP**, **Questing**):

- the **talent build**, drawn like the game's own talent window;
- a recommended **gear set**;
- the **stat priority**;
- **guides** written in Accord.

Members read them, copy the talent code and see which recommended items they already have. **Accord never changes your talents and never equips an item**: you do that yourself in the game.

## The Builds destination

Open it with the **Builds** icon of the rail (a wrench, after Community), or with `/accord builds`, which opens *Talent trees*. It has five pages, in the menu at the left: **Builds**, **Talent trees**, **Equipment**, **Stats** and **Guides**.

All five share one choice, kept until you log out:

- **the class list**: the rows under the open Builds page in the menu at the left (with the pages at the top, a list beside the page), with the game's class icons in colour, each name in its class colour and the number of builds of each class. The class you choose opens its **specs** under it as smaller rows with small icons (the Guides page also has *All specs* first); The open class is highlighted; the spec you chose is written in teal, and a spec row turns lightly teal under the mouse. In the narrow panel of the guild window it is a menu, and the specs are chips;
- **the content chips**, each with an icon: *Raid*, *PvP*, *Questing*, and *Dungeons* only while the class has an older dungeon build.

Besides the three talent trees, three classes have a spec of their own for builds: **Guardian** (Druid, a bear tank on the Feral tree), **Smiter** (Priest, Holy tree) and **Shockadin** (Paladin, Holy tree). Guildmates on `v0.19` or older do not receive builds written for them.

At the start you see **your class**, *Raid* and **your spec** (the tree with the most points) when it has something there.

### Builds: the overview

![The Builds overview](../specs/mockups/previews/builds-overview.webp)

One card per spec of the class and content you chose, your own spec first (*Your spec*). Each card has four rows:

- **Talent trees**: the points and the title of the latest build (`17/34/0 · Ember Halls`), and `+1` when there are more;
- **Equipment**: *You have 9 of 17*, how many recommended items you have on this computer;
- **Stats**: the first three stats with their relations (`Hit > Strength >= Critical strike`);
- **Guides**: the titles of the guides your client has received.

A spec with nothing in a row says so in words (*No build*, *No gear set*…). Click a row to open its page on that spec.

### Talent trees

![The Talent trees page](../specs/mockups/previews/builds-talent-trees.webp)

The officers' build drawn like the game's talent window: the three trees side by side with the game's own background art and talent icons, each talent with its rank such as `5/5`, the arrows between talents, and the game's tooltip with *In this build: rank 5/5*. Under the trees a bar shows **Level**, **Available**, **Spent** and **Remaining** points. With more than one build for the spec, a menu chooses among them (the latest first).

- **Copy code** opens a box with the code selected: press **Ctrl+C**.
- **Open a code** shows the trees of any Accord code you paste, without saving anything.

When the panel is too narrow for three trees, one tree shows at a time with three chips to choose it.

### Equipment

![The Equipment page](../specs/mockups/previews/builds-equipment.webp)

The recommended gear set slot by slot, in the order of the character window, with the game's item names, qualities and tooltips, the officers' short note of each slot and up to two alternatives. A mark shows the items you have: worn, in your bags, bank or mail, or on another of your characters (the tooltip says which). That mark is worked out **on your computer only** and never sent.

### Stats

The stat priority in the officers' order, with the game's own stat names (in your client's language). Between two stats the relation is written as a symbol **and** in words: `>` *more important than the next*, `>=` *a little more important than the next*, `=` *as important as the next*.

### Guides

![The Guides page](../specs/mockups/previews/builds-guides.webp)

The officers' guides of the class at the left (the chosen spec and those for all specs, the chosen content and those for all content), the reader at the right. Guides are texts written in Accord with headings, paragraphs and lists; they contain **no links** and no web addresses. Your client asks an officer who is online for the guides of the class when you open the page, so the first time a line says *asking*; if no officer is online, you see the guides you received before.

### Notices

A notice tells you when, in the last 7 days, an officer wrote a **new or changed** gear set, stat priority or guide for **your class**, or changed one of its talent builds (new talent builds have their own notice, as before). By default it comes as a chat line and a toast; you can change both, or switch it off, in [[Settings]], under the notices of *Builds pages*. Click it to open the page on that spec. It works whether the Accord window is open or not.

## Searching the builds

The search box at the right of the page bar works on all five pages, and the text stays when you change page. It finds a build by **class, spec, content, author, title, talent, equipment item, stat or guide title**; every word you type must be found. While you search, the class menu lists only the classes with a match (with the number of matches), the spec rows only the matching specs, and the *Builds* page says on each card **why** it matched (for example *Talent: …*, *Item: …*, *Author: …*). The cards are those of the class and content you have chosen. Talent and item names come from your game: one the game has not loaded yet is found a few seconds later.

## For officers

Only the **officers** and the Guild Master write, as for the handbook pages: any officer can edit or remove anything. A member has no edit buttons, and the other clients refuse what does not come from an officer.

- **Talent trees**: **New build** and **Edit** open the trees in edit mode: click a talent to add a rank, right-click to remove one, with **Shift** for all of them. The window follows the game's rules (points per row, prerequisites). Like the game's talent window, the three trees share the window's width, each with its spec's icon, its points on the icon and its name above it, and **Unspent talents** at the top right counts down as you click (51 at level 60). **Save** works only when every point is spent: the line at the bottom says how many are left. Guild members see the builds read only. The trees shrink to fit the window; the note and the code below them are reached with the mouse wheel or the scroll bar at the right. You can also paste an Accord code, click **Use my talents**, or **Import from Wowhead**: paste a link of the Wowhead talent calculator for WoW Forever and Accord reads the class and the ranks from it. The link is never stored, shown or opened.
- **Equipment**: type an item number in each slot, or Shift+click an item link; Accord warns when an item does not go in that slot.
- **Stats**: add the stats in order, choose the relation with the next one, and add a short note to a row (*up to the cap*).
- **Guides**: a title, the spec (or all specs), the content (or all content), an order and the text (`#` heading, `##` smaller heading, `-` list, `1.` numbered list). A text with a web address cannot be saved.

*Remove* asks you to click **Confirm**; *Cancel* does the same when you changed something. If another officer saved the same thing while you were editing, you are told and asked before saving over it. In **What I share** (Settings), officers see a row *Gear sets, stat priorities and guides*: what you write in the Builds pages, never what you own.

## The build code

A talent build is copied as a short code that **only Accord** reads and writes, for example:

```
ACB1.WARRIOR.3f9a.1342.25._.c4
```

- `ACB1` is the version of the format, `WARRIOR` the class;
- `3f9a` is a print of the shape of the class's talent trees: a code made for trees that changed after a game update is recognised and shown as *Made for other talent trees*, without the tree;
- then the three trees: each chosen talent is its place in the tree (1 to 9, then a to z, row by row from the top) and its rank; `_` is a tree without points;
- the last two characters are a check: a character changed while copying is caught (*The code is damaged*).

It is not the code of another addon or of a talent site, and Accord links no website.

## Where the trees and the names come from

Accord reads everything it shows of the game **from the game client**, read only: the shape of the trees, the talent names, icons and tooltips, the tree art, the class and spec icons, the item names and tooltips and the stat names. Nothing of the game is shipped with the addon, so everything follows your client's language. A build of a class whose trees your client does not give shows its code and note only.

For a bug report about the trees, type `/accord debug talents`: it shows the trees as your client gives them (numbers only, no names) to copy, also when Accord cannot arrange them in three trees. Accord repairs the node positions the game gives out of place before it draws the trees.

## Demo

`/accord demo` fills every page with an invented guild: a build for every spec of your class and of one other class, a gear set, a stat priority and two guides per spec, and a dungeon build to show its chip. Nothing is sent or saved, and *you have it* marks two slots for show.

## On an older Accord

Up to `v0.18.0` the builds are a page of **Community** (`/accord builds`): three rows of chips (context, class, spec), a sortable list of the builds with their points, and a sheet with the three trees, **Copy code**, **Open a code**, and for officers **New build**, **Edit** and **Remove**. A notice tells you of a new build for your class. A guildmate still on such a version keeps receiving and writing the talent builds (a *Dungeons* build written there shows under its chip), and nothing of the gear sets, stat priorities or guides.

## Switching it off

The builds are always on for you; only officers can switch them off, for the whole guild, in **Settings**, page **Community**. Switched off, the Builds destination does not show either.
