# Changelog

All notable changes to QuickShell Top Notch are documented here.

Format follows [Keep a Changelog](https://keepachangelog.com/).

## [2.10.0] - 2026-12-24

### Added
- **Bouncy Native Wayland Lock Screen (`SUPER + L`)**:
  - Added `components/LockScreen.qml` (`WlSessionLock` + `PamContext { config: "hyprlock" }`), `components/LockScreenView.qml`, and `components/LockDigit.qml` with bundled variable font `assets/fonts/Fredoka.ttf` (`assets/fonts/Fredoka-OFL.txt`).
  - Features stacked fat duotone `HH`/`MM` digits with squish-and-roll tick animations and zero-FBO dual-offset glyph shadows, neutral-dimmed blurred wallpaper with auto-contrast minute color, morphing geometric password shapes (circle, squircle, diamond, tilted pill), independent 4-bar equalizer, Caps Lock warning chip, 2-click power capsule, and RAM-only `grim` live-window crossfade.
  - Added `scripts/desktop/cache_lock_wallpaper.py` (hooked into `scripts/desktop/apply_wallpaper.sh`) to pre-generate lightweight sharp and half-res blurred JPEGs in `~/.cache/quickshell/lockscreen/` (eliminating 8K PNG decode freezes).
  - Wired `lock` IPC command across `shell.qml`, `scripts/notch/notch_ipc.py`, `bin/quickshell-notch`, and instant **Lock** pill in `components/PowerMenu.qml`.
- **Native Zero-FBO Shaders (Purged `Qt5Compat.GraphicalEffects`)**: Added `shaders/icon_tint.frag` / `.qsb` and `shaders/rounded_mask.frag` / `.qsb`, replacing all `Qt5Compat.GraphicalEffects` usage across `M3Icon.qml`, `CompactPill.qml`, `MediaController.qml`, `WallpaperSelector.qml`, and `LockScreenView.qml`.

### Changed
- **Performance & Memory Optimization Pass**:
  - Lazy-loaded `PowerMenu`, `WifiMenu`, `BluetoothMenu`, `NotificationHistory`, `AudioMenu`, and `HardwareStats` via `Loader`s with unload timers in `components/TopNotch.qml`, and computed `notifCount` / `notifStackHeight` without keeping `NotificationHistory` mounted.
  - Lazy-loaded all 5 tabs in `components/SettingsWindow.qml` behind a single active-tab `Loader` (keeping Tab 2's GPU preview unloaded until opened), throttled Tab 2 preview from `60 FPS` `FrameAnimation` to a real-time `33ms` (`30 FPS`) `Timer`, deduplicated and deferred open-time disk sync, kept `settingsLoader` warm for `15s` in `shell.qml` (dropping cold-open CPU spike from `58.3%` to `35.0%` and Tab 0 idle overhead to `~1.3%`), and set `currentTab` before `isOpen` on `settings:tab:` IPC.
  - Tuned collapsed audio Aurora pacing to `30 Hz` (`cava` rate), skipped silent-frame `visualizerBars` churn, and replaced `CompactPill`'s 12 `SpringAnimation` bars with direct `30 Hz` organic inertia physics.
  - Removed obsolete `qt6-5compat` dependency from `PKGBUILD`, `packaging/PKGBUILD`, `packaging/PKGBUILD-git`, and `README.md`.

### Fixed
- **Bottom Waveform Lock/Unlock Suppression**: Added `suppressed` hold, `180ms` post-unlock reveal delay, explicit `NumberAnimation`, and a Quickshell `0.3.2` `secureStateChanged` unlock workaround (`_resetUnlockState()` + `_engageSessionLock()` guard fix) so `BottomAmbientGlow` smoothly fades out on lock, unmaps at `0%` GPU/CPU while locked, and reliably fades back in after unlock.
- **Squished Non-Square SVG Icons**: Sized `M3Icon.qml`'s `ShaderEffect` overlay to `img.paintedWidth × img.paintedHeight` centered on `img` so non-square icons (e.g. Settings, Power) preserve their exact aspect ratio.
- **Test Harness Updates**: Symlinked `shaders/` in temp sandboxes and updated assertions for native `ShaderEffect.u_color` and lazy-loaded `AudioMenu` in `tests/test_osd_and_theme.py` and `tests/test_unit_subsystems.py`.

## [2.9.0] - 2026-12-24

### Added
- **Cyberpunk Dual-Neon Bottom Waveform Visualizer**: Added full-width, click-through `components/BottomAmbientGlow.qml` (`WlrLayer.Bottom`, `mask: Region {}`) powered by `shaders/bottom_ambient_glow.frag` / `.qsb`, featuring complementary dual-neon liquid waves, CRT scanlines, scrolling perspective synth-grid, wallpaper-synced Aurora palette, `700ms` silence hold, and complete unmapping when silent.
- **Bottom Waveform Settings & 60 FPS Toggle**: Added `bottom_glow_enabled`, `bottom_glow_height`, `bottom_glow_opacity`, `bottom_glow_sensitivity`, and `bottom_glow_60fps` (default `false` for 30 FPS efficiency, `true` for 60 FPS smoothness) under Settings → Visualizer.

### Fixed
- **Bottom Waveform Contrast & Rendering Artifacts**: Added deep smoked-obsidian glass scrim backing, tight dark optical contrast cuff, chroma/luminance boost (`boostNeon()`), unconditional `fwidth(yB)` (eliminating the ghost dashed third line), and exact integer phase multipliers (eliminating periodic loop snap).
- **Compact Visualizer Pill Cutoff & Empty Spacing**: Added `CompactPill.idealVisualizerWidth` (via `TextMetrics`, clamped to `160px`) as the single source of truth for `TopNotch.dynamicVisNotchWidth`, replacing stretched `RowLayout` spacers with a tight symmetric `Row` so long titles never clip and never create dead space.

## [2.8.2] - 2026-12-24

### Added
- **Zero-Wobble Loading Spinner**: Added reusable `components/LoadingSpinner.qml` (FBO-cached mathematically centered circular guide track + tapered 12-step comet arc rotated on the GPU) synced to `Style.accent`.

### Fixed
- **Bluetooth Scan Header Overflow**: Fixed `components/BluetoothMenu.qml` where clicking **Scan** expanded the title (`"Bluetooth"` → `"Scanning Nearby..."`) and button (`"Scan"` → `"Scanning"`) past the `320px` drawer width, clipping the close button, switch, and list labels without animation. Kept the title fixed with `elide: Text.ElideRight` (also applied to `components/WifiMenu.qml`) and switched the **Scan** button to a fixed width with a pulsing `radiowaves` icon and accent tint.
- **Wobbling Loading Spinners**: Replaced all 8 optically asymmetric `restart_alt` spinning icons across `BluetoothMenu.qml`, `WifiMenu.qml`, and `AudioMenu.qml` with `LoadingSpinner`.

## [2.8.1] - 2026-12-24

### Fixed
- **Disconnected Bottom-Corner Rim Glow**: Fixed `shaders/notch_aurora.frag` (`notch_aurora.frag.qsb`) where the fast interior reject (`px < halfW - 3.5 && py < bodyH - 3.5`) discarded the middle of both rounded bottom corner arcs (`r × (1 − cos 45°)`), creating dark gaps disconnecting the rim glow and comet halo. Expanded the corner keep-zone to `rCorner + 3.5` so corners stay mathematically continuous at any radius.
- **Fluid Drawer Hover & Reveal Animations**:
  - Replaced snapping `visible: ... && containsMouse` toggles on Forget/Delete buttons in `components/BluetoothMenu.qml` and `components/WifiMenu.qml` with smooth animated `Layout.preferredWidth` (`0 ↔ 24px`), `opacity`, spring `scale`, and color transitions.
  - Added smooth expand/collapse height and opacity animations to error/status/connected banners, `Disconnect`, and `Clear All` (`components/NotificationHistory.qml`).
  - Added `add` / `remove` / spring `displaced` `ListView` transitions, animated active checkmarks in `components/AudioMenu.qml`, and spring hover/press + color transitions across `BluetoothMenu.qml`, `WifiMenu.qml`, `AudioMenu.qml`, `PowerMenu.qml`, and `NotificationHistory.qml`.
  - Softened drawer close opacity fade (`80ms → 150ms`) in Bluetooth and Wi-Fi drawers and removed outward `scale: 1.01` on `ListView` delegates to prevent border clipping.

## [2.8.0] - 2026-12-24

### Added
- **Wallpaper-Synced GPU Aurora & Perimeter Comet Shader**:
  - Added unified dual-pass SDF fragment shader (`shaders/notch_aurora.frag` → `shaders/notch_aurora.frag.qsb`) rendering soft elliptical Gaussian blooms, a hairline base rim, and a traveling audio/motion-reactive comet arc seamlessly across both the notch body and concave top ears.
  - Dynamically syncs a 3-stop palette (`dark` / `mid` / `bright`) from Wallust `Style.accent` with smooth `480ms` color transitions, ambient breathing in all notch states, and spatial physics (expand/collapse flow, tab sweeps, OSD focus glow, notification downward wave, and bass beat ripples).
- **Revamped Settings Window & Dedicated Aurora Tab (`settings:tab:2`)**:
  - Redesigned `components/SettingsWindow.qml` into a clean Apple Dark Glass sidebar control center (`860×680`) with monochrome/accent-tinted icons, rounded hairline surfaces (zero corner bleed), luminance-aware active pill text contrast, `Discard` / `Reset Page` / `Apply Changes` footer, and `Ctrl+S` / `Esc` shortcuts.
  - Added live interactive mini-notch Aurora preview (driven by the production shader) with **Pulse Beat** testing, 5 presets (`Subtle`, `Balanced`, `Vibrant`, `Rim Only`, `Off`), custom palette swatches + hex input, and 17 persisted `aurora_*` options in `scripts/notch/get_notch_settings.py` (legacy `shadow_*` keys retained for schema compatibility).
  - Exposed previously hidden persisted controls (`master_ratio`, `blur_size`, `expanded_height`, `auto_close`, `wallpaper_dir`) and widened `settings:tab:` IPC bounds to `0..4` in `shell.qml` and `bin/quickshell-notch`.

### Changed
- **Apple Dark Glass Theme & Clean Geometry**:
  - Updated `theme/Style.qml` to translucent white-alpha glass fills, hairline borders, and stepped white-alpha text hierarchy for crisp legibility over dynamic aurora blooms.
  - Removed all drop shadows (`DropShadow` graphical effect and analytical SDF shadow) and fixed the 1px vertical right-ear seam at fractional widths via `seamOverlap: 2` and `z: -1` on `InvertedEarCanvas`.
- **Native `FileView` Telemetry & Full Performance Pass**:
  - Replaced `get_system_info.py` polling with native in-process `Quickshell.Io.FileView` reads (`/proc/stat`, `/proc/meminfo`, `/proc/net/dev`, `waitForJob()`, `200ms` initial delta sample) and a rare `df -P /` check (on Stats open, refreshed every `60s`).
  - Migrated battery and backlight monitoring to auto-discovered portable `FileView` sysfs reads and parallel direct `wpctl` calls (zero Python telemetry forks at runtime).
  - Added two-gear Aurora pacing (`FrameAnimation` only during active/audio/60fps; lightweight `Timer` when calm), quantized uniform updates, integer `InvertedEarCanvas` repaint guarding, minute-aligned clock ticks, relaxed `devicePollTimer` (`8s` / `30s`), gated `visualizerFrame`, shader early-outs & algebraic falloff curves, `mipmap: root.size > 48` in `M3Icon.qml`, parallelized `get_device_levels.py`, and fast string framing in `stream_audio_visualizer.py`.
  - Measured idle active thread CPU sum reduced from `10.0%` to `4.0%` (**-60%**), RSS from `316.9 MB` to `300.2 MB`, and VSZ from `837.0 MB` to `732.0 MB`.

### Fixed
- **Settings Window Corner Bleed & Clutter**: Matched corner radii across sidebar, footer, and top ambient sheen with an overlay border, simplified the `Settings` title header, aligned icons to the monochrome theme, and removed the unused status card and filler subtitles.
- **CustomSlider Fill Overshoot**: Clamped fill width to track bounds with `clip: true` and replaced `SpringAnimation` with `NumberAnimation` (`Easing.OutQuad`, `150ms`) so 100% sliders never overshoot past card borders.

### Removed
- Deleted `scripts/desktop/get_system_info.py` and updated `tests/test_unit_subsystems.py`, `README.md`, and `ARCHITECTURE.md` (106/106 pytest tests passing).

## [2.7.1] - 2026-12-17

### Changed
- **Lighter Banana Yellow Theme Accent**: Updated `Style.warningYellow` and `Style.iosYellow` from `#FFD60A` to `#FFEE88` across `theme/Style.qml`, affecting the brightness OSD, low-battery indicators (`StatusBar.qml`, `BluetoothMenu.qml`), and pending state text (`SettingsWindow.qml`).
- **Audio Drawer Non-Overlapping Handoff**: Added `waitReveal` sequential reveal gating between `expandedContainer` and `AudioMenu` plus `isAudioMenuOpen` guards on `autoCloseTimer` and `grabsFocus` in `TopNotch.qml`.

### Fixed
- **OSD Speaker Icon Rotation & Color Lag**:
  - Split `components/OsdOverlay.qml` into isolated `volumeIconItem` (fixed `0°`) and `brightnessIconItem` (`_brightnessSpinAnim` recreated/destroyed per brightness session), wired explicit `osdType` propagation and `Behavior` visibility gating in `components/TopNotch.qml`, and disabled nested `ColorOverlay` FBO/color-animation lag (`animateColor: false`, `asynchronous: false`, `cached: false`) on OSD icons in `components/M3Icon.qml`.
  - Guarded >100% boost warning orange (`!root.isBrightnessOsd && root.animatedOsdValue > 100`) so rapid volume boost → brightness switches never flash orange on the brightness bar.
- **Audio Output & Input Close Jitter**: Replaced `anchors.fill: parent` in `components/AudioMenu.qml` with fixed `width: Style.notchWidthExpanded`, `height: 190` top-center geometry and `!audioMenuComp.visible` gating on `expandedContainer`, eliminating `ColumnLayout`/`ListView` compression jitter and double-exposure ghosting on open/close transitions.
- **Regression Coverage**: Added `tests/test_osd_and_theme.py` (8 runtime `qmltestrunner`, Wayland pixel-parity, and sandbox OSD/yellow tests) and `test_audio_menu_close_no_reflow_or_overlap` in `tests/test_unit_subsystems.py` (106 total pytest tests).

## [2.7.0] - 2026-12-02

### Added
- **Non-Blocking Wi-Fi & BlueZ Bluetooth Subsystems**:
  - Added fast `status`, cached `list` (`--rescan no`), and background `rescan` (`--rescan yes`) modes to `scripts/network/manage_wifi.py`, with strongest-BSSID deduplication per SSID, signal sorting, `disconnect`/`forget` actions, stale NetworkManager profile replacement, and inline `needs_auth` re-prompting in `components/WifiMenu.qml`.
  - Upgraded `scripts/network/manage_bluetooth.py` to query BlueZ over D-Bus (`ObjectManager.GetManagedObjects()`) for battery percentage, device icons, and RSSI alongside fast sysfs `/sys/class/rfkill` block detection (`bluetoothctl` fallback), and added active `scan`, `pair`, `connect`/`disconnect`, `remove`, per-MAC busy spinners, and device-type badges in `components/BluetoothMenu.qml`.
  - Wired `FocusScope` keyboard navigation and `Escape` handling across connectivity and audio drawers, plus the direct `power` IPC command in `bin/quickshell-notch` and `shell.qml`.
- **Shared Theme & Icon Libraries**: Extended `theme/Style.qml` with semantic surface/border/drawer tokens (`drawerMargin`, `drawerSpacing`, `drawerItemHeight`, `radiusTile`, `surfaceSubtle`, `surfaceElevated`, `surfaceTrack`, `borderStrong`, `overlayHover`) and extracted `.pragma library` `theme/Icons.js` lookup mappings out of `components/M3Icon.qml`.
- **GitHub Actions CI & Expanded Pytest Suite**: Added `.github/workflows/ci.yml` and consolidated 97 tests across `tests/test_unit_subsystems.py` (25 tests), `tests/test_mpris_seek.py` (13 D-Bus mock tests), and `tests/test_e2e.py` (59 live integration tests).

### Changed
- **QML Boilerplate Consolidation & Memory Lifecycle**:
  - Refactored `components/SettingsWindow.qml` (1,970 -> 714 lines) into reusable `SettingsCard`, `SliderRow`, `SwitchRow`, and `OptionPillsRow` components with visible scrollbar styling; factored `AudioColumnCard` in `components/AudioMenu.qml`, `StatSparkCard` in `components/HardwareStats.qml`, and `InvertedEarCanvas` in `components/TopNotch.qml`.
  - Unloaded lazy `SettingsWindow` instance (`settingsLoader.active = false` via `settingsUnloadTimer` on close), gated `FontLoader` on systems lacking local SF Pro fonts, removed duplicate media position polling, and gated `calendarTimer` to active Media tab visibility.
- **Backend & Validation Speedups**:
  - Added mtime-validated JSON directory indexing and lazy Pillow/executor imports in `scripts/desktop/scan_wallpapers.py`, fast `socat` IPC + `exec python3 -S` dispatch in `bin/quickshell-notch`, non-blocking `select.select` raw-fd I/O in `scripts/notch/stream_audio_visualizer.py`, and batched `qmllint`/`py_compile` checks across `validate_codebase.sh`.
- **Unified Tab Margins & Drawer Consistency**: Standardized `pageViewport` vertical margins (`topMargin: 31`, `bottomMargin: 11`) and 16px `StatusBar` horizontal padding, aligned `PowerMenu`, `AudioMenu`, `WifiMenu`, `BluetoothMenu`, and `NotificationHistory` headers/close buttons, and formatted notification timestamps cleanly via `Qt.formatTime`.

### Fixed
- **Audio Input Leak**: Tracked `[Audio]` vs `[Video]` blocks in `scripts/desktop/manage_audio.py` so V4L2 camera streams (`Integrated Camera`) no longer appear in audio input sources.
- **Brightness OSD Icon & Battery Clamping**: Mapped `"brightness_high"` to `"light_mode"` in `theme/Icons.js` and clamped `get_device_levels.py` brightness/battery percentages to `[0, 100]`.
- **PowerMenu Keyboard Parity**: Synchronized `Keys.onPressed` indexing (`% 4`) in `TopNotch.qml` with the 4 visual `PowerMenu` actions (`Shutdown`, `Reboot`, `Sleep`, `Logout`).
- **Tab Card Clipping & Settings Bindings**: Preserved scroll headroom across `AppLauncher`, `WallpaperSelector`, `MediaController`, and `HardwareStats`, fixed `active_border`/`inactive_border` lookup and `notchExpandedHeight` in `SettingsWindow.qml`, and marked `"Custom"` shadow preset pills read-only.

### Removed
- Deduplicated 92 byte-identical SVG assets in `assets/icons/` (182 -> 90 unique files) alongside obsolete `components/MacIcon.qml`, `scripts/core/download_m3_icons.sh`, `scripts/core/test_all_features.py`, `scripts/core/test_mpris_seek.py`, `BENCHMARKS_BASELINE.md`, `TEST_INFRA.md`, `TEST_READY.md`, and redundant legacy M1 test/tracking artifacts.

## [2.6.1] - 2026-10-11

### Added
- **Showcase Media & Interactive Demo Video**: Integrated full HTML5 interactive video demo (`assets/notch_demo.mp4`) and 7 side-by-side comparative layout cards (`assets/showcase1.png` - `assets/showcase7.png`) detailing active media playback, standby dashboard, app launcher, Matugen wallpaper selector, hardware stats, OSD overlays, and compact pill elevation.
- **Installer Script Hardening & Verification**: Added `--no-launch` and `--force` flags, non-interactive CI/sandbox capability, sanitized `--copy` staging (strictly excluding `.git`, `.agents`, and dev scratch files), recursive Hyprland autostart detection across `~/.config/hypr/`, recursive script executable permissions, and zero-mutation dry-run execution.

### Changed
- **Documentation & Installation Guide Currency**: Complete overhaul of `README.md` to release standards, including verified test badges (73 pytest, 59 e2e), audited 17-command IPC Socket reference table, pure Lua `hl.bind(...)` keybindings, and structured 4-step manual installation workflow.

## [2.6.0] - 2026-10-11

### Added
- **Multi-Window Hyprland Boundary Clamping & Option Protection**: Strict numeric bounds (`gaps_in` [0, 60], `gaps_out` [0, 100], `border_size` [0, 10], `rounding` [0, 50]) across `apply_hypr_option.py`, `persist_hypr_state.py`, and `set_hypr_option.sh`, preventing off-screen window collapse and layout disintegration when smart gaps (`w[tv1]`) deactivates.
- **Unified Boolean Coercion**: Implemented unified `to_bool()` parser across Python scripts and CLI handlers, eliminating divergent string parsing and preventing Python boolean-to-integer type coercion in option appliers.
- **Multi-Instance File Manager Keybind**: Added `--new-window` flag to Nautilus invocation in Hyprland keybindings (`SUPER + E`), overriding default GApplication single-instance focus activation to allow spawning multiple tiled file manager windows.
- **Authentic End-to-End & Adversarial Test Harness**: Engineered real test suites (`tests/test_adversarial_m1.py`, `tests/test_challenger_m1.py`, `tests/test_e2e.py`) interacting directly with live PipeWire `wpctl`, D-Bus notifications, CAVA audio visualizer streaming, socket IPC, and Hyprland compositor events (73/73 pytest tests, 59/59 e2e tests passing).
- **Dynamic Thumbnail Concurrency Scaling**: Automatically scales wallpaper thumbnail worker concurrency dynamically to host core capacity (`min(max(1, cpu_count() // 2), 4)`).

### Fixed
- **Compact Notch Concave Ear Visual Artifact**: Restored dynamic 1:1 `canvasSize: Qt.size(width, height)` alongside `onEffectiveEarSizeChanged` listeners in `TopNotch.qml`, eliminating the rectangular clipping block artifact on the right concave ear and restoring anti-aliased squircle curves.
- **Notification Popup Hover Shift**: Removed hover close/dismiss cross button in notification overlay cards, completely eliminating layout reflow and text jumping on cursor hover.
- **Desktop Ghost Glass Artifact on Wallpaper Change**: Removed persistent headless hidden Kitty background daemon (`--start-as=hidden`), preventing Hyprland blur manager from rendering ghost window silhouettes on wallpaper reload.
- **Triple Terminal Window Spawn**: Eliminated duplicate keybind registration and wrapper execution in Hyprland keybindings (`SUPER + Q`).
- **Resource Leaks & CPU Throttling**:
  - Gated Playerctl position polling and camera indicator animation to expanded state.
  - Eliminated activePlayer binding loops and CAVA visualizer zombie process leaks using process groups and `PR_SET_PDEATHSIG`.
  - Gated sparkline 2D canvas repaints to active expanded stats tab.
  - Resolved multi-line IPC socket drainage without premature disconnection.
  - Allowed volume boost up to 150% in OSD while strictly clamping progress bar track overflow.

## [2.5.0] - 2026-09-18

### Added
- **Configurable Ambient Drop Shadow Engine**: Hardware-accelerated multi-component drop shadow (`DropShadow` with unified `shadowProxy` combining solid notch container and dripping ear canvases) with full dynamic elevation controls and zero surface clipping (`shell.qml` surface margin expanded by +128px width, +64px height).
- **Elevation & Ambient Shadow Settings Card**: Added dedicated shadow configuration card to Tab 1 ("Notch Island") in Settings App with 5 presets (Subtle, Soft, Intense, Wallust Glow, Custom) and real-time sliders for blur radius, opacity, vertical offset, and spread.
- **Pure Lua Hyprland Architecture**: Completely dropped legacy `.conf` dual-writing (`quickshell_hypr.conf` purged); transitioned `persist_hypr_state.py`, `apply_all_settings.py`, `set_hypr_option.sh`, and `apply_wallpaper.sh` to pure Lua with modularized architecture (`~/.config/hypr/lua/`).

### Fixed
- **Visualizer Expansion Glitch & Layout Snapping**: Resolved split-second glitch during notch expansion when visualizer is active by decoupling `isVisualizerMode` from `!root.isExpanded`, stabilizing `dynamicVisNotchWidth` across macro-transitions, and harmonizing `compactPillComp` opacity transitions (`duration: root.isExpanded ? 0 : 80`) to completely eliminate text truncation, bar jumps, and header icon ghosting.
- **Symmetric Compact Album Art Margins**: Equalized small album cover thumbnail margins in `CompactPill.qml` (`compactArtMargin: 6px`) to ensure exact 6px symmetry on left, top, and bottom edges against the notch boundary.
- **Smooth Collapse Crossfade Continuity**: Tightened `expandedContainer` collapse threshold to $1.55 \times$ compact height (46.5px) and 60ms exit duration, eliminating faint lingering header glyphs during collapse.

### Removed
- **Legacy M3 Expressive UI Skill**: Cleaned up obsolete `m3-expressive-ui` skill and references per updated design practices and Apple HIG alignment.

## [2.4.0] - 2026-09-16

### Added
- **Unified Expanded Notch Body Scaling**: Re-anchored viewport container and removed disconnected column opacity gates, ensuring media controller, calendar, and header bar scale organically as an indivisible unified body with notch physical spring physics.
- **Synchronized Visualizer & Compact Pill Spring Dynamics**: Real-time spring scaling (`pillSpringScale`) and vertical bounce follow-through (`bounceCenterY`) across all compact pill states (audio visualizer spectrum, clock readout, and workspace indicators).
- **Seamless Visualizer Expansion Handshake**: Implemented `wasVisualizerActive` geometry tracking and 350ms settling timers, completely eliminating visualizer crushing, premature pill narrowing, and clock flashing during expansion.
- **Calibrated Tab Switching Bounce Physics**: Eliminated end-of-transition snapping by introducing sub-pixel thresholding (`springPageEpsilon: 0.0005`, $\approx 0.3\text{px}$) and tuned spring tension/damping ($4.5 / 0.30$), yielding an organic $+9.2\%$ overshoot rebound and smooth settling.
- **Jitter-Free Fluid Sliders**: Replaced underdamped oscillations with smooth `Easing.OutQuad` monotonic easing curves across OSD volume/brightness overlays, Settings window `CustomSlider`, and tab gliders, with strict boundary clamping preventing track overshoots.
- **Seamless Drawer Return & Collapse Continuity**: Delayed tab index resets until post-collapse idle, eliminating horizontal snapping while the notch container is shrinking.
- **Direct Tab Switching IPC**: Added `switchTab()` and direct socket commands `stats`, `tab:0`, `tab:1`, `tab:2`, `tab:3` allowing guaranteed direct navigation without toggling the notch closed.
- **Expanded 195-Test Comprehensive Verification Suite**: Verified all new IPC tab commands, spring dynamics, and layer isolation with 195/195 tests passing across all 15 modules.

## [2.3.0] - 2026-09-11

### Added
- **Automated Idempotent Arch Linux Installer (`install.sh`)**: Interactive and unattended installation script supporting all official and AUR dependencies, font installation, Matugen template bootstrapping, runtime path setup, and optional Hyprland autostart integration.
- **Dry-Run & Sandbox Safety Modes**: Supported `--dry-run` inspection and sandbox overrides for testing installations with zero risk to existing user files.
- **Arch Linux PKGBUILD & AUR Packaging**: Full Arch packaging definitions (`PKGBUILD`, `packaging/PKGBUILD-git`, `.install` hook, and `.desktop` entry) for seamless pacman and AUR manager integration.
- **Unified CLI Management Utility (`bin/quickshell-notch`)**: Comprehensive command-line interface installed to `~/.local/bin/quickshell-notch` supporting daemon lifecycle (`launch`, `kill`, `restart`, `status`), IPC navigation (`nook`, `apps`, `walls`, `notifs`), and hardware OSD volume/brightness stepping.
- **Clean Uninstaller Script (`uninstall.sh`)**: Complete rollback and removal script supporting standard uninstallation and `--purge` mode with font manifest tracking.
- **Installation Documentation**: Added comprehensive Arch Linux installation guides (installer script, AUR helpers, manual makepkg, and complete dependency breakdown) in `README.md`.

## [2.2.0] - 2026-09-11

### Added
- **Official Apple macOS SF Symbols Vector Icons**: Integrated official sharp Apple SF Symbols SVG icons (`components/M3Icon.qml` vector rendering) across the entire notch, header bar, media controls, drawers, and settings.
- **Apple SF Pro & SF Mono Typography Hierarchy**: Configured typography across all components to match authentic macOS system styling (`SF Pro Display`, `SF Pro Text`, and `SF Pro / JetBrains Mono`).
- **Matugen 4.2.0 High-Speed Zero-Cache Palette Pipeline**: Replaced Wallust with Matugen as primary color extractor with 11 custom Material You templates, eliminating multi-gigabyte cache bloat across large wallpaper collections while preserving palette-first atomic wallpaper switching.
- **Multi-Tier Robust MPRIS Track Duration & Scrubber Engine**: Implemented foolproof multi-tier song duration resolution (microsecond/second metadata detection, fallback D-Bus/playerctl CLI query, and persistent per-track duration caching) eliminating stuck scrubbers and `0:00` display glitches.
- **Robust Atomic MPRIS Rewind & Seeking Engine**: Dedicated seek backend script (`scripts/media/mpris_seek.py`) supporting relative `-10s` rewind, debounce accumulation, absolute position seeking, and graceful fallback for non-seekable streams.
- **Per-Frequency Multi-Band Organic Visualizer**: Complete redesign of visualizer bars with frequency-differentiated dynamics, per-bar physics, clean baseline anchoring, and live synchronization with Settings App styles (bars, wave, pulsar).
- **Notification Drawer IPC & Staggered Dismissal**: Added `notifs` and `notifs:clear` socket commands, with smooth 180ms staggered card dismissal animation and auto-collapse upon clearing.
- **Instant OSD Dismissal**: Added `dismissOsd()` ensuring volume and brightness OSD popups and timers immediately dismiss upon `close`, `toggle`, or tab switching commands with zero lingering artifacts.
- **Settings App Comprehensive Overhaul**: Modernized Settings App into 4 balanced card-grouped tabs with Wallust/Matugen accent gliding pills, real-time spring physics sliders, and stale option pruning.
- **Ultra-Strict Battery Saver Architecture**: Visualizer and CAVA streaming cleanly suspended when notch is collapsed, OSD is active, or workspace overlay is shown; throttled hardware stats polling when idle.
- **Expanded 186-Test Verification Suite**: Comprehensive verification covering MPRIS seeking, multi-tier duration resolution, notification IPC flooding, and SceneGraph squircle clipping.

## [2.1.0] - 2026-09-01

### Added
- **Dedicated 2-Column Audio Device Switcher**: Clean, dedicated sub-notch quick settings overlay (`components/AudioMenu.qml` & `scripts/desktop/manage_audio.py`) featuring 1-click Output Sink (Speakers, Bluetooth Headphones, DACs) and Input Source (Microphones, Cameras) routing via PipeWire `wpctl`, smart vector icon detection, active checkmark badging, spinning rescan control, and outside click-to-dismiss.
- **Normal Solid White Battery Capsule with Light Bright Yellow Charging Bolt**: Restored solid crisp white battery capsule outline, positive terminal cap, and fill bar (`opacity: 0.90`) across charging and uncharging states with an overlay borderless solid light bright yellow lightning bolt (`#FFE81F`).
- **OSD & Audio Drawer Mutual Exclusion**: Eliminated drawer overlap and clipping by automatically closing the audio menu when hardware volume/brightness OSDs trigger.
- **Microsecond/Second Scrubber Normalization & Realtime Polling**: Automatic unit detection across all media players with active 500ms `playerctl position` polling and direct click/drag seeking for 100% accurate timeline tracking.
- **Centered Camera Privacy Indicator**: Anchored hardware privacy dot to the exact mathematical center axis of the notch header.
- **Stabilized Visualizer Spectrum**: Integer subpixel coordinate rounding (`Math.round`) and critically damped spring easing eliminating whole-cluster vertical jitter.
- **Symmetric 12px Notch Padding**: Standardized symmetric margins across header bar, media dashboard, apps tray, and wallpapers grid.
- **Retina 2x Mipmapped Vector Icons**: Enabled 2x density, smooth filtering, and mipmapping in `components/M3Icon.qml` for crisp retina navigation glyphs.
- **Zero Card Clipping Geometry**: Inset App Launcher and Wallpaper Selector cards (60px height with 6px vertical headroom) preventing magic highlight borders and card edges from clipping against the viewport AABB scissor.
- **Zero-Delay OSD Pipeline**: Optimized `scripts/core/osd.sh` and spring dynamics for instantaneous volume and brightness feedback.
- **149-Test Comprehensive Verification Suite**: Added Module 14 testing PipeWire wpctl audio backend and drawer integrations with 100% pass rate.

## [2.0.0] - 2026-09-01

### Added
- **NotchNook Modern 3-Column Landscape Architecture**: Re-architected expanded notch with compact 106px height, 3-column media controller, 7-day live calendar timeline, and hardware stats dashboard.
- **Hardware-Accelerated OpacityMask Squircle Clipping**: True anti-aliased squircle corner clipping across album art, compact thumbnails, and 16:9 wallpaper preview cards eliminating SceneGraph AABB scissor corner bleed.
- **Visualizer DSP Signal Conditioning & Spring Damping**: Exponential Moving Average (EMA) low-pass filter and noise floor deadband in Python CAVA streamer, paired with spring-damped bar heights in QML.
- **Minimal Borderless Header Navigation**: Clean floating glyphs (`🏠`, `📥`, `⏱️`, `📈`) matching reference design with spring scale micro-interactions and smooth color transitions.
- **Continuous Realtime Scrubber Timestamps**: Sub-second MPRIS timeline position polling with live progress scrubber and `replay_10` circular rewind button.
- **OSD Morphing & Zero-Clipping Pipeline**: Dynamic notch morphing to $240\times 34\text{px}$ OSD pill with rotating Sun icon ($\pm 45^\circ$), clamped percentages ($0-100\%$), and automatic pre-expansion restoration.
- **Comprehensive 144-Test Aggressive Verification Harness**: Added Module 13 stress testing rapid IPC morphing bursts, Scrubber division-by-zero bounds, and `OpacityMask` declarations.

## [1.2.0] - 2026-08-26

### Added
- Modern Material 3 Expressive Dynamic Battery Capsule (19×10.5px) with animated fluid fill bar and embedded charging lightning bolt
- Apple iOS 4-tier Dark Mode Battery Palette (Charging Green `#30D158`, Normal White `#FFFFFF`, Low Power Yellow `#FFD60A`, Critical Red `#FF453A`) with crisp solid white percentage text
- Customizable Magic Highlight Animation settings in Settings App (Spring, Smooth, Linear, and Off modes)
- Magic Highlight Glide Tension (1.0–10.0) and Damping (0.10–0.80) slider controls in Settings App
- Grid Card Entrance Duration (60ms–300ms) slider control for Wallpaper Selector and App Launcher
- Spinning spring physics animation on Brightness OSD icon (+45° on increase, -45° on decrease)
- Comprehensive 80-test aggressive end-to-end test suite (`scripts/core/test_all_features.py`) covering QML syntax, backend schemas, Hyprland dual-write, IPC socket stress & fuzzing, D-Bus floods, and process lifecycle / leak auditing
- Full sandbox isolation (`tempfile.TemporaryDirectory`) for test harness to protect user config and live Hyprland settings

### Changed
- Scaled OSD icon size to 20px for balanced proportions

## [1.1.1] - 2026-08-26

### Fixed
- Restored dark solid surface colors (`itemBg`, `itemBgHover`, `itemBgActive`, `itemBorder`) in `Style.qml` to fix white popup rectangles across Notification, Power, Wi-Fi, and Bluetooth panels
- Fixed unassigned property warnings on Power menu confirmation button scale animation

### Changed
- Restored warm gold/yellow (`#EBCB8B` via `Style.warningYellow`) for Brightness OSD
- Restored dynamic volume level icons (`volume_off`, `volume_down`, `volume_up`) for Volume OSD

## [1.1.0] - 2026-08-26

### Added
- Standardized animation tokens and spring physics profiles in `Style.qml`
- Corner radius morphing on notch pill with `Easing.OutQuad` during menu transitions
- Coordinated scale and opacity entrance/exit animations for Settings window and OSD overlay
- Tab crossfade transitions in Settings window replacing abrupt switches
- Breathing scale pulse animation on Power menu confirmation countdown
- Spring-physics scale pop entrance for notification count badges
- Smooth delegate hover transitions in Wi-Fi and Bluetooth network lists
- Crossfade transitions for notification history empty states
- `add` and `displaced` transitions for App Launcher and Wallpaper Selector search grids
- Spring physics tracking on App Launcher and Wallpaper Selector highlight boxes
- Official Material Symbols `close.svg` and `error.svg` icon assets

### Changed
- Replaced all legacy NerdFont glyphs with native `M3Icon` components
- Centralized 80+ hardcoded hex colors across all components to `Style.*` properties
- Standardized all opacity and micro-interaction animations to use `Easing.OutQuad` curves
- Added startup layout guards to prevent component fly-in on initialization

## [1.0.0] - 2026-08-26

### Added
- Dynamic pill morphing with spring physics animations
- MPRIS media controller with album art and seek bar
- Wallpaper selector with parallel thumbnail generation
- Fast app launcher with icon resolution and caching
- Wi-Fi and Bluetooth interactive panels
- SwayNC notification history with expandable cards
- CAVA audio visualizer (bars, wave, pulsar modes)
- System stats dashboard (CPU, RAM, disk, network)
- iOS-style Hyprland settings window with live preview
- IPC socket for keybind integration
- Workspace overlay dots on compact pill
- Power menu with countdown confirmation
- OSD overlays for volume and brightness
- Wallust-driven dynamic accent theming

### Security
- Hardened atomic writes with secure tempfile
- Input sanitization on Wi-Fi SSID, Bluetooth MAC, Hyprland layout
- Isolated runtime files to XDG_RUNTIME_DIR
- Safe regex-based wallust color extraction (no shell eval)
- Setting key validation against DEFAULTS whitelist

### Performance
- Non-blocking CPU/RAM stats via /dev/shm state snapshots
- Direct sysfs reads for brightness and battery
- Cached thumbnail verification skip for wallpapers
- Guarded Canvas repaints behind visibility checks
- Static M3Icon lookup table (no per-render allocation)
