# 0040. Check-style filters with a colour of their own, and one tooltip form (amends 0027)

- Status: Accepted
- Date: 2026-12-02 (issues #390, #391, #387; the owner's requests of the pre-v1 pass)
- Amends: [ADR 0027](0027-material-3-rules-adapted-to-accord.md)
- Amended by: [ADR 0042](0042-flat-form-controls-and-teal-active-colour.md) (the box and menu outlines, `filter-on`)

## Context

[ADR 0027](0027-material-3-rules-adapted-to-accord.md) adapted Material 3 to Accord in M12.6-M12.8. Two of its choices
did not hold up in use, and the owner asked to change them for the whole addon:

- **Filters.** The on/off filters of every page were M3 filter chips: an outlined pill, filled with `secondary-container`
  and a check when on. They read as buttons, and the chip that is on grew by its check, so the whole row moved at each
  click. The owner asked for something without background or border, closer to a check box, and an active colour that
  is not the orange of tabs, filled buttons and selected states (#390).
- **Tooltips.** One frame had two forms chosen by the length of the text (a light `inverse-surface` box for a short
  line, a dark `surface-3` box with an orange title for the rest), and some views called the game's `GameTooltip`
  themselves with literal colours. The same kind of hint looked different from one control to the next, the light box
  glared on the dark themes, the orange title read as "clickable", and per-line colours carried meaning alone (#391).
- **Menus.** The drop-down menu of `Widgets.Select` had the colour of the table under it, no outline, and sat on the
  same strata as a dialog's controls (#387).

The owner did not answer the detailed questions of the issues (which colour, light tooltip on the light theme, delay);
the recommended answers of the issues were taken and can be changed in one place each.

## Decision

1. **A filter is a check-style toggle** (`Widgets.Chip`, the default style): no fill, no border; a box of 18 always
   present (a ring in `outline` off; filled in the new token `filter-on` with a tick in `surface-1` on), the optional
   icon and the label. The width never changes with the state. On, the label and icon are in `filter-on`.
2. **`filter-on` is a calm colour of its own** in every theme (sky blue in Nebula, teal in Aurora, light blue in
   Accord), never the accent, at least 4.5:1 on every surface. It is not a colour-vision token: the Normal mode is
   unchanged, and the state is never told by colour alone (the filled box and its tick).
3. **The M3 chip stays for a choice of one and for real tags** (`style = "chip"`, `Widgets.ChipRow`, the round chips).
4. **One tooltip form**: dark and elevated in every theme (`surface-3`, a 1 px `border` ring, a shadow, radius 8,
   padding 12, at most 280 wide). The title is `text-1` of medium weight; secondary lines `text-2`, never `text-3`; the
   accent tokens read as text. A line of a kind (`ok`, `warn`, `err`) has the kind's icon in the kind's colour and its
   text in `text-1`.
5. **The game's tooltip only for items and spells**, through `Tooltip.Item` and `Tooltip.Spell`, with the addon's lines
   in the game's colours (`Theme.GameColor`). No view calls `GameTooltip` itself (a test checks it); the addon-menu
   button of `Core/Init.lua` keeps it, as that API needs.
6. **The Select menu is elevated** (`surface-3`, an `outline` ring, a shadow, radius 8), a child of the screen on the
   `FULLSCREEN_DIALOG` strata, as wide as the field and up to 280 for a long choice; Esc closes the menu alone.

## Consequences

- Every page changes together, through the widgets; the callers of `Widgets.Chip` keep their options and methods.
- A tooltip no longer chooses its form by length; the hover delay and Esc on a tooltip were not added (the owner's
  question 4 of #391 stays open).
- The look is checked by `Tests/test_widgets.lua` and the contrasts by `Tests/test_theme.lua`, not in the real client:
  the previews in `docs/specs/mockups/previews` still show the old chips and tooltips until they are drawn again.
