# 0067. The kit enters in two rounds: first fetched, not loaded and not shipped

- Status: Accepted (the owner's yes of 2027-01-01 to the kit in every addon, and to a plan of the refactor without starting it; that the game does not load the kit in the first round is the kit's proposal, without an objection). Applies [ADR 0057](0057-shared-code-comes-from-azeroth-lib-and-the-kit.md); amends the fetcher of [ADR 0011](0011-embedded-ace3-savedvariables-and-schema-versions.md)
- Date: 2027-01-01

## Context

[`azeroth-kit`](https://github.com/Finland6738/azeroth-kit), the common interface and tools of the owner's addons, has its first version, `v1.0.0`. It enters every addon in two rounds ([its plan](https://github.com/Finland6738/azeroth-kit/blob/v1.0.0/docs/roadmap/K4-addons.md)). Three facts decide how:

- Loaded and not used, its core would take about 1,200 KB of memory in the game.
- The files of it that ship are about 13 MB (fonts, icons, shapes), useless to a player while nothing loads them.
- `tools/fetch_libs.py` and the kit's `tools/kit.py fetch` both download what `.pkgmeta` lists, and each writes its own mark in the folder. The first would delete what the second put there, and `kit.py check` would then fail.

## Decision

1. **Round 1, now (M43.1).** The kit is an external of `.pkgmeta` at a tag, in `AzerothAccord/Libs/AzerothKit`, with its `tools/kit.py` (an exact copy, never edited) and a `kit.toml`. The TOC and `embeds.xml` do not name it. Nothing changes in the game.
2. **One fetcher, `tools/kit.py fetch`.** `tools/fetch_libs.py` stays as a thin door: the old command, which hands the download to `kit.py`, and the list of the externals in the shape our checks read, also parsed by `kit.py`.
3. **It stays out of the package** with one entry in `ignore:` of `.pkgmeta`, `AzerothAccord/Libs/AzerothKit`, with no slash and no comment at its end. `kit.toml`, at the root, has an entry of its own. `tools/check_package.py` (`KIT_HELD`) fails if the kit would ship or if the game would load it. `tools/install_addon.py` leaves out the same files.
4. **`kit.py check` is a local check** of `tools/ship_step.py`: one tag everywhere, the copy untouched, `tools/kit.py` the one of the kit, no local kit in use. `kit.py fetch` runs just before it, for a working copy that has no libraries yet.
5. **The check reads `ignore:` as the packager does.** A comment at the end of a line is part of the value, so such an entry leaves nothing out. `assets` was written so, and the files of that folder (4 in `v1.0.4`, about 0.7 MB; 5 today, 1.2 MB) would be in the package; no published one was opened to see it. The comment is now on a line of its own, and the check fails if `assets` would ship.
6. **Round 2 is a plan, not a start:** [M43](../roadmap/M43-the-kit.md), which the owner opens. The step that loads the kit removes the `ignore` entry and `KIT_HELD` with its uses. From now on every new tag of the kit is taken, with `tools/kit.py raise <tag>`.

## Alternatives considered

- **Load the kit at once.** 1,200 KB for every player and nothing to see.
- **Ship it without loading it.** A larger download for nothing, or no release until round 2.
- **Delete `tools/fetch_libs.py`.** The test runner and many checklists name it: they would all change for a command that means the same.
- **Keep both fetchers and teach ours the new mark.** Two programs that must agree on a file, for ever.
- **Do not list the kit in `.pkgmeta`.** Then the tag would be written somewhere else, and `kit.py` reads it only there.

## Consequences

- The next package has no `assets` folder; nothing else in it changes. This was read with `tools/check_package.py`, not with the real packager. Threatwarden did that trial for the same entries (its ADR 0044).
- The packager still downloads the kit to build a release, and may leave an empty folder `Libs/AzerothKit` behind, as it did there.
- The tools need Python 3.11 or later, as the kit does.
- The first fetch after this change downloads the libraries again, once: the old marks are recognised and replaced.
- A working copy takes about 28 MB more on the disk of the developer.

## Implementation note: the first four tools (M43.2, 2027-01-02)

- `check-pr-docs` and `sync-wiki` take the place of our two files. The workflows call them through `tools/kit.py`, after a `fetch`.
- `tools/check_docs.py` and `tools/install_addon.py` keep their names and become small files over the kit's tools: run alone, the kit's `check-docs` refuses the links between our wiki pages and one licence of a font, and its `install-addon` copies the kit into the game although `ignore:` names it.
- Where the kit is stricter, its answer is taken: broken `#headings`, UTF-8, doubled backslashes in a personal path, emails in other files beside the fonts, and noreply addresses on every commit and tag of the clone.
- The kit's rule on documents takes a Markdown file of a shipped folder for a document. `check_docs.py` refuses such a file, and an `AzerothAccord_*` folder that `kit.toml` does not list.

## Implementation note: the last two tools (M43.2, 2027-01-02)

- `tools/check_package.py` and `tools/release_notes.py` keep their names and become small files over the kit's tools, as the two above.
- The kit's check wants every external in the package, so `kit.toml` has one exception, `[allow.package]` for the kit. `KIT_HELD` now only fails when the kit would ship; a `.toc` or XML file that loads it while it is held fails in the kit's check, as a file that is not there. M43.5 removes the exception, `KIT_HELD` and the `ignore` entry together.
- Ours on top: the held kit, `assets`, the GPL text, the list of media, the TOC version against the tag, the project ID, the modules of `azeroth-lib`, no development file of it in a made package, Lua files that nothing loads, development code, and the news of a release.
- Where the kit is stricter, its answer is taken: a comment at the end of any line of `.pkgmeta`, every file of the libraries and their licences, and a made package compared with the sources. The release notes get absolute links and are cut at the size GitHub accepts.
- A made package is checked with `--package` (it was `--zip`), and the release workflow fetches before the first check.
