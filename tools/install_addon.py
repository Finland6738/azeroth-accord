"""Copies the addon into the AddOns folder of the game: the kit's install_addon, with one rule of Accord (ADR 0067).

The kit's tool (AzerothAccord/Libs/AzerothKit/tools/install_addon.py, fetched by tools/kit.py fetch and never edited)
does the work: what stays out, the version "v<last tag>+dev" in the installed TOC, the folder replaced only once the new
copy is whole. It never leaves out an external of .pkgmeta, also one that `ignore:` names. Accord keeps the kit out of a
local copy as it keeps it out of the package, while nothing loads it (KIT_HELD of tools/check_package.py).
M43.5, which loads the kit, removes this file: the command is then tools/kit.py install-addon.

The folder is `addons` of [paths] in tools/local.ini (git-ignored); see tools/local.example.ini.
Run tools/kit.py fetch first. Usage: python -I -X utf8 tools/install_addon.py [--addons <folder>]
"""
import importlib.util
import os
import sys

TOOLS = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(TOOLS)
KIT_TOOL = os.path.join(ROOT, "AzerothAccord", "Libs", "AzerothKit", "tools", "install_addon.py")
sys.path.insert(0, TOOLS)   # isolated mode (-I) leaves it out
import check_package  # noqa: E402  (KIT_HELD)


def load_kit_install():
    """The kit's install_addon, which leaves out the kit too."""
    os.environ["KIT_ADDON_ROOT"] = ROOT
    spec = importlib.util.spec_from_file_location("kit_install_addon", KIT_TOOL)
    kit_install = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(kit_install)
    held = "AzerothAccord/" + check_package.KIT_HELD
    stays_out = kit_install.what_stays_out

    def what_stays_out(root):
        out = stays_out(root)
        return lambda path: path == held or out(path)

    kit_install.what_stays_out = what_stays_out
    return kit_install


def main(argv):
    if not os.path.isfile(KIT_TOOL):
        print("install_addon: azeroth-kit is not here: run python -I -X utf8 tools/kit.py fetch first.")
        return 1
    return load_kit_install().main(argv)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
