# Issue #845: the rail with the names beside the icons, in the game

The navigation rail has two forms: icons only, or the icon with its name beside it, with a button at the top of the rail ([SPEC-04 §2](../specs/SPEC-04-ui-guild-tab-shell.md#2-the-panel), [SPEC-10 Q368–Q371](../specs/SPEC-10-risks-open-questions.md)).

**You need:** your own account, alone. It is in `v1.0.0`: install the copy of the repository first. Take notes of what you see that is not written here.

| | Do | Look at |
|---|---|---|
| 1 | `/accord`, look at the top of the rail | the icons alone, 64 wide, and a small arrow button over the column of the icons; point at it: *Show the names* |
| 2 | Click the button | the rail grows to about 176: the same icons in the same column, the name beside each, the open destination in the accent colour; the arrow now points left; the tooltip says *Hide the names* |
| 3 | Point at an item | a rounded shape behind the icon and the name; no tooltip (the name is there) |
| 4 | *Settings → Appearance* | *Names in the side bar* is on; switch it off: the rail goes back to icons only and the button follows; switch it on: the same, the other way |
| 5 | *Pages of a section* | changing it does not change the rail, and the rail does not change it |
| 6 | Make the window as small as you can with the names on | the items get closer but do not overlap, the divider and *Settings* stay at the bottom; the menu of pages turns into icons when the page has no room |
| 7 | Open the guild window (the Accord tab) with the names on | the rail is icons only and has no button |
| 8 | A destination with a number (the bank requests on *Economy*) | the red number is on the icon in both forms |
| 9 | Italian, German and Russian | the names fit beside the icons without being cut (a very long one ends in a point and shows in full in the tooltip, if it is cut) |
