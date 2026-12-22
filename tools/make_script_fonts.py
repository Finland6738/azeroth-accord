"""Builds the fonts for Russian, Korean, Simplified and Traditional Chinese and Japanese in AzerothAccord/Media/Fonts/
(issue #605, ADR 0045; the Traditional file is M34.2, the Japanese one M34.7).

Source: the official repository google/fonts at one commit. The three variable fonts are pinned to weight 400 (the
client needs static files) and reduced to the characters of the script, so that names and messages typed by players are
covered, not only the strings of the locale tables:

  NotoSans-Regular.ttf    Latin, Greek, Cyrillic (U+0400-052F)
  NotoSansKR-Regular.ttf  Latin, Cyrillic, Jamo, every Hangul syllable (U+AC00-D7A3), CJK punctuation
  NotoSansSC-Regular.ttf  Latin, Cyrillic, the 6763 hanzi of GB 2312, CJK punctuation
  NotoSansTC-Regular.ttf  Latin, Cyrillic, the 5401 hanzi of Big5 level 1 (the common ones) and two of level 2, CJK punctuation (M34.2)
  NotoSansJP-Regular.ttf  Latin, Cyrillic, hiragana, katakana, the 6356 kanji of JIS X 0208 levels 1 and 2 (they hold the jōyō
                          kanji but a few, added by hand), CJK punctuation and the symbols of JIS X 0208 (M34.7)

SIL OFL 1.1; the only Reserved Font Name of these families is "Source", which the files do not use.

The sources are downloaded into tools/.cache/google-fonts/<commit>/ (git-ignored) and refused when their SHA-256 is not
the recorded one. Needs fontTools (written with 4.68). Usage: python -X utf8 tools/make_script_fonts.py [family ...]  (no family: all).
The environment variable MAKE_SCRIPT_FONTS_CACHE puts the downloaded sources in another, empty folder.
"""
import hashlib
import os
import urllib.parse
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "AzerothAccord", "Media", "Fonts")
REPOSITORY = "google/fonts"
COMMIT = "968634d4d33dfa242e85beec3f738fbe5db237c4"
CACHE = os.environ.get("MAKE_SCRIPT_FONTS_CACHE") or os.path.join(ROOT, "tools", ".cache", "google-fonts", COMMIT)

OFL_CJK = "1c05c68c34f9708415aada51f17e1b0092d2cea709bf4a94cd38114f9e73d7d9"
# family -> (folder of ofl/, the variable font, its SHA-256, the SHA-256 of OFL.txt)
FAMILIES = {
    "NotoSans": ("notosans", "NotoSans[wdth,wght].ttf",
                 "bfb7bb691513f12e734dc346c03a03f784912432d7e3fa8e56efcf906fe86b3d",
                 "cee9892f9f0cc8fe882c9e9537ee6a89621d86ee7ceaf70b02e2b2b1c25c061a"),
    "NotoSansKR": ("notosanskr", "NotoSansKR[wght].ttf",
                   "194018e6b2b293a7964f037b25c0249ce1418bc9ab3c971060a03aa57861e252", OFL_CJK),
    "NotoSansSC": ("notosanssc", "NotoSansSC[wght].ttf",
                   "a3041811a78c361b1de50f953c805e0244951c21c5bd412f7232ef0d899af0da", OFL_CJK),
    "NotoSansTC": ("notosanstc", "NotoSansTC[wght].ttf",
                   "864727d210d54f2537bbe23b3a839436c3992af72de9322af5270897246bd44f", OFL_CJK),
    "NotoSansJP": ("notosansjp", "NotoSansJP[wght].ttf",
                   "c2f3b4d463500a2ddcd3849cded1fceeb9fd6d1c32e6cbecd568453ba50fc68f", OFL_CJK),
}


def span(first, last):
    return set(range(first, last + 1))


LATIN = (span(0x20, 0x7E) | span(0xA0, 0x24F) | span(0x2000, 0x206F) | span(0x20A0, 0x20BF) | span(0x2100, 0x214F)
         | span(0x2190, 0x22FF) | span(0x25A0, 0x25FF))
CYRILLIC = span(0x400, 0x52F)
CJK_PUNCTUATION = span(0x3000, 0x303F) | span(0xFF00, 0xFFEF)


def gb2312():
    found = set()
    for high in range(0xA1, 0xF8):
        for low in range(0xA1, 0xFF):
            try:
                found.add(ord(bytes([high, low]).decode("gb2312")))
            except UnicodeDecodeError:
                pass
    return found


def big5_level1():
    """The 5,401 hanzi of Big5 level 1 (lead bytes 0xA4 to 0xC6), the forms Taiwan writes every day."""
    found = set()
    for high in range(0xA4, 0xC7):
        for low in list(range(0x40, 0x7F)) + list(range(0xA1, 0xFF)):
            try:
                found.add(ord(bytes([high, low]).decode("big5")))
            except UnicodeDecodeError:
                pass
    return {c for c in found if 0x4E00 <= c <= 0x9FFF}


# Two hanzi the zhTW table writes that Big5 puts in level 2 (Tests/test_fonts.lua checks the table against the file)
TC_EXTRA = {0x994B, 0x95BE}   # 饋 (回饋, feedback), 閾 (閾值, threshold)


def jis_x_0208():
    """Every character of JIS X 0208 (the kana, the symbols and the 6,355 kanji of levels 1 and 2)."""
    found = set()
    for high in range(0xA1, 0xFF):
        for low in range(0xA1, 0xFF):
            try:
                text = bytes([high, low]).decode("euc_jp")
            except UnicodeDecodeError:
                continue
            if len(text) == 1:
                found.add(ord(text))
    return found


# Three jōyō kanji (2010) that JIS X 0208 does not have: 頰 (cheek), 𠮟 (scold, the new form of 叱), 剝 (the old form of 剥)
JA_EXTRA = {0x9830, 0x20B9F, 0x525D}


def characters(family):
    if family == "NotoSans":
        return LATIN | CYRILLIC | span(0x370, 0x3FF) | span(0x1E00, 0x1EFF)
    if family == "NotoSansKR":
        return LATIN | CYRILLIC | CJK_PUNCTUATION | span(0x1100, 0x11FF) | span(0x3130, 0x318F) | span(0xAC00, 0xD7A3)
    if family == "NotoSansTC":
        return LATIN | CYRILLIC | CJK_PUNCTUATION | big5_level1() | TC_EXTRA
    if family == "NotoSansJP":
        return (LATIN | CYRILLIC | CJK_PUNCTUATION | span(0x3040, 0x30FF) | span(0x31F0, 0x31FF) | jis_x_0208() | JA_EXTRA)
    return LATIN | CYRILLIC | CJK_PUNCTUATION | gb2312()


def fetch(path_in_repo, want, name):
    cached = os.path.join(CACHE, name)
    if os.path.isfile(cached):
        with open(cached, "rb") as f:
            data = f.read()
        if hashlib.sha256(data).hexdigest() == want:
            return data
    url = f"https://raw.githubusercontent.com/{REPOSITORY}/{COMMIT}/{urllib.parse.quote(path_in_repo)}"
    print(f"downloading {url}")
    request = urllib.request.Request(url, headers={"User-Agent": "make-script-fonts"})
    with urllib.request.urlopen(request, timeout=300) as response:
        data = response.read()
    got = hashlib.sha256(data).hexdigest()
    if got != want:
        raise SystemExit(f"{name}: SHA-256 {got} is not the recorded {want}")
    os.makedirs(CACHE, exist_ok=True)
    with open(cached, "wb") as f:
        f.write(data)
    return data


def build(family, source, target):
    from fontTools import subset
    from fontTools.ttLib import TTFont
    from fontTools.varLib import instancer

    font = TTFont(source, recalcTimestamp=False)
    axes = {a.axisTag: (400 if a.axisTag == "wght" else 100) for a in font["fvar"].axes}
    font = instancer.instantiateVariableFont(font, axes)
    options = subset.Options()
    options.hinting = False
    options.name_IDs = ["*"]          # keep the copyright and licence names
    options.layout_features = []
    options.glyph_names = False
    options.notdef_outline = True
    subsetter = subset.Subsetter(options)
    subsetter.populate(unicodes=characters(family))
    subsetter.subset(font)
    font.save(target)


def main():
    import sys
    wanted = sys.argv[1:] or list(FAMILIES)
    unknown = [w for w in wanted if w not in FAMILIES]
    if unknown:
        raise SystemExit(f"unknown family {unknown}: one of {list(FAMILIES)}")
    os.makedirs(OUT, exist_ok=True)
    for family in wanted:
        folder, name, sha, ofl_sha = FAMILIES[family]
        fetch(f"ofl/{folder}/{name}", sha, name)
        target = os.path.join(OUT, f"{family}-Regular.ttf")
        build(family, os.path.join(CACHE, name), target)
        licence = fetch(f"ofl/{folder}/OFL.txt", ofl_sha, f"{family}-OFL.txt")
        with open(os.path.join(OUT, f"{family}-OFL.txt"), "wb") as f:
            f.write(licence)
        print(f"{family}-Regular.ttf: {os.path.getsize(target)} bytes")


if __name__ == "__main__":
    main()
