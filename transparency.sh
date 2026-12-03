#!/bin/bash
#
# Turns omaclaude's see-through Claude window on or off. Opt-in: nothing
# else in the plugin touches the Hyprland config. Run as your own user.
#
#   transparency.sh on       add the omaclaude block to ~/.config/hypr/hyprland.lua
#   transparency.sh off      remove that block (and only that block)
#   transparency.sh status   say whether it is on
#
# The block is three lines between fixed markers. "off" removes it only when
# all three lines are exactly as written by "on"; anything else in the file is
# left alone.
#
set -euo pipefail

if [[ $EUID -eq 0 ]]; then
  echo "omaclaude: run this as your own user, not with sudo" >&2
  exit 1
fi

hypr="$HOME/.config/hypr/hyprland.lua"
rule="$HOME/.local/share/omaclaude/transparency.lua"
begin='-- >>> omaclaude transparency (remove with: transparency.sh off)'
load='pcall(dofile, os.getenv("HOME") .. "/.local/share/omaclaude/transparency.lua")'
end='-- <<< omaclaude transparency'
# Written by 0.2.0, which added the rule without asking. Recognised so "off"
# can remove it; never written again.
old_comment='-- omaclaude: see-through Claude window. Delete these two lines to turn it off.'

has_block() { grep -qxF -e "$begin" "$hypr" 2>/dev/null || grep -qxF -e "$old_comment" "$hypr" 2>/dev/null; }

reload() { command -v hyprctl >/dev/null && hyprctl reload >/dev/null 2>&1 || true; }

# Print the file without the omaclaude block. A begin marker counts only when
# the exact load line and end marker follow it; the 0.2.0 comment counts only
# when the exact load line follows it.
strip() {
  awk -v b="$begin" -v l="$load" -v e="$end" -v o="$old_comment" '
    { line[NR] = $0 }
    END {
      for (i = 1; i <= NR; i++) {
        if (line[i] == b && line[i+1] == l && line[i+2] == e) { i += 2; continue }
        if (line[i] == o && line[i+1] == l) { i += 1; continue }
        print line[i]
      }
    }' "$hypr"
}

# Rewrite in place (not via mv) so a symlinked dotfile stays a symlink.
write() {
  local tmp
  tmp=$(mktemp)
  cat >"$tmp"
  cp "$hypr" "$hypr.bak.$(date +%s)"
  cat "$tmp" >"$hypr"
  rm -f "$tmp"
}

case ${1:-} in
  on)
    [[ -f $hypr ]] || { echo "omaclaude: $hypr not found" >&2; exit 1; }
    [[ -f $rule ]] || { echo "omaclaude: $rule missing; restart the shell or run install.sh first" >&2; exit 1; }
    if has_block; then
      echo "omaclaude: transparency is already on"
      exit 0
    fi
    # Before Omarchy's toggles, so its "Window Opacity" settings still win.
    awk -v b="$begin" -v l="$load" -v e="$end" '
      function block() { print b; print l; print e; done = 1 }
      !done && /^require\("default\.hypr\.toggles"\)/ { block() }
      { print }
      END { if (!done) block() }
    ' "$hypr" | write
    reload
    echo "omaclaude: Claude is now slightly see-through. Super + Backspace toggles it on the focused window."
    ;;
  off)
    if ! has_block; then
      echo "omaclaude: transparency is already off"
      exit 0
    fi
    strip | write
    reload
    if has_block; then
      echo "omaclaude: the omaclaude lines in $hypr were edited by hand, so they were left alone. Delete them yourself." >&2
      exit 1
    fi
    echo "omaclaude: transparency is off"
    ;;
  status)
    has_block && echo on || echo off
    ;;
  *)
    echo "usage: $0 on|off|status" >&2
    exit 2
    ;;
esac
