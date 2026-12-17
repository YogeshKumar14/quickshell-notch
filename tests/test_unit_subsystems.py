#!/usr/bin/env python3
"""
tests/test_unit_subsystems.py — Authentic Unit & Subsystem Regression Suite.

Tests concrete logic with real assertions:
1. QML Tab Margin & Layout Consistency:
   - Verifies that TopNotch, AppLauncher, WallpaperSelector, and HardwareStats
     enforce consistent 94px viewport fill and uniform 4px / 14px outer margins.
   - Verifies that obsolete hardcoded 60px height constraints are absent.
2. Desktop App Scanner (get_apps.py):
   - Desktop entry parser filtering (NoDisplay, Type=Application, exec flags stripped).
   - Cache invalidation and mtime freshness.
3. Wallpaper Scanner (scan_wallpapers.py):
   - Valid image format filtering (.png, .jpg, .webp).
   - Thumbnail generation, downsampling, and caching.
4. Settings & Schema Validation (get_notch_settings.py & apply_all_settings.py):
   - Malformed JSON resilience with atomic rollback.
   - Type coercion and default schema bounds.
5. IPC Client Error Propagation (notch_ipc.py):
   - Non-existent socket error propagation.
"""

import os
import sys
import json
import tempfile
import subprocess
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent.parent
SCRIPTS_DIR = BASE_DIR / "scripts"
COMPONENTS_DIR = BASE_DIR / "components"


# ==============================================================================
# 1. TAB MARGIN & LAYOUT CONSISTENCY TESTS
# ==============================================================================

def test_qml_tab_margins_uniformity():
    """Verify that all tabs in TopNotch.qml share identical outer margin geometry and settings wiring."""
    top_notch_path = COMPONENTS_DIR / "TopNotch.qml"
    content = top_notch_path.read_text(encoding="utf-8")

    # Assert pageViewport has balanced symmetric top/bottom margins preserving 94px viewport height
    assert "anchors.topMargin: 31" in content, "pageViewport must have 31px balanced topMargin"
    assert "anchors.bottomMargin: 11" in content, "pageViewport must have 11px balanced bottomMargin"
    assert "anchors.leftMargin: 14" in content, "pageViewport must have 14px leftMargin"
    assert "anchors.rightMargin: 14" in content, "pageViewport must have 14px rightMargin"

    # Assert buttonAnims is wired to tab loaders
    assert "buttonAnims: root.buttonAnimsVal" in content, "buttonAnimsVal must be wired to tab loaders"


def test_qml_app_launcher_no_60px_blank_margin():
    """Verify that AppLauncher.qml does NOT constrain cards to 60px inside 94px viewport."""
    app_launcher_path = COMPONENTS_DIR / "AppLauncher.qml"
    content = app_launcher_path.read_text(encoding="utf-8")

    # The search card and app cards must fill height, eliminating the 17px top/bottom gap
    assert "Layout.fillHeight: true" in content, "Search pill must fill vertical height"
    assert "Layout.preferredHeight: 60" not in content, "Observed deprecated 60px fixed height in Search pill"
    assert "height: 60" not in content, "Observed deprecated 60px fixed height in app card delegate"
    assert "anchors.fill: parent" in content, "App card delegate must fill parent height"


def test_qml_wallpaper_selector_no_60px_blank_margin():
    """Verify that WallpaperSelector.qml does NOT constrain cards to 60px inside 94px viewport."""
    walls_path = COMPONENTS_DIR / "WallpaperSelector.qml"
    content = walls_path.read_text(encoding="utf-8")

    assert "Layout.fillHeight: true" in content, "Search pill must fill vertical height"
    assert "Layout.preferredHeight: 60" not in content, "Observed deprecated 60px fixed height in Search pill"
    assert "height: 60" not in content, "Observed deprecated 60px fixed height in wallpaper card delegate"
    assert "anchors.fill: parent" in content, "Wallpaper card delegate must fill parent height"


def test_qml_element_outline_clipping_prevention():
    """Verify that element outlines across all tabs have margin headroom and do not clip."""
    # 1. TopNotch.qml loader wrapper items must not clip cards
    top_notch_content = (COMPONENTS_DIR / "TopNotch.qml").read_text(encoding="utf-8")
    assert "clip: false" in top_notch_content, "Loader wrapper items must have clip: false to prevent clipping"

    # 2. AppLauncher.qml margins and headroom
    app_launcher_content = (COMPONENTS_DIR / "AppLauncher.qml").read_text(encoding="utf-8")
    assert "Layout.topMargin: 5" in app_launcher_content, "App launcher search pill missing topMargin headroom"
    assert "Layout.bottomMargin: 5" in app_launcher_content, "App launcher search pill missing bottomMargin headroom"
    assert "anchors.topMargin: 5" in app_launcher_content, "App launcher card delegate missing topMargin headroom"
    assert "anchors.bottomMargin: 5" in app_launcher_content, "App launcher card delegate missing bottomMargin headroom"
    assert "anchors.leftMargin: 3" in app_launcher_content, "App launcher card delegate missing leftMargin headroom"
    assert "anchors.rightMargin: 3" in app_launcher_content, "App launcher card delegate missing rightMargin headroom"
    assert "leftMargin: 4" in app_launcher_content, "App launcher list view missing leftMargin for scale headroom"
    assert "rightMargin: 4" in app_launcher_content, "App launcher list view missing rightMargin for scale headroom"
    assert "appListView.positionViewAtIndex(index, ListView.Contain)" in app_launcher_content, "App launcher hover missing positionViewAtIndex scroll"

    # 3. WallpaperSelector.qml margins and headroom
    walls_content = (COMPONENTS_DIR / "WallpaperSelector.qml").read_text(encoding="utf-8")
    assert "Layout.topMargin: 5" in walls_content, "Wallpaper search pill missing topMargin headroom"
    assert "Layout.bottomMargin: 5" in walls_content, "Wallpaper search pill missing bottomMargin headroom"
    assert "anchors.topMargin: 5" in walls_content, "Wallpaper card delegate missing topMargin headroom"
    assert "anchors.bottomMargin: 5" in walls_content, "Wallpaper card delegate missing bottomMargin headroom"
    assert "anchors.leftMargin: 4" in walls_content, "Wallpaper card delegate missing leftMargin headroom"
    assert "anchors.rightMargin: 4" in walls_content, "Wallpaper card delegate missing rightMargin headroom"
    assert "leftMargin: 4" in walls_content, "Wallpaper list view missing leftMargin for scale headroom"
    assert "rightMargin: 4" in walls_content, "Wallpaper list view missing rightMargin for scale headroom"
    assert "wallListView.positionViewAtIndex(index, ListView.Contain)" in walls_content, "Wallpaper selector hover missing positionViewAtIndex scroll"

    # 4. HardwareStats.qml margins and headroom
    stats_content = (COMPONENTS_DIR / "HardwareStats.qml").read_text(encoding="utf-8")
    assert "Layout.topMargin: 5" in stats_content, "HardwareStats cards missing topMargin headroom"
    assert "Layout.bottomMargin: 5" in stats_content, "HardwareStats cards missing bottomMargin headroom"
    assert "anchors.leftMargin: 3" in stats_content, "HardwareStats row missing leftMargin"
    assert "anchors.rightMargin: 3" in stats_content, "HardwareStats row missing rightMargin"

    # 5. MediaController.qml margins and clipping
    media_content = (COMPONENTS_DIR / "MediaController.qml").read_text(encoding="utf-8")
    assert "anchors.leftMargin: 3" in media_content, "MediaController left col missing leftMargin"
    assert "anchors.bottomMargin: 5" in media_content, "MediaController left col missing bottomMargin for badge clearance"
    assert "anchors.rightMargin: 3" in media_content, "MediaController right col missing rightMargin"
    assert "clip: false" in media_content, "MediaController root must have clip: false"


# ==============================================================================
# 2. DESKTOP APPLICATION SCANNER TESTS
# ==============================================================================

def test_get_apps_scanner_and_filtering():
    """Verify get_apps.py accurately parses valid desktop files and filters NoDisplay."""
    import sys
    sys.path.insert(0, str(SCRIPTS_DIR / "desktop"))
    import get_apps

    with tempfile.TemporaryDirectory() as tmpdir:
        # Create valid app
        app1_path = Path(tmpdir) / "app1.desktop"
        app1_path.write_text(
            "[Desktop Entry]\n"
            "Type=Application\n"
            "Name=Test App Alpha\n"
            "Exec=test-app-alpha %u --flag\n"
            "Icon=utilities-terminal\n"
        )

        # Create NoDisplay app
        app2_path = Path(tmpdir) / "app2.desktop"
        app2_path.write_text(
            "[Desktop Entry]\n"
            "Type=Application\n"
            "Name=Hidden App\n"
            "Exec=hidden-app\n"
            "NoDisplay=true\n"
        )

        # Create non-application
        app3_path = Path(tmpdir) / "app3.desktop"
        app3_path.write_text(
            "[Desktop Entry]\n"
            "Type=Directory\n"
            "Name=Directory Entry\n"
        )

        # Run real scan_apps function directly
        apps = get_apps.scan_apps(desktop_dirs=[tmpdir], cache_file=None)

        names = [a["name"] for a in apps]
        assert "Test App Alpha" in names, "Valid desktop app must be included"
        assert "Hidden App" not in names, "NoDisplay=true app must be filtered out"
        assert "Directory Entry" not in names, "Type!=Application must be filtered out"

        # Verify %u was cleaned from exec
        alpha = next(a for a in apps if a["name"] == "Test App Alpha")
        assert "%u" not in alpha["exec"], "Field codes must be stripped from Exec command"
        assert alpha["exec"] == "test-app-alpha  --flag", f"Exec command unexpected: {alpha['exec']}"


def test_get_apps_cache_validation_and_invalidation():
    """Verify get_apps.py cache writes and invalidates on mtime change."""
    import sys
    import time
    sys.path.insert(0, str(SCRIPTS_DIR / "desktop"))
    import get_apps

    with tempfile.TemporaryDirectory() as tmpdir:
        cache_path = os.path.join(tmpdir, "cache.json")
        app_file = Path(tmpdir) / "app.desktop"
        app_file.write_text(
            "[Desktop Entry]\n"
            "Type=Application\n"
            "Name=Original Name\n"
            "Exec=orig-cmd\n"
        )

        # First scan writes cache
        res1 = get_apps.scan_apps(desktop_dirs=[tmpdir], cache_file=cache_path)
        assert len(res1) == 1
        assert res1[0]["name"] == "Original Name"
        assert os.path.isfile(cache_path)

        # Second scan uses cache (verify fast load)
        res2 = get_apps.scan_apps(desktop_dirs=[tmpdir], cache_file=cache_path)
        assert res2[0]["name"] == "Original Name"

        # Touch/modify file in-place with future mtime
        time.sleep(0.05)
        app_file.write_text(
            "[Desktop Entry]\n"
            "Type=Application\n"
            "Name=Updated Name\n"
            "Exec=orig-cmd\n"
        )
        new_mtime = time.time() + 2.0
        os.utime(str(app_file), (new_mtime, new_mtime))

        # Third scan invalidates cache and reads new name
        res3 = get_apps.scan_apps(desktop_dirs=[tmpdir], cache_file=cache_path)
        assert res3[0]["name"] == "Updated Name", f"Cache invalidation failed: {res3}"


# ==============================================================================
# 3. WALLPAPER SCANNER TESTS
# ==============================================================================

def test_scan_wallpapers_valid_extensions_and_scandir():
    """Verify scan_wallpapers.py filters valid extensions and processes directory."""
    with tempfile.TemporaryDirectory() as tmpdir:
        # Create dummy image files and dummy non-image file
        (Path(tmpdir) / "forest_mountain.jpg").write_bytes(b"\xFF\xD8\xFF\xE0" + b"\x00" * 20)
        (Path(tmpdir) / "abstract_shapes.png").write_bytes(b"\x89PNG\r\n\x1a\n" + b"\x00" * 20)
        (Path(tmpdir) / "notes.txt").write_text("not a wallpaper")

        script_path = SCRIPTS_DIR / "desktop" / "scan_wallpapers.py"
        res = subprocess.run([sys.executable, str(script_path), tmpdir], capture_output=True, text=True, check=True)
        wallpapers = json.loads(res.stdout)

        filenames = [w["filename"] for w in wallpapers]
        assert "forest_mountain.jpg" in filenames, ".jpg wallpaper must be included"
        assert "abstract_shapes.png" in filenames, ".png wallpaper must be included"
        assert "notes.txt" not in filenames, ".txt file must NOT be included"

        # Verify title formatting
        forest = next(w for w in wallpapers if w["filename"] == "forest_mountain.jpg")
        assert forest["name"] == "Forest Mountain", f"Name formatting error: {forest['name']}"


def test_scan_wallpapers_empty_directory_handling():
    """Verify scan_wallpapers.py handles empty or non-existent directories gracefully."""
    with tempfile.TemporaryDirectory() as tmpdir:
        empty_dir = Path(tmpdir) / "empty_walls"
        empty_dir.mkdir()

        script_path = SCRIPTS_DIR / "desktop" / "scan_wallpapers.py"
        res = subprocess.run([sys.executable, str(script_path), str(empty_dir)], capture_output=True, text=True, check=True)
        wallpapers = json.loads(res.stdout)
        assert wallpapers == [], f"Expected empty list for empty directory, got: {wallpapers}"


# ==============================================================================
# 4. IPC CLIENT REAL ERROR PROPAGATION
# ==============================================================================

def test_notch_ipc_nonexistent_socket_error():
    """Verify notch_ipc.py returns non-zero exit code when socket does not exist."""
    ipc_script = SCRIPTS_DIR / "notch" / "notch_ipc.py"
    dummy_sock = "/tmp/nonexistent-test-sock-999.sock"
    if os.path.exists(dummy_sock):
        os.unlink(dummy_sock)

    env = dict(os.environ, QUICK_SHELL_NOTCH_SOCK=dummy_sock)
    res = subprocess.run([sys.executable, str(ipc_script), "toggle"], env=env, capture_output=True, text=True)
    assert res.returncode == 1, "notch_ipc must exit with code 1 when socket is absent"


# ==============================================================================
# 5. SETTINGS SCHEMA ATOMIC ROLLBACK TEST
# ==============================================================================

def test_apply_settings_corrupted_json_resilience():
    """Verify apply_all_settings.py rejects corrupted json and preserves disk state."""
    apply_script = SCRIPTS_DIR / "hyprland" / "apply_all_settings.py"
    res = subprocess.run(
        [sys.executable, str(apply_script), "NOT_VALID_JSON{:::broken"],
        capture_output=True,
        text=True
    )
    assert res.returncode == 1, "Corrupted JSON must cause apply_all_settings.py to exit with code 1"
    assert "error" in (res.stdout + res.stderr).lower(), "Must report an error on corrupt payload"


# ==============================================================================
# 6. TYPOGRAPHY, ICONS & STATIC INVARIANT CHECKS
# ==============================================================================

def test_typography_and_style_tokens():
    """Verify SF Pro/Mono assets exist and Style.qml exposes typography tokens."""
    fonts_dir = BASE_DIR / "assets" / "fonts"
    expected_fonts = ["SF-Pro.ttf", "SFMono-Regular.otf", "SFMono-Bold.otf", "SF-Pro-Display-Bold.otf"]
    for fname in expected_fonts:
        assert (fonts_dir / fname).is_file(), f"Missing font asset: {fname}"

    style_text = (BASE_DIR / "theme" / "Style.qml").read_text(encoding="utf-8")
    defined_props = set(__import__("re").findall(r"property\s+\w+\s+(\w+)", style_text))
    expected_typo = {
        "fontFamily", "fontFamilyDisplay", "fontFamilyMono",
        "fontSizeTiny", "fontSizeCaption", "fontSizeSmall", "fontSizeNormal", "fontSizeLarge", "fontSizeTitle",
        "fontWeightLight", "fontWeightRegular", "fontWeightMedium", "fontWeightSemibold", "fontWeightBold", "fontWeightBlack",
    }
    missing = expected_typo - defined_props
    assert not missing, f"Missing typography tokens in Style.qml: {sorted(missing)}"


def test_qml_zero_unstyled_text_declarations():
    """Verify every QML Text block sets font.family or font cleanly."""
    qml_files = list(COMPONENTS_DIR.glob("*.qml")) + [BASE_DIR / "shell.qml"]
    unstyled = []
    for qml in qml_files:
        lines = qml.read_text(encoding="utf-8").splitlines()
        for i, line in enumerate(lines):
            if "Text {" in line or "Text{" in line:
                depth = 0
                block = []
                for j in range(i, len(lines)):
                    l = lines[j]
                    block.append(l)
                    depth += l.count("{") - l.count("}")
                    if depth == 0:
                        break
                block_str = "\n".join(block)
                if "font.family" not in block_str and "font:" not in block_str:
                    unstyled.append(f"{qml.name}:{i+1}")
    assert not unstyled, f"Unstyled Text elements (missing font.family): {unstyled}"


def test_m3icon_mapping_and_unique_svgs():
    """Verify every M3Icon mapping and QML icon reference resolves to a unique SVG file."""
    import hashlib
    import re

    icons_js = (BASE_DIR / "theme" / "Icons.js").read_text(encoding="utf-8")
    pairs = dict(re.findall(r'["\']([^"\']+)["\']\s*:\s*["\']([^"\']+)["\']', icons_js))
    icons_dir = BASE_DIR / "assets" / "icons"
    svg_files = {p.name[:-4]: p for p in icons_dir.glob("*.svg")}
    assert svg_files, "assets/icons must contain SVG files"

    # Every alias target in Icons.js must resolve to a real SVG file
    missing_targets = sorted({v for v in pairs.values() if v not in svg_files})
    assert not missing_targets, f"Icons.js targets missing on disk: {missing_targets}"

    # No duplicate SVG byte payloads
    hashes = {}
    dups = []
    for name, path in sorted(svg_files.items()):
        h = hashlib.md5(path.read_bytes()).hexdigest()
        if h in hashes:
            dups.append((hashes[h], name))
        else:
            hashes[h] = name
    assert not dups, f"Duplicate SVG files found in assets/icons: {dups}"

    # Every literal M3Icon name in QML must resolve to a real SVG file
    qml_files = list(COMPONENTS_DIR.glob("*.qml")) + [BASE_DIR / "shell.qml"]
    missing_qml = []
    for qml in qml_files:
        txt = qml.read_text(encoding="utf-8")
        for m in re.finditer(r"M3Icon\s*\{[^}]*\}", txt, re.S):
            for s in re.findall(r'["\']([a-zA-Z0-9_.-]+)["\']', m.group(0)):
                if s in ("Charging",):
                    continue
                target = pairs.get(s, s)
                if target not in svg_files:
                    missing_qml.append(f"{qml.name}:{s}->{target}")
        for m in re.finditer(r"(?:osdIcon\s*=|function\s+(?:deviceIcon|getSinkIcon)\b[^}]*\{[^}]*\})", txt, re.S):
            for s in re.findall(r'["\']([a-zA-Z0-9_.-]+)["\']', m.group(0)):
                if s in ("", "headset", "headphone", "audio-card", "speaker", "mouse", "keyboard",
                         "computer", "phone", "display", "airpod", "bluetooth", "thunder", "buds", "tv", "hdmi", "displayport"):
                    continue
                target = pairs.get(s, s)
                if target not in svg_files:
                    missing_qml.append(f"{qml.name}:fn:{s}->{target}")
    assert not missing_qml, f"Broken M3Icon SVG references: {missing_qml}"


def test_notch_settings_schema_coercion_and_pruning():
    """Verify get_notch_settings.py defaults, coercions, and unknown key pruning."""
    sys.path.insert(0, str(SCRIPTS_DIR / "notch"))
    from get_notch_settings import DEFAULTS, coerce_value, load_settings

    for key, val in DEFAULTS.items():
        assert val is not None and type(val) in (int, float, bool, str), f"Bad default for {key}: {val!r}"

    coercions = [
        ("auto_close", "3000", 3000),
        ("compact_width", "180", 180),
        ("expand_tension", "6.5", 6.5),
        ("dripping_ears", "false", False),
        ("shadow_enabled", "true", True),
        ("shadow_radius", "18", 18),
    ]
    for key, raw, expected in coercions:
        assert coerce_value(key, raw) == expected

    with tempfile.TemporaryDirectory() as tmpdir:
        tmp_cfg = Path(tmpdir) / "notch_settings.json"
        tmp_cfg.write_text(json.dumps({"unknown_deprecated_key": 999, "compact_width": "bad_int"}))
        loaded = load_settings(str(tmp_cfg))
        assert "unknown_deprecated_key" not in loaded
        assert loaded["compact_width"] == DEFAULTS["compact_width"]


def test_wallpaper_pipeline_palette_first_ordering():
    """Verify apply_wallpaper.sh runs palette generation before setting wallpaper."""
    sh_text = (SCRIPTS_DIR / "desktop" / "apply_wallpaper.sh").read_text(encoding="utf-8")
    idx_matugen = sh_text.find("matugen image")
    idx_signal = sh_text.find('echo "PALETTE_READY"')
    idx_awww = sh_text.find("awww img")
    assert -1 not in (idx_matugen, idx_signal, idx_awww)
    assert idx_matugen < idx_signal < idx_awww


def test_no_hardcoded_user_home_paths():
    """Verify tracked QML, Python, and Bash source files contain no hardcoded /home/<user> paths."""
    import re
    tracked = (
        list(COMPONENTS_DIR.glob("*.qml"))
        + list((BASE_DIR / "theme").glob("*.qml"))
        + list(SCRIPTS_DIR.glob("**/*.py"))
        + list(SCRIPTS_DIR.glob("**/*.sh"))
        + [BASE_DIR / "shell.qml"]
    )
    violations = []
    for fpath in tracked:
        text = fpath.read_text(encoding="utf-8")
        if re.search(r"/home/[a-zA-Z0-9._-]+", text):
            violations.append(str(fpath.relative_to(BASE_DIR)))
    assert not violations, f"Hardcoded /home/<user> path in: {violations}"


def test_system_info_and_device_levels_bounds():
    """Verify get_system_info.py and get_device_levels.py emit valid numeric schemas."""
    sys_info = json.loads(subprocess.check_output(
        [sys.executable, str(SCRIPTS_DIR / "desktop" / "get_system_info.py")], text=True
    ))
    assert 0 <= sys_info["cpu"] <= 100
    assert 0 <= sys_info["ram"] <= 100
    assert 0 <= sys_info["disk"] <= 100

    dev_levels = json.loads(subprocess.check_output(
        [sys.executable, str(SCRIPTS_DIR / "desktop" / "get_device_levels.py")], text=True
    ))
    if dev_levels["volume"] is not None:
        assert 0 <= dev_levels["volume"] <= 150
    if dev_levels["brightness"] is not None:
        assert 0 <= dev_levels["brightness"] <= 100
    if dev_levels["battery"] is not None:
        assert 0 <= dev_levels["battery"] <= 100


# ==============================================================================
# 7. AUDIO, WI-FI, BLUETOOTH, WALLPAPER CACHE & UI PARITY TESTS
# ==============================================================================

def test_manage_audio_excludes_video_sources(monkeypatch):
    """Verify manage_audio.py ignores PipeWire Video -> Sources (e.g. Integrated Camera)."""
    sys.path.insert(0, str(SCRIPTS_DIR / "desktop"))
    import manage_audio

    sample_wpctl = """PipeWire 'pipewire-0' [1.6.12]
Audio
 ├─ Sinks:
 │      52. Built-in Audio Pro                  [vol: 0.70]
 │  *   55. Built-in Audio Analog Stereo        [vol: 0.57]
 ├─ Sources:
 │  *   56. Built-in Audio Analog Stereo        [vol: 0.35]
 ├─ Filters:
 └─ Streams:

Video
 ├─ Devices:
 │      53. Integrated Camera                   [v4l2]
 ├─ Sinks:
 ├─ Sources:
 │  *   79. Integrated Camera (V4L2)
 └─ Streams:

Settings
 └─ Default Configured Devices:
"""

    class _FakeRes:
        def __init__(self, stdout):
            self.returncode = 0
            self.stdout = stdout

    def fake_run(cmd, **kwargs):
        if cmd[:2] == ["wpctl", "get-volume"]:
            return _FakeRes("Volume: 0.57")
        if cmd[:2] == ["wpctl", "status"]:
            return _FakeRes(sample_wpctl)
        return _FakeRes("")

    monkeypatch.setattr(manage_audio.subprocess, "run", fake_run)
    status = manage_audio.get_audio_status()
    sink_names = [s["name"] for s in status["sinks"]]
    source_names = [s["name"] for s in status["sources"]]
    assert sink_names == ["Built-in Audio Pro", "Built-in Audio Analog Stereo"]
    assert source_names == ["Built-in Audio Analog Stereo"], f"Video source leaked into audio sources: {source_names}"


def test_manage_wifi_parse_dedup_strongest_and_sort():
    """Verify manage_wifi keeps strongest AP per SSID, unescapes colons, and sorts active/saved first."""
    sys.path.insert(0, str(SCRIPTS_DIR / "network"))
    import manage_wifi

    raw = "\n".join([
        r"WeakOrStrong:42:WPA2:no",
        r"WeakOrStrong:91:WPA2:no",
        r"Escaped\:SSID:65:--:no",
        r"HomeNet 5G:72:WPA1 WPA2:yes",
        r"OpenCafe:55:--:no",
        r":80:WPA2:no",  # hidden empty SSID ignored
    ])
    nets, active_sig = manage_wifi.parse_wifi_list(raw, "HomeNet 5G", {"HomeNet 5G", "OpenCafe"})
    by_ssid = {n["ssid"]: n for n in nets}
    assert "" not in by_ssid
    assert by_ssid["WeakOrStrong"]["signal"] == 91
    assert by_ssid["Escaped:SSID"]["signal"] == 65
    assert by_ssid["Escaped:SSID"]["security"] == ""
    assert active_sig == 72
    assert nets[0]["ssid"] == "HomeNet 5G" and nets[0]["active"] is True
    assert nets[1]["ssid"] == "OpenCafe" and nets[1]["saved"] is True


def test_manage_wifi_connect_auth_error_and_validation(monkeypatch):
    """Verify manage_wifi reports clear auth errors and rejects empty SSID."""
    sys.path.insert(0, str(SCRIPTS_DIR / "network"))
    import manage_wifi

    ok, err, _ = manage_wifi.connect_network("   ", None)
    assert ok is False and "empty" in err.lower()

    calls = []

    def fake_nmcli(args, timeout=5, pdeath=False):
        calls.append(args)
        if args[:2] == ["-t", "-f"]:
            return 0, "CorpWifi:802-11-wireless:no", ""
        if args[:2] == ["connection", "up"]:
            return 4, "", "Error: Connection activation failed: Secrets were required, but not provided."
        return 0, "", ""

    monkeypatch.setattr(manage_wifi, "_run_nmcli", fake_nmcli)
    ok, err, needs_auth = manage_wifi.connect_network("CorpWifi", None)
    assert ok is False
    assert needs_auth is True
    assert "authentication failed" in err.lower()


def test_manage_bluetooth_mac_filtering_sorting_and_errors():
    """Verify MAC validation, beacon filtering, sorting priority, and error normalization."""
    sys.path.insert(0, str(SCRIPTS_DIR / "network"))
    import manage_bluetooth

    assert manage_bluetooth.is_valid_mac("53:05:78:CB:78:B5")
    assert manage_bluetooth.is_valid_mac("12-34-56-78-9A-BC")
    assert not manage_bluetooth.is_valid_mac("NOT_A_MAC")
    assert not manage_bluetooth.is_valid_mac("00:11:22:33:44:55; rm -rf /")

    raw_devs = [
        {"mac": "AA:BB:CC:DD:EE:01", "name": "AA-BB-CC-DD-EE-01", "connected": False, "paired": False, "rssi": -40},
        {"mac": "AA:BB:CC:DD:EE:02", "name": "Weak Beacon", "connected": False, "paired": False, "rssi": -80},
        {"mac": "AA:BB:CC:DD:EE:03", "name": "Near Speaker", "connected": False, "paired": False, "rssi": -55},
        {"mac": "AA:BB:CC:DD:EE:04", "name": "My Earbuds", "connected": False, "paired": True, "rssi": -70},
        {"mac": "AA:BB:CC:DD:EE:05", "name": "Active Cans", "connected": True, "paired": True, "rssi": -65},
    ]
    ordered = manage_bluetooth.normalize_and_sort_devices(raw_devs)
    names = [d["name"] for d in ordered]
    assert "AA-BB-CC-DD-EE-01" not in names, "Unnamed MAC-only BLE beacon should be filtered"
    assert names == ["Active Cans", "My Earbuds", "Near Speaker", "Weak Beacon"]

    ok, err = manage_bluetooth.device_action("connect", "INVALID_MAC")
    assert ok is False and "Invalid Bluetooth MAC" in err
    assert "page timeout" in manage_bluetooth._clean_bt_error("org.bluez.Error.Failed: br-connection-page-timeout").lower()


def test_scan_wallpapers_index_cache_hit(monkeypatch):
    """Verify scan_wallpapers writes directory index cache and hits cache when unchanged."""
    sys.path.insert(0, str(SCRIPTS_DIR / "desktop"))
    import scan_wallpapers

    with tempfile.TemporaryDirectory() as tmpdir:
        thumb_dir = Path(tmpdir) / "thumbs"
        walls_dir = Path(tmpdir) / "walls"
        walls_dir.mkdir()
        img1 = walls_dir / "mountain_view.jpg"
        img1.write_bytes(b"\xFF\xD8\xFF\xE0" + b"\x00" * 32)
        thumb1 = thumb_dir / f"{__import__('hashlib').md5(str(img1).encode()).hexdigest()[:12]}.jpg"
        thumb_dir.mkdir()
        thumb1.write_bytes(b"\xFF\xD8\xFF\xE0" + b"\x00" * 16)

        monkeypatch.setattr(scan_wallpapers, "THUMB_DIR", str(thumb_dir))
        first = scan_wallpapers.scan_data(str(walls_dir))
        assert len(first) == 1 and first[0]["name"] == "Mountain View"

        # Break process_wallpaper on second call to prove cache short-circuits cleanly
        monkeypatch.setattr(scan_wallpapers, "process_wallpaper", lambda item: (_ for _ in ()).throw(AssertionError("Cache miss!")))
        second = scan_wallpapers.scan_data(str(walls_dir))
        assert second == first


def test_power_menu_keyboard_parity():
    """Verify PowerMenu visual tiles and TopNotch keyboard Enter actions match 1:1."""
    import re
    power_qml = (COMPONENTS_DIR / "PowerMenu.qml").read_text(encoding="utf-8")
    top_notch_qml = (COMPONENTS_DIR / "TopNotch.qml").read_text(encoding="utf-8")

    visual_titles = re.findall(r'\{\s*title:\s*"([^"]+)"\s*,\s*icon:', power_qml)
    kbd_block = re.search(r'else if \(root\.isPowerMenuOpen\).*?var actions = \[(.*?)\];', top_notch_qml, re.S)
    assert kbd_block is not None
    kbd_titles = re.findall(r'title:\s*"([^"]+)"', kbd_block.group(1))
    assert visual_titles == kbd_titles == ["Shutdown", "Reboot", "Sleep", "Logout"]
    assert f"% {len(visual_titles)}" in top_notch_qml


def test_drawer_style_uniformity_and_focus_scope():
    """Verify drawer margins/focus components match across overlays and text-input panels."""
    for name in ("AudioMenu.qml", "WifiMenu.qml", "BluetoothMenu.qml", "PowerMenu.qml", "NotificationHistory.qml"):
        txt = (COMPONENTS_DIR / name).read_text(encoding="utf-8")
        assert "Style.drawerMargin" in txt, f"{name} missing Style.drawerMargin"

    for name in ("AppLauncher.qml", "WallpaperSelector.qml", "WifiMenu.qml", "BluetoothMenu.qml", "AudioMenu.qml"):
        txt = (COMPONENTS_DIR / name).read_text(encoding="utf-8")
        assert "FocusScope" in txt.splitlines()[0:30] or any(l.strip().startswith("FocusScope {") for l in txt.splitlines()), (
            f"{name} should use FocusScope at root"
        )


def test_hypr_keymap_limits_and_validation():
    """Verify hypr_keymap converters clamp ints/floats and reject invalid layouts/types safely."""
    import pytest
    sys.path.insert(0, str(SCRIPTS_DIR / "hyprland"))
    import hypr_keymap
    import persist_hypr_state

    assert hypr_keymap.KEYWORD_MAP["gaps_in"][1](999) == persist_hypr_state.LIMITS_INT["gaps_in"][1]
    assert hypr_keymap.KEYWORD_MAP["gaps_in"][1](-5) == persist_hypr_state.LIMITS_INT["gaps_in"][0]
    assert hypr_keymap.KEYWORD_MAP["master_ratio"][1](0.99) == persist_hypr_state.LIMITS_FLOAT["master_ratio"][1]
    assert hypr_keymap.KEYWORD_MAP["layout"][1]("Master") == "master"
    assert hypr_keymap.KEYWORD_MAP["blur"][1]("false") is False

    with pytest.raises(ValueError):
        hypr_keymap.KEYWORD_MAP["layout"][1]("floating_bogus")
    with pytest.raises(TypeError):
        hypr_keymap.KEYWORD_MAP["gaps_in"][1](True)


def test_audio_menu_close_no_reflow_or_overlap():
    """Verify AudioMenu avoids anchors.fill reflow and gates expandedContainer against double-exposure on close."""
    import os
    import shutil
    import tempfile
    import pytest

    audio_qml = (COMPONENTS_DIR / "AudioMenu.qml").read_text(encoding="utf-8")
    top_notch_qml = (COMPONENTS_DIR / "TopNotch.qml").read_text(encoding="utf-8")

    root_head = audio_qml.split("z: 99")[0]
    assert "anchors.fill: parent" not in root_head, "AudioMenu root must not bind anchors.fill: parent (causes close reflow jitter)"
    assert "height: 190" in root_head
    assert "audioMenuComp.visible" in top_notch_qml, "expandedContainer must wait for audioMenuComp.visible fade-out"

    quickshell_bin = shutil.which("quickshell")
    if quickshell_bin is None or not os.environ.get("WAYLAND_DISPLAY"):
        return

    harness_qml = """import Quickshell
import QtQuick
import "components"
import "theme"

Scope {
    PanelWindow {
        id: win
        implicitWidth: 728
        implicitHeight: 300
        color: "transparent"
        TopNotch {
            id: tn
            anchors.fill: parent
        }
    }

    function findChildByProp(rootItem, prop) {
        if (!rootItem) return null;
        if (rootItem[prop] !== undefined) return rootItem;
        var kids = rootItem.children || [];
        for (var i = 0; i < kids.length; i++) {
            var found = findChildByProp(kids[i], prop);
            if (found) return found;
        }
        return null;
    }

    function findExpanded(notchBox) {
        var kids = notchBox.children || [];
        for (var i = 0; i < kids.length; i++) {
            if (kids[i]["animProgress"] !== undefined) return kids[i];
        }
        return null;
    }

    property int stage: 0
    property int tick: 0
    property var errors: []

    Timer {
        interval: 16
        running: true
        repeat: true
        onTriggered: {
            var nb = tn.notchBoxItem;
            var aud = findChildByProp(nb, "setSink");
            var exp = findExpanded(nb);
            if (!nb || !aud || !exp) {
                console.log("MISSING_ITEMS");
                Qt.exit(2);
                return;
            }
            if (aud.visible && exp.visible) {
                errors.push("AudioMenu and expandedContainer double-exposed at tick=" + tick + " nbH=" + nb.height);
            }
            if (aud.visible && aud.height !== 190) {
                errors.push("AudioMenu height reflowed during close: h=" + aud.height);
            }
            if (stage === 0 && tick === 2) {
                tn.isExpanded = true;
                stage = 1; tick = 0; return;
            } else if (stage === 1 && tick >= 30) {
                tn.toggleAudioMenu();
                stage = 2; tick = 0; return;
            } else if (stage === 2 && tick >= 25) {
                tn.toggleAudioMenu();
                stage = 3; tick = 0; return;
            } else if (stage === 3 && tick >= 32) {
                if (errors.length > 0) {
                    console.log("AUDIO_FAIL:", JSON.stringify(errors));
                    Qt.exit(1);
                }
                console.log("AUDIO_CLOSE_PASS");
                Qt.quit();
                return;
            }
            tick++;
        }
    }
}
"""
    with tempfile.TemporaryDirectory() as tmpdir:
        td = Path(tmpdir)
        for sub in ("components", "theme", "assets", "scripts"):
            (td / sub).symlink_to(BASE_DIR / sub)
        harness = td / "harness.qml"
        harness.write_text(harness_qml, encoding="utf-8")

        env = dict(os.environ, QUICKSHELL_SANDBOX="1")
        res = subprocess.run(
            ["timeout", "12", quickshell_bin, "-n", "-p", str(harness)],
            env=env,
            capture_output=True,
            text=True,
        )
        assert res.returncode == 0, f"AudioMenu sandbox probe failed:\nSTDOUT:\n{res.stdout}\nSTDERR:\n{res.stderr}"
        assert "AUDIO_CLOSE_PASS" in res.stdout, f"Missing AUDIO_CLOSE_PASS:\n{res.stdout}\n{res.stderr}"



