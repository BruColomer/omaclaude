# omaclaude

![omaclaude: Claude desktop, in your Omarchy theme](preview.png)

Makes the [Claude desktop app](https://claude.ai/download) follow your [Omarchy](https://omarchy.org) theme. Every `omarchy theme set` recolours the whole app (sidebar, chat, Code tab, terminal pane, buttons, accents) within a second, with no restart.

It reads the theme's `colors.toml` and rebuilds the app's own colour scales from it: the gray ramp behind every surface, text and border, and the accent, danger, success and warning roles. The app's contrast steps are kept, so it still reads like Claude, only in your colours.

## Requirements

- Omarchy (Quattro shell)
- The `claude-desktop` package, installed at `/usr/lib/claude-desktop`
- `python3`

## Install

```bash
omarchy plugin add https://github.com/BruColomer/omaclaude --enable
```

The plugin puts the theme hook in place by itself. The app has no theming support, so it also needs a small loader added to it once. That step needs root:

```bash
sudo ~/.config/omarchy/plugins/io.github.brucolomer.omaclaude/root/setup.sh
```

Then quit Claude completely and open it again.

### Transparency

Optional and off by default: omaclaude can make the Claude window slightly see-through (93% opacity when focused, 90% when not). Run, as your own user:

```bash
~/.config/omarchy/plugins/io.github.brucolomer.omaclaude/transparency.sh on
```

This adds a three-line block, between `-- >>> omaclaude transparency` and `-- <<< omaclaude transparency` markers, to `~/.config/hypr/hyprland.lua` (the previous version is kept as a backup next to it) and reloads Hyprland. The new version is staged next to the file and swapped with it in one step, so it is never half written. The version that was swapped out is checked: if you saved the file while the script was working, your save is put back and the script stops. A symlinked `hyprland.lua` stays a symlink. `transparency.sh off` removes exactly that block and nothing else, and reports an error if you edited those lines and some are still there. Nothing else in the plugin touches your Hyprland config.

While it is on, <kbd>Super</kbd> + <kbd>Backspace</kbd> (Omarchy's own transparency toggle) switches it off for the focused window until that window is closed.

### What the root step does

`root/setup.sh` installs two files and runs one of them:

- `/usr/local/bin/omaclaude-patch` adds a loader file to `/usr/lib/claude-desktop/resources/app.asar` and points the app's entry point at it. The loader loads `~/.local/share/omaclaude/inject.js` if it exists, then starts the app exactly as before. No app code is modified, and nothing is downloaded or executed.
- `/etc/pacman.d/hooks/omaclaude.hook` re-runs the patcher after each `claude-desktop` upgrade, because an upgrade replaces `app.asar`.

The injector runs inside the app and only inserts `~/.config/Claude/omaclaude.css` into the app's pages. It watches that file and swaps in the new version when it changes. The terminal pane is drawn with WebGL, so CSS can't reach it; for that pane a small in-page script sets the terminal's colour palette (the same mapping as Omarchy's Alacritty theme) and nothing else. It opens no ports and makes no network requests.

One more thing runs at app start, before the app reads its settings: it undoes the app's *automatic* hardware-acceleration shutoff (see [Hardware acceleration](#hardware-acceleration)). It touches nothing else in the app's settings.

## How it fits together

| Piece | Location | Role |
|---|---|---|
| Transparency (opt-in) | `~/.local/share/omaclaude/transparency.lua`, loaded from `~/.config/hypr/hyprland.lua` after `transparency.sh on` | Makes the Claude window see-through |
| Theme hook | `~/.config/omarchy/hooks/theme-set.d/omaclaude` | Runs `gen-css.py` on every theme switch |
| Generator | `~/.local/share/omaclaude/gen-css.py` | `colors.toml` → `~/.config/Claude/omaclaude.css` |
| Injector | `~/.local/share/omaclaude/inject.js` | Inserts the stylesheet into the app, live |
| GPU guard | `~/.local/share/omaclaude/gpu-autodisable.js` | Reverts the app's automatic hardware-acceleration shutoff at start |
| Loader | inside `app.asar` (root step) | Loads the injector at app start |

The shell plugin runs `install.sh` at every shell start, which keeps the user-level files current after a plugin update. It never runs anything as root.

## Hardware acceleration

The Claude app turns hardware acceleration off by itself after three GPU-process crashes in one session, and never turns it back on. Ending your Hyprland session (logout, reboot, shutdown) while Claude is still running kills its GPU process each time, so on Omarchy the app ends up with a DOM-rendered terminal pane and a laggy UI after a few days, until you find *Help → Troubleshooting → Disable Hardware Acceleration*.

At app start, before the app reads its config, omaclaude reverts that automatic shutoff: when `isHardwareAccelerationAutoDisabled` is `true` in `~/.config/Claude/claude_desktop_config.json`, it sets the three `isHardwareAcceleration*` flags to `false` and removes the app's `gpu-crash-streak` marker. Details:

- A shutoff you chose yourself (the Help menu toggle) is never touched.
- It acts at most once per login session (boot + Hyprland instance, remembered in `~/.local/share/omaclaude/gpu-session`). If your GPU really is broken and the app switches acceleration off again mid-session, it stays off until your next login, so the cost is one retry per login, not a crash loop.
- It does nothing while another Claude instance is running, and it logs each repair to `~/.local/share/omaclaude/gpu-autodisable.log`.

Run `node --test test/gpu-autodisable.test.js` to check the logic.

## Light and dark

The app picks its light or dark scale from the system colour scheme (`org.gnome.desktop.interface color-scheme`). For a light Omarchy theme, set that to `prefer-light` (or set Claude's own appearance to Light). Otherwise the app keeps its dark scale, which omaclaude has built for a light theme, and the colours come out inverted.

## Uninstall

Run as your own user, not with `sudo`:

```bash
~/.config/omarchy/plugins/io.github.brucolomer.omaclaude/uninstall.sh
omarchy plugin remove io.github.brucolomer.omaclaude
```

The first command removes, as you, the files in your home: the theme hook, injector, stylesheet and the transparency block (only if it is exactly as `transparency.sh on` wrote it). Then, with `sudo`, it runs the root-owned `/usr/local/bin/omaclaude-patch --remove`, which points `/usr/lib/claude-desktop/resources/app.asar` back at its original entry point, and deletes `/etc/pacman.d/hooks/omaclaude.hook` and that patcher. Nothing from the plugin folder is run as root, and nothing running as root reads or changes your home. If the installed patcher is missing or not root-owned, nothing is unpatched and the script tells you how to restore the stock app with `sudo pacman -S claude-desktop`. If the transparency lines can't be removed from `hyprland.lua`, the rest is still uninstalled, and the script says they are still there and exits with an error. Restart Claude to get the stock colours back. `uninstall.sh --user-only` skips the system part.

## Notes

- Unofficial. Not affiliated with or endorsed by Anthropic.
- A Claude update can rename the app's internal colour variables. If the colours stop applying after an update, open an issue.
- Electron's asar integrity check is not enforced on Linux, which is what lets the loader be added without rebuilding the app.

## License

MIT
