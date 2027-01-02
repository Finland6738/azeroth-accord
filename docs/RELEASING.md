# Releasing

**At a glance:** push a tag `vX.Y.Z` → the workflow checks what the package will contain → it builds the zip and checks the
zip itself → it publishes the GitHub Release with the text of the changelog. The tests are run by hand before the tag.

- [The versions](#the-versions): every tag, when it was made and which check in the game it still needs
- [What a tag does](#what-a-tag-does), step by step
- [Try it without publishing anything](#try-it-without-publishing-anything)
- [Setting up CurseForge (once)](#setting-up-curseforge-once)
- [Releasing a version](#releasing-a-version), the steps for the maintainer

> Adapted from Azeroth Guild Finder (docs/RELEASING.md), same owner, GPL-3.0 ([ADR 0018](adr/0018-reuse-azeroth-guild-finder-foundations.md)).

**The first release is `v0.8.0`** (2026-11-25). By the owner's decision it was published before any in-game check, so `v0.1.0` to `v0.7.0` are not tagged: `v0.8.0` covers M1 to M8, its checks stay open and what they find is fixed in `v0.8.<F>` releases. **From M9 on, `v0.<N>.0` is released after each completed milestone** (its last step, the checklist, is on `main`). No tag existed before `v0.8.0`; the first run of the workflow below was the dry run of *Try it without publishing anything*, made while preparing it. Development steps create no tags.

How a version of Azeroth Accord is built and published. The workflow is [release.yml](../.github/workflows/release.yml); the decisions are in [ADR 0011](adr/0011-embedded-ace3-savedvariables-and-schema-versions.md). The repository owner decides on tags (the milestone tags `v0.<N>.0` have standing approval; anything else, such as a fix tag or a pre-release, is asked first) and only the owner adds secrets.

## The versions

| Tag | When | The in-game check (open checks are listed, they did not come before `v0.8.0`) |
|---|---|---|
| `v0.1.0` | end of M1 (not tagged: part of `v0.8.0`), for the owner's guild | [M1](checklists/M1.md) |
| `v0.2.0` | end of M2 (not tagged: part of `v0.8.0`) | [M2](checklists/M2.md) |
| `v0.3.0` | end of M3 (not tagged: part of `v0.8.0`) | [M3](checklists/M3.md) |
| `v0.4.0` | end of M4 (not tagged: part of `v0.8.0`) | [M4](checklists/M4.md) |
| `v0.5.0` | end of M5 (not tagged: part of `v0.8.0`) | [M5](checklists/M5.md) |
| `v0.6.0` | end of M6 (not tagged: part of `v0.8.0`) | [the release check](checklists/release.md) |
| `v0.7.0` | end of M7 (not tagged: part of `v0.8.0`) | [M7](checklists/M7.md) |
| `v0.8.0` | end of M8: **the first release**, tagged before the checks (2026-11-25) | [M8](checklists/M8.md), and the earlier ones |
| `v0.9.0` … `v0.18.0` | end of M9 … M18 ([the plan](roadmap/README.md)) | the milestone's own checklist, written in its last step |
| `v0.19.0` … `v0.23.0` | end of M19 … M23 | the milestone's own checklist |
| `v0.24.0` | end of M24: **a pre-release** published on 2026-12-06, **before** its check and together with the fixes for the 2 fps freeze (owner, 2026-12-04); never folded into `v1.0.0` | [M24](checklists/M24.md), open |
| `v0.24.1` | the first fix release of M24 (2026-12-06): the roster, the Action Center and the login summary were read too often after login; a pre-release like `v0.24.0` | [M24](checklists/M24.md), open |
| `v0.<N>.<F>` | the F-th fix release of milestone N (`v0.6.1`, `v0.6.2`, …) | the checks the fix touches |
| `v0.25.0` | end of M25 (2026-12-09): sync v2, protocol v2 with no v1 compatibility; **the whole guild must update together** (owner, 2026-12-07). Tagged before its in-game check, like the milestones before it | [M25](checklists/M25.md), open (the measured session of SPEC-28 §11 is the owner's) |
| `v0.25.1` | the first fix release of M25 (2026-12-09): a newcomer in a guild of more than 200 authors now gets an offline member's data; the officer channel measured and left as it is; documentation in English only. Same protocol as `v0.25.0`. CurseForge upload skipped (no API key): the owner pastes [the changelog](releases/curseforge-v0.25.1.md) by hand | [M25](checklists/M25.md), still open |
| `v0.25.2` | the second fix release of M25 (2026-12-10): fixes of sync v2 (#666 to #673) and of the poll ballots. Same protocol as `v0.25.0`. CurseForge upload skipped (no API key): the owner pastes [the changelog](releases/curseforge-v0.25.2.md) by hand | [M25](checklists/M25.md), still open |
| `v0.25.3` | the third fix release of M25 (2026-12-12): a guild key lost for a moment, the roster, the officers' observers and the Action Center read in slices (#683 to #686). Same protocol as `v0.25.0`. CurseForge upload skipped (no API key): the owner pastes [the changelog](releases/curseforge-v0.25.3.md) by hand | [M25](checklists/M25.md), still open |
| `v0.26.0` | **tagged, never published**: the tag was pushed before reading that the tests of `main` were red, and the release workflow was stopped (2026-12-13). Its changes are in `v0.27.0`. End of M26: the rules, the measures and the signatures of the new sync engine, **off**; the salts of the likes and the profession window corrected. Same protocol as `v0.25.0`. Tagged before its measures (M26.6): the owner does every in-game check at the end. | [M26](checklists/M26.md), open |
| `v0.27.0` | end of M27 (2026-12-13): the data part of the new sync engine, **off**, and everything of `v0.26.0`. Same protocol as `v0.25.0`. Nothing checked in the real client. CurseForge upload skipped (no API key): the owner pastes [the changelog](releases/curseforge-v0.27.0.md) by hand | none of its own |
| `v0.28.0` | end of M28 (2026-12-14): the guild, the keys and the rights of the new sync engine, **off**; nothing changes for a player. Same protocol as `v0.25.0`. Nothing checked in the real client. CurseForge upload skipped (no API key): the owner pastes [the changelog](releases/curseforge-v0.28.0.md) by hand | the evening of [M28.1](roadmap/M28-engine-guild-keys.md), possible only once `/accord debug` shows the new engine (M30.5) |
| `v0.29.0` | end of M29 (2026-12-14): discovery and transfer of the new sync engine, **off**; nothing changes for a player. Same protocol as `v0.25.0`. One traffic run of fifteen is over the limit (513 B/min against 500), accepted by the owner for this version ([SPEC-29 §9.5](specs/SPEC-29-sync-engine.md#95-traffic)). Nothing checked in the real client. CurseForge upload skipped (no API key): the owner pastes [the changelog](releases/curseforge-v0.29.0.md) by hand | none of its own |
| `v0.30.0` | end of M30 (2026-12-16): the addon runs on the new sync engine, which is **off**; visible: the *Addon* column of the Roster. Same protocol as `v0.25.0`. Two traffic limits of the engine are exceeded, accepted by the owner for this version ([annex C §5.2](specs/SPEC-29-m30-report.md)). Nothing checked in the real client. CurseForge upload skipped (no API key): the owner pastes [the changelog](releases/curseforge-v0.30.0.md) by hand | [M30](checklists/M30.md), open |
| `v1.0.0` | **published 2026-12-26** after the new sync engine replaced M25 (the change-over M31.4 and the removal of M25, M31.5; there is no `v0.31.0` and no `v0.32.0`: owner, final run of 2026-12-22): the new engine, the guild events, the shared blacklist, the account's collections, the menu at the side and the 25 languages ([ADR 0048](adr/0048-new-sync-engine-immutable-versions-lists-signed-by-each-writer.md)). **A coordinated update**: it talks on the new prefix `AzAccord3` and exchanges nothing with `v0.30.0` or older; the guild starts from zero. **Tagged before its in-game checks** (owner, 2026-12-22): the tag is set once the full tests of CI are green on the release commit, and nothing was run in the real client; the 16 new languages are first translations. CurseForge upload skipped (no API key): the owner pastes [the changelog](releases/curseforge-v1.0.0.md) by hand | [the release check](checklists/release.md), run again over everything by the owner **after** the tag, with [M31](checklists/M31.md), [M32](checklists/M32-guild-events.md), [M33](checklists/M33-shared-blacklist.md) and [M34](checklists/M34.md): open |
| `v1.0.1` | the first fix release of `v1.0.0` (2026-12-27): the account name stays out of error reports, the reputation data of who left the guild is deleted (#886), the player's own auction price in the Market (#844). Same sync as `v1.0.0`: the two work together. The Auction house page (M35) is in the package, switched off, and waits for `v1.1.0`. Tagged before any in-game check (owner, 2026-12-27); only the touched tests were run, by hand. CurseForge upload skipped (no API key): the owner pastes [the changelog](releases/curseforge-v1.0.1.md) by hand | [the prices in the Market](checklists/issue-844-market-price.md), with the open checks of `v1.0.0` |
| `v1.0.2` | the second fix release of `v1.0.0` (2026-12-27): one look for every menu, an error of the demo mode, and the structure of the code put in order ([M36](roadmap/M36-code-structure.md), nothing changes for the player). Same sync as `v1.0.0` and `v1.0.1`: they work together. The Auction house page stays switched off. Tagged before any in-game check (owner, 2026-12-27); only the touched tests were run, by hand. CurseForge upload skipped (no API key): the owner pastes [the changelog](releases/curseforge-v1.0.2.md) by hand | the evening of [M36](roadmap/M36-code-structure.md), with the open checks of `v1.0.0` and `v1.0.1` |
| `v1.0.3` | the third fix release of `v1.0.0` (2026-12-27): the time played together counts what a second player confirms, a bank deposit counts when two players or an officer saw it, and the pages say what waits ([M37](roadmap/M37-observers.md)). Same sync as `v1.0.0` to `v1.0.2`: they work together, but two versions can show different numbers. `BankLog.CONFIRM_FROM` is 2026-12-27. The Auction house page stays switched off. Tagged before any in-game check and before the counts were read on the data of the new engine (owner, 2026-12-27: release first, then test); only the touched tests were run, by hand. CurseForge upload skipped (no API key): the owner pastes [the changelog](releases/curseforge-v1.0.3.md) by hand | the *Real client* lines of [M37](roadmap/M37-observers.md) and the counts of `/accord debug` after some evenings, with the open checks of `v1.0.0` to `v1.0.2` |
| `v1.0.4` | the fourth fix release of `v1.0.0` (2026-12-28): the auction scan shows its progress with the page switched off, *What I share* draws its cards when one fails (#936), the list of guild events opens on all of them (#937), the Raid entry is hidden for now and the global search is removed (owner, 2026-12-27). Same sync as `v1.0.0` to `v1.0.3`: they work together. The Auction house page stays switched off. Tagged before any in-game check (owner, 2026-12-28); only the touched tests were run, by hand. CurseForge upload skipped (no API key): the owner pastes [the changelog](releases/curseforge-v1.0.4.md) by hand | the scan card, *What I share* and the list of events, with the open checks of `v1.0.0` to `v1.0.3` |

Every milestone is released as `v0.<milestone>.0`, and its fixes raise only the last number ([ADR 0020](adr/0020-one-version-per-milestone.md)). The checks are cumulative: the one of a later version repeats nothing of an earlier one, so run them in order, or all together on one build.

**No half-finished features.** Before each tag, whatever a later milestone left in the addon is hidden behind its switch in `AzerothAccord/Core/Features.lua` (off in the shipped code, checked by `Tests/test_features.lua`), and switched on when that milestone is complete. In `v0.8.0` the switch `raid` is off: the detection of raid and loot addons (M10.2) and the reading of FDCP (M11.7) wait for M10 and M11. A pre-release suffix (`-alpha`, `-beta`, `-rc`) makes the GitHub Release a pre-release.

## What a tag does

Pushing a tag `vMAJOR.MINOR.PATCH` (optionally `-alpha`, `-beta` or `-rc`, with `.N`: `v0.6.0`, `v0.6.1`, `v0.7.0-beta.1`) starts the workflow **Release**, which:

1. fetches the kit and the libraries (`tools/kit.py fetch`) and checks what the package will contain (`tools/check_package.py`);
2. builds the zip with the [BigWigs packager](https://github.com/BigWigsMods/packager): libraries from `.pkgmeta`, `## Version` filled in with the tag, `Tests/`, `docs/`, `tools/` and Markdown left out, `LICENSE` kept, development code switched off;
3. checks the zip itself against the sources (`tools/check_package.py --package`) and keeps it as a workflow artifact for 14 days;
4. creates the **GitHub Release** with that zip (a pre-release when the tag has `-alpha`, `-beta` or `-rc`); its body is the section of `CHANGELOG.md` for the version (`tools/release_notes.py`: the section of the exact tag, else of the base version, else *Unreleased*, with its links into the repository made absolute at the tag and cut at the 125,000 characters GitHub accepts);
5. uploads to **CurseForge**, only if both the `CF_API_KEY` secret and the project ID in the TOC are set (not for `-rc` tags). Otherwise it says "CurseForge skipped" and the run stays green.

Check the package locally at any time, with no secrets and, once `tools/kit.py fetch` has run, no network:

```bash
python -I -X utf8 tools/check_package.py --list
```

Both tools are azeroth-kit's with the rules only Accord has on top ([ADR 0067](adr/0067-the-kit-enters-fetched-not-loaded-and-not-shipped.md)). `python -I -X utf8 tools/kit.py build-package` makes a zip without the packager, to look at: it is not a release, and `tools/check_package.py --package` refuses it, because the kit leaves the `--@debug@` block of `Core/Config.lua` on, so that zip is a development build.

## Try it without publishing anything

1. **Dry run**: Actions → *Release* → *Run workflow* on `main`, leave `draft_tag` empty. It builds and checks the zip; download it from the run's artifacts and look inside. Nothing is published.
2. **Draft release**: run it again with `draft_tag` = `v0.0.1-alpha.1`. It creates a **draft** GitHub Release with the zip; only you can see drafts. Open it, then delete the draft. No tag is pushed and CurseForge is not touched.
3. **Test tag** (this makes a real, public pre-release; delete the release and the tag afterwards):

   ```bash
   git tag -a v0.0.1-alpha.1 -m "Test tag for the release workflow"
   git push origin v0.0.1-alpha.1
   ```

   Afterwards: `gh release delete v0.0.1-alpha.1 --cleanup-tag --yes`.

## Setting up CurseForge (once)

CurseForge is **optional and off** ([SPEC-09 §4](specs/SPEC-09-quality-release.md#4-release)): whether Azeroth Accord goes there at all, and under which project, is an open decision of the owner ([SPEC-10 Q9](specs/SPEC-10-risks-open-questions.md)). Nothing is set up for it: the TOC has the project line commented out and the repository has no `CF_API_KEY` secret, so a tag publishes on GitHub only and the workflow says *CurseForge skipped*. To switch it on once decided:

1. Create a project on [CurseForge](https://www.curseforge.com/wow/addons) for World of Warcraft addons: name *Azeroth Accord*, licence GPL-3.0, the description pasted from [curseforge.md](curseforge.md), which has the unofficial notice and the privacy summary. Make sure the project's game versions include **WoW Forever**.
2. Copy the **Project ID** (a number, on the project's *About* panel) into the TOC: in `AzerothAccord/AzerothAccord.toc` replace the commented line `# ## X-Curse-Project-ID: 0` with `## X-Curse-Project-ID: 12345` (your number, two `#` signs, no space in front). Ship that in a normal pull request.
3. Create an API token at <https://www.curseforge.com/account/api-tokens>.
4. Add it in the GitHub repository: **Settings → Secrets and variables → Actions → New repository secret**, name `CF_API_KEY`, value the token. Do this yourself; never paste the token in an issue, a pull request or a chat.
5. Upload by hand the images of [`docs/curseforge/`](curseforge/README.md), each with its title and its caption (the index says where each one goes). They are design previews: keep the sentence that says so. After a change of the interface make them again (`make_mockups.py`, `make_animation.py`, `make_curseforge.py` in `tools/`) and replace those that changed.
6. Push a `-beta` tag (a pre-release) before the first real version, and look at the CurseForge file: its game version and release type (*Beta*).

Until steps 2 and 4 are both done, tags only publish on GitHub.

## Releasing a version

1. Everything merged on `main` (no workflow runs the tests since 2026-12-26, [ADR 0014](adr/0014-automatic-rules-ci-docs-rule-wiki-sync.md): the changelog or the pull request says which tests were run by hand), the unfinished features of later milestones hidden. The in-game checklist of the version ([`docs/checklists/`](checklists/release.md)) is run when the owner can; when it was not run before the tag, the changelog section says so.
2. In a normal pull request: promote the changelog with `python -I -X utf8 tools/release_notes.py --promote 0.6.0` (*Unreleased* becomes `## [0.6.0] - <date>` and a new empty *Unreleased* goes on top), and update the status of the README and the wiki. Check what the release will say: `python -I -X utf8 tools/release_notes.py v0.6.0`. A text over the 125,000 characters GitHub accepts is cut, with a link to the changelog (the run of `v1.0.0` failed on it, before that). In the same pull request add the release to the news (`AzerothAccord/Data/ReleaseNews.lua`: a new first entry `{ version = "0.6.0", items = { ... } }` with one to five pieces, a title of at most 34 characters and a line of at most 100 in English, as locale keys `RN_V060_<ID>_T` and `RN_V060_<ID>` written in **all 25 tables**; the entry of the release before stays, the oldest of four goes: three releases are kept). The window that opens once after the update and the Info page show them. A release with nothing to tell a player has an entry with no pieces (`items = {}`): then no window opens. `tools/release_notes.py --promote` stops without the entry, `tools/check_docs.py` fails when the newest released section of the changelog has none, and `Tests/test_release_news.lua` checks the shape and the 25 tables. The news are written for a player, in the words of the pages as each language's table already calls them (see [SPEC-04 §11.2](specs/SPEC-04-ui-guild-tab-shell.md#112-where-the-texts-live-and-how-many-q307)).
3. Tag the merge commit and push the tag. (A plain tag such as `v0.24.0` is published as a normal release: to publish it as a pre-release, mark it afterwards with `gh release edit v0.24.0 --prerelease`, or use a `-beta` tag.) **Check your git identity first**: an annotated tag records the tagger's name and email, and this repository's rule is the GitHub noreply address ([CLAUDE.md](../CLAUDE.md), Privacy). `git config user.email` must print an `@users.noreply.github.com` address; then:

   ```bash
   git tag -a v0.6.0 -m "Azeroth Accord 0.6.0"
   git push origin v0.6.0
   ```

   **A release that breaks the sync protocol** (as `v0.25.0` did: a new addon prefix, `Codec.PROTO` raised) is a **coordinated update**: the old and the new version exchange nothing. Its changelog section starts with a bold *the whole guild must update together*, its news (the first piece of its entry in `Data/ReleaseNews.lua`) say it first, and the code keeps the two notices of SPEC-28 §9: the header-only signal on the old prefix, which an older client answers with its notice of a newer protocol (SYN-34), and the officers' list of the members still on the old version (SYN-62). Check them on two clients, one per version, before the tag when possible.

4. Watch the run in the Actions tab, then open the GitHub Release (and CurseForge) and download the zip once: the folder must be `AzerothAccord/` with the TOC inside.
5. Wrong release? Delete the GitHub Release and the tag (`gh release delete vX --cleanup-tag --yes`), remove the file on CurseForge, fix, and tag again with a new patch number; do not reuse a tag that was public.
