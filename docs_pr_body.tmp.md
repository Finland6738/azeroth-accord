## What

Translates `docs/specs/SPEC-25-guild-discovery.md`, `SPEC-00-vision-scope.md`, `SPEC-01-platform-architecture.md` and the specs index `docs/specs/README.md` from Italian to English (ADR 0047: documentation is English only). Same structure, tables, IDs, numbers and decisions; no content change.

Headings are now English, so their anchors changed. Links to those anchors are fixed in `CONTRIBUTING.md`, `docs/checklists/` and `docs/roadmap/M24-...`. Links in the other spec files, ADRs and CHANGELOG are left for the sibling translation steps (they are being translated at the same time); the old-to-new anchor map is in the shared notes folder.

## Not verified

Only `python -I -X utf8 tools/check_docs.py` was run (clean). The full tests and CI were not run or waited for.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
