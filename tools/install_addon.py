"""Adapted from Azeroth Guild Finder (tools/install_addon.py), same owner, GPL-3.0 (ADR 0018).

Copies the addon (AzerothAccord/, including the fetched Libs) into the WoW AddOns folder. Of the shared library
(Libs/AzerothLib, ADR 0061) it copies only what a release holds: not its tests, documents and tools. What the `ignore:` of .pkgmeta
keeps out of the release stays out here too: today the kit (Libs/AzerothKit, ADR 0067).

The folder is read from tools/local.ini (git-ignored); see tools/local.example.ini.
Run tools/kit.py fetch first. Usage: python -I -X utf8 tools/install_addon.py

The installed TOC gets the version of the checkout, "v<last tag>+dev" (for example v0.16.0+dev), in place of
@project-version@, which only the CurseForge packager fills in: the guild then sees which build a tester runs (the
Addon column of the roster) instead of "yes". The TOC in the repository keeps @project-version@ (check_package.py).
"""
import configparser
import os
import re
import shutil
import subprocess
import sys

TOOLS = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, TOOLS)   # isolated mode (-I) leaves it out
import check_package  # noqa: E402  (its reader of .pkgmeta and the rule for the shared library)

ROOT = os.path.dirname(TOOLS)
SOURCE = os.path.join(ROOT, "AzerothAccord")
INI = os.path.join(TOOLS, "local.ini")
NAME = "AzerothAccord"
TOC_VERSION = "## Version: @project-version@"


def dev_version():
    """'v<last release tag>+dev', or None without git or without a release tag."""
    try:
        tag = subprocess.run(["git", "describe", "--tags", "--abbrev=0", "--match", "v*"], cwd=ROOT,
                             capture_output=True, text=True, check=True).stdout.strip()
    except (OSError, subprocess.CalledProcessError):
        return None
    return tag + "+dev" if re.fullmatch(r"v\d+\.\d+\.\d+", tag) else None


def stamp_version(target):
    """Writes the checkout's version into the installed TOC; returns it, or None when it stays @project-version@."""
    version = dev_version()
    toc = os.path.join(target, NAME + ".toc")
    if not version or not os.path.isfile(toc):
        return None
    with open(toc, encoding="utf-8", newline="") as f:
        text = f.read()
    if TOC_VERSION not in text:
        return None
    with open(toc, "w", encoding="utf-8", newline="") as f:
        f.write(text.replace(TOC_VERSION, "## Version: " + version, 1))
    return version


def left_out():
    """What copytree leaves out of the addon's folder; None when the shared library is not fetched."""
    library = os.path.join(SOURCE, "Libs", "AzerothLib")
    rules = os.path.join(library, ".pkgmeta")
    if not os.path.isfile(rules):
        return None
    with open(rules, encoding="utf-8") as f:
        patterns = check_package.parse_pkgmeta(f.read())["ignore"]
    with open(check_package.PKGMETA, encoding="utf-8") as f:
        of_addon = check_package.left_out_of_library(ROOT, check_package.parse_pkgmeta(f.read())["ignore"])
    common = shutil.ignore_patterns(".fetched", "*.md", "tests", ".git*")
    of_library = check_package.left_out_of_library(library, patterns)

    def ignore(folder, names):
        inside = folder == library or folder.startswith(library + os.sep)
        return common(folder, names) | of_addon(folder, names) | (of_library(folder, names) if inside else set())
    return ignore


def main():
    if not os.path.isfile(INI):
        print("tools/local.ini is missing: copy tools/local.example.ini to tools/local.ini and set [paths] addons "
              "to your AddOns folder.")
        return 1
    cfg = configparser.ConfigParser()
    cfg.read(INI, encoding="utf-8")
    addons = cfg.get("paths", "addons", fallback="").strip()
    if not addons or "<" in addons:
        print("tools/local.ini has no real [paths] addons value (still the placeholder?).")
        return 1
    if not os.path.isdir(addons):
        print(f"The AddOns folder does not exist: {addons}")
        return 1
    ignore = left_out()
    if ignore is None or not os.path.isfile(os.path.join(SOURCE, "Libs", "Ace3", "LibStub", "LibStub.lua")):
        print("The libraries are missing: run python -I -X utf8 tools/kit.py fetch first.")
        return 1
    target = os.path.join(addons, NAME)
    if os.path.isdir(target):
        shutil.rmtree(target)
    shutil.copytree(SOURCE, target, ignore=ignore)
    version = stamp_version(target)
    print(f"Installed {NAME} {version or '(development build)'} into {target}. In game: /reload, then /accord help.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
