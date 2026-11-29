"""Builds AzerothAccord/Data/ProfTables.lua, the profession tables the client does not give (M17.2; SPEC-21 §4; SPEC-10
Q87-Q94, answered by the owner on 2026-11-29: "as proposed").

The source is a LOCAL copy of CMaNGOS Classic-DB (the content database of mangos-classic, patch 1.12): a shallow
`git clone` of its public repository into a folder OUTSIDE this repository. The tool never downloads anything and the
database is never committed: only the built tables are. Classic-DB is GPL-3.0, but its README and COPYRIGHT.md say that
the World of Warcraft content in it is Blizzard's, all rights reserved, used by CMaNGOS as fair use. So the tool takes
ONLY numeric columns (ids, costs, skill levels, coordinates): a text column (names, comments, the `locales_` tables) is
never read into a table, the parser drops every quoted value as it reads it, and the client gives the names (SPEC-21
§4.1). Nothing comes from QuestieDB, Wowhead, other addons or the client's files.

The game rules the tables need are not data of Classic-DB: they are written in Data/ProfData.lua with the credit to the
CMaNGOS core (mangos-classic, GPL-2.0-or-later): the gathering bands, the skinning level, the fishing chance.

Tables (each a list of rows of whole numbers, first column ascending; Data/ProfData.lua decodes them):
  trainer   spell skill req cost level      recipe spells taught by trainers: the recipe's spell (not the trainer's
                                            "learn" spell), its profession, the lowest required skill (the orange
                                            threshold), the lowest cost in copper and the lowest character level
  rank      skill max req level cost spell  the ranks (Apprentice ... Artisan): the maximum they give, the skill and
                                            character level required, the cost, the spell of the rank
  trainerNpc npc skill                      which trainers teach which profession
  item      item spell skill req src        recipe items: the recipe spell they teach, the profession, the required
                                            skill (orange) and where they come from (src bits, SRC below)
  vendor    item npc limited                the vendors of a recipe item (limited = 1 for a limited stock)
  quest     item quest                      the quests that reward a recipe item
  npc       npc map x y                     where a trainer or a recipe vendor stands (its first spawn), world yards
  fishing   area base                       the base fishing skill of an area or sub-area (may be negative)
  fish      area item                       the fish of an area that a recipe uses (Fishing + Cooking)
  node      item skill map x y count        mining veins and herbs by the item they give: the 5 densest places
  skin      band map x y count              skinnable creatures by level band (5 levels): the 5 densest places

Encoding (the same idea as Recipes.Encode): the numbers of a table row by row, the first column as the difference from
the previous row, the signed columns zigzag-coded, each value a varint (7 bits per byte, the high bit says another byte
follows), the bytes in Base64, cut into lines of 96 characters. The file's first line holds the SHA-256 of the rest:
tools/check_addon.py recomputes it, so a hand edit fails the check (the tables are rebuilt by this tool, never by hand).

Usage:
  python -I -X utf8 tools/make_prof_tables.py --source <classic-db folder>              writes the files below
  python -I -X utf8 tools/make_prof_tables.py --source <folder> --check                 exit 1 if the table differs
  python -I -X utf8 tools/make_prof_tables.py --source <folder> --report                prints what it would write
Output (committed and shipped):
  AzerothAccord/Data/ProfTables.lua          the tables, with the source, the commit and the licence in the header
  AzerothAccord/Data/ProfTables-LICENSE.txt  Classic-DB's LICENSE.md (GPL-3.0), COPYRIGHT.md and README note, and
                                             what Accord takes
"""
import argparse
import base64
import gzip
import hashlib
import io
import math
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(ROOT, "AzerothAccord", "Data")
TABLE = os.path.join(DATA, "ProfTables.lua")
LICENSE_FILE = os.path.join(DATA, "ProfTables-LICENSE.txt")

SOURCE_NAME = "CMaNGOS Classic-DB"
REPOSITORY = "https://github.com/cmangos/classic-db"
LICENCE = "GPL-3.0"
RULES_NAME = "CMaNGOS core (mangos-classic)"
RULES_LICENCE = "GPL-2.0-or-later"
FORMAT = 1
LINE = 96

# The tables, their columns and the signed ones. tools/check_addon.py reads this list: every table of the file must be
# here, with this licence.
TABLES = {
    "trainer": ("spell skill req cost level", ""),
    "rank": ("skill max req level cost spell", ""),
    "trainerNpc": ("npc skill", ""),
    "item": ("item spell skill req src", ""),
    "vendor": ("item npc limited", ""),
    "quest": ("item quest", ""),
    "npc": ("npc map x y", "x y"),
    "fishing": ("area base", "base"),
    "fish": ("area item", ""),
    "node": ("item skill map x y count", "x y"),
    "skin": ("band map x y count", "x y"),
}
ORDER = list(TABLES)

# The professions of SPEC-21 §5 by skill line id (the client's ids; Lockpicking is in no table, SPEC-10 Q93).
CRAFTING = {171: "Alchemy", 164: "Blacksmithing", 333: "Enchanting", 202: "Engineering", 165: "Leatherworking",
            197: "Tailoring", 185: "Cooking", 129: "First Aid"}
GATHERING = {186: "Mining", 182: "Herbalism", 393: "Skinning", 356: "Fishing"}
PROFESSIONS = {**CRAFTING, **GATHERING}
MINING, HERBALISM = 186, 182

# Where a recipe item comes from (the `src` column).
SRC = {"vendor": 1, "limited": 2, "drop": 4, "world": 8, "quest": 16}
WORLD_DROP = 10          # more creatures than this drop it: a world drop (SPEC-21 §4.3)
PLACES = 5               # densest places kept per node item or skinning band (SPEC-21 §4.5)
CELL = 250.0             # yards: the side of the square in which spawns are counted together
WORLD_MAPS = (0, 1)      # Eastern Kingdoms and Kalimdor: the places to go gathering (no instances)
BAND = 5                 # creature levels per skinning band

# Spell effects (Classic-DB `spell_template`, numbers of the 1.12 client).
EFFECT_LEARN_SPELL = 36
EFFECT_SKILL = 118
EFFECT_CREATE_ITEM = 24
ITEM_CLASS_RECIPE, ITEM_CLASS_TRADE, ITEM_SUBCLASS_HERB = 9, 7, 9
GO_TYPE_CHEST = 3

NUMERIC = re.compile(r"^(tinyint|smallint|mediumint|int|bigint|float|double|decimal)$")
TOKEN = re.compile(r"'(?:[^'\\]|\\.)*'|NULL|[-+0-9.eE]+|\(|\)|,|;")
COLUMN = re.compile(r"^\s+`(\w+)`\s+(\w+)")
WANT = ("npc_trainer", "npc_trainer_template", "item_template", "creature_template", "quest_template",
        "creature_loot_template", "reference_loot_template", "gameobject_loot_template", "gameobject_template",
        "gameobject", "creature", "npc_vendor", "npc_vendor_template", "skill_fishing_base_level",
        "fishing_loot_template", "spell_template")


class SourceError(Exception):
    pass


# ----------------------------------------------------------------------------------------------------------------------
# The source
# ----------------------------------------------------------------------------------------------------------------------
def read_text(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def git_commit(folder):
    """The commit of a git checkout, read from its files (no git command runs in the source folder)."""
    git = os.path.join(folder, ".git")
    if not os.path.isdir(git):
        raise SourceError(f"{folder} is not a git checkout (no .git): clone the repository, do not copy it")
    head = read_text(os.path.join(git, "HEAD")).strip()
    if not head.startswith("ref:"):
        sha = head
    else:
        ref = head.split(None, 1)[1].strip()
        path = os.path.join(git, *ref.split("/"))
        if os.path.isfile(path):
            sha = read_text(path).strip()
        else:
            sha = ""
            packed = os.path.join(git, "packed-refs")
            if os.path.isfile(packed):
                for line in read_text(packed).splitlines():
                    parts = line.split()
                    if len(parts) == 2 and parts[1] == ref:
                        sha = parts[0]
    if not re.fullmatch(r"[0-9a-f]{40}", sha):
        raise SourceError(f"cannot read the commit of {folder}")
    return sha


def dump_path(folder):
    full = os.path.join(folder, "Full_DB")
    names = sorted(n for n in os.listdir(full) if n.endswith((".sql.gz", ".sql"))) if os.path.isdir(full) else []
    if len(names) != 1:
        raise SourceError(f"{full} must hold exactly one .sql.gz dump, found {names}")
    return os.path.join(full, names[0])


def check_licence(folder):
    """LICENSE.md must be the GPL v3; COPYRIGHT.md and the README's note go to the licence file."""
    licence = read_text(os.path.join(folder, "LICENSE.md"))
    if "GNU GENERAL PUBLIC LICENSE" not in licence or "Version 3" not in licence:
        raise SourceError("LICENSE.md is not the GNU GPL version 3: the licence changed, ask the owner (SPEC-10 Q87)")
    copyright_md = read_text(os.path.join(folder, "COPYRIGHT.md"))
    if "Blizzard" not in copyright_md:
        raise SourceError("COPYRIGHT.md does not have the note on Blizzard's material: read it again before using it")
    readme = read_text(os.path.join(folder, "README.md"))
    lines = readme.splitlines()
    start = next((i for i, line in enumerate(lines) if "released under the GPL" in line), None)
    if start is None:
        raise SourceError("README.md has no licence paragraph: read it again before using it")
    end = next((i for i in range(start, len(lines)) if lines[i].startswith("---")), len(lines)) - 1
    note = [line.rstrip() for line in lines[start:end]]
    while note and not note[-1].strip():
        note.pop()
    if not any("Blizzard" in line for line in note):
        raise SourceError("the licence paragraph of README.md does not name Blizzard's material")
    return licence, copyright_md, note


def parse_dump(path, want=WANT):
    """{table: (columns, rows)} of the tables in `want`. Only numeric columns keep their values: a quoted value (a text)
    becomes None while it is read, so no text of the game ever reaches the tables."""
    columns, rows = {}, {name: [] for name in want}
    current = None
    opener = gzip.open if path.endswith(".gz") else open
    with opener(path, "rt", encoding="utf-8", errors="replace") as f:
        for line in f:
            if line.startswith("CREATE TABLE `"):
                current = line.split("`")[1]
                columns[current] = []
            elif current and line.startswith("  `"):
                m = COLUMN.match(line)
                if m:
                    columns[current].append((m.group(1), m.group(2).lower()))
            elif line.startswith("INSERT INTO `"):
                name = line.split("`")[1]
                if name not in rows:
                    continue
                row = None
                for tok in TOKEN.findall(line[line.index("VALUES") + 6:]):
                    if tok == "(":
                        row = []
                    elif tok == ")":
                        rows[name].append(row)
                        row = None
                    elif tok in (",", ";") or row is None:
                        continue
                    elif tok == "NULL" or tok[0] == "'":
                        row.append(None)
                    else:
                        row.append(float(tok) if any(c in tok for c in ".eE") else int(tok))
    out = {}
    for name in want:
        if name not in columns:
            raise SourceError(f"the dump has no table `{name}`")
        out[name] = (columns[name], rows[name])
    return out


class Table:
    """The rows of one table of the dump, read through numeric columns only."""

    def __init__(self, name, columns, rows):
        self.name = name
        self.index = {}
        for i, (col, kind) in enumerate(columns):
            self.index[col] = (i, kind)
        self.rows = rows

    def col(self, col):
        if col not in self.index:
            raise SourceError(f"`{self.name}` has no column `{col}`")
        i, kind = self.index[col]
        if not NUMERIC.match(kind):
            raise SourceError(f"`{self.name}`.`{col}` is a {kind} column: only numbers and ids are taken (Q87)")
        return i

    def get(self, *cols):
        idx = [self.col(c) for c in cols]
        for row in self.rows:
            yield tuple(row[i] if row[i] is not None else 0 for i in idx)


# ----------------------------------------------------------------------------------------------------------------------
# The tables
# ----------------------------------------------------------------------------------------------------------------------
def r(v):
    return int(math.floor(v + 0.5))


def densest(spawns, keep=PLACES):
    """The `keep` cells of CELL yards with most spawns: [(map, x, y, count)], x and y the mean of the cell's spawns."""
    cells = {}
    for m, x, y in spawns:
        key = (m, math.floor(x / CELL), math.floor(y / CELL))
        c = cells.setdefault(key, [0, 0.0, 0.0])
        c[0] += 1
        c[1] += x
        c[2] += y
    ranked = sorted(cells.items(), key=lambda kv: (-kv[1][0], kv[0]))
    return [(k[0], r(c[1] / c[0]), r(c[2] / c[0]), c[0]) for k, c in ranked[:keep]]


def build(db):
    t = {name: Table(name, *db[name]) for name in db}
    spells = {}
    for row in t["spell_template"].get("Id", "Effect1", "Effect2", "Effect3", "EffectTriggerSpell1",
                                       "EffectTriggerSpell2", "EffectTriggerSpell3", "EffectMiscValue1",
                                       "EffectMiscValue2", "EffectMiscValue3", "EffectBasePoints1",
                                       "EffectBasePoints2", "EffectBasePoints3", "Reagent1", "Reagent2", "Reagent3",
                                       "Reagent4", "Reagent5", "Reagent6", "Reagent7", "Reagent8",
                                       "RequiresSpellFocus", "EffectItemType1", "EffectItemType2", "EffectItemType3"):
        spells[row[0]] = row
    created = set()     # items some spell creates (crafted, so not a fish nor an ore)
    for s in spells.values():
        for i in range(3):
            if s[1 + i] == EFFECT_CREATE_ITEM and s[22 + i]:
                created.add(s[22 + i])

    def reagents_of(spell):
        s = spells.get(spell)
        return {x for x in s[13:21] if x and x > 0} if s else set()

    def learnt(spell):
        """The spell a "learn" spell teaches, or None."""
        s = spells.get(spell)
        if not s:
            return None
        for i in range(3):
            if s[1 + i] == EFFECT_LEARN_SPELL and s[4 + i]:
                return s[4 + i]
        return None

    def rank_of(spell):
        """(skill, max) when `spell` is a rank of a profession (it sets the skill's step), else None."""
        s = spells.get(spell)
        if not s:
            return None
        for i in range(3):
            if s[1 + i] == EFFECT_SKILL and s[7 + i] in PROFESSIONS:
                return s[7 + i], 75 * (s[10 + i] + 1)
        return None

    # Trainers: creatures with their own list, and creatures that use a template list.
    creature_tpl = {}
    for entry, trainer_tpl, vendor_tpl, loot, skin, minlvl in t["creature_template"].get(
            "Entry", "TrainerTemplateId", "VendorTemplateId", "LootId", "SkinningLootId", "MinLevel"):
        creature_tpl[entry] = (trainer_tpl, vendor_tpl, loot, skin, minlvl)
    lists = {}
    for src_name, owner in (("npc_trainer", "npc"), ("npc_trainer_template", "tpl")):
        for entry, spell, cost, skill, req, level in t[src_name].get(
                "entry", "spell", "spellcost", "reqskill", "reqskillvalue", "reqlevel"):
            lists.setdefault((owner, entry), []).append((spell, cost, skill, req, level))
    trainer_npcs = {}
    for npc, (trainer_tpl, *_rest) in creature_tpl.items():
        own = lists.get(("npc", npc), []) + (lists.get(("tpl", trainer_tpl), []) if trainer_tpl else [])
        if own:
            trainer_npcs[npc] = own
    trainer, ranks, teaches = {}, {}, set()
    for npc in sorted(trainer_npcs):
        for spell, cost, skill, req, level in trainer_npcs[npc]:
            taught = learnt(spell)
            if not taught:
                continue
            rank = rank_of(taught)
            if rank:
                key = rank
                old = ranks.get(key)
                row = (req, level, cost, taught)
                ranks[key] = row if old is None or row < old else old
                teaches.add((npc, rank[0]))
            elif skill in PROFESSIONS:
                old = trainer.get(taught)
                if old is None:
                    trainer[taught] = [skill, req, cost, level]
                else:
                    old[1], old[2], old[3] = min(old[1], req), min(old[2], cost), min(old[3], level)
                teaches.add((npc, skill))

    # Recipe items: class 9 with a "learn" spell for a recipe of a profession.
    items = {}
    item_info = {}
    for entry, cls, sub, quality, skill, rank_req, s1, s2 in t["item_template"].get(
            "entry", "class", "subclass", "Quality", "RequiredSkill", "RequiredSkillRank", "spellid_1", "spellid_2"):
        item_info[entry] = (cls, sub, quality)
        if cls != ITEM_CLASS_RECIPE or skill not in PROFESSIONS:
            continue
        taught = learnt(s1) or learnt(s2)
        if taught:
            items[entry] = [taught, skill, rank_req, 0]

    # Loot: which loot ids and references hold an item (references followed to any depth).
    def loot_index(table):
        direct, refs = {}, {}
        for entry, item, chance, ref in t[table].get("entry", "item", "ChanceOrQuestChance", "mincountOrRef"):
            if ref < 0:
                refs.setdefault(entry, set()).add(-ref)
            else:
                direct.setdefault(entry, []).append((item, chance))
        return direct, refs

    ref_direct, ref_refs = loot_index("reference_loot_template")
    ref_items = {}

    def items_of_ref(ref, seen=()):
        if ref in ref_items:
            return ref_items[ref]
        if ref in seen:
            return set()
        out = {item for item, _ in ref_direct.get(ref, [])}
        for sub in ref_refs.get(ref, ()):
            out |= items_of_ref(sub, seen + (ref,))
        ref_items[ref] = out
        return out

    def loot_items(direct, refs, entry):
        out = {item: chance for item, chance in direct.get(entry, [])}
        for ref in refs.get(entry, ()):
            for item in items_of_ref(ref):
                out.setdefault(item, 0)
        return out

    cre_direct, cre_refs = loot_index("creature_loot_template")
    drop_count = {}
    for npc, (_t, _v, loot, _s, _l) in creature_tpl.items():
        if loot:
            for item in loot_items(cre_direct, cre_refs, loot):
                if item in items:
                    drop_count[item] = drop_count.get(item, 0) + 1
    go_direct, go_refs = loot_index("gameobject_loot_template")
    go_drops = set()
    for entry in set(go_direct) | set(go_refs):
        for item in loot_items(go_direct, go_refs, entry):
            if item in items:
                go_drops.add(item)
    for item, n in drop_count.items():
        items[item][3] |= SRC["drop"] | (SRC["world"] if n > WORLD_DROP else 0)
    for item in go_drops:
        items[item][3] |= SRC["drop"]

    # Vendors of recipe items.
    vendor_lists = {}
    for src_name, owner in (("npc_vendor", "npc"), ("npc_vendor_template", "tpl")):
        for entry, item, maxcount in t[src_name].get("entry", "item", "maxcount"):
            vendor_lists.setdefault((owner, entry), []).append((item, maxcount))
    vendors = {}
    for npc, (_t, vendor_tpl, *_rest) in creature_tpl.items():
        for item, maxcount in vendor_lists.get(("npc", npc), []) + vendor_lists.get(("tpl", vendor_tpl), []):
            if item in items:
                key = (item, npc)
                vendors[key] = max(vendors.get(key, 0), 1 if maxcount > 0 else 0)
    for (item, _npc), limited in vendors.items():
        items[item][3] |= SRC["vendor"] | (SRC["limited"] if limited else 0)

    # Quests that reward a recipe item.
    quests = set()
    qcols = ["entry"] + [f"RewItemId{i}" for i in range(1, 5)] + [f"RewChoiceItemId{i}" for i in range(1, 7)]
    for row in t["quest_template"].get(*qcols):
        for item in row[1:]:
            if item in items:
                quests.add((item, row[0]))
                items[item][3] |= SRC["quest"]

    # Where the trainers and the vendors stand: their first spawn.
    wanted = {npc for npc, _ in teaches} | {npc for _, npc in vendors}
    places = {}
    creature_spawns = {}
    for guid, cid, m, x, y in t["creature"].get("guid", "id", "map", "position_x", "position_y"):
        creature_spawns.setdefault(cid, []).append((guid, m, x, y))
    for npc in wanted:
        spawns = sorted(creature_spawns.get(npc, []))
        if spawns:
            _g, m, x, y = spawns[0]
            places[npc] = (m, r(x), r(y))

    # Fishing: the base skill per area, and the fish a recipe uses.
    fishing = {area: base for area, base in t["skill_fishing_base_level"].get("entry", "skill")}
    reagents = set()
    for spell in set(trainer) | {v[0] for v in items.values()}:
        reagents |= reagents_of(spell)
    fl_direct, fl_refs = loot_index("fishing_loot_template")
    fish = set()
    for area in set(fl_direct) | set(fl_refs):
        if area == 0:
            continue    # junk loot of a failed cast
        for item in loot_items(fl_direct, fl_refs, area):
            info = item_info.get(item)
            if item in reagents and item not in created and info and info[2] >= 1:
                fish.add((area, item))

    # Gathering nodes: chests whose loot gives a herb (Herbalism) or an ore (Mining), by that item. The ores are the
    # reagents of the smelting spells: the spells that need the same spell focus (the forge) as the smelting recipes
    # the Mining trainers teach, so the smelting learnt with the skill itself counts too; bars are not ores.
    focus = {spells[s][21] for s, v in trainer.items() if v[0] == MINING and s in spells and spells[s][21]}
    focus = {max(focus, key=lambda f: sum(1 for s, v in trainer.items()
                                          if v[0] == MINING and s in spells and spells[s][21] == f))} if focus else set()
    ores = set()
    for spell, s in spells.items():
        if s[21] in focus:
            ores |= reagents_of(spell)
    ores -= created
    node_kind = {}
    for entry, gtype, loot in t["gameobject_template"].get("entry", "type", "data1"):
        if gtype != GO_TYPE_CHEST or not loot:
            continue
        best = None
        for item, chance in loot_items(go_direct, go_refs, loot).items():
            info = item_info.get(item)
            if not info:
                continue
            if info[0] == ITEM_CLASS_TRADE and info[1] == ITEM_SUBCLASS_HERB:
                kind = HERBALISM
            elif item in ores:
                kind = MINING
            else:
                continue
            cand = (-abs(chance), item, kind)
            best = cand if best is None or cand < best else best
        if best:
            node_kind[entry] = (best[1], best[2])
    node_spawns = {}
    for gid, m, x, y in t["gameobject"].get("id", "map", "position_x", "position_y"):
        if gid in node_kind and m in WORLD_MAPS:
            node_spawns.setdefault(node_kind[gid], []).append((m, x, y))
    nodes = []
    for (item, kind), spawns in sorted(node_spawns.items()):
        for m, x, y, n in densest(spawns):
            nodes.append((item, kind, m, x, y, n))

    # Skinning: creatures with skinning loot, by level band.
    skin_spawns = {}
    for cid, m, x, y in t["creature"].get("id", "map", "position_x", "position_y"):
        info = creature_tpl.get(cid)
        if info and info[3] and m in WORLD_MAPS and info[4] > 0:
            band = (info[4] - 1) // BAND * BAND + 1
            skin_spawns.setdefault(band, []).append((m, x, y))
    skin = []
    for band, spawns in sorted(skin_spawns.items()):
        for m, x, y, n in densest(spawns):
            skin.append((band, m, x, y, n))

    return {
        "trainer": sorted((s, *v) for s, v in trainer.items()),
        "rank": sorted((k[0], k[1], *v) for k, v in ranks.items()),
        "trainerNpc": sorted(teaches),
        "item": sorted((i, *v) for i, v in items.items()),
        "vendor": sorted((i, n, lim) for (i, n), lim in vendors.items()),
        "quest": sorted(quests),
        "npc": sorted((n, *p) for n, p in places.items()),
        "fishing": sorted(fishing.items()),
        "fish": sorted(fish),
        "node": nodes,
        "skin": skin,
    }


# ----------------------------------------------------------------------------------------------------------------------
# Encoding and output
# ----------------------------------------------------------------------------------------------------------------------
def encode(rows, cols, signed):
    names = cols.split()
    zig = [n in signed.split() for n in names]
    out = bytearray()
    previous = 0
    for row in rows:
        if len(row) != len(names):
            raise SourceError(f"a row of {len(row)} values for columns {cols!r}")
        for i, v in enumerate(row):
            if not isinstance(v, int):
                raise SourceError(f"{v!r} is not a whole number")
            if i == 0:
                v, previous = v - previous, v
                if v < 0:
                    raise SourceError("the first column is not ascending")
            if zig[i]:
                v = v * 2 if v >= 0 else -v * 2 - 1
            elif v < 0:
                raise SourceError(f"a negative value in the unsigned column {names[i]!r}")
            while v >= 128:
                out.append(v % 128 + 128)
                v //= 128
            out.append(v)
    return base64.b64encode(bytes(out)).decode("ascii")


def render_body(tables, commit, date):
    lines = [
        "-- ProfTables: the profession tables the client does not give (M17.2; SPEC-21 §4; SPEC-10 Q87-Q94).",
        "-- GENERATED by tools/make_prof_tables.py: do not edit by hand (the first line is the SHA-256 of the rest,",
        "-- which tools/check_addon.py recomputes). Decoded by Data/ProfData.lua, only while `professions` is on.",
        f"-- Source: {SOURCE_NAME} ({LICENCE}), commit {commit} ({date}); licence notes in",
        "-- Data/ProfTables-LICENSE.txt. Only numbers and ids: no name or text of the game (they come from the client).",
        "local ADDON_NAME, ns = ...",
        "ns = ns or {}",
        "ns.ProfTables = {",
        f"\tFORMAT = {FORMAT},",
        f'\tSOURCE = {{ name = "{SOURCE_NAME}", licence = "{LICENCE}", commit = "{commit}", date = "{date}",',
        f'\t\trules = "{RULES_NAME}", rulesLicence = "{RULES_LICENCE}" }},',
        "\ttables = {",
    ]
    for name in ORDER:
        cols, signed = TABLES[name]
        rows = tables[name]
        text = encode(rows, cols, signed)
        lines.append(f'\t\t{name} = {{ cols = "{cols}", signed = "{signed}", rows = {len(rows)}, '
                     f'licence = "{LICENCE}", data = {{')
        for i in range(0, len(text), LINE):
            lines.append(f'\t\t\t"{text[i:i + LINE]}",')
        lines.append("\t\t} },")
    lines += ["\t},", "}", "if ns.addon then ns.addon.ProfTables = ns.ProfTables end", ""]
    return "\n".join(lines)


def render(tables, commit, date):
    body = render_body(tables, commit, date)
    return f"-- sha256: {hashlib.sha256(body.encode('utf-8')).hexdigest()}\n" + body


def body_hash_ok(text):
    """True when the first line of a generated file is the SHA-256 of the rest (tools/check_addon.py)."""
    first, _, body = text.partition("\n")
    m = re.fullmatch(r"-- sha256: ([0-9a-f]{64})", first.strip())
    return bool(m) and hashlib.sha256(body.encode("utf-8")).hexdigest() == m.group(1)


def render_licence(licence, copyright_md, note, commit, date):
    parts = [
        "Azeroth Accord: the licence notes of Data/ProfTables.lua (M17.2; SPEC-21 §4; SPEC-10 Q87).",
        "",
        f"Source: {SOURCE_NAME}, {REPOSITORY}, commit {commit} ({date}).",
        f"Licence of the database: {LICENCE} (its LICENSE.md, copied below).",
        "",
        "What Accord takes: only numbers and ids read from numeric columns (recipe, item, NPC, quest and area ids, skill",
        "levels, costs in copper, map coordinates), never a text (no name, comment or locale table): the client gives the",
        "names. The tables were built by tools/make_prof_tables.py from a local copy; the database itself is not in the",
        "addon nor in its repository. What changed: the rows were selected, aggregated (the lowest required skill and cost",
        "of a recipe among its trainers, the five densest places of a gathering node or a skinning band) and encoded.",
        "",
        f"The game rules the tables need (gathering bands, skinning level, fishing chance) are written in Accord's own code",
        f"(Data/ProfData.lua) after the {RULES_NAME}, licence {RULES_LICENCE}; no code was copied.",
        "",
        "The note of the database on Blizzard's material (its README.md):",
        "",
    ]
    parts += [("  " + line).rstrip() for line in note]
    parts += ["", "=" * 100, "COPYRIGHT.md of " + SOURCE_NAME, "=" * 100, "", copyright_md.strip(), "",
              "=" * 100, "LICENSE.md of " + SOURCE_NAME, "=" * 100, "", licence.strip(), ""]
    return "\n".join(parts)


def commit_date(folder, commit):
    """The date of the commit when the shallow clone has it loose; else today's build date is not used (stays empty)."""
    import zlib
    obj = os.path.join(folder, ".git", "objects", commit[:2], commit[2:])
    if os.path.isfile(obj):
        with open(obj, "rb") as f:
            raw = zlib.decompress(f.read()).decode("utf-8", "replace")
        m = re.search(r"^committer .* (\d+) ([+-]\d{4})$", raw, re.M)
        if m:
            import datetime
            return datetime.datetime.utcfromtimestamp(int(m.group(1))).strftime("%Y-%m-%d")
    return "unknown"


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--source", required=True, help="a local git clone of cmangos/classic-db")
    p.add_argument("--date", help="the date of the commit (YYYY-MM-DD) when the clone does not give it")
    p.add_argument("--check", action="store_true", help="exit 1 when the files differ from what the source gives")
    p.add_argument("--report", action="store_true", help="print the tables' sizes, write nothing")
    args = p.parse_args(argv)
    try:
        folder = os.path.abspath(args.source)
        if os.path.normcase(folder + os.sep).startswith(os.path.normcase(ROOT + os.sep)):
            raise SourceError("the source must be outside this repository (the database is never committed)")
        commit = git_commit(folder)
        date = args.date or commit_date(folder, commit)
        licence, copyright_md, note = check_licence(folder)
        tables = build(parse_dump(dump_path(folder)))
    except (SourceError, OSError) as e:
        sys.stderr.write(f"make_prof_tables: {e}\n")
        return 2
    lua = render(tables, commit, date)
    lic = render_licence(licence, copyright_md, note, commit, date)
    if args.report:
        for name in ORDER:
            cols, signed = TABLES[name]
            print(f"{name:11} {len(tables[name]):6} rows {len(base64.b64decode(encode(tables[name], cols, signed))):7} bytes")
        print(f"ProfTables.lua {len(lua.encode('utf-8'))} bytes, commit {commit} ({date})")
        return 0
    if args.check:
        same = True
        for path, text in ((TABLE, lua), (LICENSE_FILE, lic)):
            if not os.path.isfile(path) or read_text(path) != text:
                print(f"{os.path.relpath(path, ROOT)} differs from what the source gives")
                same = False
        return 0 if same else 1
    for path, text in ((TABLE, lua), (LICENSE_FILE, lic)):
        with io.open(path, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
        print(f"wrote {os.path.relpath(path, ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
