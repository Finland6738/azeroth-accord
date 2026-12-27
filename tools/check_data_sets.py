"""Compares the annex of the data sets of SPEC-29 with the code (M26.2). Run by tools/check_docs.py.

  docs/specs/SPEC-29-data-sets.md has exactly one row for each set of the addon (a call of Store.Define in the module that
  owns it, ADR 0058), with the same file and the same largest size; the officers' sets are on the shelf `officer`, the
  short-lived ones on none, and every column is filled. Engine/Sets.lua has the same shelf, size and policy, and
  Store.SET_ORDER names every set once.
  (The annex of the tests of M25, docs/specs/SPEC-29-tests-of-m25.md, was compared with the test files until M31.5, which
  removed M25's sync and its tests.)

Usage: python -I -X utf8 tools/check_data_sets.py      (exit code 0 = all good, 1 = problems, listed one per line)
Run alone it also prints the lines that count for the 12,000 of the sync (SPEC-29 §7.2).
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TABLE = "docs/specs/SPEC-29-data-sets.md"


def read(path):
    with open(os.path.join(ROOT, path), encoding="utf-8") as f:
        return f.read()


def cells(line):
    return [c.strip() for c in re.split(r"(?<!\\)\|", line)[1:-1]]


def rules():
    """[(set, file, text, lines)]: each call of Store.Define (ADR 0058), in the order of the files."""
    out = []
    for folder, _, names in sorted(os.walk(os.path.join(ROOT, "AzerothAccord"))):
        if "Libs" in os.path.relpath(folder, ROOT).split(os.sep):
            continue
        for name in sorted(n for n in names if n.endswith(".lua")):
            path = os.path.relpath(os.path.join(folder, name), ROOT).replace(os.sep, "/")
            for m in re.finditer(r'^ns\.Store\.Define\("(\w+)", \{.*?\}\)(?:[ \t]+--[^\n]*)?$', read(path), re.M | re.S):
                out.append((m[1], path, m[0], m[0].count("\n") + 1))
    return out


def store_sets(found):
    """{set: {file, max, officer, volatile}} from the calls of Store.Define, and the sets on the shelf `now` of Engine/Sets.lua."""
    out = {}
    for name, path, text, _ in found:
        size = re.search(r"maxBytes = (\d+)", text)
        out[name] = {"file": path, "max": size and size[1], "officer": "officerTool = true" in text, "volatile": "volatile = true" in text}
    now = re.findall(r'^\t(\w+) = \{.*shelf = "now"', read("AzerothAccord/Engine/Sets.lua"), re.M)
    return out, set(now)


def sync_lines(found):
    """The lines that count for the 12,000 of the sync (SPEC-29 §7.2), part by part. The rules of the sets count wherever they
    are written (ADR 0058, point 6)."""
    def lines(path):
        return read(path).count("\n")
    store = read("AzerothAccord/Net/Store.lua")
    door = store[store.index("-- Storage: the door"):store.index("-" * 40, store.index("local stats = {"))]
    engine = os.path.join(ROOT, "AzerothAccord", "Engine")
    return {
        "Engine/": sum(lines("AzerothAccord/Engine/" + n) for n in os.listdir(engine) if n.endswith(".lua")),
        "signatures": sum(lines(f"AzerothAccord/Core/{n}.lua") for n in ("Ed25519", "Field25519")),
        "Executor": lines("AzerothAccord/Core/Executor.lua"),
        "Transport": lines("AzerothAccord/Net/Transport.lua"),
        "Codec": lines("AzerothAccord/Net/Codec.lua"),
        "rules of the sets": sum(n for _, _, _, n in found) + len(re.findall(r"^(?:Store\.SETS = |function Store\.Define)", store, re.M)),
        "door of the facade": door.count("\n"),
    }


def check_sets(problems):
    found = rules()
    sets, always = store_sets(found)
    if len(found) != len(sets):
        problems.append("Store.Define: a set is defined twice")
    calls = sum(read(path).count("Store.Define(") for path in {path for _, path, _, _ in found})
    if calls != len(found):
        problems.append(f"Store.Define: {calls} calls, {len(found)} read here (the call starts a line, its `}})` ends one)")
    order = re.findall(r'"(\w+)"', re.search(r"^Store\.SET_ORDER = \{(.*)\}$", read("AzerothAccord/Net/Store.lua"), re.M)[1])
    if sorted(order) != sorted(sets):
        problems.append(f"Store.SET_ORDER is not the list of the sets: {sorted(set(order) ^ set(sets))}")
    rows = {}
    for line in read(TABLE).splitlines():
        m = re.match(r"^\| `(\w+)` \|", line)
        if m:
            if m[1] in rows:
                problems.append(f"{TABLE}: two rows for {m[1]}")
            rows[m[1]] = cells(line)
    for name in sorted(set(sets) - set(rows)):
        problems.append(f"{TABLE}: no row for the set {name} of {sets[name]['file']}")
    for name in sorted(set(rows) - set(sets)):
        problems.append(f"{TABLE}: {name} is not a set of the addon")
    for name in sorted(set(rows) & set(sets)):
        row, s = rows[name], sets[name]
        if len(row) != 9 or not all(row[:8]):
            problems.append(f"{TABLE}: the row of {name} has an empty or missing column")
            continue
        if row[7] != f"`{s['file'].removeprefix('AzerothAccord/')}`":
            problems.append(f"{TABLE}: {name} is defined in {row[7]}, the code says {s['file']}")
        if row[6] != s["max"]:
            problems.append(f"{TABLE}: {name} has the largest size {row[6]}, {s['file']} says {s['max']}")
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


def check(problems):
    check_sets(problems)
    check_engine(problems)


def main():
    problems = []
    check(problems)
    for p in problems:
        print(p)
    parts = sync_lines(rules())
    print("Lines of the sync: " + ", ".join(f"{k} {n:,}" for k, n in parts.items()) + f": {sum(parts.values()):,} of 12,000.")
    print(f"{len(problems)} problem(s).")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
