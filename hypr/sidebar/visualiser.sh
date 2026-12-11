#!/bin/sh
# Sidebar visualiser pane: cava in tokyo-snow colours, or a hint until it's installed
if command -v cava >/dev/null; then
    exec cava -p "$HOME/.config/hypr/sidebar/cava.conf"
fi
printf '\033[?25l\n\n  \033[38;2;125;120;96minstall cava for the visualiser:\n  \033[38;2;225;181;104msudo pacman -S cava\033[0m'
exec sleep infinity
