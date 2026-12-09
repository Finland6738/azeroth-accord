# 0041. Custom guild logo: a web converter on the project's Pages, a code of pixel colours, its own set and an on-demand transfer

- Status: Accepted
- Date: 2026-12-02 (issue #401; the owner's design of 2026-12-02)
- Amended: 2026-12-02 (the converter moved to the author's site, point 1; the code became scalable, point 2)
- Extends: [ADR 0035](0035-public-guild-profile-only-on-request-only-by-whisper.md) (one more thing leaves the guild, on request)

## Context

The owner wants the Guild Master and the officers to put **their own image** in the guild emblem's shield (the Guild
Finder metal shield of the guild page, [SPEC-25 §3.5](../specs/SPEC-25-guild-discovery.md#35-the-crest)). The first idea of
#401, a catalogue of logos shipped with the addon, was only an example (the NEBULA logo) and was replaced by the owner on
2026-12-02.

A WoW addon cannot read a file, open an image or decode one, and it cannot send a file. The data has to be made outside
the game and pasted in as text. It must then travel inside the guild like the profile and to players outside the guild
with the public profile, without breaking the profile record's size (2560 B, SPEC-10 Q158), the older clients that refuse
an unknown field of `gprofile` (Q230), or the traffic budget and the whisper rules of discovery (Q145).

## Decision

1. **A static web converter**, published from the folder `site/` by a GitHub Actions Pages workflow (`.github/workflows/pages.yml`,
   build type "workflow"), never from `docs/`, so the specifications are not published as a site. Plain HTML and
   JavaScript, no external script or font, no analytics, no cookie, no network request (a Content-Security-Policy
   forbids them): the image stays in the browser and the page works offline once loaded. Only the English wiki links to
   it; **the addon has no link** (it says "see the wiki"). The owner approved publishing this page on 2026-12-02.

   *Amended the same day:* at the owner's request the converter is now the tool *WoW guild logo* of the author's own
   site (repository `Finland6738.github.io`, `https://finland6738.github.io/en/tools/wow-guild-logo/`, specification
   `docs/specs/wow-guild-logo.md` there), with the site's design and its nine languages. The image still never leaves
   the browser and the tool sends nothing; the site has no analytics today, and any it adds would be the site's own
   choice. `site/` here keeps only redirects from the old address, still published by the `Pages` workflow.
2. **The code is only pixel colours**, in a **scalable** grid (amended the same day: the owner saw the first 48 × 56
   grid and asked for "scalable, with the most possible"): square cells over the shield, a width of 16 to 192 cells
   written in the code (at most 192 × 259), up to 255 colours, the cells outside the shield empty, run-length encoded,
   with a version (2) and an Adler-32, compressed with zlib and written in Base64 after the prefix `ACL2:`, at most
   15000 characters, so the code always fits one Accord message (16384 bytes) and travels **alone**, apart from the rest
   of the sync. The algorithm is the same in the site's tool (`src/scripts/guild-logo.ts`, checked by its
   `npm run logo:check`) and in this repository's reference encoder (`tools/logo_code.py`), whose codes the Lua tests
   decode. The code has no texture limit: Accord draws at most one cell per physical pixel of the shield and at most
   3000 one-colour textures, making the grid coarser beyond that. Accord validates a code strictly and draws it with
   pooled one-colour textures snapped to the pixels; anything invalid draws the normal emblem. The first format
   (`ACL1:`, 48 × 56, 32 colours) was never in a release and is not read.
3. **Its own set inside the guild**: `glogo`, one record, written and passed on only by officers (NET-12, as
   `gprofile`), with a summary kind of its own (`lo`, sparse); never inside `gprofile` and never `"extra"`.
4. **Outside the guild, on demand**: the `data` and `same` answers carry only the logo's fingerprint; the asker that does
   not hold that logo asks for it (`lask`), and the member answers `logo` only to a sender it has just answered, once per
   sender every 10 minutes and at most 20 an hour. The asker checks the code again before keeping it with its copy of
   the guild.
5. **The viewer decides**: a setting for every player, *Show custom guild logos*, on by default; off shows the normal
   emblem everywhere and asks no guild for its logo.

## Consequences

- A guild gets its own look without the project adding images to the addon, and without anything in the addon that
  opens a file or a link.
- The logo costs nothing to a guild without one (sparse summary, no `lg`), about 1 to 4 KB on the guild channel when an
  officer saves a logo, and as much again per outsider who discovers the guild (measured in
  `Tests/test_guild_logo.lua`). The longest code, 15000 characters, is one message of about 11 KB (about 44 pieces),
  once per asker every 10 minutes.
- A logo is drawn with up to 3000 textures on the guild page and a few hundred in a list row. How that performs in the
  real client is not verified yet (SPEC-25 §14).
- Accord cannot judge what an image shows: the page asks to use only images one has the right to use, and every viewer
  can switch logos off (SPEC-10 Q259).
- Older clients (up to 0.23) ignore the set, the fingerprint and the request, and keep showing the normal emblem (Q257).
- The project has a GitHub Pages site that only redirects to the converter; anything published there goes through
  `site/` and the same privacy rules as the repository (`tools/check_docs.py`). The converter itself follows the author's
  site; a change of the code format starts here (`tools/logo_code.py`, new fixtures) and is then copied there.
