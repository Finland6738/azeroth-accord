# M43: The kit

> **M43.1 and M43.2 are done (2027-01-01 and 2027-01-02), M43.3 and M43.4 in part (2027-01-02). The rest is planned, not started: the owner opens it.** The steps are a proposal. The owner answered its questions on 2027-01-01: [SPEC-10](../specs/SPEC-10-risks-open-questions.md) Q473 to Q479.

**Goal:** Accord takes its tools, look and widgets from [`azeroth-kit`](https://github.com/Finland6738/azeroth-kit), the common base of the owner's addons ([ADR 0057](../adr/0057-shared-code-comes-from-azeroth-lib-and-the-kit.md)), in two rounds ([ADR 0067](../adr/0067-the-kit-enters-fetched-not-loaded-and-not-shipped.md)).

**Exit criterion:** no copy of a part of the kit is left in this repository, no setting of a player is lost, and the owner used the result in the game for an evening with no new error in `/accord debug`.

**Order:** Accord follows Threatwarden, the pilot, and what a player sees starts after its release with the kit; M43.2 to M43.4, tools and tests only, may start before (Q473) ([the owner's order](M38-azeroth-lib.md#the-steps)).

## The steps

| Step | What | Model, effort | Deletes |
|---|---|---|---|
| M43.1 (done) | The kit enters: fetched, checked, not loaded, not shipped | Opus, high | the download code of `fetch_libs.py` |
| M43.2 | The tools for documents and releases | Sonnet, medium | six tools |
| M43.3 | The mock client: the base | Opus, high | the general files of `Tests/mock` |
| M43.4 | The mock client: tests that read inside widgets | Sonnet, high | our mock of frames and fonts |
| M43.5 | The kit is loaded; themes, palettes, settings | Opus, high | most of `UI/Theme.lua` |
| M43.6 | Fonts, icons, shapes | Opus, medium | about 13 MB of media, three tools |
| M43.7 | Motion, keys, states, tooltip | Opus, high | `Motion.lua`, `Widgets/Tooltip.lua` |
| M43.8 | Text and buttons | Sonnet, high | their part of `Widgets/Core.lua`, `Gloss.lua` |
| M43.9 | Fields and choices | Sonnet, high | their part of `Core.lua` and `Controls.lua` |
| M43.10 | Chips, badges, cards, bars | Sonnet, medium | their part of `Core.lua`, `ThinBar.lua` |
| M43.11 | Menus and navigation | Opus, high | menus and `SideMenu` |
| M43.12 | Windows and notices | Opus, high | `Window.lua`, `CopyBox.lua`, the dialogs, `Toast.lua` if the kit can |
| M43.13 | Tables and sheets | Opus, high | `DataTable.lua`, `Sheet.lua` |
| M43.14 | The line chart | Sonnet, medium | `LineChart.lua` |
| M43.15 | No copy left | Opus, medium | what remains, the aliases |

## What becomes what

Read in our code and in the kit at `v1.0.0`, on 2027-01-01. Calls are counted in `AzerothAccord/UI/`. The kit's components have other options than ours, so each group is a rewrite of calls, not a change of name.

### The look

| Ours | Becomes | Note |
|---|---|---|
| `Theme.lua` (1,040 uses in 98 files) | the kit's `Theme` | class colours go through the kit's `GameText`; `Cue` and `WithCue`, the signs beside a colour in text, have no twin in the kit |
| The themes Nebula, Aurora, Accord | Nebula, Aurora, **Comet** | Comet takes the place of our green theme: decided by the owner in the kit's ADR 0002 |
| The palettes for colour vision | `standard`, `red-green`, `blue-yellow` | the kit's components show their signs in every palette, ours only in the other two: theirs is taken (Q474) |
| Outfit, JetBrains Mono, Orbitron and five Noto fonts | the kit's `Media`, and its alphabets as a second external | the same fonts; since `v1.1.0` the font follows the letters of a name |
| The icons, 159 outlined and 94 filled | the kit's atlas | missing there: `add_circle`, `bow`, `wand_stars` |
| `Motion.lua` | the kit's `Motion` | `Slide` has another meaning in some copies: check each caller |
| Logos, emblems, banners, NEBULA logos, `Assets.ACTIONS` | **stays** | the identity and the vocabulary of this addon |

### The widgets

| Ours (calls) | Becomes |
|---|---|
| `Text` (559), `Say` (81), `Icon` (69), `Divider` (19), `Skeleton` | `Text`, `Icon`, `Divider`, `Placeholder` |
| `Button` (388), `IconButton` (65), `Segmented` (31), `GlossButton` (6) | `Button`, `IconButton`, `ButtonGroup`; the gloss button becomes the main `Button` (Q476) |
| `EditBox` (102), `TextArea` (16), `FormKeys` (54), Escape and the default button | `TextBox`, `TextArea`, `Form` and the kit's `Keys` |
| `Select` (55), `ListPick`, `ChoiceList`, `Switch` (15), `Slider` (1) | `Select`, `List`, `Switch`, `Range` |
| `Chip` (46), `ChipRow` (38), `Badge` (22), `Card` (37), `Flow` (28), `ThinBar` (13) | `Chip`, `ChipGroup`, `Badge`, `Card`, `Layout`, `Progress` |
| `Menu`, `SortMenu`, `ModeMenu`, `Tabs`, `SideMenu` (13) | `Menu`, `Select`, `Tabs`, `Nav` |
| `Dialog` (57), `SideSheet` (5), `Snackbar`, `TitleBar`, `Window.lua`, `CopyBox.lua`, `CopyWindow.lua` | `Dialog`, `Drawer`, `Message`, `TitleBar`, `Window`, `CopyBox` in a `Window` |
| `Toast.lua` | `Toast`, when it can do what ours does (Q475) |
| `DataTable` (76), `Sheet` (6) | `Table`, `Sheet` |
| `LineChart` (1 page, *Over time*) | `LineChart` |
| `Tooltip` | the kit's `Tip`, for our own words |

**Stays ours:** the views, the shell and the tab in the Guild window; `GuildSkin`, which dresses Blizzard's window; `PaintName` and the class mark, `Provenance`, the role icons: they are rules of this addon; the tooltips of items and spells, which are the game's; `TalentTree`, the guild map, `Emblem`, the floating icon and the minimap button.

### The tests and the tools

| Ours | Becomes |
|---|---|
| `Tests/mock/` (33 files, about 5,000 lines with the runner) | the kit's mock client for frames, clock, timers, fonts, encoding; **stays:** guild, bank, roster, professions, calendar, and the simulated guild |
| `Tests/run_tests.py`, `Tests/lib/harness.lua` | the kit's runner; **stays:** the harness that boots Accord and several clients |
| `check_docs.py`, `check_pr_docs.py`, `release_notes.py`, `sync_wiki.py`, `install_addon.py`, `check_package.py` | the kit's, if each rule that only Accord has (the news in 25 tables, English only, the images of the wiki) finds a place beside them |
| `ship_step.py` | the kit's, which works in two calls; **stays** until both ways of Accord are tried with it: open the pull request and stop, or go on to `main` |
| `make_icons.py`, `make_fonts.py`, `make_script_fonts.py` | deleted with our copies of the media |
| `check_addon.py` | both: the kit's checks its own use, ours the 25 languages and the file list |
| Previews, banners, talent trees, professions, data sets, vectors, languages, `/accord probe`, colour vision | **stays** |
| The workflows | **stay for now** (Q478) |

## What the player keeps

Nothing is asked and nothing is lost. The new values are written beside the old ones, which stay in the file until the release after, so that going back to the previous version finds its own.

| Today | With the kit |
|---|---|
| Theme `nebula`, `aurora`, `accord` | `nebula`, `aurora`, `comet` |
| Colour vision `normal`, `rg`, `by` | `standard`, `red-green`, `blue-yellow` |
| Font of the addon or of the game | the same |
| Effects, animations | the same |
| Window scale, 80 to 130 % | the same, to the nearest 10 %; the kit goes to 150 % |
| Place and size of the window, per character | translated: both keep the distance from the middle of the screen |
| Order of each table | the same column and direction |
| Language, notices (place, seconds, kinds), logos, menus and their closed categories, minimap, floating icon, the tab in the Guild window | stay settings of Accord, untouched |

New for the player: high contrast, text size, a font that is easier to read, and a scale up to 150 %, each off or as today at first (Q479).

## Memory

Orders of size, measured outside the game on 2027-01-01: our side with the addon's own test harness, before the addon starts; the kit's side by the kit on its mock client.

| | KB |
|---|---|
| Accord today, with English and one other language | about 17,000 |
| of which `Theme`, `Assets`, `Motion`, `Widgets/`, `Window`, `Toast`, `CopyBox` and `CopyWindow` | about 740 |
| The kit's core | about +1,200 |
| Actions 217, Choices 462, Content 155, Data 112, Feedback 163, Navigation 125, Windows 245 | about +1,480 |
| Charts, for one page (all the family; since `v1.1.0` `LineChart` can be taken alone) | +869 |
| What the deleted copies give back | at most −740 |
| **Result without Charts** | **about +2,000 (12 %)** |
| **Result with Charts** | **about +2,800 (17 %)** |

The family Game (495 KB) is not taken. The fields (Inputs) have no number of their own yet. The cost is highest between M43.5 and M43.13, when both copies are loaded. Each step writes the number before and after, and stops to ask above +2,500 (Q477).

The download stays about the same: the media of the kit take the place of ours, which are the same fonts and nearly the same icons.

## Missing in the kit

To be asked **there**, each with a new tag, before the step that needs it. None is written here as a copy.

| What | Needed by |
|---|---|
| In `check-docs`: a link from a wiki page to another, written `(Page)`, and a font licence outside `Media/` | later; our `check_docs.py` does it |
| In `install-addon`: an external that `ignore:` names stays out of a local copy | M43.5 removes the need |
| In `check-package`: an external that `ignore:` holds out on purpose (an `[allow.package]` entry does it), a rule of the addon for files that must ship and for the modules of a library in use, the tag of the TOC of a made package, Lua that nothing loads and development code | M43.5 removes the first; ours keeps the rest |
| In `build-package`: the `--@debug@` blocks are left on, which the packager comments out, so the zip is a development build and our check refuses it | M43.15 |
| The icons `add_circle`, `bow`, `wand_stars` | M43.6 |
| A sign beside a colour inside a text (our `Cue`, `WithCue`) | M43.5 |
| A text selected with the mouse in `TextArea` sometimes fails (a known defect of the kit) | M43.9 |
| A chip in a colour of its own, for the roles; a round chip | M43.10 |
| `Nav`: categories that close and are remembered, rows under a row (titles, counts and the form with icons only are there) | M43.11 |
| `Toast`: a place the player chooses by dragging, a button that silences a kind, a box with several rows, *N more*, a wait during quiet hours | M43.12 |
| `Table`: rows asked one at a time from a long list (ours: `SetSource`), an icon and a button when it is empty, lines that stay out of the order | M43.13 |
| In `check-addon`: a list of the links and words an addon is allowed. It accepts only Ko-fi, and Accord checks links to Discord, Battle.net, CurseForge and Raid-Helper, and holds game data in English | M43.15 |
| In the mock client, a defect of `v1.0.0` and `v1.1.0`: `IsMouseOver` is wrong after `Mock.MoveMouse` at a scale that is not 1. `over()` in `Mock/input.lua` divides the pointer by the scale, but `ui.rect` is in points of the screen already; `Mock.Hover` multiplies once too often in the same way. Ours is in `Tests/mock/20_kit_widgets.lua` until then | M43.3 |
| In the mock client, kept in our own files for now: a `/reload` that keeps the clock, a signed `bit`, a `debugprofilestop` that moves a little at each call, `GetResizeBounds`, `CanWordWrap`, `GetThickness` of a line, the calls of `TooltipDataProcessor` when an item is shown, the lines of a tooltip | M43.3 |
| In the mock client, before our old fonts go: a client without an alphabet or without font families, a file that one client has and another has not, the width of a letter by file. A letter that a font has not must measure otherwise than one it has: `U+E000` is measured as wide as an East Asian letter, so no Korean, Chinese or Japanese client can be played | the end of M43.4 |
| In the mock client: `GetPushedTexture` of a button, the script `OnKeyUp` of a frame; the level of a frame that was given one, when what holds it moves to another parent (the mock keeps it, and a page then lies under its card; not measured in the game) | the end of M43.4 |
| In the mock client, our tests found another way and would be simpler with them: `GetAnimationGroups`, `GetAnimations` and the getters of an animation, `IsMouseWheelEnabled`, `IsSnappingToPixelGrid`, `GetRotation`, `DoesClipChildren`, `IsMovable`, `GameTooltip:GetOwner` | not needed |
| In the mock client, speed: tests that draw views take several times as long as on ours (`test_locales.lua`: 94 s before, 429 s now with 182 of its 226 tests on the kit's, on the same computer) | not needed |

**In the kit since `v1.1.0`** (2027-01-02, [its changelog](https://github.com/Finland6738/azeroth-kit/blob/v1.1.0/CHANGELOG.md); nothing of it seen in the game):

- The font follows the letters of a name, in every text written with `Theme.SetText` (M43.5). It needs the alphabets, the second external.
- `LineChart.xml` alone (M43.14), and a family in a folder loaded when it is needed (for [M44.6](M44-structure-after-the-kit.md)).
- In the mock client: `Mock.StepClock` moves the clock and runs no timer, with other new controls (M43.3).
- The colour of what is on is a choice of the player (`activeColour`, teal first). Whether Accord offers it is to be decided in M43.5; its four `KIT_ACTIVE_COLOUR*` texts go in the 25 languages.

**Level colours** (`v1.2.0`) are for the level of a unit, and Accord draws none: the colours of a quest's level stay its own, with other limits ([SPEC-20 §7](../specs/SPEC-20-guild-quests.md#7-ideal-level-and-colours-m164)).

## Rules of the steps

1. One step, one session, one pull request, one thing. The old code goes away in the same pull request.
2. The player notices only what the step says. The owner sees new previews **before** M43.5, M43.6 and M43.8 change the look.
3. The test files of what a step touches pass before and after. A test changes only when it looked inside the replaced code, and the pull request lists each such change.
4. From M43.5 to M43.14 our old names may point at the kit, so that the views change in groups and the look is never half and half. M43.15 removes them.
5. No step touches `Engine/`, `Net/` or what is sent. No step is released alone without the owner's yes.
6. A step that grows too large for one session is cut by groups of pages, never by leaving two copies of one widget for good.

### M43.1 — The kit enters
- Branch: `step/m43-1-kit-enters`
- Spec: ADR 0067
- Scope: the external in `.pkgmeta`, `tools/kit.py`, `kit.toml`; one fetcher; `kit.py check` among the local checks; the kit kept out of the package and of a local install; the `assets` folder out of the package; this plan.
- Done when: [x] an empty clone fetches everything with `tools/kit.py fetch`, and `tools/kit.py check` passes; [x] `tools/check_package.py` fails if the kit or `assets` would ship, or if the game would load the kit; [x] no file the game runs changed.
- Real client: nothing new.

### M43.2 — The tools for documents and releases
*Done on 2027-01-02, in two parts: four tools first, then `check_package.py` and `release_notes.py` on `v1.1.0`. **Not verified:** the real packager and a real release; the release workflow did not run.*

- Done: `check_pr_docs.py` and `sync_wiki.py` are gone; `check_docs.py`, `install_addon.py`, `check_package.py` and `release_notes.py` are small files over the kit's ([ADR 0067](../adr/0067-the-kit-enters-fetched-not-loaded-and-not-shipped.md)). Old and new `check_package.py` gave the same verdict on 20 cases of the sources and 28 of a made package, old and new `release_notes.py` on good and bad tags and promotions; the words of the messages differ.
- Branch: `step/m43-2-kit-tools`. Depends on: M43.1, Q473.
- Scope: one tool at a time, the kit's in place of ours, in the table above. Rules that only Accord has stay in a small file of ours.
- Done when: [x] for the same input the old and the new tool give the same answer, errors included (but for what the kit makes better: absolute links and the cut of a long release text); [x] the wiki, a release text and a package are made without publishing; [x] the old files and their tests are gone (the tools that keep their name keep only Accord's rules and their self-test).
- Tests: the tests of the tools. Docs: CONTRIBUTING, RELEASING, CLAUDE.md. Real client: nothing.

### M43.3 — The mock client: the base
*Started on 2027-01-02, opened by the owner. **Left:** the files that were never run on the kit's client, which take hours.*

- **How `main` stays green.** Every test starts on the kit's client. `Tests/old_client.json` is the one list of the tests that stay on our old general part (`Tests/mock/general/`), in groups, each with its reason. A name in it that fits no test makes the run fail, and the last line of a run says how many tests ran there. A test that is moved leaves the list in the same pull request. **The list, the folder and the switch in `Tests/lib/harness.lua` go when the list is empty.**
- Done: 87 of the 284 test files passed on the kit's client, 2,209 tests. The list then held 128 tests or files that read inside the widgets or count on the old width of a letter (moved by M43.4), 10 about the fonts, one about the defect below, 176 files that were never run there and the long simulations of four more. The simulated clients of a test go when the next one starts: they were kept for the whole run, and one file took 17 GB.
- The five cases without a cause: the two guild notes pass: the simulator moved the clock of clients that were logged out, and in the game such a client has none. The memory budget passes on today's code. One of the two group listings passes, and **the other showed a defect of the addon, not repaired in the step**: in `Engine/Live.lua`, `say()`, two writes of a listing in one moment wait on two timers, and of two timers due together the client runs the one made last first (T9). "Full" goes out first and the older "open" takes its place. The record taken anew before it is sent repairs it (tried on a copy). **Repaired after the step:** `say()` takes the record anew each time, and says nothing of one that is gone; the test runs on the kit's client and left the list, with a new test for the record gone during the wait. Not seen in the game.
- The wrong answers of our mock, and what our code does with the right ones: a message over 255 bytes is cut and the client says success (H1), now also in our chat mock: what cuts the messages stays under the limit, and `/accord measure bytes` counts only what came back whole. A damaged Base64 text gives a short or empty text and no error (Y2): every caller checks an empty text, a length or a sum. `OnHide` comes once, also when the parent was hidden before (W4): no handler counts on a second one.
- **Another defect of the addon, not repaired here:** the answer of `SetFont` on a font object is nothing (X1), and `UI/Theme.lua` takes that for a refusal, so the game's font is probably drawn in place of ours. It waits for a look in the game and the owner's word.
- Branch: `step/m43-3-mock-base`. Depends on: M43.1, the controls missing in the kit.
- Scope: the harness builds the kit's client; our files for the guild and the game's data are loaded after it. On the kit's client 212 of 1,551 tests failed, from 61 of 275 files ([its notes](https://github.com/Finland6738/azeroth-kit/blob/v1.0.0/docs/mock-on-accord.md)): **this is the step with the most unknown work, and it may need more than one pull request.** Of those, 141 are in `test_locales.lua` and 27 read inside widgets: they are M43.4. Here go the other 44, five of them without a known cause.
- Done when: [x] the 61 files of that run pass, but for the cases of M43.4, each named (its notes do not say which files: these are 87; one test more stayed, the group listing above, until its defect was repaired); [ ] the other files were run once, in groups of a few, **with the owner's yes, because it takes hours**; [x] no test was made weaker: each change is in the pull request with its reason.
- Real client: nothing. Four answers of our mock were wrong and the kit's are right: read what the callers do with them.

### M43.4 — The mock client: tests that read inside widgets
*Done on 2027-01-02, but for our old mock, which stays for what is still listed.*
- Branch: `step/m43-4-mock-look`. Depends on: M43.3.
- Done: the tests that read inside the widgets ask the kit's client, with `Mock.Look` and with the methods the game has. `Tests/lib/widgets.lua` walks the widgets that are there and records the animations. Widths are compared with what the client measures, not with six points a letter; a narrow page is narrowed as the game narrows it (`T.resize`), since a frame held at two sides takes no width of its own. Of the 962 tests of those two groups that were run, 896 run on the kit's client now and 66 on ours (894 and 68 when the step was done).
- Left on the old one, each with its reason in `Tests/old_client.json`: the tests about alphabets, font families, widths of letters and the answer of `SetFont`, also every test of a Korean, Chinese or Japanese client (on the kit's client it runs in English and passes without its language); three that ask what the kit's client has not; one that finds a text wider than its box; and the groups of M43.3, where the long simulations of `test_availability.lua` and `test_buildkit.lua` are now named. Since the files with tests on both ask the same things, our old mock answers `Mock.Look` too, for what those tests ask.
- **Not done:** `Tests/mock/general/` and the switch in the harness stay. They go when the list is empty, and that waits for the 176 files that were never run, which take hours and the owner's yes.
- **Defects of the addon, not repaired here:** `Core/Locales.lua` takes the answer of `SetFont` the same way as `UI/Theme.lua`: on a font string it is `false` for a file of an addon that no font object had (X2), so which languages are offered may differ from what the tests say. The hint of the Shopping page in French is probably cut (654 against 584 points by the test's estimate). Neither was seen in the game.
- **Repaired after the step:** `Theme.Probes`, `Toast` and `Emblem` took the answer of `SetTexture` for whether the file is there, and it is `true` for a missing file too (G11): a refused texture was never counted, a notice kept an empty icon and an emblem an empty piece where its initial or nothing belongs. The three ask `GetTexture` now, and the two tests left the list. Not seen in the game: what `GetTexture` answers right after a file the client has.
- Done when: [x] no test on the kit's client reads a private field of the mock; [ ] our mock of frames and fonts is gone.
- Tests: those files. Real client: nothing.

### M43.5 — The kit is loaded; themes, palettes, settings
*Planned, not started: the owner opens it.*
- Branch: `step/m43-5-kit-theme`. Depends on: M43.4, Threatwarden's release, the previews seen by the owner, Q474, Q477, Q479.
- Scope: the kit's core in the TOC. **The same pull request removes the `ignore` entry of the kit in `.pkgmeta`, `KIT_HELD` with its uses in `check_package.py` and the `[allow.package]` entry of `kit.toml`**, and the check then wants the kit and its licences in the package. Our theme answers with the kit's colours. The settings are translated once.
- Done when: [ ] every old value of each setting gives the value of the table above, in a test that starts from a real old file; [ ] an older version still reads the file; [ ] all 25 languages are readable; [ ] memory before and after is written here.
- Tests: `test_theme`, `test_locales`, the settings. Docs: third-party, SPEC-01, SPEC-04, ui-style, the wiki. Real client: three themes, three palettes, one Asian and one Cyrillic language, the time of the login.

### M43.6 — Fonts, icons, shapes
*Planned, not started: the owner opens it.*
- Branch: `step/m43-6-kit-media`. Depends on: M43.5, the three icons in the kit.
- Scope: `Assets` keeps names, logos and actions, and asks the kit for the rest.
- Done when: [ ] each name of [ui-icons](../specs/ui-icons.md) shows the same sign as before, or the page says what changed; [ ] `symbols.tga`, the shapes, `Media/Fonts` and the three tools that made them are gone; [ ] the size of the package before and after is written here.
- Tests: `test_icon_rules`, `test_role_icons`. Real client: the icons at every size, a guild with names in several alphabets.

### M43.7 — Motion, keys, states, tooltip
*Planned, not started: the owner opens it.*
- Branch: `step/m43-7-kit-behaviour`. Depends on: M43.5.
- Scope: what the widgets stand on. It repairs on the way two defects that the kit's comparison read in our copy: a card that stays lower after rising twice, and the list of a `Select` that holds the keyboard when a fight starts. Neither was seen in the game.
- Done when: [ ] Escape closes one layer at a time; [ ] no key is taken in a fight; [ ] animations off shows the final state at once.
- Tests: `test_widgets`, `test_ui_shell`. Real client: Escape and the keyboard, in a fight too.

### M43.8 — Text and buttons
*Planned, not started: the owner opens it.*
- Branch: `step/m43-8-kit-buttons`. Depends on: M43.6, M43.7, Q476.
- Scope: the most used group, about 1,200 calls: by pages, in more than one pull request if needed.
- Done when: [ ] no text is cut in any of the 25 languages where it was whole; [ ] buttons that ask twice still do.
- Tests: `test_widgets`, `test_ui_texts`, `test_locales_layout`, the views changed. Real client: every page once.

### M43.9 — Fields and choices
*Planned, not started: the owner opens it.*
- Branch: `step/m43-9-kit-fields`. Depends on: M43.8.
- Done when: [ ] Tab, Shift+Tab and Enter work in every form; [ ] a long handbook page is written, selected and saved; [ ] limits of letters count as before.
- Tests: `test_widgets`, the forms changed. Real client: one form of each kind, text from the clipboard.

### M43.10 — Chips, badges, cards, bars
*Planned, not started: the owner opens it.*
- Branch: `step/m43-10-kit-chips`. Depends on: M43.8, the chip with a colour in the kit.
- Done when: [ ] a row of chips with no room still opens the rest in a menu; [ ] role colours are the same.
- Tests: `test_widgets`, the group finder, the filters. Real client: the filters of the Roster, *Create group*.

### M43.11 — Menus and navigation
*Planned, not started: the owner opens it.*
- Branch: `step/m43-11-kit-navigation`. Depends on: M43.8, `Nav` in the kit.
- Scope: the menus, the rows of tabs and the side menu. The shell stays ours. If the kit does not get the categories, `SideMenu` stays and this page says so.
- Done when: [ ] the categories a player closed stay closed; [ ] side, top and icons work in every destination.
- Tests: `test_ui_shell`, `test_widgets`. Real client: both forms of the menu, a narrow window, the Guild window.

### M43.12 — Windows and notices
*Planned, not started: the owner opens it.*
- Branch: `step/m43-12-kit-windows`. Depends on: M43.9, Q475, `Toast` in the kit.
- Scope: two pull requests: windows and dialogs, then the notices. The tab keeps the scale of the Guild window.
- Done when: [ ] the window opens where and as large as the player left it; [ ] the notices keep their place, kinds and quiet hours.
- Tests: `test_toast`, `test_ui_shell`, `test_release_news_window`. Real client: move, resize, scale, change the resolution; a notice in and after a fight.

### M43.13 — Tables and sheets
*Planned, not started: the owner opens it.*
- Branch: `step/m43-13-kit-tables`. Depends on: M43.10, M43.11, `Table` in the kit.
- Scope: 76 tables, by groups of pages.
- Done when: [ ] the order each player chose is kept; [ ] a roster of 1,000 and the longest bank log scroll with no more time per frame than before; [ ] a full redraw keeps the place.
- Tests: `test_tables`, `test_roster_view`, the views changed. Real client: the Roster, the bank log, the prices of the Auction house page.

### M43.14 — The line chart
*Planned, not started: the owner opens it.*
- Branch: `step/m43-14-kit-chart`. Depends on: M43.7.
- Done when: [ ] *Over time* shows the same points, dates and words; [ ] memory grows by the chart, not by the whole family.
- Tests: the page *Over time*. Real client: that page with two characters.

### M43.15 — No copy left
*Planned, not started: the owner opens it.*
- Branch: `step/m43-15-no-copy`. Depends on: every step above.
- Scope: the old names that pointed at the kit go; a check fails if a part of the kit is written here again; images of the wiki and the README drawn again; what `kit.py check-addon` says of our code (1,806 points on 2027-01-01, most of them texts, colours and links written in the code; part of them are data that stay); the checklist for the game.
- Done when: [ ] what is left in `UI/Widgets/` is only what this page says stays; [ ] memory and package are written here; [ ] `kit.py check-addon` passes, or each point left has its reason; [ ] the order of [M38](M38-azeroth-lib.md) goes on: the structure of the code ([M44](M44-structure-after-the-kit.md)), the whole suite once, the session in the game, the release, each with the owner's yes.
- Real client: the checklist.

## What is not in it

- The modules loaded on demand of issue [#1021](https://github.com/Finland6738/azeroth-accord/issues/1021): a separate choice, and the way to give memory back; it is made in [M44.6](M44-structure-after-the-kit.md).
- New features, pages or texts beyond the three new settings.
- The sync, the data and the protocol.
