"""Builds the fonts LegacyECDC measures combat log lines in (Fonts/LegacyWidth1..4.ttf).

The font strings that measure are never seen, so only each character's width matters. Every
character gets a width drawn at random, separately in each font: two different lines are then as
good as never equally wide in all four, and nothing the player did to the game's own fonts changes
a width. The seed is fixed, so the same files come out every time.

    pip install fonttools
    python Tools/make_fonts.py            # writes the files, prints the FONTS block for WidthMatch.lua
    python Tools/make_fonts.py --check    # the files are what this script would write

A change to SEED, the ranges or the characters changes every width: it is a new set of fonts for
every copy of the addon, and a new Protocol.VERSION (group members send each other widths).
"""

import io
import random
import sys
from pathlib import Path

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

ROOT = Path(__file__).resolve().parent.parent
FOLDER = ROOT / "Fonts"
FONTS = 4
SEED = 16001
EM = 1000
NARROW, WIDE = 250, 2250  # a character's width, in thousandths of the font size
CHECK_LENGTH = 10

# Characters with a glyph: ASCII, Latin with accents, Cyrillic, and the typographic dashes and
# quotes. Anything else is drawn by whatever the client falls back to, for the real line and for
# our copy alike.
RANGES = [(0x20, 0x7E), (0xA0, 0x17F), (0x400, 0x4FF), (0x2013, 0x2014), (0x2018, 0x201D)]


def characters():
    return [code for first, last in RANGES for code in range(first, last + 1)]


def widths(number):
    """Every character's width in font `number` (1..FONTS), by character code."""
    rng = random.Random(SEED * 100 + number)
    return {code: rng.randint(NARROW, WIDE) for code in characters()}


def check(advance):
    """The two lowercase letters furthest apart in width, and how many times wider the first is."""
    letters = sorted(range(ord("a"), ord("z") + 1), key=lambda code: advance[code])
    narrow, wide = letters[0], letters[-1]
    return chr(wide), chr(narrow), advance[wide] / advance[narrow]


def square():
    pen = TTGlyphPen(None)
    pen.moveTo((0, 0))
    pen.lineTo((0, 50))
    pen.lineTo((50, 50))
    pen.lineTo((50, 0))
    pen.closePath()
    return pen.glyph()


def build(number):
    advance = widths(number)
    names = {code: "u%04X" % code for code in advance}
    order = [".notdef"] + [names[code] for code in sorted(advance)]
    metrics = {".notdef": (EM, 0)}
    for code, width in advance.items():
        metrics[names[code]] = (width, 0)
    family = "LegacyWidth%d" % number
    builder = FontBuilder(EM, isTTF=True)
    builder.setupGlyphOrder(order)
    builder.setupCharacterMap({code: names[code] for code in advance})
    builder.setupGlyf({name: square() for name in order})
    builder.setupHorizontalMetrics(metrics)
    builder.setupHorizontalHeader(ascent=800, descent=-200)
    builder.setupNameTable({"familyName": family, "styleName": "Regular"})
    builder.setupOS2(sTypoAscender=800, sTypoDescender=-200, usWinAscent=800, usWinDescent=200)
    builder.setupPost()
    builder.setupHead(unitsPerEm=EM, created=0, modified=0)
    builder.font.recalcTimestamp = False
    data = io.BytesIO()
    builder.save(data)
    return data.getvalue(), advance


def main(arguments):
    checking = "--check" in arguments
    lines, stale = [], []
    for number in range(1, FONTS + 1):
        data, advance = build(number)
        path = FOLDER / ("LegacyWidth%d.ttf" % number)
        if checking:
            if not path.is_file() or path.read_bytes() != data:
                stale.append(path.name)
        else:
            FOLDER.mkdir(exist_ok=True)
            path.write_bytes(data)
        wide, narrow, ratio = check(advance)
        lines.append(
            '    { file = "%s", size = 20, wide = "%s", narrow = "%s", ratio = %.3f },'
            % (path.name, wide * CHECK_LENGTH, narrow * CHECK_LENGTH, ratio)
        )
    if stale:
        print("Fonts out of date (run python Tools/make_fonts.py): " + ", ".join(stale))
        return 1
    print("\n".join(lines))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
