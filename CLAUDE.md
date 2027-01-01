# Instructions for development sessions

The owner speaks Italian: talk to them in Italian. Code, commits, pull requests, issues, README and ADRs are in English; the wiki in `docs/wiki/` is **English only** (no `-it` pages since 2026-12-01; `tools/check_docs.py` fails on one); the addon interface is in nine languages (M23): English, Italian, French, German, Spanish, Portuguese (Brazil), Russian, Korean and Simplified Chinese, and **every step writes its new keys in all nine locale tables** (`AzerothAccord/Locale/`; `Tests/test_locales.lua` checks that every table has exactly the English keys, with the same placeholders, and that a table which is registered is complete or not offered). **Target, from the end of M34 (issue #665, [M34](docs/roadmap/M34-25-languages.md), [ADR 0054](docs/adr/0054-twenty-five-interface-languages-all-tables-complete.md)): 25 languages, and every step writes its new keys in all 25 tables** (the nine, `zhTW`, `ukUA`, `elGR`, `viVN`, `idID`, `jaJP`, `plPL`, `csCZ`, `roRO`, `huHU`, `trTR`, `nlNL`, `svSE`, `daDK`, `nbNO`, `fiFI`). **Until M34.18 ships the rule is still the nine**; a table of the 16 that already exists in `Locale/` is kept up to date by the same step. The M34 steps are one language per session with the brief in the M34 file; the specification in `docs/specs/` is in English too, like all repository documentation ([ADR 0047](docs/adr/0047-documentation-in-english-only.md)).

## Where things are

- Specification: `docs/specs/` (SPEC-00…SPEC-10). Decisions: `docs/adr/` (index in `docs/adr/README.md`). User manual: `docs/wiki/`. Plan: `ROADMAP.md` and the milestone files in `docs/roadmap/` (take the next unticked step, tick it in the same PR).
- Icons: `docs/specs/ui-icons.md` is the rule (one name, one icon). Read it before you pick an icon; add or change an icon there in the same PR (`Tests/test_icon_rules.lua` checks it).
- WoW Forever API dump: `../WoW-Addons/docs/api.json` (consult only, never copy, [ADR 0002](docs/adr/0002-wow-forever-target-and-api-dump.md)).
- The common kit: `azeroth-kit` is fetched by `tools/kit.py fetch`, not loaded and not shipped ([ADR 0067](docs/adr/0067-the-kit-enters-fetched-not-loaded-and-not-shipped.md)). `tools/kit.py` is never edited here. What the kit has is not written again in Accord, and the refactor ([M43](docs/roadmap/M43-the-kit.md)) starts only when the owner opens it.
- Sibling project to copy foundations from: `../azeroth-guild-finder` (same owner, GPL-3.0, [ADR 0018](docs/adr/0018-reuse-azeroth-guild-finder-foundations.md)).

## Git automation (authorized by the owner, ADR 0012)

For every milestone step or fix:

1. Branch from an up-to-date `main`: `step/m<N>-<k>-<name>` (or `fix/…`, `docs/…`, `chore/…`). Never commit to `main`.
2. Do the work. In the same branch update `CHANGELOG.md`, the affected specs/ADRs (and the ADR index), `README.md` when features or status change, and `docs/wiki/` for anything user-visible.
3. Run `python -I -X utf8 tools/check_docs.py` and the test files you touched (`python -X utf8 Tests/run_tests.py <filter>`). **The whole suite and the long tests are optional and only the owner decides to run them** (2026-12-31, ADR 0012 point 12): never start them on your own. When the step is finished, ask the owner once whether they want the whole suite run, and say that it takes hours. The question holds nothing up: ship without waiting for the answer, and no answer means no.
4. Write the pull request body (what and why, what was **not** verified in the real client, which tests ran, and that the whole suite did not run) and ship **without asking**:
   `python -I -X utf8 tools/ship_step.py --title "M<N>: <summary>" --body-file <file> --commit "<message>"`
   It squashes the step into one noreply commit, pushes, opens the PR and fast-forwards `main`; it does not run the whole suite. Add `--full-tests` only when the owner has already said yes. If it stops, leave the PR open and report why.
5. The wiki is published by the `Wiki sync` workflow after the merge: never edit the wiki on GitHub.

Do not decide alone what belongs to the owner (licence, names, scope, deleting their data): ask, or open an issue with the options. Open questions are listed in `docs/specs/SPEC-10-risks-open-questions.md`.

## Privacy

No personal data in the repository: no real names, emails (only GitHub noreply addresses), or personal paths (use `<WoW folder>` and similar). `tools/check_docs.py` fails on them. This includes git authorship: this repository's git identity is the noreply address, and `ship_step.py` authors and commits every step with it; never merge from the GitHub web UI or with `gh pr merge` (GitHub would author the commit with the personal email). `prompt.txt` holds the owner's notes and is git-ignored.
