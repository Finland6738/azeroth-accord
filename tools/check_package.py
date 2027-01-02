"""Accord's check of the package: the check of azeroth-kit, then the rules only Accord has (ADR 0067, docs/RELEASING.md).

The kit's check_package (AzerothAccord/Libs/AzerothKit/tools/check_package.py, fetched by tools/kit.py fetch and never
edited) works out what the BigWigs packager ships and checks a package it made: the shipped folders, what the .toc and
the XML files load, every file of the addon and of the libraries, the licences, no tests, tools or documents, the version
filled in, and a made package compared with the sources. The rules only Accord has:

  * the kit does not ship while nothing loads it (KIT_HELD; ADR 0067). The kit's check wants it in the package, so
    kit.toml has the one exception in [allow.package]; a .toc or XML file that loads it then fails in the kit's check,
    for a file that is not there;
  * the assets folder (the sources of the media) does not ship;
  * LICENSE is the GPL text;
  * the textures, fonts and licences of REQUIRED_MEDIA are there, also when a file is gone from the folder;
  * the TOC keeps @project-version@ in the sources and has the tag in a made package; X-Curse-Project-ID is a number;
  * of the shared library only Comm, Jobs and Client are loaded, and a package holds no test, tool or document of it;
  * every Lua file of the addon is loaded;
  * no release is a development build (the --@debug@ block of Core/Config.lua).

Usage: python -I -X utf8 tools/check_package.py [--list]
       python -I -X utf8 tools/check_package.py --package <zip or .release> [--tag v1.0.0] [--list]

The package it compares with is worked out from the sources, so run it on the commit the package was made from.
Run tools/kit.py fetch first. Also called by tools/check_docs.py (check(), with a self-test of the rules above).
"""
import argparse
import importlib.util
import os
import re
import sys
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KIT_TOOL = os.path.join(ROOT, "AzerothAccord", "Libs", "AzerothKit", "tools", "check_package.py")
ADDON = "AzerothAccord/"          # the folder of the addon at the top of the package
TOC = "AzerothAccord.toc"
CONFIG = "Core/Config.lua"

KIT_HELD = "Libs/AzerothKit"   # fetched but neither loaded nor shipped (ADR 0067). M43.5 removes it, its uses, the `ignore`
                               # entry of .pkgmeta and the [allow.package] entry of kit.toml

# Media the package must carry (tools/make_media.py, make_icons.py, make_fonts.py and make_script_fonts.py write them;
# docs/third-party.md describes them).
TEXTURES = ["rr_fill_8", "rr_fill_12", "rr_fill_18", "rr_ring_8", "rr_ring_12", "rr_ring_18", "shadow", "glow_s", "glow_l",
            "pill", "circle", "circle_ring_32", "circle_ring_40", "blob_radial", "symbols", "logo_256", "logo_64", "nebula_dark_256", "nebula_light_256"]
FONT_FILES = {"Outfit": ["Regular", "Medium", "SemiBold"], "JetBrainsMono": ["Regular", "Medium"], "Orbitron": ["Bold"],
              "NotoSans": ["Regular"], "NotoSansKR": ["Regular"], "NotoSansSC": ["Regular"], "NotoSansTC": ["Regular"], "NotoSansJP": ["Regular"]}
REQUIRED_MEDIA = ([f"Media/{t}.tga" for t in TEXTURES]
                  + [f"Media/Fonts/{fam}-{style}.ttf" for fam, styles in FONT_FILES.items() for style in styles]
                  + [f"Media/Fonts/{fam}-OFL.txt" for fam in FONT_FILES]
                  + ["Media/symbols-LICENSE.txt"])   # Apache 2.0, with the icon atlas (tools/make_icons.py)
LICENSE_FIRST_LINE = "GNU GENERAL PUBLIC LICENSE"

# The shared library (ADR 0061, docs/third-party.md): these modules are loaded, and none of its other files.
LIBRARY = "Libs/AzerothLib/"
LIBRARY_LOADED = [f"{LIBRARY}{m}/{m}.xml" for m in ("AzerothLib-Comm-1.0", "AzerothLib-Jobs-1.0", "AzerothLib-Client-1.0")]
LIBRARY_LEFT_OUT = {"Examples", "Tests", "assets", "docs", "tools"}   # the folders in the `ignore:` of its own .pkgmeta
LIBRARY_LEFT_OUT_SUFFIXES = (".md", ".pyc", ".ini", ".toml")

DEBUG_OPEN, DEBUG_CLOSE = "--@debug@", "--@end-debug@"
DEV_TRUE = re.compile(r"\bDEV\s*=\s*true\b")


def load_kit():
    """The kit's check_package. Its folder has modules with the names of ours, so sys.path is put back after."""
    before = list(sys.path)
    spec = importlib.util.spec_from_file_location("kit_check_package", KIT_TOOL)
    module = importlib.util.module_from_spec(spec)
    try:
        spec.loader.exec_module(module)
    finally:
        sys.path[:] = before
    return module


def active_code(text):
    """The Lua text without long comments (--[==[ ... ]==]) and line comments (strings are not parsed; the check only
    looks for a DEV assignment)."""
    text = re.sub(r"--\[(=*)\[.*?\]\1\]", "", text, flags=re.S)
    return "\n".join(line.split("--", 1)[0] for line in text.splitlines())


def dev_problems(path, text, made):
    problems = []
    if made:
        if DEBUG_OPEN in text.replace("--[==[@debug@", ""):
            problems.append(f"{path}: still has an unprocessed {DEBUG_OPEN} marker")
    else:
        if text.count(DEBUG_OPEN) != text.count(DEBUG_CLOSE):
            problems.append(f"{path}: {DEBUG_OPEN} and {DEBUG_CLOSE} do not pair up")
        # What the packager does to a Lua file: it comments the debug block out.
        text = text.replace(DEBUG_OPEN, "--[==[@debug@").replace(DEBUG_CLOSE, DEBUG_CLOSE + "]==]")
    if DEV_TRUE.search(active_code(text)):
        problems.append(f"{path}: sets DEV = true outside a {DEBUG_OPEN} block, so a release would be a development build")
    return problems


def accord_problems(files, loaded, read, made, tag=None):
    """The rules only Accord has. files: the paths below the folder of the addon. loaded: those the .toc loads, through
    the XML files. read(path): the text of one. made: a package of the packager, not the sources."""
    problems = []
    if any(f.startswith(KIT_HELD + "/") for f in files):
        problems.append(f"{KIT_HELD} would ship while nothing loads it: keep it in `ignore` of .pkgmeta (KIT_HELD, ADR 0067)")
    problems += [f"{f} would ship: the sources of the media stay out" for f in sorted(files) if f.startswith("assets/")]

    if "LICENSE" not in files or LICENSE_FIRST_LINE not in read("LICENSE"):
        problems.append("LICENSE, the GPL-3.0 text, is not in the package or is not that text")
    problems += [f"{rel} is not in the package (textures, fonts and font licences must ship)"
                 for rel in REQUIRED_MEDIA if rel not in files]

    toc = read(TOC) if TOC in files else ""
    meta = dict(re.findall(r"^##\s*([\w-]+)\s*:[ \t]*(.*?)\s*$", toc, re.M))
    version = meta.get("Version", "")
    if not made and version != "@project-version@":
        problems.append(f"the TOC version is {version!r}: it must stay '## Version: @project-version@'")
    elif made and not version:
        problems.append("the TOC has no version")
    elif made and tag and version != tag:
        problems.append(f"the TOC version is {version!r} but the tag is {tag!r}")
    project = meta.get("X-Curse-Project-ID")
    if project is not None and not project.isdigit():
        problems.append(f"## X-Curse-Project-ID is {project!r}: it must be the number of the CurseForge project")

    problems += [f"embeds.xml does not load {rel} (ADR 0061)" for rel in LIBRARY_LOADED if rel not in loaded]
    others = sorted(f for f in loaded if f.startswith(LIBRARY) and f.endswith(".xml") and f not in LIBRARY_LOADED)
    if others:
        problems.append(f"embeds.xml loads {others}: Comm, Jobs and Client are the modules of the shared library in use (ADR 0061)")
    for path in sorted(files):
        if made and path.startswith(LIBRARY):
            parts = path[len(LIBRARY):].split("/")
            if parts[0] in LIBRARY_LEFT_OUT or parts[-1].endswith(LIBRARY_LEFT_OUT_SUFFIXES):
                problems.append(f"{path} would ship: a development file of the shared library")
        if path.endswith(".lua") and not path.startswith("Libs/"):
            if path not in loaded:
                problems.append(f"{path} ships but nothing loads it (not in the TOC)")
            problems += dev_problems(path, read(path), made)

    if not made and CONFIG in files:
        config = read(CONFIG)
        block = re.search(re.escape(DEBUG_OPEN) + r"(.*?)" + re.escape(DEBUG_CLOSE), config, re.S)
        if "Config.DEV = false" not in config:
            problems.append(f"{CONFIG}: no 'Config.DEV = false' default")
        if not block or not DEV_TRUE.search(block.group(1)):
            problems.append(f"{CONFIG}: 'Config.DEV = true' must sit between {DEBUG_OPEN} and {DEBUG_CLOSE}")
    return problems


def run(package=None, tag=None):
    """(problems, files) of the package as .pkgmeta describes it, or of a made one: the kit's check, then Accord's."""
    if not os.path.isfile(KIT_TOOL):
        return ["azeroth-kit is not here: run python -I -X utf8 tools/kit.py fetch first"], []
    kit_check = load_kit()
    try:
        if package:
            path = os.path.abspath(package)
            problems, files = kit_check.check_made(ROOT, path)
            read = kit_check.made_package(path)[1]
        else:
            sources = kit_check.Sources(ROOT)
            files, read = sorted(sources.shipped), sources.read
            problems = kit_check.problems_of(sources, set(files), read)
        inside = {f[len(ADDON):] for f in files if f.startswith(ADDON)}

        def read_inside(rel):
            return read(ADDON + rel)

        loaded = kit_check.source.load(TOC, inside, read_inside)[0] if TOC in inside else {}
        problems += accord_problems(inside, set(loaded), read_inside, bool(package), tag)
    except (kit_check.repo.ToolError, kit_check.kit.KitError, OSError, zipfile.BadZipFile) as e:
        return [str(e)], []
    return problems, files


# --- self-test (called by check_docs.py) --------------------------------------------------------------------------

_CONFIG = "Config.DEV = false\n--[==[@debug@\nConfig.DEV = true\n--@end-debug@]==]\n"
GOOD = {TOC: "## Version: v1.0.0\n", CONFIG: _CONFIG, "LICENSE": LICENSE_FIRST_LINE + "\n", "Libs/Ace3/x.lua": "",
        **{rel: "" for rel in LIBRARY_LOADED}, **{rel: "" for rel in REQUIRED_MEDIA}}
GOOD_LOADED = {CONFIG, *LIBRARY_LOADED}


def self_test(problems):
    """The rules of Accord must accept a good made package and refuse each kind of bad one."""
    def found(changes, loaded=GOOD_LOADED, tag="v1.0.0"):
        files = {k: v for k, v in {**GOOD, **changes}.items() if v is not None}
        return accord_problems(set(files), set(loaded), files.get, True, tag)

    if found({}):
        problems.append(f"tools/check_package.py: the good test package was refused: {found({})}")
    cases = {
        "the kit": (found({KIT_HELD + "/Kit.xml": ""}), "would ship while nothing loads it"),
        "the sources of the media": (found({"assets/logo.jpg": ""}), "sources of the media"),
        "a missing LICENSE": (found({"LICENSE": None}), "LICENSE"),
        "another licence": (found({"LICENSE": "MIT\n"}), "LICENSE"),
        "a missing texture": (found({"Media/symbols.tga": None}), "symbols.tga"),
        "a missing font licence": (found({"Media/Fonts/Orbitron-OFL.txt": None}), "Orbitron-OFL.txt"),
        "a missing icon licence": (found({"Media/symbols-LICENSE.txt": None}), "symbols-LICENSE.txt"),
        "another tag": (found({}, tag="v2.0.0"), "but the tag"),
        "no version": (found({TOC: ""}), "has no version"),
        "a project ID": (found({TOC: "## Version: v1.0.0\n## X-Curse-Project-ID: x\n"}), "X-Curse-Project-ID"),
        "no Comm module": (found({}, GOOD_LOADED - {LIBRARY_LOADED[0]}), "does not load Libs/AzerothLib"),
        "another module": (found({}, GOOD_LOADED | {LIBRARY + "AzerothLib-Bus-1.0/x.xml"}), "in use"),
        "a test of the library": (found({LIBRARY + "Tests/a.lua": ""}), "development file of the shared library"),
        "a Lua file nothing loads": (found({"Extra.lua": ""}), "nothing loads it"),
        "development mode left on": (found({CONFIG: "Config.DEV = true\n"}), "DEV = true"),
    }
    for label, (result, expect) in cases.items():
        if not any(expect in p for p in result):
            problems.append(f"tools/check_package.py: {label} was not caught (got {result})")


def check(problems):
    problems.extend(f"package: {p}" for p in run()[0])
    self_test(problems)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--package", help="check a package the packager made: its zip, or the folder that holds its folders")
    ap.add_argument("--tag", help="with --package: the version tag the TOC must carry")
    ap.add_argument("--list", action="store_true", help="print the files of the package")
    args = ap.parse_args(argv)
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    problems, files = run(args.package, args.tag)
    if not args.package:
        self_test(problems)
    what = os.path.basename(os.path.normpath(args.package)) if args.package else "the package as .pkgmeta describes it"
    if args.list:
        print(f"#### Package contents: {what}\n```")
        print("\n".join(files))
        print("```")
    for p in problems:
        print(p)
    print(f"Package check of {what}: {len(files)} files, {len(problems)} problem(s).")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
