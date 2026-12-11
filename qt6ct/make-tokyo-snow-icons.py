#!/usr/bin/env python3
"""Build the Tokyo-Snow icon theme: Papirus-Dark with its blue folders
recoloured from the tokyo-snow palette, one colour per folder type.

Re-run after changing COLOURS below (or after a papirus-icon-theme update):
    python3 ~/.config/qt6ct/make-tokyo-snow-icons.py
"""
import os
import shutil

SRC = "/usr/share/icons/Papirus"
DEST = os.path.expanduser("~/.local/share/icons/Tokyo-Snow")
SIZES = ["22x22", "24x24", "32x32", "48x48", "64x64", "128x128"]

# tokyo-snow palette (~/.config/tokyo-snow.theme)
NIGHT = "#1c1c1a"
SNOW = "#f1e4b5"
PALETTE = {
    "brick": "#96402e", "neon": "#d5583d", "ember": "#db814c",
    "amber": "#e1b568", "gold": "#ecd08f", "sage": "#c4c88e",
    "moss": "#a6d46c", "pine": "#6fc28a", "snow": SNOW,
}

# First keyword found in the icon name wins; anything else gets DEFAULT
COLOURS = [
    ("home", "sage"),
    ("desktop", "sage"),
    ("document", "amber"),
    ("download", "pine"),
    ("music", "neon"),
    ("picture", "ember"),
    ("image", "ember"),
    ("photo", "ember"),
    ("camera", "ember"),
    ("video", "moss"),
    ("public", "snow"),
    ("template", "snow"),
]
DEFAULT = "gold"

# Papirus' blue folder colours: front, back flap, emblem, paper
P_FRONT, P_BACK, P_EMBLEM, P_PAPER = "#5294e2", "#4877b1", "#1d344f", "#e4e4e4"


def mix(a, b, t):
    """Blend hex colour a towards b by t (0..1)."""
    ca = [int(a[i:i + 2], 16) for i in (1, 3, 5)]
    cb = [int(b[i:i + 2], 16) for i in (1, 3, 5)]
    return "#" + "".join(f"{round(x + (y - x) * t):02x}" for x, y in zip(ca, cb))


def colour_for(name):
    for key, colour in COLOURS:
        if key in name:
            return PALETTE[colour]
    return PALETTE[DEFAULT]


def recolour(svg, base):
    return (svg.replace(P_FRONT, base)
               .replace(P_BACK, mix(base, NIGHT, 0.22))
               .replace(P_EMBLEM, mix(base, NIGHT, 0.75))
               .replace(P_PAPER, SNOW))


def main():
    shutil.rmtree(DEST, ignore_errors=True)
    count = 0
    for size in SIZES:
        src_dir = os.path.join(SRC, size, "places")
        out_dir = os.path.join(DEST, size, "places")
        os.makedirs(out_dir)
        for name in os.listdir(src_dir):
            target = os.path.basename(os.path.realpath(os.path.join(src_dir, name)))
            # Only names that resolve to Papirus' default (blue) folders,
            # so explicitly coloured variants like folder-red stay as they are
            if not target.startswith(("folder-blue", "user-blue")):
                continue
            with open(os.path.join(src_dir, target)) as f:
                svg = f.read()
            with open(os.path.join(out_dir, name), "w") as f:
                f.write(recolour(svg, colour_for(name)))
            count += 1

    dirs = []
    sections = []
    for size in SIZES:
        n = size.split("x")[0]
        for scale in (1, 2):
            d = f"{size}{'@2x' if scale == 2 else ''}/places"
            if scale == 2:
                os.symlink(size, os.path.join(DEST, f"{size}@2x"))
            dirs.append(d)
            sections.append(f"[{d}]\nContext=Places\nSize={n}\nScale={scale}\nType=Fixed\n")
    with open(os.path.join(DEST, "index.theme"), "w") as f:
        f.write("[Icon Theme]\nName=Tokyo-Snow\n"
                "Comment=Papirus-Dark with tokyo-snow folders\n"
                "Inherits=Papirus-Dark,breeze-dark,hicolor\nExample=folder\n"
                f"Directories={','.join(dirs)}\n\n" + "\n".join(sections))
    print(f"wrote {count} icons to {DEST}")


if __name__ == "__main__":
    main()
