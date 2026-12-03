#!/bin/bash
#
# omaclaude system cleanup. Run with sudo; uninstall.sh calls it for you.
#
# Reverses root/setup.sh and touches only these fixed paths:
#   /usr/lib/claude-desktop/resources/app.asar   (points "main" back at the app's own entry)
#   /etc/pacman.d/hooks/omaclaude.hook
#   /usr/local/bin/omaclaude-patch
# Nothing in any home directory is read or changed.
#
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "omaclaude: run this with sudo" >&2
  exit 1
fi

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
asar=/usr/lib/claude-desktop/resources/app.asar

# Prefer the root-owned copy setup.sh installed.
patcher=/usr/local/bin/omaclaude-patch
[[ -x $patcher ]] || patcher="$here/omaclaude-patch"

if [[ -f $asar ]]; then
  python3 "$patcher" --remove "$asar"
fi
rm -f /etc/pacman.d/hooks/omaclaude.hook /usr/local/bin/omaclaude-patch
echo "omaclaude: unpatched the app and removed the pacman hook and patcher"
