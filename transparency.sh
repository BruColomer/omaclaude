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
# left alone, and "off" fails if lines of ours are still there.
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

# A line outside a comment still loads the rule, with or without the markers.
still_loaded() { sed 's/--.*//' "$hypr" 2>/dev/null | grep -qF 'omaclaude/transparency.lua'; }

reload() { command -v hyprctl >/dev/null && hyprctl reload >/dev/null 2>&1 || true; }

# Print file $1 with the omaclaude block added, before Omarchy's toggles so its
# "Window Opacity" settings still win.
add_block() {
  awk -v b="$begin" -v l="$load" -v e="$end" '
    function block() { print b; print l; print e; done = 1 }
    !done && /^require\("default\.hypr\.toggles"\)/ { block() }
    { print }
    END { if (!done) block() }
  ' "$1"
}

# Print file $1 without the omaclaude block. A begin marker counts only when
# the exact load line and end marker follow it; the 0.2.0 comment counts only
# when the exact load line follows it.
strip_block() {
  awk -v b="$begin" -v l="$load" -v e="$end" -v o="$old_comment" '
    { line[NR] = $0 }
    END {
      for (i = 1; i <= NR; i++) {
        if (line[i] == b && line[i+1] == l && line[i+2] == e) { i += 2; continue }
        if (line[i] == o && line[i+1] == l) { i += 1; continue }
        print line[i]
      }
    }' "$1"
}

snapshot=
built=
staged=
swapping=false
# Once a swap has started, the staged name may hold someone's version of the
# config: it is then only deleted if it holds exactly what this script built.
cleanup() {
  if [[ -n $staged && -e $staged ]]; then
    if ! $swapping || cmp -s -- "$staged" "$built"; then
      rm -f -- "$staged"
    else
      echo "omaclaude: another version of the config was kept at $staged" >&2
    fi
  fi
  rm -f ${snapshot:+"$snapshot"} ${built:+"$built"}
}
trap cleanup EXIT

changed() {
  echo "omaclaude: $hypr changed while it was being edited, so $1. Run the command again." >&2
  exit 1
}

# Replace the config with the output of "$1 <copy of the config>". The new
# version is built from a snapshot, staged next to the real file and swapped
# with it in one step (mv --exchange), so the config is never half written. The
# file that was swapped out is then compared with the snapshot: if someone saved
# in between, it is swapped back. If not, it becomes the backup. A symlinked
# dotfile stays a symlink: the file it points to is the one replaced.
edit() {
  local target backup
  target=$(readlink -f -- "$hypr")
  snapshot=$(mktemp)
  built=$(mktemp)
  cp -- "$target" "$snapshot"
  "$1" "$snapshot" >"$built"
  cmp -s -- "$snapshot" "$built" && return 0
  staged=$(mktemp "${target%/*}/.${target##*/}.omaclaude.XXXXXX")
  cp -p -- "$target" "$staged" # keep the file's permissions
  cat -- "$built" >"$staged"
  [[ $(readlink -f -- "$hypr") == "$target" ]] && cmp -s -- "$snapshot" "$target" ||
    changed "it was not replaced"

  swapping=true
  mv --exchange --no-target-directory -- "$staged" "$target"
  # $staged is now the file that was displaced.
  if ! cmp -s -- "$snapshot" "$staged"; then
    mv --exchange --no-target-directory -- "$staged" "$target"
    changed "the newer version was put back"
  fi
  backup=$(mktemp "$target.bak.$(date +%s).XXXXXX")
  mv -f -- "$staged" "$backup"
}

case ${1:-} in
  on)
    [[ -f $hypr ]] || { echo "omaclaude: $hypr not found" >&2; exit 1; }
    [[ -f $rule ]] || { echo "omaclaude: $rule missing; restart the shell or run install.sh first" >&2; exit 1; }
    if has_block; then
      echo "omaclaude: transparency is already on"
      exit 0
    fi
    edit add_block
    reload
    echo "omaclaude: Claude is now slightly see-through. Super + Backspace toggles it on the focused window."
    ;;
  off)
    if [[ -e $hypr && ! -r $hypr ]]; then
      echo "omaclaude: cannot read $hypr" >&2
      exit 1
    fi
    if ! has_block && ! still_loaded; then
      echo "omaclaude: transparency is already off"
      exit 0
    fi
    edit strip_block
    reload
    if has_block || still_loaded; then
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
