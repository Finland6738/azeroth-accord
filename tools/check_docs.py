"""Accord's check of the documents: the check of azeroth-kit, then the rules only Accord has (ADR 0014, ADR 0067).

The kit's check_docs (AzerothAccord/Libs/AzerothKit/tools/check_docs.py, fetched by tools/kit.py fetch and never edited)
does the links and their #anchors, the ADR index, privacy (emails, personal paths, the names of tools/local.ini, the
identity of the commits and tags), LF line endings and UTF-8. Two things of Accord it does not know are told to it here:

  - a link from a wiki page to another wiki page is written (Page), with no folder and no extension;
  - the licence texts of the fonts are under AzerothAccord/Media/Fonts/ (kept as their authors wrote them, address included).

The rules only Accord has:

  1. Every page of docs/wiki/ is listed in docs/wiki/_Sidebar.md, and wiki links ([[Text|Page]] or (Page)) resolve.
     In a table row a link is written [Text](Page): the | of [[Text|Page]] would split the cell on GitHub.
  2. The wiki and the README are in English only (ADR 0015, ADR 0047): no <Page>-it.md, no README.it.md.
  3. The rule on documents for a pull request is the kit's (tools/kit.py check-pr-docs). It reads the shipped folders of
     kit.toml and takes a Markdown file there for a document. So every AzerothAccord_* folder is listed in kit.toml,
     and the shipped folders hold no Markdown file.
  4. From M1 on: the addon TOC (tools/check_addon.py) and the release package (tools/check_package.py). Each check runs
     only once its tool exists, so the design-phase repository passes without them.
  5. The colour-vision overrides of the themes stay apart for their deficiency (tools/check_colour_vision.py,
     docs/specs/ui-style.md §10).
  6. Every data set and every test of the present sync has its row for the new engine (tools/check_data_sets.py,
     docs/specs/SPEC-29-data-sets.md and SPEC-29-tests-of-m25.md).

Usage: python -I -X utf8 tools/check_docs.py      (exit code 0 = all good, 1 = problems, listed one per line)
It needs the fetched kit: python -I -X utf8 tools/kit.py fetch.
"""
import importlib.util
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOOLS = os.path.join(ROOT, "tools")
KIT_CHECK = os.path.join(ROOT, "AzerothAccord", "Libs", "AzerothKit", "tools", "check_docs.py")
FONT_LICENCE = re.compile(r"^AzerothAccord/Media/Fonts/[^/]*(?:OFL|LICEN[CS]E)[^/]*\.txt$")
WIKI_LINK = re.compile(r"\[\[(?:[^\]|]*\|)?([^\]]+)\]\]")
# What the kit reports for a link between two wiki pages, which it takes for a file: "(Page)" or "(Page#heading)".
BETWEEN_PAGES = re.compile(r"^docs/wiki/[^/]+\.md:\d+: broken link -> [A-Za-z0-9-]+(?:#.*)?$")
ADDON_PREFIX = "AzerothAccord_"


def load_kit_check():
    """The kit's check_docs, told where Accord differs."""
    os.environ["KIT_ADDON_ROOT"] = ROOT
    spec = importlib.util.spec_from_file_location("kit_check_docs", KIT_CHECK)
    kit_check = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(kit_check)
    links = kit_check.link_problems
    # The missing pages among these links are reported by check_wiki() below.
    kit_check.link_problems = lambda pages, exists: [p for p in links(pages, exists) if not BETWEEN_PAGES.match(p)]
    kit_check.THIRD_PARTY_LICENCE = FONT_LICENCE
    kit_check.OWN_PATTERNS = ()   # it skips tools/check_docs.py, which in Accord holds no pattern
    return kit_check


def read(path):
    with open(os.path.join(ROOT, path), "rb") as f:
        return f.read().decode("utf-8", errors="replace")


def prose(text):
    """`text` without its code blocks and code spans: a [[link]] shown there is an example, not a wiki link."""
    return re.sub(r"`[^`\n]*`", "", re.sub(r"```.*?```", "", text, flags=re.S))


def check_wiki(problems):
    folder = os.path.join(ROOT, "docs", "wiki")
    if not os.path.isdir(folder):
        problems.append("docs/wiki/ is missing")
        return
    pages = {f[:-3] for f in os.listdir(folder) if f.endswith(".md")}
    if "Home" not in pages:
        problems.append("docs/wiki/Home.md is missing")
    sidebar = read("docs/wiki/_Sidebar.md") if "_Sidebar" in pages else ""
    listed = set(WIKI_LINK.findall(sidebar)) | set(re.findall(r"\]\(([A-Za-z0-9-]+)\)", sidebar))
    for page in sorted(pages - {"_Sidebar", "_Footer"}):
        if page not in listed:
            problems.append(f"docs/wiki/{page}.md is not listed in docs/wiki/_Sidebar.md")
    for page in sorted(pages):
        text = prose(read(f"docs/wiki/{page}.md"))
        refs = WIKI_LINK.findall(text) + re.findall(r"\]\(([A-Za-z0-9-]+)(?:#[^)]*)?\)", text)
        for ref in refs:
            if ref.split("#")[0] not in pages:
                problems.append(f"docs/wiki/{page}.md: link to a missing wiki page -> {ref}")
        for n, line in enumerate(text.split("\n"), 1):
            if line.lstrip().startswith("|") and re.search(r"\[\[[^\]|]*\|", line):
                problems.append(f"docs/wiki/{page}.md: [[Text|Page]] in a table row splits the cell, use [Text](Page)"
                                f" (line {n})")


def check_english_only(problems):
    """The wiki is in English only (ADR 0015, amended 2026-12-01): an Italian twin <Page>-it.md is no longer kept."""
    folder = os.path.join(ROOT, "docs", "wiki")
    for f in sorted(os.listdir(folder)) if os.path.isdir(folder) else []:
        if f.endswith("-it.md"):
            problems.append(f"docs/wiki/{f}: the wiki is English only (ADR 0015), remove the Italian page")


def check_no_readme_twin(problems):
    """Documentation is English only (ADR 0047): the Italian README twin must not come back."""
    if os.path.exists(os.path.join(ROOT, "README.it.md")):
        problems.append("README.it.md: documentation is English only (ADR 0047), remove the Italian README")


def check_shipped_folders(files, folders, problems):
    """What the kit's rule on documents needs to keep Accord's: see rule 3 above. `files` from the root, with /."""
    folders = [f.rstrip("/") for f in folders]
    for top in sorted({f.split("/")[0] for f in files if "/" in f}):
        if top.startswith(ADDON_PREFIX) and top not in folders:
            problems.append(f"kit.toml: `folders` does not list {top}, so the rule on documents would not see it")
    for path in files:
        if path.lower().endswith(".md") and any(path.startswith(f + "/") for f in folders):
            problems.append(f"{path}: no Markdown in a shipped folder, the rule on documents would take it for a document")


def check_optional(module, problems):
    """Runs tools/<module>.py's check() once that tool exists (from M1.1 on)."""
    if not os.path.isfile(os.path.join(TOOLS, module + ".py")):
        return
    __import__(module).check(problems)


def main():
    if not os.path.isfile(KIT_CHECK):
        print("check_docs: azeroth-kit is not here: run python -I -X utf8 tools/kit.py fetch first.")
        return 1
    kit_check = load_kit_check()
    try:
        status = kit_check.main()
    except kit_check.repo.ToolError as e:
        print(f"check_docs: {e}")
        return 1
    sys.path.insert(0, TOOLS)   # before the folder of the kit's tools, which has a check_addon of its own
    import kit

    problems = []
    check_wiki(problems)
    check_english_only(problems)
    check_no_readme_twin(problems)
    try:
        check_shipped_folders(kit_check.tracked_files(), kit.read_settings(ROOT).folders, problems)
    except kit.KitError as e:
        problems.append(str(e))
    for module in ("check_addon", "check_package", "release_notes", "make_mockups", "make_curseforge", "make_animation",
                   "check_colour_vision", "check_data_sets"):
        check_optional(module, problems)
    for p in problems:
        print(p)
    print(f"Accord's rules: {len(problems)} problem(s).")
    return 1 if status or problems else 0


if __name__ == "__main__":
    sys.exit(main())
