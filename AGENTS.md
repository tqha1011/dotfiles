# AGENTS.md

This file provides guidance to Codex (Codex.ai/code) when working with code in this repository.

## What this repo is

Personal Arch Linux dotfiles for a Hyprland (Wayland) desktop, managed with GNU Stow. Each top-level directory (`hypr`, `waybar`, `rofi`, `zsh`, `assets`, …) is a stow package whose contents mirror paths under `$HOME`. There is no build, lint, or test step. `README.md` lists the package dependencies (pacman + AUR) and the install steps.

## Applying and checking changes

```bash
stow <package>            # link a package into $HOME (.stowrc sets --target=/home/ha)
stow -R <package>         # restow after adding/removing files in a package
hyprctl reload            # re-read the Hyprland config
hyprctl configerrors      # show Hyprland config errors after an edit
killall -SIGUSR2 waybar   # reload waybar config/style
```

The packages are already stowed on this machine, and Stow folds whole directories: for example, `~/.config/hypr` and `~/.config/waybar` are symlinks to the directories in this repo. Edits here are therefore live right away. Only new top-level paths need a restow.

## Things that aren't obvious from a single file

- **The Hyprland config is Lua, not hyprlang.** `hypr/.config/hypr/hyprland.lua` uses the `hl.*` API (`hl.config`, `hl.bind`, `hl.on("hyprland.start", …)`, `hl.dsp.*`, `hl.window_rule`). The Lua type stubs live at `/usr/share/hypr/stubs` (`.vscode/settings.json` points to them). External dispatches use Lua expressions too, e.g. `hyprctl dispatch 'hl.dsp.dpms({ action = "disable" })'` in `hypridle.conf`. Use this same syntax in waybar `on-click` commands too (e.g. `hyprctl dispatch 'hl.dsp.exit()'`). The lock screen is `hyprlock`; swaylock isn't installed.
- **Autostart lives in `hyprland.lua`.** Each daemon gets its own `hl.on("hyprland.start", …)` block: awww wallpaper daemon, blueman-applet, nm-applet, hyprpolkitagent, waybar (started after `fc-cache -f`), fcitx5, dunst, hypridle, cliphist watchers, hyprsunset, `apply-theme.sh`. The waybar block runs `theme-mode apply` first, so the generated color files exist before waybar reads them. Dunst has to start early because `org.kde.plasma.Notifications` is also registered on D-Bus and could otherwise take over notifications. Waybar reloads its own style (`reload_style_on_change`).
- **The center dashboard is also Quickshell** (`quickshell/.config/quickshell/dashboard`): clock, MPRIS player, calendar, volume (PipeWire), brightness (`brightnessctl`) and CPU/RAM/battery. The waybar clock and SUPER+D run `hypr/scripts/dashboard.sh`. Like net-panel it starts on demand, quits after closing and its layer rule sets `no_anim`. The card is tinted by a blurred copy of the album art, or of the current wallpaper when nothing is playing. Read errors with `qs log -c dashboard`.
- **The app launcher and workspace overview share one resident Quickshell process** (`quickshell/.config/quickshell/hub`, started hidden at login, about 180–190 MB). `hypr/scripts/hub.sh <launcher|overview>` toggles a screen over IPC, restarts the process if it died, and falls back to rofi for the launcher. Anything resident must reload `palette.json` through `watchChanges`.
  - `Launcher.qml` (SUPER+Space / SUPER+R): app search ranked by match and use count (`~/.cache/launcher-history.json`), jumps to an app that is already open (Shift+Enter opens a new one), calculator, `> command` in ghostty. To test it, stub `run()`, the jump timer and the history write.
  - `Overview.qml` (SUPER+Tab): geometry from `hyprctl clients -j`, previews through `ScreencopyView` (only the pointed-at card is live). Clicking jumps, dragging a window onto another card moves it. Special workspaces aren't listed. Its dispatches take a table (`hl.dsp.window.move({ workspace = 3, window = "address:0x…" })`).
- **The wallpaper backend is `awww`** (the successor to swww). The current wallpaper is tracked by the symlink `~/.cache/current-wallpaper`, which hyprlock uses as its blurred background. Anything that sets a wallpaper must update that symlink, through `hypr/.config/hypr/scripts/set-wallpaper.sh <path> [duration]` or, for waypaper, its `post_command`. Three places use the wallpaper pool `assets/.local/share/wallpapers` (stowed to `~/.local/share/wallpapers`):
  - startup in `hyprland.lua`, which restores the last wallpaper from the symlink and falls back to chainsaw-man.jpg
  - `hypr/.config/hypr/scripts/wall-picker.sh` (SUPER+W), which opens the Quickshell picker in `quickshell/.config/quickshell/wall-picker` (a strip of slanted slices; like net-panel it starts on demand and quits after closing; its layer rule sets `no_anim`). It lists only the top level of the pool and applies through `set-wallpaper.sh`. New images in the pool are gitignored and stay on this machine; downloaded ones are credited in the pool's `SOURCES.txt`. Run `stow -R assets` after adding one
  - waypaper (the GUI picker)
- **Locking goes through hypridle.** SUPER+L and the waybar lock button run `loginctl lock-session`, and hypridle's `lock_cmd` (`pidof hyprlock || hyprlock`) does the actual locking, so there's never a second instance. The lock screen also locks before suspend. `hyprlock.conf` gets its widget text from `scripts/lock-info.sh {greeting|status|weather}`, and its avatar is `~/.face`. hyprlock's `#` starts a comment, so colors inside markup must be written `##rrggbb`. Testing a hyprlock change means really locking the session (the user has to type their password), so ask first.
- **waypaper rewrites its own `config.ini` at runtime**, for example the selected `wallpaper =`. That file also contains absolute paths into this repo, so a diff in it is often just app state and not a deliberate edit.
- **Colors come from one place: `theme/.config/theme/palettes.toml`** (TokyoNight tokens). `hypr/scripts/theme-render.py` renders `theme/.config/theme/templates/*` into each app's color file:
  - `waybar/colors.css` (`@import`ed by `style.css`)
  - `rofi/shared/colors.rasi`
  - `dunst/dunstrc.d/50-colors.conf`
  - `hypr/colors.lua` (window borders, loaded with `dofile`, with a fallback)
  - `hypr/colors-hyprlock.conf` (`source`d by `hyprlock.conf`)
  - `ghostty/colors` and `~/.cache/theme/palette.sh`
  - `~/.config/starship.toml` (the pill prompt; starship re-reads it on every prompt), `~/.config/eza/theme.yml`
  - tool themes: `~/.config/btop/themes/palette.theme`, `~/.config/lazygit/config.yml`, `~/.config/zellij/themes/palette.kdl`, `~/.config/atuin/themes/palette.toml`, `~/.config/yazi/theme.toml`, and `~/.config/git/config` (delta as `core.pager`, rendered only when `delta` is installed, see `REQUIRES` in `theme-render.py`, because a missing pager breaks `git diff`)
  - `theme-render.py` also derives `<color>_dim` tokens (the color mixed 82% into `bg`) for faint backgrounds such as delta's diff lines
  - `~/.cache/theme/fzf` (`FZF_DEFAULT_OPTS_FILE`, read on every fzf run) and `~/.cache/theme/zsh.zsh` (syntax-highlight and autosuggest colors, sourced by `.zshrc` at shell start)
  - `~/.config/gtk-{3,4}.0/colors.css`, built by mapping every Breeze-Dark color to its nearest token, plus libadwaita names

  All of these are generated and gitignored, so never edit them by hand: change a token or a template, then run `theme-mode apply`. `theme-mode wallpaper` swaps the `[matugen]` tokens for colors extracted from `~/.cache/current-wallpaper`, while status colors (red/yellow/green/orange) stay fixed. SDDM, Plymouth and `TokyoNight.colors` (Qt) still use static TokyoNight values.
- Motion uses one tempo everywhere. Things that appear use `easeOutQuint`; things that leave use `easeInQuart` (windowsOut and layersOut, about 150ms, with the same `popin 92%` as on open). Hyprland's `easeOutQuint` at speed 3 matches waybar's `cubic-bezier(0.23, 1, 0.32, 1)` 300ms transitions, and the Plymouth dots advance every 15 frames (≈300ms).
- **The shell setup has an ordering constraint.** In `zsh/.zshrc`, `fzf --zsh` has to run before `oh-my-zsh.sh` so fzf-tab keeps the Tab key, and oh-my-zsh then rebinds Ctrl-R, so `.zshrc` re-binds it to `fzf-history-widget` right after. fzf-tab must come before zsh-autosuggestions in `plugins`. `~/.config/starship.toml` is generated (not stowed), so edit `theme/.config/theme/templates/starship.toml`.
- **Ghostty's cursor trail is a custom shader** (`ghostty/.config/ghostty/shaders/cursor-trail.glsl`). A Ghostty shader only runs while the window is focused (`custom-shader-animation = true`), and a broken shader can turn the window black: remove the `custom-shader` line to recover. Hyprland does the blur behind Ghostty, so `background-blur` stays unset.
- **Dev helpers live in `zsh/.config/zsh/*.zsh`**, which `.zshrc` sources last (stowed, so a new file there needs `stow -R zsh`). `notify.zsh` has to load after starship because it reads `STARSHIP_CMD_STATUS`. Critical-urgency notifications stay out of dunst's history while they are on screen, so check `dunstctl count displayed` when testing it. The helpers call each other through `~/.config/hypr/scripts/open-in-ide.sh`, the single place that decides which IDE opens a project, and `project-picker.sh` (SUPER+O / SUPER+SHIFT+O) scans `~/Code` for `.git` up to 4 levels deep, the same as `_proj_roots` in `nav.zsh`.
- **btop's `btop.conf` is app state and not stowed** (btop rewrites it on exit). It only needs `color_theme = "palette"` and `theme_background = false` once; the theme file itself is generated.
- **The prompt shrinks after Enter (transient prompt)** by a `zle-line-finish` hook at the end of `.zshrc`: it moves up one line and clears, so it depends on the prompt being exactly two lines. If you change the `format` in `starship.toml` to a different number of lines, change the `\e[1A` there too. The `status` module shows the exit code on the right only after a failed command.
- **SUPER+` is a drop-down terminal.** `hypr/scripts/dropdown-term.sh` runs `ghostty --class=ghostty.dropdown`, and the `dropdown-term` window rule in `hyprland.lua` sends that class to `special:term` and sizes it. Later presses toggle the special workspace, which reuses the `specialWorkspace` animation.
- **Waybar workspace dots:** buttons have an empty `format`, and `#workspaces button label { font-size: 1px }` keeps them 8px tall (the `*` rule would otherwise give the label a 13px line and force the bar to 44px). Check `waybar -l warning` for "minimum height" warnings after you change spacing.
- **Hardcoded user paths:** `.stowrc` targets `/home/ha`, and `waypaper/config.ini` and `.zshrc` contain `/home/ha/...` paths.
- **App theming is done by `hypr/.config/hypr/scripts/apply-theme.sh`, not by stowed files.** It runs at login and sets gsettings (Breeze-Dark, prefer-dark, Tela-dark, Bibata-Modern-Ice) plus `plasma-apply-colorscheme TokyoNight`, using `theme/.local/share/color-schemes/TokyoNight.colors`. `~/.config/gtk-*/` and `kdeglobals` are never stowed, because Plasma (also installed) rewrites them. Qt apps follow it through `QT_QPA_PLATFORMTHEME=kde` in `hyprland.lua`. GTK4 apps on Wayland ignore gsettings and `settings.ini` (they read the KDE portal), so `hyprland.lua` also sets `GTK_THEME=Breeze-Dark`. That theme is then tinted TokyoNight through the generated `colors.css`.
- **`plymouth/` is not a stow package either.** `sudo ./plymouth/install.sh` edits `/etc/kernel/cmdline` (backed up to `.bak-plymouth`) and the dracut config, then runs `reinstall-kernels`. Plymouth can't be previewed from inside a Wayland session.
- **`sddm/` is not a stow package.** The theme has to live in `/usr/share/sddm/themes`, so `sudo ./sddm/install.sh` installs it. To preview without logging out, run `sddm-greeter-qt6 --test-mode --theme sddm/tokyonight`. Its layout mirrors `hyprlock.conf`, so change both together. EndeavourOS ships `/etc/sddm.conf.d/10-endeavouros.conf` with `InputMethod=qtvirtualkeyboard`, which pops a huge on-screen keyboard over the power buttons in the bottom-right; `install.sh` overrides it with an empty `InputMethod=` in `20-tokyonight.conf`.
- **The power menu is Quickshell** (`quickshell/.config/quickshell/power-menu`, SUPER+Escape and the waybar power icon through `hypr/scripts/power-menu.sh`). Shut down, reboot and log out need a second press within 3 seconds, key auto-repeat doesn't count, and a pointer at rest doesn't change the selection. Every action goes through `run()`: to test it, run a copy with `run()` stubbed, never the real one.
- Volume and brightness keys go through `scripts/osd.sh`, which shows a dunst popup with stack tag `osd`, so popups replace each other instead of piling up.
- Some comments in the configs are in Vietnamese.

## Conventions

Commit messages are short and lowercase, sometimes with a `feat:`/`fix:` prefix (e.g. `add auto start hyprpolkitagent`, `fix: reduce loading wallpaper time`). When you add a stow package or a new dependency, update the directory tree and the dependency tables in `README.md`.
