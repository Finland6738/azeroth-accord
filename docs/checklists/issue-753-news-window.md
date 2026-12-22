# Issue #753: the news window, in the game

A card that opens once after an update with what is new, the addon's logo faded behind the text ([SPEC-04 §11](../specs/SPEC-04-ui-guild-tab-shell.md#11-the-news-window-issue-753), [ui-style §9.20](../specs/ui-style.md#920-the-news-window-issue-753)), and the card *What is new* of the Info page that opens it again.

**You need:** your own account, alone. Nothing here needs a guildmate. It is in `v0.31.0`, not in a published version: install the copy of the repository first (it says `v0.30.0+dev`). Take notes of what you see that is not what the *Look at* column says, with the size of the window and the theme.

**How to see it without waiting for a release.** The news of `0.31.0` are not due by themselves in a copy that says `v0.30.0+dev` (it counts as `0.30.0`), but part 1 opens them by hand, with the Info page. For the part that opens by itself (part 5) the copy opens the news of `0.30.0`: put the last release you saw back with

```
/run AzerothAccordDB.seenVersion = "0.29.0"
```

and wait for the check of the minute. (`/run print(AzerothAccordDB.seenVersion)` shows what it is now; put it back to that value when you are done.)

The previews of the manual: [the window](../specs/mockups/previews/news-window.webp), [the second page](../specs/mockups/previews/news-window-page-2.webp), [one release only](../specs/mockups/previews/news-window-single.webp), [Aurora](../specs/mockups/previews/news-window-aurora.webp), [Accord](../specs/mockups/previews/news-window-accord.webp), [in German](../specs/mockups/previews/news-window-german.webp), [at 80 %, in Russian](../specs/mockups/previews/news-window-smallest.webp) and [the Info page](../specs/mockups/previews/news-about.webp). They are drawings: the title of the real window is smaller (18 points, not 26).

## 1. The Info page, and opening it by hand

| | Do | Look at |
|---|---|---|
| 1 | `/accord about` | the second card is **What is new**: *Version 0.31.0* at its right and a **megaphone** icon; under the title, five rows, each with its icon and the **title** of a piece (*Everyone updates, from zero*, *Pages in a menu at the side*, *Groups is now Events*, *Availability has moved*, *Lists in a narrow window*); no long lines of words |
| 2 | Point at the megaphone | a tooltip *Show what is new* |
| 3 | Point at a row | a light wash under it |
| 4 | Click the megaphone | the **news window** opens over the game: the game goes dark, a card in the middle with the logo of the addon **faint behind the text**, and `AZEROTH ACCORD · 0.31.0`, *What is new*, a cross at the right |
| 5 | Close it with Esc, then click a row of the card | the same window opens again |
| 6 | Close it with the cross | it closes; the Info page is as it was |

## 2. The window

Open it as in part 1.

| | Do | Look at |
|---|---|---|
| 1 | Look at the card | five rows, each with a round badge with the icon in orange, the title in bold, a line of words in two lines at most, and at the right a small icon *open in new* (the first row, *Everyone updates, from zero*, has none); a hair line between rows; nothing cut at the edges, nothing over the cross |
| 2 | Look at the logo | a circle behind the text, whole in the middle and **fading to nothing at its edge**, with **no square edge** and nothing outside the card; the words are easy to read over the brightest and the darkest part of it, the orange ones too |
| 3 | Look at the foot | two **dots** at the left (the first orange and larger), a faint arrow back and a round arrow on at the right |
| 4 | Point at each icon in turn | the cross: *Close*; the arrow on: *Next*; each row's icon, from the second: *Open Settings*, *Open Events*, *Open Availability*, *Open Recipes* |
| 5 | Press the arrow on | the second page, **0.30.0**: *A dot in the Addon column*, *Controller or mouse*, *The new sync engine*, *One day, all together*; the second dot is orange; the arrow back is now round and strong; the arrow on is gone and a **round orange button with a check** (*Done*) is in its place; the card did not change size: this page has four rows, so there is the room of one above the arrows |
| 6 | The first two rows of this page | they have the *open* icon (the Roster); the other two have none |
| 7 | Press the arrow back | the first page |
| 8 | On the second page press the check | the window closes |
| 9 | Open it again from the Info page | it starts at the **first** page |
| 10 | With the window open, move the character with the keys (W, A, S, D, the arrows) and write in the chat (Enter) | the character walks and the chat opens: the window takes **no key**; only Esc closes it |
| 11 | With the window open try the mouse wheel over it, and click in the game behind the veil | nothing happens behind the card |
| 12 | Press **Esc** once | the window closes (the game's menu does not open with it) |

## 3. A piece that opens its page

| | Do | Look at |
|---|---|---|
| 1 | In the window press the *open* icon of **Groups is now Events** | the window closes and the Accord window opens on the **Groups** page of **Events** |
| 2 | Open the window again, press the one of **Pages in a menu at the side** | Settings opens on its page *General* |
| 3 | The ones of **Availability has moved** and **Lists in a narrow window** | *Availability* (the last page of Events) and *Recipes* |
| 4 | On the second page the first row | the Roster |

## 4. Size, themes, languages

| | Do | Look at |
|---|---|---|
| 1 | *Settings*, *Appearance*, window size **80 %**, then open the window by hand | the card is smaller, everything is still there and nothing is cut; no text under 9 points |
| 2 | **130 %** | the card is larger, and still **whole on the screen** (it never goes under 90 % of itself to fit: if the screen is small it is drawn smaller) |
| 3 | Back to 100 %. Change the theme to **Aurora**, then **Accord**, then **Nebula** | at once, without `/reload`: the card, the badges and the logo take the colours of the theme; the logo stays faint in all three; the text stays readable |
| 4 | Change the colour vision to *Red-green*, then *Blue-yellow*, then *Normal* | the window does not change (it uses no colour that tells a state) |
| 5 | Change the language with the globe (`/reload` when it asks) to **German**, then **Russian**, then **Korean**, then **Chinese** | the window is in that language, the lines fit in **two lines** of their row (the German page is the longest), and the title, the lines and the names of pages are **not boxes** (look at Cyrillic, Hangul and Han especially) |
| 6 | **Italian**, **French**, **Spanish**, **Portuguese** | the same: the names of pages are the ones the tabs use in that language |
| 7 | Back to English | |

## 5. When it opens by itself

The check runs **once a minute** (and at login), so after each step below wait up to a minute. Each time, `/reload` first with the number as it was, then `/run AzerothAccordDB.seenVersion = "0.29.0"`, and do what the row says.

| | Do | Look at |
|---|---|---|
| 1 | With nothing open, wait for the check | the window opens by itself with **one** page, the news of `0.30.0` (a copy that says `v0.30.0+dev` counts as `0.30.0`); no dots, no arrows, only the check at the foot; **no chat line and no toast** about what is new; `/run print(AzerothAccordDB.seenVersion)` says `0.30.0` |
| 2 | Close it, `/reload`, wait two minutes | **it does not come again** |
| 3 | Open the map (the game's own), or talk to a merchant, and keep it open past the check | nothing opens over it; close it: the window opens within seconds (it tries again every 5 seconds, ten times) |
| 4 | Start a fight (a target dummy or any creature) before the check | nothing opens in the fight; it opens a few seconds after the end |
| 5 | Go into a dungeon (or any instance) before the check | nothing opens inside; it comes some seconds after you are out |
| 6 | Open the Accord window (`/accord`) and keep it open for two minutes | the news window does **not** open over it, not even once the tries are over (about a minute); close Accord: still nothing in this session. `/reload` and wait: it opens (it was left for the next login) |
| 7 | *Settings*, card **Notifications**: switch **Tell me what is new after an update** off, `/reload`, set the number, wait | nothing opens; `/run print(AzerothAccordDB.seenVersion)` says `0.30.0`; the news are still on the Info page. Switch it on again |
| 8 | A new character of the same account | nothing (the news are seen for the whole account) |

## 6. To note

- Does the window ever take a click or a key it should not, or stay open over the game?
- The edge of the logo: a ring, a stain, or a clean fade?
- Any text cut, or a row taller than its words?
- Is anything still said in the chat or shown as a toast about what is new?
- Report with `/accord debug` open: it lists the errors of the session.
