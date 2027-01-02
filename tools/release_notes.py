"""Accord's release notes: the tool of azeroth-kit, then the rules only Accord has (ADR 0067, docs/RELEASING.md).

The kit's release_notes (AzerothAccord/Libs/AzerothKit/tools/release_notes.py, fetched by tools/kit.py fetch and never
edited) gives the notes of a tag (the section of CHANGELOG.md, with its links made absolute and cut at the size GitHub
accepts) and promotes "Unreleased" to a version. The rules only Accord has, on the news of the release that the window
after an update shows (AzerothAccord/Data/ReleaseNews.lua, SPEC-04 section 11.2):

  * --promote refuses a version that has no entry there (an entry with no pieces says that there is nothing to tell a
    player);
  * check(), called by tools/check_docs.py: CHANGELOG.md has an Unreleased section, the newest released section has its
    news, and the file keeps at most three releases, newest first, none twice.

The 25 languages of the news are checked by Tests/test_release_news.lua.

Usage: python -I -X utf8 tools/release_notes.py v1.0.0 [--out notes.md]
       python -I -X utf8 tools/release_notes.py --promote 1.0.0 [--date 2026-12-01]
Run tools/kit.py fetch first.
"""
import argparse
import importlib.util
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KIT_TOOL = os.path.join(ROOT, "AzerothAccord", "Libs", "AzerothKit", "tools", "release_notes.py")
NEWS = "AzerothAccord/Data/ReleaseNews.lua"
NEWS_KEEP = 3   # ReleaseNews.KEEP: the releases the addon keeps
NEWS_VERSION = re.compile(r'^\t\{ version = "(\d+\.\d+\.\d+)"', re.M)


def load_kit():
    """The kit's release_notes. Its folder has modules with the names of ours, so it stays at the end of sys.path, where
    it imports the ones it asks for later (--promote)."""
    before = list(sys.path)
    spec = importlib.util.spec_from_file_location("kit_release_notes", KIT_TOOL)
    module = importlib.util.module_from_spec(spec)
    try:
        spec.loader.exec_module(module)
    finally:
        sys.path[:] = before + [os.path.dirname(KIT_TOOL)]
    return module


def read(root, path):
    """The text of a file of the repository, or None."""
    path = os.path.join(root, path)
    if not os.path.isfile(path):
        return None
    with open(path, encoding="utf-8-sig") as f:
        return f.read()


def news_versions(text):
    """The versions of the entries of Data/ReleaseNews.lua, in the order of the file (newest first)."""
    return NEWS_VERSION.findall(text)


def news_problems(sections, news):
    """sections: the sections of the changelog, in its order. news: the text of Data/ReleaseNews.lua, or None."""
    problems = []
    if "Unreleased" not in sections:
        problems.append("CHANGELOG.md has no `## [Unreleased]` section")
    if news is None:
        return problems
    versions = news_versions(news)
    newest = next((name for name in sections if re.fullmatch(r"\d+\.\d+\.\d+", name)), None)
    if newest and newest not in versions:
        problems.append(f"{NEWS} has no entry for {newest}, the newest release of the changelog (docs/RELEASING.md)")
    if len(versions) > NEWS_KEEP:
        problems.append(f"{NEWS} keeps {len(versions)} releases, at most {NEWS_KEEP}")
    if len(set(versions)) != len(versions) or versions != sorted(versions, key=lambda v: tuple(map(int, v.split("."))),
                                                                  reverse=True):
        problems.append(f"{NEWS}: the releases are not newest first, or one is twice")
    return problems


def self_test(problems):
    good = 'R = {\n\t{ version = "1.0.0", items = {\n\t} },\n\t{ version = "0.30.0", items = {\n\t} },\n}\n'
    entry = '\t{ version = "%s", items = {\n\t} },\n'
    sections = ["Unreleased", "1.0.0", "0.9.0"]
    if news_problems(sections, good) or news_problems(sections, None):
        problems.append("tools/release_notes.py: good news were refused")
    for label, args, expect in (
            ("no Unreleased", (["1.0.0"], good), "Unreleased"),
            ("a release without news", (["Unreleased", "1.1.0"], good), "no entry for 1.1.0"),
            ("four releases", (sections, good + entry % "0.3.0" + entry % "0.2.0"), "at most"),
            ("the wrong order", (sections, entry % "0.30.0" + entry % "1.0.0"), "newest first")):
        if not any(expect in p for p in news_problems(*args)):
            problems.append(f"tools/release_notes.py: {label} was not caught")


def check(problems):
    self_test(problems)
    if not os.path.isfile(KIT_TOOL):
        problems.append("azeroth-kit is not here: run python -I -X utf8 tools/kit.py fetch first")
        return
    changelog = read(ROOT, "CHANGELOG.md")
    if changelog is not None:
        problems.extend(news_problems(list(load_kit().sections(changelog)), read(ROOT, NEWS)))


def main(argv):
    if not os.path.isfile(KIT_TOOL):
        print("release_notes: azeroth-kit is not here: run python -I -X utf8 tools/kit.py fetch first.")
        return 1
    ours = argparse.ArgumentParser(add_help=False)
    ours.add_argument("--promote")
    ours.add_argument("--root")
    asked = ours.parse_known_args(argv)[0]
    root = asked.root or ROOT
    if not asked.root:
        argv = [*argv, "--root", root]   # the repository of this file, wherever the command is run from
    if asked.promote:
        news = read(root, NEWS)
        if news is not None and asked.promote not in news_versions(news):
            print(f"release_notes: {NEWS} has no entry for {asked.promote}: add its news first (docs/RELEASING.md)",
                  file=sys.stderr)
            return 1
    return load_kit().main(argv)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
