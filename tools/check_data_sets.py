"""Compares the two annexes of SPEC-29 with the code (M26.2). Run by tools/check_docs.py.

  1. docs/specs/SPEC-29-data-sets.md has exactly one row for each set of Store.SETS (AzerothAccord/Net/Store.lua), with the
     same largest size; the officers' sets are on the shelf `officer`, the sets of Sync.ALWAYS on `now`, the short-lived
     ones on none, and every column is filled. Engine/Sets.lua has the same shelf, size and policy.
  2. docs/specs/SPEC-29-tests-of-m25.md has exactly one row for each test of the files it names, sorted as still, rewritten
     or gone, with a reason for the last two.

Usage: python -I -X utf8 tools/check_data_sets.py      (exit code 0 = all good, 1 = problems, listed one per line)
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TABLE = "docs/specs/SPEC-29-data-sets.md"
TESTS = "docs/specs/SPEC-29-tests-of-m25.md"


def read(path):
    with open(os.path.join(ROOT, path), encoding="utf-8") as f:
        return f.read()


def cells(line):
    return [c.strip() for c in re.split(r"(?<!\\)\|", line)[1:-1]]


def store_sets():
    """{set: {max, officer, volatile}} from Store.SETS, and the sets of Sync.ALWAYS."""
    text = read("AzerothAccord/Net/Store.lua")
    start = text.index("Store.SETS = {")
    block = text[start:text.index("\n}\n", start)]
    out = {}
    for m in re.finditer(r"^\t(\w+) = \{(.*?)(?=^\t\w+ = \{|\Z)", block, re.M | re.S):
        size = re.search(r"maxBytes = (\d+)", m[2])
        out[m[1]] = {"max": size and size[1], "officer": "officerTool = true" in m[2], "volatile": "volatile = true" in m[2]}
    always = re.search(r"Sync\.ALWAYS = \{(.*?)\}", read("AzerothAccord/Net/Sync.lua"), re.S)[1]
    return out, set(re.findall(r"(\w+) = true", always))


def check_sets(problems):
    sets, always = store_sets()
    rows = {}
    for line in read(TABLE).splitlines():
        m = re.match(r"^\| `(\w+)` \|", line)
        if m:
            if m[1] in rows:
                problems.append(f"{TABLE}: two rows for {m[1]}")
            rows[m[1]] = cells(line)
    for name in sorted(set(sets) - set(rows)):
        problems.append(f"{TABLE}: no row for the set {name} of Net/Store.lua")
    for name in sorted(set(rows) - set(sets)):
        problems.append(f"{TABLE}: {name} is not a set of Net/Store.lua")
    for name in sorted(set(rows) & set(sets)):
        row, s = rows[name], sets[name]
        if len(row) != 8 or not all(row[:7]):
            problems.append(f"{TABLE}: the row of {name} has an empty or missing column")
            continue
        if row[6] != s["max"]:
            problems.append(f"{TABLE}: {name} has the largest size {row[6]}, Net/Store.lua says {s['max']}")
        want = "`officer`" if s["officer"] else "none" if s["volatile"] else "`now`" if name in always else "`page`"
        if not row[1].startswith(want):
            problems.append(f"{TABLE}: {name} is on the shelf {row[1]}, the code says {want}")


def check_engine(problems):
    text = read("AzerothAccord/Engine/Sets.lua")
    sets = {m[1]: m[2] for m in re.finditer(r"^\t(\w+) = \{(.*)\},", text, re.M)}
    for line in read(TABLE).splitlines():
        m = re.match(r"^\| `(\w+)` \|", line)
        if not m:
            continue
        row, code = cells(line), sets.get(m[1])
        if code is None:
            problems.append(f"Engine/Sets.lua: no line for {m[1]}")
            continue
        shelf = re.match(r"`(\w+)`", row[1])
        want = f'shelf = "{shelf[1]}"' if shelf else "ephemeral = true"
        policy = re.match(r"(own|append|union|steps|review)", row[3])
        for part in (f"max = {row[6]},", want, f'policy = "{policy[1]}"' if policy else "ephemeral"):
            if part not in code:
                problems.append(f"Engine/Sets.lua: {m[1]} does not say {part} as {TABLE} does")


def test_names(path):
    """The (group, test) pairs of a test file, in order; a name made by the code is kept as its expression."""
    group, out = "", []
    pattern = r'^\s*(describe|it|case)\((?:"((?:[^"\\]|\\.)*)"|([^\n]*?)), ?function'
    for m in re.finditer(pattern, read(path), re.M):
        name = (m[2] if m[2] is not None else m[3]).replace('\\"', '"')
        if m[1] == "describe":
            group = name
        else:
            out.append((group, name if m[2] is not None else "(generated) " + name))
    return out


def check_tests(problems):
    files, current = {}, None
    for line in read(TESTS).splitlines():
        m = re.match(r"^## `(test_\w+\.lua)`", line)
        if m:
            current = files.setdefault(m[1], [])
        elif current is not None and line.startswith("| ") and not line.startswith("| Group |"):
            row = [c.replace("\\|", "|").replace("&lt;", "<") for c in cells(line)]
            current.append((row[0], row[1]))
            if row[2] not in ("still", "rewritten", "gone") or (row[2] != "still" and not row[3]):
                problems.append(f"{TESTS}: {row[1]}: not sorted, or without its reason")
    for name, rows in files.items():
        path = "Tests/" + name
        if not os.path.isfile(os.path.join(ROOT, path)):
            problems.append(f"{TESTS}: {path} does not exist")
            continue
        real = test_names(path)
        for pair in real:
            if pair not in rows:
                problems.append(f"{TESTS}: no row for {name} > {pair[0]} > {pair[1]}")
        for pair in rows:
            if pair not in real:
                problems.append(f"{TESTS}: {name} has no test {pair[0]} > {pair[1]}")


def check(problems):
    check_sets(problems)
    check_engine(problems)
    check_tests(problems)


def main():
    problems = []
    check(problems)
    for p in problems:
        print(p)
    print(f"{len(problems)} problem(s).")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
