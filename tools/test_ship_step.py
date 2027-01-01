"""Self-test of the commit message and of the optional whole suite of tools/ship_step.py, on a throwaway git repository (no network, no GitHub).

Usage: python -I -X utf8 tools/test_ship_step.py
"""
import contextlib
import importlib.util
import io
import os
import subprocess
import sys
import tempfile
import types
import unittest
from unittest import mock

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("ship_step", os.path.join(HERE, "ship_step.py"))
ship = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ship)

OTHER = "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
REAL_CHECKS = ship.local_checks   # Repository replaces it


class Message(unittest.TestCase):
    def test_title_body_and_default_trailer(self):
        self.assertEqual(ship.commit_message("Subject\n\nBody.", title="T: x"),
                         f"T: x\n\nSubject\n\nBody.\n\n{ship.CO_AUTHOR}")

    def test_no_message(self):
        self.assertEqual(ship.commit_message(None, title="T: x"), f"T: x\n\n{ship.CO_AUTHOR}")

    def test_subject_alone_gets_its_own_trailer_paragraph(self):
        self.assertEqual(ship.commit_message("Tools: x"), f"Tools: x\n\n{ship.CO_AUTHOR}")

    def test_message_trailer_wins(self):
        self.assertEqual(ship.commit_message(f"S\n\n{OTHER}", co_author="X <x@example.com>"), f"S\n\n{OTHER}")

    def test_co_author_argument(self):
        for value in (OTHER, OTHER.split(": ", 1)[1]):
            self.assertEqual(ship.commit_message("S", co_author=value), f"S\n\n{OTHER}")

    def test_no_duplicates(self):
        self.assertEqual(ship.commit_message(f"S\r\n\r\n{OTHER}\r\n{OTHER.lower()}"), f"S\n\n{OTHER}")

    def test_title_not_repeated(self):
        self.assertEqual(ship.commit_message(f"T: x\n\nBody.\n\n{OTHER}", title="T: x"), f"T: x\n\nBody.\n\n{OTHER}")

    def test_joins_the_trailer_block(self):
        self.assertEqual(ship.commit_message("S\n\nSigned-off-by: A", co_author=OTHER),
                         f"S\n\nSigned-off-by: A\n{OTHER}")


class WholeSuite(unittest.TestCase):
    """The whole suite runs only when the owner says so (ADR 0012, point 12)."""

    def ask(self, answer=None, tty=True, **options):
        a = types.SimpleNamespace(**{"full_tests": False, "skip_tests": False, "dry_run": False, **options})
        effect = answer if isinstance(answer, type) else [answer]
        with mock.patch.object(ship.sys, "stdin", mock.Mock(isatty=lambda: tty)), \
                mock.patch("builtins.input", side_effect=effect) as asked:
            return ship.wants_full_tests(a), asked.called

    def test_a_session_has_no_terminal_and_does_not_run_it(self):
        self.assertEqual(self.ask(tty=False), (False, False))

    def test_a_terminal_asks_and_only_a_yes_runs_it(self):
        for answer, wanted in (("y", True), ("Yes", True), ("si", True), ("s\u00ec", True), ("", False), ("n", False),
                               (EOFError, False)):
            self.assertEqual(self.ask(answer), (wanted, True), answer)

    def test_the_options_do_not_ask(self):
        self.assertEqual(self.ask(full_tests=True), (True, False))
        self.assertEqual(self.ask(skip_tests=True), (False, False))
        self.assertEqual(self.ask(dry_run=True), (False, False))

    def test_the_local_checks_run_the_suite_only_when_told(self):
        for full, count in ((False, 3), (True, 4)):   # the documents, the fetch and the check of the kit, then the suite
            with mock.patch.object(ship, "run") as run:
                REAL_CHECKS(False, full)
            self.assertEqual(run.call_count, count)
            self.assertEqual("run_tests.py" in str(run.call_args), full)


class Repository(unittest.TestCase):
    def test_ship_keeps_the_commit_text(self):
        with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
            repo, origin = os.path.join(tmp, "repo"), os.path.join(tmp, "origin.git")
            os.environ.update(GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_NOSYSTEM="1")

            def git(*args, cwd=repo):
                return subprocess.run(["git", *ship.IDENTITY, *args], cwd=cwd, check=True, capture_output=True,
                                      text=True, encoding="utf-8").stdout.strip()

            git("init", "--bare", "-b", "main", origin, cwd=tmp)
            git("clone", origin, repo, cwd=tmp)
            git("switch", "-c", "main")
            git("commit", "--allow-empty", "-m", "start")
            git("push", "origin", "main")
            git("switch", "-c", "fix/x")
            with open(os.path.join(repo, "a.txt"), "w") as f:
                f.write("a\n")
            body = os.path.join(tmp, "body.md")
            open(body, "w").close()

            ship.ROOT = repo
            ship.local_checks = lambda *args: None
            ship.open_pr = lambda *args: "1"
            with contextlib.redirect_stdout(io.StringIO()):
                ship.main(["--title", "T: x", "--body-file", body, "--skip-tests", "--no-merge",
                           "--commit", f"Subject\n\n# Body, è.\n\n{OTHER}"])

            self.assertEqual(git("log", "-1", "--format=%B", "origin/fix/x"),
                             f"T: x\n\nSubject\n\n# Body, è.\n\n{OTHER}")
            self.assertEqual(git("rev-list", "--count", "origin/main..origin/fix/x"), "1")
            self.assertEqual(git("log", "-1", "--format=%ae %ce", "origin/fix/x"), f"{ship.EMAIL} {ship.EMAIL}")


if __name__ == "__main__":
    unittest.main(argv=sys.argv[:1])
