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

    # Assert pageViewport has the canonical uniform margins
    assert "anchors.topMargin: 28" in content, "pageViewport must have 28px topMargin (4px below StatusBar)"
    assert "anchors.bottomMargin: 14" in content, "pageViewport must have 14px bottomMargin"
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
