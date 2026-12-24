/**
 * SettingsWindow.qml — macOS System Settings–Style Apple Dark Glass Control Center
 *
 * Manages Hyprland, Notch Geometry & Physics, Live GPU Aurora & Rim, Music Visualizer,
 * and System & Apps settings with atomic pure-Lua + JSON persistence.
 */

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../theme"

PanelWindow {
    id: root

    property bool isOpen: false
    property int currentTab: 0

    signal notchSettingsChanged()

    function toggle() {
        isOpen = !isOpen;
    }

    function syncFromDisk() {
        hasPendingChanges = false;
        getOptionsProc.running = true;
        getNotchProc.running = true;
    }

    Timer {
        id: syncDelayTimer
        interval: 90
        repeat: false
        onTriggered: {
            if (root.isOpen) root.syncFromDisk();
        }
    }

    onIsOpenChanged: {
        if (isOpen) {
            hasPendingChanges = false;
            syncDelayTimer.restart();
        } else {
            syncDelayTimer.stop();
        }
    }

    Component.onCompleted: {
        if (isOpen) syncDelayTimer.restart();
    }

    visible: isOpen
    implicitWidth: 860
    implicitHeight: 680
    color: "transparent"

    Shortcut {
        sequence: "Escape"
        onActivated: root.isOpen = false
    }

    Shortcut {
        sequence: "Ctrl+S"
        onActivated: {
            if (root.hasPendingChanges) root.applySettings();
        }
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    property bool isAppliedSuccess: false
    property bool isApplyFailed: false
    property bool hasPendingChanges: false

    Timer { id: appliedSuccessTimer; interval: 2200; repeat: false; onTriggered: root.isAppliedSuccess = false }
    Timer { id: applyFailedTimer; interval: 4000; repeat: false; onTriggered: root.isApplyFailed = false }

    // =========================================================================
    // DRAFT & APPLIED STATE
    // =========================================================================

    // --- TAB 0: HYPRLAND ---
    property int gapsInVal: 5
    property int gapsOutVal: 10
    property int roundingVal: 10
    property int borderWidthVal: 2
    property bool blurEnabledVal: true
    property string activeBorderVal: "ff89b4fa"
    property string inactiveBorderVal: "ff585b70"
    property string layoutVal: "dwindle"
    property bool animationsEnabledVal: true
    property real activeOpacityVal: 1.0
    property real inactiveOpacityVal: 1.0
    property bool shadowEnabledVal: true
    property int shadowRangeVal: 4
    property bool dimInactiveVal: false
    property real masterRatioVal: 0.55
    property int blurSizeVal: 8
    property int blurPassesVal: 3
    property real inputSensitivityVal: 0.0
    property bool inputTapToClickVal: false
    property bool inputNaturalScrollVal: false

    // --- TAB 1: NOTCH GEOMETRY & MOTION ---
    property int notchAutoClose: 5000
    property int notchCompactWidth: 130
    property int notchExpandedHeight: 136
    property int notchBottomRadius: 22
    property bool drippingEarsVal: true
    property bool workspaceOverlayVal: true
    property int workspaceTimeoutVal: 2500
    property string wsAnimTypeVal: "stretch"
    property bool buttonAnimsVal: true
    property int buttonSpeedVal: 180
    property real expandSpringTension: Style.springExpandTension
    property real expandSpringDamping: Style.springExpandDamping
    property real tabSpringTension: Style.springTabTension
    property real tabSpringDamping: Style.springTabDamping

    // --- TAB 2: AURORA & RIM ---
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

    // --- TAB 3: VISUALIZER ---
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

    // --- TAB 4: SYSTEM & APPS ---
    property real wallDurationVal: 0.5
    property string wallTypeVal: "outer"
    property string wallpaperDirVal: ""
    property int sysStatsIntervalVal: 2000
    property int osdTimeoutVal: 2000
    property string clockFormatVal: "h:mm A"
    property int clockFontSizeVal: 14
    property int batteryWarningThresholdVal: 20
    property string highlightAnimTypeVal: "spring"
    property real highlightSpringTensionVal: 5.5
    property real highlightSpringDampingVal: 0.25
    property int gridAnimDurationVal: 120

    // Live preview simulation state (only ticks while Settings is open on Tab 2)
    property var _previewState: ({
        phase: 0.15,
        breathPhase: 0.0,
        beat: 0.0,
        audio: 0.0,
        ripple: 0.0,
        burstTimer: 0.0
    })
    property real previewPhase: 0.15
    property real previewBeat: 0.0
    property real previewAudio: 0.0
    property vector4d previewWave: Qt.vector4d(0.0, 0.0, 0.5, 0.5)
    property vector4d previewPulse: Qt.vector4d(0.5, 0.0, 0.0, 0.0)

    readonly property var pageMeta: [
        { title: "Hyprland", icon: "desktop_windows" },
        { title: "Notch", icon: "space_dashboard" },
        { title: "Aurora", icon: "sparkles" },
        { title: "Visualizer", icon: "graphic_eq" },
        { title: "System & Apps", icon: "apps" }
    ]

    readonly property var customSwatches: [
        { label: "Blue", hex: "#0A84FF" },
        { label: "Crimson", hex: "#FF375F" },
        { label: "Violet", hex: "#BF5AF2" },
        { label: "Cyan", hex: "#64D2FF" },
        { label: "Emerald", hex: "#30D158" },
        { label: "Amber", hex: "#FF9F0A" },
        { label: "Coral", hex: "#FF453A" },
        { label: "Silver", hex: "#E5E5EA" }
    ]

    readonly property string motionPresetName: {
        if (Math.abs(root.expandSpringTension - 4.5) < 0.15 && Math.abs(root.expandSpringDamping - 0.22) < 0.03) return "bouncy";
        if (Math.abs(root.expandSpringTension - 6.5) < 0.15 && Math.abs(root.expandSpringDamping - 0.45) < 0.03) return "snappy";
        if (Math.abs(root.expandSpringTension - 3.5) < 0.15 && Math.abs(root.expandSpringDamping - 0.35) < 0.03) return "gentle";
        return "custom";
    }

    readonly property string auroraPresetName: {
        if (!root.auroraEnabledVal) return "off";
        if (Math.abs(root.auroraIntensityVal - 0.55) < 0.04
            && root.auroraRimEnabledVal && Math.abs(root.auroraRimOpacityVal - 0.07) < 0.02
            && root.auroraCometEnabledVal && Math.abs(root.auroraCometFlareVal - 0.65) < 0.05
            && Math.abs(root.auroraSpeedVal - 0.8) < 0.05) return "subtle";
        if (Math.abs(root.auroraIntensityVal - 1.0) < 0.04
            && root.auroraRimEnabledVal && Math.abs(root.auroraRimOpacityVal - 0.11) < 0.02
            && root.auroraCometEnabledVal && Math.abs(root.auroraCometFlareVal - 1.0) < 0.05
            && Math.abs(root.auroraSpeedVal - 1.0) < 0.05) return "balanced";
        if (Math.abs(root.auroraIntensityVal - 1.55) < 0.05
            && root.auroraRimEnabledVal && Math.abs(root.auroraRimOpacityVal - 0.18) < 0.02
            && root.auroraCometEnabledVal && Math.abs(root.auroraCometFlareVal - 1.45) < 0.05
            && Math.abs(root.auroraSpeedVal - 1.35) < 0.05) return "vibrant";
        if (Math.abs(root.auroraIntensityVal - 0.0) < 0.02
            && root.auroraRimEnabledVal && Math.abs(root.auroraRimOpacityVal - 0.14) < 0.02
            && root.auroraCometEnabledVal && Math.abs(root.auroraCometFlareVal - 0.90) < 0.05) return "rim";
        return "custom";
    }

    function applyAuroraPreset(preset) {
        if (preset === "off") {
            root.auroraEnabledVal = false;
        } else if (preset === "subtle") {
            root.auroraEnabledVal = true;
            root.auroraIdleVisibleVal = true;
            root.auroraIntensityVal = 0.55;
            root.auroraSpeedVal = 0.8;
            root.auroraRimEnabledVal = true;
            root.auroraRimOpacityVal = 0.07;
            root.auroraRimThicknessVal = 0.75;
            root.auroraCometEnabledVal = true;
            root.auroraCometFlareVal = 0.65;
            root.auroraBreathEnabledVal = true;
            root.auroraBreathSpeedVal = 6.5;
        } else if (preset === "balanced") {
            root.auroraEnabledVal = true;
            root.auroraIdleVisibleVal = true;
            root.auroraIntensityVal = 1.0;
            root.auroraSpeedVal = 1.0;
            root.auroraRimEnabledVal = true;
            root.auroraRimOpacityVal = 0.11;
            root.auroraRimThicknessVal = 0.85;
            root.auroraCometEnabledVal = true;
            root.auroraCometFlareVal = 1.0;
            root.auroraBreathEnabledVal = true;
            root.auroraBreathSpeedVal = 5.5;
        } else if (preset === "vibrant") {
            root.auroraEnabledVal = true;
            root.auroraIdleVisibleVal = true;
            root.auroraIntensityVal = 1.55;
            root.auroraSpeedVal = 1.35;
            root.auroraRimEnabledVal = true;
            root.auroraRimOpacityVal = 0.18;
            root.auroraRimThicknessVal = 1.1;
            root.auroraCometEnabledVal = true;
            root.auroraCometFlareVal = 1.45;
            root.auroraBreathEnabledVal = true;
            root.auroraBreathSpeedVal = 4.2;
        } else if (preset === "rim") {
            root.auroraEnabledVal = true;
            root.auroraIdleVisibleVal = true;
            root.auroraIntensityVal = 0.0;
            root.auroraSpeedVal = 0.9;
            root.auroraRimEnabledVal = true;
            root.auroraRimOpacityVal = 0.14;
            root.auroraRimThicknessVal = 0.85;
            root.auroraCometEnabledVal = true;
            root.auroraCometFlareVal = 0.90;
            root.auroraBreathEnabledVal = true;
            root.auroraBreathSpeedVal = 5.5;
        }
        root.hasPendingChanges = true;
    }

    // Luminance-aware ink color so light pastel Wallust accents stay razor-sharp
    function _contrastInk(col) {
        var c = Qt.color(col);
        var lum = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
        return lum > 0.56 ? "#0B0B0E" : "#FFFFFF";
    }
    readonly property color accentInk: root._contrastInk(Style.accent)

    readonly property color previewBaseColor: {
        if (root.auroraColorModeVal === "custom" && root.auroraCustomColorVal !== "") {
            var c = Qt.color(root.auroraCustomColorVal);
            if (c && c.toString() !== "invalid") return c;
        }
        return Style.accent;
    }

    function _derivePreviewColor(accent, stop) {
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
        var midL = Math.max(0.40, Math.min(0.54, l * 0.68));
        return Qt.hsla(h, isGray ? 0.10 : Math.max(0.58, Math.min(0.95, s)), midL, 1.0);
    }

    property color previewColorDark: root._derivePreviewColor(root.previewBaseColor, "dark")
    property color previewColorMid: root._derivePreviewColor(root.previewBaseColor, "mid")
    property color previewColorBright: root._derivePreviewColor(root.previewBaseColor, "bright")
    Behavior on previewColorDark { ColorAnimation { duration: 320; easing.type: Easing.InOutCubic } }
    Behavior on previewColorMid { ColorAnimation { duration: 320; easing.type: Easing.InOutCubic } }
    Behavior on previewColorBright { ColorAnimation { duration: 320; easing.type: Easing.InOutCubic } }

    Timer {
        id: previewAnim
        interval: 33
        repeat: true
        running: root.isOpen && root.currentTab === 2 && root.auroraEnabledVal
        property real _lastMs: 0
        onRunningChanged: _lastMs = running ? Date.now() : 0
        onTriggered: {
            var now = Date.now();
            var dt = _lastMs > 0 ? Math.min((now - _lastMs) / 1000.0, 0.05) : 0.033;
            _lastMs = now;
            var st = root._previewState;
            if (root.auroraBreathEnabledVal) {
                var omega = 6.283185307179586 / Math.max(2.0, root.auroraBreathSpeedVal);
                st.breathPhase = (st.breathPhase + dt * omega) % 6.283185307179586;
            }
            var breath = root.auroraBreathEnabledVal ? (0.5 - 0.5 * Math.cos(st.breathPhase)) : 0.0;

            if (st.burstTimer > 0.0) {
                st.burstTimer = Math.max(0.0, st.burstTimer - dt);
                var gain = root.auroraAudioReactiveVal ? Math.max(0.2, root.auroraAudioGainVal) : 0.5;
                st.beat = Math.min(1.0, (st.burstTimer / 0.85) * 0.95 * gain);
                st.audio = Math.min(1.0, (st.burstTimer / 0.85) * 0.72 * gain);
                st.ripple = (st.ripple + dt * 1.45) % 1.0;
            } else {
                st.beat = st.beat < 0.008 ? 0.0 : st.beat * 0.86;
                st.audio = st.audio < 0.008 ? 0.0 : st.audio * 0.88;
                if (st.beat === 0.0) st.ripple = 0.0;
            }

            var speed = (0.14 + 0.03 * breath + 0.28 * st.audio + 0.34 * st.beat) * Math.max(0.1, root.auroraSpeedVal);
            st.phase = (st.phase + dt * speed) % 2.0;
            root.previewPhase = st.phase;
            root.previewBeat = st.beat;
            root.previewAudio = st.audio;
            root.previewWave = Qt.vector4d(0.0, st.beat * 0.28, 0.5, breath);
            root.previewPulse = Qt.vector4d(0.5, 0.0, 0.0, st.ripple);
        }
    }

    // =========================================================================
    // LOAD & SAVE PROCESSES
    // =========================================================================

    Process {
        id: getOptionsProc
        command: ["python3", Quickshell.shellDir + "/scripts/hyprland/get_hypr_options.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var data = JSON.parse(this.text.trim());
                    if (data.gaps_in !== undefined) root.gapsInVal = data.gaps_in;
                    if (data.gaps_out !== undefined) root.gapsOutVal = data.gaps_out;
                    if (data.rounding !== undefined) root.roundingVal = data.rounding;
                    if (data.border_size !== undefined) root.borderWidthVal = data.border_size;
                    if (data.blur_enabled !== undefined) root.blurEnabledVal = data.blur_enabled;
                    if (data.active_border !== undefined) root.activeBorderVal = data.active_border;
                    else if (data.col_active_border !== undefined) root.activeBorderVal = data.col_active_border;
                    if (data.inactive_border !== undefined) root.inactiveBorderVal = data.inactive_border;
                    else if (data.col_inactive_border !== undefined) root.inactiveBorderVal = data.col_inactive_border;
                    if (data.layout !== undefined) root.layoutVal = data.layout;
                    if (data.animations_enabled !== undefined) root.animationsEnabledVal = data.animations_enabled;
                    if (data.active_opacity !== undefined) root.activeOpacityVal = data.active_opacity;
                    if (data.inactive_opacity !== undefined) root.inactiveOpacityVal = data.inactive_opacity;
                    if (data.shadow_enabled !== undefined) root.shadowEnabledVal = data.shadow_enabled;
                    if (data.shadow_range !== undefined) root.shadowRangeVal = data.shadow_range;
                    if (data.dim_inactive !== undefined) root.dimInactiveVal = data.dim_inactive;
                    if (data.master_ratio !== undefined) root.masterRatioVal = data.master_ratio;
                    if (data.blur_size !== undefined) root.blurSizeVal = data.blur_size;
                    if (data.blur_passes !== undefined) root.blurPassesVal = data.blur_passes;
                    if (data.input_sensitivity !== undefined) root.inputSensitivityVal = data.input_sensitivity;
                    if (data.input_tap_to_click !== undefined) root.inputTapToClickVal = data.input_tap_to_click;
                    if (data.input_natural_scroll !== undefined) root.inputNaturalScrollVal = data.input_natural_scroll;
                } catch (e) {}
            }
        }
    }

    Process {
        id: getNotchProc
        command: ["python3", Quickshell.shellDir + "/scripts/notch/get_notch_settings.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var data = JSON.parse(this.text.trim());
                    if (data.auto_close !== undefined) root.notchAutoClose = data.auto_close;
                    if (data.compact_width !== undefined) root.notchCompactWidth = data.compact_width;
                    if (data.expanded_height !== undefined) root.notchExpandedHeight = data.expanded_height;
                    if (data.bottom_radius !== undefined) root.notchBottomRadius = data.bottom_radius;
                    if (data.dripping_ears !== undefined) root.drippingEarsVal = data.dripping_ears;
                    if (data.wall_duration !== undefined) root.wallDurationVal = data.wall_duration;
                    if (data.wall_type !== undefined) root.wallTypeVal = data.wall_type;
                    if (data.wallpaper_dir !== undefined) root.wallpaperDirVal = data.wallpaper_dir;
                    if (data.workspace_overlay !== undefined) root.workspaceOverlayVal = data.workspace_overlay;
                    if (data.workspace_timeout !== undefined) root.workspaceTimeoutVal = data.workspace_timeout;
                    if (data.ws_anim_type !== undefined) root.wsAnimTypeVal = data.ws_anim_type;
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
                    if (data.bottom_glow_enabled !== undefined) root.bottomGlowEnabledVal = data.bottom_glow_enabled;
                    if (data.bottom_glow_height !== undefined) root.bottomGlowHeightVal = data.bottom_glow_height;
                    if (data.bottom_glow_opacity !== undefined) root.bottomGlowOpacityVal = data.bottom_glow_opacity;
                    if (data.bottom_glow_sensitivity !== undefined) root.bottomGlowSensitivityVal = data.bottom_glow_sensitivity;
                    if (data.bottom_glow_60fps !== undefined) root.bottomGlow60FpsVal = data.bottom_glow_60fps;
                    if (data.stats_interval !== undefined) root.sysStatsIntervalVal = data.stats_interval;
                    if (data.osd_timeout !== undefined) root.osdTimeoutVal = data.osd_timeout;
                    if (data.clock_format !== undefined) root.clockFormatVal = data.clock_format;
                    if (data.clock_font_size !== undefined) root.clockFontSizeVal = data.clock_font_size;
                    if (data.battery_warning_threshold !== undefined) root.batteryWarningThresholdVal = data.battery_warning_threshold;
                    if (data.expand_tension !== undefined) root.expandSpringTension = data.expand_tension;
                    if (data.expand_damping !== undefined) root.expandSpringDamping = data.expand_damping;
                    if (data.tab_tension !== undefined) root.tabSpringTension = data.tab_tension;
                    if (data.tab_damping !== undefined) root.tabSpringDamping = data.tab_damping;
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
                } catch (e) {}
            }
        }
    }

    Process {
        id: applyProc
        command: []
        onExited: function(exitCode, exitStatus) {
            if (exitCode === 0) {
                root.isAppliedSuccess = true;
                root.isApplyFailed = false;
                root.hasPendingChanges = false;
                appliedSuccessTimer.restart();
                root.notchSettingsChanged();
            } else {
                root.isApplyFailed = true;
                applyFailedTimer.restart();
            }
        }
    }

    function applySettings() {
        var hyprObj = {
            "gaps_in": root.gapsInVal,
            "gaps_out": root.gapsOutVal,
            "rounding": root.roundingVal,
            "border_size": root.borderWidthVal,
            "blur": root.blurEnabledVal,
            "layout": root.layoutVal,
            "animations": root.animationsEnabledVal,
            "active_opacity": root.activeOpacityVal,
            "inactive_opacity": root.inactiveOpacityVal,
            "shadow": root.shadowEnabledVal,
            "shadow_range": root.shadowRangeVal,
            "dim_inactive": root.dimInactiveVal,
            "master_ratio": root.masterRatioVal,
            "blur_passes": root.blurPassesVal,
            "blur_size": root.blurSizeVal,
            "input_sensitivity": root.inputSensitivityVal,
            "input_tap_to_click": root.inputTapToClickVal,
            "input_natural_scroll": root.inputNaturalScrollVal
        };

        var payload = {
            "hyprland": hyprObj,
            "hypr": hyprObj,
            "notch": {
                "auto_close": root.notchAutoClose,
                "compact_width": root.notchCompactWidth,
                "expanded_height": root.notchExpandedHeight,
                "bottom_radius": root.notchBottomRadius,
                "dripping_ears": root.drippingEarsVal,
                "wall_duration": root.wallDurationVal,
                "wall_type": root.wallTypeVal,
                "wallpaper_dir": root.wallpaperDirVal,
                "workspace_overlay": root.workspaceOverlayVal,
                "workspace_timeout": root.workspaceTimeoutVal,
                "ws_anim_type": root.wsAnimTypeVal,
                "button_anims": root.buttonAnimsVal,
                "button_speed": root.buttonSpeedVal,
                "visualizer_enabled": root.visualizerEnabledVal,
                "visualizer_style": root.visualizerStyleVal,
                "visualizer_height": root.visualizerHeightVal,
                "visualizer_timeout": root.visualizerTimeoutVal,
                "visualizer_bar_count": root.visualizerBarCountVal,
                "visualizer_wave_width": root.visualizerWaveWidthVal,
                "visualizer_pulsar_scale": root.visualizerPulsarScaleVal,
                "visualizer_pause_delay": root.visualizerPauseDelayVal,
                "bottom_glow_enabled": root.bottomGlowEnabledVal,
                "bottom_glow_height": root.bottomGlowHeightVal,
                "bottom_glow_opacity": root.bottomGlowOpacityVal,
                "bottom_glow_sensitivity": root.bottomGlowSensitivityVal,
                "bottom_glow_60fps": root.bottomGlow60FpsVal,
                "stats_interval": root.sysStatsIntervalVal,
                "osd_timeout": root.osdTimeoutVal,
                "clock_format": root.clockFormatVal,
                "clock_font_size": root.clockFontSizeVal,
                "battery_warning_threshold": root.batteryWarningThresholdVal,
                "expand_tension": root.expandSpringTension,
                "expand_damping": root.expandSpringDamping,
                "tab_tension": root.tabSpringTension,
                "tab_damping": root.tabSpringDamping,
                "highlight_anim_type": root.highlightAnimTypeVal,
                "highlight_spring_tension": root.highlightSpringTensionVal,
                "highlight_spring_damping": root.highlightSpringDampingVal,
                "grid_anim_duration": root.gridAnimDurationVal,
                "aurora_enabled": root.auroraEnabledVal,
                "aurora_idle_visible": root.auroraIdleVisibleVal,
                "aurora_color_mode": root.auroraColorModeVal,
                "aurora_custom_color": root.auroraCustomColorVal,
                "aurora_intensity": root.auroraIntensityVal,
                "aurora_speed": root.auroraSpeedVal,
                "aurora_rim_enabled": root.auroraRimEnabledVal,
                "aurora_rim_opacity": root.auroraRimOpacityVal,
                "aurora_rim_thickness": root.auroraRimThicknessVal,
                "aurora_comet_enabled": root.auroraCometEnabledVal,
                "aurora_comet_flare": root.auroraCometFlareVal,
                "aurora_breath_enabled": root.auroraBreathEnabledVal,
                "aurora_breath_speed": root.auroraBreathSpeedVal,
                "aurora_audio_reactive": root.auroraAudioReactiveVal,
                "aurora_audio_gain": root.auroraAudioGainVal,
                "aurora_motion_reactive": root.auroraMotionReactiveVal,
                "aurora_fps_mode": root.auroraFpsModeVal
            }
        };

        applyProc.command = ["python3", Quickshell.shellDir + "/scripts/hyprland/apply_all_settings.py", JSON.stringify(payload)];
        applyProc.running = true;
    }

    function resetToDefaults() {
        if (root.currentTab === 0) {
            root.gapsInVal = 5;
            root.gapsOutVal = 10;
            root.roundingVal = 10;
            root.borderWidthVal = 2;
            root.blurEnabledVal = true;
            root.layoutVal = "dwindle";
            root.animationsEnabledVal = true;
            root.activeOpacityVal = 1.0;
            root.inactiveOpacityVal = 1.0;
            root.shadowEnabledVal = true;
            root.shadowRangeVal = 4;
            root.dimInactiveVal = false;
            root.masterRatioVal = 0.55;
            root.blurSizeVal = 8;
            root.blurPassesVal = 3;
            root.inputSensitivityVal = 0.0;
            root.inputTapToClickVal = false;
            root.inputNaturalScrollVal = false;
        } else if (root.currentTab === 1) {
            root.notchAutoClose = 5000;
            root.notchCompactWidth = 130;
            root.notchExpandedHeight = 136;
            root.notchBottomRadius = 22;
            root.drippingEarsVal = true;
            root.workspaceOverlayVal = true;
            root.workspaceTimeoutVal = 2500;
            root.wsAnimTypeVal = "stretch";
            root.buttonAnimsVal = true;
            root.buttonSpeedVal = 180;
            root.expandSpringTension = Style.springExpandTension;
            root.expandSpringDamping = Style.springExpandDamping;
            root.tabSpringTension = Style.springTabTension;
            root.tabSpringDamping = Style.springTabDamping;
        } else if (root.currentTab === 2) {
            root.auroraEnabledVal = true;
            root.auroraIdleVisibleVal = true;
            root.auroraColorModeVal = "wallpaper";
            root.auroraCustomColorVal = "#0A84FF";
            root.auroraIntensityVal = 1.0;
            root.auroraSpeedVal = 1.0;
            root.auroraRimEnabledVal = true;
            root.auroraRimOpacityVal = 0.11;
            root.auroraRimThicknessVal = 0.85;
            root.auroraCometEnabledVal = true;
            root.auroraCometFlareVal = 1.0;
            root.auroraBreathEnabledVal = true;
            root.auroraBreathSpeedVal = 5.5;
            root.auroraAudioReactiveVal = true;
            root.auroraAudioGainVal = 1.0;
            root.auroraMotionReactiveVal = true;
            root.auroraFpsModeVal = "adaptive";
        } else if (root.currentTab === 3) {
            root.visualizerEnabledVal = true;
            root.visualizerStyleVal = "bars";
            root.visualizerHeightVal = 16;
            root.visualizerBarCountVal = 12;
            root.visualizerWaveWidthVal = 2;
            root.visualizerPulsarScaleVal = 1.2;
            root.visualizerTimeoutVal = 0;
            root.visualizerPauseDelayVal = 1000;
            root.bottomGlowEnabledVal = true;
            root.bottomGlowHeightVal = 150;
            root.bottomGlowOpacityVal = 0.75;
            root.bottomGlowSensitivityVal = 1.0;
            root.bottomGlow60FpsVal = false;
        } else if (root.currentTab === 4) {
            root.highlightAnimTypeVal = "spring";
            root.highlightSpringTensionVal = 5.5;
            root.highlightSpringDampingVal = 0.25;
            root.gridAnimDurationVal = 120;
            root.wallTypeVal = "outer";
            root.wallDurationVal = 0.5;
            root.wallpaperDirVal = "";
            root.clockFormatVal = "h:mm A";
            root.clockFontSizeVal = 14;
            root.batteryWarningThresholdVal = 20;
            root.osdTimeoutVal = 2000;
            root.sysStatsIntervalVal = 2000;
        }
        root.hasPendingChanges = true;
    }

    // =========================================================================
    // REUSABLE APPLE DARK GLASS COMPONENTS
    // =========================================================================

    component SettingsCard: Rectangle {
        id: cardRoot
        property string titleText: ""
        property string iconName: "settings"
        default property alias content: innerCol.data

        Layout.fillWidth: true
        implicitHeight: innerCol.implicitHeight + 28
        radius: 14
        color: "#11FFFFFF"
        border.color: "#1EFFFFFF"
        border.width: 1

        ColumnLayout {
            id: innerCol
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                Layout.bottomMargin: 2
                spacing: 8
                M3Icon { name: cardRoot.iconName; size: 13; color: Style.accent }
                Text {
                    text: cardRoot.titleText.toUpperCase()
                    font.family: Style.fontFamily
                    font.pixelSize: 10
                    font.weight: Style.fontWeightBold
                    font.letterSpacing: 0.7
                    color: Style.textSecondary
                }
            }
        }
    }

    component RowDivider: Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: "#14FFFFFF"
    }

    component SliderRow: ColumnLayout {
        id: slRow
        property string label: ""
        property string subtitle: ""
        property string valueText: ""
        property real from: 0
        property real to: 100
        property real stepSize: 1
        property real value: 0
        signal valueChangedByUser(real newVal)

        Layout.fillWidth: true
        spacing: 4

        RowLayout {
            Layout.fillWidth: true
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Text {
                    text: slRow.label
                    font.family: Style.fontFamily
                    font.pixelSize: Style.fontSizeNormal
                    font.weight: Style.fontWeightMedium
                    color: Style.textBright
                }
                Text {
                    visible: slRow.subtitle !== ""
                    text: slRow.subtitle
                    font.family: Style.fontFamily
                    font.pixelSize: 11
                    color: Style.textMuted
                }
            }
            Item { Layout.fillWidth: true }
            Rectangle {
                implicitWidth: Math.max(46, valLbl.implicitWidth + 14)
                implicitHeight: 22
                radius: 7
                color: "#14FFFFFF"
                border.color: "#1FFFFFFF"
                border.width: 1
                Text {
                    id: valLbl
                    anchors.centerIn: parent
                    text: slRow.valueText
                    font.family: Style.fontFamilyMono
                    font.pixelSize: 11
                    font.weight: Style.fontWeightBold
                    color: Style.accent
                }
            }
        }

        CustomSlider {
            Layout.fillWidth: true
            from: slRow.from
            to: slRow.to
            stepSize: slRow.stepSize
            value: slRow.value
            onMoved: function(val) {
                slRow.valueChangedByUser(val);
                root.hasPendingChanges = true;
            }
        }
    }

    component SwitchRow: RowLayout {
        id: swRow
        property string label: ""
        property string subtitle: ""
        property bool checked: false
        signal toggledByUser(bool val)

        Layout.fillWidth: true
        spacing: 12
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            Text {
                text: swRow.label
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeNormal
                font.weight: Style.fontWeightMedium
                color: Style.textBright
            }
            Text {
                visible: swRow.subtitle !== ""
                text: swRow.subtitle
                font.family: Style.fontFamily
                font.pixelSize: 11
                color: Style.textMuted
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
        }
        CustomSwitch {
            checked: swRow.checked
            onToggled: function(val) {
                swRow.toggledByUser(val);
                root.hasPendingChanges = true;
            }
        }
    }

    component OptionPillsRow: RowLayout {
        id: optRow
        property string label: ""
        property string subtitle: ""
        property int controlWidth: 240
        property var options: []
        property var currentValue: ""
        signal optionChosen(var val)

        Layout.fillWidth: true
        spacing: 12
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            Text {
                text: optRow.label
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeNormal
                font.weight: Style.fontWeightMedium
                color: Style.textBright
            }
            Text {
                visible: optRow.subtitle !== ""
                text: optRow.subtitle
                font.family: Style.fontFamily
                font.pixelSize: 11
                color: Style.textMuted
            }
        }
        Rectangle {
            implicitWidth: optRow.controlWidth
            implicitHeight: 30
            radius: 10
            color: "#14FFFFFF"
            border.color: "#1EFFFFFF"
            border.width: 1
            RowLayout {
                anchors.fill: parent
                anchors.margins: 2
                spacing: 2
                Repeater {
                    model: optRow.options
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 8
                        readonly property bool isAct: optRow.currentValue === modelData.value
                        readonly property bool canClick: modelData.clickable !== false
                        color: isAct ? Style.accent : (pillM.containsMouse && canClick ? "#16FFFFFF" : "transparent")
                        opacity: (!canClick && !isAct) ? 0.50 : 1.0
                        Behavior on color { ColorAnimation { duration: Style.animFast } }
                        Text {
                            anchors.centerIn: parent
                            text: modelData.label
                            font.family: Style.fontFamily
                            font.pixelSize: 11
                            font.weight: isAct ? Style.fontWeightBold : Style.fontWeightMedium
                            color: isAct ? root.accentInk : Style.textLight
                        }
                        MouseArea {
                            id: pillM
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: canClick
                            cursorShape: canClick ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: {
                                optRow.optionChosen(modelData.value);
                                root.hasPendingChanges = true;
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // MAIN APPLE DARK GLASS WINDOW
    // =========================================================================

    FocusScope {
        id: mainScope
        anchors.fill: parent
        focus: root.isOpen

        Rectangle {
            id: mainCard
            anchors.fill: parent
            anchors.margins: 14
            radius: 22
            color: "#FC0C0C0F"
            border.width: 0

            scale: root.isOpen ? 1.0 : 0.96
            opacity: root.isOpen ? 1.0 : 0.0
            Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.28 } }
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutQuad } }

            // Subtle ambient top glass sheen constrained strictly inside rounded corners
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 96
                topLeftRadius: 22
                topRightRadius: 22
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(root.previewBaseColor.r, root.previewBaseColor.g, root.previewBaseColor.b, 0.09) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            // Crisp outer hairline border drawn above child surfaces so corners stay razor-clean
            Rectangle {
                z: 50
                anchors.fill: parent
                radius: 22
                color: "transparent"
                border.color: "#2AFFFFFF"
                border.width: 1
            }

            RowLayout {
                anchors.fill: parent
                spacing: 0

                // =============================================================
                // LEFT SIDEBAR
                // =============================================================
                Rectangle {
                    Layout.fillHeight: true
                    implicitWidth: 196
                    color: "#09FFFFFF"
                    topLeftRadius: 22
                    bottomLeftRadius: 22

                    Rectangle {
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.right: parent.right
                        width: 1
                        color: "#16FFFFFF"
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        anchors.topMargin: 20
                        anchors.bottomMargin: 16
                        spacing: 12

                        // Unmistakable section title (no tab-like icon box or redundant subtitle)
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            Text {
                                Layout.leftMargin: 8
                                text: "Settings"
                                font.family: Style.fontFamilyDisplay
                                font.pixelSize: 20
                                font.weight: Style.fontWeightBold
                                color: Style.textPrimary
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 1
                                color: "#14FFFFFF"
                            }
                        }

                        // Monochrome + accent-tinted navigation items with smooth spring active pill
                        Item {
                            id: navHost
                            Layout.fillWidth: true
                            implicitHeight: navCol.implicitHeight

                            Rectangle {
                                id: navGlider
                                width: navHost.width
                                height: 36
                                radius: 10
                                color: "#18FFFFFF"
                                border.color: "#24FFFFFF"
                                border.width: 1
                                y: {
                                    var it = navRepeater.count > 0 ? navRepeater.itemAt(root.currentTab) : null;
                                    return it ? it.y : 0;
                                }
                                Behavior on y {
                                    SpringAnimation {
                                        spring: root.tabSpringTension
                                        damping: root.tabSpringDamping
                                        epsilon: 0.2
                                    }
                                }
                            }

                            ColumnLayout {
                                id: navCol
                                width: parent.width
                                spacing: 4

                                Repeater {
                                    id: navRepeater
                                    model: root.pageMeta
                                    delegate: Item {
                                        Layout.fillWidth: true
                                        implicitHeight: 36

                                        readonly property bool isActive: root.currentTab === index

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: 10
                                            color: (!isActive && navM.containsMouse) ? "#0FFFFFFF" : "transparent"
                                            Behavior on color { ColorAnimation { duration: 120 } }
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 11
                                            anchors.rightMargin: 11
                                            spacing: 10

                                            M3Icon {
                                                name: modelData.icon
                                                size: 16
                                                color: isActive ? Style.accent : (navM.containsMouse ? Style.textBright : Style.textSecondary)
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: modelData.title
                                                font.family: Style.fontFamily
                                                font.pixelSize: 13
                                                font.weight: isActive ? Style.fontWeightSemibold : Style.fontWeightMedium
                                                color: isActive ? Style.textPrimary : (navM.containsMouse ? Style.textBright : Style.textLight)
                                            }
                                        }

                                        MouseArea {
                                            id: navM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.currentTab = index
                                        }
                                    }
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }
                    }
                }

                // =============================================================
                // RIGHT CONTENT PANE
                // =============================================================
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    // Clean page header matching Apple Dark Glass theme
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 22
                        Layout.rightMargin: 18
                        Layout.topMargin: 18
                        Layout.bottomMargin: 14
                        spacing: 10

                        M3Icon {
                            name: root.pageMeta[root.currentTab].icon
                            size: 19
                            color: Style.accent
                        }

                        Text {
                            text: root.pageMeta[root.currentTab].title
                            font.family: Style.fontFamilyDisplay
                            font.pixelSize: 18
                            font.weight: Style.fontWeightBold
                            color: Style.textPrimary
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            width: 30; height: 30; radius: 15
                            color: closeM.containsMouse ? Style.danger : "#16FFFFFF"
                            border.color: "#24FFFFFF"
                            border.width: 1
                            scale: (root.buttonAnimsVal && closeM.pressed) ? 0.90 : ((root.buttonAnimsVal && closeM.containsMouse) ? 1.07 : 1.0)
                            Behavior on scale { enabled: root.buttonAnimsVal; SpringAnimation { spring: 5.5; damping: 0.25 } }
                            Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutQuad } }
                            M3Icon {
                                anchors.centerIn: parent
                                name: "close"
                                size: 13
                                color: closeM.containsMouse ? "#FFFFFF" : Style.textLight
                            }
                            MouseArea {
                                id: closeM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.isOpen = false
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 1
                        color: "#16FFFFFF"
                    }

                    // Scrollable page body
                    Flickable {
                        id: flickView
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.leftMargin: 20
                        Layout.rightMargin: 12
                        Layout.topMargin: 14
                        Layout.bottomMargin: 10
                        contentWidth: width
                        contentHeight: activeCol.implicitHeight + 18
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        ScrollBar.vertical: ScrollBar {
                            id: vScroll
                            active: flickView.moving || flickView.dragging
                            policy: ScrollBar.AsNeeded
                            contentItem: Rectangle {
                                implicitWidth: 4
                                radius: 2
                                color: Style.accent
                                opacity: vScroll.active ? 0.85 : 0.22
                                Behavior on opacity { NumberAnimation { duration: 200 } }
                            }
                        }

                        Connections {
                            target: root
                            function onCurrentTabChanged() { flickView.contentY = 0; }
                        }

                        Item {
                            id: activeCol
                            width: flickView.width - 10
                            height: implicitHeight
                            implicitHeight: tabLoader.item ? tabLoader.item.implicitHeight : 0

                            Loader {
                                id: tabLoader
                                width: parent.width
                                active: root.isOpen
                                sourceComponent: {
                                    if (root.currentTab === 0) return tab0Comp;
                                    if (root.currentTab === 1) return tab1Comp;
                                    if (root.currentTab === 2) return tab2Comp;
                                    if (root.currentTab === 3) return tab3Comp;
                                    if (root.currentTab === 4) return tab4Comp;
                                    return null;
                                }
                            }

                            // =================================================
                            // TAB 0: HYPRLAND
                            // =================================================
                            Component {
                                id: tab0Comp
                                ColumnLayout {
                                    width: parent ? parent.width : activeCol.width
                                    spacing: 12

                                SettingsCard {
                                    titleText: "Window Layout & Tiling"
                                    iconName: "space_dashboard"
                                    OptionPillsRow {
                                        label: "Layout Engine"; controlWidth: 180
                                        currentValue: root.layoutVal
                                        options: [{ label: "Dwindle", value: "dwindle" }, { label: "Master", value: "master" }]
                                        onOptionChosen: function(v) { root.layoutVal = v; }
                                    }
                                    RowDivider { visible: root.layoutVal === "master" }
                                    SliderRow {
                                        visible: root.layoutVal === "master"
                                        label: "Master Window Ratio"
                                        valueText: Math.round(root.masterRatioVal * 100) + " %"
                                        from: 0.35; to: 0.75; stepSize: 0.05; value: root.masterRatioVal
                                        onValueChangedByUser: function(v) { root.masterRatioVal = Number(v.toFixed(2)); }
                                    }
                                    RowDivider {}
                                    SliderRow {
                                        label: "Inner Window Gaps"; valueText: root.gapsInVal + " px"
                                        from: 0; to: 30; stepSize: 1; value: root.gapsInVal
                                        onValueChangedByUser: function(v) { root.gapsInVal = Math.round(v); }
                                    }
                                    RowDivider {}
                                    SliderRow {
                                        label: "Outer Screen Gaps"; valueText: root.gapsOutVal + " px"
                                        from: 0; to: 50; stepSize: 1; value: root.gapsOutVal
                                        onValueChangedByUser: function(v) { root.gapsOutVal = Math.round(v); }
                                    }
                                }

                                SettingsCard {
                                    titleText: "Decoration, Borders & Opacity"
                                    iconName: "palette"
                                    SliderRow {
                                        label: "Window Corner Rounding"; valueText: root.roundingVal + " px"
                                        from: 0; to: 30; stepSize: 1; value: root.roundingVal
                                        onValueChangedByUser: function(v) { root.roundingVal = Math.round(v); }
                                    }
                                    RowDivider {}
                                    SliderRow {
                                        label: "Border Thickness"; valueText: root.borderWidthVal + " px"
                                        from: 0; to: 8; stepSize: 1; value: root.borderWidthVal
                                        onValueChangedByUser: function(v) { root.borderWidthVal = Math.round(v); }
                                    }
                                    RowDivider {}
                                    SliderRow {
                                        label: "Active Window Opacity"; valueText: Math.round(root.activeOpacityVal * 100) + " %"
                                        from: 0.50; to: 1.00; stepSize: 0.05; value: root.activeOpacityVal
                                        onValueChangedByUser: function(v) { root.activeOpacityVal = Number(v.toFixed(2)); }
                                    }
                                    RowDivider {}
                                    SliderRow {
                                        label: "Inactive Window Opacity"; valueText: Math.round(root.inactiveOpacityVal * 100) + " %"
                                        from: 0.50; to: 1.00; stepSize: 0.05; value: root.inactiveOpacityVal
                                        onValueChangedByUser: function(v) { root.inactiveOpacityVal = Number(v.toFixed(2)); }
                                    }
                                    RowDivider {}
                                    SwitchRow {
                                        label: "Dim Inactive Windows"
                                        checked: root.dimInactiveVal
                                        onToggledByUser: function(v) { root.dimInactiveVal = v; }
                                    }
                                }

                                SettingsCard {
                                    titleText: "Blur & Window Shadows"
                                    iconName: "blur_on"
                                    SwitchRow {
                                        label: "Dual Kawase Background Blur"
                                        checked: root.blurEnabledVal
                                        onToggledByUser: function(v) { root.blurEnabledVal = v; }
                                    }
                                    RowDivider { visible: root.blurEnabledVal }
                                    SliderRow {
                                        visible: root.blurEnabledVal
                                        label: "Blur Radius Size"; valueText: root.blurSizeVal + " px"
                                        from: 1; to: 20; stepSize: 1; value: root.blurSizeVal
                                        onValueChangedByUser: function(v) { root.blurSizeVal = Math.round(v); }
                                    }
                                    RowDivider { visible: root.blurEnabledVal }
                                    SliderRow {
                                        visible: root.blurEnabledVal
                                        label: "Blur Passes"; valueText: root.blurPassesVal.toString()
                                        from: 1; to: 5; stepSize: 1; value: root.blurPassesVal
                                        onValueChangedByUser: function(v) { root.blurPassesVal = Math.round(v); }
                                    }
                                    RowDivider {}
                                    SwitchRow {
                                        label: "Window Drop Shadow"
                                        checked: root.shadowEnabledVal
                                        onToggledByUser: function(v) { root.shadowEnabledVal = v; }
                                    }
                                    RowDivider { visible: root.shadowEnabledVal }
                                    SliderRow {
                                        visible: root.shadowEnabledVal
                                        label: "Shadow Spread Range"; valueText: root.shadowRangeVal + " px"
                                        from: 1; to: 30; stepSize: 1; value: root.shadowRangeVal
                                        onValueChangedByUser: function(v) { root.shadowRangeVal = Math.round(v); }
                                    }
                                }

                                SettingsCard {
                                    titleText: "Animations & Touchpad Input"
                                    iconName: "touch_app"
                                    SwitchRow {
                                        label: "Hyprland Window Animations"
                                        checked: root.animationsEnabledVal
                                        onToggledByUser: function(v) { root.animationsEnabledVal = v; }
                                    }
                                    RowDivider {}
                                    SliderRow {
                                        label: "Pointer Sensitivity"; valueText: root.inputSensitivityVal.toFixed(2)
                                        from: -1.0; to: 1.0; stepSize: 0.05; value: root.inputSensitivityVal
                                        onValueChangedByUser: function(v) { root.inputSensitivityVal = Number(v.toFixed(2)); }
                                    }
                                    RowDivider {}
                                    SwitchRow {
                                        label: "Touchpad Tap-to-Click"
                                        checked: root.inputTapToClickVal
                                        onToggledByUser: function(v) { root.inputTapToClickVal = v; }
                                    }
                                    RowDivider {}
                                    SwitchRow {
                                        label: "Touchpad Natural Scrolling"
                                        checked: root.inputNaturalScrollVal
                                        onToggledByUser: function(v) { root.inputNaturalScrollVal = v; }
                                    }
                                }
                                }
                            }

                            // =================================================
                            // TAB 1: NOTCH GEOMETRY & MOTION
                            // =================================================
                            Component {
                                id: tab1Comp
                                ColumnLayout {
                                    width: parent ? parent.width : activeCol.width
                                    spacing: 12

                                SettingsCard {
                                    titleText: "Dimensions & Geometry"
                                    iconName: "aspect_ratio"
                                    SliderRow {
                                        label: "Compact Idle Pill Width"
                                        valueText: root.notchCompactWidth + " px"
                                        from: 120; to: 220; stepSize: 5; value: root.notchCompactWidth
                                        onValueChangedByUser: function(v) { root.notchCompactWidth = Math.round(v); }
                                    }
                                    RowDivider {}
                                    SliderRow {
                                        label: "Expanded Panel Height"
                                        valueText: root.notchExpandedHeight + " px"
                                        from: 120; to: 190; stepSize: 2; value: root.notchExpandedHeight
                                        onValueChangedByUser: function(v) { root.notchExpandedHeight = Math.round(v); }
                                    }
                                    RowDivider {}
                                    SliderRow {
                                        label: "Bottom Corner Radius"; valueText: root.notchBottomRadius + " px"
                                        from: 14; to: 28; stepSize: 1; value: root.notchBottomRadius
                                        onValueChangedByUser: function(v) { root.notchBottomRadius = Math.round(v); }
                                    }
                                    RowDivider {}
                                    SliderRow {
                                        label: "Auto-Close Idle Timeout"
                                        valueText: root.notchAutoClose === 0 ? "Never" : (root.notchAutoClose / 1000.0).toFixed(1) + " s"
                                        from: 0; to: 15000; stepSize: 1000; value: root.notchAutoClose
                                        onValueChangedByUser: function(v) { root.notchAutoClose = Math.round(v); }
                                    }
                                    RowDivider {}
                                    SwitchRow {
                                        label: "Concave Dripping Ears"
                                        checked: root.drippingEarsVal
                                        onToggledByUser: function(v) { root.drippingEarsVal = v; }
                                    }
                                }

                                SettingsCard {
                                    titleText: "Workspace Switch Overlay"
                                    iconName: "view_carousel"
                                    SwitchRow {
                                        label: "Show Workspace Indicator on Switch"
                                        checked: root.workspaceOverlayVal
                                        onToggledByUser: function(v) { root.workspaceOverlayVal = v; }
                                    }
                                    RowDivider { visible: root.workspaceOverlayVal }
                                    SliderRow {
                                        visible: root.workspaceOverlayVal
                                        label: "Auto-Dismiss Timeout"; valueText: (root.workspaceTimeoutVal / 1000.0).toFixed(1) + " s"
                                        from: 1000; to: 5000; stepSize: 500; value: root.workspaceTimeoutVal
                                        onValueChangedByUser: function(v) { root.workspaceTimeoutVal = Math.round(v); }
                                    }
                                    RowDivider { visible: root.workspaceOverlayVal }
                                    OptionPillsRow {
                                        visible: root.workspaceOverlayVal
                                        label: "Indicator Physics Style"; controlWidth: 180
                                        currentValue: root.wsAnimTypeVal
                                        options: [{ label: "Stretch", value: "stretch" }, { label: "Smooth", value: "smooth" }]
                                        onOptionChosen: function(v) { root.wsAnimTypeVal = v; }
                                    }
                                }

                                SettingsCard {
                                    titleText: "Spring Physics & Motion Dynamics"
                                    iconName: "tune"
                                    OptionPillsRow {
                                        label: "Motion Profile"; controlWidth: 270
                                        currentValue: root.motionPresetName
                                        options: [
                                            { label: "Bouncy", value: "bouncy" },
                                            { label: "Snappy", value: "snappy" },
                                            { label: "Gentle", value: "gentle" },
                                            { label: "Custom", value: "custom", clickable: false }
                                        ]
                                        onOptionChosen: function(v) {
                                            if (v === "bouncy") {
                                                root.expandSpringTension = 4.5; root.expandSpringDamping = 0.22;
                                                root.tabSpringTension = 4.5; root.tabSpringDamping = 0.30;
                                            } else if (v === "snappy") {
                                                root.expandSpringTension = 6.5; root.expandSpringDamping = 0.45;
                                                root.tabSpringTension = 7.0; root.tabSpringDamping = 0.40;
                                            } else if (v === "gentle") {
                                                root.expandSpringTension = 3.5; root.expandSpringDamping = 0.35;
                                                root.tabSpringTension = 4.0; root.tabSpringDamping = 0.30;
                                            }
                                        }
                                    }
                                    RowDivider {}
                                    SliderRow {
                                        label: "Expand / Collapse Stiffness"; valueText: root.expandSpringTension.toFixed(1)
                                        from: 2.0; to: 9.0; stepSize: 0.1; value: root.expandSpringTension
                                        onValueChangedByUser: function(v) { root.expandSpringTension = Number(v.toFixed(1)); }
                                    }
                                    RowDivider {}
                                    SliderRow {
                                        label: "Expand / Collapse Damping"; valueText: root.expandSpringDamping.toFixed(2)
                                        from: 0.10; to: 0.80; stepSize: 0.02; value: root.expandSpringDamping
                                        onValueChangedByUser: function(v) { root.expandSpringDamping = Number(v.toFixed(2)); }
                                    }
                                    RowDivider {}
                                    SliderRow {
                                        label: "Tab Glider Stiffness"; valueText: root.tabSpringTension.toFixed(1)
                                        from: 2.0; to: 9.0; stepSize: 0.1; value: root.tabSpringTension
                                        onValueChangedByUser: function(v) { root.tabSpringTension = Number(v.toFixed(1)); }
                                    }
                                    RowDivider {}
                                    SliderRow {
                                        label: "Tab Glider Damping"; valueText: root.tabSpringDamping.toFixed(2)
                                        from: 0.10; to: 0.80; stepSize: 0.02; value: root.tabSpringDamping
                                        onValueChangedByUser: function(v) { root.tabSpringDamping = Number(v.toFixed(2)); }
                                    }
                                }

                                SettingsCard {
                                    titleText: "Tactile Micro-Animations"
                                    iconName: "mouse"
                                    SwitchRow {
                                        label: "Interactive Button Spring Feedback"
                                        checked: root.buttonAnimsVal
                                        onToggledByUser: function(v) { root.buttonAnimsVal = v; }
                                    }
                                    RowDivider { visible: root.buttonAnimsVal }
                                    OptionPillsRow {
                                        visible: root.buttonAnimsVal
                                        label: "Animation Speed"; controlWidth: 220
                                        currentValue: root.buttonSpeedVal
                                        options: [{ label: "Fast", value: 120 }, { label: "Smooth", value: 180 }, { label: "Gentle", value: 250 }]
                                        onOptionChosen: function(v) { root.buttonSpeedVal = v; }
                                    }
                                }
                                }
                            }

                            // =================================================
                            // TAB 2: AURORA & RIM (WITH LIVE SHADER PREVIEW)
                            // =================================================
                            Component {
                                id: tab2Comp
                                ColumnLayout {
                                    width: parent ? parent.width : activeCol.width
                                    spacing: 12

                                // Live interactive GPU preview card
                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: 158
                                    radius: 14
                                    border.color: "#24FFFFFF"
                                    border.width: 1
                                    clip: true
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: "#1A1A22" }
                                        GradientStop { position: 1.0; color: "#101015" }
                                    }

                                    // Simulated top bezel strip
                                    Rectangle {
                                        anchors.top: parent.top
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        height: 1
                                        color: "#2EFFFFFF"
                                    }

                                    // Live preview notch pill (uses exact production shader!)
                                    Item {
                                        // Live preview mini-notch height slightly tighter with filler removed
        id: previewNotchHost
                                        anchors.top: parent.top
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: 348
                                        height: 92

                                        readonly property real pEar: root.drippingEarsVal ? 22.0 : 0.0
                                        readonly property real pRadius: Math.min(26, Math.max(14, root.notchBottomRadius))

                                        // Solid OLED black concave ears behind rim shader (zero gap seamOverlap)
                                        Canvas {
                                            id: prevEarLeft
                                            z: 1
                                            visible: previewNotchHost.pEar > 0
                                            width: previewNotchHost.pEar + 2
                                            height: previewNotchHost.pEar
                                            anchors.top: previewNotchBody.top
                                            anchors.right: previewNotchBody.left
                                            anchors.rightMargin: -2
                                            onWidthChanged: requestPaint()
                                            onHeightChanged: requestPaint()
                                            onPaint: {
                                                var ctx = getContext("2d");
                                                ctx.clearRect(0, 0, width, height);
                                                var r = height;
                                                ctx.fillStyle = "#000000";
                                                ctx.beginPath();
                                                ctx.moveTo(width, 0);
                                                ctx.lineTo(0, 0);
                                                ctx.arc(0, r, r, -Math.PI / 2, 0, false);
                                                ctx.lineTo(width, r);
                                                ctx.closePath();
                                                ctx.fill();
                                            }
                                        }

                                        Canvas {
                                            id: prevEarRight
                                            z: 1
                                            visible: previewNotchHost.pEar > 0
                                            width: previewNotchHost.pEar + 2
                                            height: previewNotchHost.pEar
                                            anchors.top: previewNotchBody.top
                                            anchors.left: previewNotchBody.right
                                            anchors.leftMargin: -2
                                            onWidthChanged: requestPaint()
                                            onHeightChanged: requestPaint()
                                            onPaint: {
                                                var ctx = getContext("2d");
                                                ctx.clearRect(0, 0, width, height);
                                                var r = height;
                                                ctx.fillStyle = "#000000";
                                                ctx.beginPath();
                                                ctx.moveTo(0, 0);
                                                ctx.lineTo(width, 0);
                                                ctx.arc(width, r, r, -Math.PI / 2, -Math.PI, true);
                                                ctx.lineTo(0, r);
                                                ctx.closePath();
                                                ctx.fill();
                                            }
                                        }

                                        // Unified ear bloom + rim + comet shader
                                        ShaderEffect {
                                            id: previewRimEffect
                                            z: 4
                                            visible: root.auroraEnabledVal
                                            anchors.top: previewNotchBody.top
                                            anchors.horizontalCenter: previewNotchBody.horizontalCenter
                                            width: previewNotchBody.width + (previewNotchHost.pEar + 16.0) * 2
                                            height: previewNotchBody.height + 16.0
                                            fragmentShader: Qt.resolvedUrl("../shaders/notch_aurora.frag.qsb")
                                            blending: true

                                            property real u_time: root.previewPhase
                                            property real u_width: width
                                            property real u_height: height
                                            property real u_bodyW: previewNotchBody.width
                                            property real u_bodyH: previewNotchBody.height
                                            property real u_radius: previewNotchHost.pRadius
                                            property real u_ear: previewNotchHost.pEar
                                            property real u_intensity: 1.0
                                            property real u_audio: root.previewAudio
                                            property real u_beat: root.previewBeat
                                            property real u_motion: root.previewBeat * 0.65
                                            property real u_mode: 1.0
                                            property color u_colorDark: root.previewColorDark
                                            property color u_colorMid: root.previewColorMid
                                            property color u_colorBright: root.previewColorBright
                                            property vector4d u_wave: root.previewWave
                                            property vector4d u_pulse: root.previewPulse
                                            property vector4d u_auroraCfg: Qt.vector4d(
                                                root.auroraIntensityVal,
                                                root.auroraRimEnabledVal ? 1.0 : 0.0,
                                                root.auroraRimOpacityVal,
                                                root.auroraRimThicknessVal
                                            )
                                            property vector4d u_cometCfg: Qt.vector4d(
                                                root.auroraCometEnabledVal ? 1.0 : 0.0,
                                                root.auroraCometFlareVal,
                                                1.0,
                                                1.0
                                            )
                                        }

                                        Rectangle {
                                            id: previewNotchBody
                                            z: 2
                                            anchors.top: parent.top
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: 300
                                            height: 82
                                            color: "#000000"
                                            topLeftRadius: 0
                                            topRightRadius: 0
                                            bottomLeftRadius: previewNotchHost.pRadius
                                            bottomRightRadius: previewNotchHost.pRadius
                                            clip: true

                                            ShaderEffect {
                                                id: previewBloomEffect
                                                z: 0
                                                visible: root.auroraEnabledVal && root.auroraIntensityVal > 0.005
                                                anchors.fill: parent
                                                fragmentShader: Qt.resolvedUrl("../shaders/notch_aurora.frag.qsb")
                                                blending: true

                                                property real u_time: root.previewPhase
                                                property real u_width: width
                                                property real u_height: height
                                                property real u_bodyW: previewNotchBody.width
                                                property real u_bodyH: previewNotchBody.height
                                                property real u_radius: previewNotchHost.pRadius
                                                property real u_ear: 0.0
                                                property real u_intensity: 1.0
                                                property real u_audio: root.previewAudio
                                                property real u_beat: root.previewBeat
                                                property real u_motion: root.previewBeat * 0.65
                                                property real u_mode: 0.0
                                                property color u_colorDark: root.previewColorDark
                                                property color u_colorMid: root.previewColorMid
                                                property color u_colorBright: root.previewColorBright
                                                property vector4d u_wave: root.previewWave
                                                property vector4d u_pulse: root.previewPulse
                                                property vector4d u_auroraCfg: Qt.vector4d(
                                                    root.auroraIntensityVal,
                                                    root.auroraRimEnabledVal ? 1.0 : 0.0,
                                                    root.auroraRimOpacityVal,
                                                    root.auroraRimThicknessVal
                                                )
                                                property vector4d u_cometCfg: Qt.vector4d(
                                                    root.auroraCometEnabledVal ? 1.0 : 0.0,
                                                    root.auroraCometFlareVal,
                                                    1.0,
                                                    1.0
                                                )
                                            }

                                            // Clean mini-notch preview icon
                                            M3Icon {
                                                anchors.centerIn: parent
                                                name: root.auroraEnabledVal ? "music_note" : "visibility_off"
                                                size: 20
                                                color: root.auroraEnabledVal ? Style.textBright : Style.textMuted
                                            }
                                        }
                                    }

                                    // Bottom preview action
                                    RowLayout {
                                        anchors.bottom: parent.bottom
                                        anchors.right: parent.right
                                        anchors.margins: 12
                                        spacing: 8

                                        Rectangle {
                                            implicitWidth: 104
                                            implicitHeight: 26
                                            radius: 8
                                            color: pulseBtnM.containsMouse ? "#28FFFFFF" : "#18FFFFFF"
                                            border.color: "#2CFFFFFF"
                                            border.width: 1
                                            opacity: root.auroraEnabledVal ? 1.0 : 0.4
                                            RowLayout {
                                                anchors.centerIn: parent
                                                spacing: 5
                                                M3Icon { name: "bolt"; size: 12; color: root.previewBaseColor }
                                                Text {
                                                    text: "Pulse Beat"
                                                    font.family: Style.fontFamily
                                                    font.pixelSize: 11
                                                    font.weight: Style.fontWeightSemibold
                                                    color: Style.textPrimary
                                                }
                                            }
                                            MouseArea {
                                                id: pulseBtnM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                enabled: root.auroraEnabledVal
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    root._previewState.burstTimer = 0.85;
                                                    root._previewState.ripple = 0.0;
                                                }
                                            }
                                        }
                                    }
                                }

                                // Presets & Master Card
                                SettingsCard {
                                    titleText: "Presets & Visibility"
                                    iconName: "sparkles"
                                    OptionPillsRow {
                                        label: "Quick Preset"; controlWidth: 325
                                        currentValue: root.auroraPresetName
                                        options: [
                                            { label: "Subtle", value: "subtle" },
                                            { label: "Balanced", value: "balanced" },
                                            { label: "Vibrant", value: "vibrant" },
                                            { label: "Rim Only", value: "rim" },
                                            { label: "Off", value: "off" }
                                        ]
                                        onOptionChosen: function(v) { root.applyAuroraPreset(v); }
                                    }
                                    RowDivider {}
                                    SwitchRow {
                                        label: "Enable Aurora & Rim"
                                        checked: root.auroraEnabledVal
                                        onToggledByUser: function(v) { root.auroraEnabledVal = v; }
                                    }
                                    RowDivider { visible: root.auroraEnabledVal }
                                    SwitchRow {
                                        visible: root.auroraEnabledVal
                                        label: "Show While Collapsed & Idle"
                                        checked: root.auroraIdleVisibleVal
                                        onToggledByUser: function(v) { root.auroraIdleVisibleVal = v; }
                                    }
                                }

                                // Color Source & Swatches Card
                                SettingsCard {
                                    visible: root.auroraEnabledVal
                                    titleText: "Color Palette"
                                    iconName: "palette"
                                    OptionPillsRow {
                                        label: "Color Source"; controlWidth: 210
                                        currentValue: root.auroraColorModeVal
                                        options: [
                                            { label: "Wallpaper Sync", value: "wallpaper" },
                                            { label: "Custom", value: "custom" }
                                        ]
                                        onOptionChosen: function(v) { root.auroraColorModeVal = v; }
                                    }

                                    RowDivider { visible: root.auroraColorModeVal === "custom" }

                                    RowLayout {
                                        visible: root.auroraColorModeVal === "custom"
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Repeater {
                                            model: root.customSwatches
                                            delegate: Rectangle {
                                                width: 28; height: 28; radius: 14
                                                color: modelData.hex
                                                readonly property bool isSel: root.auroraCustomColorVal.toUpperCase() === modelData.hex.toUpperCase()
                                                border.color: isSel ? "#FFFFFF" : "#30FFFFFF"
                                                border.width: isSel ? 2.5 : 1
                                                scale: swatchM.containsMouse ? 1.12 : 1.0
                                                Behavior on scale { SpringAnimation { spring: 6.0; damping: 0.3 } }
                                                MouseArea {
                                                    id: swatchM
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        root.auroraCustomColorVal = modelData.hex;
                                                        root.hasPendingChanges = true;
                                                    }
                                                }
                                            }
                                        }

                                        Item { Layout.fillWidth: true }

                                        TextField {
                                            id: hexInput
                                            implicitWidth: 92
                                            implicitHeight: 30
                                            text: root.auroraCustomColorVal
                                            placeholderText: "#0A84FF"
                                            color: Style.textPrimary
                                            font.family: Style.fontFamilyMono
                                            font.pixelSize: 12
                                            horizontalAlignment: Text.AlignHCenter
                                            background: Rectangle {
                                                radius: 8
                                                color: "#16FFFFFF"
                                                border.color: hexInput.activeFocus ? Style.accent : "#26FFFFFF"
                                                border.width: 1
                                            }
                                            onTextEdited: {
                                                var t = text.trim();
                                                if (/^#[0-9a-fA-F]{6}$/.test(t)) {
                                                    root.auroraCustomColorVal = t.toUpperCase();
                                                    root.hasPendingChanges = true;
                                                }
                                            }
                                        }
                                    }
                                }

                                // Soft Blooms & Motion Card
                                SettingsCard {
                                    visible: root.auroraEnabledVal
                                    titleText: "Soft Blooms & Breathing"
                                    iconName: "blur_on"
                                    SliderRow {
                                        label: "Bloom Intensity"
                                        valueText: Math.round(root.auroraIntensityVal * 100) + " %"
                                        from: 0.0; to: 1.8; stepSize: 0.05; value: root.auroraIntensityVal
                                        onValueChangedByUser: function(v) { root.auroraIntensityVal = Number(v.toFixed(2)); }
                                    }
                                    RowDivider {}
                                    SliderRow {
                                        label: "Orbit & Drift Speed"; valueText: root.auroraSpeedVal.toFixed(2) + "x"
                                        from: 0.2; to: 2.5; stepSize: 0.05; value: root.auroraSpeedVal
                                        onValueChangedByUser: function(v) { root.auroraSpeedVal = Number(v.toFixed(2)); }
                                    }
                                    RowDivider {}
                                    SwitchRow {
                                        label: "Ambient Breathing Pulse"
                                        checked: root.auroraBreathEnabledVal
                                        onToggledByUser: function(v) { root.auroraBreathEnabledVal = v; }
                                    }
                                    RowDivider { visible: root.auroraBreathEnabledVal }
                                    SliderRow {
                                        visible: root.auroraBreathEnabledVal
                                        label: "Breath Cycle Duration"; valueText: root.auroraBreathSpeedVal.toFixed(1) + " s"
                                        from: 2.5; to: 10.0; stepSize: 0.5; value: root.auroraBreathSpeedVal
                                        onValueChangedByUser: function(v) { root.auroraBreathSpeedVal = Number(v.toFixed(1)); }
                                    }
                                }

                                // Outer Rim & Comet Card
                                SettingsCard {
                                    visible: root.auroraEnabledVal
                                    titleText: "Outer Rim & Perimeter Comet"
                                    iconName: "tune"
                                    SwitchRow {
                                        label: "Hairline Base Rim"
                                        checked: root.auroraRimEnabledVal
                                        onToggledByUser: function(v) { root.auroraRimEnabledVal = v; }
                                    }
                                    RowDivider { visible: root.auroraRimEnabledVal }
                                    SliderRow {
                                        visible: root.auroraRimEnabledVal
                                        label: "Base Rim Opacity"; valueText: Math.round(root.auroraRimOpacityVal * 100) + " %"
                                        from: 0.02; to: 0.45; stepSize: 0.01; value: root.auroraRimOpacityVal
                                        onValueChangedByUser: function(v) { root.auroraRimOpacityVal = Number(v.toFixed(2)); }
                                    }
                                    RowDivider { visible: root.auroraRimEnabledVal || root.auroraCometEnabledVal }
                                    SliderRow {
                                        visible: root.auroraRimEnabledVal || root.auroraCometEnabledVal
                                        label: "Rim Thickness"; valueText: root.auroraRimThicknessVal.toFixed(2) + " px"
                                        from: 0.40; to: 2.00; stepSize: 0.05; value: root.auroraRimThicknessVal
                                        onValueChangedByUser: function(v) { root.auroraRimThicknessVal = Number(v.toFixed(2)); }
                                    }
                                    RowDivider {}
                                    SwitchRow {
                                        label: "Moving Perimeter Comet"
                                        checked: root.auroraCometEnabledVal
                                        onToggledByUser: function(v) { root.auroraCometEnabledVal = v; }
                                    }
                                    RowDivider { visible: root.auroraCometEnabledVal }
                                    SliderRow {
                                        visible: root.auroraCometEnabledVal
                                        label: "Comet Flare & Halo"; valueText: Math.round(root.auroraCometFlareVal * 100) + " %"
                                        from: 0.20; to: 2.00; stepSize: 0.05; value: root.auroraCometFlareVal
                                        onValueChangedByUser: function(v) { root.auroraCometFlareVal = Number(v.toFixed(2)); }
                                    }
                                }

                                // Audio Reactivity & Performance Card
                                SettingsCard {
                                    visible: root.auroraEnabledVal
                                    titleText: "Reactivity & Performance"
                                    iconName: "bolt"
                                    SwitchRow {
                                        label: "Audio Reactivity"
                                        checked: root.auroraAudioReactiveVal
                                        onToggledByUser: function(v) { root.auroraAudioReactiveVal = v; }
                                    }
                                    RowDivider { visible: root.auroraAudioReactiveVal }
                                    SliderRow {
                                        visible: root.auroraAudioReactiveVal
                                        label: "Audio Sensitivity"; valueText: Math.round(root.auroraAudioGainVal * 100) + " %"
                                        from: 0.30; to: 2.00; stepSize: 0.05; value: root.auroraAudioGainVal
                                        onValueChangedByUser: function(v) { root.auroraAudioGainVal = Number(v.toFixed(2)); }
                                    }
                                    RowDivider {}
                                    SwitchRow {
                                        label: "Directional Motion Waves"
                                        checked: root.auroraMotionReactiveVal
                                        onToggledByUser: function(v) { root.auroraMotionReactiveVal = v; }
                                    }
                                    RowDivider {}
                                    OptionPillsRow {
                                        label: "Frame Pacing"
                                        controlWidth: 230
                                        currentValue: root.auroraFpsModeVal
                                        options: [
                                            { label: "Adaptive", value: "adaptive" },
                                            { label: "60 FPS", value: "60" },
                                            { label: "30 FPS", value: "30" }
                                        ]
                                        onOptionChosen: function(v) { root.auroraFpsModeVal = v; }
                                    }
                                }
                                }
                            }

                            // =================================================
                            // TAB 3: MUSIC VISUALIZER
                            // =================================================
                            Component {
                                id: tab3Comp
                                ColumnLayout {
                                    width: parent ? parent.width : activeCol.width
                                    spacing: 12

                                SettingsCard {
                                    titleText: "Overlay & Rendering Style"
                                    iconName: "graphic_eq"
                                    SwitchRow {
                                        label: "Compact Music Visualizer"
                                        checked: root.visualizerEnabledVal
                                        onToggledByUser: function(v) { root.visualizerEnabledVal = v; }
                                    }
                                    RowDivider { visible: root.visualizerEnabledVal }
                                    OptionPillsRow {
                                        visible: root.visualizerEnabledVal
                                        label: "Rendering Style"; controlWidth: 220
                                        currentValue: root.visualizerStyleVal
                                        options: [{ label: "Bars", value: "bars" }, { label: "Wave", value: "wave" }, { label: "Pulsar", value: "pulsar" }]
                                        onOptionChosen: function(v) { root.visualizerStyleVal = v; }
                                    }
                                }

                                SettingsCard {
                                    visible: root.visualizerEnabledVal
                                    titleText: "Spectrum Dimensions"
                                    iconName: "tune"
                                    SliderRow {
                                        visible: root.visualizerStyleVal === "bars"
                                        label: "Spectrum Bar Count"; valueText: root.visualizerBarCountVal + " bars"
                                        from: 8; to: 24; stepSize: 2; value: root.visualizerBarCountVal
                                        onValueChangedByUser: function(v) { root.visualizerBarCountVal = Math.round(v); }
                                    }
                                    RowDivider { visible: root.visualizerStyleVal === "bars" }
                                    SliderRow {
                                        label: "Visualizer Peak Height"; valueText: root.visualizerHeightVal + " px"
                                        from: 10; to: 24; stepSize: 1; value: root.visualizerHeightVal
                                        onValueChangedByUser: function(v) { root.visualizerHeightVal = Math.round(v); }
                                    }
                                    RowDivider { visible: root.visualizerStyleVal === "wave" }
                                    SliderRow {
                                        visible: root.visualizerStyleVal === "wave"
                                        label: "Wave Line Stroke Width"; valueText: root.visualizerWaveWidthVal + " px"
                                        from: 1; to: 4; stepSize: 1; value: root.visualizerWaveWidthVal
                                        onValueChangedByUser: function(v) { root.visualizerWaveWidthVal = Math.round(v); }
                                    }
                                    RowDivider { visible: root.visualizerStyleVal === "pulsar" }
                                    SliderRow {
                                        visible: root.visualizerStyleVal === "pulsar"
                                        label: "Pulsar Aura Max Scale"; valueText: root.visualizerPulsarScaleVal.toFixed(1) + "x"
                                        from: 1.0; to: 2.0; stepSize: 0.1; value: root.visualizerPulsarScaleVal
                                        onValueChangedByUser: function(v) { root.visualizerPulsarScaleVal = Number(v.toFixed(1)); }
                                    }
                                }

                                SettingsCard {
                                    visible: root.visualizerEnabledVal
                                    titleText: "Display Timers"
                                    iconName: "timer"
                                    SliderRow {
                                        label: "Display Timeout"
                                        valueText: root.visualizerTimeoutVal === 0 ? "Continuous" : (root.visualizerTimeoutVal / 1000.0).toFixed(0) + " s"
                                        from: 0; to: 10000; stepSize: 1000; value: root.visualizerTimeoutVal
                                        onValueChangedByUser: function(v) { root.visualizerTimeoutVal = Math.round(v); }
                                    }
                                    RowDivider {}
                                    SliderRow {
                                        label: "Pause Dismissal Delay"; valueText: (root.visualizerPauseDelayVal / 1000.0).toFixed(1) + " s"
                                        from: 500; to: 3000; stepSize: 250; value: root.visualizerPauseDelayVal
                                        onValueChangedByUser: function(v) { root.visualizerPauseDelayVal = Math.round(v); }
                                    }
                                }

                                SettingsCard {
                                    titleText: "Bottom Screen Ambient Glow"
                                    iconName: "sparkles"
                                    SwitchRow {
                                        label: "Enable Bottom Glow Visualizer"
                                        checked: root.bottomGlowEnabledVal
                                        onToggledByUser: function(v) { root.bottomGlowEnabledVal = v; }
                                    }
                                    RowDivider { visible: root.bottomGlowEnabledVal }
                                    SliderRow {
                                        visible: root.bottomGlowEnabledVal
                                        label: "Peak Glow Height"; valueText: root.bottomGlowHeightVal + " px"
                                        from: 60; to: 280; stepSize: 10; value: root.bottomGlowHeightVal
                                        onValueChangedByUser: function(v) { root.bottomGlowHeightVal = Math.round(v); }
                                    }
                                    RowDivider { visible: root.bottomGlowEnabledVal }
                                    SliderRow {
                                        visible: root.bottomGlowEnabledVal
                                        label: "Glow Opacity"; valueText: Math.round(root.bottomGlowOpacityVal * 100) + " %"
                                        from: 0.15; to: 1.0; stepSize: 0.05; value: root.bottomGlowOpacityVal
                                        onValueChangedByUser: function(v) { root.bottomGlowOpacityVal = Number(v.toFixed(2)); }
                                    }
                                    RowDivider { visible: root.bottomGlowEnabledVal }
                                    SliderRow {
                                        visible: root.bottomGlowEnabledVal
                                        label: "Audio Sensitivity"; valueText: Math.round(root.bottomGlowSensitivityVal * 100) + " %"
                                        from: 0.30; to: 2.00; stepSize: 0.05; value: root.bottomGlowSensitivityVal
                                        onValueChangedByUser: function(v) { root.bottomGlowSensitivityVal = Number(v.toFixed(2)); }
                                    }
                                    RowDivider { visible: root.bottomGlowEnabledVal }
                                    SwitchRow {
                                        visible: root.bottomGlowEnabledVal
                                        label: "60 FPS Smooth Mode (Higher GPU)"
                                        checked: root.bottomGlow60FpsVal
                                        onToggledByUser: function(v) { root.bottomGlow60FpsVal = v; }
                                    }
                                }
                                }
                            }

                            // =================================================
                            // TAB 4: SYSTEM & APPS
                            // =================================================
                            Component {
                                id: tab4Comp
                                ColumnLayout {
                                    width: parent ? parent.width : activeCol.width
                                    spacing: 12

                                SettingsCard {
                                    titleText: "Apps & Wallpapers Grid"
                                    iconName: "apps"
                                    OptionPillsRow {
                                        label: "Magic Highlight Animation"; controlWidth: 260
                                        currentValue: root.highlightAnimTypeVal
                                        options: [
                                            { label: "Spring", value: "spring" },
                                            { label: "Smooth", value: "smooth" },
                                            { label: "Linear", value: "linear" },
                                            { label: "Off", value: "off" }
                                        ]
                                        onOptionChosen: function(v) { root.highlightAnimTypeVal = v; }
                                    }
                                    RowDivider { visible: root.highlightAnimTypeVal === "spring" }
                                    SliderRow {
                                        visible: root.highlightAnimTypeVal === "spring"
                                        label: "Highlight Spring Stiffness"; valueText: root.highlightSpringTensionVal.toFixed(1)
                                        from: 2.0; to: 9.0; stepSize: 0.1; value: root.highlightSpringTensionVal
                                        onValueChangedByUser: function(v) { root.highlightSpringTensionVal = Number(v.toFixed(1)); }
                                    }
                                    RowDivider { visible: root.highlightAnimTypeVal === "spring" }
                                    SliderRow {
                                        visible: root.highlightAnimTypeVal === "spring"
                                        label: "Highlight Damping"; valueText: root.highlightSpringDampingVal.toFixed(2)
                                        from: 0.10; to: 0.80; stepSize: 0.02; value: root.highlightSpringDampingVal
                                        onValueChangedByUser: function(v) { root.highlightSpringDampingVal = Number(v.toFixed(2)); }
                                    }
                                    RowDivider { visible: root.highlightAnimTypeVal === "smooth" || root.highlightAnimTypeVal === "linear" }
                                    SliderRow {
                                        visible: root.highlightAnimTypeVal === "smooth" || root.highlightAnimTypeVal === "linear"
                                        label: "Grid Transition Duration"; valueText: root.gridAnimDurationVal + " ms"
                                        from: 60; to: 400; stepSize: 20; value: root.gridAnimDurationVal
                                        onValueChangedByUser: function(v) { root.gridAnimDurationVal = Math.round(v); }
                                    }
                                    RowDivider {}
                                    OptionPillsRow {
                                        label: "Wallpaper Transition Style"; controlWidth: 260
                                        currentValue: root.wallTypeVal
                                        options: [
                                            { label: "Outer", value: "outer" },
                                            { label: "Fade", value: "fade" },
                                            { label: "Wipe", value: "wipe" },
                                            { label: "Wave", value: "wave" }
                                        ]
                                        onOptionChosen: function(v) { root.wallTypeVal = v; }
                                    }
                                    RowDivider {}
                                    SliderRow {
                                        label: "Wallpaper Transition Duration"; valueText: root.wallDurationVal.toFixed(1) + " s"
                                        from: 0.2; to: 2.0; stepSize: 0.1; value: root.wallDurationVal
                                        onValueChangedByUser: function(v) { root.wallDurationVal = Number(v.toFixed(1)); }
                                    }
                                    RowDivider {}
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 5
                                        Text {
                                            text: "Custom Wallpaper Directory"
                                            font.family: Style.fontFamily
                                            font.pixelSize: Style.fontSizeNormal
                                            font.weight: Style.fontWeightMedium
                                            color: Style.textBright
                                        }
                                        TextField {
                                            Layout.fillWidth: true
                                            implicitHeight: 32
                                            text: root.wallpaperDirVal
                                            placeholderText: "Leave empty to use default ~/Pictures/wallpapers"
                                            placeholderTextColor: Style.textMuted
                                            color: Style.textPrimary
                                            font.family: Style.fontFamilyMono
                                            font.pixelSize: 11
                                            background: Rectangle {
                                                radius: 9
                                                color: "#14FFFFFF"
                                                border.color: parent.activeFocus ? Style.accent : "#22FFFFFF"
                                                border.width: 1
                                            }
                                            onTextEdited: {
                                                root.wallpaperDirVal = text;
                                                root.hasPendingChanges = true;
                                            }
                                        }
                                    }
                                }

                                SettingsCard {
                                    titleText: "Clock & Battery"
                                    iconName: "schedule"
                                    OptionPillsRow {
                                        label: "Clock Format"; controlWidth: 180
                                        currentValue: root.clockFormatVal
                                        options: [{ label: "12-Hour", value: "h:mm A" }, { label: "24-Hour", value: "HH:mm" }]
                                        onOptionChosen: function(v) { root.clockFormatVal = v; }
                                    }
                                    RowDivider {}
                                    SliderRow {
                                        label: "Clock Font Size"; valueText: root.clockFontSizeVal + " px"
                                        from: 12; to: 18; stepSize: 1; value: root.clockFontSizeVal
                                        onValueChangedByUser: function(v) { root.clockFontSizeVal = Math.round(v); }
                                    }
                                    RowDivider {}
                                    SliderRow {
                                        label: "Low Battery Alert Threshold"; valueText: root.batteryWarningThresholdVal + " %"
                                        from: 10; to: 35; stepSize: 5; value: root.batteryWarningThresholdVal
                                        onValueChangedByUser: function(v) { root.batteryWarningThresholdVal = Math.round(v); }
                                    }
                                }

                                SettingsCard {
                                    titleText: "System Timers & Polling"
                                    iconName: "monitoring"
                                    SliderRow {
                                        label: "OSD Popup Timeout"; valueText: (root.osdTimeoutVal / 1000.0).toFixed(1) + " s"
                                        from: 1000; to: 5000; stepSize: 500; value: root.osdTimeoutVal
                                        onValueChangedByUser: function(v) { root.osdTimeoutVal = Math.round(v); }
                                    }
                                    RowDivider {}
                                    SliderRow {
                                        label: "Hardware Stats Polling Rate"; valueText: (root.sysStatsIntervalVal / 1000.0).toFixed(1) + " s"
                                        from: 500; to: 5000; stepSize: 500; value: root.sysStatsIntervalVal
                                        onValueChangedByUser: function(v) { root.sysStatsIntervalVal = Math.round(v); }
                                    }
                                }
                                }
                            }
                        }
                    }

                    // =========================================================
                    // STICKY FOOTER ACTION BAR
                    // =========================================================
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 54
                        color: "#09FFFFFF"
                        bottomRightRadius: 22

                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 1
                            color: "#18FFFFFF"
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 20
                            anchors.rightMargin: 20
                            spacing: 10

                            Rectangle {
                                width: 8; height: 8; radius: 4
                                color: root.isAppliedSuccess ? Style.success : (root.isApplyFailed ? Style.danger : (root.hasPendingChanges ? Style.warningYellow : Style.success))
                            }
                            Text {
                                text: root.isAppliedSuccess ? "Applied live" : (root.isApplyFailed ? "Apply failed" : (root.hasPendingChanges ? "Unsaved changes" : "Synchronized"))
                                font.family: Style.fontFamily
                                font.pixelSize: 12
                                font.weight: Style.fontWeightMedium
                                color: root.isAppliedSuccess ? Style.success : (root.isApplyFailed ? Style.danger : (root.hasPendingChanges ? Style.warningYellow : Style.textSecondary))
                            }

                            Item { Layout.fillWidth: true }

                            Rectangle {
                                visible: root.hasPendingChanges
                                implicitWidth: 82; implicitHeight: 32; radius: 10
                                color: discardM.containsMouse ? "#1EFFFFFF" : "transparent"
                                border.color: "#24FFFFFF"
                                border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: "Discard"
                                    font.family: Style.fontFamily
                                    font.pixelSize: 12
                                    font.weight: Style.fontWeightMedium
                                    color: Style.textLight
                                }
                                MouseArea {
                                    id: discardM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.syncFromDisk()
                                }
                            }

                            Rectangle {
                                implicitWidth: 106; implicitHeight: 32; radius: 10
                                color: resetM.containsMouse ? "#1EFFFFFF" : "#10FFFFFF"
                                border.color: "#24FFFFFF"
                                border.width: 1
                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 5
                                    M3Icon { name: "restart_alt"; size: 13; color: Style.textLight }
                                    Text {
                                        text: "Reset Page"
                                        font.family: Style.fontFamily
                                        font.pixelSize: 12
                                        font.weight: Style.fontWeightMedium
                                        color: Style.textLight
                                    }
                                }
                                MouseArea {
                                    id: resetM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.resetToDefaults()
                                }
                            }

                            Rectangle {
                                implicitWidth: 128; implicitHeight: 32; radius: 10
                                color: root.hasPendingChanges ? Style.accent : "#18FFFFFF"
                                border.color: root.hasPendingChanges ? "#44FFFFFF" : "#20FFFFFF"
                                border.width: 1
                                scale: applyM.pressed ? 0.96 : ((applyM.containsMouse && root.hasPendingChanges) ? 1.03 : 1.0)
                                Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.25 } }
                                Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutQuad } }
                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 5
                                    M3Icon {
                                        name: "done"
                                        size: 13
                                        color: root.hasPendingChanges ? root.accentInk : Style.textMuted
                                    }
                                    Text {
                                        text: "Apply Changes"
                                        font.family: Style.fontFamily
                                        font.pixelSize: 12
                                        font.weight: Style.fontWeightBold
                                        color: root.hasPendingChanges ? root.accentInk : Style.textMuted
                                    }
                                }
                                MouseArea {
                                    id: applyM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: root.hasPendingChanges ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: {
                                        if (root.hasPendingChanges) root.applySettings();
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
