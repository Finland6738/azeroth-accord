# SPEC-04: The Accord tab and the interface structure

## 1. The tab in the Guild window

The `CommunitiesFrame` has the Chat, Roster, Guild Benefits and Guild Info tabs on the right. Accord adds **a fifth tab** with its own icon ([ADR 0003](../adr/0003-accord-tab-in-the-guild-window.md)).

| ID | Requirement |
|---|---|
| GT-01 | The tab is an addon button, a child of the `CommunitiesFrame`, anchored below the Blizzard tab **lowest as the window draws it**, at the **same measured distance** as between theirs (on Forever the order of the keys is not the on-screen one: correction of 2026-11-26), with the **game's tab frame** (`CommunitiesFrameTabTemplate`) and the Accord logo inside, and a tooltip "Azeroth Accord". |
| GT-02 | It appears only when the selected club is the guild (`C_Club.GetGuildClubId()`), and hides in the window's compact mode. |
| GT-03 | The click opens the **Accord window** where the guild window was (if the player has not already placed it elsewhere) and closes the guild window with `HideUIPanel`, like its close button (owner, 2026-11-26: the guild window is too small). With the setting *Open Accord inside the guild window* (`account.settings.guildPanel`, off by default) it instead shows the Accord panel over the whole interior of the window, community list included, with the content clipped to its edges, and marks the tab as selected; a click on a Blizzard tab hides the panel (observed with `hooksecurefunc` / `HookScript`). |
| GT-04 | The addon does not call `SetDisplayMode` and does not replace Blizzard functions. |
| GT-05 | If the `CommunitiesFrame` changes structure (Compat does not find the tabs) the tab does not appear and the standalone window remains; `/accord debug` reports it. |
| GT-06 | In combat the panel opens and closes normally: it contains no protected actions. |
| GT-07 | As long as the panel is open the Guild window is in the theme (M6.18, `UI/GuildSkin.lua`, [`ui-style.md`](ui-style.md) §3): Blizzard's graphic parts become transparent (alpha restored when the panel closes), a themed frame is drawn behind with the guild name and the cross, the tabs are themed tiles. No Blizzard function is replaced or called (GT-04). |

Implementation (`UI/GuildTab.lua`, M1.8):

- The tab is created when `Blizzard_Communities` (loaded on demand) arrives, or at login if it is already loaded. The button template is Blizzard's (`CommunitiesFrameTabTemplate`) if the client has it, otherwise a plain button with the icon; a missing template gives no errors.
- The anchor is below the last visible Blizzard tab in the order Chat, Roster, Guild Benefits, Guild Info; it updates when one of them shows or hides.
- The panel covers `CommunitiesFrame.Inset` (or a fallback rectangle) a few levels above the window and intercepts clicks. Since M6.12 it is filled with the theme's `bg` colour (a square addon texture, so the corners of Blizzard's area stay covered) and has no title bar; the tab's badge (bank requests) is an `accent` circle with the number in `on-accent`.
- Hooks used, and only these: `HookScript("OnClick" / "OnShow" / "OnHide")` on the four tabs, `HookScript("OnShow" / "OnHide")` on the window, `hooksecurefunc(CommunitiesFrame, "SetDisplayMode" / "SelectClub")`. The offline tests verify that no other Blizzard function or script changes and that the addon never calls `SetDisplayMode`.
- The `guildTab` capability in `/accord debug` says whether the tab is hooked, with which template, or why not.

## 2. The panel

- **Navigation bar and pages (since M13.7, [ui-style §9.11](ui-style.md#911-navigation-two-levels-owner-2026-11-27))**: on the left a vertical bar of icons, one per destination (since 2026-12-01: Home, Personal, Guild, Events, Professions, Economy, Builds, Raid, Community, Officers only for those who can, Settings at the bottom), with the name in the tooltip and the sum of the badges; at the top **a single** row with the destination's name and a tab for each of its pages. Every registered view is a page of its destination (`Shell.VIEW_DEST`); a view with pages of its own (Action Center, Groups, Officers, Settings) gives one tab per page. The page chosen last is remembered as `view` or `view:page`. **Since 2026-12-20 the pages are in a menu at the side, or in the row of tabs at the top for the players who choose it (issue #755, [§10](#10-the-side-menu-of-pages-issue-755)).** What follows describes the tabs at the top and remains true for the row of pages when the player chooses *At the top* (indicator, badge, *More*, with the icon alone and the name in the tooltip); with the menu at the side the pages, their order, counts and dots are the same code (`Shell:PageList`). The guild window, whose panel is narrow, always has the menu closed to icons.
- **The two forms of the rail (issue #845, owner 2026-12-22, [SPEC-10 Q368–Q371](SPEC-10-risks-open-questions.md))**: *icons only* with the name in a tooltip (the default, 64 wide) or *the icon with its name beside it* (`Shell.RAIL_WIDE`, 176 wide, the icons in the same column, a pill behind both under the mouse). The choice is `account.settings.railLabels` (*Settings → Appearance → Names in the side bar*), separate from `pageMenu`, and a button at the top of the rail (`rail.toggle`, the arrow of the pages menu, tooltip *Show the names* / *Hide the names*) writes the same setting, so the two stay in step. Both forms have items 46 tall. The guild window keeps the icons only and has no button (`Shell.RailWide`, `Shell.RailInTab`). A "names on" saved before #845 (the name under the icon) is the same boolean: it now means the names beside the icons.
- **Tabs** at the top (since M6.12; before, it was a navigation on the left): Action Center (since M9.2, order 5, [SPEC-13 §2.4](SPEC-13-action-center-notices.md#24-the-view); hidden while the `actions` switch is off), Roster, Professions, Reputation, Bank, Raid (since M11.7; `raid` switch of `Core/Features.lua`, turned on in M11.8), Handbook (since M11.3, order 55, [SPEC-15 §5](SPEC-15-guild-handbook-loot.md#5-the-reader-m113); same switch, with the number of updated pages as a badge), Settings, with the 2 pt indicator under the active tab ([`ui-style.md` §3](ui-style.md#3-the-views-as-tabs)). The tabs of milestones not yet ready do not appear: each view registers itself (`Shell:RegisterView`) when it exists; with no views (M1) the panel shows a welcome text. The view chosen last is remembered per character. A view that raises an error at construction shows an error text in its place and does not remove the others; a new click on its tab retries ([SPEC-09 §5](SPEC-09-quality-release.md#5-polish-and-performance-m63)). A view's count (the pending bank requests) is a badge on its tab, no longer "(n)" in the name. **Excess tabs** (M9.10: with the M9 views they are eight, nine for officers): the space is the width of the bar minus the search box (reserved even when the open view does not search, so the tabs do not move) and, in the Guild window, *Pop out*. If the tabs do not fit they tighten (10 pt per side instead of 16); if they still do not fit, those without room go into the menu of a last tab **More** / **Altro**, which carries the sum of their counts; the active tab always stays on the bar.
- **To the right of the tabs**: the search (name, profession, item), visible while the open view can search, and the text goes to that view; there is a single box, and the Shell remembers the text **of each view** and puts it back on page change (review 2026-12-02, UI-02: before, it showed the previous page's text). A view that changes its own search by itself uses `Shell:SetSearchText(id, text)`; in the Guild window the **Pop out** button that opens the same view in the wider standalone window. **Sync status** (last update, members with the addon online): in the Guild window in a thin row at the bottom of the panel, in the standalone window under the title.
- **The *Refresh* button** (issue #569), to the left of **?** on every page (`Shell:RefreshPage`). It redraws the page without rebuilding it (what has been typed or chosen stays). On a guild page it also asks right away, without the usual waits: the member list, `HELLO` (`Sync:SendHello(true)`, at most one a minute: `Transport.RATE.HELLO_CLICK`), and what the page asks for itself (`def.onRefresh`: `GASK`, `RASK`, the open recipe list, the *Played with*); it forgets the waits of `RequestSet` and of the guides. During the request it shows an hourglass and is off for 10 seconds (`Shell.REFRESH_EVERY`, the only protection against repeated clicks), then redraws again. The pages of Personal and Settings, in demo and without a guild only redraw. Automatic requests do not change.
- **Tables**: clickable headers to sort, columns chosen by the player (saved per character), virtual rows (only the visible ones are drawn) for guilds of 1000 members.
- **Source and age of the data** always visible where needed (for example "Bank tab 2 · seen 3 h ago by <name>").

## 3. Standalone window

The same panel in a movable, resizable window, opened by `/accord`, by the AddOn Compartment, by a hotkey or by the Pop out button. It remembers position and size per character (1600 × 720 the first time and at least 796 × 460 with the pages in the menu at the side, 1380 × 720 and at least 720 × 460 with the tabs at the top: issue #755, `Window.DefaultWidth`, `Window.MinWidth`; never wider than the screen; maximum 1600 × 1000; a saved size outside these limits is brought back in), closes with Esc. Since 2026-11-29 (the window "stuck" to the edges in the game) it always stays entirely on screen and never larger than it: it moves by as much as the pointer moves (not with the client's `StartMoving`, which kept the grab point and left it stuck on the edge until the pointer came all the way back), the handle stops at the edges, and the position is saved as the window's centre relative to the centre of UIParent (`{ point = "CENTER", x, y, v = 1 }`), brought back inside the screen on opening, on every scale or resolution change and after a resize; a position saved earlier is converted once to the same point. `/accord resetwindow` brings it back to the default size at the centre. The content is only one and passes from one container to the other: Pop out moves it from the tab to the window; a click on the tab, or **Pop in** in the title bar, brings it back and closes the window (which thus does not stay open and empty). Pop in appears only while the Guild window is open on the guild: the addon never opens Blizzard's window. Without a guild `/accord` says "You are not in a guild." and opens nothing; on leaving the guild window and panel close.

Since M6.12 the window is an addon frame without a Blizzard template ([`ui-style.md` §3](ui-style.md#3-the-views-as-tabs)): theme panel with radius 12 and shadow, 52 pt title bar (round logo, "AZEROTH ACCORD" in Orbitron, sync status below, *Guild window* (before, *Pop in*; since 2026-11-30 always visible to those in a guild, opens the game's Guild window on click: [`ui-style.md`](ui-style.md#3-the-views-as-tabs)), close; it is dragged by the bar), the tabs below, the resize handle at the bottom right with an addon icon.

## 4. Commands

| Command | Effect |
|---|---|
| `/accord` or `/acc` | opens or closes the standalone window |
| `/accord roster`, `professions`, `reputation`, `bank` | opens that view (`professions` opens on the "who can craft" search, [SPEC-06 §2.2](SPEC-06-professions-recipes.md); `reputation` on the likes ranking, [SPEC-07 §2.3](SPEC-07-reputation-social.md#23-likes-interface-uireputationlua-m43)) |
| `/accord raid` | opens the Raid view: the guild's sources and what FDCP publishes (M11.7, [ADR 0022](../adr/0022-integrations-with-raid-and-loot-addons.md)); with the `raid` switch off the command does not exist |
| `/accord handbook [page]` | opens the guild handbook, on that page or on the last one read (M11.3, [SPEC-15 §5](SPEC-15-guild-handbook-loot.md#5-the-reader-m113)); with the `raid` switch off the command does not exist |
| `/accord settings` | opens the Settings view ([§6](#6-settings-m61)) |
| `/accord about` | opens the Info page of the Settings ([§7](#7-information-m615)); `/accord about chat` writes the credits in chat |
| `/accord debug` | diagnostic report in an already-selected box, to copy with Ctrl+C ([SPEC-09 §6](SPEC-09-quality-release.md#6-diagnostics-and-reports-m64)) |
| `/accord <page>` | opens the page with that id, the one used by the Shell (`view` or `view:page`, for example `characters`, `talents`, `officers:queue`), if it is visible (#480). Commands take precedence; the id of a page that is not visible is an unknown command; ids are not translated |
| `/accord help` | list of commands |
| `/accord help <word>` | only the help lines that contain the word (case-insensitive, plain text); if there are none, a line says so |
| an unknown command | **one** line: the error and the invitation to write `/accord help` |

## 5. Style

> **Update (M6.8, [ADR 0021](../adr/0021-interface-follows-the-ecosystem-style-of-fdcp.md)).** The "game" look described below (`UI/Skin.lua`, client templates and fonts) is **replaced** by the style of the FDCP family, specified in [`ui-style.md`](ui-style.md): Nebula, Aurora and Accord themes, views as tabs, title bar in the standalone window, panel with the theme colours inside the Guild window (which remains only observed). The following text describes the state up to M6.7 and is rewritten when steps M6.13-M6.14 are done. **M6.12 done**: the window, the title bar, the tabs and the panel in the Guild window have the new look and §2-§3 describe it. **M6.13-M6.14 done**: all the views too have the new look and `UI/Skin.lua` no longer exists; the text below remains as history of the state up to M6.7.

Look consistent with Blizzard's Guild window (borders, fonts and colours of the client), so the tab looks native. Client icons for classes, professions and items, by fileID or atlas.

**Design previews (M6.6, redrawn in M6.16 and, from `v1.0.1`, on 2026-12-27).** The look of each main view is shown in images drawn from the addon's layout and texts, with original graphics and invented data ([`mockups/`](mockups/README.md)): since M6.16 in the new look (Nebula, some in Aurora and in Accord, plus the Info page), with FDCP's stylesheet and components ([`ui-style.md`](ui-style.md) §8) and a comparison sheet with FDCP's previews. They are not screenshots; each image says so in the strip at the bottom. They are embedded in the wiki and the READMEs.

## 6. Settings (M6.1)

The **Settings** view (`/accord settings`) and an **Azeroth Accord** panel in the game's Settings window (registered at login with `Settings.RegisterCanvasLayoutCategory` and `RegisterAddOnCategory` when the client has them, otherwise there is no panel and `/accord debug` says so) show **the same page**, drawn by a single constructor (`UI/Settings.lua`) with the options and actions in `Data/SettingsModel.lua` (and, for what needs the interface, `UI/SettingsModel.lua`). The page scrolls with the wheel. A change in one of the two shows immediately in the other (`SETTINGS_CHANGED` event on the Bus). The game panel builds the page only when it is shown; its *Defaults* button does nothing, because Accord's options apply as they are changed.

| Tab | Content | Where saved |
|---|---|---|
| Appearance (M6.14) | theme (Nebula, Aurora, Accord), neon effects, animations, the pages of a section at the side or at the top ([§10](#10-the-side-menu-of-pages-issue-755), `account.settings.pageMenu`), font (Accord's or the game's); a change shows immediately and holds for all the account's characters ([`ui-style.md`](ui-style.md) §2) | `account.settings.theme`, `.effects`, `.animations`, `.font` |
| Contacts | BattleTag (read from the game) and typed Discord name; always shared with the guild, no switch (D3) | `account.settings.discord` |
| Main character | the main among the account's characters on the realm (menu); it leads the group in the grouped Roster and in the card | `mains[<realm>]` ([SPEC-05 §3](SPEC-05-roster-alts-contacts.md)) |
| Notifications | `notifyOfficer` (officers only: a chat line for every new bank request) and `notifyDecision` (a line when one's own request is approved, rejected or delivered); both on by default. Turning them off removes nothing from the counter on the tab or from the Bank view. With the `actions` switch the card also has the per-module outputs (chat, box, sound: [SPEC-13 §3](SPEC-13-action-center-notices.md#3-notices-m93)) and the quiet hours ([SPEC-13 §4](SPEC-13-action-center-notices.md#4-quiet-hours-m94), `account.settings.quiet`) | `account.settings.notifyOfficer`, `account.settings.notifyDecision` |
| Roster columns | the columns the table shows and the return to the default ones; the name column cannot be turned off | `char.ui.columns` (per character) |
| Saved data | estimated size of the account, of the character and of the current guild, and for each guild data set the number of records and size (no names) | — |

**Restore defaults (#491, review U-15).** Every card of the *Settings* page that has options (Appearance, language included; Notifications; Roster columns; Saved data) and, in *Community*, every card with player switches and the officers' guild card has the *Restore defaults* button. It puts back only the options of that card, asks for confirmation with a second click (`Widgets.Confirmed`) and is off when everything is already at the default. It never touches the data (contacts, main, absence, saved data, backup). A member does not put back what they cannot change: the officers' notification and the guild switches stay protected. The Notifications card also puts back outputs, types, quiet hours, duration and position of the on-screen notices (with the `actions` switch). The old *Default columns* button of this page has become this one (the Roster's menu keeps it).

**Clearing the guild data** (`GuildKey:Clear`, `SettingsModel.ClearGuildData`: the button in *Settings* was removed on 2026-12-02 at the owner's request, #377; the function and its tests remain, no slash command for now) removes from the current guild's table everything except what **only this computer knows** and the guild cannot send back: the officer's likes keys (`salts`: losing the only copy would allow giving a like already given again, [ADR 0007](../adr/0007-likes-one-per-account-irreversible-anonymous.md)), the memory of the likes given by the account (`likes`) and the `bank` table (history of the money observed at the bank and notices already shown, so a resend is not announced again). It never touches the account token, the characters, the main, the settings, the character's settings or the data of another guild, and refuses itself with the saved data read-only (newer schema). Then it emits `GUILD_CHANGED` again with the same key: the modules reset and restart as after a guild change (HELLO, data request, roster).

**Appearance (M6.14).** The page is a column of cards (`Widgets.Card`) that take the height of what they show, with the **Appearance** card at the top; the yes/no options are switches (`Widgets.Switch`), the Roster columns chips, the main menu `Widgets.Menu`. The Appearance card saves with `SettingsModel.SetLook(key, value)`, which goes through `Config:Set` (`CONFIG_CHANGED`: `UI/Theme.lua` repaints immediately) and emits `SETTINGS_CHANGED(key)`; a refusal (read-only data) is said under the card and the value shown goes back to the saved one. In the game panel the page sits on the theme's `bg` background. `SettingsView.AddPage(id, def)` adds a sub-page next to *Settings* (a pill selector appears from the second: *Info*, M6.15).

### 6.1 What I share (M7.6)

The **What I share** page (`UI/SharePanel.lua`, `UI/ShareModel.lua`) is the second page of the selector, between Settings and Info (`AddPage("share", …)`, order 15). It lists, for each data set that this character publishes, who it goes to, when it goes out and the content of the records the client sent last; the content and the rows are in [SPEC-11 §5](SPEC-11-data-trust.md#5-what-i-share-panel-m76). The page **only shows**: it has no switches, and no Settings page turns off a share (owner, 2026-11-30, [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)).

## 7. Information (M6.15)

The **Info** page (`UI/About.lua`) is the second page of the Settings view, after the options page: it is chosen with the selector (`Widgets.Segmented`) at the top, in both instances (panel view and panel in the game's Settings window), is registered with `SettingsView.AddPage("info", …)` and is built the first time it is shown. `/accord about` opens the Settings view on Info; `/accord about chat` writes the same credits in chat (outside the guild, where the view does not open, it writes to chat in any case).

The page has five cards (width 520, like the Settings, in at most two columns) and scrolls with the wheel. The second, since #451, is *What's new*: the titles of the news of the release, with the icon that opens the news window again (§11.6); the other four are:

1. **The addon**: the logo (`logo_256`, 72 points), the name, the version (the TOC's, "dev" when the TOC is not yet packaged) and two lines on what it does.
2. **Credits**: "Created and designed by Finland" and "Made with the Italian guild NEBULA", with the NEBULA logo (64 points) chosen by the theme, dark in Nebula and Accord and light in Aurora, which follows `Theme.Apply` without `/reload`; below, the note "The NEBULA logo is used with the guild's permission" and, since M13.6, the icons row: Material Symbols Rounded by Google, Apache License 2.0, with the source (`github.com/google/material-design-icons`).
3. **Links**: four read-only boxes to copy (the game does not open web pages): the repository, the issues, the NEBULA page and Ko-fi. A click selects the text; typing in the box puts it back as it was.
4. **Licence and notes**: GPL-3.0, the pointer to `docs/third-party.md` and the notice that the addon is fan-made and is neither made by nor affiliated with Blizzard Entertainment.

Every word is a localization key (enUS and itIT); the names "Finland" and "NEBULA" and the links are constants of the file, passed as arguments. The TOC has `## X-Credits` and `## X-Website`. Only facts decided by the owner (PR #58): no real name, no e-mail address. Test: `Tests/test_ui_about.lua`.

## 8. First start, news and the minimap button (#451)

From the review of 2026-12-02 (U-01, U-02, I-01, D-01; owner's decision of 2026-12-03: before v1.0.0). Code: `Data/FirstRun.lua`, `Data/Updates.lua`, `UI/Minimap.lua`.

### 8.1 The welcome line

- At the **first login with Accord** a line in chat, 5 s after login: where to find it (the Accord tab of the guild window, `/accord`, the button near the minimap). It also holds without a guild.
- **Once per account**, not per character: whoever read it with one character knows where the addon is with all of them.
- "First" means that before this load there was no saved data (`Config.fresh.account`). Whoever was already using Accord does not receive it: they get the what's-new notice (§8.3). `account.welcome` = `false` while the line is still to be said, `true` after; if the player leaves before, the line arrives at the next login.

### 8.2 The officers' row in the Action Center

- Provider `setup` (*Setup*), a single row *Set up Accord for your guild*, urgency 2, only for officers and the Guild Master, never in demo.
- The row opens the **next** of the three setup pages and names it in the detail: *Officers > Public profile* (`discovery` switch), *Season* (the season roster source, `season`), *Settings > Community* (`community`).
- A step is done when this account has opened the page (§8.4) or when the guild already has the datum (the public profile record; the sources record).
- The row disappears when no step remains, when the guild has **both** the profile **and** the source chosen (another officer already did it), or with *Done*: the choice holds **for that guild** (`GuildKey:Data().setupDone`).

### 8.3 The news after an update

- `account.seenVersion` is the last release whose news the account has learned. A new installation receives it immediately, without a window. When the running release is higher (or missing, for whoever updates from an earlier version), **the news window opens once** ([§11](#11-the-news-window-issue-753)): it was a notice, `update.whatsnew`, until issue #753, a chat line and a toast that opened *Settings > Info*.
- It waits for a quiet moment as the notices do (login window, quiet hours, combat; §11.3), has the switch *Tell me the news after an update* and needs a guild, like all the notices (the window is asked for by the check of the notices, `Updates:WhatsNew`).
- A build installed from a checkout (`vX.Y.Z+dev`, `tools/install_addon.py`) also counts, like the release `X.Y.Z`; `@project-version@` and the builds between two releases do not.
- The news is data in the addon, `Data/ReleaseNews.lua` (the pieces of the last three releases, their words in the nine locale tables), shown by the window and, as a list of titles, in the second card of *Info*, *What's new*. It is rewritten at every release ([RELEASING](../RELEASING.md)).

### 8.4 The dot on pages never opened

- Every page never opened has a **dot**: at the top right of its tab (the small badge, `accent` colour), which moves nothing; the counter, when there is one, takes its place. Behind *More* the menu entry says *(new)* and *More* has the dot. In the menu at the side the dot is at the right of the row, at the icon's corner as icons, and a closed category shows the dot (and the sum of the counts) of the pages it hides (§10.2).
- The dot goes away at the **first opening** of the page, with the window visible. `account.seenPages[key]`, per account. A destination with a single page has no tabs and so no dots; the side bar has none. There is nothing to set.

### 8.5 The minimap button and the broker object

- A **LibDataBroker** object of type `launcher`, `AzerothAccord`, with the logo (`Media/logo_64`, [ui-icons §5](ui-icons.md)), and its **LibDBIcon** button on the minimap, draggable.
- The **left click** opens or closes the Accord window; the other buttons do nothing. The tooltip is that of the addon compartment (`Shell.FillTooltip`): hint, sync status, pending requests, things to do.
- *Settings > Appearance > Minimap button* (`account.settings.minimapButton`, on) hides it. The position is in `account.settings.minimap.minimapPos`.

Test: `Tests/test_first_run.lua`. To verify in game: position and dragging of the button, the news toast at login.

## 9. Global search (#486, review U-03)

The window has about 48 pages for a member and 55 for an officer and the bar shows only icons. The global search is **a single place** to type to find anything.

### 9.1 Where it is, and why

A **separate button** with the magnifier (`search`), *Search all*, which opens a panel above the page. In the standalone window it is in the title bar, to the left of the globe (with the label; under 920 pt of width the magnifier alone); in the Guild window, which has no title bar, it is the icon at the end of the row at the top (the one that has the tabs or the arrow of the menu), between *Detach* and the globe. Reasons:

- the search box of the tabs row **filters the open page** and every view remembers its text (UI-02): making it global would remove that filter, or give it two meanings depending on the page;
- a second box in the tabs row would take space from the tabs, already tight;
- the title bar already hosts the actions that hold for the whole addon (language, report a problem, Guild window), and the tabs row the same in the Guild window;
- an entry in the navigation bar would be a new destination, which requires the owner's consent.

### 9.2 The panel

It covers the tabs row and the body; the navigation bar remains. It contains a title, the cross, a field (which takes the keyboard), a note row and a table of results. It closes with Esc (the first Esc closes the panel, not the window), with the cross, with a second click on the button, by choosing a page from the bar or by closing the window. The text is remembered until the guild changes or the session ends.

The search starts **0.2 s after the last key** (`GlobalSearchView.DEBOUNCE`), from 2 bytes up (a Latin letter is little, a Chinese character is enough), without distinguishing case and accents; a pasted item or spell link counts as its name. **Enter** opens the first result.

### 9.3 The results

Grouped by type, in this order, **8 rows per group** and then *+N more*. The group title carries the total. Within a group: same name, then name that starts this way, then name that contains all the words, then the rest.

| Group | What is found | Click |
|---|---|---|
| Pages | the translated name of the tab; then the name of its destination; then (from 3 bytes) the words of the page's help sentence, which act as **keywords** in the nine languages | opens the page |
| Members and alts | the character's name, or that of its main (so its alts are found), also alts outside the guild | the Roster on its row, with the card open (for an alt outside the guild, the card of an account character that is in the guild). The Roster's search and filters are removed only if they hide the row. The right click gives card, whisper, invite |
| Recipes | the recipes that someone in the guild knows (the *who can craft* index), with how many crafters | *Who can craft* with that name |
| Guild bank | the items in the snapshots that one's rank can see, with the quantity | the Bank, requests list, filtered on that name |
| Open orders | the ordered recipe, with who orders and who crafts | the Orders page on that order |
| Wish lists | one row per item, with who wants it or how many | the Market, *Wishlist*, filtered on that name |

**Who sees what.** The pages come from the same list as the navigation bar, so an officers' page never appears to a member. A group appears only while the page it opens is visible (switch off, no guild: nothing). Nothing is asked or sent.

### 9.4 Performance

Each type is read once and kept until its data changes (Bus events) or the panel reopens: a key only filters. Recipes use the index of `Data/Crafters.lua`; icons and names are asked only for the rows shown. **In combat only the pages are searched** (a note says so) and the rest returns at `PLAYER_REGEN_ENABLED`. Item names that the client has not yet loaded are requested and the search repeats when they arrive.

Code: `Data/GlobalSearch.lua`, `UI/GlobalSearch.lua`. Test: `Tests/test_global_search.lua`. To verify in game: layout and widths in the nine languages, the title bar at the minimum width, the timings with a large guild. Choices to confirm: [SPEC-10 Q269](SPEC-10-risks-open-questions.md).

## 10. The side menu of pages (issue #755)

> **Approved by the owner on 2026-12-20, with every recommended answer. Built: steps 1 to 6 of §10.6** (the widget, the shell with the setting,
> the views in the menu, the lists in a narrow page, the card around every page), **and step 6, the manual** (wiki, README, previews, `docs/checklists/issue-755-side-menu.md`). Not tried in the game. The look and the
> widths are in [ui-style §9.11.1](ui-style.md#9111-the-side-menu-of-pages-issue-755), with the images. The answers:
> [SPEC-10 Q300 to Q304](SPEC-10-risks-open-questions.md).

A vertical menu at the left of the page, in place of the row of tabs and of *More* for the players who choose it (owner, 2026-12-20:
a setting of *Appearance*, `account.settings.pageMenu`, `"side"` or `"top"`; a choice of look, as the theme, so [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md) stays). With `"top"` §2 stays true, but the tabs show only their icon and have the name in the tooltip (owner, 2026-12-20).
Before anybody chooses it is `"side"`, also for who updates; the news of the release say where to change it (Q304). Every destination has the same menu. The rail, the destinations, the ids of the pages and the saved data do not change.

### 10.1 The pages of each destination

Read in `UI/Shell.lua`, in the `RegisterView` calls and in the `AddPage` calls at `f5ce97f4`, with the published switches on. Inside a category the
order is the one of today, and `Shell:PageList` gives the pages in this order to the menu and to the tabs, so there is one order only (some tabs of Personal, Community and Officers change place): the first row is the page that a destination
opens the first time (for Officers *To review* or *Queue*, today *To review* or *Inactive*). In brackets the views that go under the page (Q300).

| Destination | Category | Pages | Number |
|---|---|---|---|
| Home | none | Action Center `actions:inbox`, Notices `actions:notices`, Announcements `news`, MOTD history `motd` | 4 |
| Personal | Characters | My characters `characters`, Search `search`, Timers `timers`, Progress `progress` (Reputations, Currencies, Quests), To-do `todo` (Tasks, Reminders) | 9 |
| | History | Over time `overtime` (Gold, Time played), Diary `diary` | |
| | Players | Played with `partners` (Partners, Graph, Statistics), Blacklist `blacklist` | |
| Guild | none | Roster `roster`, Reputation `reputation` (Likes, Social, Bonds for officers, Someone new), Mentors `mentors`, Guild addons `addons`, *Guild blacklist* `gblacklist` (after Guild addons, only while the switch `guildblacklist` is on: [SPEC-31 §8](SPEC-31-shared-blacklist.md#8-pages-and-words-q322-q324), M33.2), Public profile `profile` | 5, then 6 |
| Events (`groups`) | none | Group finder `groups:list`, Quests `quests`, Rallies `rallies`, Availability `availability`. *Schedule* `schedule` first, while the switch `schedule` is on (on since M32.7b) and the guild is on the new engine ([SPEC-30 §9](SPEC-30-guild-events.md#9-pages-and-flows), M32.4); *Templates and repeats* `repeats` last, for who may make official events (M32.10, built with the switch off) | 4, then 6 |
| Professions | none | Recipes `professions`, Orders `orders`, Shopping list `shopping`, Levelling `levelling` | 4 |
| Economy | none | Bank `bank` (Tabs, Requests, Inbox for officers, Log, Donations, Money), Market `market` (Wishlist, Demand, Board), Goals `goals` | 3 |
| Builds (`build`) | none | Builds `build`, Talent trees `talents`, Equipment `gear`, Stats `stats`, Guides `guides` | 5 |
| Raid | none | Season `season`, Raid `raid`. *Events `events` went away with M32.7b (merged after M31.4 and `v1.0.0`): `events` is an alias of `schedule`* | 2 |
| Community | Guild life | Handbook `handbook`, Polls `polls`, Kudos `kudos`, Legacy `legacy`, Sightings `rares` | 8 |
| | Games | Bingo `bingo`, Quiz `quiz`, Secret Santa `santa` | |
| Officers | Open work | To review `officers:toreview` (new engine), Queue `officers:queue` | 8 (9 with the new engine), then 11 |
| | Members | Inactive `officers:inactive`, Timeline `officers:timeline`, Security `officers:security`, Account links `officers:accounts` (#520, [SPEC-05 §7](SPEC-05-roster-alts-contacts.md#7-account-links-to-check-520)). *With the guild events, only while the switch `schedule` is on: Attendance `officers:attendance` after Timeline (M32.8); Warnings with M32.9* | |
| | Recruitment | Applications `officers:applications`, Trials `officers:trials`, Public profile `officers:profile` | |
| Settings | none | General `settings:settings`, What I share `settings:share`, Key `settings:key`, Officers' keys `settings:officerkeys` and Bring over `settings:changeover` (new engine), Community `settings:community`, Info `settings:info` | 4 to 7 |
| Guilds (no guild) | none | Discover `discover`, Discovered guilds `discovered`, My applications `applications` | 3 |

Pages that show only with a switch off keep their place: `builds` (Community, *Guild life*) without `buildkit`; *Post a group* `groups:form` and *My group*
`groups:mine` (Events) without the group finder of M18. Who may see a page is decided as today; a page that does not show has no row.

- **A destination has categories from seven pages on that a published version shows.** Under that number a flat list is quicker to read. The table of the
  categories is data (`Shell.CATEGORIES`), not a count made while the addon runs, so a menu does not change shape when a switch
  changes. Settings stays flat: three of its pages belong to the new engine, and one of them goes away after the change-over.
- A category without a visible page has no heading. If only one is left, its pages show without a heading (Community with the games off).
- A view without a category goes at the end, without a heading, and a test fails: nothing can get lost.
- Pages inside a page (Officers, Settings, the Action Center, the old group finder) are rows like any other, as they are tabs today.

### 10.2 What it does

- **Categories.** All open the first time; several can be open. A click on the heading closes or opens one. A closed
  category **keeps the open page in sight** under its heading, so one always sees where one is (with its views, if it has some: the pill is never lost), and opening a page from
  anywhere does not change what the player closed. As icons there are no headings: all the pages show.
- **Views of a page** show only under the open page, at the view seen last. A click on one shows it.
- **A click on the open page** does what a click on the open tab does today: it builds again a view that failed, runs `onTabClick` (Recipes goes back to the
  guild's recipes) and leaves the pill and the view where they are.
- **Counts.** A page has its own; a closed category the sum of the pages that it hides; a page whose views show leaves the
  count to the view (Bank: *Inbox*), and takes it back when they do not. The rail keeps its sum. The dot of a page never opened (§8.4) follows the same rule.
- **The button** at the start of the row at the top closes the menu to icons and opens it; its tooltip says which.
- **Over the page** (a narrow panel): the button opens the menu above the page, over its side panels and under the global search. It closes with a page
  chosen, but stays while the chosen page has views, so that *Bank → Requests* is one opening; with Esc (`Widgets.HoldEscape`: the first Esc closes the menu,
  not the window); with a click beside it, which does not reach the page; and by itself when the panel passes 1100 points,
  moves to the other window or hides, when a page or another destination is opened from anywhere else and when the global search opens. A click on a category does not close it. The row at the top is covered too: a click there closes the menu first, and only its button answers.
- **A destination with one page and no views** shows no menu and no button. Today there is none.
- The whole list scrolls if it is too long (wheel and bar, `opts.scroll`), after the gaps and then the rows got smaller, and the open page is brought into view.
- The strip of the demo and the panel of the global search stay as they are; the global search covers the menu too, as it covers the tabs today.

### 10.3 What is remembered

| What | Where | Until |
|---|---|---|
| at the side or at the top | `account.settings.pageMenu` | changed in Settings; *Restore defaults* of the Appearance card puts it back |
| the categories the player closed | `account.settings.menuClosed["<destination>:<category>"]`, only the closed ones | changed by hand |
| the menu closed to icons, for each destination | `account.settings.menuIcons["<destination>"]`: the Roster can have the room while Personal keeps the names | changed by hand; a narrow panel does not write it |
| the last page | `char.ui.lastView`, as today | |
| the last page of each destination, the last view of each page | as today, for the session | |

New keys with a default; nothing is converted, and an older version ignores them.

### 10.4 Every way in

| From | Today | With the menu |
|---|---|---|
| `/accord <page>` and its older words | `Shell:OpenView` | the same; ids and `Shell.ALIASES` unchanged |
| global search (§9) | `Shell:PageList` | the same list; the name of the category is a word that finds the page, as those of its help sentence |
| notices, toasts, Action Center, login summary, links in pages | `OpenView`, `View:Open(mode)`, `Shell:PageShown` | the same; a link to a view (Bank, *Requests*) moves the pill to that view |
| rail | `Shell:SelectDest` | the same: the page seen last |
| last page at login, an id of before M13.7 | `Shell:DefaultKey` | the same |
| minimap button, compartment, key binding, floating icon | `Shell:Toggle`, `OpenView` | the same |
| page key bindings (#511): the Action Center (`actions`), the Group finder (`groups:list`), My characters (`characters`), Search (`search`) | `AzerothAccord_OpenViewBinding(key)` → `OpenView(key)` | the page, in the window (or the panel) |

**Page key bindings (#511, review I-16).** `Bindings.xml` has four more entries next to the toggle, in the same *AddOns → Azeroth Accord* group of the game's keybindings list, **unbound by default** (the player picks the key; nothing is ever bound for them). Each calls `AzerothAccord_OpenViewBinding(key)` of `Core/Init.lua`, which is `OpenView` as `/accord <page>` does: it opens Accord's own window, whose frames are not protected, and calls no secure function (a key press during combat opens the window like the toggle does). Their names (`BINDING_NAME_AZACCORD_*`) come from the `BINDING_*` keys of the locale tables and follow the language choice like the toggle's (`Locales.RETRANSLATE_GLOBALS`). Out of a guild with no home page the key says what `/accord` says. The commands of the same review item (M-22, `/accord <page id>`, one line for an unknown word, `/accord help <word>`) were already built by issue #480 and are not changed.
| without a guild | Guilds, Personal, Settings | the same three, with the same menu |
| the game's Settings window | its own selector | unchanged: it has no shell |

### 10.5 Keyboard

Nothing is added. A menu that took the arrows or Enter while the pointer is over it would take them from walking and
from the chat. The global search (§9) is the way to reach any page with the keyboard alone, and Esc closes the menu over the page.

### 10.6 Steps

Each is one pull request. None touches the sync engines or shared data, but nothing is installed in the game before the trial of M31.3 ends.

1. **The widget. Done (2026-12-20, branch `step/755-1-side-menu-widget`; the options are in §10.6.1).** `Widgets.SideMenu`: headings that close, the colours of ui-style §9.11.1 for the menu that asks for them (the page whose view is open too), the dot of a new page, the click on the open row. The other side menus and the shell do not change. Nothing visible changes in the game: no view asks for the options yet.
2. **The shell. Done (2026-12-20, with step 3 in one pull request, branch `step/755-2-3-side-menu-shell`; what was built is in §10.6.2).** `Shell.CATEGORIES`, the setting and its card, the menu beside `buildTabs` (one of the two shows; a change of the setting redraws the shell without `/reload`), the three forms, what is remembered, counts and dots, the new least width and the new default width of the window (1600, Q302); the category names in the nine languages; the comments of `UI/Shell.lua`. The tabs, *More* and `TabReserve` stay; `Widgets.Tabs` gets the icons alone with a tooltip (`opts.iconOnly`), and the open page's name after them.
3. **Views into the menu (Q300). Done (2026-12-20, with step 2).** A view tells the shell its `sections()` and shows its own menu only with the tabs at the top; Bank, Reputation, Progress, Over time, Played with, To-do, then Market (and, since 2026-12-26, issue #879: the professions of Recipes and Levelling, the classes of the five Builds pages, the characters of the Diary; the row may carry `texture`/`atlas`, `note`, `rgb`, `tip`, `dim`, `divider`), whose three views need an icon each from the atlas (ui-icons: *Wishlist* `star`, *Demand* `analytics`, *Board* `storefront`, the icon that the board's notices already have).
4. **Lists in a narrow page. Done (2026-12-20, with step 5 in one pull request, branch `step/755-4-5-narrow-lists-and-card`; what was built is in §10.6.3).** Recipes, Levelling, Diary and the steps of the public profile become a menu in the toolbar under 700.
5. **The card around every page (Q303). Done (2026-12-20, with step 4; §10.6.3 and §10.8).** Drawn by the shell in one place; a page with cards of its own has none.
6. **The manual. Done (2026-12-20, branch `step/755-6-manual`).** The wiki (`Interface-Tour.md`, every page that said where to click, `Settings.md`, `FAQ.md`, `Home.md`) with *(new)* for what is in no published version; `README.md`; `ui-style.md` §3, §9.11 and §9.11.1; §2, §8.4 and §9 here; SPEC-30 §9.1; the previews that the wiki and the README use, drawn again with the menu at the side (`tools/mockup_sidemenu.py`: `shell_inner`, used by `tools/mockup_lib.py` for the panel and by the Bank, Reputation and Builds scenes); the checklist [`docs/checklists/issue-755-side-menu.md`](../checklists/issue-755-side-menu.md). The previews of the guild events (`events-*`, not built then) keep the row of tabs: they are not in the manual.

#### 10.6.1 The widget as built (step 1)

`Widgets.SideMenu(parent, onSelect, opts)` with **`opts.pageMenu = true`** is the menu of pages; without it the widget is exactly the side menu that the Bank and the others have (a test builds the same items with and without the option). The widget shows no word of its own: names, the tooltip's *new* and the button's tooltip come from the caller, so this step adds no locale key and no icon (`expand_more` and `chevron_right` of [ui-icons](ui-icons.md) already mean *open* and *closed*).

| Option or call | What it does |
|---|---|
| `opts.pageMenu` | 208 wide (`Widgets.PAGE_MENU_WIDTH`, `opts.width` still wins); the list scrolls by itself (`opts.scroll` is implied); as icons always 64 wide (`SIDE_NARROW_SCROLL`) |
| item `heading = true`, `text` | a category: a row of 28 (`SIDE_HEAD_ROW`), the name in capitals (`ns.Normalize.Upper`, so accents and Cyrillic too), `expand_more` or `chevron_right` at the left, 2 more points of room above it unless it is the first row |
| item `group = <heading id>` | the page belongs to that heading, wherever it stands in the list; an item without `group` is never hidden. **A heading without a page does not show** |
| item `closed = true \| false` on a heading | sets its state; without the key the widget keeps what it has (what the player closed survives a new `SetItems`) |
| `opts.onToggle(id, closed)` | told after a click on a heading, once the menu is drawn again. Saving the state is the owner's (step 2: `account.settings.menuClosed`) |
| `:SetClosed(id, bool)` (silent), `:IsClosed(id)`, `:ClosedIds()` (a copy), `:Toggle(id)` (what a click does) | the state, taken and given |
| item `parent = <page id>` | a view: a child row (28, indent 16, icon 16, *Label medium*) shown only while its page is open or holds the open view. The pill is on the open view and the page has no pill; its name and icon are `accent-text` and the icon is filled |
| item `badge`, `new = true` | the count (red, `99+` over 99) and the dot of a new page (the small `accent` badge); the dot is at the right of the row, at the icon's corner as icons, and never over a count. The widget never clears it |
| a closed heading | shows the sum of the `badge` of the pages it hides and the dot if one of them is `new`; the open page (and its views) stays in sight under it and is not counted. A **view's** count is added to nobody: the owner puts the count on the page when its views do not show |
| `opts.onReselect(id)` | a click on the open row (a page or a view); no `onSelect`. A click on the page whose view is open is an ordinary choice of that page, and the owner answers with `SetItems(items, view)` |
| `:SetNarrow(true)` | no headings, every page shows (also of a closed heading), the open page's views too, and a line (the `divider`) where one category ends; the tooltip is the item's `tip` (or its name) and, under it, the name of its category |
| `:Items()` | the items last given, all of them; `.ids` and `.buttons` are the rows that show |

Colours, the three themes and every colour-vision mode: **the open row** is the `secondary-container` pill with name and icon in `accent-text`; **under the pointer** (and a heading too) name and icon in `accent-text` and a layer of the same colour, `Widgets.SIDE_TINT`, none on the open row; **a heading** is `accent-text` when it holds the open page, else `text-2` open and `text-3` closed; the others `text-2`. Every colour is a token, so `Theme.Apply` repaints it; none is a colour-vision token (the count badge is, and changes as in every list), so the menu is the same in the three modes and **adds no mark**. The widget takes **no key** (§10.5): no arrow, Enter or Esc.

Choices that the specification left open, taken from ui-style and the existing widgets: the heading's chevron is 16 points at the left and its name starts at 32 (the Bank's rows have the icon at 24 and the name at 46); a heading under the pointer is orange with the same layer as a page, because it is clickable; the dot of a heading that hides a new page uses the dot of a page, and goes away under a count as the dot of a tab does; in the narrow form the line is also drawn before a page without a category that follows one with a category.

#### 10.6.2 The shell and the views as built (steps 2 and 3)

| What | Where |
|---|---|
| the choice | `account.settings.pageMenu` (`Config.PAGE_MENUS`), `Shell.MenuAtSide()`, *Settings → Appearance → Pages of a section*, a segmented choice above *Names in the side bar*. `Shell:PageMenuChanged` draws the window again; a page with views also draws itself again (`Shell:RedrawPage`), because its own menu comes or goes. `Window:ApplyPageMenu` changes the least and the default width |
| the form | `Shell:Arrange`, run **before** the view is built or shown: it reads the pages once, decides *open*, *as icons* or no menu (`content.menuForm`; `menuForced` when the panel is narrow) and anchors the menu and the page only if something changed. So a page is never laid out twice. The limit is 1036 points at the right of the rail (`MENU_OPEN_MIN`): a panel of 1100, or 1116 with the names in the rail |
| the rows | `Shell:DrawMenu`, from `Shell:PageList`, the counts, the dots and the views. It compares what it would show with what shows, and does not touch the widget when nothing changed |
| over the page | a frame named `AzerothAccordPageMenu` under the menu: the scrim, the click beside it, Esc. `Shell:ToggleMenu`, `Shell:CloseMenu` |
| the row at the top | `Shell:DrawWay`: the button, the destination, the page; as icons *category · page · view*. The category is left out when it has no room; a view with the same name as its page (To-do and Tasks, in four languages) is said once |
| the views of a page | a view registers `sections()` (the list and the open one, a plain read that runs before the view is built) and `showSection(id)`; its own menu goes through `Shell.OwnMenu`, which hides it at the side and gives its room to the card; it calls `Shell:SectionsChanged(id)` when it has drawn itself |
| the counts | a page's count less those of its views that show: the Bank's is on *Inbox*, and nothing is counted twice |
| the tabs at the top | `Widgets.Tabs` with `opts.iconOnly`; when the room is short: the name of the open page goes, then 48 becomes 40, then *More*, with icon and name (`Widgets.Menu` items take an `icon`) |

**The least width of the content.** A page with views counted its own menu in the 700 points under which it shows less. At the side that menu is not in the page, so the limit is 500, the same content as before.

**The work**, measured offline in Lua instructions over the 120 steps of one session (a guild of 60, the Guild Master: the window opened twice, every page for the first time and again, the rail, the counts): 19.50 million before, 18.47 with the menu, 18.18 with the tabs; the first opening 1.05, 0.95 and 0.98 million; every page is built and drawn as many times as before. The list of the pages is read once instead of twice.

**The names in 208 points**, measured with the addon's fonts on the 828 names of pages, views and categories in the nine languages: four do not fit and end in dots, whole in the tooltip: the MOTD history in German (188 of 138), French (174) and Russian (156), *Guild addons* in Spanish (146). Every view (128) and every category (152) fits.

#### 10.6.3 Steps 4 and 5 as built

**Lists in a narrow page.** The four pages show their list as a field (`Widgets.ListPick`, a `Widgets.Select` that follows the items of the page's own `Widgets.SideMenu`: the same rows, the level or the count after the name, a dimmed item in `text-3`, the choice goes to the function that the menu calls) where today they show a column of icons: **under 700 points of page, and in the guild window** (`Widgets.PICK_NARROW`, the limit that each page already had; for the public profile it was 620). Nothing in the window frame or the shell changes: a page reads its own width, as before. The field is made the first time the page is narrow (a page that never is pays nothing), and it draws its choices only while it shows. A page lays itself out once for one change of width: the card moves only when the form changes (a test counts it), and what is typed, chosen or open stays, because only the menu and the field change places, never the page's content.

| Page | The field | Where |
|---|---|---|
| Recipes (`professions`, the guild's recipes) | the professions with the number of recipes | in the place of the title *Guild recipes - Alchemy*, which says the same; the shopping button is an icon alone; no row of its own |
| Levelling | the professions with the level `47/75`, the ones not learned dimmed | a row at the top of the card (40 points); in the compact layout, in the header's row, in place of the name, the level and the bar, so that the smallest window keeps its three steps |
| Diary | *All characters* and each character, in the class colour | a row at the top of the card |
| Public profile, in *Guild* and in *Officers* | the steps, with the number of what is still missing | a row at the top of the card; the form and the preview start under it |

The menu is not shown then and the card takes the whole page, so there are never three columns beside each other (rail, menu of pages, list). **The work**: no new frame is made until a page is narrow; the field's choices are written only while it shows.

**The card around every page** is §10.8. **The line of the new engine** (`UI/RecordState.lua`, `States.Strip`) was never anchored: it had a height (`content.statesHeight`) that the page gave up, but no place, so in the game it would not have drawn. It is now anchored in `placeBody`, in the room that the page leaves, under the card when there is one and under the page when there is not, with the menu open, as icons and with the tabs. The engine is off in every published version: then `Strip` returns 0, no frame is made and nothing shows. Only the interface changed.

**The last page.** `Config.VIEWS` had no `partners` (Played with) and no `blacklist`: `char.ui.lastView` refused them, so a player who left the window on one of them found the first page of the section at the next login. There was no decision to leave them out (nothing written in the specifications, M19.9 and M19.10 simply came before the list was updated); they are in the list now, and a test keeps every registered view in it.

**The work**, measured as in §10.6.2 (the same session of 120 steps, 55 pages): the window opens with the same 0.89 and 0.91 million (side and top); the whole session is 18.72 million at the side and 18.31 at the top, against 18.66 and 18.30 on `main` before this step (+0.3 % and +0.05 %): the card is made once and anchored again only when a page with a card follows one without.

### 10.7 Tests

Built with steps 2 and 3: `Tests/test_page_menu.lua` (the pages for each role, the categories, the forms, the views, the setting, every way in with both values), `Tests/test_ui_shell.lua` (the rail and the pages with both values, the tabs with their icon alone). The helper that does not care about the form is `Pages` (`Tests/lib/harness.lua`); a group asks for the tabs with `M.pageMenu = "top"`, and `AZACCORD_PAGES=top` runs any test file with the tabs.


- the setting: both values, the change while the window is open and a page with views shows, the page and what is typed in it stay; every test of the pages and of the ways in runs with both values;
- the pages: every registered view has a destination, and a category where its destination has some; the list of §10.1, for a member, an officer, the Guild Master and without a guild; no page twice, none lost with any switch off;
- the categories: all open at first, saved per account, sum of the counts and dot of what is hidden, the open page in sight in a closed one, no heading for an empty one;
- the forms: 1100 and 1099 points, the guild window, the least width; closed by hand and remembered for that destination only; over the page: every way of closing of §10.2, and that the click beside it does not reach the page;
- the colours: one pill only, `accent-text` on the open row, on its category and under the pointer, in the three themes and after `Theme.Apply`; the icon filled; computed contrast; the colour-vision modes of ui-style §10 (the widget, `Tests/test_widgets.lua`: done in step 1);
- every way in of §10.4, the views included; the last page; an old id; `seenPages`;
- with the tabs at the top: icons alone, every tab with its name in the tooltip (also the dot's *new* and the count), the open name after them, *More* with icon and name; the rest as today;
- the pages at 624 points and the page in the guild window: nothing over anything else (`Tests/test_window.lua`, the tests of each view);
- the nine languages: the keys, and which names do not fit in 208;
- the click on the open page: a failed view built again, `onTabClick` run, pill and view unchanged; the first row of each destination is the page that it opens.

Built with steps 4 and 5: `Tests/test_page_card.lua` (which pages have the card, that none that gets it draws one of its own, where the shell puts it and the page inside it for every form and both values, that a page is anchored only when the card comes or goes, the global search over it, the line of the new engine with and without the card, the last page of Played with and Blacklist), and in the files of the four pages (`Tests/test_recipe_catalogue.lua`, `test_levelling.lua`, `test_diary.lua`, `test_profile_editor.lua`) the field under 700: the menu goes and the field comes, once, with what was chosen and typed still there, a choice in the field is the menu's, and back at the side nothing changed.

**To look at in the game**: the room in the guild window's panel, the menu at the smallest window with all the pages of Personal and Officers, the tooltips, Esc.

**What the choice costs.** Two ways to draw the same level stay in the addon: every new page, badge and link is tested twice, and the pages with views keep
their own menu for the tabs. The pages, their order, the counts and the ways in are one code, so what can differ is only the drawing.

### 10.8 The card around every page (step 5; Q303)

With the menu open at the side the shell draws one card, `surface-1` of radius 12 (the surface of the Bank's card), around every page that has none of its own, and gives the page 14 points inside it (`Shell.CARD_PAD`, as the Bank's). It is drawn in one place: `placeBody` in `UI/Shell.lua` anchors the card where the page stood and the page inside it, before the page is built, so that a page still gets its size once and is anchored again only when the card comes or goes. The condition is one: `content.menuForm == "open"` and `Shell.CardAround(key)`. So there is **no card** with the menu as icons (also closed by hand), over the page, in the guild window, with the tabs at the top, and in a destination with one page and no views (which has no menu): there the pages are as before. The global search covers the card when it is there. The page of the Roster is 28 points narrower in its card, and its columns shrink as they did for a narrower window.

A page that draws cards of its own, a card for its content or cards for its items, has none from the shell: two edges, one in the other, would be a defect. They are listed in `Shell.OWN_CARD`, by the key of the page (or of the view, when all its pages are alike); a test asks that every page of every destination, for every role, is in one state or the other, and that a page that gets the shell's card draws no card of its own (`Tests/test_page_card.lua`); a new page must say.

| Destination | The shell's card | A card of its own |
|---|---|---|
| Home | MOTD history | Action Center, Notices (the digest and the notices), Announcements |
| Personal | My characters, Search, Timers | Progress, To-do, Over time, Diary, Played with, Blacklist |
| Guild | Roster, Mentors | Reputation, Guild addons, Guild blacklist, Public profile |
| Events | Availability | Group finder, Post a group, My group, Quests (its panel of holders), Rallies, Schedule |
| Professions | Orders, Shopping list | Recipes, Levelling |
| Economy | Market, Goals | Bank |
| Builds | | Builds, Talent trees, Equipment, Stats, Guides |
| Raid | Season, Raid (Events until M32.7b) | |
| Community | Handbook, Polls, Kudos, Sightings | Legacy, Bingo, Quiz, Secret Santa, Builds (the old page) |
| Officers | To review, Queue, Inactive, Timeline, Security, Applications, Trials | Public profile |
| Settings | | all its pages (each section is a card) |
| Guilds (no guild) | Discovered guilds, My applications | Discover (the guild's page has its own surfaces) |

Recipes has a card only for the guild's recipes; its other modes (the craft search, the member's list) are without one, and the shell does not draw it for them either: the page is one page for the menu, with one state.

## 11. The news window (issue #753)

> **Approved by the owner on 2026-12-20, with every recommended answer** ([SPEC-10 Q307 to Q314](SPEC-10-risks-open-questions.md)), and the four titles of the news of `1.0.0` as drawn in the images (*Pages in a menu at the side*, *Groups is now Events*, *Availability has moved*, *Lists in a narrow window*). **On 2026-12-21 the owner added a fifth, the first of the page: *Everyone updates, from zero*** ([SPEC-10 Q334](SPEC-10-risks-open-questions.md)), so a release holds up to five pieces, not four. **Built** in one pull request (2026-12-20, branch `step/753-news-window`): `Data/ReleaseNews.lua`, `UI/ReleaseNewsWindow.lua`, the Info card, the texture `logo_news_256`, the nine languages, the tests; what differs from the design is in [§11.13](#1113-as-built-and-what-differs). Not tried in the game: [the checklist](../checklists/issue-753-news-window.md). The look, the widths and the measured contrast are in
> [ui-style §9.20](ui-style.md#920-the-news-window-issue-753); the images are the `news-*` previews, drawn again from the real texts in the nine languages. Not to be confused with `UI/News.lua`, which is the guild's Announcements page: the new files say *release news* (`ReleaseNews`).

The request (owner, 2026-12-19): a window like an announcement, with the addon's logo faded behind the text, that shows the news of a release once, in pages, when a release was installed. It upgrades the *what is new* notice of §8.3 (a chat line and a toast that open the Info page) into a window; the nine languages and short texts are the owner's decisions.

![The window after an update: the logo behind the text, the news of 1.0.1 on its page, the arrow to the release before (design preview)](mockups/previews/news-window.webp)

### 11.1 What the player sees

After an update, once the player is quiet, a card opens in the middle of the screen, over the game's veil (`Widgets.Dialog`, ui-style §9.6): the name of the addon and the release, the title *What is new*, a cross, and **up to five pieces of news** on a page (four until 2026-12-21), each with an icon, a title, a line of words and, when the news is about a page of Accord, an icon that opens it. At the bottom, dots (one per release) and the arrows. Esc or the cross closes it. Everything is an icon with a tooltip; no worded button.

### 11.2 Where the texts live, and how many (Q307)

- **One data file, `Data/ReleaseNews.lua`**: `ReleaseNews.RELEASES`, newest first, `{ version = "1.0.0", items = { { icon = "tune", title = "RN_V1000_MENU_T", text = "RN_V1000_MENU", open = "settings:settings" }, … } }`. The words are locale keys written in **all nine tables** in the same pull request (the rule of M23): `RN_V<version without dots>_<ID>_T` and `RN_V<…>_<ID>`. `FirstRun.NEWS` and the five `WHATSNEW_LINE_*` keys go; the four lines of `0.30.0` become the first entries of the data, so that a player who skipped it sees them (they left the addon with `1.0.2`, those of `1.0.0` with `1.0.3`).
- **Three releases stay in the addon**: the running one and the two before. Older news are in the changelog, which is the only place that has them (the addon cannot reach the internet). The weight: a release is about 8 keys × 9 languages, ~9 KB of source; three releases are ~28 KB of the 3.1 MB of the nine tables (0.9 %), read at login with the tables, no work of its own.
- **A release has one to five pieces** (four until 2026-12-21, when the owner added a fifth to `1.0.0`, [Q334](SPEC-10-risks-open-questions.md)); a piece has a **title of at most 34 characters** and **one line of at most 100** in English (the other languages at most 38 and 135, so that a line stays in two: the German page of the images is the longest case and fits). The icon is the one of what the news talk about ([ui-icons](ui-icons.md): the page it opens, or the thing: a dot, a controller), never a new one. A piece is written for a player ("Groups is now Events"), not for a developer.
- **How a release cannot go out without its news**: `tools/release_notes.py --promote X.Y.Z` stops when `Data/ReleaseNews.lua` has no entry for `X.Y.Z`; `tools/check_docs.py` fails when the newest released section of the changelog has none; `Tests/test_release_news.lua` checks the shape (versions in descending order, one to five pieces, the keys in the nine tables with the same placeholders, the lengths, the icon in the atlas, `open` a real view). A release that has nothing to say for a player says it with an entry that has no pieces: the tool is satisfied and no window opens.

### 11.3 When it opens by itself (Q308)

- **Once for each version and account**: when the running release (a `+dev` build counts, as in §8.3) is higher than `account.seenVersion` and the data has pieces for it. It is marked seen **when the window opens**, so a `/reload` or an Esc never shows it twice.
- **Never at a first install** (the new install has seen its own release, `FirstRun:Prepare`), never in the demo, never without the feature of the notices on.
- **Only when the player is quiet**: it waits in `Notify:WhenFree` (so after the login summary and the welcome line, and never in combat, in an instance, a battleground or an arena, or in the quiet hours); then it is not opened over **another Accord window or dialog** (the Accord window, a dialog, the *Welcome* card) nor over a game window of dealing (the map, mail, trade, a merchant, the bank, the auction house, a conversation or a quest). If something is in the way it tries again every 5 s, ten times, then **leaves it for the next login** (the release is not marked seen).
- **Several versions skipped**: every release of the three that is newer than the last seen, newest first, **one page each**; with one release there are no dots and no arrows (image `news-window-single`). Older ones than the three are not said; nothing says that something was skipped.

### 11.4 What it replaces (Q309)

The *what is new* notice (`Updates:WhatsNew`, the line in chat and the toast, `WHATSNEW_NOTE`) **goes**: the player is told once, by the window. The kind stays registered in the module `update` for the setting of Q310 (the code step decides whether it keeps a quiet entry in the history). The notice of a **newer version available** (`UPDATE_NOTE`) is another thing and stays.

### 11.5 The setting (Q310)

The existing switch **governs it**: *Tell me what is new after an update* (`SET_NOTICE_WHATSNEW`, Settings, notices). No new switch (ADR 0031). Off: no window by itself, the release is marked seen, the news stay in the Info page. The text of the setting is already true.

### 11.6 Opening it again, and the Info page (Q311)

![The Info page: the titles of the running release and the icon that opens the window (design preview)](mockups/previews/news-about.webp)

The card *What is new* of the Info page (§7) stays where it is. Its three to five **lines of words go**; it shows instead the **icon and title of each piece of the running release**, a click on a row opens the window on that release, and an icon button at the card's right (`campaign`, tooltip *Show what is new*) opens it too. Opened by hand it shows **the three releases kept**, the running one first, whatever was seen; this is the only way to read an old one. No command and no key is added.

### 11.7 The pages and how one moves (Q312)

- **One page for each release** (up to five pieces on it), not one for each piece: a release is read in one look and a player who skipped two releases does three clicks, not twelve. *Not chosen*: a page for each piece (a large icon and one sentence), which would be four clicks for each release.
- **With the mouse only**: the arrow back (`chevron_right` mirrored) and forward (`chevron_right`), the dots (one per release, the open one in the accent), and on the last page the forward arrow becomes a filled `check` (*Done*) that closes the window. The same icons as the rest of the addon, with a tooltip each. **No key is taken**: Esc closes it, like every dialog (`Widgets.HoldEscape`); the arrow keys, the letters, Enter, Tab and the wheel are left to the game, so walking and the chat never stop. A page always starts at the first.

![The second page: the release before, with the way back (design preview)](mockups/previews/news-window-page-2.webp)

### 11.8 A piece that opens its page (Q313)

A piece may carry `open = "<view>"`; it has then an icon button `open_in_new` (*Open elsewhere*, ui-icons: already used to open a page, as `action.REV_OPEN`) with the tooltip *Open Events* (the page's own name, from one new key `RN_OPEN` with the `%s`). A click opens the page through `Shell:OpenView` and closes the window. A piece that is not about a page has no button. The pieces of `1.0.0` open Settings, Events, Availability and Recipes; the first, the change-over, has no button (a member has no page for it).

### 11.9 The logo (Q314)

The logo is a circle of 540 points behind the 640-wide card, whole to 78 % of its radius and fading to nothing at its edge, drawn at **10 % opacity in the three themes**. The measured contrast is in [ui-style §9.20](ui-style.md#920-the-news-window-issue-753). The addon has the logo only as a square, opaque texture (`logo_256`, which would show as a dark square at 10 %): the step makes **one texture more**, `logo_news_256.tga` (256 KB, the same drawing, the circle and its edge in the alpha channel), with `tools/make_media.py`, like the guild-finder illustration of #529. No new art.

### 11.10 What is remembered

Nothing new: `account.seenVersion` (§8.3). Not remembered: the page (it starts at the first), the window's place (it is centred, like every dialog).

### 11.11 Tests

`Tests/test_release_news.lua` and `Tests/test_release_news_window.lua`, in the style of the others:

- the data: shape, order, lengths, keys in nine tables, icons, `open` views; every release of the changelog has an entry (the check of the tool, run on the repository);
- when: due once per version and account (`seenVersion`), not at a first install, not in the demo, not with the notices off (and then marked seen), waits in combat, in an instance and in the quiet hours, not over another window, ten tries then the next login, not twice after `/reload`, one page per release newer than the last seen with the three kept at most, the running release first by hand;
- the window: the pages, the dots, the arrows (the first has no back, the last has *Done*), one release has neither dots nor arrows, Esc closes, no key is bound, `open` opens the page and closes the window, the tooltip names the page, a long German and Russian text stays inside the card, `Theme.ScalePopup` at 80 % and 130 %;
- the look: the logo at 0.10, the texture's two extreme pixels give at least 4.5:1 for `text-1`, `text-2` and `accent-text` in the three themes (the numbers of ui-style §9.20), the colour-vision modes unchanged (the window uses no `ok`, `warn` or `err`), Normal untouched;
- the Info card: the titles, the click, the button and its tooltip; the old `WHATSNEW_*` keys are gone from the nine tables; `Tests/test_first_run.lua` and `Tests/test_ui_about.lua` say the new thing; the icon row of `campaign` in ui-icons.

### 11.12 The steps of the code

**One pull request**, about 1,100 lines, of which ~450 are the tests and ~100 the nine tables: (1) `Data/ReleaseNews.lua` and its model (what is due, the three kept, seen), `Updates:WhatsNew` changed, the check in `release_notes.py` and `check_docs.py`; (2) `UI/ReleaseNewsWindow.lua` (the card, the rows, the dots and arrows, the waiting for a quiet moment) and the texture of `make_media.py`; (3) the Info card; (4) the texts of `1.0.0` and `0.30.0` in nine languages; (5) the tests, the wiki (*Action Center*, *Settings*, *About*), `docs/RELEASING.md` (the step *replace the news* becomes *add the release to `Data/ReleaseNews.lua`*), the CHANGELOG and a checklist for the game. Opening the window costs one frame of 640 × 470 once per update; nothing runs at other times. Nothing is installed in the game before the trial of M31.3 ends (the owner's rule): the code can be written and tested offline, not tried.

**To look at in the game** (not possible here): the logo's edge and its 10 % on the real card, the veil, the tooltips, that it never comes in combat or over a window, the Esc, the interface size 80 % and 130 %, the nine languages on the long pieces.

### 11.13 As built, and what differs

Built on 2026-12-20 in one pull request, as §11.12 says. Offline tests: `Tests/test_release_news.lua` (the data, the nine tables, which releases are due) and `Tests/test_release_news_window.lua` (when it opens, the window, the logo and its contrast, the Info card), and `Tests/test_first_run.lua`, `Tests/test_ui_about.lua` and `Tests/test_icon_rules.lua` say the new thing. **What differs from the design**, each one the simplest choice that keeps what the owner approved:

- **The two languages of the images.** The German and Russian words were drafts; every piece is now written in the nine languages, with the names of pages that each locale table already uses, and the images are drawn again from those tables. The lines of `0.30.0` are shorter than the old `WHATSNEW_LINE_*` (a line of at most 100 characters in English) and say *this version* of the engine instead of *still*: a player who reads them in `1.0.0` is told what `0.30.0` had, which stays true.
- **The titles of the pieces of `1.0.0` are the owner's, the lines are checked against the code on `main`**: *Groups is now Events* and *Availability has moved* are the destination Events with the pages Groups, Quests, Rallies and Availability and the Raid destination with Season, Events and Raid (§10.1); *Lists in a narrow window* says what steps 4 and 5 of #755 do (a list becomes a field in the toolbar under 700 points, and a card around the page only with the menu at the side). **The change-over to the new sync engine is the first piece since M31.4** (the owner's answer of 2026-12-21, *add it to the four titles*, [SPEC-10 Q334](SPEC-10-risks-open-questions.md)): icon `upload`, no button, *Everyone updates, from zero*. Five rows of two lines make a card of about 540 points: whole on the smallest screen (768 points) at every interface size up to 130 %, with no shrinking, computed by `Tests/test_release_news_window.lua` from guessed heights of the fonts.
- **The data has one more field, `name`**: the locale key of the page's name for the tooltip *Open <name>*, because the name of the view is not always the one the player knows (the view `groups` is *Groups*, the destination that holds it is *Events*). A piece with `open` and no `name` shows the key of the page.
- **A copy from the repository (`+dev`) counts as its tag**, as in §8.3: a copy of `v0.30.0+dev` is due the news of `0.30.0` and not those of `1.0.0`, which is not out. The tools do not mind an entry that the changelog has not released yet. **By hand**, from the Info page, the window shows every release the addon keeps (the first three entries of the data), whatever was seen and whatever runs, so that the unpublished news of a copy of the repository can be read there.
- **No notice and no history entry any more.** The kind `update.whatsnew` stays registered, with no text of its own and no group, only for the switch *Tell me what is new after an update*: with it off nothing opens and the release is marked seen. It does not ask a guild any more than the other notices do: the check of the notices, which needs a guild, is what asks for the window.
- **What counts as *another window*** (`View.Busy`): the Accord window (the panel in the guild window too), any dialog of Accord that holds Esc (the Welcome card included), and the game's `WorldMapFrame`, `MailFrame`, `TradeFrame`, `MerchantFrame`, `BankFrame`, `GuildBankFrame`, `AuctionHouseFrame` or `AuctionFrame`, `GossipFrame` and `QuestFrame` while they are shown; plus what already holds a notice (combat, an instance, a battleground, an arena, the quiet hours). The tries are a timer of 5 s that starts only when something is in the way and ends with the last try or when the window opens.
- **The type.** The title *What is new* is drawn with the dialog's `title-large` (18 points) and the name of the addon in the `Eyebrow` role (11 points, no letter spacing), not 26 and 12 as in the images: Accord has no font object of 26 points, and a new one would be one more family made at every login (§11.2: nothing runs at login beyond reading the data). The piece's title is `title-medium` (16, semibold) and its line `body-medium` (13), as drawn. **The icon that opens a page** has the state layer of every icon button under the pointer (`text-2`), not the orange of the image. The cross is the dialog's, 36 points.
- **The card is as tall as its tallest page**, so that the arrows stay where they were when one turns the page: beside the five pieces of `1.0.0`, the page of `0.30.0` has the room of one row free above the arrows, and alone it is as before; it grows by a line if a line of words needs three.
- **Not done, as designed**: it does not close when combat starts (like every dialog of Accord) and takes no key.

**Not verified in the real client** (the checklist [issue-753-news-window.md](../checklists/issue-753-news-window.md) is for one player alone): the edge of the logo and its 10 % on the real card, the veil, the tooltips, the real height of the rows and the wrap of the lines in each language, the clip of the card, that it never opens over a game window or in combat, the interface size 80 % and 130 %, the Cyrillic, Hangul and Han letters of the title and the lines.
