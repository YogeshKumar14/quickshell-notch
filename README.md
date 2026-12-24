# QuickShell Top Notch

[![Release](https://img.shields.io/badge/release-v2.10.0-blue.svg?style=flat-square)](https://github.com/YogeshKumar14/quickshell-notch/releases)
[![License](https://img.shields.io/badge/license-MIT-green.svg?style=flat-square)](LICENSE)
[![Tests](https://img.shields.io/badge/tests-106%20passed-brightgreen.svg?style=flat-square)](tests/)
[![E2E Tests](https://img.shields.io/badge/e2e-59%20passed-brightgreen.svg?style=flat-square)](scripts/core/e2e_test_suite.py)
[![Arch Linux](https://img.shields.io/badge/Arch%20Linux-supported-1793D1.svg?style=flat-square&logo=arch-linux&logoColor=white)](install.sh)
[![Hyprland](https://img.shields.io/badge/Hyprland-%E2%89%A50.49-00A86B.svg?style=flat-square)](https://hyprland.org)
[![QuickShell](https://img.shields.io/badge/QuickShell-v0.3.1+-orange.svg?style=flat-square)](https://quickshell.outfoxxed.me/)

A smooth, lightweight dynamic island and status bar for [Hyprland](https://hyprland.org) built with [QuickShell](https://quickshell.outfoxxed.me/). Automatically adapts its colors to your wallpaper using [Matugen](https://github.com/InioX/matugen) or [Wallust](https://github.com/explosion-mental/wallust), pairs Apple SF Pro typography with SF Symbols icons, and integrates with PipeWire, NetworkManager, BlueZ, and MPRIS media players.

Top Notch morphs fluidly between a compact top-center pill and an expanded dashboard for media, apps, wallpapers, hardware stats, and quick settings.

---

## Showcase

### Video Demonstration
<video src="assets/notch_demo.mp4" width="100%" controls="controls"></video>

### Media Controller & Audio Routing (Tab 0 & Drawer)
| Active Media Playback & Scrubber | Audio Output & Input Drawer |
| :---: | :---: |
| ![Media Controller](assets/showcase1.png)<br><sub>Tab 0: MPRIS media controls, squircle album art, wallpaper-synced Aurora bloom & 7-day calendar</sub> | ![Audio Routing Drawer](assets/showcase3.png)<br><sub>Apple Dark Glass 2-column PipeWire output sink & input source switcher</sub> |

### App Launcher & Wallpaper Selector (Tabs 1 & 2)
| Fast App Launcher | Dynamic Wallpaper Selector |
| :---: | :---: |
| ![App Launcher](assets/showcase4.png)<br><sub>Tab 1: Search-filtered application grid with Apple Dark Glass cards</sub> | ![Wallpaper Selector](assets/showcase5.png)<br><sub>Tab 2: Wallpaper thumbnail grid with Matugen / Wallust palette sync</sub> |

### Hardware Monitoring & System Controls (Tab 3 & OSD)
| Hardware Stats Dashboard | Interactive Hardware OSD |
| :---: | :---: |
| ![Hardware Stats](assets/showcase6.png)<br><sub>Tab 3: Native FileView CPU/RAM/Net sparklines and disk storage ring</sub> | ![Hardware OSD](assets/showcase7.png)<br><sub>Top-center brightness OSD overlay with banana yellow accent & rotating sun icon</sub> |

### Settings Control Center & Live Aurora Preview
![Settings Aurora Tab](assets/showcase8.png)
*Revamped Apple Dark Glass 5-page Settings window with live interactive GPU Aurora shader preview, presets, custom palette controls, and performance pacing.*

### Compact Visualizer Pill
![Compact Status Pill](assets/showcase2.png)
*Compact pill displaying album art thumbnail, CAVA audio spectrum, track title, concave bezel ears, and wallpaper-synced hairline Aurora rim.*

---

## Features

- **Fluid Spring Animations**: Smooth, bouncy transitions between compact pill, expanded dashboard, tabs, and drawers with no sudden snapping.
- **Wallpaper-Synced Aurora & Rim**: Soft ambient blooms, a subtle hairline rim, and a traveling perimeter comet that react to music, motion, and wallpaper colors — seamlessly tracing the curved top bezel ears.
- **Apple Dark Glass Design**: Translucent dark glass cards, crisp hairline borders, SF Pro / SF Mono typography, and SF Symbols icons tuned for readability over OLED black.
- **Media Controller (Tab 0)**: Play/pause, seek, skip, and rewind controls with album art, a 7-day calendar strip, and live MPRIS integration.
- **Fast App Launcher (Tab 1)**: Cached desktop app grid with instant search filtering.
- **Wallpaper Selector (Tab 2)**: Thumbnail grid powered by `awww` that switches wallpapers and updates your system color palette automatically.
- **Hardware Stats (Tab 3)**: Live CPU, RAM, Network, and Disk monitoring read directly from the kernel with minimal overhead, pausing automatically when hidden.
- **Live Audio Visualizer**: CAVA-powered reactive spectrum in the compact pill with three styles (`Bars`, `Wave`, `Pulsar`) that sleeps when idle.
- **Bottom Waveform Visualizer**: Full-width, click-through cyberpunk dual-neon waveform along the bottom edge synced to your wallpaper colors, with contrast scrim, 30/60 FPS toggle, silence sleep, and smooth fade-out/in across lock and unlock.
- **Native Wayland Lock Screen (`SUPER + L`)**: Bouncy stacked clock digits (`Fredoka`), blurred wallpaper with auto-contrast colors, morphing password shapes, live 4-bar equalizer, Caps Lock warning, 2-click power controls, and instant pre-cached wallpaper transitions.
- **Quick Drawers & OSD**: Built-in drawers for PipeWire audio routing, Wi-Fi, Bluetooth, notifications, and power actions (including instant Lock) — plus smooth volume/brightness popups and centered rotating spinners.
- **Workspace Indicator**: Shows active and occupied Hyprland workspaces on the compact pill; click a dot to switch.
- **Battery Indicator**: Clean capsule icon with live percentage, charging indicator, and color-coded status tiers.
- **Revamped Settings Window**: 5-page control center (`Hyprland`, `Notch`, `Aurora`, `Visualizer`, `System & Apps`) with lazy-loaded tabs, a live 30 FPS Aurora preview, quick presets, custom colors, bottom waveform controls, and instant apply without restarting.
- **Pure Lua Hyprland Config**: Persists window gaps, borders, blur, shadows, and input settings directly to `~/.config/hypr/quickshell_hypr.lua`.
- **Lightweight by Design**: Native file reads for system stats/battery/brightness, zero `Qt5Compat` dependency (custom icon-tint and rounded-mask shaders), lazy-loaded drawers and Settings tabs, adaptive animation pacing, and direct IPC commands for keybinds.
- **Automated Testing**: 106 pytest checks covering core subsystems, media seeking, OSD/theme parity, and live integration.

---

## Requirements

- **Hyprland** ≥ 0.49 (uses the `hyprland-toplevel-mapping-v1` protocol; tested on 0.56.x with modern Lua config parser)
- **QuickShell** ≥ 0.3.1 (Hyprland-enabled build)
- **Python** 3.10+ (with `python-pillow`, `python-dbus`, `python-gobject`, `python-requests`)
- **PipeWire** & **WirePlumber** (audio routing and volume control)

---

## Installation on Arch Linux

### Method 1: Automated Installer (Recommended)

QuickShell Top Notch includes an automated, idempotent installation script that resolves dependencies, registers fonts, bootstraps Matugen templates, sets up configuration links, and installs the CLI helper.

```bash
# 1. Clone into your config directory:
git clone https://github.com/YogeshKumar14/quickshell-notch.git ~/.config/quickshell
cd ~/.config/quickshell

# 2. Run the interactive installer:
./install.sh
```

Or run directly via one-liner:
```bash
bash <(curl -fsSL https://raw.githubusercontent.com/YogeshKumar14/quickshell-notch/main/install.sh)
```

#### Installer Flags & Options
| Flag | Description |
|------|-------------|
| `-y`, `--yes` | Non-interactive mode (auto-confirms package installation and setup) |
| `--dry-run` | Inspect actions without modifying files or system packages |
| `--hyprland` | Automatically append autostart and persistence imports to `hyprland.lua` |
| `--no-deps` | Skip dependency checks and package installation |
| `--no-fonts` | Skip Apple SF Pro / SF Mono font installation |
| `--link` | Symlink repository to `~/.config/quickshell` (default when cloned outside) |
| `--copy` | Copy repository files to `~/.config/quickshell` instead of symlinking |
| `--force` | Bypass OS verification checks |
| `--no-launch` | Skip automatic QuickShell launch in active Hyprland session |
| `-h`, `--help` | Display full help and options |

---

### Method 2: Arch Linux PKGBUILD / AUR

A standard Arch Linux compliant [`PKGBUILD`](PKGBUILD) adhering to `v2.10.0` release packaging standards is included in the repository root and [`packaging/`](packaging/) directory.

#### Using an AUR Helper (e.g. `paru` or `yay`):
```bash
# Release package:
paru -S quickshell-notch
# or:
yay -S quickshell-notch

# Or latest development branch:
paru -S quickshell-notch-git
# or:
yay -S quickshell-notch-git
```

#### Manual Build with `makepkg`:
```bash
git clone https://github.com/YogeshKumar14/quickshell-notch.git
cd quickshell-notch
makepkg -si

# Initialize user configuration and templates:
quickshell-notch init
```

---

### Method 3: Manual Installation & Dependency Reference

If you prefer to install dependencies and configure everything manually from source:

#### Step 1: Clone Repository & Setup CLI Utility
```bash
# Clone repository directly to user configuration directory:
git clone https://github.com/YogeshKumar14/quickshell-notch.git ~/.config/quickshell
cd ~/.config/quickshell

# Symlink unified CLI utility into your PATH:
mkdir -p ~/.local/bin
ln -sf ~/.config/quickshell/bin/quickshell-notch ~/.local/bin/quickshell-notch

# Initialize required runtime and thumbnail cache directories:
mkdir -p ~/.cache/quickshell/thumbs ~/.cache/wal ~/.config/hypr
```

#### Step 2: Install Package Dependencies

##### Official Repositories (Arch `[extra]`):
```bash
sudo pacman -S --needed \
  hyprland \
  pipewire \
  pipewire-pulse \
  wireplumber \
  cava \
  playerctl \
  socat \
  grim \
  ffmpeg \
  libnotify \
  brightnessctl \
  networkmanager \
  bluez \
  bluez-utils \
  swaync \
  python \
  python-pillow \
  python-dbus \
  python-gobject \
  python-requests \
  qt6-svg \
  fontconfig \
  ttf-jetbrains-mono-nerd
```

##### AUR Packages (via `paru` or `yay`):
```bash
paru -S --needed quickshell matugen awww
# or:
yay -S --needed quickshell matugen awww
```
*(Note: on distributions where `quickshell`, `matugen`, or `awww` are packaged in official repos, `pacman -S` may be used directly).*

##### Dependency Breakdown
| Package | Why it's needed |
|---------|-----------------|
| `quickshell` | QML runtime and desktop shell engine |
| `hyprland` | Wayland window manager; notch integrates with Hyprland IPC and layer-shell |
| `matugen` | Material You (CAM16) dynamic accent color generator |
| `awww` | High-performance Wayland wallpaper daemon |
| `cava` | Audio visualizer stream backend |
| `pipewire` + `wireplumber` | Audio routing drawer and volume/mic control |
| `playerctl` + `python-dbus` | MPRIS media controller, track duration, and seeking engine |
| `python-pillow` | Parallel wallpaper thumbnail generation |
| `python-gobject` | D-Bus and GLib event loops for media backends |
| `python-requests` | Vector icon asset download helper |
| `networkmanager` + `bluez-utils` | `nmcli` / `bluetoothctl` network and Bluetooth drawers |
| `swaync` | Notification backend helper (QuickShell hosts notification server directly) |
| `qt6-svg` | Vector SVG icon rendering |
| `qt6-shadertools` *(optional)* | Provides `qsb` to recompile `shaders/notch_aurora.frag` if customized (precompiled `.qsb` is included) |
| SF Pro & SF Mono Fonts | macOS system typography (automatically registered by `install.sh`) |

#### Step 3: Fonts Setup
```bash
bash ~/.config/quickshell/scripts/core/download_macos_fonts.sh
```

#### Step 4: Matugen Accent Colors Setup
The notch uses Matugen (with Wallust compatibility) to generate colors dynamically from your wallpaper. Bootstrapping templates:
```bash
mkdir -p ~/.config/matugen
cp -r ~/.config/quickshell/templates/matugen/* ~/.config/matugen/
```
Generate your initial palette:
```bash
matugen image ~/Pictures/wallpapers/your-wallpaper.jpg -m dark --source-color-index 0
```
*(The notch falls back to system blue `#0A84FF` if no palette is found).*

---

### Integrate with Hyprland

Add the autostart and persistence entries to `~/.config/hypr/hyprland.lua`:

```lua
hl.on("hyprland.start", function()
    hl.exec_cmd(os.getenv("HOME") .. "/.config/quickshell/scripts/core/launch_quickshell.sh")
end)

-- Include Top Notch Bar permanent runtime settings overrides
pcall(dofile, os.getenv("HOME") .. "/.config/hypr/quickshell_hypr.lua")
```


The launcher script ([`launch_quickshell.sh`](scripts/core/launch_quickshell.sh)) terminates any stale `quickshell`, `cava`, visualizer, and `swaync` processes before starting QuickShell against `shell.qml`. Use the same script whenever you want a clean restart.

---

### First Run & Management

Use the `quickshell-notch` CLI helper (installed in `~/.local/bin` or `/usr/bin`):

```bash
# Daemon Lifecycle
quickshell-notch launch        # Launch or cleanly restart the daemon
quickshell-notch status        # Check daemon status, PID, and socket connectivity
quickshell-notch stop          # Stop the daemon and background helpers
quickshell-notch restart       # Clean restart

# Direct Notch Navigation
quickshell-notch toggle        # Toggle expand/collapse
quickshell-notch close         # Collapse notch
quickshell-notch nook          # Toggle Media Controller tab (Tab 0)
quickshell-notch apps          # Toggle App Launcher tab (Tab 1)
quickshell-notch walls         # Toggle Wallpaper Selector tab (Tab 2)
quickshell-notch stats         # Toggle Hardware Stats tab (Tab 3)
quickshell-notch tab 0         # Switch directly to tab index (0..3)

# Drawers & Overlays
quickshell-notch audio         # Toggle Audio routing drawer
quickshell-notch notifs        # Toggle Notification drawer
quickshell-notch notifs:clear  # Clear notifications with staggered animation
quickshell-notch wifi          # Toggle Wi-Fi drawer
quickshell-notch bluetooth     # Toggle Bluetooth drawer
quickshell-notch power         # Toggle Power drawer
quickshell-notch lock          # Lock session with native Wayland lock screen
quickshell-notch settings      # Open Notch Settings window
quickshell-notch settings 2    # Open Settings window directly to tab index (0..4, e.g. Aurora)
quickshell-notch reload_settings # Reload preferences from disk without restarting daemon

# Hardware OSD
quickshell-notch osd volume up           # Step volume up (+5%) and show OSD
quickshell-notch osd volume down         # Step volume down (-5%) and show OSD
quickshell-notch osd brightness up       # Step brightness up (+5%) and show OSD
quickshell-notch osd brightness down     # Step brightness down (-5%) and show OSD
quickshell-notch osd vol 75              # Set/display volume level (0..150)
quickshell-notch osd bri 80              # Set/display brightness level (0..100)

# Codebase Validation & Automated Testing
quickshell-notch validate      # Run QML, Python, and Bash validation pipeline
quickshell-notch test          # Run comprehensive feature verification suite
```

Runtime logs live at `/run/user/$UID/quickshell/by-id/*/log.qslog` — check there if something looks broken.

---

### Hyprland Keybinds

Control the notch dynamically using `quickshell-notch` or direct IPC commands. Add these bindings to `~/.config/hypr/lua/keybinds.lua` (or `hyprland.lua`):

```lua
-- Toggle expand/collapse
hl.bind("SUPER + N", hl.dsp.exec_cmd("quickshell-notch toggle"))

-- Direct tab switches
hl.bind("SUPER + M", hl.dsp.exec_cmd("quickshell-notch nook"))
hl.bind("SUPER + SPACE", hl.dsp.exec_cmd("quickshell-notch apps"))
hl.bind("SUPER + W", hl.dsp.exec_cmd("quickshell-notch walls"))
hl.bind("SUPER + S", hl.dsp.exec_cmd("quickshell-notch stats"))

-- Lock screen
hl.bind("SUPER + L", hl.dsp.exec_cmd("quickshell-notch lock"))

-- Overlay drawers
hl.bind("SUPER + A", hl.dsp.exec_cmd("quickshell-notch audio"))
hl.bind("SUPER + comma", hl.dsp.exec_cmd("quickshell-notch notifs"))

-- Multi-instance file manager (bypasses single-instance focus stealing)
hl.bind("SUPER + E", hl.dsp.exec_cmd("nautilus --new-window"))

-- Hardware OSD controls
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("quickshell-notch osd volume up"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("quickshell-notch osd volume down"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("quickshell-notch osd brightness up"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("quickshell-notch osd brightness down"), { locked = true, repeating = true })
```

---

## Uninstallation

To cleanly remove QuickShell Top Notch, installed font assets, and runtime caches:

```bash
# Clean uninstall (preserves your custom notch_settings.json):
./uninstall.sh

# Complete purge (removes configs, settings, and Hyprland persistence):
./uninstall.sh --purge
```

Or if installed via pacman / AUR:
```bash
sudo pacman -R quickshell-notch
```

---

## Dynamic Settings Persistence

The notch writes user configuration overrides dynamically to:

- `~/.config/hypr/quickshell_hypr.lua`

This file is written atomically with native `rgba(...)` byte order and is evaluated via `pcall(dofile, ...)` inside your root `hyprland.lua` so options like border sizes, rounding, shadows, and gaps persist across restarts with zero configuration drift.

> On Hyprland builds with the non-legacy (Lua) config parser, `hyprctl keyword` silently no-ops. All live-apply paths detect this and fall back to `hyprctl eval` + `hl.config(...)` merging automatically.

---

## IPC Socket Reference

Socket path: `/tmp/quickshell-notch.sock` — send commands directly via `quickshell-notch ipc <cmd>` or [`scripts/notch/notch_ipc.py`](scripts/notch/notch_ipc.py):

| Command | Action |
|---------|--------|
| `toggle` | Expand or collapse notch |
| `close` | Collapse expanded notch |
| `nook` | Toggle Media Controller tab (Tab 0) |
| `apps` / `tray` | Toggle App Launcher tab (Tab 1; `tray` is an alias) |
| `walls` | Toggle Wallpaper Selector tab (Tab 2) |
| `stats` | Toggle Hardware Stats tab (Tab 3) |
| `tab:<0-3>` | Direct switch to tab index (0: Media, 1: Apps, 2: Wallpapers, 3: Stats) |
| `audio` | Toggle Audio Output & Input device routing drawer |
| `notifs` | Toggle Notification history drawer |
| `notifs:clear` | Clear active notifications with staggered 180ms card dismissal |
| `wifi` | Toggle Wi-Fi network selector drawer |
| `bluetooth` / `bt` | Toggle Bluetooth device drawer (`bt` is an alias) |
| `power` | Toggle Power actions overlay |
| `lock` | Lock the session using the native Wayland lock screen |
| `settings` | Toggle Notch Settings window |
| `settings:tab:<0-4>` | Open Settings window directly to tab index (0: Hyprland, 1: Notch, 2: Aurora, 3: Visualizer, 4: System & Apps) |
| `osd:vol:<0-150>` | Display Volume OSD with percentage (clamped 0..150) |
| `osd:bri:<0-100>` | Display Brightness OSD with percentage (clamped 0..100) |
| `reload_settings` | Reload notch preferences from disk without restarting daemon |

---

## Directory Structure

```
~/.config/quickshell/
├── shell.qml                      # Main entry point (LayerShell surface, IPC server, Notification server)
├── notch_settings.json            # Runtime notch preferences & user settings
├── install.sh                     # Idempotent Arch Linux installer
├── uninstall.sh                   # Clean removal and rollback script
├── PKGBUILD                       # Arch Linux packaging definition
├── bin/
│   └── quickshell-notch           # Unified CLI management and IPC utility
├── components/                    # Modular QML layouts and tabs
│   ├── TopNotch.qml               # Primary notch orchestrator & geometry state machine
│   ├── CompactPill.qml            # Collapsed notch: clock, workspace dots, CAVA visualizer
│   ├── BottomAmbientGlow.qml      # Full-width click-through cyberpunk bottom waveform visualizer
│   ├── LockScreen.qml             # Native Wayland lock manager (WlSessionLock + PAM + crossfade)
│   ├── LockScreenView.qml         # Lock UI: blurred wallpaper, morphing shapes, equalizer, power
│   ├── LockDigit.qml              # Stacked fat Fredoka HH/MM digit with squish-and-roll animation
│   ├── LoadingSpinner.qml         # Centered GPU-rotated circular loading spinner
│   ├── MediaController.qml        # Tab 0: MPRIS media controls, circular visualizer, sliders
│   ├── AppLauncher.qml            # Tab 1: App grid launcher with cached matching
│   ├── WallpaperSelector.qml      # Tab 2: Wallpaper grid selector & thumbnail cache
│   ├── HardwareStats.qml          # Tab 3: Native FileView CPU/RAM/Net sparklines & Disk ring
│   ├── StatusBar.qml              # Expanded header bar, segmented tab switcher, battery capsule
│   ├── OsdOverlay.qml             # Volume/brightness OSD popup with rotating icon impulse
│   ├── AudioMenu.qml              # Audio sink/source switcher and stream controls
│   ├── WifiMenu.qml               # Wi-Fi networks panel
│   ├── BluetoothMenu.qml          # Bluetooth devices panel
│   ├── PowerMenu.qml              # Power actions overlay
│   ├── NotificationHistory.qml    # Notification history drawer & D-Bus integration
│   ├── SettingsWindow.qml         # Apple Dark Glass 5-page sidebar with live Aurora preview
│   ├── CustomSlider.qml           # Clamped fluid slider (Easing.OutQuad, zero overshoot)
│   ├── CustomSwitch.qml           # Styled toggle switch
│   ├── M3Icon.qml                 # Apple macOS SF Symbols & glyph vector icon renderer
│   └── SparklineCanvas.qml        # CPU/RAM graph rendering
├── packaging/
│   ├── PKGBUILD                   # Arch Linux build script
│   ├── PKGBUILD-git               # Arch Linux development build script
│   ├── quickshell-notch.desktop   # XDG Desktop application entry
│   └── quickshell-notch.install   # Post-installation / upgrade pacman hook
├── templates/
│   └── matugen/
│       ├── config.toml            # Matugen configuration definition
│       └── templates/             # 11 Material You templates (Hyprland, CAVA, SwayNC, etc.)
├── shaders/                       # Native Qt6 GPU shaders (GLSL + precompiled .qsb)
│   ├── notch_aurora.frag          # Aurora blooms, hairline rim, comet & ear wedge
│   ├── notch_aurora.frag.qsb      # Precompiled Aurora shader bundle
│   ├── bottom_ambient_glow.frag   # Cyberpunk dual-neon bottom waveform & synth-grid
│   ├── bottom_ambient_glow.frag.qsb # Precompiled bottom waveform shader bundle
│   ├── icon_tint.frag             # Zero-FBO SVG icon color tint (replaces Qt5Compat)
│   ├── icon_tint.frag.qsb         # Precompiled icon tint shader bundle
│   ├── rounded_mask.frag          # Antialiased SDF rounded-rect mask (replaces Qt5Compat)
│   └── rounded_mask.frag.qsb      # Precompiled rounded mask shader bundle
├── tests/                         # Pytest automated unit, D-Bus, OSD & E2E verification suite
│   ├── test_unit_subsystems.py    # Unit & subsystem invariants (QML, apps, walls, settings, icons)
│   ├── test_mpris_seek.py         # D-Bus mock verification for MPRIS seek & duration engine
│   ├── test_osd_and_theme.py      # Runtime qmltestrunner, OSD rotation & theme parity tests
│   └── test_e2e.py                # 4-tier authentic end-to-end integration tests
├── scripts/
│   ├── core/
│   │   ├── launch_quickshell.sh   # Clean relaunch (kills strays first)
│   │   ├── validate_codebase.sh   # QML/Python/Bash validation pipeline
│   │   ├── sandbox.sh             # Non-disruptive test instance launcher
│   │   ├── e2e_test_suite.py      # Authentic live subsystem integration test harness
│   │   ├── atomic_write.py        # Crash-resilient atomic file write helper
│   │   ├── process_utils.py       # PR_SET_PDEATHSIG child process lifecycle safety
│   │   ├── osd.sh                 # Volume/brightness OSD helper
│   │   ├── download_macos_fonts.sh # Apple SF Pro & SF Mono font downloader
│   │   └── download_macos_icons.sh # Apple macOS SF Symbols SVGs downloader
│   ├── desktop/
│   │   ├── get_apps.py            # Desktop entry scanner with caching
│   │   ├── scan_wallpapers.py     # Parallel wallpaper thumbnail generator
│   │   ├── apply_wallpaper.sh     # awww-daemon wallpaper setter (also caches lock wallpaper)
│   │   ├── cache_lock_wallpaper.py # Pre-generates sharp & blurred JPEGs for instant lock screen
│   │   ├── get_wallust_colors.sh  # Reads accent color from wal cache
│   │   ├── get_device_levels.py   # CLI/test helper (TopNotch uses native FileView + wpctl)
│   │   └── manage_audio.py        # PipeWire / WirePlumber audio stream & device manager
│   ├── hyprland/
│   │   ├── apply_all_settings.py  # Pure Lua batch applier of notch + Hyprland settings
│   │   ├── apply_hypr_option.py   # hyprctl live-apply (Lua-aware fallback)
│   │   ├── persist_hypr_state.py  # Pure Lua Hyprland config generator (quickshell_hypr.lua)
│   │   ├── set_hypr_option.sh     # Shell wrapper for live apply
│   │   ├── get_hypr_options.py    # Reads active Hyprland options
│   │   └── hypr_keymap.py         # Hyprland option keys and type converters
│   ├── network/
│   │   ├── manage_wifi.py         # nmcli backend (scan/connect/status)
│   │   └── manage_bluetooth.py    # bluetoothctl backend
│   └── notch/
│       ├── notch_ipc.py           # IPC socket client (keybind commands)
│       ├── get_notch_settings.py  # Reads notch_settings.json (defaults live here)
│       ├── stream_audio_visualizer.py # CAVA child → JSON stream (pdeathsig)
│       ├── mpris_duration.py      # Multi-tier track duration resolver with caching
│       └── mpris_seek.py          # Atomic MPRIS seek engine with D-Bus / playerctl fallback
├── theme/
│   ├── Style.qml                  # Apple Dark Glass tokens, fonts, radii, and spring physics
│   └── Icons.js                   # SF Symbols & glyph-to-SVG mapping library
└── assets/
    ├── icons/                     # Apple macOS SF Symbols SVGs
    ├── fonts/                     # SF Pro, SF Mono & bundled Fredoka lock clock font
    └── *.png / notch_demo.mp4     # README showcase media
```

---

## Development & Testing

### Codebase Validation Pipeline

Before committing or reloading, run the static validation pipeline:

```bash
quickshell-notch validate
# or:
~/.config/quickshell/scripts/core/validate_codebase.sh
```

This verifies QML syntax (`qmllint`), Python backend compilation (`py_compile`), and Bash script syntax (`bash -n`). A non-zero exit means do **not** reload or commit.

### Automated Test Suites

#### 1. Pytest Verification Suite
Run the full unit, D-Bus MPRIS mock, network backend, and subsystem integration suite:

```bash
quickshell-notch test
# or:
pytest tests/ -v
```

#### 2. Standalone Live E2E Runner
Run only the live subsystem integration harness directly against PipeWire, D-Bus, CAVA, Hyprland, and IPC socket:

```bash
python3 ~/.config/quickshell/scripts/core/e2e_test_suite.py
```

### Sandbox Mode

For non-disruptive UI development:

```bash
QUICKSHELL_SANDBOX=1 quickshell -n -p ~/.config/quickshell/shell.qml
# or:
bash ~/.config/quickshell/scripts/core/sandbox.sh
```

Scripts detect `QUICKSHELL_SANDBOX=1` and skip all Hyprland side-effects (no settings writes, no wallpaper changes, IPC socket disabled).

---

## Troubleshooting

| Symptom | Likely cause / fix |
|---------|--------------------|
| Notch doesn't appear | The launcher must run **inside** a Hyprland session (`HYPRLAND_INSTANCE_SIGNATURE` set). Check `/run/user/$UID/quickshell/by-id/*/log.qslog` for runtime errors. |
| Accent colors default blue | Matugen or Wallust haven't generated colors: run `matugen image <wallpaper>` or verify `~/.config/matugen/templates` exists. |
| Notifications don't pop up | Normal: QuickShell hosts the notification D-Bus interface directly; the launcher terminates `swaync` to prevent conflicts. Do not autostart `swaync` separately. |
| Audio device switching not updating | Verify PipeWire and WirePlumber are active: `systemctl --user status pipewire wireplumber`. |
| Wi-Fi / Bluetooth panels always empty | NetworkManager or Bluetooth services not active: `sudo systemctl enable --now NetworkManager bluetooth`. |
| Visualizer never animates | `cava` missing or PipeWire daemon not running (`pipewire`, `pipewire-pulse`, `wireplumber`). |
| Settings don't survive Hyprland restart | Persistence file must be imported in `hyprland.lua` (`pcall(dofile, os.getenv("HOME") .. "/.config/hypr/quickshell_hypr.lua")`). |
| Clipped or misaligned expanded notch | The expanded height is dynamic per tab; adjust `expanded_height` in Settings window → Notch tab (Tab 1). |

---

## License

This project is licensed under the MIT License — see the [LICENSE](LICENSE) file for details.

```
MIT License

Copyright (c) 2026 Yogesh Kumar

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```
