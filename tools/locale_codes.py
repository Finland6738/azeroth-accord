"""The one list of interface languages for the Python tools (SPEC-27 §2, M34): read from `Locales.LANGS` in
AzerothAccord/Core/Locales.lua, so the tools and the addon cannot disagree.

  all_codes()      every table besides English, in the menu's order (24)
  REQUIRED_NOW     the eight tables that must exist today; the other sixteen are checked once their file exists
  REQUIRE_ALL      set to True by the last step of M34 (SPEC-27 LANG-97): from then every one of the 25 tables is required
  tables()         the codes the tools check: the required ones, plus any other whose file exists
  three_form()     the codes with three plural forms (`Locales.PLURAL_RULES`), whose tables carry the `_FEW` keys
  few_keys(en, ru) the `_FEW` keys such a table must have: those the Russian table has next to an English `_ONE`
"""
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LOCALES_LUA = os.path.join(ROOT, "AzerothAccord", "Core", "Locales.lua")
LOCALE_DIR = os.path.join(ROOT, "AzerothAccord", "Locale")

REQUIRED_NOW = ("itIT", "frFR", "deDE", "esES", "ptBR", "ruRU", "koKR", "zhCN")
REQUIRE_ALL = False


def _source():
    with open(LOCALES_LUA, encoding="utf-8") as f:
        return f.read()


def all_codes():
    text = _source()
    block = text[text.index("Locales.LANGS = {"):text.index("Locales.byCode = {}")]
    return tuple(c for c in re.findall(r'\{\s*code\s*=\s*"(\w{4})"', block) if c != "enUS")


def tables():
    codes = all_codes()
    if REQUIRE_ALL:
        return codes
    return tuple(c for c in codes if c in REQUIRED_NOW or os.path.isfile(os.path.join(LOCALE_DIR, c + ".lua")))


def three_form():
    return tuple(re.findall(r'(\w{4}) = "(?:slavic|polish|czech|romanian)"', _source()))


def few_keys(en_keys, ru_keys):
    """The `_FEW` keys a table with three forms must have (LANG-65): each one the Russian table has for an English `_ONE`."""
    return sorted(k for k in ru_keys if k.endswith("_FEW") and k[:-4] + "_ONE" in en_keys)
