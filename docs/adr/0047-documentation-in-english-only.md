# 0047. Repository documentation in English only (amends 0015)

- Status: Accepted
- Date: 2026-12-09
- Amends: [ADR 0015](0015-interface-and-documentation-languages.md)

## Context

[ADR 0015](0015-interface-and-documentation-languages.md) kept `README.it.md` as an Italian front page, and on 2026-12-01 it already dropped the Italian wiki. Keeping a second README in step with every status change costs a little in each step and adds little for readers.

## Decision

1. **Repository documentation is English only.** `README.it.md` is removed and no file may replace it. The README, the wiki, the ADRs, the changelog, issues and pull requests are in English.
2. `tools/check_docs.py` fails if `README.it.md` exists, as it already fails on an Italian wiki page `docs/wiki/<Page>-it.md`. The rule that a step updates the Italian README is removed from `CLAUDE.md`, `ROADMAP.md`, the pull request template, `docs/RELEASING.md` and `tools/check_pr_docs.py`.
3. **The addon interface stays in nine languages** ([ADR 0039](0039-nine-interface-languages-client-language-or-account-setting.md)); nothing changes in `AzerothAccord/Locale/`.
4. The specification in `docs/specs/` was in Italian at first; the owner decided on 2026-12-09 to translate it as well, so it is now in English too and all repository documentation is English only. Translating the headings changed their anchors, and the links to them were updated.

## Consequences

- One README to keep up to date.
- Italian readers use the English README and wiki; the addon itself stays in Italian.
