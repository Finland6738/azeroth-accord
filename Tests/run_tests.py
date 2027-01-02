"""Offline tests of Azeroth Accord: the addon runs in Lua 5.1 (through lupa) on a mock WoW client.

Usage: python -X utf8 Tests/run_tests.py [filter] [-v] [--long] [--shard K/N] [--skip TEXT]
  filter   run only the tests whose "file > group > test" name contains this text, or one of several with | between them
           ("test_store.lua|test_config.lua"); case-insensitive
  --shard K/N  run only part K of N of the test files (1 <= K <= N). The parts have about the same run time: the files
           go, longest first, to the lightest part, by the seconds of Tests/shard_weights.json (a file missing there
           counts as DEFAULT_WEIGHT). Together the parts are the whole suite. No GitHub workflow
           runs the tests since 2026-12-26 (ADR 0014).
  --skip TEXT  leave out the tests whose full name contains this text, or one of several with | between them, for example
           --skip "50 clients|traffic budget" (the simulations of a whole guild, some minutes each)
  -v       print a traceback under every failure
  --long   also run the long scenarios (the 1000 logins of SPEC-11 §6.5: 3-5 GB of memory and a few minutes); the
           same as the environment variable AZACCORD_LONG=1
AZACCORD_PAGES=top runs the tests with the pages of a section in the tabs at the top instead of the menu at the side (#755).
Exit code: 0 all tests passed, 1 a test failed, 2 the harness could not start (lupa or libraries missing, bad TOC).

Adapted from Azeroth Guild Finder (Tests/run_tests.py), same owner, GPL-3.0 (ADR 0018).

What it does (ADR 0016): reads AzerothAccord.toc, follows every embeds.xml / Include / Script, loads the mock client
(Tests/mock/*.lua), then the addon files in TOC order exactly like the client (each file gets the addon name and a
private table), restores SavedVariables, fires ADDON_LOADED / PLAYER_LOGIN / PLAYER_ENTERING_WORLD and runs every
Tests/test_*.lua, each test on a freshly built client. The Ace3 and LibDBIcon libraries are the real ones from
AzerothAccord/Libs/ (tools/fetch_libs.py downloads them; this script runs it when they are missing).
"""
import hashlib
import json
import os
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
ADDON_NAME = "AzerothAccord"
ADDON_DIR = os.path.join(ROOT, ADDON_NAME)
LUPA_PINNED = "2.8"
KIT_MOCK = os.path.join(ADDON_DIR, "Libs", "AzerothKit", "Mock")   # the mock client of azeroth-kit (M43.3)
# The Forever API dump is optional: with it the mock rejects event names the client does not have.
API_DUMP = os.environ.get("AZACCORD_API_DUMP") or os.path.join(os.path.dirname(ROOT), "WoW-Addons", "docs", "api.json")


def die(message, code=2):
    sys.stderr.write(message + "\n")
    sys.exit(code)


try:
    from lupa import lua51
    import lupa
except ImportError:
    die(f"lupa is required: python -m pip install lupa=={LUPA_PINNED}")


def rel(path):
    return os.path.relpath(path, ROOT).replace(os.sep, "/")


def split_path(value):
    return re.split(r"[\\/]", value.strip())


def read_toc(path):
    """Returns ({field: value}, [file lines in order])."""
    fields, files = {}, []
    with open(path, encoding="utf-8-sig") as f:
        for raw in f.read().splitlines():
            line = raw.strip()
            m = re.match(r"^##\s*([^:]+?)\s*:\s*(.*)$", line)
            if m:
                fields[m.group(1)] = m.group(2)
            elif line and not line.startswith("#"):
                files.append(re.sub(r"\s*\[[^\]]*\]\s*$", "", line))   # [AllowLoadGameMode ...] and similar
    return fields, files


def local_name(element):
    return element.tag.rsplit("}", 1)[-1]


def exact_case(path):
    """True when every component of `path` below the repository root has exactly the case on disk (the client is
    case-insensitive and CI is not: a TOC line that works on Windows must still work on Linux)."""
    current = ROOT
    for part in os.path.relpath(path, ROOT).split(os.sep):
        if part not in os.listdir(current):
            return False
        current = os.path.join(current, part)
    return True


def expand(files, base, plan, missing):
    """Appends {path, name | code} entries for every Lua file, following XML files in document order."""
    for entry in files:
        path = os.path.join(base, *split_path(entry))
        if not os.path.isfile(path) or not exact_case(path):
            missing.append(path)
            continue
        if path.lower().endswith(".xml"):
            expand_xml(path, plan, missing)
        else:
            plan.append({"path": path, "name": rel(path)})


def expand_xml(path, plan, missing):
    base = os.path.dirname(path)
    try:
        tree = ET.parse(path)
    except ET.ParseError as e:
        die(f"{rel(path)}: not valid XML ({e})")
    for element in tree.getroot().iter():
        kind = local_name(element)
        target = element.get("file")
        if kind in ("Script", "Include") and target:
            expand([target], base, plan, missing)
        elif kind == "Script" and (element.text or "").strip():
            plan.append({"code": element.text, "name": rel(path) + " (inline script)"})


def build_plan():
    toc = os.path.join(ADDON_DIR, ADDON_NAME + ".toc")
    if not os.path.isfile(toc):
        die(f"{rel(toc)} is missing")
    fields, files = read_toc(toc)
    plan, missing = [], []
    expand(files, ADDON_DIR, plan, missing)
    return fields, plan, missing


def load_events():
    """Names of the events of the Forever client, or None when the API dump is not available."""
    if not os.path.isfile(API_DUMP):
        return None
    with open(API_DUMP, encoding="utf-8") as f:
        dump = json.load(f)
    names = set()
    for system in dump.get("systems", []):
        for event in system.get("events", []):
            names.add(event.get("literalName") or event.get("name"))
    return sorted(n for n in names if n) or None


def b(text):
    return text.encode("utf-8")


def to_lua_list(lua, items):
    return lua.table_from([b(i) for i in items])


def zcompress(data, wbits, level):
    c = zlib.compressobj(level, zlib.DEFLATED, wbits)
    return c.compress(bytes(data)) + c.flush()


def zdecompress(data, wbits):
    try:
        d = zlib.decompressobj(wbits)
        out = d.decompress(bytes(data))
        out += d.flush()
        if not d.eof:
            return False, b"incomplete compressed data"
        return True, out
    except zlib.error as e:
        return False, b(str(e))


def bitop(op, a, b):
    """The 32-bit and / or / xor of the mock's `bit` library (a pure Lua loop of 32 steps per call made hashing slow)."""
    a, b = int(a) & 0xFFFFFFFF, int(b) & 0xFFFFFFFF
    return a & b if op == 1 else a | b if op == 2 else a ^ b


def read_old_client():
    """{test file: [how the names of its tests start]} of Tests/old_client.json; "" is the whole file."""
    with open(os.path.join(HERE, "old_client.json"), encoding="utf-8") as f:
        groups = json.load(f)["groups"]
    out = {}
    for group in groups:
        for entry in group["tests"]:
            name, _, start = entry.partition(" > ")
            if not os.path.isfile(os.path.join(HERE, name)):
                die(f"Tests/old_client.json names a file that is not there: {name}")
            out.setdefault(name, []).append(start)
    return out


DEFAULT_WEIGHT = 25   # seconds on a CI runner of a test file that Tests/shard_weights.json does not list (the median is about 20)


def shard_files(test_files, part, parts):
    """The files of part `part` of `parts` (both from 1), in name order. Every file is in exactly one part; the parts are
    balanced by the run time per file on CI (Tests/shard_weights.json: {"test_x.lua": seconds}). Before this the files went
    round-robin by name and one part (the one with the slow census, bingo and handbook files) ran past the 45 minutes of
    its job (2026-12-09)."""
    try:
        with open(os.path.join(HERE, "shard_weights.json"), encoding="utf-8") as f:
            weights = json.load(f)
    except (OSError, ValueError):
        weights = {}
    loads = [0.0] * parts
    chosen = [[] for _ in range(parts)]
    for f in sorted(test_files, key=lambda f: (-weights.get(f["name"], DEFAULT_WEIGHT), f["name"])):
        lightest = min(range(parts), key=lambda i: (loads[i], i))
        loads[lightest] += weights.get(f["name"], DEFAULT_WEIGHT)
        chosen[lightest].append(f)
    return sorted(chosen[part - 1], key=lambda f: f["name"])


def main(argv):
    skip = ""
    flt, verbose, long_runs = "", False, os.environ.get("AZACCORD_LONG") == "1"
    shard = None
    args = iter(argv)
    for arg in args:
        if arg == "-v":
            verbose = True
        elif arg == "--long":
            long_runs = True
        elif arg == "--skip":
            skip = next(args, "")
        elif arg == "--shard" or arg.startswith("--shard="):
            value = arg.partition("=")[2] or next(args, "")
            m = re.match(r"^(\d+)/(\d+)$", value)
            if not m or not 1 <= int(m.group(1)) <= int(m.group(2)):
                die(f"--shard wants K/N with 1 <= K <= N, not '{value}'")
            shard = (int(m.group(1)), int(m.group(2)))
        elif arg.startswith("-"):
            die(f"unknown option {arg}")
        else:
            flt = arg
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    if lupa.__version__ != LUPA_PINNED:
        print(f"note: lupa {lupa.__version__} is installed, the project pins {LUPA_PINNED}")

    fields, plan, missing = build_plan()
    if missing and any("Libs" in split_path(rel(m)) for m in missing):
        print("Libraries are missing: running tools/fetch_libs.py")
        result = subprocess.run([sys.executable, "-I", "-X", "utf8", os.path.join(ROOT, "tools", "fetch_libs.py")])
        if result.returncode != 0:
            die("Could not fetch the libraries. Run: python -I -X utf8 tools/fetch_libs.py")
        fields, plan, missing = build_plan()
    if missing:
        die("Files listed by the TOC or embeds.xml are missing:\n  " + "\n  ".join(rel(m) for m in missing))

    if not os.path.isfile(os.path.join(KIT_MOCK, "client.lua")):
        die("The mock client of azeroth-kit is missing: run python -I -X utf8 tools/kit.py fetch")

    def lua_files(folder):
        return [{"path": os.path.join(HERE, *folder.split("/"), n), "name": f"Tests/{folder}/{n}"}
                for n in sorted(os.listdir(os.path.join(HERE, *folder.split("/")))) if n.endswith(".lua")]

    mock_files = lua_files("mock")
    # Our old mock of the general part, for the tests of Tests/old_client.json (M43.4 deletes it): in place of our side of the kit's.
    old_mock_files = sorted(lua_files("mock/general") + [f for f in mock_files if "_kit" not in f["name"]],
                            key=lambda f: f["name"].rsplit("/", 1)[1])
    old_client = read_old_client()
    test_files = [{"path": os.path.join(HERE, n), "name": n}
                  for n in sorted(os.listdir(HERE)) if re.match(r"^test_.*\.lua$", n)]
    if shard:
        test_files = shard_files(test_files, *shard)
    saved_vars = [v.strip() for key in ("SavedVariables", "SavedVariablesPerCharacter")
                  for v in fields.get(key, "").split(",") if v.strip()]
    events = load_events()
    sim_path = os.path.join(HERE, "sim", "sim.lua")

    # encoding=None: Lua strings are bytes, so binary data (compressed payloads) passes through untouched.
    lua = lua51.LuaRuntime(encoding=None, unpack_returned_tuples=True, register_eval=False, register_builtins=False)

    def read_file(path):
        with open(path.decode("utf-8"), "rb") as f:
            return f.read()

    def log(text):
        sys.stdout.write(text.decode("utf-8", "replace"))
        sys.stdout.flush()

    cfg = lua.table_from({
        b"addonName": b(ADDON_NAME),
        b"assertPath": b(os.path.join(HERE, "lib", "assert.lua")),
        b"harnessPath": b(os.path.join(HERE, "lib", "harness.lua")),
        b"simPath": b(sim_path) if os.path.isfile(sim_path) else None,
        b"tocFields": lua.table_from({b(k): b(v) for k, v in fields.items()}),
        b"savedVars": to_lua_list(lua, saved_vars),
        b"plan": lua.table_from([lua.table_from({(b"code" if "code" in p else b"path"): b(p.get("code") or p["path"]),
                                                  b"name": b(p["name"])}) for p in plan]),
        b"mockFiles": lua.table_from([lua.table_from({b"path": b(f["path"]), b"name": b(f["name"])}) for f in mock_files]),
        b"oldMockFiles": lua.table_from([lua.table_from({b"path": b(f["path"]), b"name": b(f["name"])}) for f in old_mock_files]),
        b"oldClient": lua.table_from({b(n): lua.table_from([lua.table_from({b"name": b(s)}) for s in starts])
                                      for n, starts in old_client.items()}),
        b"readkit": lambda name: read_file(b(KIT_MOCK) + b"/" + name),
        b"testFiles": lua.table_from([lua.table_from({b"path": b(f["path"]), b"name": b(f["name"])}) for f in test_files]),
        b"events": lua.table_from({b(e): True for e in events}) if events else None,
        b"filter": b(flt),
        b"skip": b(skip),
        b"verbose": verbose,
        b"long": long_runs,
        b"readfile": read_file,
        b"log": log,
        b"zcompress": zcompress,
        b"zdecompress": zdecompress,
        b"bitop": bitop,
        b"fineclock": time.perf_counter,
        b"histories": int(os.environ.get("AZACCORD_HISTORIES", "0")) or None,   # Tests/test_engine_validity.lua
        b"pages": b(os.environ["AZACCORD_PAGES"]) if os.environ.get("AZACCORD_PAGES") in ("side", "top") else None,   # issue #755
        b"sha256": lambda text: hashlib.sha256(bytes(text)).digest(),
    })

    if not test_files:
        die("No Tests/test_*.lua files found")
    compile_chunk = lua.eval(b"function(src, name) local c, e = loadstring(src, name); if not c then error(e) end; return c end")
    chunk = compile_chunk(read_file(b(os.path.join(HERE, "lib", "harness.lua"))), b"@Tests/lib/harness.lua")
    H = chunk(cfg)
    print(f"Azeroth Accord offline tests: {len(plan)} addon files, {len(mock_files)} mock files"
          + ("" if events else ", API dump not found (event names are not validated)"))
    passed, failed, files, old = H.run()
    print(f"\n{passed + failed} tests in {files} files: {passed} passed, {failed} failed."
          + (f" On our old mock client (Tests/old_client.json): {old}." if old else ""))
    return 1 if failed or passed == 0 else 0   # running nothing is not a pass


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
