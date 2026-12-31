# 0012. Git flow and automated shipping of milestone steps

- Status: Accepted
- Date: 2026-11-18 (same rules as Azeroth Guild Finder, ADR 0013 there)

## Context

The project is developed in milestone steps, often by automated sessions while the owner is away. The owner asked that every finished step is committed, pushed, opened as a pull request and merged **automatically**, and that the wiki follows every change.

## Decision

1. `main` is always working; nobody commits to it directly (the only exception was the initial bootstrap commit of the empty repository).
2. One branch per step from an up-to-date `main`: `step/m<N>-<name>` for roadmap steps, `fix/…`, `docs/…`, `chore/…` for the rest.
3. Small commits; messages, pull requests and issues in English.
4. **Authorized automation**: when a step is finished, `python -I -X utf8 tools/ship_step.py --title … --body-file …` runs the local checks, merges `origin/main` if needed, pushes, opens the pull request, squashes the step into **one commit authored and committed by the noreply address**, pushes, opens the pull request, waits for the required CI checks on that exact commit and, only if they are green, **fast-forwards `main` to it** and deletes the branch (GitHub then shows the pull request as merged). On any failure it stops and the pull request stays open with the reason.
5. Every pull request says honestly what was **not** verified, especially anything that needs the real client.
6. Never `--force` on `main`, never rewrite published history, never skip hooks.
7. GitHub's own squash merge is not used: it authors the commit with the account's primary (personal) email and refuses the noreply address as `--author-email` ("Invalid email address", seen on the first pull request on 2026-11-18). The fast-forward keeps the history noreply only and puts on `main` exactly the commit CI checked.
8. Choices that belong to the owner (licence, names, scope) are not made autonomously: an issue is opened with the options.
9. **Tests deferred (owner, 2026-11-25).** Until every milestone step is done, steps ship with `--skip-tests`. The script then runs only `tools/check_docs.py` locally, which keeps the privacy and wiki rules. It does not run `Tests/run_tests.py` and it does not wait for CI. `main` is fast-forwarded right after the pull request opens. CI still runs on the pull request and on `main`, for information only. Sessions still write tests and run the files they touch. The full suite, the long tests and CI must be green again before `v1.0.0`. **Run again in M18.6 (2026-11-30):** 3169 tests, 3165 green; the long scenario ran too. Four limits of the traffic budget stay red, all of them red before M18.6 (listed in [the M18 checklist](../checklists/M18.md#known-issues-of-the-offline-tests-at-this-step)). The owner chose to ship M18.6 with `--skip-tests` and these four documented as known issues; CI runs again, in eight parts, for information until they are fixed or the budget is changed.
10. **Commit message (2026-12-04).** The commit on `main` is the `--title`, then the whole `--commit` message (subject, body, trailers). The `Co-Authored-By` trailer of the message is kept; when it has none, the script adds `--co-author`, else its default. A trailer is never written twice. A run without `--commit` puts only the title and the trailer on `main`, so a run repeated after a stop passes `--commit` again. `python -I -X utf8 tools/test_ship_step.py` checks this on a throwaway repository.

11. **No tests in the workflows (owner, 2026-12-26).** GitHub no longer runs the addon tests ([ADR 0014, amendment](0014-automatic-rules-ci-docs-rule-wiki-sync.md#amendment-owner-2026-12-26-no-tests-in-the-workflows)): where points 4, 7 and 9 speak of CI, only the *Docs rule* check is left. Steps go on shipping with `--skip-tests`.
12. **The whole suite is optional, and the owner is asked (owner, 2026-12-31).** This replaces point 9 and the default of point 4. `tools/ship_step.py` no longer runs `Tests/run_tests.py` on its own. In a terminal it asks first, and Enter means no; in a session, which has no terminal, it does not run it and its last line says so. `--full-tests` runs the suite before shipping, stops when a test fails and waits for the checks of the pull request; it is used only after the owner's yes. `--skip-tests` stays, for the commands written before. A session runs the tests of the files it touched, ships, and asks the owner once, at the end of the step, whether to run the whole suite (hours); the question holds nothing up, and no answer means no. The same holds for the long tests (`--long`). Until the owner says yes, `main` may carry a failing test that no step touched.

## Consequences

- Positive: one readable commit per step on `main`, no manual merge work, CI as the gate.
- Negative: no human review before merge; the checks must be good enough to be trusted.
- Negative, while point 9 holds: `main` may carry failing tests until the final pass before `v1.0.0`, and the milestone releases go out without a green CI.
