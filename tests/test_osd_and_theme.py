#!/usr/bin/env python3
"""
tests/test_osd_and_theme.py — Regression Tests for OSD Icon Rotation Isolation & Theme Yellow Shade.

Covers:
1. Real Qt6 SceneGraph / QML runtime behavior of OsdOverlay.qml via qmltestrunner:
   - Brightness sun icon rotates with SpringAnimation across sequential steps (+45 -> +90 -> +135).
   - Switching from brightness to volume (mid-spring or settled, with or without osdType)
     keeps the visible speaker icon strictly at 0° rotation on every frame.
   - Brightness -> volume -> brightness round-trip clears residual momentum cleanly.
   - Triggering volume during brightness fade-out keeps speaker icon at 0°.
2. TopNotch.qml OSD state machine wiring invariants.
3. Style.qml banana-yellow shade luminance, hue, and contrast invariants.
"""

import colorsys
import os
import re
import shutil
import subprocess
import tempfile
from pathlib import Path

import pytest

BASE_DIR = Path(__file__).resolve().parent.parent
COMPONENTS_DIR = BASE_DIR / "components"
THEME_DIR = BASE_DIR / "theme"


def _find_qt6_qmltestrunner():
    candidates = [
        Path("/usr/lib/qt6/bin/qmltestrunner"),
        Path("/usr/lib64/qt6/bin/qmltestrunner"),
    ]
    which_bin = shutil.which("qmltestrunner")
    if which_bin:
        candidates.append(Path(which_bin))

    for cand in candidates:
        if not cand.is_file():
            continue
        res = subprocess.run([str(cand), "--version"], capture_output=True, text=True)
        ver_out = res.stdout + res.stderr
        if "Qt 6" in ver_out or "6." in ver_out or "/qt6/" in str(cand):
            return str(cand)
    return None


QT6_QMLTESTRUNNER = _find_qt6_qmltestrunner()


def _hex_to_rgb01(hex_str: str):
    h = hex_str.lstrip("#")
    assert len(h) == 6, f"Expected 6-digit hex color, got {hex_str}"
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def _relative_luminance(rgb):
    def lin(c):
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = (lin(c) for c in rgb)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


# ==============================================================================
# 1. THEME YELLOW SHADE TESTS
# ==============================================================================

def test_style_yellow_is_lighter_banana_shade():
    """Verify Style.qml uses a lighter banana yellow with high OLED contrast and warm yellow hue."""
    style_text = (THEME_DIR / "Style.qml").read_text(encoding="utf-8")
    colors = dict(re.findall(r'readonly property color\s+(\w+):\s*"(#[0-9A-Fa-f]{6})"', style_text))

    assert "warningYellow" in colors, "Style.qml missing warningYellow"
    assert "iosYellow" in colors, "Style.qml missing iosYellow"
    assert colors["warningYellow"].upper() == colors["iosYellow"].upper(), (
        f"warningYellow ({colors['warningYellow']}) and iosYellow ({colors['iosYellow']}) should match"
    )

    rgb = _hex_to_rgb01(colors["warningYellow"])
    h, l, s = colorsys.rgb_to_hls(*rgb)
    hue_deg = h * 360.0

    # Must be genuinely lighter than old #FFD60A (L=0.52) and #FFE81F (L=0.56)
    old_lum = _relative_luminance(_hex_to_rgb01("#FFD60A"))
    new_lum = _relative_luminance(rgb)
    assert l >= 0.70, f"Expected lighter banana shade (HSL lightness >= 0.70), got {l:.3f} ({colors['warningYellow']})"
    assert new_lum > old_lum, f"New yellow luminance ({new_lum:.3f}) must exceed old #FFD60A ({old_lum:.3f})"

    # Must stay unmistakably warm banana yellow (not pale white/gray and not green/orange)
    assert 45.0 <= hue_deg <= 58.0, f"Expected yellow hue 45..58 deg, got {hue_deg:.1f} deg"
    assert s >= 0.80, f"Expected vibrant banana saturation >= 0.80, got {s:.3f}"

    # Contrast ratio against OLED #000000 must exceed 14:1
    contrast_vs_black = (new_lum + 0.05) / 0.05
    assert contrast_vs_black >= 14.0, f"Insufficient contrast vs #000000: {contrast_vs_black:.2f}"


# ==============================================================================
# 2. TOPNOTCH OSD STATE MACHINE WIRING TESTS
# ==============================================================================

def test_topnotch_show_osd_resets_rotation_and_tracks_osd_type():
    """Verify TopNotch.qml sets osdType, resets osdIconRotation on volume, and wires osdType to OsdOverlay."""
    top_notch = (COMPONENTS_DIR / "TopNotch.qml").read_text(encoding="utf-8")

    assert 'property string osdType: "volume"' in top_notch
    assert "osdType: root.osdType" in top_notch

    # Extract showOsd function body
    m = re.search(r"function showOsd\(type,\s*value\)\s*\{(.*?)\n    \}", top_notch, re.S)
    assert m is not None, "Could not locate showOsd(type, value) in TopNotch.qml"
    fn_body = m.group(1)

    vol_branch = re.search(r"if\s*\(isVolume\)\s*\{(.*?)\}\s*else if\s*\(isBrightness\)", fn_body, re.S)
    assert vol_branch is not None, "Volume branch missing in showOsd"
    assert 'root.osdType = "volume"' in vol_branch.group(1)
    assert "root.osdIconRotation = 0" in vol_branch.group(1), (
        "Volume branch in showOsd MUST reset root.osdIconRotation = 0"
    )

    bri_branch = re.search(r"else if\s*\(isBrightness\)\s*\{(.*?)\}\s*else", fn_body, re.S)
    assert bri_branch is not None, "Brightness branch missing in showOsd"
    assert 'root.osdType = "brightness"' in bri_branch.group(1)
    assert "Style.warningYellow" in bri_branch.group(1)


# ==============================================================================
# 3. REAL QT6 QML RUNTIME TESTS FOR OsdOverlay.qml
# ==============================================================================

@pytest.mark.skipif(QT6_QMLTESTRUNNER is None, reason="Requires Qt6 qmltestrunner")
def test_osd_overlay_runtime_icon_rotation_isolation():
    """Execute OsdOverlay.qml in real Qt6 QML engine via qmltestrunner across OSD transitions."""
    qml_test_src = """import QtQuick
import QtTest
import "components"
import "theme"

Item {
    width: 320
    height: 60

    OsdOverlay {
        id: osd
        anchors.fill: parent
    }

    function collectIcons(item, out) {
        if (!item) return;
        if (item.hasOwnProperty("name") && item.hasOwnProperty("size") && typeof item.getSvgName === "function") {
            out.push(item);
        }
        var kids = item.children || [];
        for (var i = 0; i < kids.length; i++) {
            collectIcons(kids[i], out);
        }
    }

    function visibleIcons() {
        var all = [];
        collectIcons(osd, all);
        var vis = [];
        for (var i = 0; i < all.length; i++) {
            if (all[i].visible) vis.push(all[i]);
        }
        return vis;
    }

    TestCase {
        name: "OsdOverlayRuntime"
        when: windowShown

        function test_01_brightness_retargets_and_volume_never_rotates() {
            osd.isOsdActive = true;
            osd.osdType = "brightness";
            osd.osdIcon = "brightness_high";
            osd.osdColor = Style.warningYellow;
            osd.osdValue = 60;
            osd.osdIconRotation = 45;
            wait(40);
            osd.osdIconRotation = 90;
            wait(40);
            osd.osdIconRotation = 135;
            wait(1200);

            var vis = visibleIcons();
            compare(vis.length, 1);
            compare(vis[0].name, "brightness_high");
            verify(Math.abs(vis[0].rotation - 135.0) < 1.0,
                   "Expected sun icon to settle near 135 deg, got " + vis[0].rotation);

            // Trigger volume right after brightness at 135 deg (and mid-spring test below)
            osd.osdType = "volume";
            osd.osdIcon = "volume_up";
            osd.osdColor = Style.accent;
            osd.osdValue = 70;
            osd.osdIconRotation = 0;

            for (var step = 0; step < 12; step++) {
                vis = visibleIcons();
                compare(vis.length, 1);
                compare(vis[0].name, "volume_up");
                compare(vis[0].rotation, 0);
                wait(25);
            }
        }

        function test_02_volume_mid_brightness_spring_has_zero_rotation() {
            osd.isOsdActive = true;
            osd.osdType = "brightness";
            osd.osdIcon = "brightness_high";
            osd.osdIconRotation = 90;
            wait(60);

            var vis = visibleIcons();
            compare(vis.length, 1);
            verify(vis[0].rotation > 10.0, "Sun should be mid-spring before volume interrupt");

            // Interrupt mid-spring with volume OSD
            osd.osdType = "volume";
            osd.osdIcon = "volume_down";
            osd.osdValue = 30;
            osd.osdIconRotation = 0;

            for (var step = 0; step < 12; step++) {
                vis = visibleIcons();
                compare(vis.length, 1);
                compare(vis[0].name, "volume_down");
                compare(vis[0].rotation, 0);
                wait(25);
            }
        }

        function test_03_volume_during_brightness_fadeout_has_zero_rotation() {
            osd.isOsdActive = true;
            osd.osdType = "brightness";
            osd.osdIcon = "brightness_high";
            osd.osdIconRotation = 45;
            wait(80);

            // Simulate osdTimer timeout fade-out while sun starts spinning back to 0
            osd.isOsdActive = false;
            osd.osdIconRotation = 0;
            wait(40);

            // User triggers volume OSD during fade-out
            osd.isOsdActive = true;
            osd.osdType = "volume";
            osd.osdIcon = "volume_off";
            osd.osdValue = 0;
            osd.osdIconRotation = 0;

            for (var step = 0; step < 8; step++) {
                var vis = visibleIcons();
                compare(vis.length, 1);
                compare(vis[0].name, "volume_off");
                compare(vis[0].rotation, 0);
                wait(25);
            }
        }

        function test_04_brightness_volume_brightness_roundtrip() {
            osd.isOsdActive = true;
            osd.osdType = "brightness";
            osd.osdIcon = "brightness_high";
            osd.osdIconRotation = 45;
            wait(60);

            osd.osdType = "volume";
            osd.osdIcon = "volume_up";
            osd.osdIconRotation = 0;
            var vis = visibleIcons();
            compare(vis.length, 1);
            compare(vis[0].rotation, 0);
            wait(20);

            // Back to brightness down (-45) — must not carry stale positive spring momentum
            osd.osdType = "brightness";
            osd.osdIcon = "brightness_low";
            osd.osdIconRotation = -45;
            wait(100);
            vis = visibleIcons();
            compare(vis.length, 1);
            compare(vis[0].name, "brightness_low");
            verify(vis[0].rotation < -10.0,
                   "Expected negative brightness rotation, got " + vis[0].rotation);
        }

        function test_05_legacy_caller_without_osdType() {
            osd.isOsdActive = true;
            osd.osdType = "";
            osd.osdIcon = "brightness_low";
            osd.osdIconRotation = 90;
            wait(60);

            // Only osdIcon changes, osdIconRotation left stale at 90
            osd.osdIcon = "volume_up";
            for (var step = 0; step < 8; step++) {
                var vis = visibleIcons();
                compare(vis.length, 1);
                compare(vis[0].name, "volume_up");
                compare(vis[0].rotation, 0);
                wait(25);
            }
        }

        function test_06_residual_negative_velocity_and_fadeout_cleanup() {
            osd.isOsdActive = true;
            osd.osdType = "brightness";
            osd.osdIcon = "brightness_high";
            osd.osdIconRotation = 180;
            wait(80);

            // Rapid reverse toward 0 creates negative spring velocity
            osd.osdIconRotation = 0;
            wait(50);

            // Interrupt with volume (must stop spin anim and clear velocity)
            osd.osdType = "volume";
            osd.osdIcon = "volume_down";
            osd.osdIconRotation = 0;
            wait(20);

            // Re-enter brightness +45 — early samples must not dip negative
            osd.osdType = "brightness";
            osd.osdIcon = "brightness_high";
            osd.osdIconRotation = 45;
            for (var i = 0; i < 6; i++) {
                wait(16);
                var vis = visibleIcons();
                compare(vis.length, 1);
                verify(vis[0].rotation >= -0.01, "Residual negative velocity leaked: " + vis[0].rotation);
            }

            // Fade out completely and verify rotation settles cleanly without lingering
            osd.isOsdActive = false;
            osd.osdIconRotation = 0;
            wait(300);
            compare(osd.visible, false);
        }

        function test_07_icon_kind_guard_blocks_transient_cross_icon() {
            osd.isOsdActive = true;
            osd.osdType = "brightness";
            osd.osdIcon = "brightness_high";
            osd.osdIconRotation = 90;
            wait(40);

            // Simulate misordered caller updating osdType before osdIcon
            osd.osdType = "volume";
            var vis = visibleIcons();
            compare(vis.length, 1);
            verify(vis[0].name !== "brightness_high" && vis[0].name !== "brightness_low",
                   "Volume icon must never transiently show brightness icon, got " + vis[0].name);
            compare(vis[0].rotation, 0);

            osd.osdIcon = "volume_off";
            vis = visibleIcons();
            compare(vis.length, 1);
            compare(vis[0].name, "volume_off");
            compare(vis[0].rotation, 0);
        }
    }
}
"""
    with tempfile.TemporaryDirectory() as tmpdir:
        td = Path(tmpdir)
        (td / "theme").mkdir()
        (td / "theme" / "Style.qml").symlink_to(THEME_DIR / "Style.qml")
        (td / "theme" / "Icons.js").symlink_to(THEME_DIR / "Icons.js")
        (td / "theme" / "qmldir").write_text("singleton Style 1.0 Style.qml\n", encoding="utf-8")
        (td / "components").symlink_to(COMPONENTS_DIR)
        (td / "assets").symlink_to(BASE_DIR / "assets")
        (td / "shaders").symlink_to(BASE_DIR / "shaders")

        test_qml = td / "tst_osd_overlay.qml"
        test_qml.write_text(qml_test_src, encoding="utf-8")

        env = dict(os.environ, QT_QPA_PLATFORM="offscreen")
        res = subprocess.run(
            [QT6_QMLTESTRUNNER, "-input", str(test_qml)],
            env=env,
            capture_output=True,
            text=True,
            timeout=30,
        )
        assert res.returncode == 0, f"qmltestrunner failed:\nSTDOUT:\n{res.stdout}\nSTDERR:\n{res.stderr}"
        assert "QWARN" not in res.stdout and "QWARN" not in res.stderr, (
            f"Unexpected Qt warnings:\n{res.stdout}\n{res.stderr}"
        )


QUICKSHELL_BIN = shutil.which("quickshell")
HAS_WAYLAND = bool(os.environ.get("WAYLAND_DISPLAY"))


@pytest.mark.skipif(
    QUICKSHELL_BIN is None or not HAS_WAYLAND,
    reason="Requires quickshell binary and active Wayland display"
)
def test_topnotch_full_quickshell_sandbox_osd_transition():
    """Run real TopNotch.qml inside QuickShell sandbox and verify brightness->volume icon isolation and boost."""
    harness_qml = """import Quickshell
import QtQuick
import "components"
import "theme"

Scope {
    PanelWindow {
        id: win
        implicitWidth: 600
        implicitHeight: 200
        color: "transparent"
        TopNotch {
            id: tn
            anchors.fill: parent
        }
    }

    function findOsd(item) {
        if (!item) return null;
        if (item.hasOwnProperty("isBrightnessOsd") && item.hasOwnProperty("osdIconRotation")) return item;
        var kids = item.children || [];
        for (var i = 0; i < kids.length; i++) {
            var found = findOsd(kids[i]);
            if (found) return found;
        }
        return null;
    }

    function collectM3Icons(rootItem) {
        var out = [];
        function walk(it) {
            if (!it) return;
            if (it.hasOwnProperty("name") && it.hasOwnProperty("size") && typeof it.getSvgName === "function") {
                out.push(it);
            }
            var kids = it.children || [];
            for (var i = 0; i < kids.length; i++) walk(kids[i]);
        }
        walk(rootItem);
        return out;
    }

    function visibleM3Icons(rootItem) {
        return collectM3Icons(rootItem).filter(function(it) { return it.visible; });
    }

    property bool spiesInstalled: false
    property var volIconNames: []
    property var briIconNames: []
    property int phase: 0

    Timer {
        interval: 220
        running: true
        repeat: true
        onTriggered: {
            var osd = findOsd(tn);
            if (!osd) {
                console.log("TEST_FAIL: OsdOverlay not found");
                Qt.exit(2);
                return;
            }
            if (!spiesInstalled) {
                var allIcons = collectM3Icons(osd);
                if (allIcons.length !== 2) {
                    console.log("TEST_FAIL: expected 2 M3Icons in OsdOverlay, got", allIcons.length);
                    Qt.exit(10);
                    return;
                }
                allIcons[0].nameChanged.connect(function() { volIconNames.push(allIcons[0].name); });
                allIcons[1].nameChanged.connect(function() { briIconNames.push(allIcons[1].name); });
                spiesInstalled = true;
            }
            if (phase === 0) {
                tn.showOsd("brightness", 40);
                tn.showOsd("brightness", 60);
                tn.showOsd("brightness", 80);
                phase = 1;
            } else if (phase === 1) {
                var briIcons = visibleM3Icons(osd);
                if (briIcons.length !== 1 || briIcons[0].name !== "brightness_high" || Math.abs(briIcons[0].rotation) < 20.0) {
                    console.log("TEST_FAIL: brightness icon state invalid:", briIcons.length, briIcons[0] ? briIcons[0].name : "", briIcons[0] ? briIcons[0].rotation : -1);
                    Qt.exit(3);
                    return;
                }
                if (osd.osdColor.toString().toLowerCase() !== Style.warningYellow.toString().toLowerCase()) {
                    console.log("TEST_FAIL: brightness yellow mismatch:", osd.osdColor, Style.warningYellow);
                    Qt.exit(4);
                    return;
                }
                // Trigger volume < 50% (volume_down) immediately after brightness
                tn.showOsd("volume", 25);
                var volImmediate = visibleM3Icons(osd);
                if (volImmediate.length !== 1 || volImmediate[0].name !== "volume_down" || volImmediate[0].rotation !== 0 || tn.osdIconRotation !== 0) {
                    console.log("TEST_FAIL: volume_down immediate rotation invalid:", volImmediate.length, volImmediate[0] ? volImmediate[0].name : "", volImmediate[0] ? volImmediate[0].rotation : -1, tn.osdIconRotation);
                    Qt.exit(5);
                    return;
                }
                phase = 2;
            } else if (phase === 2) {
                // Boost volume > 100% (130%) right after volume_down
                tn.showOsd("volume", 130);
                var volBoost = visibleM3Icons(osd);
                if (volBoost.length !== 1 || volBoost[0].name !== "volume_up" || volBoost[0].rotation !== 0 || osd.osdValue !== 130) {
                    console.log("TEST_FAIL: volume boost invalid:", volBoost.length, volBoost[0] ? volBoost[0].name : "", volBoost[0] ? volBoost[0].rotation : -1, osd.osdValue);
                    Qt.exit(6);
                    return;
                }
                // Brightness again, then volume mute (0%), then unknown type fallback
                tn.showOsd("brightness", 95);
                tn.showOsd("volume", 0);
                var volZero = visibleM3Icons(osd);
                if (volZero.length !== 1 || volZero[0].name !== "volume_off" || volZero[0].rotation !== 0) {
                    console.log("TEST_FAIL: volume zero invalid:", volZero.length, volZero[0] ? volZero[0].name : "", volZero[0] ? volZero[0].rotation : -1);
                    Qt.exit(7);
                    return;
                }
                tn.showOsd("brightness", 98);
                tn.showOsd("unknown", 50);
                if (osd.isBrightnessOsd !== false || tn.osdIconRotation !== 0) {
                    console.log("TEST_FAIL: unknown fallback left brightness active:", osd.isBrightnessOsd, tn.osdIconRotation);
                    Qt.exit(8);
                    return;
                }
                phase = 3;
            } else if (phase === 3) {
                var volSettled = visibleM3Icons(osd);
                if (volSettled.length !== 1 || volSettled[0].rotation !== 0) {
                    console.log("TEST_FAIL: volume settled rotation invalid:", volSettled.length, volSettled[0] ? volSettled[0].rotation : -1);
                    Qt.exit(9);
                    return;
                }
                for (var vi = 0; vi < volIconNames.length; vi++) {
                    if (volIconNames[vi].indexOf("brightness") === 0) {
                        console.log("TEST_FAIL: volume icon transiently received brightness name:", volIconNames[vi]);
                        Qt.exit(11);
                        return;
                    }
                }
                for (var bi = 0; bi < briIconNames.length; bi++) {
                    if (briIconNames[bi].indexOf("volume") === 0) {
                        console.log("TEST_FAIL: brightness icon transiently received volume name:", briIconNames[bi]);
                        Qt.exit(12);
                        return;
                    }
                }
                tn.dismissOsd();
                if (tn.isOsdActive !== false || tn.osdIconRotation !== 0) {
                    console.log("TEST_FAIL: dismissOsd failed to clear state");
                    Qt.exit(13);
                    return;
                }
                console.log("TEST_PASS");
                Qt.quit();
            }
        }
    }
}
"""
    with tempfile.TemporaryDirectory() as tmpdir:
        td = Path(tmpdir)
        for sub in ("components", "theme", "assets", "scripts", "shaders"):
            (td / sub).symlink_to(BASE_DIR / sub)
        harness = td / "harness.qml"
        harness.write_text(harness_qml, encoding="utf-8")

        env = dict(os.environ, QUICKSHELL_SANDBOX="1")
        res = subprocess.run(
            ["timeout", "10", QUICKSHELL_BIN, "-n", "-p", str(harness)],
            env=env,
            capture_output=True,
            text=True,
        )
        assert res.returncode == 0, f"quickshell sandbox test failed:\nSTDOUT:\n{res.stdout}\nSTDERR:\n{res.stderr}"
        assert "TEST_PASS" in res.stdout, f"Missing TEST_PASS:\n{res.stdout}\n{res.stderr}"


def test_m3icon_and_topnotch_osd_color_sync_wiring():
    """Verify M3Icon exposes animateColor/asynchronous and OsdOverlay disables nested color animation."""
    m3_icon = (COMPONENTS_DIR / "M3Icon.qml").read_text(encoding="utf-8")
    osd_overlay = (COMPONENTS_DIR / "OsdOverlay.qml").read_text(encoding="utf-8")
    top_notch = (COMPONENTS_DIR / "TopNotch.qml").read_text(encoding="utf-8")

    assert "property bool animateColor: true" in m3_icon
    assert "enabled: root.animateColor" in m3_icon
    assert "property bool asynchronous: true" in m3_icon
    assert "asynchronous: root.asynchronous" in m3_icon

    assert osd_overlay.count("animateColor: false") >= 2, (
        "Both volumeIconItem and brightnessIconItem in OsdOverlay.qml must disable nested ColorAnimation"
    )
    assert osd_overlay.count("asynchronous: false") >= 2, (
        "Both OSD icons must load synchronously so rapid brightness->volume switches never blank a frame"
    )
    assert "enabled: osdOverlayComp ? osdOverlayComp.visible : false" in top_notch, (
        "TopNotch.qml Behavior on osdColor/animatedOsdValue must gate on osdOverlayComp.visible"
    )
    assert "(!root.isBrightnessOsd && root.animatedOsdValue > 100)" in osd_overlay, (
        "OsdOverlay.qml boost warning orange must not bleed onto brightness OSD"
    )


@pytest.mark.skipif(QT6_QMLTESTRUNNER is None, reason="Requires Qt6 qmltestrunner")
def test_osd_overlay_animated_color_sync_and_m3icon_behavior():
    """Verify OsdOverlay icon ColorOverlay tracks animated osdColor in lockstep with progress bar."""
    qml_test_src = """import QtQuick
import QtTest
import "components"
import "theme"

Item {
    width: 320
    height: 60

    property color parentOsdColor: Style.accent
    Behavior on parentOsdColor {
        ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad }
    }

    OsdOverlay {
        id: osd
        anchors.fill: parent
        osdColor: parent.parentOsdColor
    }

    M3Icon {
        id: standaloneIcon
        name: "volume_up"
        size: 20
        color: Style.warningYellow
    }

    function collectM3Icons(item, out) {
        if (!item) return;
        if (item.hasOwnProperty("name") && item.hasOwnProperty("size") && typeof item.getSvgName === "function") {
            out.push(item);
        }
        var kids = item.children || [];
        for (var i = 0; i < kids.length; i++) collectM3Icons(kids[i], out);
    }

    function findColorOverlay(m3Icon) {
        var kids = m3Icon.children || [];
        for (var i = 0; i < kids.length; i++) {
            if (kids[i].hasOwnProperty("u_color") && kids[i].hasOwnProperty("source")) {
                return kids[i];
            }
        }
        return null;
    }

    function findProgressBarFill(item) {
        if (!item) return null;
        if (item.clip === true && item.height === 6 && item.children && item.children.length === 1) {
            return item.children[0];
        }
        var kids = item.children || [];
        for (var i = 0; i < kids.length; i++) {
            var found = findProgressBarFill(kids[i]);
            if (found) return found;
        }
        return null;
    }

    function colorDiff(c1, c2) {
        return Math.max(Math.abs(c1.r - c2.r), Math.abs(c1.g - c2.g), Math.abs(c1.b - c2.b));
    }

    TestCase {
        name: "OsdColorSync"
        when: windowShown

        function test_01_brightness_to_volume_icon_matches_bar_every_frame() {
            var icons = [];
            collectM3Icons(osd, icons);
            compare(icons.length, 2);
            var volIcon = icons[0];
            var briIcon = icons[1];
            var volOverlay = findColorOverlay(volIcon);
            var briOverlay = findColorOverlay(briIcon);
            var barFill = findProgressBarFill(osd);
            verify(volOverlay !== null && briOverlay !== null && barFill !== null);

            // Settle on brightness OSD in banana yellow
            osd.isOsdActive = true;
            osd.osdType = "brightness";
            osd.osdIcon = "brightness_high";
            osd.osdValue = 75;
            osd.osdIconRotation = 45;
            parentOsdColor = Style.warningYellow;
            wait(250);

            verify(colorDiff(briOverlay.u_color, Style.warningYellow) < 0.01,
                   "Expected settled brightness icon yellow, got " + briOverlay.u_color);
            verify(colorDiff(barFill.color, Style.warningYellow) < 0.01,
                   "Expected settled brightness bar yellow, got " + barFill.color);

            // Switch immediately to volume OSD (64%)
            osd.osdType = "volume";
            osd.osdIcon = "volume_up";
            osd.osdValue = 64;
            osd.osdIconRotation = 0;
            parentOsdColor = Style.accent;

            for (var t = 0; t <= 200; t += 25) {
                compare(volIcon.visible, true);
                compare(volOverlay.visible, true);
                compare(volIcon.rotation, 0);
                verify(colorDiff(volOverlay.u_color, barFill.color) < 0.01,
                       "At t=" + t + "ms, icon color " + volOverlay.u_color + " lagged behind bar " + barFill.color);
                if (t < 200) wait(25);
            }

            verify(colorDiff(volOverlay.u_color, Style.accent) < 0.02,
                   "By 200ms speaker icon must settle to Style.accent, got " + volOverlay.u_color);
            verify(colorDiff(barFill.color, Style.accent) < 0.02,
                   "By 200ms progress bar must settle to Style.accent, got " + barFill.color);
        }

        function test_02_brightness_to_volume_down_and_mute_sync_and_ready() {
            var icons = [];
            collectM3Icons(osd, icons);
            var volOverlay = findColorOverlay(icons[0]);
            var barFill = findProgressBarFill(osd);

            // Re-settle on brightness yellow
            osd.isOsdActive = true;
            osd.osdType = "brightness";
            osd.osdIcon = "brightness_low";
            osd.osdValue = 30;
            osd.osdIconRotation = -45;
            parentOsdColor = Style.warningYellow;
            wait(250);

            // First-ever swap to volume_down (<50%)
            osd.osdType = "volume";
            osd.osdIcon = "volume_down";
            osd.osdValue = 25;
            osd.osdIconRotation = 0;
            parentOsdColor = Style.accent;

            compare(volOverlay.visible, true);
            for (var t = 0; t <= 200; t += 40) {
                verify(colorDiff(volOverlay.u_color, barFill.color) < 0.01,
                       "volume_down icon color " + volOverlay.u_color + " diverged from bar " + barFill.color);
                if (t < 200) wait(40);
            }
            verify(colorDiff(volOverlay.u_color, Style.accent) < 0.02);

            // Switch back to brightness then to volume_off (0%)
            osd.osdType = "brightness";
            osd.osdIcon = "brightness_high";
            osd.osdValue = 80;
            osd.osdIconRotation = 45;
            parentOsdColor = Style.warningYellow;
            wait(250);

            osd.osdType = "volume";
            osd.osdIcon = "volume_off";
            osd.osdValue = 0;
            osd.osdIconRotation = 0;
            parentOsdColor = Style.accent;
            compare(volOverlay.visible, true);
            wait(200);
            verify(colorDiff(volOverlay.u_color, Style.accent) < 0.02,
                   "volume_off icon failed to settle by 200ms: " + volOverlay.u_color);
        }

        function test_03_brightness_to_volume_boost_and_reverse_transition() {
            var icons = [];
            collectM3Icons(osd, icons);
            var volOverlay = findColorOverlay(icons[0]);
            var briOverlay = findColorOverlay(icons[1]);
            var barFill = findProgressBarFill(osd);

            osd.isOsdActive = true;
            osd.osdType = "brightness";
            osd.osdIcon = "brightness_high";
            osd.osdValue = 75;
            osd.osdIconRotation = 45;
            parentOsdColor = Style.warningYellow;
            wait(250);

            // Switch to boost volume (130%): bar goes warning orange, icon settles to Style.accent by 200ms
            osd.osdType = "volume";
            osd.osdIcon = "volume_up";
            osd.osdValue = 130;
            osd.osdIconRotation = 0;
            parentOsdColor = Style.accent;
            wait(200);

            verify(colorDiff(volOverlay.u_color, Style.accent) < 0.02,
                   "Boost speaker icon stuck in yellow instead of Style.accent: " + volOverlay.u_color);
            verify(colorDiff(barFill.color, Style.warning) < 0.02,
                   "Boost progress bar should show Style.warning, got " + barFill.color);

            // Reverse: settled volume (<=100%) -> brightness
            osd.osdValue = 60;
            wait(250);
            osd.osdType = "brightness";
            osd.osdIcon = "brightness_high";
            osd.osdValue = 80;
            osd.osdIconRotation = 45;
            parentOsdColor = Style.warningYellow;

            for (var t = 0; t <= 200; t += 40) {
                verify(colorDiff(briOverlay.u_color, barFill.color) < 0.01,
                       "Reverse transition: sun icon " + briOverlay.u_color + " diverged from bar " + barFill.color);
                if (t < 200) wait(40);
            }
            verify(colorDiff(briOverlay.u_color, Style.warningYellow) < 0.02);
        }

        function test_04_standalone_m3icon_still_animates_color_by_default() {
            var overlay = findColorOverlay(standaloneIcon);
            verify(overlay !== null);
            compare(standaloneIcon.animateColor, true);
            verify(colorDiff(overlay.u_color, Style.warningYellow) < 0.01);

            standaloneIcon.color = Style.accent;
            wait(40);
            // Mid-150ms animation: should still be transitioning, not snapped
            verify(colorDiff(overlay.u_color, Style.accent) > 0.05 && colorDiff(overlay.u_color, Style.warningYellow) > 0.05,
                   "Default M3Icon should still smoothly animate color, got " + overlay.u_color);
            wait(160);
            verify(colorDiff(overlay.u_color, Style.accent) < 0.02,
                   "Default M3Icon failed to complete color animation: " + overlay.u_color);
        }
    }
}
"""
    with tempfile.TemporaryDirectory() as tmpdir:
        td = Path(tmpdir)
        (td / "theme").mkdir()
        (td / "theme" / "Style.qml").symlink_to(THEME_DIR / "Style.qml")
        (td / "theme" / "Icons.js").symlink_to(THEME_DIR / "Icons.js")
        (td / "theme" / "qmldir").write_text("singleton Style 1.0 Style.qml\n", encoding="utf-8")
        (td / "components").symlink_to(COMPONENTS_DIR)
        (td / "assets").symlink_to(BASE_DIR / "assets")
        (td / "shaders").symlink_to(BASE_DIR / "shaders")

        test_qml = td / "tst_osd_color_sync.qml"
        test_qml.write_text(qml_test_src, encoding="utf-8")

        env = dict(os.environ, QT_QPA_PLATFORM="offscreen")
        res = subprocess.run(
            [QT6_QMLTESTRUNNER, "-input", str(test_qml)],
            env=env,
            capture_output=True,
            text=True,
            timeout=30,
        )
        assert res.returncode == 0, f"qmltestrunner failed:\nSTDOUT:\n{res.stdout}\nSTDERR:\n{res.stderr}"
        assert "QWARN" not in res.stdout and "QWARN" not in res.stderr, (
            f"Unexpected Qt warnings:\n{res.stdout}\n{res.stderr}"
        )


@pytest.mark.skipif(
    QUICKSHELL_BIN is None or not HAS_WAYLAND,
    reason="Requires quickshell binary and active Wayland display"
)
def test_topnotch_sandbox_brightness_to_volume_color_sync():
    """Verify real TopNotch.qml brightness->volume color transition has zero icon lag in QuickShell sandbox."""
    harness_qml = """import Quickshell
import QtQuick
import "components"
import "theme"

Scope {
    PanelWindow {
        id: win
        implicitWidth: 600
        implicitHeight: 200
        color: "transparent"
        TopNotch {
            id: tn
            anchors.fill: parent
        }
    }

    function findOsd(item) {
        if (!item) return null;
        if (item.hasOwnProperty("isBrightnessOsd") && item.hasOwnProperty("osdIconRotation")) return item;
        var kids = item.children || [];
        for (var i = 0; i < kids.length; i++) {
            var found = findOsd(kids[i]);
            if (found) return found;
        }
        return null;
    }

    function collectM3Icons(rootItem) {
        var out = [];
        function walk(it) {
            if (!it) return;
            if (it.hasOwnProperty("name") && it.hasOwnProperty("size") && typeof it.getSvgName === "function") {
                out.push(it);
            }
            var kids = it.children || [];
            for (var i = 0; i < kids.length; i++) walk(kids[i]);
        }
        walk(rootItem);
        return out;
    }

    function findColorOverlay(m3Icon) {
        var kids = m3Icon.children || [];
        for (var i = 0; i < kids.length; i++) {
            if (kids[i].hasOwnProperty("u_color") && kids[i].hasOwnProperty("source")) {
                return kids[i];
            }
        }
        return null;
    }

    function findProgressBarFill(item) {
        if (!item) return null;
        if (item.clip === true && item.height === 6 && item.children && item.children.length === 1) {
            return item.children[0];
        }
        var kids = item.children || [];
        for (var i = 0; i < kids.length; i++) {
            var found = findProgressBarFill(kids[i]);
            if (found) return found;
        }
        return null;
    }

    function colorDiff(c1, c2) {
        return Math.max(Math.abs(c1.r - c2.r), Math.abs(c1.g - c2.g), Math.abs(c1.b - c2.b));
    }

    property var osd: null
    property var volIcon: null
    property var volOverlay: null
    property var briOverlay: null
    property var barFill: null
    property int phase: 0
    property int elapsedAfterVol: 0

    Timer {
        id: drv
        interval: 25
        running: true
        repeat: true
        onTriggered: {
            if (!osd) {
                osd = findOsd(tn);
                if (!osd) { console.log("TEST_FAIL: no OsdOverlay"); Qt.exit(2); return; }
                var icons = collectM3Icons(osd);
                if (icons.length !== 2) { console.log("TEST_FAIL: icon count=" + icons.length); Qt.exit(3); return; }
                volIcon = icons[0];
                volOverlay = findColorOverlay(icons[0]);
                briOverlay = findColorOverlay(icons[1]);
                barFill = findProgressBarFill(osd);
                if (!volOverlay || !briOverlay || !barFill) { console.log("TEST_FAIL: missing nodes"); Qt.exit(4); return; }
            }

            if (phase === 0) {
                tn.showOsd("brightness", 75);
                // Opening from hidden must snap immediately to banana yellow without flashing accent
                if (colorDiff(briOverlay.u_color, Style.warningYellow) > 0.01) {
                    console.log("TEST_FAIL: fresh brightness did not start at warningYellow:", briOverlay.u_color);
                    Qt.exit(5);
                    return;
                }
                phase = 1;
                elapsedAfterVol = 0;
            } else if (phase === 1) {
                elapsedAfterVol += 25;
                if (elapsedAfterVol >= 100 && osd.visible) {
                    // Trigger volume OSD immediately while brightness OSD is visible & yellow
                    tn.showOsd("volume", 64);
                    if (volIcon.rotation !== 0 || !volIcon.visible || !volOverlay.visible) {
                        console.log("TEST_FAIL: immediate volume icon state invalid:", volIcon.rotation, volIcon.visible, volOverlay.visible);
                        Qt.exit(6);
                        return;
                    }
                    if (colorDiff(volOverlay.u_color, barFill.color) > 0.01) {
                        console.log("TEST_FAIL: t=0 volume icon diverged from bar:", volOverlay.u_color, barFill.color);
                        Qt.exit(7);
                        return;
                    }
                    elapsedAfterVol = 0;
                    phase = 2;
                }
            } else if (phase === 2) {
                elapsedAfterVol += 25;
                if (colorDiff(volOverlay.u_color, barFill.color) > 0.01) {
                    console.log("TEST_FAIL: t=" + elapsedAfterVol + "ms speaker icon lagged behind bar:", volOverlay.u_color, barFill.color);
                    Qt.exit(8);
                    return;
                }
                if (volIcon.rotation !== 0) {
                    console.log("TEST_FAIL: speaker icon rotated:", volIcon.rotation);
                    Qt.exit(9);
                    return;
                }
                if (elapsedAfterVol >= 200) {
                    if (colorDiff(volOverlay.u_color, Style.accent) > 0.02 || colorDiff(barFill.color, Style.accent) > 0.02) {
                        console.log("TEST_FAIL: at 200ms icon or bar failed to reach Style.accent:", volOverlay.u_color, barFill.color, Style.accent);
                        Qt.exit(10);
                        return;
                    }
                    // Verify dismissed brightness OSD does not bleed yellow into a later fresh volume OSD
                    tn.showOsd("brightness", 80);
                    tn.dismissOsd();
                    phase = 3;
                    elapsedAfterVol = 0;
                }
            } else if (phase === 3) {
                elapsedAfterVol += 25;
                if (!osd.visible) {
                    tn.showOsd("volume", 64);
                    if (colorDiff(volOverlay.u_color, Style.accent) > 0.01 || colorDiff(barFill.color, Style.accent) > 0.01) {
                        console.log("TEST_FAIL: fresh volume after hidden brightness bled stale color:", volOverlay.u_color, barFill.color);
                        Qt.exit(11);
                        return;
                    }
                    // Phase 4: brightness -> immediate boost volume (130)
                    tn.showOsd("brightness", 75);
                    phase = 4;
                    elapsedAfterVol = 0;
                } else if (elapsedAfterVol > 600) {
                    console.log("TEST_FAIL: OSD failed to hide after dismissOsd");
                    Qt.exit(12);
                }
            } else if (phase === 4) {
                elapsedAfterVol += 25;
                if (elapsedAfterVol >= 200) {
                    tn.showOsd("volume", 130);
                    if (volIcon.rotation !== 0 || colorDiff(volOverlay.u_color, tn.osdColor) > 0.01) {
                        console.log("TEST_FAIL: boost t=0 icon rotation or color desync:", volIcon.rotation, volOverlay.u_color, tn.osdColor);
                        Qt.exit(13);
                        return;
                    }
                    phase = 5;
                    elapsedAfterVol = 0;
                }
            } else if (phase === 5) {
                elapsedAfterVol += 25;
                if (volIcon.rotation !== 0 || colorDiff(volOverlay.u_color, tn.osdColor) > 0.01) {
                    console.log("TEST_FAIL: boost t=" + elapsedAfterVol + "ms icon desynced:", volIcon.rotation, volOverlay.u_color, tn.osdColor);
                    Qt.exit(14);
                    return;
                }
                if (elapsedAfterVol >= 200) {
                    if (colorDiff(volOverlay.u_color, Style.accent) > 0.02 || colorDiff(barFill.color, Style.warning) > 0.02) {
                        console.log("TEST_FAIL: boost settled color wrong:", volOverlay.u_color, barFill.color);
                        Qt.exit(15);
                        return;
                    }
                    // Phase 6: immediate boost (130) -> brightness (75) must not flash warning orange
                    tn.showOsd("brightness", 75);
                    if (colorDiff(barFill.color, briOverlay.u_color) > 0.01 || colorDiff(barFill.color, Style.warning) < 0.05) {
                        console.log("TEST_FAIL: immediate boost->brightness bar flashed warning or diverged:", barFill.color, briOverlay.u_color);
                        Qt.exit(16);
                        return;
                    }
                    phase = 6;
                    elapsedAfterVol = 0;
                }
            } else if (phase === 6) {
                elapsedAfterVol += 25;
                if (colorDiff(briOverlay.u_color, barFill.color) > 0.01) {
                    console.log("TEST_FAIL: boost->brightness color diverged:", briOverlay.u_color, barFill.color);
                    Qt.exit(17);
                    return;
                }
                if (elapsedAfterVol >= 200) {
                    if (colorDiff(briOverlay.u_color, Style.warningYellow) > 0.02 || colorDiff(barFill.color, Style.warningYellow) > 0.02) {
                        console.log("TEST_FAIL: boost->brightness failed to settle yellow:", briOverlay.u_color, barFill.color);
                        Qt.exit(18);
                        return;
                    }
                    // Phase 7: closed boost (130) -> fresh brightness (75) must snap value & color cleanly
                    tn.showOsd("volume", 130);
                    tn.dismissOsd();
                    phase = 7;
                    elapsedAfterVol = 0;
                }
            } else if (phase === 7) {
                elapsedAfterVol += 25;
                if (!osd.visible) {
                    tn.showOsd("brightness", 75);
                    if (Math.abs(osd.animatedOsdValue - 75) > 0.5 || colorDiff(barFill.color, Style.warningYellow) > 0.01 || colorDiff(briOverlay.u_color, Style.warningYellow) > 0.01) {
                        console.log("TEST_FAIL: fresh brightness after closed boost carried stale state:", osd.animatedOsdValue, barFill.color, briOverlay.u_color);
                        Qt.exit(19);
                        return;
                    }
                    // Phase 8: wait for brightness OSD to become visible, then dismiss and interrupt mid-fade
                    phase = 8;
                    elapsedAfterVol = 0;
                } else if (elapsedAfterVol > 600) {
                    console.log("TEST_FAIL: boost OSD failed to hide");
                    Qt.exit(20);
                }
            } else if (phase === 8) {
                elapsedAfterVol += 25;
                if (elapsedAfterVol >= 100 && osd.visible) {
                    tn.dismissOsd();
                    phase = 9;
                    elapsedAfterVol = 0;
                } else if (elapsedAfterVol > 600) {
                    console.log("TEST_FAIL: brightness OSD failed to become visible in phase 8");
                    Qt.exit(24);
                }
            } else if (phase === 9) {
                elapsedAfterVol += 25;
                if (elapsedAfterVol >= 50) {
                    if (!osd.visible) {
                        console.log("TEST_FAIL: brightness OSD vanished too early during fade-out");
                        Qt.exit(25);
                        return;
                    }
                    tn.showOsd("volume", 64);
                    if (volIcon.rotation !== 0 || colorDiff(volOverlay.u_color, barFill.color) > 0.01) {
                        console.log("TEST_FAIL: fade-interrupt volume icon diverged:", volIcon.rotation, volOverlay.u_color, barFill.color);
                        Qt.exit(21);
                        return;
                    }
                    phase = 10;
                    elapsedAfterVol = 0;
                }
            } else if (phase === 10) {
                elapsedAfterVol += 25;
                if (volIcon.rotation !== 0 || colorDiff(volOverlay.u_color, barFill.color) > 0.01) {
                    console.log("TEST_FAIL: fade-interrupt volume diverged at " + elapsedAfterVol + "ms:", volOverlay.u_color, barFill.color);
                    Qt.exit(22);
                    return;
                }
                if (elapsedAfterVol >= 200) {
                    if (colorDiff(volOverlay.u_color, Style.accent) > 0.02 || colorDiff(barFill.color, Style.accent) > 0.02) {
                        console.log("TEST_FAIL: fade-interrupt volume failed to settle:", volOverlay.u_color, barFill.color);
                        Qt.exit(23);
                        return;
                    }
                    console.log("TEST_PASS");
                    Qt.quit();
                }
            }
        }
    }
}
"""
    with tempfile.TemporaryDirectory() as tmpdir:
        td = Path(tmpdir)
        for sub in ("components", "theme", "assets", "scripts", "shaders"):
            (td / sub).symlink_to(BASE_DIR / sub)
        harness = td / "harness.qml"
        harness.write_text(harness_qml, encoding="utf-8")

        env = dict(os.environ, QUICKSHELL_SANDBOX="1")
        res = subprocess.run(
            ["timeout", "15", QUICKSHELL_BIN, "-n", "-p", str(harness)],
            env=env,
            capture_output=True,
            text=True,
        )
        assert res.returncode == 0, f"quickshell sandbox test failed:\nSTDOUT:\n{res.stdout}\nSTDERR:\n{res.stderr}"
        assert "TEST_PASS" in res.stdout, f"Missing TEST_PASS:\n{res.stdout}\n{res.stderr}"


@pytest.mark.skipif(
    QT6_QMLTESTRUNNER is None or not HAS_WAYLAND,
    reason="Requires Qt6 qmltestrunner and active Wayland display for GPU ColorOverlay pixel capture"
)
def test_osd_overlay_wayland_rendered_pixel_parity():
    """Verify actual Wayland GPU-rendered icon ColorOverlay pixels match progress bar pixels frame-for-frame."""
    from PIL import Image

    with tempfile.TemporaryDirectory() as tmpdir:
        td = Path(tmpdir)
        (td / "theme").mkdir()
        (td / "theme" / "Style.qml").symlink_to(THEME_DIR / "Style.qml")
        (td / "theme" / "Icons.js").symlink_to(THEME_DIR / "Icons.js")
        (td / "theme" / "qmldir").write_text("singleton Style 1.0 Style.qml\n", encoding="utf-8")
        (td / "components").symlink_to(COMPONENTS_DIR)
        (td / "assets").symlink_to(BASE_DIR / "assets")
        (td / "shaders").symlink_to(BASE_DIR / "shaders")
        frames_dir = td / "frames"
        frames_dir.mkdir()

        qml_test_src = f"""import QtQuick
import QtTest
import "components"
import "theme"

Item {{
    id: root
    width: 320
    height: 60
    Rectangle {{ anchors.fill: parent; color: "#000000" }}

    property color parentOsdColor: Style.accent
    Behavior on parentOsdColor {{
        enabled: osd.visible
        ColorAnimation {{ duration: Style.animNormal; easing.type: Easing.OutQuad }}
    }}

    OsdOverlay {{
        id: osd
        anchors.fill: parent
        osdColor: root.parentOsdColor
    }}

    TestCase {{
        name: "WaylandPixelParity"
        when: windowShown

        function saveFrame(name) {{
            var done = false;
            root.grabToImage(function(result) {{
                result.saveToFile("{frames_dir}/" + name + ".png");
                done = true;
            }});
            var tries = 0;
            while (!done && tries < 60) {{
                wait(5);
                tries++;
            }}
            verify(done, "grabToImage timed out for " + name);
        }}

        function test_01_rendered_pixels_across_osd_transitions() {{
            osd.isOsdActive = true;
            osd.osdType = "brightness";
            osd.osdIcon = "brightness_high";
            osd.osdValue = 75;
            osd.osdIconRotation = 45;
            root.parentOsdColor = Style.warningYellow;
            wait(220);
            saveFrame("00_bri_settled");

            // Brightness -> volume_up (64)
            osd.osdType = "volume";
            osd.osdIcon = "volume_up";
            osd.osdValue = 64;
            osd.osdIconRotation = 0;
            root.parentOsdColor = Style.accent;
            for (var i = 0; i <= 8; i++) {{
                saveFrame("01_vup_" + i);
                if (i < 8) wait(25);
            }}

            // Brightness -> volume_down (25)
            osd.osdType = "brightness";
            osd.osdIcon = "brightness_low";
            osd.osdValue = 30;
            osd.osdIconRotation = -45;
            root.parentOsdColor = Style.warningYellow;
            wait(220);
            osd.osdType = "volume";
            osd.osdIcon = "volume_down";
            osd.osdValue = 25;
            osd.osdIconRotation = 0;
            root.parentOsdColor = Style.accent;
            saveFrame("02_vdown_0");
            wait(100);
            saveFrame("02_vdown_100");
            wait(100);
            saveFrame("02_vdown_200");

            // Brightness -> volume_off (0)
            osd.osdType = "brightness";
            osd.osdIcon = "brightness_high";
            osd.osdValue = 80;
            osd.osdIconRotation = 45;
            root.parentOsdColor = Style.warningYellow;
            wait(220);
            osd.osdType = "volume";
            osd.osdIcon = "volume_off";
            osd.osdValue = 0;
            osd.osdIconRotation = 0;
            root.parentOsdColor = Style.accent;
            saveFrame("03_voff_0");
            wait(200);
            saveFrame("03_voff_200");

            // Brightness -> boost (130)
            osd.osdType = "brightness";
            osd.osdIcon = "brightness_high";
            osd.osdValue = 75;
            osd.osdIconRotation = 45;
            root.parentOsdColor = Style.warningYellow;
            wait(220);
            osd.osdType = "volume";
            osd.osdIcon = "volume_up";
            osd.osdValue = 130;
            osd.osdIconRotation = 0;
            root.parentOsdColor = Style.accent;
            wait(200);
            saveFrame("04_boost_200");
        }}
    }}
}}
"""
        test_qml = td / "tst_wayland_pixels.qml"
        test_qml.write_text(qml_test_src, encoding="utf-8")

        env = dict(os.environ, QT_QPA_PLATFORM="wayland")
        res = subprocess.run(
            [QT6_QMLTESTRUNNER, "-input", str(test_qml)],
            env=env,
            capture_output=True,
            text=True,
            timeout=30,
        )
        assert res.returncode == 0, f"Wayland pixel qmltestrunner failed:\nSTDOUT:\n{res.stdout}\nSTDERR:\n{res.stderr}"

        def peak_rgb(png_name, x0, y0, x1, y1, threshold=50):
            im = Image.open(frames_dir / f"{png_name}.png").convert("RGB")
            pts = [im.getpixel((x, y)) for y in range(y0, y1) for x in range(x0, x1)]
            bright = [p for p in pts if max(p) > threshold]
            return len(bright), (max(bright, key=lambda p: max(p)) if bright else None)

        def max_chan_diff(c1, c2):
            return max(abs(a - b) for a, b in zip(c1, c2))

        # 00_bri_settled: icon and bar both #FFEE88 (255, 238, 136)
        in_cnt, in_rgb = peak_rgb("00_bri_settled", 15, 15, 45, 45)
        bn_cnt, bn_rgb = peak_rgb("00_bri_settled", 60, 25, 160, 35, threshold=70)
        assert in_cnt > 20 and bn_cnt > 100
        assert max_chan_diff(in_rgb, (255, 238, 136)) <= 4, f"Bri icon pixel {in_rgb}"
        assert max_chan_diff(bn_rgb, (255, 238, 136)) <= 4, f"Bri bar pixel {bn_rgb}"

        # 01_vup_0..8: every frame icon RGB matches bar RGB within anti-aliasing tolerance (<= 4)
        for i in range(9):
            in_cnt, in_rgb = peak_rgb(f"01_vup_{i}", 15, 15, 45, 45)
            bn_cnt, bn_rgb = peak_rgb(f"01_vup_{i}", 60, 25, 160, 35, threshold=70)
            assert in_cnt > 20 and bn_cnt > 100, f"Blank icon/bar in 01_vup_{i}"
            assert max_chan_diff(in_rgb, bn_rgb) <= 4, f"Frame 01_vup_{i} icon {in_rgb} diverged from bar {bn_rgb}"
        assert max_chan_diff(in_rgb, (10, 132, 255)) <= 4, f"Settled volume icon {in_rgb}"

        # 02_vdown_0, 100, 200: icon matches bar and settles to accent (10, 132, 255)
        for tag in ("02_vdown_0", "02_vdown_100", "02_vdown_200"):
            in_cnt, in_rgb = peak_rgb(tag, 15, 15, 45, 45)
            bn_cnt, bn_rgb = peak_rgb(tag, 60, 25, 160, 35, threshold=70)
            assert in_cnt > 20 and bn_cnt > 100, f"Blank icon/bar in {tag}"
            assert max_chan_diff(in_rgb, bn_rgb) <= 4, f"{tag} icon {in_rgb} diverged from bar {bn_rgb}"
        assert max_chan_diff(in_rgb, (10, 132, 255)) <= 4

        # 03_voff_0 & 200: mute icon visible immediately and settles to accent
        in_cnt0, in_rgb0 = peak_rgb("03_voff_0", 15, 15, 45, 45)
        in_cnt200, in_rgb200 = peak_rgb("03_voff_200", 15, 15, 45, 45)
        assert in_cnt0 > 20 and in_cnt200 > 20
        assert max_chan_diff(in_rgb0, (255, 238, 136)) <= 4
        assert max_chan_diff(in_rgb200, (10, 132, 255)) <= 4

        # 04_boost_200: boost icon settled at accent (10, 132, 255) while bar is warning (255, 159, 10)
        in_cnt, in_rgb = peak_rgb("04_boost_200", 15, 15, 45, 45)
        bn_cnt, bn_rgb = peak_rgb("04_boost_200", 60, 25, 160, 35, threshold=70)
        assert in_cnt > 20 and bn_cnt > 100
        assert max_chan_diff(in_rgb, (10, 132, 255)) <= 4, f"Boost icon pixel {in_rgb}"
        assert max_chan_diff(bn_rgb, (255, 159, 10)) <= 4, f"Boost bar pixel {bn_rgb}"
