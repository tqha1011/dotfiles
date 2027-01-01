# dotfiles

Personal Linux desktop configuration for a Hyprland-based Wayland setup, managed with [GNU Stow](https://www.gnu.org/software/stow/). Each top-level directory is a stow package that maps onto `$HOME`.

![Picking a wallpaper: slanted strip, then a circle that opens from the center](docs/screenshots/wallpaper.webp)

A notch-style bar and floating glass cards, with a launcher, workspace overview, notification center, wallpaper picker, dashboard and power menu written in [Quickshell](https://quickshell.org). One palette file colors everything.

![Desktop](docs/screenshots/desktop.webp)

| | |
| --- | --- |
| ![Launcher](docs/screenshots/launcher.webp)<br>**Launcher** `SUPER+Space` | ![Workspace overview](docs/screenshots/overview.webp)<br>**Workspace overview** `SUPER+Tab` |
| ![Wallpaper picker](docs/screenshots/picker.webp)<br>**Wallpaper picker** `SUPER+W` | ![Dashboard](docs/screenshots/dashboard.webp)<br>**Dashboard** `SUPER+D` |
| ![Notification center](docs/screenshots/notifications.webp)<br>**Notification center** `SUPER+N` | ![Power menu](docs/screenshots/power.webp)<br>**Power menu** `SUPER+Escape` |

## Keybindings

| Keys | Action |
| --- | --- |
| `SUPER+Space` / `SUPER+R` | Launcher dock: apps, calculator, `>` commands |
| `SUPER+Tab` | Workspace overview |
| `SUPER+W` | Wallpaper picker |
| `SUPER+D` | Dashboard (also the bar clock) |
| `SUPER+N` / `SUPER+SHIFT+N` / `SUPER+CTRL+N` | Notification center / close popups / do not disturb |
| `SUPER+SHIFT+V` | Clipboard history with image and color previews |
| `SUPER+T` / `SUPER+SHIFT+T` | Palette menu with live preview / follow the wallpaper |
| `SUPER+O` / `SUPER+SHIFT+O` | Open a project in a terminal / IDE |
| `` SUPER+` `` | Drop-down terminal |
| `SUPER+X` / `Ctrl-E` in a terminal | Scripts and scheduled jobs: card / fzf screen (needs `scripts`, see below) |
| `SUPER+L` / `SUPER+Escape` | Lock / power menu |
| `SUPER+SHIFT+R` | Record a region (click for the whole screen); press again to stop |
| `SUPER+SHIFT+X` | Copy the text in a screen region (OCR) |
| `SUPER+/` | Searchable list of keybindings |

`SUPER+X` and `Ctrl-E` are front ends for the `scripts` command from a separate repo, `devops_playground`. Link it with `ln -s <that repo>/manage/scripts.sh ~/.local/bin/scripts`; without it `Ctrl-E` keeps its usual end-of-line. In the card, the box beside a script says what it does and lists its flags; click one (or `Alt+1`…`9`) and press `Enter` to run with it.

## Directory tree

```text
dotfiles/
├── docs/screenshots/                     # Images used by this README (not a stow package)
│
├── assets/
│   └── .local/share/
│       ├── ascii/
│       │   └── logo.txt                  # ASCII art used by fastfetch
│       └── wallpapers/                   # Wallpaper pool used by awww / waypaper
│
├── dunst/
│   └── .config/dunst/
│       └── dunstrc                       # Fallback notification daemon (not autostarted; the Quickshell hub serves notifications)
│
├── fastfetch/
│   └── .config/fastfetch/
│       └── config.jsonc                  # System info screen shown in terminal
│
├── ghostty/
│   └── .config/ghostty/
│       ├── config                        # Terminal emulator config (colors file is generated)
│       └── shaders/cursor-trail.glsl     # Glowing trail that follows the cursor
│
├── hypr/
│   └── .config/hypr/
│       ├── hyprland.lua                  # Main Hyprland compositor config (Lua)
│       ├── hypridle.conf                 # Idle/lock/suspend timers
│       ├── hyprlock.conf                 # Lock screen (clear wallpaper, left-aligned stacked clock, avatar from ~/.face)
│       ├── lock-shade.png                # Left-to-right shade behind the lock screen text
│       ├── hyprlock/wallpapers/          # Old lock screen background (unused)
│       └── scripts/
│           ├── wall-thumbs.sh            # Thumbnails for the picker, cached in ~/.cache/wall-picker
│           ├── dashboard.sh              # Opens/closes the center dashboard (SUPER+D or the waybar clock)
│           ├── hub.sh                    # Opens/closes the resident screens: launcher, clipboard, themes, projects, overview, notifications, wallpaper
│           ├── set-wallpaper.sh          # Sets wallpaper + records it in ~/.cache/current-wallpaper
│           ├── apply-theme.sh            # Dark GTK/Qt, Tela-dark icons, Bibata cursor (runs at login)
│           ├── record.sh                 # Screen recording toggle (SUPER+SHIFT+R) + the waybar timer
│           ├── ocr.sh                    # Screen region → text in the clipboard (SUPER+SHIFT+X)
│           ├── osd.sh                    # Volume/brightness keys + dunst progress popup
│           ├── lock-info.sh              # Greeting / battery+wifi / weather text for hyprlock
│           ├── theme-mode                # Palette switch: <preset> | wallpaper (SUPER+SHIFT+T toggles)
│           ├── scripts-panel.sh          # Opens/closes the scripts card (SUPER+X)
│           ├── net-panel.sh              # Opens/closes the Wi-Fi + Bluetooth panel (starts on demand)
│           ├── power-menu.sh             # Opens/closes the power menu (SUPER+Escape and the waybar power icon)
│           ├── theme-render.py           # Renders palette tokens into every app's color file
│           ├── dropdown-term.sh          # Drop-down ghostty scratchpad (SUPER+`)
│           ├── open-in-ide.sh            # Opens a path in IDEA / Rider / VS Code depending on the project
│           └── colorpick.sh              # hyprpicker + notification with a swatch (SUPER+SHIFT+C)
│
├── atuin/
│   └── .config/atuin/
│       └── config.toml                   # Shell history search (themes/palette.toml is generated)
│
├── quickshell/
│   └── .config/quickshell/
│       ├── dashboard/                    # Clock, music, calendar, volume, brightness, system meters (QML)
│       ├── scripts-panel/                # Scripts as cassettes on a tape deck, with flag picker (SUPER+X); front end for the `scripts` command
│       ├── hub/                          # Resident process: Notifications (SUPER+N), Launcher (SUPER+Space), Overview (SUPER+Tab), WallPicker (SUPER+W), key list (SUPER+/)
│       ├── power-menu/shell.qml          # Lock / sleep / shut down / reboot / log out (SUPER+Escape)
│       └── net-panel/                    # Wi-Fi + Bluetooth glass panel (click the waybar icons; QML)
│       ├── shell.qml                     # Window, open/close animation, `panel toggle` IPC
│       ├── Wifi*.qml / Bluetooth*.qml    # Sections and rows
│       ├── Glass*.qml / Radar.qml        # Card, row, button, scan radar
│       └── Theme.qml                     # Colors from ~/.cache/theme/palette.json
│
├── rofi/
│   └── .config/rofi/
│       ├── launcher.rasi                 # App launcher theme
│       └── shared/
│           ├── colors.rasi               # generated by theme-render.py (gitignored)
│           └── fonts.rasi
│
├── waybar/
│   └── .config/waybar/
│       ├── config.jsonc                  # Bar modules layout
│       ├── style.css                     # Bar styling
│       └── scripts/
│           ├── ram.sh                    # RAM module: usage + top memory users in the tooltip
│           └── data.sh                   # Data module: today's wlan0 traffic from vnstat, last 7 days in the tooltip
│
├── waypaper/
│   └── .config/waypaper/
│       └── config.ini                    # GUI wallpaper picker config
│
├── sddm/                                 # NOT a stow package — login screen theme, installed with sudo
│   ├── install.sh                        # sudo ./sddm/install.sh
│   └── tokyonight/                       # Qt6 QML theme matching hyprlock (install.sh also copies the current wallpaper)
│
├── nvidia/                               # NOT a stow package — NVIDIA clock floor when the Asus monitor is plugged in
│   └── install.sh                        # sudo ./nvidia/install.sh
│
├── plymouth/                             # NOT a stow package — boot splash, sudo ./plymouth/install.sh
│   ├── install.sh / uninstall.sh
│   └── tokyonight/                       # Script theme: 5 dots, active one stretches (like waybar)
│
├── theme/
│   ├── .config/theme/
│   │   ├── palettes.toml                 # Color presets (TokyoNight, Catppuccin, Gruvbox, Rosé Pine)
│   │   └── templates/                    # One template per app color file (incl. starship prompt, fzf, eza, zsh highlight)
│   └── .local/share/color-schemes/
│       └── TokyoNight.colors             # KDE/Qt color scheme (applied by hypr/scripts/apply-theme.sh)
│
├── layout                        # Power menu entries
│       ├── style.css
│       └── icons/                        # PNG icons rendered from Nerd Font glyphs (normal + hover)
│
├── yazi/
│   └── .config/yazi/
│       └── yazi.toml                     # File manager (theme.toml is generated); `y` cd's on exit
│
├── zellij/
│   └── .config/zellij/
│       ├── config.kdl                    # Terminal multiplexer (themes/palette.kdl is generated)
│       └── layouts/dev.kdl               # shell / run / git tabs for a project session
│
├── zsh/
│   ├── .zshrc                            # Shell config (oh-my-zsh, plugins, fzf, eza, bat, zoxide, starship)
│   └── .config/zsh/
│       ├── nav.zsh                       # bare cd: folder browser; pj / zp / o / ff / rgf: jump between projects, search, open in IDE
│       ├── dev.zsh                       # git, gh, docker, ports, Postgres helpers
│       ├── cheat.zsh                     # cheat / Ctrl-G: fzf lookup of docker, curl, jq, java/gradle, git and common Linux commands (data in cheatsheet.txt)
│       ├── cheatsheet.txt                # One entry per line: group :: description :: command
│       ├── scripts.zsh                   # Ctrl-E: the fzf `scripts` screen in the terminal (only if `scripts` is installed)
│       └── notify.zsh                    # Desktop notification when a long command finishes unfocused
│
├── install.sh                            # New machine: packages, oh-my-zsh, stow (--dry-run to preview)
├── packages.txt / packages-aur.txt       # Package lists read by install.sh
├── .stowrc                               # Stow target defaults to $HOME
├── .vscode/settings.json
├── .gitignore
└── README.md
```

## Prerequisites

- Arch Linux (or an Arch-based distro) with `pacman` and an AUR helper such as [`yay`](https://github.com/Jguer/yay).
- Git.

Install `git` and `stow` first if you don't already have them:

```bash
sudo pacman -S --needed git stow
```

## Installing the dependencies

### Core desktop (official repos)

The list is in [`packages.txt`](packages.txt); `./install.sh` (below) installs it, or by hand:

```bash
sudo pacman -S --needed $(grep -v '^#' packages.txt)
```

| Package | Used for |
| --- | --- |
| `hyprland` | Wayland compositor (config in `hypr/`, written in Lua) |
| `hypridle` / `hyprlock` | Idle timeout handling and lock screen |
| `waybar` | Status bar |
| `rofi` | Fallback app launcher, used only if Quickshell is down |
| `dunst` | Fallback notification daemon, used only if the Quickshell hub is down |
| `fastfetch` | Terminal system info banner |
| `ghostty` | Terminal emulator |
| `zsh` + `zsh-autosuggestions` + `zsh-syntax-highlighting` | Shell and plugins used in `.zshrc` |
| `starship` | Shell prompt (pill layout, template in `theme/` so it follows the palette) |
| `jq` | Reads JSON from `hyprctl` and from `scripts json` |
| `fzf` + `fd` | Fuzzy finder: Ctrl-R / Ctrl-T / Alt-C, colors from the palette |
| `eza` | `ls` replacement (aliases in `.zshrc`, theme from the palette) |
| `bat` | `cat` replacement and man pager |
| `zoxide` | Smarter `cd` |
| `atuin` | Shell history search on Ctrl-R (themed, `atuin import auto` once to bring in old history) |
| `yazi` | Terminal file manager with image previews (`y`), themed through the palette |
| `zellij` | Terminal multiplexer, `zj` attaches/creates the `main` session |
| `btop` | System monitor, themed through `~/.config/btop/themes/palette.theme` |
| `direnv` | Loads `.envrc` per project directory (needs `direnv allow`) |
| `xh` | `http` / `https` commands for calling APIs |
| `lazydocker` | Docker TUI (`lzd`) |
| `pgcli` | Postgres client used by `pgsh` (falls back to `psql` inside the container) |
| `tailspin` | Highlights logs piped through `tspin` (used by `dlogs`) |
| `lazygit` + `git-delta` | Git TUI and diff pager (`lg`); delta only gets wired into git once it is installed |
| `brightnessctl` | Laptop brightness keybinds |
| `playerctl` | Media key bindings |
| `wireplumber` | Provides `wpctl`, used for volume keybinds |
| `pavucontrol` | Audio mixer (opened from the waybar pulseaudio module) |
| `networkmanager` | Provides `nmcli`, used by the network module |
| `vnstat` | Traffic history for the waybar data module (shows how much a phone hotspot has used). Enable it with `sudo systemctl enable --now vnstat` |
| `quickshell` | App launcher, workspace overview, wallpaper picker, center dashboard, power menu and Wi-Fi + Bluetooth panel in `quickshell/` (notifications, launcher, overview and wallpaper picker share one process that waits hidden from login; the rest start on demand and quit when closed) |
| `upower` | Battery meter in the dashboard |
| `blueman` + `bluez-utils` | Bluetooth pairing prompts (`blueman-applet`), advanced manager, `bluetoothctl` |
| `network-manager-applet` + `nm-connection-editor` | Password prompts (`nm-applet`) and advanced connection settings |
| `imagemagick` | Provides `magick`, used to render the color picker swatch and the wallpaper picker thumbnails |
| `ttf-jetbrains-mono-nerd` | Nerd Font used across waybar, rofi, ghostty |
| `otf-font-awesome` | Icon glyphs used by waybar |
| `awww` | Wallpaper daemon (autostarted in `hyprland.lua`, sets/transitions wallpapers) |
| `hyprshot` + `grim` + `slurp` + `wl-clipboard` | Screenshots (Print / SUPER+SHIFT+P), saved to `~/Pictures/Screenshots` and copied to clipboard |
| `libnotify` | Provides `notify-send`, used by hyprshot to post a notification |
| `cliphist` | Clipboard history (SUPER+SHIFT+V, shown by the launcher) |
| `hyprsunset` | Night light, schedule in `hypr/hyprsunset.conf` |
| `hyprpicker` | Color picker (SUPER+SHIFT+C) |
| `matugen` | Extracts a palette from the wallpaper for `theme-mode wallpaper` |
| `wf-recorder` | Screen recording (SUPER+SHIFT+R), saved to `~/Videos/Recordings` |
| `tesseract` + `tesseract-data-eng` / `-vie` | OCR of a screen region (SUPER+SHIFT+X) |
| `power-profiles-daemon` | Power profile switch next to the waybar battery. Enable it with `sudo systemctl enable --now power-profiles-daemon` |

### AUR packages (install with `yay`)

Listed in [`packages-aur.txt`](packages-aur.txt).

| Package | Used for |
| --- | --- |
| `waypaper` | GUI wallpaper picker (alternative to the rofi script) |
| `brave-bin` | Browser autostarted on login |
| `google-chrome` | Second browser for company coding tests that need real Chrome (proctoring, webcam, screen sharing) |
| `bibata-cursor-theme-bin` | Cursor (Bibata-Modern-Ice) for Hyprland, GTK, Qt and SDDM |

### posting (installed with `uv`, not a pacman/AUR package)

Terminal HTTP client for testing APIs (requests, headers, bodies and environments in a TUI). It has no config in this repo; collections live wherever you start it:

```bash
uv tool install posting
```

### oh-my-zsh (not a pacman/AUR package)

`.zshrc` expects oh-my-zsh to already be installed, plus the `fzf-tab` plugin (Tab completion menu through fzf):

```bash
sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
git clone https://github.com/Aloxaf/fzf-tab ~/.oh-my-zsh/custom/plugins/fzf-tab
```

## Applying the dotfiles

On a fresh machine, one script installs the packages, clones oh-my-zsh and fzf-tab, and stows everything. It stops without changing links if a file is already in the way:

```bash
git clone <this-repo-url> ~/Code/personal/dotfiles
cd ~/Code/personal/dotfiles
./install.sh --dry-run   # see what it would do
./install.sh
```

Or clone the repo and stow only the packages you want:

```bash
git clone <this-repo-url> ~/Code/personal/dotfiles
cd ~/Code/personal/dotfiles
stow hypr waybar rofi dunst fastfetch ghostty waypaper zsh assets theme atuin zellij yazi quickshell
```

Login screen (SDDM) theme, outside `$HOME` so it needs root:

```bash
sudo ./sddm/install.sh   # run again to carry a new wallpaper over to the login screen
```

Boot splash (Plymouth): backs up `/etc/kernel/cmdline`, adds `quiet splash` and the dracut module, then rebuilds the initramfs. `uninstall.sh` reverts all of it.

```bash
sudo pacman -S plymouth
sudo ./plymouth/install.sh
```

`.stowrc` already points the stow target at `$HOME`, so no `-t` flag is needed. Re-run `stow -R <package>` after adding new files to a package (e.g. a new wallpaper) to refresh its symlinks.
