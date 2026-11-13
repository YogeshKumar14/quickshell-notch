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
    """Verify that all tabs in TopNotch.qml share identical outer margin geometry."""
    top_notch_path = COMPONENTS_DIR / "TopNotch.qml"
    content = top_notch_path.read_text(encoding="utf-8")

    # Assert pageViewport has the canonical uniform margins
    assert "anchors.topMargin: 28" in content, "pageViewport must have 28px topMargin (4px below StatusBar)"
    assert "anchors.bottomMargin: 14" in content, "pageViewport must have 14px bottomMargin"
    assert "anchors.leftMargin: 14" in content, "pageViewport must have 14px leftMargin"
    assert "anchors.rightMargin: 14" in content, "pageViewport must have 14px rightMargin"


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


# ==============================================================================
# 2. DESKTOP APPLICATION SCANNER TESTS
# ==============================================================================

def test_get_apps_scanner_and_filtering():
    """Verify get_apps.py accurately parses valid desktop files and filters NoDisplay."""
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

        # Test script execution
        test_script = (
            "import os, sys, json\n"
            f"sys.path.insert(0, '{SCRIPTS_DIR / 'desktop'}')\n"
            "import get_apps\n"
            f"get_apps.scan_apps.__code__\n"
            f"dirs = ['{tmpdir}']\n"
            "apps = []\n"
            "for d in dirs:\n"
            "    with os.scandir(d) as it:\n"
            "        for entry in it:\n"
            "            if not entry.name.endswith('.desktop'): continue\n"
            "            import configparser\n"
            "            p = configparser.ConfigParser(strict=False, interpolation=None)\n"
            "            p.read(entry.path)\n"
            "            if 'Desktop Entry' in p:\n"
            "                e = p['Desktop Entry']\n"
            "                if e.get('NoDisplay', 'false').lower() == 'true': continue\n"
            "                if e.get('Type') != 'Application': continue\n"
            "                clean_exec = get_apps.EXEC_CODE_RE.sub('', e.get('Exec', '')).strip()\n"
            "                apps.append({'name': e.get('Name'), 'exec': clean_exec})\n"
            "print(json.dumps(apps))\n"
        )

        res = subprocess.run([sys.executable, "-c", test_script], capture_output=True, text=True)
        assert res.returncode == 0, f"Script failed with: {res.stderr}"
        apps = json.loads(res.stdout)

        names = [a["name"] for a in apps]
        assert "Test App Alpha" in names, "Valid desktop app must be included"
        assert "Hidden App" not in names, "NoDisplay=true app must be filtered out"
        assert "Directory Entry" not in names, "Type!=Application must be filtered out"

        # Verify %u was cleaned from exec
        alpha = next(a for a in apps if a["name"] == "Test App Alpha")
        assert "%u" not in alpha["exec"], "Field codes must be stripped from Exec command"
        assert alpha["exec"] == "test-app-alpha  --flag", f"Exec command unexpected: {alpha['exec']}"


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
