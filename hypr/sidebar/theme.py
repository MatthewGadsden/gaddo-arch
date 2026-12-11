"""tokyo-snow colours for the sidebar widgets, read from ~/.config/tokyo-snow.theme
so the widgets follow TOKYO_SNOW_VARIANT like the rest of the setup."""
import os
import re
import shutil
import signal
import sys
import time

THEME = os.path.expanduser("~/.config/tokyo-snow.theme")


def _load():
    variant = os.environ.get("TOKYO_SNOW_VARIANT", "lamplit-glow")
    with open(THEME) as f:
        text = f.read()
    # Each variant is a `name) declare -gA theme_hex=( ... ) ;;` block in a case;
    # lamplit-glow is the `*)` fallback
    blocks = re.findall(r"^\s*([\w*-]+)\)\s*\n(.*?);;", text, re.S | re.M)
    chosen = None
    for name, body in blocks:
        if name == variant or (name == "*" and chosen is None):
            chosen = body
            if name == variant:
                break
    return dict(re.findall(r"\[(\w+)\]='(#[0-9a-fA-F]{6})'", chosen or ""))


HEX = _load()


def fg(name):
    h = HEX[name].lstrip("#")
    return "\033[38;2;%d;%d;%dm" % tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def bg(name):
    h = HEX[name].lstrip("#")
    return "\033[48;2;%d;%d;%dm" % tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


BOLD = "\033[1m"
RESET = "\033[0m"


def size():
    s = shutil.get_terminal_size((40, 12))
    return s.columns, s.lines


def visible_len(s):
    return len(re.sub(r"\033\[[0-9;]*m", "", s))


def center(s, width):
    pad = max(0, (width - visible_len(s)) // 2)
    return " " * pad + s


def _mtimes():
    files = [os.path.abspath(sys.argv[0]), os.path.abspath(__file__)]
    return [os.path.getmtime(f) for f in files if os.path.exists(f)]


def run(draw, interval):
    """Redraw every `interval` seconds and immediately on resize. Restarts
    itself when the widget script or this file is edited, so changes show up
    without reopening the card."""
    signal.signal(signal.SIGWINCH, lambda *_: draw())
    sys.stdout.write("\033[?25l\033[?1049h")  # hide cursor, alternate screen
    started = _mtimes()
    try:
        while True:
            if _mtimes() != started:
                sys.stdout.write("\033[?1049l")
                sys.stdout.flush()
                os.execv(sys.executable, [sys.executable] + sys.argv)
            draw()
            # wake on the interval boundary so the clock ticks on the second
            time.sleep(interval - time.time() % interval)
    except KeyboardInterrupt:
        pass
    finally:
        sys.stdout.write("\033[?1049l\033[?25h")
        sys.stdout.flush()


def paint(lines):
    """Draw lines vertically centred, clearing the screen first."""
    cols, rows = size()
    top = max(0, (rows - len(lines)) // 2)
    out = ["\033[H\033[2J"] + ["\n"] * top
    out.append("\n".join(center(l, cols) for l in lines[:rows]))
    sys.stdout.write("".join(out) + RESET)
    sys.stdout.flush()
