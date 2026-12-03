#!/bin/bash
#
# Reverses install.sh, transparency.sh and root/setup.sh. Run as your own user.
#
# Your own files (theme hook, injector, stylesheet, the transparency block in
# hyprland.lua) are removed as you. Only the system part, which touches fixed
# paths outside your home, is run with sudo: root/remove.sh.
#
#   uninstall.sh              remove everything (asks for your sudo password)
#   uninstall.sh --user-only  remove only the files in your home
#
set -euo pipefail

if [[ $EUID -eq 0 ]]; then
  echo "omaclaude: run this as your own user, not with sudo. It asks for sudo itself for the system part." >&2
  exit 1
fi

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

"$here/transparency.sh" off || true
rm -f "$HOME/.config/omarchy/hooks/theme-set.d/omaclaude" \
  "$HOME/.config/Claude/omaclaude.css"
rm -rf "$HOME/.local/share/omaclaude"
echo "omaclaude: removed the theme hook, injector, stylesheet and transparency rule"

if [[ ${1:-} == --user-only ]]; then
  echo "omaclaude: run 'sudo $here/root/remove.sh' later to also unpatch the app"
  exit 0
fi

if sudo "$here/root/remove.sh"; then
  echo "omaclaude: restart Claude to get the stock colours back."
else
  echo "omaclaude: the system part did not run. Run 'sudo $here/root/remove.sh' to unpatch the app." >&2
fi
