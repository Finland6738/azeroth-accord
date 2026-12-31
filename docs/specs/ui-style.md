# Interface style: the FDCP family

> Specification of step **M6.8**. It applies to M6.9 (media and fonts), M6.10 (theme), M6.11 (widgets), M6.12 (window and
> tabs), M6.13 and M6.14 (views), M6.15 (About and credits), M6.16 (previews). Decision in
> [ADR 0021](../adr/0021-interface-follows-the-ecosystem-style-of-fdcp.md).
>
> **Since 2026-11-27** the structure (colour roles, states, shapes, typography, component sizes) follows the rules of
> **Material 3** in [§9](#9-the-material-3-rules-adr-0027) ([ADR 0027](../adr/0027-material-3-rules-adapted-to-accord.md)):
> where §3 says otherwise about sizes and states, §9 applies.

## 0. Base and how to read it

The **base** is `docs/specs/ui-style.md` of Finland Dragon Credit Points (FDCP), in the sibling repository
`../finland-dragon-credit-points`: the same owner, GPL-3.0, the style of the NEBULA community site. This
document **does not repeat it**: it writes only the **differences**. Where nothing is said here, FDCP applies as it is: tokens
(§2), components and how they are built in game (§3), fonts and licences (§4), feasibility verdicts (§5), shapes,
shadows, motion and spacing (§2.2), textures and performance (§7).

FDCP is **read only**: it is never modified from here. Its files were **copied and adapted** to Accord's names
([ADR 0021](../adr/0021-interface-follows-the-ecosystem-style-of-fdcp.md)); the common part moves to the shared kit when the
kit has it ([ADR 0057](../adr/0057-shared-code-comes-from-azeroth-lib-and-the-kit.md)). Rules that
stay as ever: no Blizzard art in the repository, no text written in the code (every string is
a locale key, `enUS` and `itIT`), no colour written outside `UI/Theme.lua`.

## 1. Names and prefixes

| What | FDCP | Azeroth Accord |
|---|---|---|
| Addon folder and media path | `FinlandDragonCreditPoints/Media/` | `AzerothAccord/Media/` (`Interface\AddOns\AzerothAccord\Media\`) |
| Global table of saved data | `FDCPDB` | `AzerothAccordDB` (account) and `AzerothAccordCharDB` (character), as in [SPEC-03](SPEC-03-data-model.md) |
| Font objects (`CreateFont`) | `FDCPFont<Id>` | `AzerothAccordFont<Id>` (`Display`, `Title`, `Body`, `Medium`, `SemiBold`, `Mono`, `MonoMedium`, `Eyebrow`, `Header`…, the same `<Id>` as FDCP) |
| Code namespace | `FDCP.Theme`, `FDCP.Assets`… | `ns.Theme`, `ns.Assets`, `ns.Motion` and, for the widgets, `ns.Widgets` (until M6.14 it was called `ns.Kit`; `ns.addon.Theme`… for the tests, as in FDCP) |
| Global frame names | `FDCP…` | `AzerothAccord…` |
| Locale keys | those of FDCP | those of Accord (`Locale/enUS.lua`, `itIT.lua`); the new texts of this family (themes, Appearance, About, credits) have their own keys and a test checks that nothing reaches the screen without a key (M6.14) |
| Slash command | `/fdcp` | `/accord`, `/acc` (unchanged, [SPEC-04 §4](SPEC-04-ui-guild-tab-shell.md)) |

The media files have the same names as FDCP (`rr_fill_8`, `shadow`, `glow_s`, `logo_256`…; for the icons, since M13.6, the `symbols`
atlas of §9.10) plus the NEBULA logos
(§5). `UI/Assets.lua` remains the single table of textures and fonts; `tools/check_addon.py` checks that every file in
`Media/` is in the table and in `docs/third-party.md` (M6.9).

## 2. Where the appearance settings are saved

FDCP saves them per character; **Accord saves them per account**, because theme and font are tastes of the person, not of the
character, and Accord's personal settings (notifications, Discord) are already there
([SPEC-04 §6](SPEC-04-ui-guild-tab-shell.md#6-settings-m61)).

| Key | Values | Default |
|---|---|---|
| `account.settings.theme` | `nebula`, `aurora`, `accord` | `nebula` |
| `account.settings.effects` | boolean: glows and neon text | `true` |
| `account.settings.animations` | boolean: all the motion of `Motion` | `true` |
| `account.settings.font` | `addon` (Orbitron, Outfit, JetBrains Mono) or `game` (game font) | `addon` |
| `account.settings.vision` | `normal`, `rg` (red-green), `by` (blue-yellow): colour vision, §10 | `normal` |

- The keys enter `Config.SCHEMA` with type and enumeration (a wrong value goes back to the default), and in
  `Config` a **schema migration from 1 to 2** is born (M6.10): it adds the four values to the existing accounts without
  touching anything else ([ADR 0011](../adr/0011-embedded-ace3-savedvariables-and-schema-versions.md)). An account with a
  newer schema stays read-only, as today.
- `Theme` reads them (`Theme.Load`, `Theme.EffectsOn`, `Theme.AnimationsOn`) at login. The change is seen **at once**,
  without `/reload`, except for the font: a new font file is read only when the client restarts, and the manual says so.
- They are changed from the **Appearance** tab of Settings (M6.14). A change emits `SETTINGS_CHANGED` like the others.
- The position and size of the window stay per character (`char.ui`), as now.

**Status (M6.10).** Done: the four keys are in `Config` (rules with enumeration, defaults, an idempotent 1 → 2 migration for the account; step 2 of the character changes nothing and only brings the version to 2). `Config:Set` emits `CONFIG_CHANGED(path)` on the Bus and `UI/Theme.lua` listens to it: theme, effects and font are seen at once (the font, as said above, is really re-read only on restart); `Theme.Apply` emits `THEME_CHANGED(themeId)`. `Theme.Set(id)` saves and applies a theme; `Theme.EffectsOn()` and `Theme.AnimationsOn()` read the switches (they answer "yes" until the data is loaded). The font `<Id>`s are those of FDCP: `Display`, `DisplaySmall`, `H1`, `H2`, `Body`, `BodyMedium`, `Small`, `Eyebrow`, `Th`, `Tab`, `Button`, `Mono`, `MonoMedium`, `MonoSmall` (`AzerothAccordFont<Id>` objects). The Appearance tab that changes them and the related `SETTINGS_CHANGED` arrived with M6.14 (see the status of M6.14 in §3).

## 3. The views as tabs

> **Since 2026-12-20 (issue #755) the pages of a destination are, by default, a menu at the side** ([§9.11.1](#9111-the-side-menu-of-pages-issue-755)); the row of tabs described here is the setting *Pages of a section → At the top*, with the tabs showing their icon only and the name in the tooltip. In the guild window, where the panel is narrow, the menu at the side is closed to icons. The two rows of the table below that speak of tabs and of the size say both forms.

The five views become the horizontal **tabs** of FDCP §6 (they replace the navigation on the left of
[SPEC-04 §2](SPEC-04-ui-guild-tab-shell.md#2-the-panel)):

| Tab | View | Notes |
|---|---|---|
| **Roster** | Roster, member card | pill selector for grouped / table where needed |
| **Professions** | professions, recipes, "who can craft" | |
| **Reputation** | likes, social index, map of the groups | |
| **Bank** | the seven modes of the bank | |
| **Settings** | Settings | **pill selector** with two segments: *Settings* and *Info* (credits, [M6.15](../roadmap/M6-release.md)); Appearance is a card of the first |

**Since M13.7** the views are no longer tabs at the top: they are the pages of the destinations of the navigation rail on the left
([§9.11](#911-navigation-two-levels-owner-2026-11-27)), and the row at the top has the tabs of the pages of a single
destination.

The current rules remain true: a view that is not ready does not appear, the tab chosen last is remembered per
character (`char.ui.lastView`), a view that raises an error shows its error text and does not remove the others,
the badges (bank requests) sit on the title of the tab.

**The same panel in two containers** ([ADR 0003](../adr/0003-accord-tab-in-the-guild-window.md)):

| | Standalone window | Inside the Guild window |
|---|---|---|
| Frame | own window as FDCP §6: **52 pt title bar** (logo, "AZEROTH ACCORD" in Orbitron, synchronisation status, Guild window, feedback, close), radius 12, shadow, movable, Esc | the Guild window **dressed in the theme** while the Accord tab is open (M6.18, below): themed frame with radius 12 and shadow, the guild name in place of the title, the theme's cross, the tabs as tiles; the panel fills the content area of `CommunitiesFrame` |
| Pages | the menu at the side (§9.11.1), open from 1100 pt of panel; or the 48 pt tab bar under the title with the 3 pt indicator (§9.6) when the player chooses *At the top* | the same, but the menu at the side is always closed to icons (the panel is narrow) and the arrow before the name opens it over the page |
| Page search | to the right of the tab bar | same |
| Size | 1600 × 720 by default with the menu at the side (SPEC-10 Q302; 1380 × 720 with the tabs at the top, since 2026-11-27; it was 920 × 600, too narrow for the Roster in game), never wider or taller than the screen and always fully inside (2026-11-29: it moves as much as the pointer moves, stops at the edge and comes straight back; position saved from the centre); minimum 796 × 460 with the menu at the side (720 × 460 with the tabs at the top), resizable (confirmed in M6.12; it was 640 × 400 in SPEC-04 §3) | that of Blizzard's area, without resizing |
| Memory | position and size per character | none |

**The Guild window in the theme (M6.18, `UI/GuildSkin.lua`).** The owner asked that everything the player sees
be in the new look, also the name, the frame and the tabs on the side: while the Accord panel is open, the
`CommunitiesFrame` window is dressed in the theme. The addon **does not replace or call Blizzard functions** (no
`SetDisplayMode`, no extra `hooksecurefunc`: ADR 0003, GT-04): it makes the graphic parts of Blizzard's frame **transparent** (`SetAlpha(0)`, the old value is
remembered and put back) and draws its own frames behind and above.

- *Frame.* The alpha of the window's textures, of `NineSlice`, `TitleContainer`, `PortraitContainer` and, in the `Inset`,
  of `NineSlice` and `Bg` is zeroed; behind it an addon frame is drawn (`Theme.Panel`: `bg` fill, `border` ring, radius 12,
  shadow and top light), with the 24 pt logo and the **guild name** in `H1` `text-1` and a `border-subtle` line below
  (44 pt title).
- *Cross.* Blizzard's close button remains the one that closes (its textures become transparent); above it a
  frame without mouse carries the cross of the `cross` icon (`text-2`, `text-1` on hover).
- *Side tabs.* The four of Blizzard (while the Accord tab is open) and ours (always) have a 44 pt **tile** (`surface-2`, `border` ring; chosen: `secondary-container` without ring or glow, M12.8): of Blizzard's tabs
  all the textures except the icon are made transparent, and the icon stays (it is what the tab does). Ours is a simple button
  with the round logo, without Blizzard's tab template, and carries the mark with the count of requests.
- *When.* The dress is put on when the Accord panel opens and taken off (alpha restored, frames hidden) when a
  Blizzard tab is chosen, the window is closed or the community is changed: Blizzard's contents (chat, roster, perks)
  stay on their own graphics. A changed theme is seen at once.
- *Prudence.* Every part is looked up by name under `pcall`: a window with a different structure loses a part
  of the look, never causes an error; `/accord debug` ("Guild window skin" section) says how many parts it found. **Not verified in the
  client**: the names of the parts (§7).

The area inside the Guild window is narrow: the tables use the
columns chosen by the player and the **Pop out** button opens the same view in the standalone window, which is wider.

Density: as FDCP (rows of 36-40 pt, 13 pt text). A guild of 1000 members stays on rows recycled from a pool
(DataTable, M6.11): no region is created during an update.

**Status (M6.11).** Done: the widgets of FDCP §3 are in `UI/Widgets/` (`Core.lua`: Button, Card, Badge, Tabs, Segmented,
Chip, TitleBar, Dialog, EditBox, ChoiceList; `Controls.lua`: Switch, Slider, Select, Snackbar, Skeleton, ClassMark;
`DataTable.lua`, `ThinBar.lua`, `Tooltip.lua`). Choices, all to be tried in game:

- **Name.** The old look (`UI/Widgets/Base.lua`, used by all the views) held `ns.Widgets` until M6.14, and the
  names coincided (`Button`…): the new widgets lived in **`ns.Kit`**. M6.14 removed `Base.lua` and renamed `Kit` to
  `Widgets` (see the status of M6.14); below, the `Kit.` names are those of the time.
- **DataTable without ScrollBox.** As in FDCP the table is its own pool of rows, with the **mouse wheel**, which
  behaves the same on every client: neither `ScrollBox`/`DataProvider` nor the `FauxScrollFrame` fallback is needed (the
  "ScrollBox + DataProvider" row of the verdict in §5 reads this way). The header sits outside the list, the sorted
  column has an arrow and `accent-text`, a thin indicator on the right shows where one is in a long list (it is not dragged).
  A sort computes each row's key only once; an update or a scroll fills at most the
  pool (40 rows, which grows to 100 only if the window gets taller) and creates no regions. Fixed and
  flexible columns remain; **columns fixed on the left and on the right as synchronised lists** were not made (no
  Accord view needs them: the panels are narrow and the player chooses the columns).
- **Tabs.** *Superseded by [§9.6](#96-components) with M12.7: no tiles, tint or `accent` badge.* Since 2026-11-27 (owner) the tabs of the views are **rounded tiles** (`surface-2`, `border-subtle`
  ring) with the view's **icon** (from the icon atlas, [§9.10](#910-icons-material-symbols-owner-2026-11-27), `Shell.VIEW_ICONS`) before the name;
  the tiles are all alike and the active one is distinguished only as in the tabs of Material Design 3: the
  **2 pt `accent` underline** at the bottom of its tile (it slides from one tab to the other) and name and icon in
  `accent-text` instead of `text-2` / `text-3` (before `text-1`: the owner could not tell it apart, "it is not orange"), with
  the tile veiled with `accent` at 18 %; no glow or coloured ring (`Widgets.Tabs(..., { boxed = true })`). The
  pages of the Bank sit in a `surface-1` card with a `border-subtle` ring, 14 pt from the edge, and the list of
  items has a header like the DataTable. Without `boxed` the bar with the 2 pt indicator remains, which **slides** from one
  tab to the other in 200 ms (`Translation`, then it settles) and fades in only at first appearance; a tab can have a **badge with the count** (the pending requests of the
  Bank: `Tabs:SetBadge(id, text|nil, tone)`; the caller passes the text).
- **Tooltip.** *Today's two forms are in [§9.6](#96-components) (M12.7).* A single addon-owned frame (`AzerothAccordTooltip`, `TOOLTIP` strata, created on first use): since
  2026-11-27 a dark box, `surface-1` background with `border` ring, the title in `accent-text` and the rows in `text-1`
  (before it was inverted: `text-1` background, `bg` text); counts of one or two digits are round dots; width up to 280 pt, the mouse passes through it. `Tooltip.Attach(frame, text|rows|function)`;
  the game's `GameTooltip` only for items (`Tooltip.Item`, `AttachItem`) and never reskinned.
- **Texts and colours.** A widget contains no phrases: every text is passed by the caller already translated; every colour is a
  theme token, except the white of the mouse-over layer (`-- theme-ok`). `tools/check_addon.py` fails
  on a text or a colour written inside the five files.
- **Class mark.** The little square with glow stays hidden until `PaintClassMark` gives it the game's
  colour (which `Theme.Apply` does not touch); `ClearClassMark` hides it again for recycled rows.

**Status (M6.12).** Done: `UI/Window.lua` and `UI/Shell.lua` use the kit and the theme; the proposals of M6.8 are confirmed
(920 × 600, minimum 720 × 460; search to the right of the tabs; no title bar in the Guild window). Choices:

- **Synchronisation status.** In the standalone window it is the mono subtitle of the title bar; in the Guild
  window, which has no title bar, it is a thin row (24 pt, `MonoSmall`, `text-3`) at the bottom of the panel.
- **Guild window** (owner, 2026-11-30; before *Pop in*, visible only with the Guild window open). Text button to the left of
  feedback, visible to **every character in a guild**: one click opens the game's Guild window, if it is
  closed (never in combat: a line in chat says so), and closes the standalone window; with *Open Accord in the guild
  window* on, the panel goes back there. The addon does not open the window without a click (ADR 0003, update
  2026-11-30). A click on the tab also closes the standalone window: the panel is never in two places, nor is the
  window left open and empty. Not tried in the real client.
- **Feedback** (owner, 2026-11-30). A dense icon button with `bug_report` and the tooltip *Send feedback*: in the
  standalone window to the left of the close button (*Guild window* to its left); in the Guild window, which has no title
  bar, at the end of the tab row, to the right of Pop out. It is not on the navigation rail, which has only
  destinations (§9.11). It opens a 480-wide dialog (`UI/Feedback.lua`): why feedback matters, the thanks, GitHub
  Issues (main and fastest channel) and the CurseForge comments, each in a box to copy
  (`CopyBox.Link`, the same as the About page), the Ctrl+C hint, `/accord debug`; Esc and *Close* close it.
  The two addresses were asked for by the owner; not tried in the real client.
- **Search.** A kit `EditBox` (placeholder *Search*), 200 pt in the window and 150 pt in the Guild window; visible
  only while the open view has `search = true` (Settings does not). Pop out (secondary) sits to its right, only in the
  Guild window.
- **Tabs.** `Kit.Tabs` takes the tabs when it is born: a view that registers later makes a new bar. The
  Bank count is an `accent` badge (`99+` beyond 99), no longer "(n)" in the name. A click on the tab of a failed
  view rebuilds it.
- **Frames.** Window: `Theme.Panel` radius 12, `bg` fill, `border` edge, shadow, light line at the top.
  Guild window: a square `bg` texture (the corners of Blizzard's area stay covered), no border. The resize handle
  is the `dashed` icon (`south_east`, [§9.10](#910-icons-material-symbols-owner-2026-11-27); `text-3`, `accent-text` under the mouse), no
  Blizzard texture.
- **Tab (side).** Icon unchanged (SPEC-10 Q2); the requests badge is the kit's badge (`err` / `on-error`, M12.8).
- The views (panel body) stay with the old look until M6.13-M6.14 (M6.13 did Roster, card and Professions): each receives a plain frame that
  fills the body, with a 16 pt margin.

**Status (M6.13).** Done: Roster, member card and Professions use the kit (`UI/Roster.lua`, `UI/MemberCard.lua`,
`UI/CopyBox.lua`, `UI/Professions.lua`; none uses `ns.Widgets` or `ns.Skin` any more). The kit has grown by two things
(they remain compatible with the tests of M6.11):

- **`DataTable` with caller-side sorting and variable columns.** `opts.onSort(id)`: a click on a header
  calls the caller, `SetData` keeps the order received and the scroll position, `SetSortMark(id, descending)`
  draws the arrow (the Roster sorts in its own model, which groups by account). `SetColumns(columns)`: another
  draws the arrow (the Roster sorts in its own model, which groups by account). `SetColumns(columns)`: another
  set of columns reusing headers and cells (the Roster's column selector). `SetData(list, true)`
  keeps the scroll position even in a table that sorts by itself (Professions). Empty text wraps.
- **`Kit.Menu`** (`Controls.lua`): a pop-up list of entries with a tick (`checked`, `keepOpen`, `header`), without
  `UIDropDownMenu`; it replaces `W.ShowMenu` in the views of M6.13 (and in Settings since M6.14).

Single-choice filters are `Kit.Select` (the first entry is "all"), yes/no ones `Kit.Chip`. Choices: the Roster row is 28 pt tall (it was 18) and the table shows fewer rows, but it reads well; the toolbar
wraps if there is no room (narrow panel, open card); the card scrolls with the wheel and with the bar of
§9.9 (the sections are in a frame that clips). **Not tried in the client:** the real look (9-slice, glows, class square), the clipping of
children (`SetClipsChildren`) in the card, the wheel on the card and on the lists, the popup of `Kit.Menu` and of `Kit.Select`
above the Guild window, the width of the bar with the tabs in Italian, the addon tooltip on the rows.

**Status (M6.14).** Done: all the views use the kit and the theme; `UI/Skin.lua` and `UI/Widgets/Base.lua` no longer exist
and the kit is called **`ns.Widgets`** (`AzerothAccord.Widgets` in the tests; in the files the local variable is `Widgets`).

- **Reputation** (likes, social index, map of the groups, suggested companions) and **Bank** (the seven modes): the
  modes are a row of **chips** (`Widgets.ChipRow`, new: one selected, `:SetItems`, `:Select`, `.buttons`),
  and so are the bank tabs, the period and the order of the donations and the type of request. The lists remain pools of
  their own rows (28-30 pt rows, `Widgets.RowHover`, the last row clipped by `SetClipsChildren`); the likes have
  the `DataTable` header (Th, `text-3`, the sorted column in `accent-text`). The map of the groups is a card;
  the colours of the groups are tokens (`Theme.SERIES`: `accent`, `neon`, `ok`, `warn`, `accent-2`, `grad-4`, `err`,
  `text-3`). The bank slots are `surface-2` rounded squares with the `accent` border on mouse-over;
  the money chart is a card with `accent` bars; the request form is a card with three `Widgets.EditBox` and
  the two filters are chips. The tooltip of a request is the addon's; that of the items remains the game's.
- **Settings**: cards that take the height of what they show (`stackCard`), in columns (§9.13), with the new **Appearance** card
  first: theme (a `Widgets.Segmented` Nebula / Aurora / Accord), neon effects and animations (`Widgets.Switch`), font
  (Segmented: Accord font / game font). Every change goes through `SettingsModel.SetLook(key, value)`:
  `Config:Set` (which emits `CONFIG_CHANGED`, so `Theme` repaints at once) and then `SETTINGS_CHANGED(key)`. The notifications
  are switches, the Roster columns chips; the main's menu is `Widgets.Menu`. `SettingsView.AddPage(id, def)`
  prepares the sub-pages (the pill selector appears from the second page: M6.15 adds *Info*).
- **Diagnostics**: the `/accord debug` window is a `Widgets.Dialog` like the `CopyBox`.
- **Tab in the Guild window**: the icon is the addon's logo (SPEC-10 Q2) and the tooltip is the addon's.
- **Colours**: `tools/check_addon.py` has `check_ui_colours` (as FDCP): no hexadecimal colour, `|c` code, number given
  to a `Set…Color`/`SetColorTexture`/`SetGradient`/`CreateColor` or coloured tooltip row with numbers outside
  `UI/Theme.lua`; `-- theme-ok` exempts a row. The colours of the game tooltip (white, grey, gold) come from
  `Theme.GameColor`; the class colour from `Widgets.PaintName` (`Theme.ClassText`), the quality colour from `Theme.TextRGB`. On light themes
  `Theme.TextRGB` writes the readable tint of `Theme.Readable` (2026-11-30): the game's colour darkened, at the same
  hue, up to 4.5:1 on the darkest surface of a row (`secondary-container`); the white of a common item
  becomes `text-1` (on white it was 1.0:1, green 1.3:1). On dark themes the game's colour stays as it is. In the same
  way, but at 3:1 and without switching to `text-1`, the class square (`Widgets.PaintClassMark`) and the role icon
  of the Roster and of the card are darkened (it replaces the 0.7 factor). Icons inside a text go through
  `Assets.SurfaceIconText` (text colour), never white.
- **Texts**: `Tests/test_ui_texts.lua` checks that no `UI/` file gives a widget a word of its own and that an
  Italian client shows, in every view, mode, tab and window, only pieces of Italian strings and the guild's data
  (names, items, ranks, zones, game classes, names of saved data sets).

**Not tried in the client:** the real look of all these views (9-slice, chips, switches, cards that adapt
to the height of the text: in game `GetStringHeight` depends on the font), scrolling and clipping of the lists, the
change of theme, effects, animations and font from the Appearance card without `/reload`, the page in the game's Settings
window (`bg` background inside Blizzard's frame), the logo as the icon of the tab of the Guild window.

## 4. The three themes

- **Nebula** (default, dark) and **Aurora** (light): **the tokens of FDCP §2.1, unchanged**. The two families must
  look like one, so no value changes.
- **Accord** (dark): a third theme, from the palette of the addon's logo (`assets/logo-source.webp`: dark teal
  background with green mist, gold frame and banner, mint glows), just as FDCP's "Dragon" theme is born from its logo.
  **It takes the place of "Dragon"**: Accord has no Dragon theme. The **token names are those of FDCP** (the table of
  tokens is the same, only one column of values changes).

### 4.1 Tokens of the Accord theme

| Token | Accord | Use (as in FDCP §2.1) |
|---|---|---|
| `bg` | `#04171A` | window background |
| `surface-1` | `#0A2327` | card, title bar, tabs |
| `surface-2` | `#102E31` | table headers, fields, row on mouse-over |
| `surface-3` | `#16393B` | chip, total pill, secondary button |
| `raised` | `#1D4546` | selected segment, toast |
| `border-subtle` | `rgba(232,243,236,.08)` | row dividers, card border |
| `border` | `rgba(232,243,236,.14)` | window border, fields |
| `border-strong` | `rgba(232,243,236,.26)` | open card or on mouse-over |
| `text-1` / `text-2` / `text-3` | `#E8F3EC` / `#BFD6CB` / `#8FB0A3` | main, secondary, muted text |
| `on-accent` | `#261C00` | text on the primary button |
| `accent` | `#D9B54E` | the gold of the banner: selection, tab indicator, primary button |
| `accent-hover` | `#E8CB72` | mouse-over on the accent |
| `accent-text` | `#D9B54E` | numbers, eyebrows, sorted column |
| `accent-2` | `#4FBF8E` | second colour of the button gradient (mint green) |
| `neon` / `neon-core` | `#7DE8B5` / `#3FB07F` | a single neon element per view: the mint glow of the logo |
| `ok` / `warn` / `err` | `#5CCB8D` / `#F2B33D` / `#FF877C` | states, cancellations |
| `highlight` | `rgba(255,255,255,.06)` | 1 px light line at the top of the card |
| `scrim` | `rgba(1,10,12,.72)` | veil of the dialogs |
| `grad-1` … `grad-4` | `#D9B54E → #9FE3A8 → #4FBF8E → #1F7A64` | thin bars, timers (gold → mint → green) |

The values were chosen by looking at the logo (the gold `#C9B562` and the background `#031D1E` are the dominant colours of the image):
the gold is lighter and more saturated than the banner's average colour to hold the text, the background is darker than the
logo's to give the surface steps the room they have in Nebula. The theme is dark: neon effects, `ADD` glows and
neon title text as in Nebula; the class colours remain those of the game.

### 4.2 Contrast

Computed with the WCAG 2.x formula (relative luminance, `(L1+0.05)/(L2+0.05)`), with the same rules as
FDCP's `Tests/test_theme.lua`, which Accord's test (M6.10) repeats for the three themes. The value is the **worst** among
the surfaces indicated:

| Rule | Minimum | Worst case (Accord) |
|---|---|---|
| `text-1` and `text-2` on every surface (`bg`, `surface-1/2/3`, `raised`) | 4.5:1 | `text-2` on `raised`: **6.88** (`text-1`: 9.27) |
| `text-3` on `bg`, `surface-1`, `surface-2` | 3:1 | **6.11** |
| `accent-text` on `bg`, `surface-1`, `surface-2` | 4.5:1 | **7.32** |
| `on-accent` on `accent` | 4.5:1 | **8.55** |
| `ok`, `warn`, `err` on `surface-1` | 4.5:1 | `err`: **7.02** (`ok` 8.09, `warn` 8.80) |
| `ok`, `warn`, `err` on `surface-3` and `raised` | 4.5:1 | `err`: **4.52** (`ok` 5.21, `warn` 5.67) |
| `ok`, `warn`, `err` texts on `bg`, `surface-1/2/3` and `raised`, in the three themes and in every mode of §10 (#495) | 4.5:1 | **≥ 4.5** |
| `err` badge (16 % tone under its text) on `bg`, `surface-1`, `surface-2`, same (#495) | 4.5:1 | **≥ 4.5** |
| `ok` and `warn` badge (16 % tone on a solid `surface-1` base), in the three themes and in every mode (#495) | 4.5:1 | **≥ 4.5** |
| `ok`, `warn`, `err`, `text-3` texts on a chosen row: written in `on-secondary-container` (`Theme.OnSelection`, #495) | 4.5:1 | **8.24** |
| `accent` on `bg` (non-text elements) | 3:1 | **9.34** |

All the rules are met with margin; no value needs correcting. The values are recomputed by the real test
of M6.10 (`Tests/test_theme.lua`: the table of this page and `UI/Theme.lua` say the same thing, and the worst cases are those of the table).

## 5. Logo and credits

| Element | Where |
|---|---|
| Addon logo in the game (`assets/logo-icon.jpg`, drawn for small sizes; `assets/logo-source.webp` is the logo of the pages) | title bar, entry in the AddOn Compartment and window icon; `logo_256` and `logo_64` textures generated by `tools/make_media.py` (M6.9). Proposal to the owner for the tab icon in the Guild window: [SPEC-10 Q2](SPEC-10-risks-open-questions.md), the logo in place of the client's banner |
| Guild Finder illustration (`assets/guild-finder-icon.webp`, the owner's, #529) | the *Guilds* destination without a guild and the on-screen icon without a guild; `guild_finder_128` and `guild_finder_64` textures cropped to a circle by `tools/make_media.py`; never tinted ([ui-icons §5](ui-icons.md), [SPEC-25 §9.4](SPEC-25-guild-discovery.md)) |
| NEBULA logos (`assets/nebula-logo-dark.png`, `assets/nebula-logo-light.png`) | only in the credits (About, M6.15): the dark one on the dark themes (Nebula, Accord), the light one in Aurora; used with the guild's permission |
| News window (approved, not built, #753) | the logo faded to 10 % behind the text, as a circle with a soft edge: `logo_news_256` made by `tools/make_media.py` from the same source ([§9.20](#920-the-news-window-issue-753)) |
| Credits | "Created and designed by Finland", "Made with the Italian guild NEBULA", link to the NEBULA page, Ko-fi, repository and reports (read-only boxes to copy), GPL-3.0 licence, `docs/third-party.md`, notice that it is fan-made and not affiliated with Blizzard |

No Blizzard art in the repository. The public name is only "Finland": no real name, e-mail or personal path
in any file ([CLAUDE.md](../../CLAUDE.md), privacy).

## 6. Which FDCP section each step uses

| Step | Sections of FDCP `ui-style.md` | Sections of this document |
|---|---|---|
| **M6.9** media, fonts, licences | §4 (fonts and licences), §7 (textures and performance), §3 "Icons" | §1, §5 |
| **M6.10** theme, assets, motion | §2 (tokens, shapes, motion, typography), §7, §9 (Glow, TextGlow, Px, Motion) | §1, §2, §4 |
| **M6.11** widgets | §3 (the whole table of components), §5 (verdicts) | §1 |
| **M6.12** window, title bar, tabs | §6 (window and tabs), §3 "Window", "Title bar", "Tabs" | §3 |
| **M6.13** views 1: Roster, member card, Professions | §3 (Table, Card, Badge, Chip, Class name), §6 | §3 |
| **M6.14** views 2: Reputation, Bank, Settings, removal of the old look | §3 (Switch, fields, slider, Dialog, Tooltip), §9 ("Colours only in the theme") | §2, §3 |
| **M6.15** About and credits | §3 (Card, pills), `UI/Windows/About.lua` | §5 |
| **M6.16** previews and release check | §8 (previews) | §4, §5, §8 |

## 7. What is not verified in the client

This specification is documentation only: **nothing has been tried in the real client**. As in FDCP §7, to be tried in
game before trusting the details: loading of TGA and fonts on Forever (M6.9); quality of the 9-slice at
fractional scale and `Px()` at several interface scales; `ADD` blending of the glows; propagation of the colour of font
objects; menus without `UIDropDownMenu` (the `ScrollBox` template and the `FauxScrollFrame` fallback are no longer needed: DataTable is its own
pool, §3). In addition, for Accord:

- the **dress of the Guild window** (M6.18): the names of the parts of `CommunitiesFrame` that are made transparent (`NineSlice`, `TitleContainer`, `PortraitContainer`, `CloseButton`, the own textures), whether Blizzard shows them again by itself, the look of the tab tiles and that no taint appears;
- the theme-tinted panel **inside** `CommunitiesFrame` (background, order of the layers above `Inset`, clicks, resizing of the Guild window) without taint and without new errors in combat;
- the look of the **Accord** theme on screen (the colours are chosen from an image, not from a test);
- the size of the standalone window, the search next to the tabs and the room for the five tabs (also in Italian) with search and Pop out in the narrow area of the Guild window (choices of M6.12);
- the logo as the icon of the Compartment and of the tab;
- the legibility of Orbitron and of the Italian accents in the title.

The previews ([ADR 0019](../adr/0019-design-previews-original-art-invented-data.md)) are redrawn in the new
look (M6.16, §8) and remain drawings, not screenshots.

## 8. Previews and comparison with FDCP (M6.16)

The design previews ([`mockups/`](mockups/README.md), [ADR 0019](../adr/0019-design-previews-original-art-invented-data.md)) are
drawn in the new look, with FDCP's tools adapted (`tools/make_mockups.py`, `mockup_lib.py`, `mockup_scenes*.py`,
`mockup_spec.py`; read only, ADR 0021):

- **Style sheet.** `mockups/html/accord.css` is **generated** by `tools/mockup_lib.py` (`--spec`): the tokens of the three themes (the same as
  `UI/Theme.lua`, §4) as CSS variables (`:root` is Nebula, `[data-theme="aurora"]` and `[data-theme="accord"]` the others) and, for each
  component of the kit, the rule that draws it with those tokens (§9): buttons (filled, tonal, outlined, text), filter chips and badges, segmented,
  drop-down list, fields, switch, badge, card, table (uppercase header on a rounded bar, sorted column in the accent
  colour, 32 point rows, chosen row in `secondary-container`), class square, bank slot. The class name is in the class colour
  on the dark themes and in the text colour in Aurora, as in the addon. The fonts are those of the addon (`Media/Fonts/`, SIL OFL 1.1): no
  game font and no resource from the network.
- **What is drawn** (redrawn from `v1.0.1`, 2026-12-27). The real layout: the rail, the bar of the page with its name, search, refresh and help, the menu
  of pages (open in the standalone window, as icons in the guild window, §9.11.1), and Settings and Info as cards in two columns. All the texts are read from the
  language files. The Guild window is drawn as the addon dresses it (§3, M6.18): themed frame, guild name, cross and tabs as tiles, with generic line icons in place of those of the game (no Blizzard art).
- **Which previews.** The [index](mockups/previews/README.md) lists them all: every main page and state in Nebula, some again in **Aurora** and in **Accord**, four in
  Italian. The four annotated pages (`mockups/img/`) show the Accord tab, the member card, the requests and the design system (the three themes and the kit).
- **From the same scenes** (2026-12-27): the images of the CurseForge page ([`docs/curseforge/`](../curseforge/README.md), `tools/make_curseforge.py`) and the
  animated tour (`mockups/tour.gif`, `tools/make_animation.py`).
- **Comparison.** `mockups/compare/accord-vs-fdcp.webp` (`tools/make_compare.py`) puts the Accord previews next to those of FDCP
  for the same kind of screen (table, card and switches, About page, light theme, logo theme, tokens): it serves to see at a
  glance whether the two addons are still a family. It is a committed image; it is redone by hand when the previews of either change.
- **Check.** `tools/check_docs.py` builds every scene from the language files (a removed or renamed text breaks the preview that
  uses it) and fails if a preview is missing, if the style sheet or an annotated page is out of date, if an image exists that no
  scene produces or if the comparison sheet is missing. In the wiki and in the READMEs no "previous look" note remains.

They remain drawings in the browser, **not screenshots**: every image says so in the strip at the bottom. When the owner has the real
screenshots, they replace the previews view by view (ADR 0019, rule 6), and the release check
([`release.md`](../checklists/release.md), step 7) compares the screen with the preview and with FDCP.

## 9. The Material 3 rules (ADR 0027)

Since 2026-11-27 the **structure** of the interface follows Material Design 3 ([m3.material.io](https://m3.material.io)),
adapted to an addon used with the mouse inside the game ([ADR 0027](../adr/0027-material-3-rules-adapted-to-accord.md)).
The **look** remains that of FDCP (§0–§4: the three themes, their values, the fonts). Where this section and the previous ones say
different things about sizes, states, shapes or components, **this one** applies. The M3 sizes are in dp; here they are in game
**points**. The M3 values quoted were read on the site on 2026-11-27 (colour roles, states, shapes, typography, tabs,
buttons, chips, lists, dialogs, menus, tooltips, badges, side sheets, segmented buttons).

### 9.1 Colour roles

Every part of a widget uses a **role**, never a token chosen by eye. The pairs are used only as M3 intends: an
*on-…* colour goes on its container, and the pair meets 3:1 for elements and 4.5:1 for text (§4.2).

| M3 role | Accord token | Use |
|---|---|---|
| surface | `bg` | background of the window and of the body of the views |
| surface container lowest / low | `bg` / `surface-1` | filled cards, title bar, side sheet |
| surface container | `surface-2` | table headers, menus, fields |
| surface container high | `surface-3` | nested containers, rich tooltips |
| surface container highest | `raised` | highlighted filled cards, track of the off switch |
| on surface | `text-1` | main text and icons |
| on surface variant | `text-2` | secondary text, inactive tab labels, icons |
| *(added by Accord)* | `text-3` | metadata and muted text (hours, counts), never for text that must be read in order to act |
| outline | `outline` (2026-11-30) | border of fields, menus, chips, outlined and segmented buttons and of the off switch: 3:1 on the surfaces (WCAG 1.4.11); on hover of the fields `text-2` |
| outline variant | `border` (dividers: `border-subtle`) | dividers, outlined cards, window |
| primary / on primary | `accent` / `on-accent` | filled button, tab indicator |
| *(added by Accord)* active control | **`control-active`** (#437) | ticked box, chosen chip and segment, switch on, slider, open Select and chosen entry, focus and selected text of the fields |
| primary as text | `accent-text` | label of the active tab, sorted column, text buttons, links |
| secondary container / on secondary container | **new**: `secondary-container` / `on-secondary-container` | tonal button, selected row of a list or table |
| tertiary | `accent-2` | complementary accents (gradient of the title with the effects) |
| error / on error | `err` / **new** `on-error` | errors, action badges (bank requests) |
| inverse surface / inverse on surface | **new**: `inverse-surface` / `inverse-on-surface` | simple tooltips, snackbar |
| scrim | `scrim` | veil of the dialogs |

The new tokens have a value per theme (Nebula, Aurora, Accord), chosen in step M12.6 and checked by
`Tests/test_theme.lua` with the rules of §4.2: `on-secondary-container` on `secondary-container` and `inverse-on-surface`
on `inverse-surface` at least 4.5:1, `secondary-container` distinguishable from `surface-1` (at least 1.3:1, it is a fill,
not a border). `ok` and `warn` remain Accord roles for the states, as today.

The values chosen in M12.6 (`UI/Theme.lua`), with the contrast computed by `Tests/test_theme.lua`:

| Token | Nebula | Aurora | Accord |
|---|---|---|---|
| `secondary-container` | `#3B2A52` (muted plum) | `#C8DAF0` (light blue) | `#3D4426` (dark olive gold, the banner's gold muted) |
| `on-secondary-container` | `#EBDDF8` | `#0A2A4F` | `#F1E7BE` |
| `inverse-surface` | `#E9E2F0` | `#24303D` | `#DDEBE3` |
| `inverse-on-surface` | `#251B30` | `#EEF3F7` | `#10292A` |
| `on-error` | `#3D0509` | `#FFFFFF` | `#3D0702` |
| `control-active` (active control, #437, 2026-12-02) | `#2EC4A6` (teal, chosen by the owner) | `#00695F` (dark teal) | `#3DD9BA` (light teal) |

| Rule | Minimum | Nebula | Aurora | Accord |
|---|---|---|---|---|
| `on-secondary-container` on `secondary-container` | 4.5:1 | 9.90 | 10.12 | **8.24** |
| `inverse-on-surface` on `inverse-surface` | 4.5:1 | 12.99 | **12.01** | 12.43 |
| `on-error` on `err` | 4.5:1 | **5.92** | 6.73 | 6.72 |
| `secondary-container` on `surface-1` | 1.3:1 | 1.51 | **1.42** | 1.60 |
| `inverse-surface` on `bg` (the tooltip stands out from the window) | 3:1 | 15.83 | **12.58** | 14.94 |

The worst case is in bold, and the test checks it. On the dark themes `inverse-surface` is light and `on-error` is a
dark ink (as in dark M3); on Aurora the opposite.

**The active control** (`control-active`, #437, owner, 2026-12-02; it replaces `filter-on` of #390): every
**form control** in use has a theme teal that **is not the colour of any class** (in the addon names and
rows are painted in class colours, so a blue or orange control looked "the mage's" or "the druid's"):
ticked box, chosen chip and segment, switch on, slider, open Select and its chosen entry, focus ring and selected text of fields and text areas, tick of the to-do items, chosen tile in the crest and
banner editor. **`accent` stays as it is** for tabs, filled buttons and menus. Rules, checked by `Tests/test_theme.lua` in
every theme and vision mode:

- at least 4.5:1 on `bg`, `surface-1…3` and `raised`; what sits on top (tick, label, handle) is `surface-1`,
  at least 4.5:1 on the colour;
- at least **15** of distance (CIEDE2000) from every class colour (Warrior, Paladin, Hunter, Rogue, Priest,
  Shaman, Mage, Warlock, Druid), also in the darkened version of the light theme;
- the chosen entry of a menu is a veil of `control-active` at 24 % (the text stays `text-1`, or in the class colour), with
  the tick in `control-active`; the selected text of a field is the same colour at 40 %.

It is not a token of the vision modes: in Normal and in the `rg` and `by` modes it stays the same, and the state is never conveyed by
colour alone (the tick, the moved handle).

**The colours of the quest levels** (M16.4, [SPEC-20 §7](SPEC-20-guild-quests.md#7-ideal-level-and-colours-m164)): five
more tokens, the same in meaning in the three themes, with at least 4.5:1 on `bg`, `surface-1…3`, `raised` and
`secondary-container` (`Tests/test_theme.lua`). The colour is never the only mark: the cell says the level and the tooltip
the band in words.

| Token | Nebula | Aurora | Accord |
|---|---|---|---|
| `quest-gray` | `#A59BB4` | `#4F5D6B` | `#9DB8AD` |
| `quest-green` | `#4FD08F` | `#146440` | `#62D694` |
| `quest-yellow` | `#F7E34F` | `#665800` | `#F7E34F` |
| `quest-orange` | `#FF9A3D` | `#973B00` | `#FF9A3D` |
| `quest-red` | `#FF737A` | `#B01F26` | `#FF9189` |

### 9.2 States

A **state layer** sits between the container and the content, has the **colour of the content** (the *on-…* role, or
the colour of the label or icon if there is no container) and a fixed opacity:

| State | Opacity |
|---|---|
| mouse-over | 8 % |
| focus (keyboard, active field) | 10 % |
| press | 10 % |
| drag | 16 % |
| disabled | content at 38 %, container at 12 % of `text-1`, no layer |

One layer at a time. It replaces the **white** layers at 8 % and 12 % of M6.11 (`Widgets.HOVER`,
`Widgets.PRESSED`): on the light theme Aurora the white was not visible. The press remains also as a slight shrinking
(`Motion.Press`) if animations are on.

In the code (M12.6): the opacities are `Theme.STATE`; the kit has a shared helper, `Widgets.StateLayer(frame, token, opts)`
(a texture between container and content, of the content's colour, with the component's shape), `Widgets.SetState(layer,
state)` and `Widgets.TrackState(frame, layer)` (hover and press hooked up). It is used by the button (label
colour, faded in 120 ms), the chip, the segments, the tabs, the close button of the title bar, the
rows of `Widgets.RowHover`, of the table and of the menu (layer of `text-1`). `Widgets.HOVER` and `Widgets.PRESSED` remain
as names, with the values 0.08 and 0.10. The disabled state of the button, the chip and the segments follows the table row
(before it was the whole widget at 45 % or 55 %).

### 9.3 Shapes

The M3 scale: **0, 4, 8, 12, 16, 28, full**. The missing slices are added to the media (`rr_fill_4`, `rr_ring_4`,
`rr_fill_16`, `rr_ring_16`, `rr_fill_28`, `rr_ring_28`); "full" is the pill that already exists.

| Radius | Components |
|---|---|
| 0 | tables (rows), dividers, bars |
| 0 (flat outline, #436) | boxes, choice chips, text fields and areas, Select and its menu |
| 4 | simple tooltips, snackbar, selected row |
| 8 | table header, small containers |
| 12 | cards, Accord window, tab tiles in the Guild window, rich tooltips |
| 16 | side sheet (the member card) |
| 28 | dialog |
| full | buttons, segmented buttons, badges, switches, tab indicator (at the top) |

In the code (M12.6): `Theme.SHAPES` gives the M3 names (`none` 0, `extra-small` 4, `small` 8, `medium` 12, `large` 16,
`extra-large` 28, `full`) and `Theme.ShapeSlice(shape, "fill" | "ring")` the slice of the media (`large` → `rr_fill_16`,
`full` → `pill`, without ring); `Theme.Panel` also accepts the name of the shape. Since M12.7 cards and dialogs are at 12 and 28;
the radii 18 and 20 (`rr_fill_20`, `rr_ring_20`) draw the full shape of controls 36 and 40 tall (`Widgets.FullRadius`:
the `pill` is exact only at 32 and has no ring).

**Flat outlines** (#436, 2026-12-02): a form control is a **flat** rectangle, without soft rings:
a solid square fill (`Theme.Flat`) and four solid sides (`Theme.Outline`), each a whole number of **physical
pixels** at the effective scale (at least one), without the engine's snapping. A 9-slice ring of 1 point fell between two
pixels at fractional scales: one side sharp, another half gone. The outlines are re-measured when they appear, change
size or when the interface scale, the resolution or the window size change (`Theme.RefreshOutlines`).
Only the curved shapes (pill buttons and segments, round chips) and the decorative containers with radius
8 or more remain ring-based.

### 9.4 Typography

The M3 roles, with FDCP's fonts and, for text and labels, **one point below** M3: it is the size of the game's text.

| M3 role (M3 size) | Accord font | Size in Accord | Use |
|---|---|---|---|
| Headline small (24) | `Display` (Orbitron) | 22 | the "AZEROTH ACCORD" title |
| Title large (22) | `H1` | 18 | title of the dialogs and of the member card |
| Title medium (16, medium) | `H1` | 16 | card titles |
| Title small (14, medium) | `Tab`, `H2` | 14 | tab labels, section titles |
| Body large (16) | `Body` | 14 | long text (handbook) |
| Body medium (14) | `Body`, `BodyMedium` | 13 | text and cells of the tables |
| Body small (12) | `Small` | 11 | help text, subtitles, tooltip |
| Label large (14, medium) | `Button` | 13 | buttons, chips |
| Label medium (12, medium) | `Eyebrow` | 11 | eyebrows, column headers |
| Label small (11, medium) | `Th`, `MonoSmall` | 10 | badges, small labels |

In the code (M12.6): `Theme.TYPE_ROLES` binds each role (`"title-large"`, `"body-medium"`…) to a font object;
`Theme.Font`, `Theme.NewText` and `Widgets.Text` accept the name of the role like an id. `TitleLarge`
(SemiBold 18) and `BodyLarge` (14) are added; `MonoSmall` goes from 11 to 10 as the table says. The existing ids remain.

The "emphasized" styles of M3 (heavier) are used only for the active choice: the active tab, the selected row,
the main action.

### 9.5 Spacing, density and elevation

- **4-point grid**: margins and spaces are multiples of 4 (4, 8, 12, 16, 24). View margin 16, space between
  cards 12, card padding 16.
- **Density**: M3 takes away 4 points for every step of density. Accord uses **step −2** for tables, toolbars and
  menus: controls from 32 to 36 points, table rows from 32 to 36 (M3's list row is 56: too much for
  a guild of 60 members). The minimum click area is **32 points**: M3's 48 are for the finger.
- **Tonal elevation**: the levels are made with the surface containers (§9.1), not with shadows. The **shadow** remains
  only for what floats: the Accord window, the member card, menus, dialogs and rich tooltips.

### 9.6 Components

| Component | Sizes (points) | Colours and shape | When it is used |
|---|---|---|---|
| **Tabs** (primary) | 48 tall; 3 indicator under the label, rounded at the top (3, 3, 0, 0), at least 24 wide and inset 2 per side; 1 divider under the bar | active label `accent-text`, inactive `text-2`; indicator `accent`; divider `border`; state layer on the tab; **no glow, no fill** | the pages of a destination (the row at the top, §9.11) |
| **Filled button** | 40 tall (36 in toolbars), padding 24 (16 with icon), Label large label | `accent` / `on-accent`, full shape; with effects on, the accent glow | **a single** primary action per view or dialog |
| **Tonal button** | as the filled | `secondary-container` / `on-secondary-container` | important secondary actions (Export, Columns) |
| **Outlined button** | as the filled, border 1 | border `border`, label `text-2` | alternative actions, "Cancel" |
| **Text button** | 40 tall, padding 12 | label `accent-text`, no container | minor actions in cards and dialogs |
| **Icon button** | 40 (32 dense), icon 20 | icon `text-2`, round state layer | close, show more, the likes heart |
| **Filter** (checkbox type, #390, 2026-12-02) | 32 tall; square box 18 at 8 from the edge, icon 18 at 6 from the box, label at 8, 12 after | **no fill, no border**; off: box with flat outline of 2 in `text-3` (stronger than `outline`; on hover `text-2`), label `text-2`; on: box filled `control-active` with the tick in `surface-1`, label and icon (filled) `control-active`; on hover a state layer behind the whole filter. The width **does not change** with the state | the yes/no filters of the views (Online, Only mains, Also show closed…) |
| **Choice chip** | 32 tall, padding 16 (8 with icon), icon 18, space 8 | flat rectangle (#436; the round ones remain circles). Off: 1 outline `outline`, label `text-2`; chosen: `control-active`, no border, **tick** on the left, label `surface-1`. With an icon of its own: the icon stays on the left in both states, with no tick; **filled** when chosen (in the group finder filled also when off, §9.10) | a choice among several entries (`Widgets.ChipRow`: modes, periods) and the true labels (`style = "chip"`); the round chips |
| **Segmented buttons** | 40 tall (32 dense), border 1, minimum padding 12, space 8 | chosen segment `control-active` with tick, text `surface-1`; full shape (a single silhouette, #440) | exclusive choices of 2 to 5 entries (theme, font, modes of a view) |
| **Menu** (Select, #387, and the menus opened by a click: Sort, right click, columns) | 112 to 280 wide (at least as wide as the field), entry 32 tall on one row, padding 12 | **flat** (#436): `surface-3`, 1 outline in `outline`, no shadow, no radius, 4 below the field; chosen entry veiled with `control-active` (24 %) with the tick on the right in `control-active` | the drop-down menus (All classes…) |
| **Text field** | 40 tall (dense), flat rectangle | 1 outline `outline` (on hover `text-2`), on focus 2 points `control-active`, selected text in `control-active` at 40 %; Body label | search, Discord, editor |
| **Card** | padding 16, radius 12 | filled `surface-1`, outlined `bg` + `border` border; shadow only if it floats | groups of content |
| **Table** (DataTable) | rows 32 to 36, header 32 | header `surface-2` radius 8, Label medium text `text-3`; row on hover: 8 % layer of `text-1`; chosen row `secondary-container`, with the state texts and `text-3` in `on-secondary-container` (#495) | long lists (roster, bank, logs) |
| **Side sheet** (member card) | up to 400 wide (today 340), padding 24 (16 dense), header 72 | `surface-1`, radius 16, shadow | the detail of an element next to the list |
| **Dialog** | 280 to 560 wide, padding 24, space 8 between buttons | `surface-3`, radius 28, `scrim` behind; Title large title | confirmations, choices that block |
| **Tooltip** (a single form, #391, 2026-12-02) | padding 12, up to 280 wide, at least 32 tall; 6 below the title, 4 between rows | `surface-3`, ring of 1 in `border`, shadow, radius 8; Body medium title `text-1`, rows `text-1`, secondary rows `text-2`; a row of a type (`ok`, `warn`, `err`) has the type's icon (14) in its colour and the text in `text-1` | every tooltip of the addon, of one row or many |
| **Badge** | small: 6 dot; large: 16 tall, up to 34 wide, padding 4 | `err` / `on-error`, full shape | things to do (bank requests, counts) |
| **Switch** | track 40 × 20 in a 40 × 32 click area; handle 12 off, 14 on (owner, 2026-11-30) | on: track `control-active`, handle `surface-1`; off: track `raised`, 2 border `outline`; the track is the whole `pill` texture, **never 9-slice** | yes/no settings |
| **Progress bar** (ThinBar) | track 4 | `accent` on `surface-3` | loading, timers |
| **Snackbar** | radius 4 | `inverse-surface` / `inverse-on-surface` | brief confirmations |
| **On-screen notice** (toast) | 360 wide, at least 72 tall, radius 16 | `toast-surface` with a ring of 2 in `toast-accent` (§9.12) | the notices of the notification centre |
| **Divider** | 1 | `border-subtle` | separate rows and sections |

**Status (M12.7).** The kit (`UI/Widgets/`) and the member card follow the table; `Tests/test_widgets.lua` checks
sizes, roles and states of every component. Where a rule was adapted, and why:

- **Button styles.** The M6.11 names (`primary`, `secondary`, `ghost`, `neon`) are gone (M12.8): the views
  ask for `filled`, `tonal` (the default), `outlined` or `text`. The gradient is gone (buttons are flat,
  ADR 0027).
- **Segmented buttons dense by default** (32, 40 with `dense = false`): in Accord they sit only in bars, page selectors
  and forms (§9.5). Every segment always keeps the place of the tick, so the choice moves nothing.
- **A single pill silhouette** (#440, 2026-12-03): outline, fill of the chosen segment and state layer close
  the ends of the row with the **same semicircle** (`circle`; for the outline `circle_ring_32` and `circle_ring_40`,
  ring of 1 point, joined above and below by two lines), **never 9-slice**: the client drew the outline with corners
  squarer than the choice.
- **Drop-down field** 32 tall (the table only says the menu): it sits in toolbars. States (#387,
  2026-12-02): on hover the `text-2` border and a state layer of `text-1` (8 %, pressed 10 %), open 2 points of
  `control-active` and the arrow up, disabled at 38 %. Its menu is as wide as the field, even beyond 280, as M3 does for
  a menu tied to a field; wider, up to 280, for a long entry. The menu is a child of the screen on the `FULLSCREEN_DIALOG`
  strata, above everything (also above the controls of a dialog); with the menu open Up and Down move one row,
  Enter chooses it and **Esc closes only the menu**, not the window (out of combat; the other keys go to the
  game). An entry sits on one row: when cut, it is read in full in the tooltip. The filter while typing is #382.
- **One look for every menu** (owner, 2026-12-27; the flat look of #436 had reached only the drop-downs). `Widgets.Menu`, the
  menu of a click (*Sort*, the right click, the Roster columns, *Hide*…), and the menu of `Widgets.Select` take their surface
  from `Widgets.MenuSurface` (`surface-3`, 1 outline in `outline`, no radius, no shadow) and their chosen entry from
  `Widgets.MenuChosen` (the 24 % wash and the tick at the right in `control-active`). Where **several** entries can be on
  (the menu stays open: the columns, the ranks), each one has its tick at the **left** in `control-active` and no wash, as a
  filter does. An icon sits at the left in `text-2`; a heading starts at 12; an entry is one line and, when cut, is read in
  full in the tooltip. A panel of filters under a button (the *Filter* of the Auction house) has the same surface. A
  view never draws a menu of its own (`Tests/test_widgets.lua`). The box of a task in the to-do list has the measures and
  the states of the filter's box (`Widgets.CHECK_CHIP`).
- **Drop-down menu with the bar** (owner, 2026-11-30; `Widgets.Select`): the menu shows at most **5 entries**
  (`Widgets.MENU_ROWS`). With more entries it has on the right an always visible **scroll bar** (`border-subtle`
  track, `text-3` thumb as in §9.9, 6 wide, responds over 16): it is dragged, a click on the track takes you there, the wheel
  moves one row. The menu opens on the chosen entry and does not lose its place if the entries change while it is open. An
  entry that is a **class** is written in the class colour, even in the closed field (in the light theme in `text-1`, like
  names). Used in the *Class* filter of the roster and in the build dialog.
- **Heights in the views** (M12.8): three sizes, `Widgets.HEIGHT`: 40 in dialogs and pages, 36 (`dense`) in
  toolbars and form rows (buttons and fields), 32 for a button inside a list row.
  Chips, drop-downs and segmented buttons stay at 32.
- **Badge.** The `err` badge is for things to do (4 points per side, at most 34). Status labels (Online, Main,
  version, counts that only inform) are the same widget in the tint of the state at 16 % (the `ok` and `warn` tints
  on a solid `surface-1` base, so the contrast does not depend on the surface below, #495), with 8 points per side
  and no maximum width: a red badge would say to act.
- **Dialog**: the minimum of 280 always applies; the maximum of 560 applies to confirmations and choices, not to windows with a
  long text or a table (diagnostics, export, backup, recruitment, review), which would be
  unreadable.
- **Tooltip** (#391, 2026-12-02; it replaces the two forms of M12.7 and the `accent-text` title of 2026-11-27): a
  single form, dark and raised in every theme (also Aurora), so a one-line hint and a five-line one have the
  same form and none dazzles. The title is in `text-1` of medium weight, never orange (orange says "action"); a
  secondary row is `text-2`, never `text-3`; the accent tokens are read as text. The meaning is never in colour alone:
  an `ok`, `warn` or `err` row has the type's icon (`check_circle`, `warning`, `error`, §9.10). The full texts
  of the cut cells of a table are all alike, without a title. The game's `GameTooltip` serves only for items and
  spells, always through `Tooltip.Item` and `Tooltip.Spell`, with the addon's rows in the game's colours
  (`Theme.GameColor`); no view calls it by itself (`Tests/test_widgets.lua`), except the addon menu button
  (`Core/Init.lua`), which that API requires. Appearance delay and Esc on the tooltip: not done (the tooltip shows
  at once and disappears when the mouse leaves).
- **Card**: the light line at the top of the dark themes remains (it is FDCP's look, §0); the filled card no longer has the border.
- **Snackbar**: no coloured mark of the tone (on the inverse colours the contrast would not hold). The notification
  toast (`UI/Toast.lua`) followed these rules from M12.8 to 2026-11-29; it now has its own (§9.12).
- **Filters** (#390, owner, 2026-12-02; it replaces the filter chip of M12.7): `Widgets.Chip` is by default a
  **checkbox** filter, without fill and without border; the box is always there, so a click does not move the row (before, the
  chosen chip widened by the tick and the row rearranged itself). `style = "chip"` keeps the M3 chip for choices among
  several entries (`Widgets.ChipRow`) and the true labels; the chosen chip widens by the tick and whoever lays them out by
  width lays them out again (`onResize`). The round chips (icon only) remain chips.
- **Chip in the colour of a role** (issue #382, `Widgets.Chip` with `hue = { r, g, b }`): always filled in that game colour, dimmed when off (28 %), filled when on with the white icon, nearly transparent when disabled; no border. Only for the roles (`Assets.ROLE_COLORS`, the colours of the game's role buttons); the icon remains the mark that does not depend on colour.
- **Menu filtered by typing** (issue #382, `Widgets.Select` with `filter`): a search field at the top of the menu takes the keyboard when it opens; typing keeps the entries that contain the text (case-insensitive, without colours or icons), Enter takes the first, Esc closes. For long lists (the instances of *Create group*).

**Status (M12.8).** The views use the kit according to the table; `Tests/test_ui_m3.lua` opens every view, page and the
main dialogs of the invented guild and checks **at most one filled button** and the heights. The choices:

- **The filled button** is the action that concludes the view's work (Save the declaration, Sign up, Call the
  rally, Apply, Publish, Send the request, Review). Where a button repeats on every row (Accept, Invite,
  Approve) it is tonal; the Settings page has no primary action and has no filled buttons. In a dialog the filled one
  is on the right, "Cancel" and the alternatives are outlined, "Close" next to an action is text.
- **Chosen row** in `secondary-container`: the table (`isSelected`) in Roster, Groups and guild Addons, and
  `Widgets.Selection` in the lists drawn by the views (handbook and revisions, request opened from the Action Centre,
  person chosen in the line-up). The little bar and the accent tint of M6.14 are gone.
- **Rows**: 32 in tables and lists; 36 when they contain a button (the button is 32 tall); 44 in rows
  of two lines of text. Text-only lists (Season, Events, Rallies, Availability, Raid) are not tables and
  stay at 20 points; the cells of the availability map (26 × 20) are a chart.
- **Multi-line fields** (`Widgets.TextArea`): the same look as the text field. **Chips** laid out wrapping with
  `Widgets.Flow` where the width is not fixed (roster columns, mentor topics, group types).
- **Toast** (`UI/Toast.lua`): the snackbar rules (superseded on 2026-11-29 by §9.12). **Guild window**: the tile of the chosen tab is
  `secondary-container`, without glow; its counter is the kit's badge.
- **Dialog**: the title is `:SetTitle` (title large); the buttons sit 24 points from the edges.

None of this has been tried in the real client.

**Revision 2026-12-02 (UI-01, UI-03, UI-05, UI-11, UI-12), in the shared widgets:**

- **One Esc, one layer.** The game's Esc hides in one go all the visible frames of `UISpecialFrames`. A named dialog, the menu (`Widgets.Menu`) and the side panel of the bank request, while they are open, remove from the list
  the other visible Accord frames (`Widgets.HoldEscape`) and put them back one frame after closing: the first Esc
  closes only the top layer, the second the one below, the last the window. The dialog on opening brings itself to the
  front (`Raise`) and the veil also stops the wheel.
- **Confirmation with the second click.** A "press, then Confirm" button in the same place is created with `confirm = true`: a
  click that arrives within `Widgets.CONFIRM_GUARD` (0.4 s) of the change of its label does not count, so a double click
  does not confirm (vote and cancellation of a poll, deleting kudos, *Clear* of the notices, Save/Cancel/Remove
  of the talent editor, *Take back* and *Remove logo* of the public profile).
- **A single rule for destructive actions** (review U-07, #488): what deletes, removes, cancels or zeroes and cannot be
  redone with a click asks for the second click (*Confirm*, `CONFIRM_BUTTON`, with `Widgets.Confirmed`, the same guard of
  0.4 s): *Cancel* and *Fulfilled* of the bank requests, *Remove label*, *Clear absence* (officers), *Delete the note*,
  *Cancel entry*, *Close season*, *Reset to defaults* of the inactivity thresholds, *Discard changes* of the public profile and
  *Reset* of the application reply text. From a right-click menu the entry counts as the first click: *Confirm*
  appears on the row's button or in the dialog. What can be redone at once (removing a row from the shopping list or from the
  wish list, closing a group or a rally, one's own absence, the columns) stays at one click.
- **Limits in bytes.** `Widgets.EditBox` with `maxBytes` stops the text at the data's limit in bytes, at a whole character
  ([SPEC-27 LANG-63](SPEC-27-languages.md)).
- **Widths.** A width given to a button is a minimum: a longer label (a translation) widens it, with or
  without icon. The title of a column sits in the column (minus the room for the arrow), on one row, cut with
  ellipsis and whole in the tooltip; it is in capitals with `Normalize.Upper` (accents and Cyrillic included).
- **Sorting.** A cell whose text reads as a number sorts as a number only if it is finite: "nan" and "inf"
  (a player named Nan) remain texts, and a NaN value counts as empty.

### 9.9 Always-sortable tables (owner, 2026-11-27)

**The scroll lane** (#388, #386, 2026-12-02): every table keeps on the right a 12-point lane
(`Widgets.TABLE_LANE`) where the scroll bar sits; rows and columns end before it, so a button (also the
row icons of #442), a number or a text of the last column never go under the bar. The lane is there even when
the list does not scroll (the columns do not move when it starts to scroll); only tables without a bar
(`noScrollbar`, inside a page that scrolls) do not keep it.

**The scroll bar** (#460, review A-01, 2026-12-03; it replaces the 4-point indicator that could not be
dragged). It is the same bar as choice lists, side menus and the member card (`Widgets.ScrollBar`; in the
card it scrolls in points, sits in the right margin and a click on the track pages, without Page Up and Page Down):

| Aspect | Rule |
|---|---|
| When it is there | only if the rows are more than the visible ones; otherwise it is hidden |
| Sizes | track and thumb 6 wide (`Widgets.SCROLL_WIDTH`) in the centre of the lane; **it responds over all 12 points** of the lane and no further, so never on the row buttons |
| Thumb | as tall as the visible part of the list, at least 24; the position says where one is |
| Dragging | the thumb stays where it was grabbed and takes you to the corresponding row |
| Click on the track | **one page** (the visible rows) toward the pointer, one per click. In drop-down and side menus the jump of §9.6 remains |
| Wheel | three rows, as before, also above the bar |
| Page Up / Page Down | one page, with the pointer over the table (below) |
| Colours (`Widgets.SCROLL_TOKENS`) | track `border-subtle`, thumb `text-3`; on hover `text-2`, while held `text-1`. They apply to **all** the bars of the addon (before the thumb was `outline`, below 3:1 on the track) |
| Interface size | dragging and clicking read the pointer in the bar's units (§9.15), so they hold at every scale |

Contrast of the thumb on the track (the track composed on the surface below; WCAG 1.4.11, minimum 3:1), the worst
case among `bg`, `surface-1`, `surface-2`, `surface-3` and `raised`; the colour-vision mode (§10) does not change
these tokens:

| Theme | `text-3` (at rest) | `text-2` (hover) | `text-1` (held) |
|---|---|---|---|
| Nebula | 4.14 | 6.66 | 11.04 |
| Aurora | 4.33 | 6.09 | 12.37 |
| Accord | 3.60 | 5.54 | 7.46 |

**Keys.** Tables have no keyboard focus (in the kit only the text fields have it), so Page Up and
Page Down apply **with the pointer over the table**. The keyboard is taken only then, only while the bar is visible
(`t.keys` is its child) and **never in combat**: the game protects `SetPropagateKeyboardInput` in combat, and
without it the frame would hold all the keys. The other keys (Esc included) go to the game; with a text field
active the keys go to the field. The pointer test is geometric (`IsMouseOver`): a box drawn over the
table does not stop it. Not tried in the real client.

**Minimum width of a column** (#389, 2026-12-02): a flexible column with `minWidth` takes that width
before the others share the rest; on a column of names it replaces the measure of 30 characters. The
*Item* column of the bank requests is at least 160 and takes the larger part of the free space (2.4 against 1.4 for the
requester and 1.0 for the details).

**Names column** (owner, 2026-12-01): a column with player names is at least as wide as an icon, two spaces and 30 characters of the Body font (`Widgets.NameWidth()`). `Widgets.DataTable` recognises it by the id (`Widgets.PERSON_IDS`: `name`, `who`, `author`, `by`, `from`…) or by `person = true`; `person = false` excludes it. A fixed column of names does not shrink below that size; a flexible one takes it before the others share the rest.

- **Every list with columns** is a `Widgets.DataTable` with the **header**. A click on a column sorts **ascending**, a second click **descending**, and the sorted column has the arrow and the `accent-text` colour. No hand-made list with columns.
- A column that makes no sense to sort (a button, an action icon) has no click, and its header stays empty or carries the name without an arrow.
- **Card lists without columns** (handbook pages, board announcements) have a **"Sort by"** menu with the same behaviour: the chosen entry and then ascending or descending.
- The chosen sort is remembered per view and character, as in the Roster.

**Implementation (M13.8).**

- **Table** (`Widgets.DataTable`): a click sorts ascending, the second descending; rows without a value (empty) go
  **to the bottom in both directions**; on a tie the order given by the view remains. With `memory` the choice is saved in
  `char.ui.tableSort[<table>]`; the Roster continues with `char.ui.sort`. `sort` is the initial order with its arrow;
  without it, the order of the data applies, without an arrow. `level` keeps nested rows under their own (the crafters under the
  recipe, the accounts under the band in the review).
- **Without a click**: the columns of buttons, of icons without a title and the rank place (`#` of Likes and Donations,
  which follows the chosen order).
- **"Sort by" menu** (`Widgets.SortMenu`): the handbook pages (handbook order, title, last edit; the
  arrows to move a page exist only in the handbook order) and the suggested mentors (suggested, name, joined).
- **Mixed pages** (`Widgets.Sheet`): Season, Events, Raid, Rallies, the Social index and the Map of the groups are pages
  of text rows in which every list with columns is a table as tall as the rows it shows; the wheel scrolls the
  whole page. The loot page has the cost table.
- **They are not tables**: paragraphs of names separated by commas (answers, line-up, who is missing, availability), the
  cards, the login summary, the welcome list and the settings (forms, not lists). The availability grid
  is a chart.
- The list of bank requests (*Inbox*, for everyone since 2026-12-01) has no sort chips and sits on one row per
  request.

Not tried in the real client.

### 9.10 Icons: Material Symbols (owner, 2026-11-27)

- **All the icons of Accord's own interface** come from Google's **Material Symbols Rounded** (**Apache 2.0** licence, compatible with GPL-3, cited in `docs/third-party.md` and in the credits). They are **outlined** by default, **filled** for the active state: the chosen view, the switch on, the chosen filter. **Two exceptions, always filled** (owner, 2026-11-29): the icons of the pages of the **Groups** destination (the type of a group, the marks of a quest, the roles) and the **three role icons** throughout the addon.
- **A single set of role icons** (owner, 2026-11-29): `shield` (tank), `medical_services` (healer) and `swords` (damage), those of the roster, filled. Every place that shows a role uses these; no other image, letter, texture or game atlas stands for a role. **Group finder slots** (issue #557, [SPEC-22 §7.4](SPEC-22-group-finder.md#74-the-list); it takes the place of the M18.3 rule, "the free slot is the outlined icon"): the icons are **always filled**, **white** if the slot is free and **in the role colour** (`Assets.RoleColor`, that of the Tank, Healer and Damage buttons) if it is taken. So that the white and the colours show in the light theme and on the chosen row, every slot icon has a **dark background** behind it (`bg` in the dark themes, `text-1` in the light one); a closed row dims them to 45 %. **Only in the red-green and blue-yellow colour-vision modes** the free slot is also the **outlined** icon (`Assets.SetSlotIcon`), the only case of an outlined role, so free and taken differ by shape and not only by colour. An M9 announcement, without roles, stays with the person in the text colour.
- The icons are built with a tool in `tools/` into **a single atlas** that contains only the icons used, with the Material Symbols names (`groups`, `inventory_2`, `menu_book`…). The icon sheet drawn by Accord (`Media/icons.tga`) goes away.
- Sizes: 20 points in buttons and tabs, 24 in the navigation rail, 18 in chips; colour of the content's role (§9.1).
- **An exception to Material Symbols: the dragon** (owner, 2026-11-30). The raids have `dragon`, a dragon's head in profile **drawn by us** (Material Symbols has none), under the GPL-3 licence of the rest of the addon: polygons on the 24-unit grid in `OWN_GLYPHS` of `tools/make_icons.py`, supersampled like the other glyphs; the filled one is the silhouette with the empty eye, the outlined one is a stroke 1.6 units wide along the inner edge with the filled eye. It stands for the raids: the *Raid* destination, the *Raid and loot* tab and the killed bosses of the *Legacy*. The swords remain the damage role (and the PvP type of a group).
- **A second one: the bow** (M40.1). `bow` is drawn by us in the same way, from thick lines: Material Symbols has no bow. It stands for ranged damage by the talents.
- **The game's icons remain** where they say something of the game: classes, items, recipes, instances.
- A lone icon, without text, **always has a tooltip** with its name.

**Implementation (M13.6).**

- **Source**: the variable font `MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf` from the official repository
  `google/material-design-icons`, commit `10ecc14790612ca8fd164e3f4ffe9c16fc50d5b7` (2026-10-23). `tools/make_icons.py`
  downloads it into `tools/.cache/` (not versioned), checks its SHA-256 and draws the glyphs with weight 400, grade 0,
  optical size 24. The font is not distributed.
- **Atlas**: `Media/symbols.tga`, 1024 × 1024 (since M18.8; before 1024 × 512, and before that 512 × 512), cells of 48 px,
  21 per row (21 rows, 441 places): 148 outlined glyphs (since M30.4 also `difference` and `key`; since 2026-11-29 also those of the notices, §9.12; since 2026-11-30 those of
  buttons, tabs, filters, states, cards, of the group finder, the `bug_report` bug of the feedback and the crossed-out bell `notifications_off` of the notices and the likes badges, [SPEC-07](SPEC-07-reputation-social.md), and from the Bank's side menu `inbox`, `assignment` and `receipt_long`, and `cancel` of the request buttons, and `hub` of the Reputation menu), then 89 filled (the nine
  destinations of §9.11, the tab icons, the heart, the dot, the three roles, the icons of the Groups pages, those of the Bank menu, `forum` and `hub` of that of Reputation and `heart_broken`, because all the likes badges are filled). The text of Apache 2.0 is in
  `Media/symbols-LICENSE.txt`. With the bank rank icons (`eco`, `back_hand`, `savings`, `money_bag`,
  [BANK-28](SPEC-08-guild-bank.md)) the 1024 × 512 atlas was **full** (210 of 210); M18.8 takes it to 1024 × 1024 for the icons of the Builds destination (`build`, `park`, `apparel`, `analytics`, outlined and filled, [SPEC-24 §2.2](SPEC-24-builds.md#22-the-destination-and-its-five-pages)): 135 outlined and 83 filled, 218 of 441. The file is 4 MB (uncompressed TGA); a new icon needs a game restart.
- **Search, filters and Detach** (2026-11-30): the search box has the `search` magnifier on the left and, when there is
  text, the cross that clears it (`opts.search` of `Widgets.EditBox`); the chip filters have their own icon (`sensors`
  online, `switch_account` by account, `person` only mine, `inventory_2` also the closed, `handyman` I can
  help), filled when the chip is on, without a tick; *Detach* is icon only (`open_in_new`) with the tooltip.
- **Empty pages** (2026-11-30): an empty table shows in the centre the module's icon (32, `text-3`), the sentence and, where
  there is an obvious step, a tonal button (`emptyIcon` and `emptyAction` of `Widgets.DataTable`: *Publish a group*
  in the group finder, *Guild recipes* in the Orders). A table shorter than 120 shows only the sentence. Since #459 (review
  U-05) every table with a sentence has the icon, and the button is there where the sentence names an action (*All recipes* in the
  catalogue, *New request* in the bank Inbox, *Reset filters* in the Roster). Where the rows come from guild
  mates (recipes, groups, season declarations) the sentence adds that only those with Accord count and how many are online
  now (`Widgets.CountedOnly`, U-04).
- **Card titles** (2026-11-30): every card of the Settings (also of the Community page) and every section of the
  member card has its icon in `accent-text` before the title (`Card.SECTION_ICONS`).
- **Outcome messages** (2026-11-30): a status row that says done, warning or error begins with its icon
  (`check_circle`, `warning`, `error`) in the colour of the tone, so colour alone does not say it (`Widgets.Say`; in the tests
  `said(text)` re-reads the words without the icon).
- **Interface size** (2026-11-30): *Settings → Appearance*, a menu from 80 % to 130 % (in steps of 10) that
  scales the whole Accord window (`Window.Scale`, `account.settings.windowScale`); it stays on screen and the panel
  in the guild window does not change. It is a menu and not a slider because the slider would move under the pointer.
  Since 2026-12-03 (#457) it also scales dialogs, menus, tooltips, notices and floating icons: [§9.15](#915-accessibility-the-interface-size-issue-457-review-a-02-2026-12-03).
- **Targets** (2026-11-30): the mark of a group in the Roster by account is an icon (`chevron_right`, open
  `expand_more`) in a 32 × 32 area (it was the "+"/"−" character 18 wide); the resize handle responds over
  24 × 24 with the mark of 14; the choices of a poll are 32 tall (they were 22) and the detail grows with them.
- **Interface words in Italian** (owner, 2026-11-30): *inserzione* in the Market and *annuncio* in Home;
  *Primati* (Legacy), *Registro roster* (officers' Timeline), *Storico MOTD*; *Community*, *Rimuovi*, *Healer*,
  *Raid*, *Segna tutto come letto*.
- **Contrast** (owner, 2026-11-30; it changes the values inherited from FDCP, §4): the new token `outline` for the
  border of controls (Nebula `#6D637D`, Aurora `#748493`, Accord `#65867F`: at least 3:1 on `bg` and `surface-1…3`;
  before 1.3–1.5:1), and in Aurora `ok` `#176A46` and `warn` `#835300` (the status labels were at 3.8:1 and 4.0:1, now
  at least 4.5:1). `Tests/test_theme.lua` checks them.
- **Officer tools in Events** (2026-11-30): the officers' rows (new event, Raid-Helper, names to
  match, line-up) sit under the *Officer tools* button (`shield_person`), which opens and closes them
  (`expand_more` / `chevron_right`); open by default, the choice is the character's (`char.ui.eventsTools`).
- **Help on pages** (2026-11-30; **since 2026-12-02**, #381, at the bottom right of the page row, always in the
  same place with or without the search box, which sits to its left; in the Guild window to the left of Detach,
  language and Feedback): the `help` button says in
  words what the page is for, under the mouse and on click (`Shell.PAGE_HELP`; a new page adds its sentence,
  and a test checks it).
- **Button icons** (2026-11-30): the same action has the same icon everywhere, from the `Assets.ACTIONS` table of
  `UI/Assets.lua` (text key → icon; `Assets.ActionIcon`): new `add`, edit `edit`, delete `delete`,
  save `save`, back `arrow_back`, export `file_export`, import `upload_file`, whisper `chat`, share
  `share`, open the game or another addon and *Detach* `open_in_new`, and so on. Cancel, Close, Next and Confirm have
  none; the shopping list has the cart icons (owner, 2026-11-30): add `add_shopping_cart`
  (also *Add to the list* in a recipe row), remove `remove_shopping_cart`, empty
  `shopping_cart_off`; a button in a narrow row of a list stays text only, **except** those of the bank
  requests (owner, 2026-11-30): *Approve* `check`, *Reject* `close`, *Fulfilled* `done_all`, *Cancel*
  `cancel`, in a compact button (icon 16); when the labels do not fit in the column only the icons remain, with
  the name in the tooltip. A fixed-width button, with or without
  icon, widens if the content does not fit (UI-11).
- **Group icons** (owner, 2026-11-30): `calendar_month` the Events destination on the rail (owner, 2026-12-19; it was `group` since 2026-11-30, when `group_eye` was the same as the group finder's; its id stays `groups`), `group_eye` the group finder (notices and *Find a group*), `group_add` publish a
  group, `group` a group in a list (outlined) and a **full** group (filled), `group_remove` close a group and a
  group that left the list, `person_check` invite or accept into a group, `person_cancel` decline a request,
  `person_add` add a friend (and the BattleTag and Discord contacts in the member card).
- **Names**: `UI/Assets.lua` repeats the lists of the tool (`tools/check_addon.py` compares them). `IconCoords(name,
  filled)` accepts Accord's names (`cross`, `bell`, `hammer` → `construction`…) and those of Material Symbols; an icon
  without a filled variant answers with the outlined one. The nine names of the map in §9.11 **are confirmed**: they all exist.
- **Roles**: `role_tank` (`shield`), `role_damage` (`swords`), `role_healer` (`medical_services`: `healing`, the crossed
  plasters, at 14–16 px is confused with the swords), **always filled** (`IconCoords` answers with the filled cell even if
  asked outlined; the name `heal` leads to the same glyph and `health_and_safety` has left the atlas). The **roster** (M13.8, owner, 2026-11-27) uses them
  in place of the little square before the name: filled icon (owner, 2026-11-28) of 14 in the class colour (darker in the
  light theme), 16 beside the name in the member card. **Since M40.1** (owner, 2026-12-31) the icon comes from the member's
  talents ([SPEC-05 §1.2](SPEC-05-roster-alts-contacts.md#12-the-role-icons-m401)) and there are five: `role_tank`,
  `role_healer`, `role_damage` for melee, `role_ranged` (`bow`, our own drawing) and `role_caster` (`wand_stars`), all filled
  (`Assets.talentIcons`). Two sets with different roles give two icons, 1 px apart, and the name of that row starts 15 px
  later. Without a known role the little square remains. The public note and the declaration for the season are not read.
- **Where the roles are seen** (2026-11-29). The functions are in `UI/Assets.lua` (`RoleIcon`, `RoleText`, `RoleLabel`):
  they accept the data names (`tank`, `healer`, `damage`, `melee`, `ranged`; `t`/`h`/`d` of the group finder; `TANK`/`HEALER`/
  `DAMAGER` of FDCP) and `melee`/`ranged` have the swords (a role chosen by hand). **Roster** (row, card and tooltip): the five icons above, in the **class colour**.
  Elsewhere the icon sits before the word, in the text colour (`text-1`): group finder (roles sought, candidates, choice
  of the role, form fields), Season (counts, declarations, menu), Events (names with role, counts, line-up,
  menu), Raid (Role column), *What I share*. The tables sort by the word. Only words remain in the texts that leave the
  interface (chat, exports, recruitment text), the notices and the labels of the Season's composition
  goal (there is no room for the icon). Mentors, Trials, Availability and Quests do not show roles.
- **An icon that the atlas does not have** leaves the texture empty (`Assets.SetIcon`), without errors; `tools/check_addon.py`
  fails if the code names another image of a role.
- **Groups**: the icons **inside** its pages are filled; its tabs follow the rule of the others (§9.11: filled
  only the open page). The navigation rail stays as it is (filled only the active destination).
- **Active state**: the tab of the chosen view has the filled icon. Switches and chips have no icon of their own besides
  the tick, which is the same in both variants. The exception is chips with an icon (`opts.icon` of `Widgets.Chip`:
  *Fits my level* and the three roles of the group finder, owner, 2026-11-29), which show it in place of the tick and do not
  change width: filled when the chip is on, but those of the group finder, which sits in Groups, have it filled also when
  off (`opts.filled` for *Fits my level*; the role icons always are).
- **Sizes**: 20 points in tabs and buttons (also the likes heart and the cross on the guild window), 18 in chips
  and menus, 14 the icons inside a text, 12 the sorting arrow.

Not tried in the real client.

### 9.11 Navigation: two levels (owner, 2026-11-27)

- **Level 1, the views**: a **vertical navigation rail** on the left (M3's *navigation rail*), icons of 24 on elements **46** tall (`Shell.RAIL_ITEM_ICONS`, #393, 2026-12-02: the circle of 40 and 6 of space, like the narrow side menu). **Since 2026-12-01** (owner) by default **icons only**: the rail is 64 wide, the background under the mouse is a **circle** of 40 and the name is in the tooltip on the right, on the theme's surface, in the icon's colour (`accent-text` if active, otherwise `text-2`); *Settings → Appearance → Names in the side bar* (off by default) puts **the name beside the icon** (issue #845, owner 2026-12-22; before, under it): the rail is 176 wide (`Shell.RAIL_WIDE`), the icons stay in their column, the name starts at 64 in `label-large`, and the background under the mouse is a **pill** of 40 behind both. A small button at the top of the rail (`rail.toggle`, `chevron_right`, mirrored while the names show; tooltip *Show the names* / *Hide the names*) changes the form through the same setting. The guild window keeps the icons only and has no button. The active destination has the filled icon in the `accent-text` colour (that of the active tab) and **no background**; a background appears only under the mouse, on any entry, and disappears when the mouse leaves (owner, 2026-11-27: it replaces M3's pill indicator). The entries have M3's badges. The rail contains all the views, so there is no more "More".
- **Level 2, the pages of a view** (since #755 the default is the menu at the side of §9.11.1; what follows is the form *At the top*): **a single** row of tabs at the top of the content, the same in all the views (primary tabs of §9.6), with the **name of the view** on the left of the row, so one always knows where one is. A view with a single page shows only the name. Every tab has its **icon** (owner, 2026-11-30; `Shell.PAGE_ICONS`, the same as the notices where the module has one), filled on the open page; when the row is not enough the space between the tabs is removed first, then **the icons**, and only then the last tabs go behind *More*.
- **No third level of navigation.** The sub-categories become **filters** (chips in the toolbar) or a **menu** "Category". The segmented selector serves only for **choices**, not for navigating. **Exceptions** (owner, 2026-11-30): the guild **Bank** and **Reputation** have their modes, and the guild **Recipes** and **Levelling** the professions, in a **side menu** on the left of the page (below).
- It applies in the Accord window and in the panel inside the guild window.

**The map of the destinations** (owner, 2026-11-27). Today's 15 views and those of future milestones sit in **8 icons** plus Settings; the icon names are those of Material Symbols (except `dragon`) and are confirmed in the icons step (M13.6). The owner added the **ninth**, *Personal*, on 2026-11-28 (M19, [SPEC-23 §2](SPEC-23-personal.md#2-the-destination-and-its-pages)), and the **tenth**, *Builds*, on 2026-11-30 (M18 extra, [SPEC-24 §2](SPEC-24-builds.md#2-the-destination-the-switch-the-files)):

| # | Destination (icon) | Pages |
|---|---|---|
| 1 | **Home** (`home`) | Action Centre; welcome list (M12.4); announcement board and MOTD history (M14) |
| 2 | **Guild** (`groups`) | Roster; Reputation (likes, social index, map of the groups); Mentors; Guild addons |
| 3 | **Raid** (`dragon`, our drawing, §9.10; owner, 2026-11-30, before `swords`) | Season; Events; Raid and loot (FDCP) |
| 4 | **Events** (id `groups`; `calendar_month`, owner, 2026-12-19, name and icon only; `group` from 2026-11-30, before `group_eye`, and before that `group_add`; the name was Groups) | Group finder (M18 replaces that of M9); Quests (M16, [SPEC-20 §2.3](SPEC-20-guild-quests.md#23-the-view)); Rallies; Availability (owner, 2026-12-19, #754; before under Raid) |
| 5 | **Professions** (`construction`) | Recipes and "who crafts"; Orders; Shopping list; Levelling (M17, [SPEC-21 §2.3](SPEC-21-professions-assistant.md#23-the-view)) |
| 6 | **Economy** (`account_balance`) | Bank (its modes in a side menu since 2026-11-30, before in a "Show" menu; not in tabs); Market (I buy/I sell, wishes, demand); Guild goals |
| 7 | **Community** (`celebration`) | Handbook; Polls and kudos (M14); guild builds, guild history, bingo, quiz, Secret Santa, sightings (M15, [SPEC-19 §2.4](SPEC-19-community.md#24-the-views)) |
| 8 | **Builds** (`build`, owner, 2026-11-30; proposed place, [SPEC-10](SPEC-10-risks-open-questions.md) Q111), behind the `buildkit` switch | *Builds* `build`; *Talent trees* `park`; *Equipment* `apparel`; *Stats* `analytics`; *Guides* `school` (the owner's icons): by class (side menu of the classes with the client's icons; a menu in the narrow panel), content (*Raid*, *PvP*, *Questing*) and spec (chips). The builds page of M15 leaves Community |
| 9 | **Personal** (`person`, owner, 2026-11-28; icon and place proposed, [SPEC-10](SPEC-10-risks-open-questions.md) Q105) | My characters (M19.2); Search (M19.3); Times (M19.4); Progress (M19.5): all the characters of the WoW account, only on this computer |
| 10 | **Officers** (`shield_person`), only for those who can | Officer tools; Recruitment and trials; queue of manual actions |
| at the bottom | **Settings** (`settings`) | Settings; What I share; About and credits |

A member sees 9 icons plus Settings (the `buildkit` and `personal` switches are on since M18.14 and M19.7; *Builds* sits between Community and Personal). A new milestone adds **pages** to a destination, not icons: a new destination is added only with the owner's consent.

**Implementation (M13.7).** `UI/Shell.lua`: `Shell.DESTINATIONS` (the nine of the map, in order; *Personal* is added in M19.2 with its first page, behind the `personal` switch) and `Shell.VIEW_DEST` (the
destination of each view; a view can say its own with `dest`). The views register as before (`Shell:RegisterView`);
a view with pages of its own gives them to the shell (`pages`, `showPage`, `page`, `pageBadge`) and every page is a tab of the row.

- **Rail**: 80 wide, elements 56 tall, icon of 24 in the centre (the active icon is filled, in `accent-text`: orange in
  Nebula, blue in Aurora, gold in Accord, at least 4.5:1 on the rail's background; the others outlined in `text-2`); **no
  indicator** behind the active entry; the only background is the state layer under the mouse (§9.2), a 56 × 32 pill in the
  icon's colour, also on the entry just clicked. A colour change of the layer keeps its opacity
  (`Theme.Ink`: in the game `SetVertexColor` and `SetAlpha` are the same value; before, a light pill remained);
  simple tooltip on the right with the name; `err` badge at the top right of the icon with the **sum** of the counts of the views
  of the destination. A destination without visible views has no icon (Officers for a member; Economy stays for the
  Bank). Settings sits at the bottom. A click opens the page of the destination seen last, otherwise the first.
- **Order of the destinations** (owner, 2026-12-01; `Shell.DESTINATIONS`): Home, Personal, Guild, Events, Professions,
  Economy, Builds, Raid, Community, Officers; Settings at the bottom.
- **Divider** (owner, 2026-11-30): above Settings a 1-point line (§9.6) separates the guild destinations.
  It is in `border` (`border-subtle`, at 8 %, is too faint for such a short line), inset 16 from the edges of the rail,
  in a band of 9. **Low rail** (window at the minimum, guild window): the elements are lowered in equal
  parts so they do not overlap; under 56 icon and name sit closer, and under 42 only the icons remain, with the
  name in the tooltip.
- **Row** (the form *At the top*; with the menu at the side the row has the arrow of the menu, the name of the destination and the name of the open page, §9.11.1): the name of the destination in Title large, then the primary tabs of §9.6 (with their icon since 2026-11-30),
  the search and *Detach* on the right. The pages with a count have the badge on their tab (My group, Queue,
  Action Centre, Notices: the count is no longer in the name). *Adaptation*: if the row has no room for all the tabs
  (the narrow panel of the Guild window), the last ones still go behind **More** (the rule removes "More" from the rail,
  where all the icons are; without "More" a tab of the row would be unreachable).
- **The pages of the map** as they are today: Home = Action Centre, Notices; Guild = Roster, Reputation, Mentors, Guild
  addons; Raid = Season, Events, Raid; Events (id `groups`) = Group finder, Publish a group, My group, Rallies, Availability;
  Professions = Recipes, Orders, Shopping list; Economy = Bank, Market, Goals (M13.9); Community = Handbook; Officers = Inactive,
  Queue, Timeline, Trials; Settings = General, What I share, About. *Adaptations*: the three pages of the Groups view of
  M9 are three tabs (the map says "Group finder": M18 replaces it); the Rallies leave the Events view, the Mentors the
  Reputation, the Orders the Market and the Shopping list the Professions view: they are now views of their own. The Notices remain
  a page of Home (the map does not name them; they sit with the Action Centre since M9.3). The *Settings* page is called
  **General**, so as not to repeat the name of the destination.
- **No third level**: the modes of the Market (and until 2026-11-30 those of Bank and Reputation) are a **Show** menu (`Widgets.ModeMenu`, a
  `Widgets.Select` with its label, with the same calls as `Widgets.ChipRow`). The true filters remain chips (the
  game bank's tabs, For me / Mine / All of the Orders, the Mentors' topics, the three lists of the Trials). The
  choices remain segmented (Guild / Mine of Availability, the source of the Season, the durations). The game's settings
  window, which has no shell row, keeps its page selector.
- **Side menu of the Bank** (owner, 2026-11-30, on a mockup with invented data; `Widgets.SideMenu`, with the
  same calls as `Widgets.ModeMenu`): in place of the *Show* menu, on the left of the page a `surface-1` panel of
  radius 12, **188** wide and as tall as the page, with the modes in rows **40** tall, 6 from one another, icon 20
  and name: *Tabs* `grid_view`, *Items* `inbox`, *Incoming* `inbox` (officers only), *Requests*
  `assignment`, *Log* `receipt_long`, *Donations* `send_money` (owner, 2026-12-01; before `volunteer_activism`, which is the kudos'), *Money* `paid`. The open mode has a
  `secondary-container` pill and the filled icon; how many things are waiting is an `err` badge on its row (*Incoming*). The
  card of the mode sits next to it, at 12. In the **panel inside the guild window** and in a page **narrower
  than 700** the menu is **56** wide and shows only the icons, with the name in the tooltip and the badge on the corner of the icon. In
  a low page the spaces are tightened first and then the rows: the seven modes fit in the minimum window
  (720 × 460). In the narrow card the requests form shortens its boxes. The Market keeps the *Show* menu
  until the owner asks otherwise.
- **Professions menu** (owner, 2026-11-30, on a mockup with invented data): in the guild **Recipes**
  the same `Widgets.SideMenu` takes the place of the profession drop-down menu. **224** wide, each row has
  the **game icon** (§9.10; 22 points, without its frame), the name and on the right the number of recipes in the catalogue; the
  professions of which nothing is shared are **dimmed** (grey icon, `text-3` text), at the bottom, under a line. In the
  guild window panel and under 700 the menu is gone: a field in the place of the title lists the professions with their number
  ([§9.11.1](#9111-the-side-menu-of-pages-issue-755), rule 2, since #755), and *Shopping list* is icon only. In a low page the spaces are tightened first, then the rows down to **32**, then the menu
  **scrolls** (wheel and draggable bar, that of `Widgets.ChoiceList`; **64** wide when narrow) and the
  chosen profession is brought into view (`opts.scroll`). A `compact` entry is a **child row** (#372, the specs of
  a class in the Builds): **28** tall, image of **16**, `label-medium` name, indented under the parent row. When
  `SetItems` rebuilds the list, no row keeps the mouse-over state of the row that moved: only
  the active entry has the pill. **Class menu of the Builds** (owner, issue #443, changes #372): the active entry is
  the **open class**, which has the pill; the **chosen spec** has no background and has its name in `control-active` (`picked` entry,
  with `keep`: the click does not move the pill); on mouse-over a spec row has a **veil of
  `control-active`** at 16 % (24 % pressed; `tint` entry, `Widgets.SIDE_TINT`; SPEC-10 Q263). The other side menus
  do not change. Next to it, at 12, a `surface-1` card with title and source at the
  top left, *Shopping list* at the top right, the filter with the count and the table.
- **Side menu of Reputation** (owner, 2026-11-30): the same widget and the same sizes, with *Likes*
  `favorite`, *Social* `forum`, *Groups* `hub` (officers only) and *Someone new* `person_search`. In the narrow
  panel the Likes table also leaves out the *Last login* column.
- **Side menu of Levelling** (owner, 2026-11-30, on a mockup; Professions → Levelling): the same widget, 240 wide, with the image of the game's profession, the name and the level (`47/75`); below a line, dimmed but clickable, the professions not learned. Next to it, in a `surface-1` card as in the Recipes, the content. Under 700 pt of page and in the Guild window the menu is a field in a row of the card (in the header's row when the page is low), with the same professions and levels (§9.11.1, since #755). A card narrower than 600 pt removes columns and shortens words; if it is lower than 500 pt (or narrow) the chips go behind the *Options* button (a menu of ticks), the header is one row, summary and warnings one row with the tooltip, the table rows are 28 tall (`DataTable:SetMetrics`) and the two buttons sit at the bottom, 32 tall. Not tried in the real client.
- **A single page**: the row shows only the name of the destination (Community, Economy with the Bank alone).
- **Last page**: `char.ui.lastView` is a view id or `view:page` (`officers:queue`, `settings:info`); the ids from
  before M13.7 remain valid (`events` opens Raid → Events). `/accord <view>` works as before.

Not tried in the real client.

#### 9.11.1 The side menu of pages (issue #755)

> **Approved by the owner on 2026-12-20, with every recommended answer. Built the same day** (steps 1 to 5 of SPEC-04 §10.6), not tried in the game.
> The manual (step 6) is written: the wiki, the README, the previews, `docs/checklists/issue-755-side-menu.md`. The lists of contents that become a menu in a narrow page (rule 2 below) and the card around every page (the end of this section) are built. Behaviour, the list of the pages, the steps and the tests: [SPEC-04 §10](SPEC-04-ui-guild-tab-shell.md#10-the-side-menu-of-pages-issue-755).
> The answers: [SPEC-10 Q300 to Q304](SPEC-10-risks-open-questions.md).
>
> **Step 1 is built (2026-12-20): the widget.** `Widgets.SideMenu` draws everything of this section for a menu made with `opts.pageMenu = true` (headings that close, the pill and the orange, the dot, the icons form); the shell asks for it since steps 2 and 3. The options and the choices taken where this section was silent are in [SPEC-04 §10.6.1](SPEC-04-ui-guild-tab-shell.md#1061-the-widget-as-built-step-1). A menu without the option, as the Bank's, is unchanged.

Decided by the owner: the menu takes the place **only of the row of tabs**, the rail stays as it is (2026-12-19). **Every player chooses** between the
menu at the side and the tabs at the top, in *Settings → Appearance* (2026-12-20). **The tabs at the top show only their icon**, the name is in the tooltip (2026-12-20). **Nothing new is
invented**: the same look in every destination, made of the pieces the addon has; what is open, its category and what the
pointer is on are in the orange of the rail (2026-12-20).

![The choice in Settings, and the two forms (design preview)](mockups/previews/side-menu-choice.webp)
![The side menu, open: Personal (design preview)](mockups/previews/side-menu-personal.webp)
![The bar at the left with the names of the sections (design preview)](mockups/previews/side-menu-rail-names.webp)

**The setting**: *Pages of a section*, a segmented choice *At the side* / *At the top* in the Appearance card, beside *Names in the side bar* (the rail's own setting, #845); `account.settings.pageMenu`, `"side"` or `"top"`.
It shows at once and holds for the whole account, in the window and in the guild window. Before anybody chooses it is *At the side*, also for who updates (Q304).

**At the top**: the row of tabs of today (`Widgets.Tabs`), with the menus inside the pages and the least width of 720 as today, and these differences.

| Piece | Form |
|---|---|
| Tab | the icon alone (20, filled on the open page), 48 wide, 40 when the room is short; then the last ones go behind *More*, with icon and name |
| Name | in the tooltip, under the tab, on the theme's surface, as the rail does |
| Open page | icon in `accent-text` and the indicator of §9.6, as today; its name in `accent-text` **after** the tabs, so that the icons never move. It is the first thing to go when the room is short |
| Under the pointer | icon in `accent-text` and the layer of §9.2, as in the menu at the side |
| Count, dot | at the corner of the icon |

Ten pages (Officers with the guild events) ask for 480 points, and the length of a word in German or Russian does not matter any more.

**At the side, level 2 is the side menu that the Bank and Reputation already have** (`Widgets.SideMenu`, above): the same
`surface-1` card at the left of the page, in the same place and with the same sizes in every destination.

| Piece | Form | From |
|---|---|---|
| Card | 208 wide, as tall as the page, 12 from it | the side menus of today (188 to 240) |
| Page | a row of 40 (gap 6): icon 20, name in *Label large*, count or dot at the right | `Widgets.SideMenu` |
| View of a page (Bank: *Requests*) | a `compact` child row of 28 under its page, `indent` 16: icon 16, *Label medium* | the specs of a class in Builds (#372) |
| Category | a heading of 28, 8 under the pages above it, *Label medium* in capitals as the table headers, `expand_more` open and `chevron_right` closed | the atlas has both icons |
| As icons | always 64 wide, so that the page does not move when the list gets a scroll bar; the name and the category in the tooltip, the count at the icon's corner, a line between two categories | `SideMenu:SetNarrow`, `SIDE_NARROW_SCROLL`, the `divider` of its rows |

**The colours.** Orange says where one is, so it is for the menu of pages only. The lists of contents that stay in a page
(below) keep the colours of today, pill and name in `on-secondary-container`: two orange pills side by side would not say
which of the two is the page. So the class in the pill and the chosen spec of Builds (#443) do not change either.

| State | Look | Not by colour alone |
|---|---|---|
| on the screen | `secondary-container` pill as today, icon and name in `accent-text` (today `on-secondary-container`) | the pill, the filled icon. No layer under the pointer on this row: in Aurora and Accord it would bring the contrast under 4.5 |
| the page whose view is on the screen | icon and name in `accent-text`, no pill: there is **one** pill in the menu | the filled icon, its views under it |
| the category that holds it | heading in `accent-text` | the chevron; its page stays in sight even when it is closed |
| another category | open `text-2`, closed `text-3` | the chevron |
| under the pointer | name and icon in `accent-text`, a layer of the same colour, `Widgets.SIDE_TINT` (16 %, pressed 24 %, as the specs in Builds) | the layer |

`accent-text` is orange in Nebula, blue in Aurora, gold in Accord. Computed contrast: at least 5.0:1 on the pill, 5.5:1
under the pointer, 7.1:1 on the card, in the three themes; a closed heading 6.1:1.

**At the side the row at the top stays, without the tabs**: the button of the menu, the destination's name in *Title large*, the page's
name in `text-2` (the menu already has it in orange). As icons the menu shows no words, so the row says the whole way, *Characters · Progress ·
Reputations*, with the page and its view in `accent-text`: the open category is never hidden. Then search, refresh and help (and in the guild window *Pop out*,
search all, language and feedback) where they are now. The category is the first thing to go when the row is short. The button is `chevron_right`, mirrored while the menu is open, over the
column of the menu's icons, with a tooltip that says *Close the menu* or *Open the menu*: an arrow alone could read as *Back*.

**The card around the page.** With the menu open the page of a section that has no card of its own stands in one: `surface-1`, radius 12, no border, the page 14 points inside it, as the Bank's. It is drawn by the shell in one place; a page that has cards of its own has none, and with the menu as icons or over the page, in the guild window and with the tabs there is none either. Which pages have it: [SPEC-04 §10.8](SPEC-04-ui-guild-tab-shell.md#108-the-card-around-every-page-step-5-q303).

**Widths** (points; the rail is 64, 80 with its names, which moves every number by 16).

| Panel | Menu | Page | Today |
|---|---|---|---|
| from 1100 | open, or as icons if the player closed it | W − 316 open, W − 172 as icons | W − 96 |
| under 1100, and the panel in the guild window | as icons; the button opens it **over** the page | W − 172 | W − 96 |
| the smallest window | as icons | 624, as today | 624 |

- The least width of the window goes from 720 to **796**, so no page ever gets narrower in the window than it can be today.
- The panel in the guild window cannot grow: its pages lose 76 points. It is to be looked at in the game.
- The default window is 1380 today and the Roster's columns fill it. With the menu at the side it becomes **1600**, where the screen has the room, so that the page
  keeps what it has; a size chosen by the player stays, and who wants the room closes the menu to icons (Q302).

![As icons, with the views of the open page (design preview)](mockups/previews/side-menu-icons.webp)
![The smallest window, and the menu opened over the page (design preview)](mockups/previews/side-menu-smallest.webp)

**A side menu beside a side menu.** Today eleven views have one of their own. Two kinds, two rules (decided, Q300):

1. **Views of a page** (Bank, Reputation, Progress, Over time, Played with, To-do; the *Show* menu of Market too): they go
   **into** this menu as child rows of the open page, and the menu inside the page is not shown. One menu, never two. With the tabs at the top the page keeps its menu, as today.
2. **Lists of contents to choose from** (the steps of the public profile, the pages of the Handbook): they are the content
   of the page and **stay in it**. **Changed 2026-12-26 (issue #879, owner):** the professions of Recipes and Levelling, the classes
   of Builds and the characters of the Diary are views of the page too: with the pages at the side they are rows under the open
   page (`sections()`, closing when another page is chosen) with their own picture, colour and count (`texture`, `rgb`, `note`
   in the row), and there is no second menu and no field; the Builds specs stay the chips of the page. With the pages at the
   top they keep what follows. Where the page is narrower than 700 and they show icons today, they become a menu in the page's toolbar, as Builds
   does already: so there are never three columns of icons side by side. **Built** (step 4): the field is a `Widgets.Select` that follows the page's own
   menu (`Widgets.ListPick`): in Recipes in the place of the title, in Levelling in a row of the card (in the header's row when the page is low), in the
   Diary and in the public profile in a row at the top of the card; the menu does not show and the card takes the whole page.

![The views of the Bank under its page (design preview)](mockups/previews/side-menu-bank.webp)
![The professions are rows under the open page (design preview)](mockups/previews/side-menu-recipes.webp)
![With the pages at the top, under 700 points the professions are a field in the place of the title (design preview)](mockups/previews/side-menu-narrow.webp)

**The page beside the menu.** Bank, Recipes and Progress sit in a `surface-1` card; the Roster, My characters and others lie on
the bare background, and beside the card of the menu they look unfinished. Decided (Q303): the Bank's card (radius 12, 14
inside) around every page while the menu is open; as icons the page keeps its room and has no card.

**Long words.** Measured with the addon's fonts at 13 points on the 73 names of destinations and pages in the nine languages (657): a row without a count has room for 138.
Four do not fit (measured again on the names as built, the views and the categories too, which all fit): the MOTD history in French (174), German (188) and Russian (156), and *Guild addons*
(146) in Spanish. A name stays on one line, ends in dots and is whole in the tooltip, as in every side menu
(SPEC-27 LANG-60). Beside a count there is room for about 100, so a few more end in dots.

![Officers, closed categories, German and Russian (design preview)](mockups/previews/side-menu-details.webp)

### 9.12 On-screen notices (owner, 2026-11-29)

The light box at the top centre (the snackbar of M12.8) went unnoticed: the owner wants it **at the bottom left**,
in tune with the addon but **luminous**, with the orange border and the icons, "because it must be noticed". It is the only exception
to the rule of §9.6 on the snackbar, which remains for confirmations inside the window.

- **Colours.** Four tokens, one per theme, because on Aurora (light) the accent is blue and `warn` is a brown for a light
  background: the box is **dark in all three themes** and the orange is vivid everywhere. `Tests/test_theme.lua` checks
  4.5:1 for the three pairs.

| Token | Nebula | Aurora | Accord | Use |
|---|---|---|---|---|
| `toast-surface` | `#251735` | `#182636` | `#12373A` | background |
| `toast-text` | `#F8F2FC` | `#F2F7FB` | `#F1FAF4` | text, cross |
| `toast-accent` | `#FC8C46` | `#FF9A3D` | `#FF9A3D` | ring, glow, icon circle, module name, *View* |
| `toast-on-accent` | `#1A0710` | `#1F0E00` | `#231000` | icon in the circle, text of the filled button |

| Rule | Minimum | Nebula | Aurora | Accord |
|---|---|---|---|---|
| `toast-text` on `toast-surface` | 4.5:1 | 15.25 | 14.22 | **12.07** |
| `toast-accent` on `toast-surface` | 4.5:1 | 7.17 | 7.26 | **6.09** |
| `toast-on-accent` on `toast-accent` | 4.5:1 | **8.30** | 8.87 | 8.68 |

- **Shape.** 360 wide, at least 72 tall, radius 16, ring of 2 (`rr_ring2_16`), shadow, glow (`glow_s`) of 22 points
  around. On the left a circle of 40 in `toast-accent` with the **module's icon** (24); at the top the module's name (Label
  medium, `toast-accent`) and the **cross** (with next to it, where the module offers it, the crossed-out bell that turns off that type of notice, M18.5); below the text (Body large); at the bottom right **View** (text) and, for a type
  with an action, its filled button (32 tall). The state layer of §9.2 on the box.
- **The larger box** (M33.3, [SPEC-31 §7](SPEC-31-shared-blacklist.md#7-the-box-q321); switch off until M33.4): the same surface, ring, icon and buttons, **420** wide, for a kind with a `box`. Under the text up to three notes, each with the author at the left and the day at the right (Small, 78 %) and the note under them (Body), then a line at the foot (*and 1 more · Nobody checked these notes.*). It stays until it is closed. At the right edge of the screen it grows to the left.
- **Icons** (Material Symbols, §9.10): the guild's blacklist `block` (M33.3), groups `group_eye` (since 2026-11-30), bank `account_balance`, orders `handyman`, auctions `gavel`, board
  `storefront`, announcements `campaign`, polls `ballot`, likes `favorite`, kudos `volunteer_activism` (2026-12-01), mentors `school`, goals `flag`, handbook `menu_book`,
  trials `hourglass_top` (`group_add` is "publish a group"), officers `shield_person`, rallies `location_on` (the dragon is Raid, the swords are the damage role), rares `visibility` (2026-12-01), guild history `crown`, bingo
  `grid_view`, quiz `quiz`, Secret Santa `redeem`, builds `account_tree`, summary `history`, new version `download`;
  the summary box, the test box and a module without an icon `notifications`. If the atlas does not load the circle stays empty. Every icon follows [ui-icons.md](ui-icons.md).
- **Arrival.** Fade-in (320 ms) and a glow that **pulses** for 2.4 s, then still at 0.45. With *Animations: off* the
  box simply appears; with *Neon effects: off* no glow or shadow, the ring remains.
- **Place.** At the bottom left, 32 from the edge and **300** from the bottom, above the default chat; if the chat in
  that corner is taller, 40 above its edge (at most half the screen). A box is **dragged**: the
  stack moves, the place belongs to the account (`account.settings.toastPos`). In the upper half of the screen the stack grows downward.
  In Settings, *Notices* card: **Show a test notice** (stays 20 s) and **Restore the position**.
- **Stack.** At most **3** together, 12 from one another, the newest farthest from the corner; 3 waiting, beyond that they are
  summed. 6 s each, or 4, 10 s or until closed by choice (#491; the action has its own duration); the time **stops under the mouse** and, as long as the mouse is on a
  box, those on the screen do not move.

Not tried in the real client.

### 9.13 Full-width Settings pages (owner, 2026-11-30)

With a column 520 wide the window stayed empty for more than half. The four pages (**General**, **What I share**,
**Community**, **About**) put the cards in **columns that fill the width** (`View.Grid` in `UI/Settings.lua`):

| Page width | Columns |
|---|---|
| from 1292 points | 3 |
| from 856 to 1291 | 2 |
| less (panel in the guild window, game's Settings window) | 1, as wide as the page |

- No column is narrower than 420 if there are two or more; between cards 16 points in both directions. **About** has
  four cards and stops at 2 columns.
- The cards stay in the previous order and each goes in the **shortest column** (on a tie, the leftmost). The
  layout is redone when the page changes size.
- The content follows the card: texts, rows, chips, link fields. A label with a segmented control that do not
  fit side by side go **one above the other**; the buttons of *Absence* and of the test notices wrap.
- In *What I share* the introductory text takes the full width, above the columns.

Not tried in the real client.

### 9.14 The groups graph (owner, 2026-11-30)

The map of the groups (Reputation → *Groups*, [SPEC-07 §3.3](SPEC-07-reputation-social.md#33-group-map)) is a graph
**like Obsidian's graph view**: graphite canvas, thin grey lines all alike, dots in the colours of Obsidian's
groups, the purple on the dot under the pointer. It has its own tokens, in all three themes (the two dark ones alike):

| Token | Nebula, Accord | Aurora | Use |
|---|---|---|---|
| `graph-bg` | `#1E1E1E` | `#FAFAFA` | the canvas |
| `graph-line` | white at 13 % | black at 16 % | the lines (at 27 % of themselves under a mouse-over elsewhere) |
| `graph-text` | `#A0A0A0` | `#5C5C5C` | the names, the hint at the bottom |
| `graph-text-hi` | `#EDEDED` | `#111111` | the name under the pointer, the − / + buttons |
| `graph-accent` | `#9B7BF7` | `#7A55E8` | the dot under the pointer and its lines |
| `graph-1` … `graph-9` | red, gold, lime, green, teal, light blue, indigo, purple, pink | the same, darker | the groups (`Theme.GRAPH`), also the number in the table |

- **Contrast** (proved by `test_theme`): dots and purple at least 3:1 on the canvas (WCAG 1.4.11), names at least 4.5:1.
- **Accessibility**: colour is not the only mark of the group (the tooltip and the table say the number); the table
  under the graph has the same data in sortable form; the zoom buttons have a tooltip; the area of a dot is
  at least 12 points even when the dot is smaller.
- **Cost**: the layout is computed only when the data change; a zoom repositions the dots once, a
  drag moves a single box, a mouse-over recolours once; no computation in `OnUpdate`.

Not tried in the real client.

### 9.15 Accessibility: the interface size (issue #457, review A-02, 2026-12-03)

*Settings → Appearance → Interface size* (80–130 %, `account.settings.windowScale`) applies to **everything
Accord draws on the screen**, not only the window. The value has a single reading point
(`Theme.UIScale`, and `Window.Scale` repeats it).

| Element | How it takes the scale |
|---|---|
| The Accord window | `Window:ApplyScale` |
| On-screen dialogs (`Widgets.Dialog` without a parent or on `UIParent`) | `Theme.ScalePopup`; the veil still covers the whole screen |
| Drop-down menus (`Widgets.Select`), menus (`Widgets.Menu`), Accord tooltips | `Theme.ScalePopup` |
| On-screen notices (§9.12), floating icons and their list | `Theme.ScalePopup` |
| Elements **inside** another box (dialog on the window, side sheet, snackbar) | inherit the box's scale, without applying it twice |
| The panel in the guild window and the page in the game's Settings | stay at the game's size |
| `GameTooltip` (items, spells, minimap button) | **never**: it is a single box for the game and for all the addons, a scale would remain on their tooltips, and Accord's rows cannot be enlarged on their own |

- **A change of size updates at once** also what is open (`Theme.Rescale`), like a change of the game's scale or
  resolution.
- **Minimum font**: as drawn, no text goes below **9 points** (`Theme.MIN_FONT`). A font object has
  the size `max(size of the role, 9 / scale)`, in quarters of a point (`Theme.FontSize`): at 80 % the texts of 10 and 11
  points become 11.25; from 90 % up the sizes of §9.4 apply. The font objects are common to the whole interface:
  under 90 % those texts also grow in the guild window panel.
- **On screen**: window, toast, tooltip and menu stay locked inside the screen (`SetClampedToScreen`). A
  dialog whose card would not fit at the chosen size is drawn smaller, never below **90 %**
  (`Theme.FIT_MIN`) nor below the chosen size, if that is smaller. The toast stack that would leave the screen moves
  inside by as much as it sticks out, without saving the place.
- **Saved places** (window, toast, floating icon) in screen units: changing size does not move them.
- **Tooltip next to a name** (anchored to a point): the offset, measured in the owner's units, is converted
  into those of the tooltip, also for `GameTooltip`.
- **Not scaled**: the on-screen *Profession* box (`UI/ProfTracker.lua`).

Not tried in the real client.

### 9.16 Accessibility: scrolling the tables (issue #460, review A-01, 2026-12-03)

A table is not scrolled only with the wheel: the bar is dragged, the track pages, Page Up and Page Down
do the same from the keyboard. The thumb, the only sign that there are more rows when the wheel is not used, sits above
3:1 in every theme. Sizes, colours, contrast and limits of the keys: §9.9, "The scroll bar".

### 9.17 Clicks on table rows (issue #487, review U-06, 2026-12-03)

A single rule in all the tables, applied by `Widgets.DataTable` (options `member` and `menu`, also in the tables
of `Widgets.Sheet`):

| Row | Left click | Right click |
|---|---|---|
| a member, or it names one (Roster, Inactive, Security, Timeline, bank requests and logs, reputation, mentors, new ones, "who I played with", wishes, rares, raid and season tables, crafters under a recipe, characters under a quest, group leader in the group search list, candidates of a group, guild addons) | the **member card** (which sits on the Roster page: the view changes) | the menu: row actions, `Open member card`, `Whisper`, `Invite` |
| another thing with a meaning of its own (order, auction, announcement, poll, quiz, bingo, kudos, trial, manual queue, build, handbook revision, rally, blacklist entry, Action Centre entry) | stays as before (opens or chooses the row) | if it names members, the menu with their cards (`Member card: Name` when there is more than one) |

- `Whisper` and `Invite` only for another guild member. Whoever has no card (left the guild) opens nothing and
  has no menu entries.
- The tooltip of a member row ends with `Left click: member card. Right click: menu.`
- Exception: the officers' **review** (modal window, the card would stay under the veil): the two clicks on a
  character open its menu, without a card.
- Buttons inside a row do their own action; those on the profession and security cells of the Roster pass the
  right click to the row.

### 9.18 Dates and times (issue #489, review U-10, 2026-12-03)

A single formatter, `Core/Dates.lua`, for every date and time shown. Only the display changes: what is saved,
sent and exported stays as it was.

**Clock: the realm's**, the guild's common reference (the same as the game's calendar).

| Datum | How it is saved | How it is shown |
|---|---|---|
| an instant (`GetServerTime`, UTC seconds): polls, MOTD history, handbook, diary, bank, timeline, rallies… | seconds | realm time = instant + offset (`Dates.Offset`: the realm's calendar minus the server time, to the quarter hour) |
| the start of an event (`Calendar.Stamp`: realm time read as UTC) | seconds | as it is |
| a day `YYYYMMDD`, or an instant that stands for a whole UTC day (raid progress) | day | the day, without conversion |

- A client without a realm clock (`C_DateAndTime.GetCurrentCalendarTime`) shows the computer's time and says
  nothing about the clock.
- Known limit: the offset is the current one; a time that lies beyond a switch to or from daylight saving time is shifted by
  an hour.

**Absolute or relative**: absolute (date, or date and time) for a moment to plan or to quote (events, closures, history
entries, "updated on"); relative (`2 h ago`, the scale of [SPEC-11 §1.2](SPEC-11-data-trust.md#12-the-age), `Dates.Age`)
to say how old a datum or a request is.

**Format**: the day in the order of the language (key `DATE_FORMAT` with `{y}`, `{m}`, `{d}`):
`2026-12-03` (enUS, koKR, zhCN), `03/12/2026` (itIT, frFR, esES, ptBR), `03.12.2026` (deDE, ruRU); the time always in 24 hours
`HH:MM`. The fields to type and the exports stay `YYYY-MM-DD [HH:MM]` (`Dates.IsoDay`, `Dates.IsoStamp`).

**Saying that it is realm time**:

- where a time of day is shown, a tooltip says `Realm time`, or `Realm time — your time: %s` when the
  computer's time is different (with the date if it is another day); in the tables the column title says `Realm time` and the
  row gives its own time;
- where there is no tooltip (toast, rows of the action centre and of the privacy panel, some text rows) `(realm time)`
  is added only when the two times are different;
- a date without a time has no tooltip.

### 9.19 Accessibility: the keyboard in dialogs and forms (issue #494, review A-03, 2026-12-03)

A single mechanism, in `UI/Widgets/Core.lua`: a dialog or a form declares **the Tab order** (the text fields) and the
**default button** with `Widgets.FormKeys(fields, button)`; `Widgets.DefaultButton(field, button)` gives
another to a single field. Layout and texts do not change.

| Key | What it does |
|---|---|
| Tab | the next field; from the last it returns to the first |
| Shift+Tab | the previous field; from the first it goes to the last |
| Enter, single-line field | click on the default button, if it is visible and enabled; otherwise nothing (the field keeps the keyboard) |
| Enter, multi-line text | a new line, as always |
| Esc | unchanged (leaves the field or closes, with the application's confirmation of #481) |

- Tab skips hidden or disabled fields and brings into view the field scrolled out of a scrolling box.
- The default button is the main one (*Save*, *Publish*, *Send*…) and can be the one of the moment (the
  handbook: *Save* or *Keep mine*). A "press, then Confirm" button keeps the confirmation: Enter counts as a click.
- In the build, talent, equipment, priority and guide editors Enter on a single-line field saves.
- **Tab only**, without a default button: creating a group (done with a click, SPEC-22 §4.5), the guild
  profile editor (Enter confirms the field, SPEC-25 §11) and the windows of fields only to copy.
- **Exceptions**: in Raid-Helper Enter presses *Check*, the import remains a click; in the bank request, with the list
  of items open, Enter closes it and does not send; the address to import in the talent editor presses *Import*.
- Menus (§9.6) and search keep their own keys.

Not tried in the real client.

### 9.20 The news window (issue #753)

> **Approved by the owner on 2026-12-20, with every recommended answer, and built** (`UI/ReleaseNewsWindow.lua`; not tried in the game yet, [the checklist](../checklists/issue-753-news-window.md)). Where the code differs from this page (the title is 18 points, not 26; the open icon has the ordinary state layer): [SPEC-04 §11.13](SPEC-04-ui-guild-tab-shell.md#1113-as-built-and-what-differs). Behaviour, texts, tests and steps: [SPEC-04 §11](SPEC-04-ui-guild-tab-shell.md#11-the-news-window-issue-753); the answers: [SPEC-10 Q307 to Q314](SPEC-10-risks-open-questions.md). No new pattern of widget: it is a `Widgets.Dialog` with rows, the same pieces as the Info page and the menus.

![The news window in the light theme Aurora (design preview)](mockups/previews/news-window-aurora.webp)
![The news window in the theme Accord (design preview)](mockups/previews/news-window-accord.webp)

- **The card.** `Widgets.Dialog` (§9.6): `surface-3`, radius 28, shadow, the game's veil (`scrim`), **640 wide**, about 470 tall with four pieces and 540 with five, the most since 2026-12-21 ([SPEC-10 Q334](SPEC-10-risks-open-questions.md)) (it grows by a line if a text needs three), padding 24; it follows the interface size (§9.15) and is drawn smaller, never under 90 %, when the screen is too small. It enters with the dialog's own rise and fade.
- **The head.** The name of the addon and the release in `accent-text` (Label, 12, capitals, spaced), under it *What is new* in 26 points (`text-1`, weight 600); the cross (`close`, 36) at the right.
- **A piece.** A row of at least 68 with a hairline (`border-subtle`) between rows: a circle of 44 in `secondary-container` with the icon (22, filled, `accent-text`), the title (16, 600, `text-1`), the line (13.5, `text-2`, at most two lines), and, at the right, the open icon (32, `text-2`, `accent-text` and the 16 % tint under the pointer).
- **The foot.** At the left the dots (`fiber_manual_record`, 10, the open one 12 and `accent-text`, the others `text-3`); at the right the arrows (circles of 40 in `secondary-container`, the first without one on the first page and dimmed) and, on the last page, `check` filled in a circle of 44 in `accent` with `on-accent`. Tooltips: *Back*, *Next*, *Done*, *Close*, *Open <page>*.
- **The logo.** The addon's own, a circle of 540 centred behind the text and clipped by the card, at **10 % opacity**, whole to 78 % of its radius and fading to nothing at its edge (the texture `logo_news_256.tga`, made from `assets/logo-icon.jpg`). It is under every row; it takes no click.
- **Words.** Only `text-1`, `text-2` and `accent-text` are drawn over the logo; `text-3` is only for the dots, which are not text. The window uses no `ok`, `warn` or `err`, so the colour-vision modes (§10) change nothing in it and **Normal is the exact theme**.

**Contrast of the text over the logo** (`python -X utf8 tools/mockup_news.py --contrast`). For each theme: the ratio of the text on the plain `surface-3` of the card, then the **worst** over every pixel of the logo that the circle shows, at 10 % (a plain blend of the colour values, as the game does). The brightest pixel of the texture is `(255, 252, 148)`, the darkest `(33, 13, 0)`: the worst case of a light text is the first, of Aurora's dark text the second, so the test needs only these two.

| Text on the card | Minimum | Nebula | Aurora | Accord |
|---|---|---|---|---|
| `text-1` (titles) | 4.5:1 | 15.43 → **11.89** | 14.18 → **11.55** | 10.97 → **8.28** |
| `text-2` (lines) | 4.5:1 | 9.31 → **7.17** | 6.98 → **5.68** | 8.14 → **6.15** |
| `accent-text` (release, open icon, icons in the circles) | 4.5:1 | 7.53 → **5.80** | 5.81 → **4.73** | 6.34 → **4.79** |
| `text-3` (the dots, not text) | 3:1 | 5.78 → 4.46 | 4.97 → 4.04 | 5.29 → 4.00 |

At 12 % the orange of Aurora and Accord would fall to 4.52 and 4.50, with no margin left: 10 % stays. Every value is computed, not seen; the test of the step recomputes them from the two pixels (`Tests/test_theme.lua` rules).

![The longest texts: the same page in German (design preview)](mockups/previews/news-window-german.webp)
![The smallest interface size, 80 %, in Russian (design preview)](mockups/previews/news-window-smallest.webp)
![One release: no dots, no arrows, one icon to finish (design preview)](mockups/previews/news-window-single.webp)

Not tried in the real client: the edge of the logo, its look at 10 % on the real card, the veil and the tooltips. `Tests/test_release_news_window.lua` recomputes the table above from the texture's own pixels.

### 9.7 What is not taken from M3

- M3's **dynamic colours** and base palette: the three themes of §4 apply.
- **Roboto**: FDCP's fonts remain (M3 allows a brand typeface).
- The 48 click areas and the 56 list rows: Accord is dense (§9.5).
- M3 Expressive's "spring" animations: the brief fades of `Motion` remain (100–250 ms), turned off with the animations.
- The "elevated" button and the FAB: Accord does not use them.

### 9.8 How it is applied

1. **M12.6, base**: the new tokens in `UI/Theme.lua` for the three themes (with the contrast tests); the state layers with
   the content's colour; the shape slices 4, 16 and 28 (`tools/make_media.py`); the typographic roles of §9.4.
2. **M12.7, components**: `UI/Widgets/` according to §9.6 (tabs, buttons with the four types, filter chips, segmented,
   menus, fields, cards, table, side sheet, dialog, tooltip, badge, switch, snackbar); the widget tests.
3. **M12.8, views** (done): every view uses the right component (a single filled button, filters as chips, the chosen
   row in `secondary-container`), the previews of §8 and the wiki redone.

The rules §9.9–§9.11 (tables, icons, navigation) apply in steps M13.6–M13.8 of the [M13 roadmap](../roadmap/M13-economy.md).

From now on every graphic change, even a fix, follows this section. A rule that the game does not allow
is noted here, with the reason.

## 10. Colour vision (owner, 2026-12-01)

A setting apart from the theme, **Settings → Appearance → Colour vision**, saved per account
(`account.settings.vision`, §2) and applied at once, without `/reload`: `Theme.ApplyVision` repaints every registered
region (`Theme.Apply`) and emits `VISION_CHANGED(mode)` so the views redraw the marks in their texts.

| Mode | For whom | Success | Warning | Error | Neutral |
|---|---|---|---|---|---|
| **Normal** (`normal`, default) | everyone | the theme as it is | the theme as it is | the theme as it is | the theme as it is |
| **Red-green** (`rg`) | deuteranopia, protanopia | blue | amber-yellow | vermilion | grey |
| **Blue-yellow** (`by`) | tritanopia | teal | pink | red | grey |

### 10.1 What changes

- **Only the tokens that carry a meaning** (`Theme.VISION_TOKENS`): `ok`, `warn`, `err`, the quest levels
  `quest-gray…quest-red`, the recipe difficulty `prof-gray…prof-orange` (the same values as the first four
  levels, as in the themes) and the nine colours of the graph's communities `graph-1…graph-9`. Backgrounds, texts, accent, borders and
  notices remain those of the theme. The substitutions live in `Theme.vision[theme][mode]`; `Theme.Color(token, theme,
  mode)` reads them before the theme.
- **Normal is the exact theme**: no colour and **no mark** added (owner, 2026-12-01). The tests
  verify it token by token.
- **The class colours** come from the game and do not change; next to them there is already the name or the icon of the class.

### 10.2 How they were chosen

The scales (levels, recipes) and the nine colours of the graph are derived from the owner's tints with a search on
an OKLCH grid: for each theme and mode the colours must meet the WCAG contrast (text 4.5:1 on the surfaces,
including the chosen row `secondary-container`; the graph's dots 3:1 on `graph-bg`; `on-error` 4.5:1 on `err`; on the
light theme also the badge at 16 %) and stay as far as possible from one another (CIEDE2000) both with normal vision and
with the simulated deficiency (Machado, Oliveira and Fernandes 2009 matrices, severity 1, in linear RGB).

| Group | Minimum distance required | Values obtained |
|---|---|---|
| States (ok, warning, error) | 10 | 10.9–36.6 |
| Quest and recipe levels | 7 | 7.8–22.3 |
| Graph communities | 10 | 10.8–23.6 |

The tightest case is Aurora in red-green: on the light background the 4.5:1 contrast ties the steps of the scale to a narrow
band of lightness, and the tones are more muted (the error is a brick, the red level almost brown). For this reason the
scales always have their second mark (§10.3).

`tools/check_colour_vision.py` re-reads `Theme.vision` and redoes the simulation (`tools/check_docs.py` calls it, hence
the CI); `Tests/test_theme.lua` checks the contrast in every theme × mode.

### 10.3 Never colour alone

In a colour-blindness mode (`Theme.VisionOn()`) every colour that carries a meaning has a second mark;
`Theme.Cue(token)` gives it as text ("" in Normal), `Theme.WithCue(token, text)` puts it before the text:

- **states**: an icon of a different shape in the state's colour: tick (`ok`), triangle (`warn`), cross (`err`);
- **quest level**: from one to five notches (trivial → very hard), filled in the level's colour, empty
  in `outline`;
- **recipe difficulty**: from zero to three notches (no dots → safe).

Review of the views (2026-12-01): where the state could be read **only** from the colour.

| View | Before | Now, in a colour-blindness mode |
|---|---|---|
| Quests, Level column | the level's colour | the notches before the level |
| Quests, card of who has the quest | the level's colour | the notches before the level |
| Professions, recipe catalogue | the name's colour | the notches before the name |

These do not change, because they already have a text or a shape: the roster's online state (the word), gathering and
levelling (the column with the colour's name), the progress bars (the length), the ticks of the welcome and
of the equipment (the shape), the warning and error messages (the text), the count badge (the number), the
map of the groups (the communities are grouped in space and the hint says the community's number).

**Not verified in the client**: the notches and icons are textures inside the text (`|T…|t`) with the tint; their
size and alignment are looked at in game.
