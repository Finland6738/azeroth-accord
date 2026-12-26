# 0014. Automatic rules: CI, a docs rule and the wiki sync

- Status: Accepted
- Date: 2026-11-18 (same approach as Azeroth Guild Finder, ADR 0015 there)

## Context

Automated merges ([ADR 0012](0012-git-flow-and-automated-shipping.md)) are only safe if the rules are enforced by machines.

## Decision

1. **CI** (`ci.yml`, job `Tests`): documentation checks (`tools/check_docs.py`: relative links, wiki sidebar and links, ADR index, privacy scan for emails and personal paths, LF endings, the docs rule's own cases) and, from milestone M1, the package check and the offline addon tests. From M18.6 (2026-11-30) the addon tests run in eight parts side by side (`Addon tests (part K of 8)`, `Tests/run_tests.py --shard K/8`, at most 45 minutes each), because the whole suite in one job outgrew its 20 minutes and four parts were not enough. From 2026-12-10 the files are shared out by their run time on CI (`Tests/shard_weights.json`, longest first to the lightest part) instead of one by one in name order, because one part ran past its 45 minutes. `Tests` waits for them and is green only when every part is, so it stays the one required check.
2. **Docs rule** (`docs-check.yml`, job `Docs rule`): a pull request that changes `AzerothAccord/` must also change `CHANGELOG.md` and a documentation file, unless it has the label `no-docs-needed`.
3. **Wiki sync** (`wiki-sync.yml`) as in [ADR 0013](0013-github-wiki-generated-from-docs-wiki.md).
4. **DCO** (`dco.yml`): an advisory warning for external commits without a sign-off.
5. **Branch protection on `main`**: `Tests` and `Docs rule` required as status checks (a fast-forward push of a commit whose checks passed satisfies them); no "require a pull request" rule and no required reviews, because shipping fast-forwards `main` ([ADR 0012](0012-git-flow-and-automated-shipping.md)); no force pushes; no deletion. The owner turns it on in the repository settings.
6. Actions are pinned to a commit and declare the least permissions they need.

## Amendment (owner, 2026-12-26): no tests in the workflows

The owner decided that the tests are no longer run by GitHub workflows. This replaces points 1 and 5 where they differ.

- `ci.yml` (jobs `Addon tests` and `Tests`) and `long-tests.yml` (on pull requests, every Monday, on request) are **removed**: nothing runs the addon tests on a push, on a pull request or on a timer.
- What `Tests` checked besides the addon tests is not lost: `tools/check_docs.py` runs the documentation, TOC and package checks, and `tools/ship_step.py` runs it before every push. The release workflow still checks the package.
- The tests stay in `Tests/` and are run by hand: each step runs the files it touches. `--shard K/N` and `--long` still work on a computer.
- `Docs rule`, the DCO warning, `Wiki sync`, `Pages` and `Release` stay: none of them runs a test.
- The rule of the repository that protects `main` may still name `Tests` as a required check. That check never reports any more; administrators pass over it, and only the owner changes the rule in the repository settings.
- Negative: a failure in a file that a step did not run is not seen by anybody until somebody runs that file, and a difference between Windows and Linux is not seen at all.

## Consequences

- Positive: no merge with failing checks; docs and wiki travel with the code.
- Negative: a pull request that touches the addon needs a changelog entry and a doc (or the label).
