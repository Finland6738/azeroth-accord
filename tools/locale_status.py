"""The state of the interface languages (SPEC-27 LANG-96, M23.2): for each table besides English, the keys it has, the
keys it misses, the strings identical to English that are not in its short list of Tests/fixtures/locale_same.lua, and
the percentage of English keys translated.

A table is complete at 100% (every English key, and no key English does not have). Only a complete table is offered in
Settings and used with Automatic (LANG-03); the file says so in its Register line, `{ complete = true }`.

Usage: python -X utf8 tools/locale_status.py [--write] [--keys]
  --write   writes `complete = true|false` into each file's Register line from the count (tools/check_addon.py and
            Tests/test_locales.lua fail when the flag and the table disagree)
  --keys    also lists the missing and unchanged keys of each language
Exit code: 0; 1 when a file cannot be read.
"""
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import locale_codes  # noqa: E402  (the one list of the languages, read from Core/Locales.lua)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LOCALE_DIR = os.path.join(ROOT, "AzerothAccord", "Locale")
SAME_FILE = os.path.join(ROOT, "Tests", "fixtures", "locale_same.lua")
# The tables besides English, in the order of SPEC-27 §2 (Core/Locales.lua LANGS): the eight of M23, and each of the 16
# of M34 (#665) once its file exists; the last step of M34 requires all 24 (tools/locale_codes.py).
LOCALES = locale_codes.tables()
THREE_FORM = locale_codes.three_form()
STRING = re.compile(r'''^L\["([^"]+)"\]\s*=\s*(?:"((?:[^"\\]|\\.)*)"|'((?:[^'\\]|\\.)*)')''', re.M)
FLAG = r'(ns\.Locales\.Register\("{code}",\s*\{{\s*complete\s*=\s*)(true|false)(\s*\}})'


def read_table(code):
    path = os.path.join(LOCALE_DIR, code + ".lua")
    with open(path, encoding="utf-8") as f:
        text = f.read()
    return {m.group(1): m.group(2) if m.group(2) is not None else m.group(3) for m in STRING.finditer(text)}, text, path


def read_same():
    """{code: set of keys} from Tests/fixtures/locale_same.lua (one `code = { ... },` block per language)."""
    with open(SAME_FILE, encoding="utf-8") as f:
        text = f.read()
    out = {}
    for m in re.finditer(r"^(\w{4}) = \{(.*?)^\},", text, re.M | re.S):
        out[m.group(1)] = set(re.findall(r"\b([A-Z][A-Z0-9_]*) = true", m.group(2)))
    return out


def plural_form_ok(key, en):
    """True for a `_FEW` key (a plural form the table of a language with three forms adds, SPEC-27 LANG-65): English has
    the matching `_ONE` key, whose form it complements. Core/Locales.lua Plural reads it for 2-4, 22-24, ..."""
    return key.endswith("_FEW") and key[:-4] + "_ONE" in en


def status(en, tbl, same, few=()):
    """`few`: the `_FEW` keys the table must also have (a language with three forms, LANG-65); they count as missing."""
    missing = sorted([k for k in en if k not in tbl] + [k for k in few if k not in tbl])
    extra = sorted(k for k in tbl if k not in en and not plural_form_ok(k, en))
    unchanged = sorted(k for k, v in tbl.items() if k in en and v == en[k] and k not in same)
    present = len(en) - len([k for k in missing if k in en])
    return {"present": present, "missing": missing, "extra": extra, "unchanged": unchanged,
            "percent": 100.0 * present / len(en) if en else 0.0,
            "complete": not missing and not extra}


def main(argv):
    write, keys = "--write" in argv, "--keys" in argv
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    try:
        en, _, _ = read_table("enUS")
        same = read_same()
    except OSError as e:
        print(f"cannot read: {e}")
        return 1
    try:
        ru_keys = read_table("ruRU")[0]
    except OSError:
        ru_keys = {}
    print(f"English (enUS): {len(en)} keys, the base")
    print(f"{'table':6} {'present':>8} {'missing':>8} {'unchanged':>10} {'extra':>6} {'done':>8}  state")
    for code in LOCALES:
        try:
            tbl, text, path = read_table(code)
        except OSError as e:
            print(f"{code:6} cannot read: {e}")
            return 1
        few = locale_codes.few_keys(en, ru_keys) if code in THREE_FORM else ()
        s = status(en, tbl, same.get(code, set()), few)
        m = re.search(FLAG.format(code=code), text)
        flag = None if m is None else m.group(2) == "true"
        state = "complete" if s["complete"] else "incomplete (not offered)"
        if flag is None:
            state += ", no Register line"
        elif flag != s["complete"]:
            state += f", the file says complete = {'true' if flag else 'false'}"
        print(f"{code:6} {s['present']:>8} {len(s['missing']):>8} {len(s['unchanged']):>10} {len(s['extra']):>6} "
              f"{s['percent']:>7.1f}%  {state}")
        if keys:
            for label in ("missing", "unchanged", "extra"):
                if s[label]:
                    print(f"       {label}: {', '.join(s[label])}")
        if write and m is not None and flag != s["complete"]:
            text = text[:m.start(2)] + ("true" if s["complete"] else "false") + text[m.end(2):]
            with open(path, "w", encoding="utf-8", newline="\n") as f:
                f.write(text)
            print(f"       wrote complete = {'true' if s['complete'] else 'false'} into Locale/{code}.lua")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
