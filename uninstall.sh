#!/bin/bash
#
# Reverses install.sh and root/setup.sh. Run as your own user.
#
# Your own files (theme hook, injector, stylesheet, transparency.lua) are
# removed as you. hyprland.lua is only read: if it still has the line you added
# for transparency, you are told to delete it. The system part uses sudo only on
# the root-owned patcher that root/setup.sh installed and on fixed system paths.
# Nothing from this checkout is ever run as root. If that patcher is missing or
# not root-owned, the system part stops without unpatching anything.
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

# hyprland.lua is yours, so it is not edited. If it still loads the transparency
# rule, or can't be checked, carry on, but say so again at the end and exit with
# an error.
hypr="$HOME/.config/hypr/hyprland.lua"
left_behind=
if [[ -e $hypr && ! -r $hypr ]]; then
  left_behind="$hypr could not be read, so check it for a line loading omaclaude/transparency.lua and delete it."
elif [[ -e $hypr ]] && sed 's/--.*//' "$hypr" | grep -F 'omaclaude/transparency.lua' >/dev/null; then
  left_behind="$hypr still has the line loading omaclaude/transparency.lua. Delete it yourself, and the omaclaude comments around it."
fi
finish() {
  local rc=$?
  [[ -n $left_behind ]] || return 0
  echo "omaclaude: uninstall is incomplete: $left_behind" >&2
  ((rc)) || exit 1
}
trap finish EXIT

rm -f "$HOME/.config/omarchy/hooks/theme-set.d/omaclaude" \
  "$HOME/.config/Claude/omaclaude.css"
rm -rf "$HOME/.local/share/omaclaude"
echo "omaclaude: removed the theme hook, injector, stylesheet and transparency.lua"

if [[ ${1:-} == --user-only ]]; then
  echo "omaclaude: run '$here/uninstall.sh' later to also unpatch the app"
  exit 0
fi

patcher=/usr/local/bin/omaclaude-patch
hook=/etc/pacman.d/hooks/omaclaude.hook
asar=/usr/lib/claude-desktop/resources/app.asar
restore="sudo pacman -S claude-desktop"

if [[ ! -e $patcher && ! -L $patcher && ! -e $hook ]]; then
  echo "omaclaude: no system files installed, nothing to remove with sudo."
  echo "omaclaude: if the app was patched anyway, '$restore' restores the stock app."
  exit 0
fi

# A regular file (not a link), owned by root, not writable by anyone else.
if [[ -z $(find "$patcher" -maxdepth 0 -type f -user root ! -perm /022 2>/dev/null) ]]; then
  echo "omaclaude: $patcher is missing or not root-owned, so the app was not unpatched." >&2
  echo "omaclaude: to restore the stock app, run 'sudo rm -f $hook $patcher' and then '$restore'." >&2
  exit 1
fi

if [[ -f $asar ]] && ! sudo /usr/bin/python3 -I "$patcher" --remove "$asar"; then
  echo "omaclaude: could not unpatch the app. '$restore' restores the stock app." >&2
  exit 1
fi
sudo rm -f "$hook" "$patcher"
echo "omaclaude: unpatched the app and removed the pacman hook and patcher. Restart Claude to get the stock colours back."
