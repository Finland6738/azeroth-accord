"""Builds AzerothAccord/Data/TalentTrees.lua, the shape of the talent trees the client does not give (M15.6; SPEC-19 §8.4,
SPEC-10 Q73, R28; ADR 0030).

Accord reads the trees from the client first (Data/TalentShape.lua: C_Traits and C_ClassTalents, read only). This table
is for the classes the client does not give, or gives differently for a class that is not the character's. Its source is the talentsforever.com data (data.json), licence
CC BY 4.0, stated on the site and in the file's own `license` field (checked 2026-11-28); CC BY 4.0 is compatible with
GPL-3.0. Nothing is taken from any other addon.

The tool never downloads anything: it reads a LOCAL copy of data.json that the owner saved (--source). It refuses a file
whose `license` field is not "CC-BY-4.0". It writes ONLY the shape and the FILE NAME of each talent's icon (a pointer to
the client's own picture, drawn by the client; no picture is copied). Never a name or a text of the game (they are
Blizzard's and not covered by the data's licence, SPEC-19 §8.5):

  for each class and tree, in Accord's tree order (Data/Specs.lua) and in order of row, then column:
      { row, column, highest rank, the index of its prerequisite in the same list or 0, "icon file name" if given }

The names of the file are read only to match a tree to its spec and a prerequisite to its talent.

Output (both committed and shipped when the table is used):
  AzerothAccord/Data/TalentTrees.lua          the table, with the source's date and attribution in its header
  AzerothAccord/Data/TalentTrees-LICENSE.txt  the attribution, the address of the data, the licence and what changed
and the line Data\\TalentTrees.lua in the TOC, before Data\\TalentShape.lua. Then add the credit to docs/third-party.md
(the About page shows it by itself when the table is loaded).

Usage:
  python -I -X utf8 tools/make_talent_trees.py --source <path of data.json>              writes the files above
  python -I -X utf8 tools/make_talent_trees.py --source <path> --out <file.lua> --no-toc  writes only the table there
  python -I -X utf8 tools/make_talent_trees.py --source <path> --check                   exit 1 if the table differs
"""
import argparse
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(ROOT, "AzerothAccord", "Data")
TOC = os.path.join(ROOT, "AzerothAccord", "AzerothAccord.toc")
TABLE = os.path.join(DATA, "TalentTrees.lua")
LICENSE_FILE = os.path.join(DATA, "TalentTrees-LICENSE.txt")

LICENSE = "CC-BY-4.0"
LICENSE_URL = "https://creativecommons.org/licenses/by/4.0/"
SOURCE_URL = "https://talentsforever.com/data.json"
SITE = "talentsforever.com"
MAX_TALENTS = 35      # one base-36 digit of the code (Data/TalentCode.lua)
MAX_RANK = 9          # one digit of the code
ICON_NAME = re.compile(r"[A-Za-z0-9_\-]{1,64}")   # a file name of Interface\Icons, nothing else reaches the Lua file

# Accord's class tokens and tree order (Data/Specs.lua); the source names classes and trees in English.
CLASSES = {
    "WARRIOR": ("Warrior", ["ARMS", "FURY", "PROTECTION"]),
    "PALADIN": ("Paladin", ["HOLY", "PROTECTION", "RETRIBUTION"]),
    "HUNTER": ("Hunter", ["BEAST_MASTERY", "MARKSMANSHIP", "SURVIVAL"]),
    "ROGUE": ("Rogue", ["ASSASSINATION", "COMBAT", "SUBTLETY"]),
    "PRIEST": ("Priest", ["DISCIPLINE", "HOLY", "SHADOW"]),
    "SHAMAN": ("Shaman", ["ELEMENTAL", "ENHANCEMENT", "RESTORATION"]),
    "MAGE": ("Mage", ["ARCANE", "FIRE", "FROST"]),
    "WARLOCK": ("Warlock", ["AFFLICTION", "DEMONOLOGY", "DESTRUCTION"]),
    "DRUID": ("Druid", ["BALANCE", "FERAL", "RESTORATION"]),
}


class SourceError(Exception):
    pass


def spec_key(name):
    """'Beast Mastery' -> 'BEAST_MASTERY'; 'Feral Combat' -> 'FERAL'."""
    key = "_".join(str(name).upper().replace("-", " ").split())
    return "FERAL" if key == "FERAL_COMBAT" else key


def as_int(value, what):
    if isinstance(value, bool) or not isinstance(value, int):
        raise SourceError(f"{what} is not a whole number: {value!r}")
    return value


def tree_shape(cls, spec, tree):
    talents = tree.get("talents")
    if not isinstance(talents, list) or not talents:
        raise SourceError(f"{cls} {spec}: no talents")
    if len(talents) > MAX_TALENTS:
        raise SourceError(f"{cls} {spec}: {len(talents)} talents, more than {MAX_TALENTS}")
    rows = []
    for t in talents:
        if not isinstance(t, dict):
            raise SourceError(f"{cls} {spec}: a talent is not an object")
        row = as_int(t.get("row"), f"{cls} {spec} row")
        col = as_int(t.get("col"), f"{cls} {spec} col")
        top = as_int(t.get("max"), f"{cls} {spec} max")
        if not (1 <= row <= 99 and 1 <= col <= 99 and 1 <= top <= MAX_RANK):
            raise SourceError(f"{cls} {spec}: a talent out of range ({row}, {col}, {top})")
        icon = t.get("icon")
        if icon is not None and not (isinstance(icon, str) and ICON_NAME.fullmatch(icon)):
            raise SourceError(f"{cls} {spec}: not an icon file name: {icon!r}")
        rows.append({"row": row, "col": col, "max": top, "name": t.get("name"), "req": t.get("req"), "icon": icon})
    rows.sort(key=lambda r: (r["row"], r["col"]))
    index = {}
    for i, r in enumerate(rows, 1):
        if i > 1 and (rows[i - 2]["row"], rows[i - 2]["col"]) == (r["row"], r["col"]):
            raise SourceError(f"{cls} {spec}: two talents in row {r['row']} column {r['col']}")
        if isinstance(r["name"], str):
            index.setdefault(r["name"], i)
    out = []
    for i, r in enumerate(rows, 1):
        req = 0
        if r["req"]:
            if r["req"] not in index:
                raise SourceError(f"{cls} {spec}: the prerequisite of talent {i} is not in the tree")
            req = index[r["req"]]
            if req == i:
                req = 0
        out.append((r["row"], r["col"], r["max"], req, r["icon"]))
    return out


def read_source(path):
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
    if not isinstance(data, dict):
        raise SourceError("the file is not a JSON object")
    if data.get("license") != LICENSE:
        raise SourceError(f"the file's license field is {data.get('license')!r}, not {LICENSE!r}: not used")
    talents = data.get("talents")
    if not isinstance(talents, dict):
        raise SourceError("no 'talents' object")
    classes = {}
    for cls, (name, order) in CLASSES.items():
        entry = talents.get(name)
        if not isinstance(entry, dict):
            continue      # a class the source does not have: the client or nothing
        trees = entry.get("trees")
        if not isinstance(trees, list) or len(trees) != 3:
            raise SourceError(f"{cls}: not three trees")
        by_spec = {}
        for tree in trees:
            if not isinstance(tree, dict):
                raise SourceError(f"{cls}: a tree is not an object")
            by_spec[spec_key(tree.get("name"))] = tree
        if sorted(by_spec) != sorted(order):
            raise SourceError(f"{cls}: trees {sorted(by_spec)} are not {sorted(order)}")
        classes[cls] = [tree_shape(cls, spec, by_spec[spec]) for spec in order]
    if not classes:
        raise SourceError("no class Accord knows")
    meta = {
        "generated": str(data.get("generated") or "?"),
        "attribution": str(data.get("attribution") or f"Data from {SITE}"),
    }
    return meta, classes


def cell_text(cell):
    row, col, top, req, icon = cell
    return "{ %d, %d, %d, %d%s }" % (row, col, top, req, f', "{icon}"' if icon else "")


def lua_text(meta, classes):
    lines = [
        "-- TalentTrees: the shape of the talent trees the client does not give (Data/TalentShape.lua; SPEC-19 §8.4).",
        "-- GENERATED by tools/make_talent_trees.py: do not edit by hand.",
        f"-- Source: {meta['attribution']}, data of {meta['generated']}, licence CC BY 4.0",
        "-- (Data/TalentTrees-LICENSE.txt). The shape and the file name of each icon: no name, text or picture of the game.",
        "-- CLASSES[classFile] = { tree 1, tree 2, tree 3 } in Data/Specs.lua order; each tree in order of row, then column:",
        "-- { row, column, highest rank, the index of its prerequisite in the same tree or 0, the file name of its icon }.",
        "local ADDON_NAME, ns = ...",
        "ns = ns or {}",
        "ns.TalentTrees = {",
        f"\tSOURCE = {{ site = \"{SITE}\", licence = \"CC BY 4.0\", generated = \"{meta['generated']}\" }},",
        "\tCLASSES = {",
    ]
    for cls in CLASSES:
        if cls not in classes:
            continue
        lines.append(f"\t\t{cls} = {{")
        for tree in classes[cls]:
            cells = ", ".join(cell_text(t) for t in tree)
            lines.append(f"\t\t\t{{ {cells} }},")
        lines.append("\t\t},")
    lines += ["\t},", "}", "if ns.addon then ns.addon.TalentTrees = ns.TalentTrees end", ""]
    return "\n".join(lines)


def license_text(meta):
    return "\n".join([
        "Talent tree shapes in TalentTrees.lua",
        "",
        f"{meta['attribution']}.",
        f"Data: {SOURCE_URL} (data of {meta['generated']}).",
        f"Licence: Creative Commons Attribution 4.0 International (CC BY 4.0), {LICENSE_URL}",
        "",
        "Changes: Azeroth Accord's tools/make_talent_trees.py keeps only the shape of each tree (row, column, highest",
        "rank, prerequisite) and the file name of each talent's icon, and orders them by row and column. No name,",
        "description or picture is kept: game texts and pictures are Blizzard Entertainment's and are not covered by the",
        "licence of the data. The icons are drawn by the game client from its own files.",
        "",
    ])


def write(path, text):
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


def add_toc_line():
    with open(TOC, encoding="utf-8") as f:
        lines = f.read().split("\n")
    if "Data\\TalentTrees.lua" in lines:
        return False
    at = lines.index("Data\\TalentShape.lua")
    lines.insert(at, "Data\\TalentTrees.lua")
    write(TOC, "\n".join(lines))
    return True


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--source", required=True, help="a local copy of data.json (nothing is downloaded)")
    p.add_argument("--out", help="write the table here instead (no licence file, no TOC)")
    p.add_argument("--no-toc", action="store_true", help="do not add the TOC line")
    p.add_argument("--check", action="store_true", help="exit 1 when the committed table differs from the source")
    args = p.parse_args(argv)
    try:
        meta, classes = read_source(args.source)
    except (OSError, ValueError, SourceError) as e:
        print(f"make_talent_trees: {e}", file=sys.stderr)
        return 2
    text = lua_text(meta, classes)
    if args.check:
        try:
            with open(args.out or TABLE, encoding="utf-8") as f:
                same = f.read() == text
        except OSError:
            same = False
        print("make_talent_trees: " + ("up to date" if same else "differs from the source"))
        return 0 if same else 1
    if args.out:
        write(args.out, text)
    else:
        write(TABLE, text)
        write(LICENSE_FILE, license_text(meta))
        if not args.no_toc and add_toc_line():
            print("make_talent_trees: added Data\\TalentTrees.lua to the TOC")
    missing = [c for c in CLASSES if c not in classes]
    print(f"make_talent_trees: {len(classes)} classes written"
          + (f"; not in the source: {', '.join(missing)}" if missing else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())
