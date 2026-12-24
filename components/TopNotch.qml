/**
 * TopNotch.qml — Primary Orchestrator & State Machine for QuickShell Notch (v2.0.0)
 *
 * Coordinates all top-notch systems:
 *   - Geometry morphing (compact pill -> dynamic island expanded drawer -> morphed sub-notches)
 *   - Spring physics animations and adaptive height sizing
 *   - Global state machine (isExpanded, currentPage, active sub-menus)
 *   - Seamless dripping inverted ears canvas integration
 *   - Wallust dynamic accent extraction & Hyprland border synchronization
 *   - Integration of sub-components:
 *       - CompactPill (clock, workspace dots, CAVA visualizer)
 *       - MediaController (MPRIS playback, quick sliders)
 *       - OsdOverlay (volume & brightness on-screen display)
 *       - StatusBar (expanded header row, battery capsule, quick actions)
 *       - HardwareStats (system resource monitoring)
 *       - WallpaperSelector & AppLauncher (grid drawers)
 *       - WifiMenu, BluetoothMenu, PowerMenu, NotificationHistory (morphed sub-notches)
 */

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import "../theme"

FocusScope {
    id: root
    focus: true

    onGrabsFocusChanged: {
        if (root.grabsFocus) {
            root.forceActiveFocus();
        }
    }
    property bool wasVisualizerActive: false

    onIsExpandedChanged: {
        if (root.isExpanded) {
            collapseResetTimer.stop();
            root.wasVisualizerActive = root.isVisualizerMode;
            root.forceActiveFocus();
            if (root.currentPage === 1 || root.currentPage === 2) {
                focusTabSearchTimer.restart();
            }
        } else {
            appsUnloadTimer.restart();
            wallsUnloadTimer.restart();
            if (root.visualizerEnabledVal && root.isPlaying) {
                visRestartTimer.restart();
                root.triggerVisualizerPopup();
            }
            wasVisResetTimer.restart();
            collapseResetTimer.restart();
        }
    }

    Timer {
        id: collapseResetTimer
        interval: 350
        repeat: false
        onTriggered: {
            if (!root.isExpanded) {
                root.currentPage = 0;
            }
        }
    }

    Timer {
        id: wasVisResetTimer
        interval: 350
        repeat: false
        onTriggered: root.wasVisualizerActive = false
    }

    // =========================================================================
    // 1. STATE PROPERTIES & CONTROLLERS
    // =========================================================================

    /** True if the notch is currently in its expanded state */
    property bool isExpanded: false

    /** Reference to global notification ListModel from shell.qml */
    property ListModel notifModel: null

    /** OSD State */
    property bool isOsdActive: false
    property string osdType: "volume"
    property string osdIcon: "volume_up"
    property int osdValue: 50
    property real animatedOsdValue: root.osdValue
    property color osdColor: Style.accent
    property real osdIconRotation: 0
    property int prevBrightnessLevel: -1
    property bool wasExpandedBeforeOsd: false

    Behavior on osdColor {
        enabled: osdOverlayComp ? osdOverlayComp.visible : false
        ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad }
    }
    Behavior on animatedOsdValue {
        enabled: osdOverlayComp ? osdOverlayComp.visible : false
        SpringAnimation {
            spring: 8.0
            damping: 0.40
            epsilon: 0.05
        }
    }

    /** Dispatches OSD popup, morphs notch, and handles brightness spin physics */
    function showOsd(type, value) {
        var num = Math.round(Number(value));
        if (isNaN(num)) num = 0;
        var isVolume = (type === "vol" || type === "volume");
        var isBrightness = (type === "bri" || type === "brightness");
        var maxLimit = isVolume ? 150 : 100;
        root.osdValue = Math.max(0, Math.min(maxLimit, num));
        root._auroraState.osdPos = root.osdValue / maxLimit;
        if (root.auroraMotionReactiveVal) root._auroraState.osdPulse = 1.0;

        if (!root.isOsdActive) {
            root.wasExpandedBeforeOsd = root.isExpanded;
        }
        root.isExpanded = false;
        root.isWorkspaceActive = false;
        workspaceDismissTimer.stop();

        if (isVolume) {
            if (root.volumeMuted || root.osdValue === 0) root.osdIcon = "volume_off";
            else if (root.osdValue < 50) root.osdIcon = "volume_down";
            else root.osdIcon = "volume_up";
            root.osdColor = Style.accent;
            root.osdIconRotation = 0;
            root.osdType = "volume";
        } else if (isBrightness) {
            root.osdIcon = root.osdValue < 50 ? "brightness_low" : "brightness_high";
            root.osdColor = Style.warningYellow;
            if (root.prevBrightnessLevel >= 0) {
                if (root.osdValue > root.prevBrightnessLevel) root.osdIconRotation += 45;
                else if (root.osdValue < root.prevBrightnessLevel) root.osdIconRotation -= 45;
            }
            root.prevBrightnessLevel = root.osdValue;
            root.osdType = "brightness";
        } else {
            root.osdIcon = "volume_up";
            root.osdColor = Style.accent;
            root.osdIconRotation = 0;
            root.osdType = (type !== undefined && type !== null && String(type) !== "") ? String(type) : "unknown";
        }

        root.isOsdActive = true;

        root.isPowerMenuOpen = false;
        root.isWifiMenuOpen = false;
        root.isBluetoothMenuOpen = false;
        root.isNotifMenuOpen = false;
        root.isAudioMenuOpen = false;
        root.isWifiPasswordPromptOpen = false;
        root.isPowerConfirming = false;
        osdTimer.restart();
    }

    Timer {
        id: osdTimer
        interval: root.osdTimeoutVal
        onTriggered: {
            root.isOsdActive = false;
            root.osdIconRotation = 0;
            if (root.wasExpandedBeforeOsd) {
                root.isExpanded = true;
                root.wasExpandedBeforeOsd = false;
            }
        }
    }

    /** Immediately dismisses active OSD and cancels recovery timer */
    function dismissOsd() {
        osdTimer.stop();
        root.isOsdActive = false;
        root.osdIconRotation = 0;
        root.wasExpandedBeforeOsd = false;
    }

    /** Expose notchBox to shell.qml for input region masking */
    property alias notchBoxItem: notchBox

    /** Expose notification history & drawer refs safely via lazy loaders */
    readonly property var notifHistoryComp: notifHistoryLoader.item
    readonly property var powerMenuComp: powerMenuLoader.item
    readonly property var audioMenuComp: audioMenuLoader.item
    property bool powerMenuAlive: false
    property bool wifiMenuAlive: false
    property bool btMenuAlive: false
    property bool notifMenuAlive: false
    property bool audioMenuAlive: false
    property bool statsTabAlive: false
    onIsPowerMenuOpenChanged: { if (isPowerMenuOpen) { powerUnloadTimer.stop(); powerMenuAlive = true; } else powerUnloadTimer.restart(); }
    onIsWifiMenuOpenChanged: { if (isWifiMenuOpen) { wifiUnloadTimer.stop(); wifiMenuAlive = true; } else wifiUnloadTimer.restart(); }
    onIsBluetoothMenuOpenChanged: { if (isBluetoothMenuOpen) { btUnloadTimer.stop(); btMenuAlive = true; } else btUnloadTimer.restart(); }
    onIsNotifMenuOpenChanged: { if (isNotifMenuOpen) { notifUnloadTimer.stop(); notifMenuAlive = true; } else notifUnloadTimer.restart(); }
    onIsAudioMenuOpenChanged: { if (isAudioMenuOpen) { audioUnloadTimer.stop(); audioMenuAlive = true; } else audioUnloadTimer.restart(); }
    Timer { id: powerUnloadTimer; interval: 320; onTriggered: if (!root.isPowerMenuOpen) root.powerMenuAlive = false }
    Timer { id: wifiUnloadTimer; interval: 320; onTriggered: if (!root.isWifiMenuOpen) root.wifiMenuAlive = false }
    Timer { id: btUnloadTimer; interval: 320; onTriggered: if (!root.isBluetoothMenuOpen) root.btMenuAlive = false }
    Timer { id: notifUnloadTimer; interval: 320; onTriggered: if (!root.isNotifMenuOpen) root.notifMenuAlive = false }
    Timer { id: audioUnloadTimer; interval: 320; onTriggered: if (!root.isAudioMenuOpen) root.audioMenuAlive = false }
    Timer { id: statsTabUnloadTimer; interval: 5000; onTriggered: if (!(root.isExpanded && root.currentPage === 3)) root.statsTabAlive = false }

    /** Navigation tab index: 0=Media, 1=Apps, 2=Walls, 3=Stats */
    property int currentPage: 0
    property int totalPages: 4

    /** Collapse drawer flags optionally keeping one open */
    function closeAllDrawers(keep) {
        if (keep !== "notif") root.isNotifMenuOpen = false;
        if (keep !== "power") root.isPowerMenuOpen = false;
        if (keep !== "wifi") root.isWifiMenuOpen = false;
        if (keep !== "bt") root.isBluetoothMenuOpen = false;
        if (keep !== "audio") root.isAudioMenuOpen = false;
        if (keep !== "wifi") root.isWifiPasswordPromptOpen = false;
        if (keep !== "power") root.isPowerConfirming = false;
    }

    /** Switch active tab by index */
    function toggleTab(page) {
        dismissOsd();
        if (root.isExpanded && root.currentPage === page && !root.isAnyDrawerOpen) {
            if (page === 0 && root.isPlaying) {
                return;
            }
            root.isExpanded = false;
            return;
        }
        root.currentPage = page;
        root.isExpanded = true;
        closeAllDrawers("");
        root.focusActiveTabSearch();
    }

    /** Directly switch to a tab by index without toggling closed if already active */
    function switchTab(page) {
        dismissOsd();
        root.currentPage = page;
        root.isExpanded = true;
        closeAllDrawers("");
        root.focusActiveTabSearch();
    }

    /** Whether the dedicated Audio & Devices drawer is open */
    property bool isAudioMenuOpen: false

    /** Dispatches audio drawer toggle */
    function toggleAudioMenu() {
        dismissOsd();
        root.isAudioMenuOpen = !root.isAudioMenuOpen;
        if (root.isAudioMenuOpen) {
            closeAllDrawers("audio");
            root.isExpanded = true;
        }
    }

    /** Toggles notification history drawer and manages sub-menu exclusivity */
    function toggleNotifMenu() {
        dismissOsd();
        root.notifMenuAutoOpened = false;
        root.isNotifMenuOpen = !root.isNotifMenuOpen;
        if (root.isNotifMenuOpen) {
            closeAllDrawers("notif");
        }
    }

    /** Dispatches Wi-Fi drawer toggle */
    function toggleWifiMenu() {
        dismissOsd();
        root.isWifiMenuOpen = !root.isWifiMenuOpen;
        if (root.isWifiMenuOpen) {
            closeAllDrawers("wifi");
            root.isExpanded = true;
        }
    }

    /** Dispatches Bluetooth drawer toggle */
    function toggleBluetoothMenu() {
        dismissOsd();
        root.isBluetoothMenuOpen = !root.isBluetoothMenuOpen;
        if (root.isBluetoothMenuOpen) {
            closeAllDrawers("bt");
            root.isExpanded = true;
        }
    }

    /** Dispatches Power confirmation drawer toggle */
    function togglePowerMenu() {
        dismissOsd();
        root.isPowerMenuOpen = !root.isPowerMenuOpen;
        if (root.isPowerMenuOpen) {
            closeAllDrawers("power");
            root.powerSelectedIndex = 0;
            root.isExpanded = true;
        }
    }

    /** Clears all notifications with staggered card dismiss */
    function clearNotifications() {
        if (notifHistoryComp) {
            notifHistoryComp.clearAll();
        }
    }

    /** Handles incoming notifications */
    function handleNewNotification() {
        if (root.auroraMotionReactiveVal) root._auroraState.notifPulse = 1.0;
        if (!root.isExpanded && !root.isWifiMenuOpen && !root.isBluetoothMenuOpen && !root.isPowerMenuOpen && !root.isAudioMenuOpen) {
            root.notifMenuAutoOpened = true;
            root.isNotifMenuOpen = true;
        }
    }

    /** Focuses search inputs on active tab */
    function focusActiveTabSearch() {
        focusTabSearchTimer.restart();
    }

    Timer {
        id: focusTabSearchTimer
        interval: 80
        onTriggered: {
            if (root.currentPage === 1 && appsTabLoader.item) {
                appsTabLoader.item.forceActiveFocus();
            } else if (root.currentPage === 2 && wallsTabLoader.item) {
                wallsTabLoader.item.forceActiveFocus();
            }
        }
    }

    // =========================================================================
    // 2. CONFIGURATION & NOTCH DIMENSION PROPERTIES
    // =========================================================================

    property int autoCloseDelay: 5000
    property int compactWidthVal: 130
    property int expandedHeightVal: 136

    property int pageChromeHeight: 10 + 32 + 6 + 10
    property int pageNotchHeight: root.currentPage === 0 ? Math.max(136, root.expandedHeightVal) : root.expandedHeightVal
    property int maxPageNotchHeight: Math.max(root.expandedHeightVal, 320)
    property int notchRadiusVal: 22
    property bool drippingEarsVal: true
    property int clockFontSizeVal: 14
    property string clockFormatVal: "h:mm A"
    property int batteryWarningThresholdVal: 20
    property int osdTimeoutVal: 2000
    property bool workspaceOverlayVal: true
    property string wallpaperDirVal: ""
    property int workspaceTimeoutVal: 2500
    property string wsAnimType: "stretch"
    property bool buttonAnimsVal: true
    property int buttonSpeedVal: 180

    property string highlightAnimTypeVal: "spring"
    property real highlightSpringTensionVal: 5.5
    property real highlightSpringDampingVal: 0.25
    property int gridAnimDurationVal: 120

    // Visualizer Parameters
    property bool visualizerEnabledVal: true
    property string visualizerStyleVal: "bars"
    property int visualizerHeightVal: 16
    property int visualizerTimeoutVal: 0
    property int visualizerBarCountVal: 12
    property int visualizerWaveWidthVal: 2
    property real visualizerPulsarScaleVal: 1.2
    property int visualizerPauseDelayVal: 1000
    property bool bottomGlowEnabledVal: true
    property int bottomGlowHeightVal: 150
    property real bottomGlowOpacityVal: 0.75
    property real bottomGlowSensitivityVal: 1.0
    property bool bottomGlow60FpsVal: false

    property real textWidth: compactPillComp ? compactPillComp.trackTitleWidth : 0
    // Visualizer state regardless of expansion (used for stable layout width and crossfades during transitions)
    readonly property bool isVisualizerMode: root.visualizerEnabledVal && root.isVisualizerActive && !root.isOsdActive && !root.isNotifMenuOpen && !root.isWorkspaceActive
    readonly property bool showVisualizer: isVisualizerMode && !root.isExpanded

    // Single source of truth from CompactPill.idealVisualizerWidth (exact margins/gaps/clamped title, zero clipping or dead space)
    property real dynamicVisNotchWidth: (root.isVisualizerMode || root.wasVisualizerActive)
        ? Math.max(root.compactWidthVal, Math.min(460, compactPillComp ? compactPillComp.idealVisualizerWidth : root.compactWidthVal))
        : root.compactWidthVal

    property var visualizerBars: []
    property var visualizerFrame: []
    property bool isAudioActive: false
    property bool isVisualizerActive: false

    function triggerVisualizerPopup() {
        if (!root.visualizerEnabledVal || !root.isPlaying) return;
        visPauseTimer.stop();
        root.isVisualizerActive = true;
        if (root.visualizerTimeoutVal > 0) {
            visTimeoutTimer.restart();
        }
    }

    Timer {
        id: visTimeoutTimer
        interval: root.visualizerTimeoutVal
        onTriggered: root.isVisualizerActive = false
    }

    Timer {
        id: visPauseTimer
        interval: root.visualizerPauseDelayVal
        onTriggered: root.isVisualizerActive = false
    }

    // Ear size geometry
    property real earSize: Math.max(12, Math.min(32, root.notchRadiusVal * 1.5))
    readonly property real effectiveEarSize: Math.max(0, Math.min(root.earSize, notchBox.height - notchBox.bottomLeftRadius))

    // =========================================================================
    // 2b. WALLPAPER-SYNCED AURORA & MOVING OUTER RIM STATE
    // =========================================================================
    // Configurable Aurora & Rim preferences (persisted in notch_settings.json)
    property bool auroraEnabledVal: true
    property bool auroraIdleVisibleVal: true
    property string auroraColorModeVal: "wallpaper"
    property string auroraCustomColorVal: "#0A84FF"
    property real auroraIntensityVal: 1.0
    property real auroraSpeedVal: 1.0
    property bool auroraRimEnabledVal: true
    property real auroraRimOpacityVal: 0.11
    property real auroraRimThicknessVal: 0.85
    property bool auroraCometEnabledVal: true
    property real auroraCometFlareVal: 1.0
    property bool auroraBreathEnabledVal: true
    property real auroraBreathSpeedVal: 5.5
    property bool auroraAudioReactiveVal: true
    property real auroraAudioGainVal: 1.0
    property bool auroraMotionReactiveVal: true
    property string auroraFpsModeVal: "adaptive"

    readonly property color auroraBaseSourceColor: {
        if (root.auroraColorModeVal === "custom" && root.auroraCustomColorVal !== "") {
            var c = Qt.color(root.auroraCustomColorVal);
            if (c && c.toString() !== "invalid") return c;
        }
        return Style.accent;
    }

    // Derives a rich 3-stop palette from active aurora base color (handles pastel & grayscale)
    function _deriveAuroraColor(accent, stop) {
        var c = Qt.color(accent);
        var isGray = (c.hslHue < 0 || isNaN(c.hslHue) || c.hslSaturation < 0.08);
        var h = isGray ? 0.60 : c.hslHue;
        var s = c.hslSaturation;
        var l = c.hslLightness;
        if (stop === "dark") {
            return Qt.hsla(h, isGray ? 0.08 : Math.max(0.55, Math.min(0.92, s)), 0.24, 1.0);
        }
        if (stop === "bright") {
            var hShift = (h + 0.035) % 1.0;
            return Qt.hsla(hShift, isGray ? 0.14 : Math.max(0.75, Math.min(1.0, s)), 0.58, 1.0);
        }
        // "mid": clamp pastel accents so aurora stays rich instead of washing out
        var midL = Math.max(0.40, Math.min(0.54, l * 0.68));
        return Qt.hsla(h, isGray ? 0.10 : Math.max(0.58, Math.min(0.95, s)), midL, 1.0);
    }

    property color auroraColorDark: root._deriveAuroraColor(root.auroraBaseSourceColor, "dark")
    property color auroraColorMid: root._deriveAuroraColor(root.auroraBaseSourceColor, "mid")
    property color auroraColorBright: root._deriveAuroraColor(root.auroraBaseSourceColor, "bright")
    Behavior on auroraColorDark { ColorAnimation { duration: 480; easing.type: Easing.InOutCubic } }
    Behavior on auroraColorMid { ColorAnimation { duration: 480; easing.type: Easing.InOutCubic } }
    Behavior on auroraColorBright { ColorAnimation { duration: 480; easing.type: Easing.InOutCubic } }

    // Internal plain-JS accumulator state (zero per-frame QML notify cascades)
    property var _auroraState: ({
        phase: 0.0,
        breathPhase: 0.0,
        breath: 0.5,
        audio: 0.0,
        bassAvg: 0.0,
        beat: 0.0,
        ripple: 0.0,
        motion: 0.0,
        flowX: 0.0,
        flowY: 0.0,
        wavePos: 0.5,
        prevPage: 0,
        osdPos: 0.5,
        osdPulse: 0.0,
        notifPulse: 0.0,
        prevW: 0.0,
        prevH: 0.0,
        lastWaveX: 99.0,
        lastWaveY: 99.0,
        lastWavePos: 99.0,
        lastBreath: 99.0,
        lastPulseX: 99.0,
        lastPulseY: 99.0,
        lastPulseZ: 99.0,
        lastPulseW: 99.0
    })
    property bool auroraNeedsHighRate: false

    function _stepAurora(dt) {
        var st = root._auroraState;
        var curW = notchBox.width;
        var curH = notchBox.height;
        var isMorphing = (st.prevW > 0 && st.prevH > 0 && (curW !== st.prevW || curH !== st.prevH));
        var dt60 = dt * 60.0;

        // 0. Calm ambient breathing pulse (configurable cycle speed & toggle)
        if (root.auroraBreathEnabledVal) {
            var breathOmega = 6.283185307179586 / Math.max(2.0, root.auroraBreathSpeedVal);
            st.breathPhase = (st.breathPhase + dt * breathOmega) % 6.283185307179586;
            st.breath = 0.5 - 0.5 * Math.cos(st.breathPhase);
        } else {
            st.breath = 0.0;
        }

        // 1. Multi-band audio envelope + bass transient beat detection (gated by toggle & scaled by gain)
        var targetAudio = 0.0;
        var rawBass = 0.0;
        var rawHigh = 0.0;
        var audioGain = Math.max(0.0, root.auroraAudioGainVal);
        var bars = (root.auroraAudioReactiveVal && root.isAudioActive) ? root.visualizerBars : null;
        if (bars && bars.length > 0 && audioGain > 0.01) {
            var n = bars.length;
            var bassCount = Math.max(1, Math.round(n * 0.30));
            var sumSq = 0.0;
            var bassSq = 0.0;
            var highSq = 0.0;
            for (var i = 0; i < n; i++) {
                var v = Number(bars[i]) * 0.01;
                if (!isNaN(v)) {
                    var v2 = v * v;
                    sumSq += v2;
                    if (i < bassCount) bassSq += v2;
                    else highSq += v2;
                }
            }
            targetAudio = Math.min(1.0, Math.sqrt(sumSq / n) * 1.45 * audioGain);
            rawBass = Math.min(1.0, Math.sqrt(bassSq / bassCount) * 1.35 * audioGain);
            rawHigh = Math.min(1.0, Math.sqrt(highSq / Math.max(1, n - bassCount)) * 1.50 * audioGain);
        }

        if (targetAudio > 0.0 || st.audio > 0.0) {
            var aCoeff = targetAudio > st.audio ? 0.48 : 0.16;
            var nextAudio = st.audio + (targetAudio - st.audio) * (1.0 - Math.pow(1.0 - aCoeff, dt60));
            st.audio = (nextAudio < 0.004 && targetAudio === 0.0) ? 0.0 : nextAudio;
        }

        if (rawBass > 0.0 || st.beat > 0.0 || st.bassAvg > 0.001) {
            st.bassAvg += (rawBass - st.bassAvg) * (1.0 - Math.pow(0.94, dt60));
            var bassJump = Math.max(0.0, rawBass - st.bassAvg * 1.05);
            if (bassJump > 0.16 && st.ripple > 0.45) st.ripple = 0.0;
            var targetBeat = Math.min(1.0, bassJump * 2.8 + rawBass * 0.35);
            var bCoeff = targetBeat > st.beat ? 0.62 : 0.17;
            var nextBeat = st.beat + (targetBeat - st.beat) * (1.0 - Math.pow(1.0 - bCoeff, dt60));
            st.beat = (nextBeat < 0.004 && targetBeat === 0.0) ? 0.0 : nextBeat;
            st.ripple = (st.ripple + dt * (0.95 + st.beat * 0.90)) % 1.0;
        } else {
            st.ripple = 0.0;
        }

        // 2. Signed spring-morph kinetic physics (gated by auroraMotionReactiveVal)
        var targetMotion = 0.0;
        var targetFlowY = 0.0;
        if (isMorphing && root.auroraMotionReactiveVal) {
            var safeDt = dt > 0.004 ? dt : 0.004;
            var dw = curW - st.prevW;
            var dh = curH - st.prevH;
            targetMotion = Math.min(1.0, Math.hypot(dw, dh) / (safeDt * 1600.0));
            targetFlowY = Math.max(-1.0, Math.min(1.0, dh / (safeDt * 900.0)));
        }
        st.prevW = curW;
        st.prevH = curH;

        if (targetMotion > 0.0 || st.motion > 0.0) {
            var mCoeff = targetMotion > st.motion ? 0.55 : 0.09;
            var nextMotion = st.motion + (targetMotion - st.motion) * (1.0 - Math.pow(1.0 - mCoeff, dt60));
            st.motion = (nextMotion < 0.004 && targetMotion === 0.0) ? 0.0 : nextMotion;
        }
        if (targetFlowY !== 0.0 || st.flowY !== 0.0) {
            var fyCoeff = Math.abs(targetFlowY) > Math.abs(st.flowY) ? 0.45 : 0.08;
            var nextFlowY = st.flowY + (targetFlowY - st.flowY) * (1.0 - Math.pow(1.0 - fyCoeff, dt60));
            st.flowY = Math.abs(nextFlowY) < 0.004 ? 0.0 : nextFlowY;
        }

        // Decay directional horizontal tab wave smoothly toward 0
        if (st.flowX !== 0.0) {
            st.flowX *= Math.pow(0.90, dt60);
            if (Math.abs(st.flowX) < 0.005) {
                st.flowX = 0.0;
            } else {
                st.wavePos = st.flowX > 0 ? Math.min(1.2, st.wavePos + dt * 2.4) : Math.max(-0.2, st.wavePos - dt * 2.4);
            }
        }

        // Decay OSD horizontal level glow & notification downward pulse
        if (root.isOsdActive && root.auroraMotionReactiveVal) {
            st.osdPulse = Math.max(st.osdPulse * Math.pow(0.93, dt60), 0.72);
        } else if (st.osdPulse > 0.0) {
            st.osdPulse = st.osdPulse < 0.01 ? 0.0 : st.osdPulse * Math.pow(0.86, dt60);
        }
        if (st.notifPulse > 0.0) {
            st.notifPulse = (!root.auroraMotionReactiveVal || st.notifPulse < 0.01) ? 0.0 : st.notifPulse * Math.pow(0.94, dt60);
        }

        // Dynamic phase velocity scaled by user speed multiplier
        var speedMult = Math.max(0.1, root.auroraSpeedVal);
        var speed = (0.095
            + 0.025 * st.breath
            + 0.065 * root.auroraIntensity
            + 0.28 * st.audio
            + 0.22 * rawHigh
            + 0.30 * st.beat
            + 0.30 * st.motion) * speedMult;
        st.phase = (st.phase + dt * speed) % 2.0;

        // Gentle cross-notch audio flow (bass pushes down/out, treble vs bass balance sways horizontally)
        if (st.audio > 0.04 || st.beat > 0.04) {
            var audioFlowX = Math.max(-0.45, Math.min(0.45, (rawHigh - rawBass) * 0.85));
            var audioFlowY = Math.min(0.42, st.beat * 0.55 + st.audio * 0.18);
            if (Math.abs(st.flowX) < 0.45) {
                st.flowX += (audioFlowX - st.flowX) * (1.0 - Math.pow(0.88, dt60));
            }
            if (!isMorphing) {
                st.flowY += (audioFlowY - st.flowY) * (1.0 - Math.pow(0.90, dt60));
            }
        }

        // Quantized commit: avoid unnecessary GPU uniform uploads & JS vector4d allocations
        if (Math.abs(root.auroraPhase - st.phase) >= 0.0008 || (st.phase < root.auroraPhase)) {
            root.auroraPhase = st.phase;
        }
        if (Math.abs(root.auroraAudioLevel - st.audio) >= 0.004 || (st.audio === 0.0 && root.auroraAudioLevel !== 0.0)) {
            root.auroraAudioLevel = st.audio;
        }
        if (Math.abs(root.auroraBeatLevel - st.beat) >= 0.004 || (st.beat === 0.0 && root.auroraBeatLevel !== 0.0)) {
            root.auroraBeatLevel = st.beat;
        }
        if (Math.abs(root.auroraMotionLevel - st.motion) >= 0.004 || (st.motion === 0.0 && root.auroraMotionLevel !== 0.0)) {
            root.auroraMotionLevel = st.motion;
        }
        if (Math.abs(st.lastWaveX - st.flowX) >= 0.004 || Math.abs(st.lastWaveY - st.flowY) >= 0.004
            || Math.abs(st.lastWavePos - st.wavePos) >= 0.004 || Math.abs(st.lastBreath - st.breath) >= 0.004) {
            st.lastWaveX = st.flowX;
            st.lastWaveY = st.flowY;
            st.lastWavePos = st.wavePos;
            st.lastBreath = st.breath;
            root.auroraWave = Qt.vector4d(st.flowX, st.flowY, st.wavePos, st.breath);
        }
        if (Math.abs(st.lastPulseX - st.osdPos) >= 0.004 || Math.abs(st.lastPulseY - st.osdPulse) >= 0.004
            || Math.abs(st.lastPulseZ - st.notifPulse) >= 0.004 || Math.abs(st.lastPulseW - st.ripple) >= 0.006) {
            st.lastPulseX = st.osdPos;
            st.lastPulseY = st.osdPulse;
            st.lastPulseZ = st.notifPulse;
            st.lastPulseW = st.ripple;
            root.auroraPulse = Qt.vector4d(st.osdPos, st.osdPulse, st.notifPulse, st.ripple);
        }

        // Shift dynamically between 60 FPS FrameAnimation (morph/interaction/OSD) and 30 FPS Timer
        // (collapsed audio matches CAVA's native 30 FPS stream -> zero visual loss, ~6% less CPU!)
        var highRate = isMorphing || st.motion > 0.01 || Math.abs(st.flowX) > 0.01 || st.osdPulse > 0.01 || st.notifPulse > 0.01;
        if (root.auroraNeedsHighRate !== highRate) {
            root.auroraNeedsHighRate = highRate;
        }
    }

    // Packed shader uniforms (single update per frame, shared by both ShaderEffects)
    property real auroraPhase: 0.0
    property real auroraAudioLevel: 0.0
    property real auroraBeatLevel: 0.0
    property real auroraMotionLevel: 0.0
    property vector4d auroraWave: Qt.vector4d(0.0, 0.0, 0.5, 0.5)
    property vector4d auroraPulse: Qt.vector4d(0.5, 0.0, 0.0, 0.0)
    readonly property real auroraEffectiveEar: (root.drippingEarsVal && root.effectiveEarSize > 0) ? Math.round(root.effectiveEarSize) : 0.0
    readonly property real auroraRimPad: 16.0
    readonly property bool auroraIsActiveState: (root.isExpanded || root.isAnyDrawerOpen || root.isOsdActive || root.isWorkspaceActive || root.isVisualizerMode)
    readonly property real auroraIdleFadeTarget: (root.auroraEnabledVal && (root.auroraIdleVisibleVal || root.auroraIsActiveState)) ? 1.0 : 0.0
    property real auroraIdleFade: root.auroraIdleFadeTarget
    Behavior on auroraIdleFade {
        NumberAnimation { duration: 320; easing.type: Easing.OutQuad }
    }
    readonly property bool auroraShaderVisible: root.auroraEnabledVal && root.auroraIdleFade > 0.005
    readonly property vector4d auroraCfgVec: Qt.vector4d(
        root.auroraIntensityVal * root.auroraIdleFade,
        root.auroraRimEnabledVal ? 1.0 : 0.0,
        root.auroraRimOpacityVal,
        root.auroraRimThicknessVal
    )
    readonly property vector4d auroraCometVec: Qt.vector4d(
        root.auroraCometEnabledVal ? 1.0 : 0.0,
        root.auroraCometFlareVal * root.auroraIdleFade,
        1.0,
        1.0
    )

    readonly property real auroraTargetIntensity: (root.isExpanded || root.isAnyDrawerOpen || root.isOsdActive || root.isWorkspaceActive)
        ? 1.0
        : (root.isVisualizerMode ? 0.55 : 0.0)
    property real auroraIntensity: root.auroraTargetIntensity
    Behavior on auroraIntensity {
        NumberAnimation { duration: 280; easing.type: Easing.OutQuad }
    }

    // Two-gear pacing: 60 FPS FrameAnimation during interactions/60fps mode; 30 FPS Timer matches CAVA when collapsed
    readonly property bool _useFrameAnim: root.auroraShaderVisible && (root.auroraFpsModeVal === "60" || (root.auroraFpsModeVal !== "30" && (root.auroraNeedsHighRate || root.isExpanded || root.isAnyDrawerOpen || root.isOsdActive || root.isWorkspaceActive)))

    FrameAnimation {
        id: auroraAnim
        running: root._useFrameAnim
        onTriggered: root._stepAurora(Math.min(frameTime, 0.05))
    }

    Timer {
        id: auroraCalmTimer
        interval: (root.auroraFpsModeVal === "30" || root.isAudioActive) ? 33 : 60
        repeat: true
        running: root.auroraShaderVisible && !root._useFrameAnim
        onTriggered: root._stepAurora(interval * 0.001)
    }

    // =========================================================================
    // 3. HARDWARE LEVELS & HYPRLAND WORKSPACES
    // =========================================================================

    property int volumeLevel: 50
    property bool volumeMuted: false
    property int micLevel: 50
    property bool micMuted: false
    property int brightnessLevel: 50
    property int batteryLevel: 100
    property string batteryStatus: "Discharging"

    // Hyprland Active & Occupied Workspaces
    property int activeWorkspace: 1
    property var occupiedWorkspaces: [1]
    property bool isWorkspaceActive: false

    // Workspace Dot Stretch Handle Physics
    property real targetHandleX: 0
    property real handleLeft: 0
    property real handleRight: 0
    property real singleHandleX: 0

    Behavior on targetHandleX {
        SpringAnimation { spring: root.tabSpringTension; damping: root.tabSpringDamping; epsilon: 0.1 }
    }
    Behavior on singleHandleX {
        SpringAnimation { spring: root.tabSpringTension; damping: root.tabSpringDamping; epsilon: 0.1 }
    }
    Behavior on handleLeft {
        SpringAnimation { spring: root.tabSpringTension * 0.9; damping: root.tabSpringDamping * 1.05; epsilon: 0.1 }
    }
    Behavior on handleRight {
        SpringAnimation { spring: root.tabSpringTension * 1.1; damping: root.tabSpringDamping * 0.95; epsilon: 0.1 }
    }

    function updateHandlePosition(wsNum) {
        var targetX = 2 + (wsNum - 1) * 22;
        root.targetHandleX = targetX;
        root.singleHandleX = targetX;
        root.handleLeft = targetX;
        root.handleRight = targetX + 16;
    }

    function handleWorkspaceChange(wsNum) {
        if (!isNaN(wsNum) && wsNum > 0 && wsNum <= 10) {
            root.activeWorkspace = wsNum;
            root.updateHandlePosition(wsNum);
            root.refreshOccupied();
            if (root.workspaceOverlayVal && !root.isExpanded && !root.isOsdActive && !root.isNotifMenuOpen) {
                root.isWorkspaceActive = true;
                workspaceDismissTimer.restart();
            }
        }
    }

    Timer {
        id: workspaceDismissTimer
        interval: root.workspaceTimeoutVal
        onTriggered: root.isWorkspaceActive = false
    }

    onIsWorkspaceActiveChanged: {
        if (!root.isWorkspaceActive && !root.isExpanded && root.visualizerEnabledVal && root.isPlaying) {
            visRestartTimer.restart();
        }
    }

    onIsOsdActiveChanged: {
        if (!root.isOsdActive && !root.isExpanded && root.visualizerEnabledVal && root.isPlaying) {
            visRestartTimer.restart();
        }
    }

    Connections {
        target: Hyprland

        function onFocusedWorkspaceChanged() {
            if (Hyprland.focusedWorkspace) {
                root.handleWorkspaceChange(Hyprland.focusedWorkspace.id);
            }
        }

        function onRawEvent(event) {
            if (!event) return;
            var name = event.name;
            var data = event.data;
            if (name === "workspace" || name === "focusedmon" || name === "workspacev2") {
                var wsNum = parseInt(data);
                if (isNaN(wsNum) && typeof data === "string" && data.indexOf(",") !== -1) {
                    var parts = data.split(",");
                    wsNum = parseInt(parts[0]);
                    if (isNaN(wsNum) && parts.length > 1) wsNum = parseInt(parts[1]);
                }
                if (!isNaN(wsNum) && wsNum > 0 && wsNum <= 10) {
                    root.handleWorkspaceChange(wsNum);
                }
            } else if (name === "createworkspace" || name === "destroyworkspace" || name === "movewindow" || name === "openwindow" || name === "closewindow" || name === "createworkspacev2" || name === "destroyworkspacev2") {
                root.refreshOccupied();
            }
        }
    }

    Process {
        id: occupiedWorkspacesProc
        command: ["hyprctl", "workspaces", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var data = JSON.parse(this.text);
                    var occ = [];
                    for (var i = 0; i < data.length; i++) {
                        var id = data[i].id;
                        if (id > 0 && id <= 10) occ.push(id);
                    }
                    root.occupiedWorkspaces = occ;
                } catch (e) {}
            }
        }
    }

    Process {
        id: wsSwitchProc
        command: []
    }

    function refreshOccupied() {
        if (!occupiedWorkspacesProc.running) occupiedWorkspacesProc.running = true;
    }

    // =========================================================================
    // 4. NOTIFICATION & REAPER DATA (computed directly so drawer stays lazy!)
    // =========================================================================

    readonly property int notifCount: root.notifModel ? root.notifModel.count : 0
    readonly property int notifStackChrome: 60
    readonly property int notifStackMaxHeight: 450
    readonly property int notifStackEmptyHeight: 130
    readonly property int notifStackHeight: notifHistoryComp
        ? notifHistoryComp.notifStackHeight
        : (root.notifCount > 0 ? Math.min(root.notifStackMaxHeight, root.notifStackChrome + (root.notifCount * 60) - 4) : root.notifStackEmptyHeight)

    // Spring Constants (aligned with Style.qml tokens)
    property real expandSpringTension: Style.springExpandTension
    property real expandSpringDamping: Style.springExpandDamping
    property real tabSpringTension: Style.springTabTension
    property real tabSpringDamping: Style.springTabDamping

    // =========================================================================
    // 5. SETTINGS LOADING & CLOCK PROCESSES
    // =========================================================================

    Process {
        id: loadNotchSettingsProc
        command: ["python3", Quickshell.shellDir + "/scripts/notch/get_notch_settings.py"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var data = JSON.parse(this.text);
                    if (data.auto_close !== undefined) root.autoCloseDelay = data.auto_close;
                    if (data.compact_width !== undefined) root.compactWidthVal = data.compact_width;
                    if (data.expanded_height !== undefined) root.expandedHeightVal = data.expanded_height;
                    if (data.bottom_radius !== undefined) { root.notchRadiusVal = data.bottom_radius; Style.bottomRadius = data.bottom_radius; }
                    if (data.dripping_ears !== undefined) root.drippingEarsVal = data.dripping_ears;
                    if (data.workspace_overlay !== undefined) root.workspaceOverlayVal = data.workspace_overlay;
                    if (data.workspace_timeout !== undefined) root.workspaceTimeoutVal = data.workspace_timeout;
                    if (data.ws_anim_type !== undefined) root.wsAnimType = data.ws_anim_type;
                    if (data.button_anims !== undefined) root.buttonAnimsVal = data.button_anims;
                    if (data.button_speed !== undefined) root.buttonSpeedVal = data.button_speed;
                    if (data.visualizer_enabled !== undefined) root.visualizerEnabledVal = data.visualizer_enabled;
                    if (data.visualizer_style !== undefined) root.visualizerStyleVal = data.visualizer_style;
                    if (data.visualizer_height !== undefined) root.visualizerHeightVal = data.visualizer_height;
                    if (data.visualizer_timeout !== undefined) root.visualizerTimeoutVal = data.visualizer_timeout;
                    if (data.visualizer_bar_count !== undefined) root.visualizerBarCountVal = data.visualizer_bar_count;
                    if (data.visualizer_wave_width !== undefined) root.visualizerWaveWidthVal = data.visualizer_wave_width;
                    if (data.visualizer_pulsar_scale !== undefined) root.visualizerPulsarScaleVal = data.visualizer_pulsar_scale;
                    if (data.visualizer_pause_delay !== undefined) root.visualizerPauseDelayVal = data.visualizer_pause_delay;
                    if (data.expand_tension !== undefined) root.expandSpringTension = data.expand_tension;
                    if (data.expand_damping !== undefined) root.expandSpringDamping = data.expand_damping;
                    if (data.tab_tension !== undefined) root.tabSpringTension = data.tab_tension;
                    if (data.tab_damping !== undefined) root.tabSpringDamping = data.tab_damping;
                    if (data.stats_interval !== undefined) root.sysStatsIntervalVal = data.stats_interval;
                    if (data.osd_timeout !== undefined) root.osdTimeoutVal = data.osd_timeout;
                    if (data.clock_format !== undefined) root.clockFormatVal = data.clock_format;
                    if (data.clock_font_size !== undefined) root.clockFontSizeVal = data.clock_font_size;
                    if (data.battery_warning_threshold !== undefined) root.batteryWarningThresholdVal = data.battery_warning_threshold;
                    if (data.wallpaper_dir !== undefined) root.wallpaperDirVal = data.wallpaper_dir;
                    if (data.highlight_anim_type !== undefined) root.highlightAnimTypeVal = data.highlight_anim_type;
                    if (data.highlight_spring_tension !== undefined) root.highlightSpringTensionVal = data.highlight_spring_tension;
                    if (data.highlight_spring_damping !== undefined) root.highlightSpringDampingVal = data.highlight_spring_damping;
                    if (data.grid_anim_duration !== undefined) root.gridAnimDurationVal = data.grid_anim_duration;
                    if (data.aurora_enabled !== undefined) root.auroraEnabledVal = data.aurora_enabled;
                    if (data.aurora_idle_visible !== undefined) root.auroraIdleVisibleVal = data.aurora_idle_visible;
                    if (data.aurora_color_mode !== undefined) root.auroraColorModeVal = data.aurora_color_mode;
                    if (data.aurora_custom_color !== undefined) root.auroraCustomColorVal = data.aurora_custom_color;
                    if (data.aurora_intensity !== undefined) root.auroraIntensityVal = data.aurora_intensity;
                    if (data.aurora_speed !== undefined) root.auroraSpeedVal = data.aurora_speed;
                    if (data.aurora_rim_enabled !== undefined) root.auroraRimEnabledVal = data.aurora_rim_enabled;
                    if (data.aurora_rim_opacity !== undefined) root.auroraRimOpacityVal = data.aurora_rim_opacity;
                    if (data.aurora_rim_thickness !== undefined) root.auroraRimThicknessVal = data.aurora_rim_thickness;
                    if (data.aurora_comet_enabled !== undefined) root.auroraCometEnabledVal = data.aurora_comet_enabled;
                    if (data.aurora_comet_flare !== undefined) root.auroraCometFlareVal = data.aurora_comet_flare;
                    if (data.aurora_breath_enabled !== undefined) root.auroraBreathEnabledVal = data.aurora_breath_enabled;
                    if (data.aurora_breath_speed !== undefined) root.auroraBreathSpeedVal = data.aurora_breath_speed;
                    if (data.aurora_audio_reactive !== undefined) root.auroraAudioReactiveVal = data.aurora_audio_reactive;
                    if (data.aurora_audio_gain !== undefined) root.auroraAudioGainVal = data.aurora_audio_gain;
                    if (data.aurora_motion_reactive !== undefined) root.auroraMotionReactiveVal = data.aurora_motion_reactive;
                    if (data.aurora_fps_mode !== undefined) root.auroraFpsModeVal = data.aurora_fps_mode;
                    if (data.bottom_glow_enabled !== undefined) root.bottomGlowEnabledVal = data.bottom_glow_enabled;
                    if (data.bottom_glow_height !== undefined) root.bottomGlowHeightVal = data.bottom_glow_height;
                    if (data.bottom_glow_opacity !== undefined) root.bottomGlowOpacityVal = data.bottom_glow_opacity;
                    if (data.bottom_glow_sensitivity !== undefined) root.bottomGlowSensitivityVal = data.bottom_glow_sensitivity;
                    if (data.bottom_glow_60fps !== undefined) root.bottomGlow60FpsVal = data.bottom_glow_60fps;
                } catch (e) {
                    console.log("Error loading notch settings:", e);
                }
            }
        }
    }

    function refreshNotchSettings() {
        loadNotchSettingsProc.running = true;
    }

    property string timeStr: ""
    function updateClock() {
        var now = new Date();
        root.timeStr = Qt.formatDateTime(now, root.clockFormatVal);
        // Align next tick to exact minute boundary (60x fewer wakeups than 1s polling)
        var msToNextMin = 60000 - (now.getSeconds() * 1000 + now.getMilliseconds()) + 60;
        clockTimer.interval = Math.max(500, msToNextMin);
        clockTimer.restart();
    }

    onClockFormatValChanged: updateClock()

    Timer {
        id: clockTimer
        interval: 60000
        running: true
        repeat: false
        onTriggered: root.updateClock()
    }

    Timer {
        id: autoCloseTimer
        interval: root.autoCloseDelay
        running: false
        repeat: false
        onTriggered: {
            if (root.isExpanded && !root.isAnyDrawerOpen && !root.isWifiPasswordPromptOpen) {
                root.isExpanded = false;
            }
        }
    }

    // =========================================================================
    // 6. AUDIO VISUALIZER & HARDWARE STATE MONITORS
    // =========================================================================

    readonly property bool needsAudioStream: root.visualizerEnabledVal || (root.auroraEnabledVal && root.auroraAudioReactiveVal) || root.bottomGlowEnabledVal

    Process {
        id: visualizerProc
        command: ["python3", Quickshell.shellDir + "/scripts/notch/stream_audio_visualizer.py"]
        // Keep live audio stream running when either compact visualizer or audio-reactive Aurora is enabled
        running: root.needsAudioStream
        onRunningChanged: {
            if (!running) {
                root.isAudioActive = false;
                root.isVisualizerActive = false;
                root.visualizerBars = [];
                root.visualizerFrame = [];
            }
        }
        onExited: function(exitCode, exitStatus) {
            if (root.needsAudioStream) {
                visRestartTimer.restart();
            }
        }
        stdout: SplitParser {
            onRead: function(data) {
                try {
                    var obj = JSON.parse(data.trim());
                    if (obj.bars) {
                        var isAct = obj.active === true;
                        // Avoid silent-frame array churn & notify cascades across QML bindings
                        if (isAct || root.isAudioActive) {
                            root.visualizerBars = obj.bars;
                            if (root.showVisualizer || root.isVisualizerActive) {
                                root.visualizerFrame = obj.bars;
                            }
                        }
                        if (isAct) {
                            root.isAudioActive = true;
                            root.triggerVisualizerPopup();
                        } else if (root.isAudioActive) {
                            root.isAudioActive = false;
                            visPauseTimer.restart();
                        }
                    }
                } catch (e) {}
            }
        }
    }

    Timer {
        id: visRestartTimer
        interval: 150
        repeat: false
        onTriggered: {
            if (root.needsAudioStream) {
                visualizerProc.running = Qt.binding(function() {
                    return root.needsAudioStream;
                });
            } else {
                visualizerProc.running = false;
            }
        }
    }

    onVisualizerBarCountValChanged: {
        if (visualizerProc.running) {
            visualizerProc.running = false;
            visRestartTimer.restart();
        }
    }

    property int sysStatsIntervalVal: 2000
    property int cpuUsage: 0
    property var cpuHistory: [22, 28, 30, 26, 35, 29, 33]
    property int ramUsage: 0
    property var ramHistory: [46, 48, 47, 49, 48, 50, 49]
    property int diskUsage: 0
    property real netRxSpeed: 0
    property real netTxSpeed: 0
    property var netHistory: [12, 18, 8, 25, 14, 30, 20]
    property var _sysPrev: ({ t: 0, cpuTotal: 0, cpuIdle: 0, rx: 0, tx: 0 })

    // Native in-process kernel telemetry (zero Python forks per tick)
    FileView { id: procStatFile; path: "/proc/stat"; blockLoading: true; preload: false }
    FileView { id: procMemFile; path: "/proc/meminfo"; blockLoading: true; preload: false }
    FileView { id: procNetFile; path: "/proc/net/dev"; blockLoading: true; preload: false }

    function _parseProcStat() {
        procStatFile.reload();
        procStatFile.waitForJob();
        var txt = procStatFile.text();
        if (!txt) return null;
        var nl = txt.indexOf("\n");
        var line = nl >= 0 ? txt.substring(0, nl) : txt;
        var parts = line.trim().split(/\s+/);
        if (parts.length < 5) return null;
        var total = 0;
        for (var i = 1; i < parts.length; i++) {
            var v = parseFloat(parts[i]);
            if (!isNaN(v)) total += v;
        }
        var idle = (parseFloat(parts[4]) || 0) + (parseFloat(parts[5]) || 0);
        return { total: total, idle: idle };
    }

    function _parseProcMem() {
        procMemFile.reload();
        procMemFile.waitForJob();
        var txt = procMemFile.text();
        if (!txt) return -1;
        var total = 0, avail = -1, free = 0, buffers = 0, cached = 0;
        var lines = txt.split("\n");
        for (var i = 0; i < lines.length; i++) {
            var l = lines[i];
            if (l.startsWith("MemTotal:")) total = parseFloat(l.substring(9)) || 0;
            else if (l.startsWith("MemAvailable:")) avail = parseFloat(l.substring(13)) || 0;
            else if (l.startsWith("MemFree:")) free = parseFloat(l.substring(8)) || 0;
            else if (l.startsWith("Buffers:")) buffers = parseFloat(l.substring(8)) || 0;
            else if (l.startsWith("Cached:")) cached = parseFloat(l.substring(7)) || 0;
            if (total > 0 && avail >= 0) break;
        }
        if (total <= 0) return -1;
        if (avail < 0) avail = free + buffers + cached;
        return Math.max(0, Math.min(100, Math.floor(((total - avail) / total) * 100)));
    }

    function _parseProcNet() {
        procNetFile.reload();
        procNetFile.waitForJob();
        var txt = procNetFile.text();
        if (!txt) return null;
        var rx = 0, tx = 0;
        var lines = txt.split("\n");
        for (var i = 2; i < lines.length; i++) {
            var line = lines[i];
            var colon = line.indexOf(":");
            if (colon < 0) continue;
            var iface = line.substring(0, colon).trim();
            if (iface === "lo" || iface === "") continue;
            var cols = line.substring(colon + 1).trim().split(/\s+/);
            if (cols.length >= 9) {
                rx += parseFloat(cols[0]) || 0;
                tx += parseFloat(cols[8]) || 0;
            }
        }
        return { rx: rx, tx: tx };
    }

    function sampleSystemStats() {
        var nowMs = Date.now();
        var cpuS = root._parseProcStat();
        var netS = root._parseProcNet();
        var ramPct = root._parseProcMem();
        if (ramPct >= 0) {
            root.ramUsage = ramPct;
            var ramArr = root.ramHistory.slice();
            ramArr.push(ramPct);
            if (ramArr.length > 20) ramArr.shift();
            root.ramHistory = ramArr;
        }
        if (!cpuS || !netS) return;

        var prev = root._sysPrev;
        var dt = (nowMs - prev.t) * 0.001;
        if (prev.t > 0 && dt >= 0.1 && dt <= 15.0) {
            var totalDiff = cpuS.total - prev.cpuTotal;
            var idleDiff = cpuS.idle - prev.cpuIdle;
            if (totalDiff > 0) {
                root.cpuUsage = Math.max(0, Math.min(100, Math.floor((1.0 - (idleDiff / totalDiff)) * 100)));
                var cpuArr = root.cpuHistory.slice();
                cpuArr.push(root.cpuUsage);
                if (cpuArr.length > 20) cpuArr.shift();
                root.cpuHistory = cpuArr;
            }
            if (netS.rx >= prev.rx && netS.tx >= prev.tx) {
                root.netRxSpeed = Math.floor((netS.rx - prev.rx) / dt);
                root.netTxSpeed = Math.floor((netS.tx - prev.tx) / dt);
                var netArr = root.netHistory.slice();
                var netNorm = Math.min(100, Math.round((root.netRxSpeed + root.netTxSpeed) / (1024 * 1024) * 10));
                netArr.push(netNorm);
                if (netArr.length > 20) netArr.shift();
                root.netHistory = netArr;
            }
        } else {
            // Fast 200ms second sample on initial Stats open so real CPU/Net appear immediately
            sysInitDeltaTimer.restart();
        }
        prev.t = nowMs;
        prev.cpuTotal = cpuS.total;
        prev.cpuIdle = cpuS.idle;
        prev.rx = netS.rx;
        prev.tx = netS.tx;
    }

    function refreshStatsTab() {
        root.sampleSystemStats();
        if (!diskUsageProc.running) diskUsageProc.running = true;
    }

    Timer {
        id: sysInitDeltaTimer
        interval: 200
        repeat: false
        onTriggered: if (root.isExpanded && root.currentPage === 3) root.sampleSystemStats()
    }

    Timer {
        id: sysStatsTimer
        interval: root.sysStatsIntervalVal
        repeat: true
        running: root.isExpanded && root.currentPage === 3
        onTriggered: root.sampleSystemStats()
    }

    // One-shot disk usage check on Stats tab open, refreshed every 60s while visible
    Process {
        id: diskUsageProc
        command: ["df", "-P", "/"]
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = this.text.trim().split("\n");
                if (lines.length >= 2) {
                    var cols = lines[1].trim().split(/\s+/);
                    if (cols.length >= 5) {
                        var pct = parseInt(cols[4], 10);
                        if (!isNaN(pct)) root.diskUsage = Math.max(0, Math.min(100, pct));
                    }
                }
            }
        }
    }

    Timer {
        id: diskPollTimer
        interval: 60000
        repeat: true
        running: root.isExpanded && root.currentPage === 3
        onTriggered: if (!diskUsageProc.running) diskUsageProc.running = true
    }

    // =========================================================================
    // 7. SUB-MENU DRAWER STATES & CONTROLS
    // =========================================================================

    property bool isWifiMenuOpen: false
    property bool isBluetoothMenuOpen: false
    property bool isNotifMenuOpen: false
    property bool notifMenuAutoOpened: false
    readonly property bool grabsFocus: root.isExpanded || root.isNotifMenuOpen || root.isPowerMenuOpen || root.isWifiMenuOpen || root.isBluetoothMenuOpen || root.isAudioMenuOpen

    // Unified drawer state tracking for organic motion transitions
    readonly property bool isAnyDrawerOpen: root.isPowerMenuOpen || root.isWifiMenuOpen || root.isBluetoothMenuOpen || root.isNotifMenuOpen || root.isAudioMenuOpen
    property bool isReturningFromDrawer: false
    property bool isDrawerClosing: false


    onIsAnyDrawerOpenChanged: {
        if (!root.isAnyDrawerOpen) {
            root.isDrawerClosing = true;
            drawerCloseGuardTimer.restart();
            if (root.isExpanded) {
                root.isReturningFromDrawer = true;
                drawerReturnTimer.restart();
            }
        } else {
            root.isDrawerClosing = false;
            root.isReturningFromDrawer = false;
            drawerCloseGuardTimer.stop();
            drawerReturnTimer.stop();
        }
    }

    Timer {
        id: drawerReturnTimer
        interval: 420
        repeat: false
        onTriggered: root.isReturningFromDrawer = false
    }

    Timer {
        id: drawerCloseGuardTimer
        interval: 420
        repeat: false
        onTriggered: root.isDrawerClosing = false
    }


    property bool wifiPower: true
    property string wifiActiveSsid: ""
    property var wifiNetworks: []
    property bool btPower: false
    property var btDevices: []

    property bool isWifiPasswordPromptOpen: false
    property string wifiPromptSsid: ""
    property string wifiPasswordText: ""
    property bool showWifiPassword: false

    Process {
        id: wifiStatusProc
        command: ["python3", Quickshell.shellDir + "/scripts/network/manage_wifi.py", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var data = JSON.parse(this.text);
                    root.wifiPower = data && data.power !== undefined ? data.power : false;
                    root.wifiActiveSsid = (data && data.active) || "";
                    if (data && data.networks) root.wifiNetworks = data.networks;
                } catch (e) {}
            }
        }
    }

    Process {
        id: btStatusProc
        command: ["python3", Quickshell.shellDir + "/scripts/network/manage_bluetooth.py", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var data = JSON.parse(this.text);
                    root.btPower = data && data.power !== undefined ? data.power : false;
                    root.btDevices = (data && data.devices) || [];
                } catch (e) {}
            }
        }
    }

    // Auto-discovered sysfs paths (100% portable, resolved once at startup)
    property string _backlightDir: ""
    property real _backlightMax: 0
    property string _batteryDir: ""

    Process {
        id: hwPathDiscoverProc
        running: true
        command: ["sh", "-c", "bl=$(ls -d /sys/class/backlight/* 2>/dev/null | head -n1); bat=$(ls -d /sys/class/power_supply/BAT* 2>/dev/null | head -n1); if [ -z \"$bat\" ]; then for p in /sys/class/power_supply/*; do [ \"$(cat \"$p/type\" 2>/dev/null)\" = \"Battery\" ] && { bat=\"$p\"; break; }; done; fi; printf '%s|%s\\n' \"$bl\" \"$bat\""]
        stdout: StdioCollector {
            onStreamFinished: {
                var raw = this.text.trim();
                var sep = raw.indexOf("|");
                if (sep >= 0) {
                    root._backlightDir = raw.substring(0, sep);
                    root._batteryDir = raw.substring(sep + 1);
                    if (root._backlightDir !== "") {
                        blMaxFile.reload();
                        blMaxFile.waitForJob();
                        var mx = parseFloat(blMaxFile.text().trim());
                        if (!isNaN(mx) && mx > 0) root._backlightMax = mx;
                    }
                    root.refreshSysfsLevels();
                }
            }
        }
    }

    // Native in-process FileView reads for backlight & battery (zero forks)
    FileView { id: blCurFile; path: root._backlightDir !== "" ? root._backlightDir + "/brightness" : ""; blockLoading: true; preload: false }
    FileView { id: blMaxFile; path: root._backlightDir !== "" ? root._backlightDir + "/max_brightness" : ""; blockLoading: true; preload: false }
    FileView { id: batCapFile; path: root._batteryDir !== "" ? root._batteryDir + "/capacity" : ""; blockLoading: true; preload: false }
    FileView { id: batStatFile; path: root._batteryDir !== "" ? root._batteryDir + "/status" : ""; blockLoading: true; preload: false }

    function refreshSysfsLevels() {
        if (root._backlightDir !== "" && root._backlightMax > 0) {
            blCurFile.reload();
            blCurFile.waitForJob();
            var cur = parseFloat(blCurFile.text().trim());
            if (!isNaN(cur)) {
                root.brightnessLevel = Math.max(0, Math.min(100, Math.round((cur / root._backlightMax) * 100)));
            }
        }
        if (root._batteryDir !== "") {
            batCapFile.reload();
            batStatFile.reload();
            batCapFile.waitForJob();
            batStatFile.waitForJob();
            var cap = parseInt(batCapFile.text().trim(), 10);
            if (!isNaN(cap)) {
                root.batteryLevel = Math.max(0, Math.min(100, cap));
            }
            var st = batStatFile.text().trim();
            if (st !== "") root.batteryStatus = st;
        }
    }

    function _parseWpctl(out) {
        if (!out) return null;
        var muted = out.indexOf("[MUTED]") !== -1;
        var parts = out.trim().split(/\s+/);
        for (var i = 0; i < parts.length; i++) {
            var v = parseFloat(parts[i]);
            if (!isNaN(v)) {
                return { level: Math.round(v * 100), muted: muted };
            }
        }
        return null;
    }

    // Direct parallel wpctl queries (zero Python interpreter startup overhead)
    Process {
        id: wpctlVolProc
        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"]
        stdout: StdioCollector {
            onStreamFinished: {
                var res = root._parseWpctl(this.text);
                if (res) {
                    root.volumeLevel = res.level;
                    root.volumeMuted = res.muted;
                }
            }
        }
    }

    Process {
        id: wpctlMicProc
        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SOURCE@"]
        stdout: StdioCollector {
            onStreamFinished: {
                var res = root._parseWpctl(this.text);
                if (res) {
                    root.micLevel = res.level;
                    root.micMuted = res.muted;
                }
            }
        }
    }

    Timer {
        id: devicePollTimer
        interval: (root.isExpanded || root.isOsdActive || root.isAudioMenuOpen) ? 8000 : 30000
        repeat: true
        running: true
        onTriggered: root.refreshDeviceLevels()
    }

    function refreshDeviceLevels() {
        root.refreshSysfsLevels();
        if (!wpctlVolProc.running) wpctlVolProc.running = true;
        if (!wpctlMicProc.running) wpctlMicProc.running = true;
    }

    // Power Menu State
    property bool isPowerMenuOpen: false
    property int powerSelectedIndex: 0
    property bool isPowerConfirming: false
    property int powerCountdown: 5
    property string pendingPowerCmd: ""
    property string pendingPowerTitle: ""

    // Lazy Tab Lifecycle Management
    property bool wallsTabAlive: false
    property bool appsTabAlive: false

    onCurrentPageChanged: {
        var st = root._auroraState;
        var dir = root.currentPage >= st.prevPage ? 1.0 : -1.0;
        st.prevPage = root.currentPage;
        if (root.isExpanded && root.auroraMotionReactiveVal) {
            st.motion = Math.max(st.motion, 0.72);
            st.flowX = dir;
            st.wavePos = dir > 0 ? 0.0 : 1.0;
        }
        if (root.currentPage === 1) {
            appsUnloadTimer.stop();
            root.appsTabAlive = true;
        } else if (root.currentPage === 2) {
            wallsUnloadTimer.stop();
            root.wallsTabAlive = true;
        } else if (root.currentPage === 3) {
            root.refreshStatsTab();
        }
        if (root.currentPage !== 1 && root.appsTabAlive) appsUnloadTimer.restart();
        if (root.currentPage !== 2 && root.wallsTabAlive) wallsUnloadTimer.restart();
    }

    Timer {
        id: wallsUnloadTimer
        interval: 5000
        onTriggered: root.wallsTabAlive = false
    }

    Timer {
        id: appsUnloadTimer
        interval: 5000
        onTriggered: root.appsTabAlive = false
    }

    // =========================================================================
    // 8. WALLUST COLOR INTEGRATION & WALLPAPER APPLICATION
    // =========================================================================

    property string pendingWallpaperPath: ""

    Process {
        id: applyWallpaperProc
        onRunningChanged: {
            if (!running) {
                root.refreshAccent();
                if (root.pendingWallpaperPath !== "") {
                    delayedWallpaperTimer.restart();
                }
            }
        }
        stdout: SplitParser {
            onRead: function(data) {
                var line = data.trim();
                if (line === "PALETTE_READY") {
                    root.refreshAccent();
                }
            }
        }
    }

    Timer {
        id: delayedWallpaperTimer
        interval: 500
        repeat: false
        onTriggered: {
            if (root.pendingWallpaperPath !== "" && !applyWallpaperProc.running) {
                var targetPath = root.pendingWallpaperPath;
                root.pendingWallpaperPath = "";
                applyWallpaperProc.command = ["bash", Quickshell.shellDir + "/scripts/desktop/apply_wallpaper.sh", targetPath];
                applyWallpaperProc.running = true;
            }
        }
    }

    function handleWallpaperSelected(path) {
        if (!applyWallpaperProc.running) {
            applyWallpaperProc.command = ["bash", Quickshell.shellDir + "/scripts/desktop/apply_wallpaper.sh", path];
            applyWallpaperProc.running = true;
        } else {
            root.pendingWallpaperPath = path;
        }
    }

    // Dynamic Wallust Accent fetcher
    Process {
        id: wallustAccentProc
        command: ["bash", Quickshell.shellDir + "/scripts/desktop/get_wallust_colors.sh"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var c = this.text.trim();
                if (c && c.startsWith("#")) {
                    Style.accent = c;
                    // Sync Hyprland window border to the new accent
                    var aarrggbb = "ff" + c.substring(1).toLowerCase();
                    borderColorSyncProc.running = false;
                    borderColorSyncProc.command = [
                        "bash",
                        Quickshell.shellDir + "/scripts/hyprland/set_hypr_option.sh",
                        "active_border",
                        aarrggbb
                    ];
                    borderColorSyncProc.running = true;
                }
            }
        }
    }

    // Sync Hyprland window border to wallust accent
    Process {
        id: borderColorSyncProc
        stdout: StdioCollector {}
    }

    function refreshAccent() {
        wallustAccentProc.running = false;
        wallustAccentProc.running = true;
    }

    // MPRIS Media properties
    property int _mprisTrigger: 0
    property bool cameraActive: false

    Instantiator {
        id: mprisInstantiator
        model: Mpris.players
        onObjectAdded: function(index, object) {
            root._mprisTrigger++;
        }
        onObjectRemoved: function(index, object) {
            root._mprisTrigger++;
        }
        delegate: Connections {
            target: modelData
            function onPlaybackStateChanged() {
                root._mprisTrigger++;
            }
            function onTrackTitleChanged() {
                root._mprisTrigger++;
            }
            function onLengthChanged() {
                root._mprisTrigger++;
            }
            function onMetadataChanged() {
                root._mprisTrigger++;
            }
        }
    }

    property var activePlayer: {
        var _trigger = root._mprisTrigger;
        var _count = mprisInstantiator.count;
        var players = Mpris.players.values;
        if (!players || players.length === 0) return null;
        for (var i = 0; i < players.length; i++) {
            if (players[i] && players[i].playbackState === MprisPlaybackState.Playing) return players[i];
        }
        return (players.length > 0 && players[0]) ? players[0] : null;
    }
    property string trackTitle: activePlayer && activePlayer.trackTitle ? activePlayer.trackTitle : "No Media Playing"
    property string trackArtist: activePlayer && activePlayer.trackArtist ? activePlayer.trackArtist : "Top Notch"
    property bool isPlaying: activePlayer ? (activePlayer.playbackState === MprisPlaybackState.Playing) : false
    onIsPlayingChanged: {
        if (!root.isPlaying) {
            visRestartTimer.stop();
            visualizerProc.running = false;
            root.isAudioActive = false;
            root.isVisualizerActive = false;
            root.visualizerBars = [];
            root.visualizerFrame = [];
        } else if (root.visualizerEnabledVal && !root.isExpanded && !root.isOsdActive && !root.isNotifMenuOpen && !root.isWorkspaceActive) {
            visRestartTimer.restart();
        }
    }
    property real trackPosition: activePlayer && activePlayer.position ? activePlayer.position : 0
    property real trackLength: {
        var _trigger = root._mprisTrigger;
        if (!activePlayer) return 0;
        if (activePlayer.length !== undefined && activePlayer.length > 0) {
            var len = activePlayer.length;
            return (len > 100000) ? (len / 1000000.0) : len;
        }
        if (activePlayer.metadata && activePlayer.metadata["mpris:length"] !== undefined) {
            var mLen = parseFloat(activePlayer.metadata["mpris:length"]);
            if (!isNaN(mLen) && mLen > 0) {
                return (mLen > 100000) ? (mLen / 1000000.0) : mLen;
            }
        }
        return 0;
    }

    onActivePlayerChanged: {
        if (activePlayer) {
            root.trackPosition = activePlayer.position;
        } else {
            root.trackPosition = 0;
        }
    }

    // Continuously update track position while media is playing
    Timer {
        id: trackPosTimer
        interval: 500
        running: root.isPlaying && root.isExpanded && root.currentPage === 0
        repeat: true
        onTriggered: {
            if (mediaControllerComp && mediaControllerComp.isSeeking) return;
            if (root.activePlayer && root.activePlayer.position !== undefined) {
                root.trackPosition = root.activePlayer.position;
            }
        }
    }

    // =========================================================================
    // 9. LIFECYCLE & SIGNALS & KEYBOARD HANDLER
    // =========================================================================

    signal openFullSettings()

    Component.onCompleted: {
        refreshNotchSettings();
        updateClock();
        if (Hyprland.focusedWorkspace) {
            root.activeWorkspace = Hyprland.focusedWorkspace.id;
            root.updateHandlePosition(root.activeWorkspace);
        }
        root.refreshOccupied();
        root.refreshDeviceLevels();
        root.refreshAccent();
        wifiStatusProc.running = true;
        btStatusProc.running = true;
    }

    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape) {
            if (root.isWifiMenuOpen) {
                if (root.isWifiPasswordPromptOpen) {
                    root.isWifiPasswordPromptOpen = false;
                } else {
                    root.isWifiMenuOpen = false;
                }
                event.accepted = true;
            } else if (root.isBluetoothMenuOpen) {
                root.isBluetoothMenuOpen = false;
                event.accepted = true;
            } else if (root.isPowerMenuOpen) {
                if (root.isPowerConfirming) {
                    root.isPowerConfirming = false;
                } else {
                    root.isPowerMenuOpen = false;
                }
                event.accepted = true;
            } else if (root.isNotifMenuOpen) {
                root.isNotifMenuOpen = false;
                event.accepted = true;
            } else if (root.isAudioMenuOpen) {
                root.isAudioMenuOpen = false;
                event.accepted = true;
            } else if (root.isExpanded) {
                root.isExpanded = false;
                event.accepted = true;
            }
        } else if (root.isPowerMenuOpen) {
            if (root.isPowerConfirming) {
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    if (powerMenuComp) powerMenuComp.execute();
                    event.accepted = true;
                }
            } else {
                if (event.key === Qt.Key_Left) {
                    root.powerSelectedIndex = (root.powerSelectedIndex - 1 + 4) % 4;
                    event.accepted = true;
                } else if (event.key === Qt.Key_Right) {
                    root.powerSelectedIndex = (root.powerSelectedIndex + 1) % 4;
                    event.accepted = true;
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    var actions = [
                        { title: "Shutdown", cmd: "systemctl poweroff" },
                        { title: "Reboot", cmd: "systemctl reboot" },
                        { title: "Sleep", cmd: "systemctl suspend" },
                        { title: "Logout", cmd: "hyprctl dispatch exit" }
                    ];
                    var chosen = actions[root.powerSelectedIndex];
                    if (powerMenuComp) powerMenuComp.trigger(chosen.title, chosen.cmd);
                    event.accepted = true;
                }
            }
        }
    }

    // =========================================================================
    // 10. VISUAL PRESENTATION & GEOMETRY (DRIPPING INVERTED EARS)
    // =========================================================================

    component InvertedEarCanvas: Canvas {
        id: earRoot
        property bool isRight: false
        // Overlap 2px underneath notchBox (z: -1) so fractional widths never expose a 1px seam
        readonly property int seamOverlap: 2
        readonly property int earW: Math.max(1, Math.round(root.effectiveEarSize))
        property int _lastPaintedW: -1

        function scheduleEarPaint() {
            if (visible && earW !== _lastPaintedW) {
                _lastPaintedW = earW;
                requestPaint();
            }
        }

        width: earW + seamOverlap
        height: earW
        canvasSize: Qt.size(width, height)
        renderTarget: Canvas.FramebufferObject
        visible: root.drippingEarsVal && root.effectiveEarSize > 0

        onPaint: {
            var ctx = getContext("2d");
            var r = earRoot.earW;
            var ov = earRoot.seamOverlap;
            var w = width;
            var h = height;
            ctx.clearRect(0, 0, w, h);
            ctx.fillStyle = Style.background;
            ctx.beginPath();
            if (earRoot.isRight) {
                // Solid overlap strip [0..ov] under notchBox, then concave ear [ov..ov+r]
                ctx.moveTo(0, 0);
                ctx.lineTo(ov + r, 0);
                ctx.arc(ov + r, r, r, Math.PI * 1.5, Math.PI, true);
                ctx.lineTo(0, r);
            } else {
                // Concave ear [0..r], then solid overlap strip [r..r+ov] under notchBox
                ctx.moveTo(r + ov, 0);
                ctx.lineTo(0, 0);
                ctx.arc(0, r, r, Math.PI * 1.5, 0, false);
                ctx.lineTo(r + ov, r);
            }
            ctx.closePath();
            ctx.fill();
        }

        onEarWChanged: scheduleEarPaint()
        onVisibleChanged: { if (visible) { _lastPaintedW = -1; scheduleEarPaint(); } }
        Component.onCompleted: scheduleEarPaint()
    }

    InvertedEarCanvas {
        id: earCanvasLeft
        z: -1
        isRight: false
        anchors.top: notchBox.top
        anchors.right: notchBox.left
        anchors.rightMargin: -seamOverlap
    }

    InvertedEarCanvas {
        id: earCanvasRight
        z: -1
        isRight: true
        anchors.top: notchBox.top
        anchors.left: notchBox.right
        anchors.leftMargin: -seamOverlap
    }

    // Unified pass: seamless ear bloom + subtle base rim + comet arc + halo (eliminates 3rd GPU ShaderEffect)
    ShaderEffect {
        id: auroraRimEffect
        z: 12
        visible: root.auroraShaderVisible
        anchors.top: notchBox.top
        anchors.horizontalCenter: notchBox.horizontalCenter
        width: notchBox.width + (root.auroraEffectiveEar + root.auroraRimPad) * 2
        height: notchBox.height + root.auroraRimPad
        fragmentShader: Qt.resolvedUrl("../shaders/notch_aurora.frag.qsb")
        blending: true

        property real u_time: root.auroraPhase
        property real u_width: width
        property real u_height: height
        property real u_bodyW: notchBox.width
        property real u_bodyH: notchBox.height
        property real u_radius: notchBox.bottomLeftRadius
        property real u_ear: root.auroraEffectiveEar
        property real u_intensity: root.auroraIntensity
        property real u_audio: root.auroraAudioLevel
        property real u_beat: root.auroraBeatLevel
        property real u_motion: root.auroraMotionLevel
        property real u_mode: 1.0
        property color u_colorDark: root.auroraColorDark
        property color u_colorMid: root.auroraColorMid
        property color u_colorBright: root.auroraColorBright
        property vector4d u_wave: root.auroraWave
        property vector4d u_pulse: root.auroraPulse
        property vector4d u_auroraCfg: root.auroraCfgVec
        property vector4d u_cometCfg: root.auroraCometVec
    }

    // =========================================================================
    // 11. PRIMARY NOTCH BOX (SOLID BLACK MORPHING CONTAINER)
    // =========================================================================

    Rectangle {
        id: notchBox
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter

        width: root.isOsdActive
            ? 280
            : ((root.isPowerMenuOpen || root.isWifiMenuOpen || root.isBluetoothMenuOpen || root.isNotifMenuOpen)
                ? 320
                : (root.isAudioMenuOpen
                    ? Style.notchWidthExpanded
                    : (root.isExpanded
                        ? Style.notchWidthExpanded
                        : (root.isWorkspaceActive ? 240 : (root.showVisualizer ? root.dynamicVisNotchWidth : root.compactWidthVal)))))

        height: root.isOsdActive
            ? Style.notchHeightCompact
            : (root.isPowerMenuOpen
                ? 260
                : ((root.isWifiMenuOpen || root.isBluetoothMenuOpen)
                    ? 320
                    : (root.isNotifMenuOpen
                        ? root.notifStackHeight
                        : (root.isAudioMenuOpen
                            ? 190
                            : (root.isExpanded ? root.pageNotchHeight : Style.notchHeightCompact)))))

        color: Style.background
        border.width: 0

        bottomLeftRadius: root.notchRadiusVal
        bottomRightRadius: root.notchRadiusVal
        topLeftRadius: 0
        topRightRadius: 0

        clip: true

        Behavior on bottomLeftRadius {
            NumberAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad }
        }
        Behavior on bottomRightRadius {
            NumberAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad }
        }

        Behavior on width {
            enabled: notchBox.width > 0
            SpringAnimation {
                spring: root.expandSpringTension
                damping: root.expandSpringDamping
                epsilon: 0.20
                mass: 1.0
            }
        }
        Behavior on height {
            enabled: notchBox.height > 0
            SpringAnimation {
                spring: root.expandSpringTension
                damping: root.expandSpringDamping
                epsilon: 0.20
                mass: 1.0
            }
        }

        // Wallpaper-synced fBM aurora bloom inside notchBox (SDF-clipped to rounded bottom corners)
        // Must stay at z: 0 (before content siblings) so it renders above notchBox's #000000 fill and behind UI
        ShaderEffect {
            id: auroraBloomEffect
            z: 0
            visible: root.auroraShaderVisible && root.auroraIntensityVal > 0.005
            anchors.fill: parent
            fragmentShader: Qt.resolvedUrl("../shaders/notch_aurora.frag.qsb")
            blending: true

            property real u_time: root.auroraPhase
            property real u_width: width
            property real u_height: height
            property real u_bodyW: notchBox.width
            property real u_bodyH: notchBox.height
            property real u_radius: notchBox.bottomLeftRadius
            property real u_ear: 0.0
            property real u_intensity: root.auroraIntensity
            property real u_audio: root.auroraAudioLevel
            property real u_beat: root.auroraBeatLevel
            property real u_motion: root.auroraMotionLevel
            property real u_mode: 0.0
            property color u_colorDark: root.auroraColorDark
            property color u_colorMid: root.auroraColorMid
            property color u_colorBright: root.auroraColorBright
            property vector4d u_wave: root.auroraWave
            property vector4d u_pulse: root.auroraPulse
            property vector4d u_auroraCfg: root.auroraCfgVec
            property vector4d u_cometCfg: root.auroraCometVec
        }

        // Global MouseArea handling expand, collapse & auto-close
        MouseArea {
            id: notchMouseArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: (!root.isExpanded && !root.isNotifMenuOpen && !root.isPowerMenuOpen && !root.isWifiMenuOpen && !root.isBluetoothMenuOpen && !root.isAudioMenuOpen) ? Qt.PointingHandCursor : Qt.ArrowCursor
            onEntered: autoCloseTimer.stop()
            onExited: {
                if (root.isExpanded) autoCloseTimer.restart();
            }
            onClicked: function(mouse) {
                if (!root.isExpanded && !root.isNotifMenuOpen && !root.isPowerMenuOpen && !root.isWifiMenuOpen && !root.isBluetoothMenuOpen && !root.isAudioMenuOpen) {
                    if (root.showVisualizer) root.currentPage = 0;
                    root.dismissOsd();
                    root.isExpanded = true;
                    root.isWorkspaceActive = false;
                    autoCloseTimer.stop();
                } else {
                    if (root.isPowerMenuOpen) root.isPowerMenuOpen = false;
                    else if (root.isWifiMenuOpen) root.isWifiMenuOpen = false;
                    else if (root.isBluetoothMenuOpen) root.isBluetoothMenuOpen = false;
                    else if (root.isNotifMenuOpen) root.isNotifMenuOpen = false;
                    else if (root.isAudioMenuOpen) root.isAudioMenuOpen = false;
                    else if (root.isExpanded) root.isExpanded = false;
                }
            }
        }

        // --- SUB-COMPONENT 1: COMPACT PILL ---
        CompactPill {
            id: compactPillComp
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.isWorkspaceActive ? 240 : ((root.isVisualizerMode || root.wasVisualizerActive) ? root.dynamicVisNotchWidth : root.compactWidthVal)
            height: Style.notchHeightCompact
            opacity: {
                if (root.isExpanded || root.isOsdActive || root.isAnyDrawerOpen) {
                    return 0.0;
                }
                // Seamless hand-off when collapsing: start fading in as notch approaches compact height
                if (notchBox.height > Style.notchHeightCompact * 1.60) {
                    return 0.0;
                }
                return 1.0;
            }
            visible: opacity > 0.01

            Behavior on opacity {
                NumberAnimation {
                    duration: root.isExpanded ? 0 : 80
                    easing.type: Easing.OutQuad
                }
            }

            containerWidth: notchBox.width
            containerHeight: notchBox.height
            targetWidth: width
            targetHeight: Style.notchHeightCompact
            isExpanded: root.isExpanded
            wasVisualizerActive: root.wasVisualizerActive

            timeStr: root.timeStr
            clockFontSize: root.clockFontSizeVal
            notifCount: root.notifCount

            activeWorkspace: root.activeWorkspace
            occupiedWorkspaces: root.occupiedWorkspaces
            wsAnimType: root.wsAnimType
            isWorkspaceActive: root.isWorkspaceActive
            handleLeft: root.handleLeft
            handleRight: root.handleRight
            singleHandleX: root.singleHandleX

            showVisualizer: (root.isVisualizerMode || root.wasVisualizerActive)
            visualizerStyle: root.visualizerStyleVal
            visualizerBarCount: root.visualizerBarCountVal
            visualizerHeight: root.visualizerHeightVal
            visualizerWaveWidth: root.visualizerWaveWidthVal
            visualizerPulsarScale: root.visualizerPulsarScaleVal
            visualizerFrame: root.visualizerFrame
            trackTitle: root.trackTitle
            trackArtUrl: (root.activePlayer && root.activePlayer.trackArtUrl) ? root.activePlayer.trackArtUrl : ""
            isOsdActive: root.isOsdActive

            onExpandRequested: {
                root.currentPage = 0;
                root.isExpanded = true;
                root.isWorkspaceActive = false;
                autoCloseTimer.stop();
            }
            onWorkspaceSwitchRequested: function(wsNum) {
                if (Hyprland.usingLua) {
                    wsSwitchProc.command = ["hyprctl", "eval", "return hl.dispatch(hl.dsp.focus({ workspace = " + wsNum + " }))"];
                    wsSwitchProc.running = true;
                } else {
                    Hyprland.dispatch("workspace " + wsNum.toString());
                }
                root.handleWorkspaceChange(wsNum);
            }
        }

        // --- SUB-COMPONENT 2: OSD OVERLAY ---
        OsdOverlay {
            id: osdOverlayComp
            isOsdActive: root.isOsdActive
            osdType: root.osdType
            osdIcon: root.osdIcon
            osdValue: root.osdValue
            animatedOsdValue: root.animatedOsdValue
            osdColor: root.osdColor
            osdIconRotation: root.osdIconRotation
        }

        // --- EXPANDED VIEWPORT CONTENT ---
        Item {
            id: expandedContainer
            width: Style.notchWidthExpanded
            height: root.pageNotchHeight
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            opacity: {
                if (root.isOsdActive || root.isAnyDrawerOpen || (audioMenuComp && audioMenuComp.visible)) {
                    return 0.0;
                }
                if (root.isExpanded) {
                    // Do not show until notch has expanded past compact pill to eliminate clock ghosting
                    if (!root.isReturningFromDrawer && notchBox.height < Style.notchHeightCompact * 1.25) {
                        return 0.0;
                    }
                    return 1.0;
                }
                // When collapsing from expanded tab, remain visible while pill is shrinking down so contents scale with pill
                // Guard: only show if collapsing from normal expanded tab, NEVER when a drawer was closed
                if (!root.isDrawerClosing && notchBox.height > Style.notchHeightCompact * 1.55 && notchBox.height <= root.pageNotchHeight * 1.15) {
                    return 1.0;
                }
                return 0.0;
            }
            visible: opacity > 0.01

            // Dynamic progress calculations tracking real-time spring physical geometry
            readonly property real hTarget: Math.max(Style.notchHeightCompact + 1, root.pageNotchHeight)
            readonly property real compactW: root.isWorkspaceActive ? 240 : ((root.isVisualizerMode || root.wasVisualizerActive) ? root.dynamicVisNotchWidth : root.compactWidthVal)
            readonly property real wTarget: Math.max(compactW + 1, Style.notchWidthExpanded)

            readonly property real heightProgress: (hTarget > Style.notchHeightCompact)
                ? Math.max(0.0, Math.min(1.0, (notchBox.height - Style.notchHeightCompact) / (hTarget - Style.notchHeightCompact)))
                : (root.isExpanded ? 1.0 : 0.0)

            readonly property real widthProgress: (wTarget > compactW)
                ? Math.max(0.0, Math.min(1.0, (notchBox.width - compactW) / (wTarget - compactW)))
                : (root.isExpanded ? 1.0 : 0.0)

            // Combined motion progress (60% vertical stroke + 40% horizontal widening)
            readonly property real animProgress: (heightProgress * 0.60) + (widthProgress * 0.40)

            // Dynamic spring overshoot factors when notchBox bounces past target bounds (isolated from macro-drawer transitions)
            readonly property real heightOvershoot: (hTarget > 0 && notchBox.height > hTarget && notchBox.height <= hTarget * 1.15)
                ? (notchBox.height - hTarget) / hTarget
                : 0.0
            readonly property real widthOvershoot: (wTarget > 0 && notchBox.width > wTarget && notchBox.width <= wTarget * 1.15)
                ? (notchBox.width - wTarget) / wTarget
                : 0.0
            readonly property real totalOvershoot: (heightOvershoot * 0.60) + (widthOvershoot * 0.40)

            transformOrigin: Item.Top

            scale: {
                if (root.pageNotchHeight <= 0) return 1.0;
                if (root.isReturningFromDrawer || notchBox.height > root.pageNotchHeight * 1.05) {
                    // When returning from a drawer, maintain authentic 1.0 scale with subtle settling spring follow-through;
                    // never squash or compress the content while the notch body is morphing.
                    return Math.max(0.98, Math.min(1.04, 1.0 + (totalOvershoot * 0.25)));
                }
                // Base smooth organic scale: scales with body from 0.78 up to 1.0 when fully expanded
                var baseScale = 0.78 + (animProgress * 0.22);
                // Harmonious spring overshoot rebound follow-through:
                var bounceScale = baseScale + (totalOvershoot * 0.30);
                return Math.max(0.74, Math.min(1.10, bounceScale));
            }

            Behavior on opacity {
                NumberAnimation {
                    duration: root.isAudioMenuOpen ? 50 : (root.isReturningFromDrawer ? 110 : (root.isExpanded ? 140 : 60))
                    easing.type: Easing.OutQuad
                }
            }

            // --- SUB-COMPONENT 3: STATUS BAR (HEADER ROW) ---
            StatusBar {
                id: statusBarComp
                anchors.top: parent.top
                anchors.topMargin: 5
                anchors.left: parent.left
                anchors.leftMargin: 16
                anchors.right: parent.right
                anchors.rightMargin: 16
                height: 20

                currentPage: root.currentPage
                tabSpringTension: root.tabSpringTension
                tabSpringDamping: root.tabSpringDamping
                buttonSpeed: root.buttonSpeedVal
                buttonAnims: root.buttonAnimsVal
                isExpanded: root.isExpanded
                cameraActive: root.cameraActive

                batteryLevel: root.batteryLevel
                batteryStatus: root.batteryStatus
                batteryWarningThreshold: root.batteryWarningThresholdVal

                wifiPower: root.wifiPower
                isWifiMenuOpen: root.isWifiMenuOpen
                btPower: root.btPower
                isBluetoothMenuOpen: root.isBluetoothMenuOpen

                notifCount: root.notifCount
                isNotifMenuOpen: root.isNotifMenuOpen
                isPowerMenuOpen: root.isPowerMenuOpen

                onTabSelected: function(idx) {
                    root.switchTab(idx);
                }
                onWifiToggled: root.toggleWifiMenu()
                onBluetoothToggled: root.toggleBluetoothMenu()
                onNotifToggled: root.toggleNotifMenu()
                onPowerToggled: root.togglePowerMenu()
                onSettingsClicked: root.openFullSettings()
            }

            // --- MAIN PAGE CAROUSEL VIEWPORT ---
            Item {
                id: pageViewport
                anchors.top: parent.top
                anchors.topMargin: 31
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 11
                clip: true

                Row {
                    id: pageRow
                    height: parent.height
                    spacing: 20
                    readonly property real pageWidth: (pageViewport.width > 0 ? pageViewport.width : 572)
                    readonly property real pageStep: pageWidth + spacing
                    property real pageOffset: root.currentPage
                    Behavior on pageOffset {
                        enabled: root.isExpanded
                        SpringAnimation {
                            spring: root.tabSpringTension
                            damping: root.tabSpringDamping
                            epsilon: Style.springPageEpsilon
                        }
                    }
                    x: -pageOffset * pageStep

                    // PAGE 0: Media Controller (Nook Dashboard)
                    MediaController {
                        id: mediaControllerComp
                        width: pageRow.pageWidth
                        height: pageViewport.height > 0 ? pageViewport.height : 100
                        activePlayer: root.activePlayer
                        isPlaying: root.isPlaying
                        trackTitle: root.trackTitle
                        trackArtist: root.trackArtist
                        isExpanded: root.isExpanded
                        activeTab: root.currentPage
                        trackPosition: root.trackPosition
                        externalTrackLength: root.trackLength
                        volumeLevel: root.volumeLevel
                        micLevel: root.micLevel
                        buttonAnims: root.buttonAnimsVal
                        buttonSpeed: root.buttonSpeedVal
                        tabSpringTension: root.tabSpringTension
                        tabSpringDamping: root.tabSpringDamping
                        onAudioMenuRequested: root.toggleAudioMenu()
                    }

                    // PAGE 1: Application Launcher (Tray)
                    Item {
                        width: pageRow.pageWidth
                        height: pageViewport.height > 0 ? pageViewport.height : 100
                        clip: false

                        Loader {
                            id: appsTabLoader
                            anchors.fill: parent
                            active: root.appsTabAlive
                            sourceComponent: AppLauncher {
                                highlightAnimType: root.highlightAnimTypeVal
                                highlightSpringTension: root.highlightSpringTensionVal
                                highlightSpringDamping: root.highlightSpringDampingVal
                                gridAnimDuration: root.gridAnimDurationVal
                                buttonAnims: root.buttonAnimsVal
                                onAppLaunched: {
                                    root.isExpanded = false;
                                }
                                onCloseRequested: {
                                    root.isExpanded = false;
                                }
                            }
                        }
                    }

                    // PAGE 2: Wallpaper Selector (Walls)
                    Item {
                        width: pageRow.pageWidth
                        height: pageViewport.height > 0 ? pageViewport.height : 100
                        clip: false

                        Loader {
                            id: wallsTabLoader
                            anchors.fill: parent
                            active: root.wallsTabAlive
                            sourceComponent: WallpaperSelector {
                                isOpen: root.isExpanded && root.currentPage === 2
                                wallpaperDir: root.wallpaperDirVal
                                highlightAnimType: root.highlightAnimTypeVal
                                highlightSpringTension: root.highlightSpringTensionVal
                                highlightSpringDamping: root.highlightSpringDampingVal
                                gridAnimDuration: root.gridAnimDurationVal
                                buttonAnims: root.buttonAnimsVal
                                onWallpaperSelected: function(path) {
                                    root.handleWallpaperSelected(path);
                                }
                                onCloseRequested: {
                                    root.isExpanded = false;
                                }
                            }
                        }
                    }

                    // PAGE 3: Hardware Stats Dashboard (Stats — lazy loaded on tab open)
                    Item {
                        width: pageRow.pageWidth
                        height: pageViewport.height > 0 ? pageViewport.height : 100

                        Loader {
                            id: statsTabLoader
                            anchors.fill: parent
                            active: root.statsTabAlive || (root.isExpanded && root.currentPage === 3)
                            onActiveChanged: {
                                if (root.isExpanded && root.currentPage === 3) {
                                    statsTabUnloadTimer.stop();
                                    root.statsTabAlive = true;
                                }
                            }
                            Connections {
                                target: root
                                function onCurrentPageChanged() {
                                    if (root.isExpanded && root.currentPage === 3) { statsTabUnloadTimer.stop(); root.statsTabAlive = true; }
                                    else statsTabUnloadTimer.restart();
                                }
                                function onIsExpandedChanged() {
                                    if (root.isExpanded && root.currentPage === 3) { statsTabUnloadTimer.stop(); root.statsTabAlive = true; }
                                    else statsTabUnloadTimer.restart();
                                }
                            }
                            sourceComponent: HardwareStats {
                                id: hardwareStatsComp
                                cpuUsage: root.cpuUsage
                                cpuHistory: root.cpuHistory
                                ramUsage: root.ramUsage
                                ramHistory: root.ramHistory
                                netRxSpeed: root.netRxSpeed
                                netTxSpeed: root.netTxSpeed
                                netHistory: root.netHistory
                                diskUsage: root.diskUsage
                                isActiveTab: root.isExpanded && root.currentPage === 3
                            }
                        }
                    }
                }
            }
        }

        // =====================================================================
        // 12. SUB-MENU DRAWER OVERLAYS (LAZY-LOADED MORPHED SUB-NOTCHES)
        // =====================================================================

        Loader {
            id: powerMenuLoader
            anchors.fill: parent
            active: root.powerMenuAlive || root.isPowerMenuOpen
            sourceComponent: PowerMenu {
                isOpen: root.isPowerMenuOpen
                selectedIndex: root.powerSelectedIndex
                isConfirming: root.isPowerConfirming
                countdown: root.powerCountdown
                pendingTitle: root.pendingPowerTitle
                pendingCmd: root.pendingPowerCmd
                onIsConfirmingChanged: root.isPowerConfirming = isConfirming
                onSelectedIndexChanged: root.powerSelectedIndex = selectedIndex
                onTriggered: function(title, cmd) {
                    root.pendingPowerTitle = title;
                    root.pendingPowerCmd = cmd;
                    root.powerCountdown = 5;
                    root.isPowerConfirming = true;
                }
                onCancelled: root.isPowerConfirming = false
                onExecuted: {
                    root.isPowerConfirming = false;
                    root.isPowerMenuOpen = false;
                    root.isExpanded = false;
                }
                onCloseRequested: {
                    root.isPowerMenuOpen = false;
                    root.isPowerConfirming = false;
                }
            }
        }

        Loader {
            id: wifiMenuLoader
            anchors.fill: parent
            active: root.wifiMenuAlive || root.isWifiMenuOpen
            sourceComponent: WifiMenu {
                isOpen: root.isWifiMenuOpen
                wifiPower: root.wifiPower
                wifiActiveSsid: root.wifiActiveSsid
                wifiNetworks: root.wifiNetworks
                isPasswordPromptOpen: root.isWifiPasswordPromptOpen
                promptSsid: root.wifiPromptSsid
                passwordText: root.wifiPasswordText
                showPassword: root.showWifiPassword
                onWifiPowerChanged: root.wifiPower = wifiPower
                onWifiActiveSsidChanged: root.wifiActiveSsid = wifiActiveSsid
                onWifiNetworksChanged: root.wifiNetworks = wifiNetworks
                onIsPasswordPromptOpenChanged: root.isWifiPasswordPromptOpen = isPasswordPromptOpen
                onPromptSsidChanged: root.wifiPromptSsid = promptSsid
                onPasswordTextChanged: root.wifiPasswordText = passwordText
                onShowPasswordChanged: root.showWifiPassword = showPassword
                onCloseRequested: root.isWifiMenuOpen = false
                onPowerToggled: function(val) {
                    root.wifiPower = val;
                }
            }
        }

        Loader {
            id: btMenuLoader
            anchors.fill: parent
            active: root.btMenuAlive || root.isBluetoothMenuOpen
            sourceComponent: BluetoothMenu {
                isOpen: root.isBluetoothMenuOpen
                btPower: root.btPower
                btDevices: root.btDevices
                onBtPowerChanged: root.btPower = btPower
                onBtDevicesChanged: root.btDevices = btDevices
                onCloseRequested: root.isBluetoothMenuOpen = false
                onPowerToggled: function(val) {
                    root.btPower = val;
                }
            }
        }

        Loader {
            id: notifHistoryLoader
            anchors.fill: parent
            active: root.notifMenuAlive || root.isNotifMenuOpen
            sourceComponent: NotificationHistory {
                isOpen: root.isNotifMenuOpen
                notifModel: root.notifModel
                expandSpringTension: root.expandSpringTension
                expandSpringDamping: root.expandSpringDamping
                onCloseRequested: {
                    root.isNotifMenuOpen = false;
                    root.notifMenuAutoOpened = false;
                }
                onNotifCountChanged: {
                    if (root.isNotifMenuOpen && notifCount === 0 && !isClearing) {
                        root.isNotifMenuOpen = false;
                    }
                }
            }
        }

        Loader {
            id: audioMenuLoader
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            active: root.audioMenuAlive || (root.isAudioMenuOpen && !root.isOsdActive)
            sourceComponent: AudioMenu {
                isOpen: root.isAudioMenuOpen && !root.isOsdActive
                waitReveal: expandedContainer.visible
                onCloseRequested: root.isAudioMenuOpen = false
            }
        }
    }
}
