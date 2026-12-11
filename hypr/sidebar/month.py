#!/usr/bin/env python3
"""Sidebar calendar: this month's grid with today highlighted, plus next
month when the panel is tall enough."""
import calendar
import datetime

from theme import BOLD, RESET, bg, fg, paint, run, size

calendar.setfirstweekday(calendar.MONDAY)


def month_lines(year, month, today):
    title = datetime.date(year, month, 1).strftime("%B %Y")
    lines = [fg("gold") + BOLD + title.center(20) + RESET, ""]
    lines.append(fg("dim") + "Mo Tu We Th Fr " + fg("ember") + "Sa Su")
    for week in calendar.monthcalendar(year, month):
        cells = []
        for i, day in enumerate(week):
            if day == 0:
                cells.append("  ")
            elif datetime.date(year, month, day) == today:
                cells.append(bg("moss") + fg("night") + BOLD + f"{day:2}" + RESET)
            else:
                cells.append((fg("ember") if i >= 5 else fg("snow")) + f"{day:2}")
        lines.append(" ".join(cells) + RESET)
    return lines


def draw():
    cols, rows = size()
    today = datetime.date.today()
    lines = month_lines(today.year, today.month, today)
    nxt = (today.replace(day=1) + datetime.timedelta(days=32)).replace(day=1)
    if rows >= len(lines) * 2 + 2:
        lines += ["", ""] + month_lines(nxt.year, nxt.month, today)
    paint(lines)


if __name__ == "__main__":
    run(draw, 60)
