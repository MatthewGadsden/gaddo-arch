#!/usr/bin/env python3
"""Sidebar clock: 24-hour time in heavy line-drawn digits, amber, with the
day and date underneath."""
import time

from theme import BOLD, fg, paint, run, size

# 3x5 glyphs drawn with heavy box-drawing lines (used when the card is tall). When the card is wide
# enough each row is stretched by repeating the stroke (or gap) after its
# first character; "1" and the colon keep their width.
GLYPHS = {
    "0": ["┏━┓", "┃ ┃", "┃ ┃", "┃ ┃", "┗━┛"],
    "1": ["╺┓ ", " ┃ ", " ┃ ", " ┃ ", "╺┻╸"],
    "2": ["╺━┓", "  ┃", "┏━┛", "┃  ", "┗━╸"],
    "3": ["╺━┓", "  ┃", "╺━┫", "  ┃", "╺━┛"],
    "4": ["╻ ╻", "┃ ┃", "┗━┫", "  ┃", "  ╹"],
    "5": ["┏━╸", "┃  ", "┗━┓", "  ┃", "╺━┛"],
    "6": ["┏━╸", "┃  ", "┣━┓", "┃ ┃", "┗━┛"],
    "7": ["╺━┓", "  ┃", "  ┃", "  ┃", "  ╹"],
    "8": ["┏━┓", "┃ ┃", "┣━┫", "┃ ┃", "┗━┛"],
    "9": ["┏━┓", "┃ ┃", "┗━┫", "  ┃", "╺━┛"],
    ":": [" ", "▪", " ", "▪", " "],
    ";": [" ", " ", " ", " ", " "],  # colon's "off" frame
}
# Smaller 3x3 versions for short cards
SMALL = {
    "0": ["┏━┓", "┃ ┃", "┗━┛"],
    "1": ["╺┓ ", " ┃ ", "╺┻╸"],
    "2": ["╺━┓", "┏━┛", "┗━╸"],
    "3": ["╺━┓", "╺━┫", "╺━┛"],
    "4": ["╻ ╻", "┗━┫", "  ╹"],
    "5": ["┏━╸", "┗━┓", "╺━┛"],
    "6": ["┏━╸", "┣━┓", "┗━┛"],
    "7": ["╺━┓", "  ┃", "  ╹"],
    "8": ["┏━┓", "┣━┫", "┗━┛"],
    "9": ["┏━┓", "┗━┫", "╺━┛"],
    ":": [" ", "▪", " "],
    ";": [" ", " ", " "],
}
CONNECTS_RIGHT = "┏┗┣╺━"


def glyph(ch, wide, font):
    rows = font[ch]
    if not wide or ch in "1:;":
        return rows
    return [r[0] + ("━━" if r[0] in CONNECTS_RIGHT else "  ") + r[1:] for r in rows]


def big(text, wide, font=GLYPHS):
    glyphs = [glyph(ch, wide, font) for ch in text]
    return [" ".join(g[r] for g in glyphs) for r in range(len(font["0"]))]


def draw():
    cols, rows = size()
    now = time.localtime()
    # blink the colon each second
    hhmm = time.strftime("%H:%M" if now.tm_sec % 2 == 0 else "%H;%M", now)
    fits = len(big(hhmm, False)[0]) <= cols
    wide = len(big(hhmm, True)[0]) + 2 <= cols
    day = fg("gold") + BOLD + time.strftime("%A", now)

    lines = []
    if fits and rows >= 8:
        # tall card: big digits, then the day and the date
        lines += [fg("amber") + BOLD + l for l in big(hhmm, wide)]
        lines += ["", day, fg("dim") + time.strftime("%d %b %Y", now)]
    elif fits and rows >= 4:
        # short card: small digits with the date on one line underneath
        lines += [fg("amber") + BOLD + l for l in big(hhmm, wide, SMALL)]
        if rows >= 5:
            lines.append("")
        lines.append(fg("gold") + BOLD + time.strftime("%a ", now)
                     + fg("dim") + time.strftime("%d %b", now))
    else:
        # too small for drawn digits: plain text
        lines.append(fg("amber") + BOLD + time.strftime("%H:%M:%S", now))
        lines.append(fg("dim") + time.strftime("%a %d %b", now))
    paint(lines)


if __name__ == "__main__":
    run(draw, 1)
