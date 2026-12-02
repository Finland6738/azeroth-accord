# 0042. Flat form controls and a teal active colour (amends 0027 and 0040)

- Status: Accepted
- Date: 2026-12-02 (issues #436, #437; the owner chose teal in #437)
- Amends: [ADR 0027](0027-material-3-rules-adapted-to-accord.md), [ADR 0040](0040-check-style-filters-and-one-tooltip-form.md)

## Context

- Unchecked boxes and Select fields drew their outline with a nine-slice ring of 1 point with antialiasing. At a
  fractional UI scale it lands between pixels: one side is sharp, another half transparent or missing (#436).
- Active controls used `filter-on` (a sky blue) and `accent` (orange, blue or gold): close to the class colours of Mage,
  Druid and Shaman, in an addon that paints names and rows in class colours (#437).

## Decision

1. **Form controls are flat 2D rectangles**: check boxes, choice chips, text fields and areas, the Select and its menu,
   the to-do box and the picker tiles. A plain square fill (`Theme.Flat`) and four solid edges (`Theme.Outline`), each a
   whole number of physical pixels at the effective scale. No soft ring, no radius, no shadow on the menu. The unchecked
   box has a 2 point outline in `text-3`.
2. **Curved shapes keep their ring**: pill buttons and segmented buttons, round chips; decorative containers of radius 8
   or more are not form controls and do not change.
3. **One token, `control-active`**, replaces `filter-on`: a teal per theme (`#2EC4A6` Nebula, `#00695F` Aurora,
   `#3DD9BA` Accord) for checked boxes, selected chips and segments, switches and sliders that are on, the open Select and
   its chosen row, focus and selected text of fields. What lies on it is `surface-1`.
4. **`accent` does not change**: tabs, filled buttons, menus and progress bars keep it (owner: form controls only).
5. The teal is at least 4.5:1 on every surface and at least 15 (CIEDE2000) from every class colour; tests check both.

## Consequences

- Choice chips are no longer rounded, so they differ from the Material 3 shape scale of ADR 0027.
- The outlines are Lua textures, so no new media file and no game restart. They are measured again on show, on resize and
  after a change of the UI scale, of the resolution or of the window's size.
- Checked by `Tests/test_widgets.lua` and `Tests/test_theme.lua` (pixel sizes at UI scales 0.64, 0.8 and 1.0), not in
  the real client. The previews in `docs/specs/mockups/previews` still show the old controls until they are drawn again.
