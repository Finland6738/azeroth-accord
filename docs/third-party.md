# Third-party material and licences

The addon is GPL-3.0 ([LICENSE](../LICENSE)). This page records where every font, picture and library that ships in the
package comes from and under which licence. It is the single place to update when one is added: `tools/check_addon.py`
fails when a file of `AzerothAccord/Media/` is not named here or a font family has no licence text.

The files of `Media/` are made by `tools/make_icons.py` (the icons), `tools/make_media.py` and `tools/make_fonts.py`, the
last two adapted from the sibling addon Finland
Dragon Credit Points (FDCP, same owner, GPL-3.0; [ADR 0021](adr/0021-interface-follows-the-ecosystem-style-of-fdcp.md)).

## Sections

| Section | What it covers | Licence | In the package |
|---|---|---|---|
| [Fonts](#fonts-azerothaccordmediafonts) | Outfit, JetBrains Mono, Orbitron, the Noto Sans families | SIL OFL 1.1 | yes |
| [Icons](#icons-mediasymbolstga) | Material Symbols Rounded, and one glyph of our own | Apache 2.0; GPL-3.0 | yes |
| [Textures](#textures-mediatga) | shapes, rings, shadows | our own, GPL-3.0 | yes |
| [The guild emblem](#the-guild-emblem-mediaemblem_tga-m203) | shield, borders, symbols, from Azeroth Guild Finder | same owner, GPL-3.0 | yes |
| [The guild page](#the-guild-page-mediabanner_tga-mediapill_tga-m207) | banners and pill buttons | our own, GPL-3.0 | yes |
| [The logos](#the-logos) | Azeroth Accord, Guild Finder, NEBULA | not covered by the GPL grant | yes |
| [The images of the documentation](#the-images-of-the-documentation) | design previews, header, tour | our own drawings; fonts and logos as above | no |
| [Talent tree data](#talent-tree-data-datatalenttreeslua) | talentsforever.com | CC BY 4.0 | yes |
| [Profession tables](#profession-tables-dataproftableslua-m172) | CMaNGOS Classic-DB, only numbers and ids | GPL-3.0 | yes |
| [Game art](#game-art) | none is copied | – | no |
| [Libraries](#libraries-azerothaccordlibs-fetched-at-packaging-time) | Ace3, LibDataBroker, LibDBIcon, azeroth-lib | [see there](#libraries-azerothaccordlibs-fetched-at-packaging-time) | yes |
| [Development tools](#development-tools) | what tests, draws and publishes the addon | each its own | no |

## Fonts (`AzerothAccord/Media/Fonts/`)

| Family | Files | Licence | Notes |
|---|---|---|---|
| **Outfit** (The Outfit Project Authors) | `Outfit-Regular.ttf`, `Outfit-Medium.ttf`, `Outfit-SemiBold.ttf` | SIL Open Font License 1.1, text in `Outfit-OFL.txt` | Static instances cut from the variable font and reduced to the Latin subset by FDCP's `tools/make_fonts.py`. No Reserved Font Name. |
| **JetBrains Mono** (The JetBrains Mono Project Authors) | `JetBrainsMono-Regular.ttf`, `JetBrainsMono-Medium.ttf` | SIL Open Font License 1.1, text in `JetBrainsMono-OFL.txt` | Same treatment. No Reserved Font Name. |
| **Orbitron** (Matt McInerney, The League of Moveable Type) | `Orbitron-Bold.ttf`, `Orbitron-OFL.txt` | SIL Open Font License 1.1, text in `Orbitron-OFL.txt` | Declares the Reserved Font Name "Orbitron", so the file ships **whole and unmodified**. Used for window titles, in capitals. |
| **Noto Sans** (The Noto Project Authors) | `NotoSans-Regular.ttf`, `NotoSans-OFL.txt` | SIL Open Font License 1.1, text in `NotoSans-OFL.txt` | Weight 400 of the variable font, cut to Latin, Greek and Cyrillic. No Reserved Font Name. |
| **Noto Sans KR** (Adobe) | `NotoSansKR-Regular.ttf`, `NotoSansKR-OFL.txt` | SIL Open Font License 1.1, text in `NotoSansKR-OFL.txt` | Weight 400, cut to Latin, Cyrillic, Jamo, every Hangul syllable and CJK punctuation. Reserved Font Name "Source", not used. |
| **Noto Sans SC** (Adobe) | `NotoSansSC-Regular.ttf`, `NotoSansSC-OFL.txt` | SIL Open Font License 1.1, text in `NotoSansSC-OFL.txt` | Weight 400, cut to Latin, Cyrillic, CJK punctuation and the 6763 hanzi of GB 2312. Reserved Font Name "Source", not used. |
| **Noto Sans TC** (Adobe) | `NotoSansTC-Regular.ttf`, `NotoSansTC-OFL.txt` | SIL Open Font License 1.1, text in `NotoSansTC-OFL.txt` | Weight 400, cut to Latin, Cyrillic, CJK punctuation and the 5401 hanzi of Big5 level 1. Reserved Font Name "Source", not used. |
| **Noto Sans JP** (Adobe) | `NotoSansJP-Regular.ttf`, `NotoSansJP-OFL.txt` | SIL Open Font License 1.1, text in `NotoSansJP-OFL.txt` | Weight 400, cut to Latin, Cyrillic, CJK punctuation, hiragana, katakana and the kanji of JIS X 0208 levels 1 and 2 (6,355, with the jōyō kanji) and three jōyō kanji outside it. Reserved Font Name "Source", not used. |

The five Noto families (the first three: [ADR 0045](adr/0045-bundled-noto-fonts-for-cyrillic-hangul-and-han.md)) are made by `tools/make_script_fonts.py` from the official repository [google/fonts](https://github.com/google/fonts), commit `968634d4d33dfa242e85beec3f738fbe5db237c4` (`ofl/notosans`, `ofl/notosanskr`, `ofl/notosanssc`, since M34.2 `ofl/notosanstc` and since M34.7 `ofl/notosansjp`); the tool checks the SHA-256 of every source. Hinting and layout features are dropped.

For the other three families, Accord's `tools/make_fonts.py` copies these files **byte for byte** from FDCP's `Media/Fonts/` (the output of FDCP's own
tool, which downloads and cuts them), so Accord's fonts are identical to FDCP's and the tool needs no network.

The OFL allows bundling the fonts in software under any licence provided the fonts are not sold on their own, the licence
text accompanies them and a modified version does not reuse a Reserved Font Name. The community site's logo font
(Atomed) has no licence that allows redistribution and is **not** included.

## Icons (`Media/symbols.tga`)

| What | |
|---|---|
| Source | **Material Symbols Rounded**, by Google: the official repository [google/material-design-icons](https://github.com/google/material-design-icons), commit `10ecc14790612ca8fd164e3f4ffe9c16fc50d5b7` (2026-10-23), file `variablefont/MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf` |
| Licence | **Apache License 2.0**, text in `Media/symbols-LICENSE.txt` (the repository's `LICENSE`); compatible with GPL-3.0 |
| What ships | `symbols.tga`: only the glyphs the addon uses (Material Symbols), plus one of our own |
| Our own glyphs | `dragon` (the raids) and `bow` (ranged damage), outlined and filled: drawn by this project as polygons and lines in `tools/make_icons.py` (`OWN_GLYPHS`), GPL-3.0 as the rest of the addon, not part of Material Symbols |
| Changes | `tools/make_icons.py` draws each Material Symbols glyph (weight 400, grade 0, optical size 24; fill 0 or 1) as a white picture and places it in one 1024 × 1024 atlas of 48 px cells; the theme tints them at run time |

The font itself is **not** shipped and is not in the repository: the tool downloads it into `tools/.cache/` (git-ignored)
and checks its SHA-256. The names and the order of the cells are mirrored in `UI/Assets.lua`, which
`tools/check_addon.py` compares. The icons of the game (classes, items, recipes) are the client's own and are only
used by name at run time.

## Textures (`Media/*.tga`)

White shapes with an alpha channel that the theme tints at run time, generated by `tools/make_media.py`; nothing in them
comes from outside the repository (GPL-3.0):

| Files | What |
|---|---|
| `rr_fill_4.tga`, `rr_fill_8.tga`, `rr_fill_12.tga`, `rr_fill_16.tga`, `rr_fill_18.tga`, `rr_fill_28.tga` | filled rounded rectangles (9-slice) |
| `rr_ring_4.tga`, `rr_ring_8.tga`, `rr_ring_12.tga`, `rr_ring_16.tga`, `rr_ring_18.tga`, `rr_ring_28.tga` | 1 px rings of the same shapes (9-slice) |
| `rr_fill_20.tga`, `rr_ring_20.tga` | the full (pill) shape of a 40-point control (9-slice) |
| `rr_ring2_4.tga`, `rr_ring2_16.tga` | 2 px rings: the focused field and the outline of the switch that is off (9-slice) |
| `shadow.tga`, `glow_s.tga`, `glow_l.tga` | blurred rounded rectangles for shadows and glows |
| `pill.tga`, `circle.tga`, `blob_radial.tga` | pill, circle and radial fall-off |
| `circle_ring_32.tga`, `circle_ring_40.tga` | 1-point ring of the circle, the ends of a segmented button (#440) |

## The guild emblem (`Media/emblem_*.tga`, M20.3)

White shapes with an alpha channel that UI/Emblem.lua tints with an emblem's colours (SPEC-25 §3.5), **copied byte for
byte from Azeroth Guild Finder** (`AzerothGuildFinder/Media/`, made by its `tools/make_media.py`), the repository owner's
earlier addon, GPL-3.0 like Accord ([ADR 0018](adr/0018-reuse-azeroth-guild-finder-foundations.md)). Nothing in them comes
from the game; the game's own tabard pieces are never copied, Data/TabardParts.lua names them by path or file id. Guild
Finder's gloss and metal frame (`emblem_gloss.tga`, `emblem_frame.tga`) came in M20.7 for the guild page's large emblem;
everywhere else the shield sits in Accord's container.

| Files | What |
|---|---|
| `emblem_field.tga` | the shield, white at the top to light grey at the point (128 × 128) |
| `emblem_border_0.tga`, `emblem_border_1.tga`, `emblem_border_2.tga`, `emblem_border_3.tga`, `emblem_border_4.tga`, `emblem_border_5.tga` | the six border styles along the shield's inner edge: solid, thin, double, studded, bold, notched (128 × 128) |
| `emblem_sym_star.tga`, `emblem_sym_star8.tga`, `emblem_sym_sun.tga`, `emblem_sym_cross.tga`, `emblem_sym_crescent.tga`, `emblem_sym_sword.tga`, `emblem_sym_crown.tga`, `emblem_sym_tower.tga` | the addon's own eight symbols (64 × 64) |
| `emblem_gloss.tga`, `emblem_frame.tga` | the white gloss over the shield and the metal frame around it, the guild page only (128 × 128, M20.7) |

## The guild page (`Media/banner_*.tga`, `Media/pill_*.tga`, M20.7)

The guild page is a port of Azeroth Guild Finder's page ([ADR 0018](adr/0018-reuse-azeroth-guild-finder-foundations.md)).
Its banners are **our own art drawn by `tools/make_banners.py`** (Pillow), a port of Guild Finder's mockup art generator
(`docs/specs/mockups/html/agf.js`: the six themes, the ridges and the spires, castle, tree and ruins), in Guild Finder's
colours; nothing in them comes from the game. The glossy pill of its buttons is **copied byte for byte from Guild Finder**
(`AzerothGuildFinder/Media/pill.tga`, `pill_gloss.tga`, `pill_rim.tga`, made by its `tools/make_media.py`), white shapes
that the theme tints. GPL-3.0 like the code.

| Files | What |
|---|---|
| `banner_1.tga`, `banner_2.tga`, `banner_3.tga`, `banner_4.tga`, `banner_5.tga`, `banner_6.tga` | the banners emerald, ember, frost, dusk, gold and storm (512 × 128, opaque) |
| `pill_fill.tga`, `pill_gloss.tga`, `pill_rim.tga` | the pill's shaded fill (Guild Finder's `pill.tga`), its gloss on the top half and its 1 px edge (64 × 64) |

## The logos

- **Azeroth Accord logo** (`Media/logo_256.tga`, `Media/logo_64.tga`, `Media/logo_news_256.tga`): made from `assets/logo-icon.jpg`, the addon's own
  logo drawn for small sizes, supplied by the repository owner. It is the icon of the AddOn Compartment and of the window; `logo_news_256` is the same drawing with a soft circle in its alpha channel, drawn faintly behind the text of the news window. The GPL-3.0 of the code
  does not by itself grant a right to use the logo for another purpose.
- **Guild Finder artwork** (`Media/guild_finder_128.tga`, `Media/guild_finder_64.tga`): made from
  `assets/guild-finder-icon.webp` (a tower with three banners on dark teal), **artwork supplied by the repository owner**
  (issue #529), cut to a circle by `tools/make_media.py`. It is the icon of the Guilds destination for players without a
  guild and of their floating Guild Finder icon. As for the logo, the GPL-3.0 of the code does not by itself grant a right
  to use the artwork for another purpose. The source file stays in `assets/`, outside the addon package.
- **NEBULA logos** (`Media/nebula_dark_256.tga`, `Media/nebula_light_256.tga`): made from `assets/nebula-logo-dark.png` and
  `assets/nebula-logo-light.png`, the logos of the Italian guild NEBULA, **used with the guild's permission** for the credits
  (dark one on dark themes, light one on the light theme). They are not covered by the GPL-3.0 grant for any other use.

## The images of the documentation

None of them is in the package.

| Where | What | Made by |
|---|---|---|
| `docs/specs/mockups/` | the design previews of the wiki and the specification, the comparison sheet | `tools/make_mockups.py`, `tools/make_compare.py` |
| `docs/specs/mockups/tour.gif` | the animated tour | `tools/make_animation.py`, from the previews |
| `docs/curseforge/` | the header, the eight feature images and the tour of the README, the avatar | `tools/make_curseforge.py`, from the same scenes |

The pictures of `docs/specs/mockups/` (the wiki and README images) are drawings made by `tools/make_mockups.py` in a local browser: they show the glyphs of the fonts above (Outfit, JetBrains Mono and Orbitron, read from `AzerothAccord/Media/Fonts/`, SIL OFL 1.1), the addon's logo and the NEBULA logos (same permission as above). They contain no Blizzard art; the game's guild window in them is drawn in the theme with generic line icons. The comparison sheet also shows previews of Finland Dragon Credit Points (same owner, GPL-3.0).

## Talent tree data (`Data/TalentTrees.lua`)

The shape of the talent trees (rows, columns, highest ranks, prerequisites) of all nine classes ships with the addon
(`Data/TalentShape.lua`, SPEC-19 §8.4; #994). `tools/make_talent_trees.py` turns a
**local copy** of the [talentsforever.com](https://talentsforever.com) data (`data.json`, licence **CC BY 4.0**, stated on
the site and in the file's `license` field, checked 2026-12-31; compatible with GPL-3.0) into the table:

| What | |
|---|---|
| Source | talentsforever.com, `https://talentsforever.com/data.json`; the tool never downloads it |
| Licence | **Creative Commons Attribution 4.0 International**; the tool refuses a file whose `license` is not `CC-BY-4.0` |
| What ships | the shape of each tree, in order of row and column, and the file name of each talent's icon (the game client draws it from its own files); no name, description or picture of the game (they are Blizzard's and not covered by the data's licence) |
| Changes | written by `tools/make_talent_trees.py` with the attribution, the address of the data, the licence and the changes in `Data/TalentTrees-LICENSE.txt` |
| Credit | the About page shows "Talent tree data from talentsforever.com, CC BY 4.0" by itself when the table is loaded; never in the Builds page |

**Data of 2026-12-25** (client build 1.60.1.70755 and the server's hotfixes named by the source). After a patch that
changes the trees, save a new copy of `data.json` and run the tool again. Nothing is taken from any other addon.

## Profession tables (`Data/ProfTables.lua`, M17.2)

The profession assistant (SPEC-21) asks the client first. For what the client does not give, `tools/make_prof_tables.py`
builds tables from a **local copy** of CMaNGOS Classic-DB (a shallow `git clone` outside the repository); the database
itself is not in the repository nor in the package. The owner approved the source and the way to use it on 2026-11-29
(SPEC-10 Q87–Q94: "as proposed").

| What | |
|---|---|
| Source | **CMaNGOS Classic-DB**, the content database of mangos-classic for patch 1.12: [cmangos/classic-db](https://github.com/cmangos/classic-db), commit `04bc47631b680b99cdfeee88488dafb5e871c207` (2026-11-27), file `Full_DB/ClassicDB_1_12_1_z2815.sql.gz` |
| Licence | **GPL-3.0** (its `LICENSE.md`, copied whole into `Data/ProfTables-LICENSE.txt`, as its README asks). Its README and `COPYRIGHT.md` say that the World of Warcraft content in it is Blizzard's, *all rights reserved*, used by CMaNGOS as fair use: both are copied into the same file |
| What ships | **only numbers and ids** from numeric columns: no name, comment, text or locale table (the client gives every name) |
| Rules | the gathering bands, the skinning level and the fishing chance are written in `Data/ProfData.lua` after the **CMaNGOS core** (mangos-classic, **GPL-2.0-or-later**, compatible with GPL-3.0); no code copied |
| Changes | rows selected, aggregated and encoded (varints in Base64, like `Recipes.Encode`); the first line of the file is the SHA-256 of the rest, which `tools/check_addon.py` recomputes |
| Credit | the About page, only while the switch `professions` is on: "Profession data from CMaNGOS Classic-DB (GPL-3.0); rules after CMaNGOS core (mangos-classic), GPL-2.0-or-later (only numbers and ids).", without an address |

The tables, all under **GPL-3.0** (Classic-DB), built on 2026-11-29:

| Table | Columns | From | Rows | Bytes |
|---|---|---|---|---|
| `trainer` | spell, skill, req, cost, level | `npc_trainer`, `npc_trainer_template`, `creature_template`, `spell_template` (the recipe a trainer's "learn" spell teaches) | 422 | 3214 |
| `rank` | skill, max, req, level, cost, spell | the same (the spells that set a profession's step) | 43 | 385 |
| `trainerNpc` | npc, skill | the same | 252 | 788 |
| `item` | item, spell, skill, req, src | `item_template` (class 9), the loot tables, `npc_vendor`, `quest_template` | 822 | 6962 |
| `vendor` | item, npc, limited | `npc_vendor`, `npc_vendor_template` | 594 | 2420 |
| `quest` | item, quest | `quest_template` (the rewards) | 74 | 234 |
| `npc` | npc, map, x, y | `creature` (first spawn of a trainer or recipe vendor) | 464 | 2928 |
| `fishing` | area, base | `skill_fishing_base_level` | 57 | 155 |
| `fish` | area, item | `fishing_loot_template`, `reference_loot_template` (only items a recipe uses and no spell creates) | 452 | 1352 |
| `node` | item, skill, map, x, y, count | `gameobject_template` (chests), `gameobject_loot_template`, `gameobject` (5 densest places per ore or herb, on the two continents) | 175 | 1627 |
| `skin` | band, map, x, y, count | `creature_template` (`SkinningLootId`), `creature` (5 densest places per band of 5 levels) | 65 | 464 |

The file is 31.5 KB. What Classic-DB does **not** have, and comes only from the game (SPEC-21 §4): the yellow and green
recipe thresholds (observed colours), the required level of a node (its tooltip), Lockpicking, Camping and Merchant's
Favor (learned in game since M17.6 and kept on the player's computer). The faction of a trainer or vendor is not derivable from numbers alone (it is a `FactionTemplate` id of the
client), so the tables have none. Nothing is taken from QuestieDB, Wowhead, any other addon or the client's files.

## Game art

No Blizzard artwork is copied into the repository. The addon uses the game's own textures and fonts only by name at run
time (for example the guild-window tab icon), never as files.

## Libraries (`AzerothAccord/Libs/`, fetched at packaging time)

Ace3 (Release-r1403), LibDataBroker-1.1 (v1.1.4), LibDBIcon-1.0 (v8.0.4) and [azeroth-lib](https://github.com/Finland6738/azeroth-lib) (v1.0.0) are embedded by the packager from the
versions pinned in `.pkgmeta`; each is a whole repository at a tag, with whatever licence text that repository carries:

| Library | Licence, as its repository states it |
|---|---|
| Ace3 | its own BSD-style licence, `LICENSE.txt` in its folder (a stand-alone copy of the library may not be redistributed without permission) |
| LibDBIcon-1.0 | "GPLv2 or later", in its TOC; no licence file |
| LibDataBroker-1.1 | none stated in the repository (checked 2026-12-27) |
| azeroth-lib | MIT, Copyright (c) 2026 Finland6738, `LICENSE` in its folder |

The folders come whole, so the package also holds parts that the addon does not load. Of Ace3, AceComm-3.0 is not loaded since
M38.2, only the ChatThrottleLib in its folder. Of azeroth-lib only `AzerothLib-Comm-1.0`, `AzerothLib-Jobs-1.0` and `AzerothLib-Client-1.0` are loaded
([ADR 0061](adr/0061-comm-then-jobs-of-azeroth-lib.md)); its own `.pkgmeta` keeps its tests, documents and tools out of the
package, and `tools/install_addon.py` leaves the same files out of a local copy.

**[azeroth-kit](https://github.com/Finland6738/azeroth-kit)** (v1.2.0, GPL-3.0, same owner) is fetched into the same folder for development and is **not in the package**: nothing loads it yet ([ADR 0067](adr/0067-the-kit-enters-fetched-not-loaded-and-not-shipped.md)). When it ships, its fonts and icons and their licences are added to this page.

## Development tools

Used to test, draw and publish the addon. None of them is in the package or in the repository.

| Tool | Used for | Licence |
|---|---|---|
| [lupa](https://github.com/scoder/lupa) 2.8, with Lua 5.1 | the offline tests | MIT |
| [Pillow](https://github.com/python-pillow/Pillow) | textures, banners and the images of the documentation | MIT-CMU |
| [fontTools](https://github.com/fonttools/fonttools) | cutting the Noto fonts (`tools/make_script_fonts.py`) | MIT |
| Chrome or Edge, without a window | drawing the design previews | each its own |
| [BigWigs packager](https://github.com/BigWigsMods/packager) v2.7.0 | building the zip of a release | none stated in the repository (checked 2026-12-27) |
| GitHub's own actions (`checkout`, `setup-python`, `upload-artifact`, `configure-pages`, `upload-pages-artifact`, `deploy-pages`) | the workflows | MIT |

The packager and the actions are pinned to a commit in [`.github/workflows/`](../.github/workflows).
