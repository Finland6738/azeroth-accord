# Contributing to Azeroth Accord

Thank you for your interest! This guide explains how to report problems, propose ideas and change the project.

**In short:** work on a branch from an up-to-date `main`; keep one topic for each pull
request; change the code, its tests, the changelog and the manual together; run `check_docs.py` and the tests of what you
touched; say what you did not verify, above all in the real game; never add personal data or files of the game client. Be
kind: the [Code of Conduct](CODE_OF_CONDUCT.md) applies everywhere in the project.

## Language

Issues, pull requests, commit messages and public documentation are in **English**. The specification in `docs/specs/` is in English too ([ADR 0047](docs/adr/0047-documentation-in-english-only.md)).

## Contents

1. [Before you start](#1-before-you-start)
2. [Reporting a problem or proposing an idea](#2-reporting-a-problem-or-proposing-an-idea)
3. [Changing the code](#3-changing-the-code)
4. [Checks and tests](#4-checks-and-tests)
5. [Git, issues and pull requests](#5-git-issues-and-pull-requests)
6. [What is not accepted](#6-what-is-not-accepted)
7. [Licensing of contributions](#licensing-of-contributions)

## 1. Before you start

- Read the [specification](docs/specs/README.md) and the [ADRs](docs/adr/README.md): they explain what the addon does and why.
- The addon targets **WoW Forever, Interface 16001**. Check every API in the Forever API dump ([ADR 0002](docs/adr/0002-wow-forever-target-and-api-dump.md)) and guard it with the Compat layer.

## 2. Reporting a problem or proposing an idea

- **Bugs**: open an issue with the *Bug report* form.
- **Ideas and questions**: start a topic in the [Feedback discussions](https://github.com/Finland6738/azeroth-accord/discussions/categories/feedback); a concrete request can become a *Feature request* issue.
- **Checks in the real client**: use the *In-game test report* form.
- **Privacy**: never paste other players' names, whispers, account names, BattleTags, Discord names or folder paths from your PC.

## 3. Changing the code

- Modules are isolated and talk through the internal event bus ([SPEC-01 §3](docs/specs/SPEC-01-platform-architecture.md#3-modules)).
- Game API calls go through `Core/Compat.lua`. No test enforces it yet, so reviews look for it.
- Every visible string goes through AceLocale (`L["KEY"]`) and exists in all 25 tables of `AzerothAccord/Locale/`, with the same placeholders ([ADR 0054](docs/adr/0054-twenty-five-interface-languages-all-tables-complete.md), checked by `Tests/test_locales.lua`).
- Saved data changes need a schema migration ([ADR 0011](docs/adr/0011-embedded-ace3-savedvariables-and-schema-versions.md)).
- Network records follow the trust rules ([ADR 0005](docs/adr/0005-trust-first-hand-records-and-officer-relays.md)): never accept another author's record without the relay or authority check.
- The addon lives in `AzerothAccord/` (Lua 5.1 only, from M1.1). Libraries are never committed: they are pinned in `.pkgmeta`, and `tools/kit.py fetch` downloads them (Python 3.11 or later). `azeroth-kit` comes the same way; the game does not load it yet ([ADR 0067](docs/adr/0067-the-kit-enters-fetched-not-loaded-and-not-shipped.md)). `tools/kit.py` is an exact copy of the kit's and is never edited here.

## 4. Checks and tests

```
python -I -X utf8 tools/kit.py fetch         # once: the libraries and azeroth-kit, which the checks and the tests use
python -I -X utf8 tools/check_docs.py
python -m pip install lupa==2.8            # once, from M1.2
python -X utf8 Tests/run_tests.py test_roster   # the tests whose name contains the text
python -X utf8 Tests/run_tests.py          # all offline tests: hours, optional, never needed for one change
```

`check_docs.py` runs the check of `azeroth-kit` (relative links and their headings, the ADR index, personal data, LF line endings, UTF-8, and that every commit and tag of your clone has a GitHub noreply address), then Accord's own rules: the wiki sidebar and links, English only, no Markdown in the addon folder, the addon TOC, the package contents and the news of the releases. The package check (`tools/check_package.py`) and the release notes (`tools/release_notes.py`) are the kit's with Accord's rules on top. The offline tests run Lua 5.1 through lupa on a mock client ([ADR 0016](docs/adr/0016-offline-tests-with-lupa-and-a-mock-client.md)): `Tests/run_tests.py` loads the real libraries (it downloads them when they are missing) and the addon in TOC order, then every `Tests/test_*.lua`, each test on a freshly booted client. `python -X utf8 Tests/run_tests.py <text>` runs only the tests whose name contains the text, `-v` adds tracebacks. The mock client is in `Tests/mock/` (one area per file, each citing the API dump entries it imitates); `Mock.Reload()` simulates `/reload` by writing out and reading back the SavedVariables.

## 5. Git, issues and pull requests

- One branch per step or fix from an up-to-date `main`: `step/m<N>-<k>-<name>`, `fix/<name>`, `docs/<name>`, `chore/<name>`.
- Small commits with clear messages in English.
- Every pull request updates **in the same PR**: `CHANGELOG.md` ("Unreleased"), the affected docs (specs, ADRs and the ADR index, the README) and **the wiki pages in `docs/wiki/` for any user-visible change**. The *Docs rule* check enforces it for changes to the addon ([ADR 0014](docs/adr/0014-automatic-rules-ci-docs-rule-wiki-sync.md)).
- The wiki is **never edited on GitHub**: it is published from `docs/wiki/` after every merge ([ADR 0013](docs/adr/0013-github-wiki-generated-from-docs-wiki.md)).
- No GitHub workflow runs the addon tests (since 2026-12-26, [ADR 0014](docs/adr/0014-automatic-rules-ci-docs-rule-wiki-sync.md)): run the tests of what you changed on your computer and write in the pull request which ones.
- A pull request reaches `main` as one squashed commit when `Docs rule` is green; the maintainer squashes external contributions the same way, keeping the contributor as co-author.
- The maintainer's steps are shipped with `tools/ship_step.py` ([ADR 0012](docs/adr/0012-git-flow-and-automated-shipping.md)).
- A pull request that fixes an issue says `Closes #N`.

## 6. What is not accepted

- Code that sends anything outside the game or outside the guild, telemetry or external services.
- Files copied from the game client or from other games.
- Showing who gave a like ([ADR 0007](docs/adr/0007-likes-one-per-account-irreversible-anonymous.md)).
- Personal data in the repository.

## Licensing of contributions

By submitting a contribution you agree that it is released under the project's licence, the [GNU GPL v3.0](LICENSE), and you certify that you have the right to submit it (Developer Certificate of Origin: sign off your commits with `git commit -s`).
