"""Ship a finished step: one squashed commit, push, pull request, wait for CI, fast-forward main (ADR 0012).

The owner authorised this automation: a milestone step (or a fix) reaches main without waiting for a manual review,
but ONLY when the local checks and the required CI checks are green. On any failure the script stops and leaves the
pull request open, with the reason printed.

Why a fast-forward and not GitHub's squash merge: GitHub writes the squash commit itself and authors it with the
account's primary email, which is personal, and it refuses the noreply address as --author-email ("Invalid email
address"). So the script squashes the step locally into ONE commit authored and committed by the noreply identity,
lets CI check exactly that commit in the pull request, and then pushes the same commit to main as a fast-forward.
GitHub marks the pull request as merged because its head commit is now on main.

Usage, from the repository root, on the step branch (never on main):
  python -I -X utf8 tools/ship_step.py --title "M1: transport and codec" --body-file pr.md [--commit "message"]
  --commit "message"   commit every pending change first (git add -A) with this message; its whole text (subject,
                       body, trailers) also goes into the squashed commit on main, below --title
  --co-author "Name <email>"
                       the Co-Authored-By trailer to add when the --commit message has none. Without it the default
                       is used (the environment variable AZACCORD_CO_AUTHOR, else Claude Opus 5.5)
  --no-merge           stop after the pull request is open and CI is green
  --skip-tests         run only tools/check_docs.py locally (not Tests/run_tests.py) and do not wait for CI: main is
                       fast-forwarded right after the pull request opens. No workflow runs the addon tests since
                       2026-12-26 (ADR 0014): the checks of a pull request are "Docs rule" and the DCO warning.
  --dry-run            print what would happen, change nothing

Steps:
  1. refuses to run on main or with a dirty tree (unless --commit);
  2. runs the local checks: tools/check_docs.py and, when it exists, Tests/run_tests.py;
  3. merges origin/main into the branch if main moved (a conflict stops the script);
  4. squashes the branch into one commit on top of origin/main, message = --title and the --commit message,
     noreply author and committer;
  5. pushes the branch (--force-with-lease: the squash rewrites it) and opens the pull request (or reuses it);
  6. waits for the CI checks of the pull request (gh pr checks --watch);
  7. fast-forwards main to the checked commit (git push origin <sha>:main), stopping if main moved meanwhile,
     deletes the branch, updates the local main and stops if the new main commit is not fully noreply.
The wiki is published by the "Wiki sync" workflow after the push to main, not by this script.
"""
import argparse
import os
import re
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CO_AUTHOR = os.environ.get("AZACCORD_CO_AUTHOR", "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>")
# Personal addresses never go in the history (CLAUDE.md, Privacy): the step commit is authored and committed by the
# noreply identity, whatever the local git configuration says.
NAME = "Finland6738"
EMAIL = "200480737+Finland6738@users.noreply.github.com"
IDENTITY = ["-c", f"user.name={NAME}", "-c", f"user.email={EMAIL}"]


def run(cmd, check=True, capture=True, dry=False):
    print("$ " + " ".join(cmd))
    if dry:
        return subprocess.CompletedProcess(cmd, 0, "", "")
    proc = subprocess.run(cmd, cwd=ROOT, capture_output=capture, text=True)
    if check and proc.returncode != 0:
        sys.exit(f"Stopped: {' '.join(cmd)} failed\n{proc.stderr or proc.stdout}")
    return proc


def out(cmd):
    return subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True).stdout.strip()


def co_author_line(value):
    """--co-author takes "Name <email>" or the whole "Co-Authored-By: Name <email>" line."""
    value = (value or "").strip()
    if not value:
        return CO_AUTHOR
    return value if value.lower().startswith("co-authored-by:") else "Co-Authored-By: " + value


def commit_message(message, co_author=None, title=None):
    """The text of a commit: `title` (when given) above `message`, with its co-author trailers kept and not repeated.

    A trailer is added only when the message has none: --co-author, else the default. A message whose first line is
    the title does not repeat it.
    """
    lines, seen = [], set()
    for line in (message or "").replace("\r\n", "\n").strip().split("\n"):
        if re.match(r"co-authored-by:", line, re.IGNORECASE):
            key = " ".join(line.lower().split())
            if key in seen:
                continue
            seen.add(key)
        lines.append(line.rstrip())
    if title and lines[0].strip() == title.strip():
        del lines[0]
    text = "\n".join(lines).strip("\n")
    if title:
        text = title + ("\n\n" + text if text else "")
    if seen:
        return text
    last = text.split("\n\n")[-1]
    # join an existing trailer block (Signed-off-by: ...); a subject such as "Tools: ..." has no hyphen
    in_block = all(re.match(r"[A-Za-z]+(-[A-Za-z]+)+: ", line) for line in last.split("\n"))
    return text + ("\n" if in_block else "\n\n") + co_author_line(co_author)


def local_checks(dry, skip_tests=False):
    run([sys.executable, "-I", "-X", "utf8", "tools/check_docs.py"], capture=False, dry=dry)
    if skip_tests:
        print("Skipping Tests/run_tests.py (--skip-tests).")
        return
    tests = os.path.join(ROOT, "Tests", "run_tests.py")
    if os.path.isfile(tests):
        # No -I here: lupa may live in the user's site-packages, which isolated mode ignores (CI installs it system-wide
        # and does use -I). The tests fetch the libraries themselves when they are missing.
        run([sys.executable, "-X", "utf8", tests], capture=False, dry=dry)


def squash(title, message, co_author, dry):
    """Leaves the branch as origin/main plus exactly one noreply commit with the same tree."""
    if not dry and out(["git", "rev-list", "--count", "origin/main..HEAD"]) in ("", "0"):
        sys.exit("Stopped: the branch has no change compared with origin/main.")
    run(["git", "reset", "--soft", "origin/main"], dry=dry)
    run(["git", *IDENTITY, "commit", "--author", f"{NAME} <{EMAIL}>", "-m",
         commit_message(message, co_author, title)], dry=dry)


def open_pr(branch, title, body_file, dry):
    existing = out(["gh", "pr", "view", branch, "--json", "number,state", "--jq", "select(.state==\"OPEN\") | .number"])
    if existing:
        print(f"Reusing the open pull request #{existing}.")
        return existing
    if dry:
        print("(dry run) would open a pull request")
        return "0"
    run(["gh", "pr", "create", "--base", "main", "--head", branch, "--title", title, "--body-file", body_file])
    return out(["gh", "pr", "view", branch, "--json", "number", "--jq", ".number"])


def wait_for_checks(number):
    # checks need a few seconds to be registered after the push
    for _ in range(12):
        if out(["gh", "pr", "checks", number, "--json", "name", "--jq", "length"]) not in ("", "0"):
            break
        time.sleep(10)
    proc = subprocess.run(["gh", "pr", "checks", number, "--watch", "--fail-fast", "--interval", "15"], cwd=ROOT)
    if proc.returncode != 0:
        sys.exit(f"Stopped: the CI checks of pull request #{number} are not green. The pull request stays open.")


def fast_forward_main(branch, number, sha):
    run(["git", "fetch", "origin", "main"])
    if out(["git", "rev-parse", f"{sha}^"]) != out(["git", "rev-parse", "origin/main"]):
        sys.exit(f"Stopped: main moved while CI was running. Run the script again on {branch}: it merges main, "
                 f"squashes and waits for CI on the new commit. Pull request #{number} stays open.")
    run(["git", "push", "origin", f"{sha}:refs/heads/main"])
    for _ in range(6):   # GitHub needs a moment to notice that the head commit is on main
        if out(["gh", "pr", "view", number, "--json", "state", "--jq", ".state"]) == "MERGED":
            break
        time.sleep(5)
    run(["git", "push", "origin", "--delete", branch], check=False)
    run(["git", "switch", "main"], check=False)
    run(["git", "pull", "--ff-only", "origin", "main"], check=False)
    run(["git", "branch", "-D", branch], check=False)
    emails = out(["git", "log", "-1", "--format=%ae %ce", "origin/main"]).split()
    if not emails or not all(e.endswith("@users.noreply.github.com") for e in emails):
        sys.exit(f"Stopped: the main commit of pull request #{number} is not authored and committed by a noreply "
                 "address. Tell the owner; do not ship anything else until it is fixed.")


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--title", required=True)
    ap.add_argument("--body-file", required=True)
    ap.add_argument("--commit")
    ap.add_argument("--co-author")
    ap.add_argument("--no-merge", action="store_true")
    ap.add_argument("--skip-tests", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    a = ap.parse_args(argv)
    dry = a.dry_run

    branch = out(["git", "branch", "--show-current"])
    if branch in ("", "main"):
        sys.exit("Stopped: run this on a step branch (step/m1-..., fix/..., docs/...), never on main.")
    if not os.path.isfile(os.path.join(ROOT, a.body_file)) and not os.path.isfile(a.body_file):
        sys.exit(f"Stopped: {a.body_file} not found.")

    if out(["git", "status", "--porcelain"]):
        if not a.commit:
            sys.exit("Stopped: there are uncommitted changes. Commit them or pass --commit \"message\".")
        local_checks(dry, a.skip_tests)
        run(["git", "add", "-A"], dry=dry)
        run(["git", *IDENTITY, "commit", "-m", commit_message(a.commit, a.co_author)], dry=dry)
    else:
        local_checks(dry, a.skip_tests)

    run(["git", "fetch", "origin", "main"], dry=dry)
    if out(["git", "rev-list", "--count", "HEAD..origin/main"]) not in ("", "0"):
        merge = run(["git", *IDENTITY, "merge", "--no-edit", "origin/main"], check=False, dry=dry)
        if merge.returncode != 0:
            run(["git", "merge", "--abort"], check=False, dry=dry)
            sys.exit("Stopped: merging origin/main gives conflicts. Resolve them by hand, run the checks, ship again.")
        local_checks(dry, a.skip_tests)
    squash(a.title, a.commit, a.co_author, dry)

    run(["git", "push", "--force-with-lease", "-u", "origin", branch], dry=dry)
    number = open_pr(branch, a.title, a.body_file, dry)
    if dry:
        print("(dry run) would wait for CI and fast-forward main")
        return 0
    sha = out(["git", "rev-parse", "HEAD"])
    if a.skip_tests:
        print(f"Not waiting for CI (--skip-tests): no workflow runs the addon tests (ADR 0014), pull request #{number}.")
    else:
        wait_for_checks(number)
    if a.no_merge:
        print(f"CI is green. Pull request #{number} left open (--no-merge).")
        return 0
    fast_forward_main(branch, number, sha)
    print(f"Shipped pull request #{number}: main is now {sha[:7]}. The wiki is published by the 'Wiki sync' workflow.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
