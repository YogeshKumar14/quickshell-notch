/**
 * SettingsWindow.qml — macOS NotchNook Configuration Center for QuickShell Notch
 *
 * Modular configuration dialog managing Hyprland, Notch Island, Visualizer, and System settings
 * with atomic pure-Lua + JSON persistence.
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

    onIsOpenChanged: {
        if (isOpen) syncFromDisk();
    }

    Component.onCompleted: syncFromDisk()

    visible: isOpen
    implicitWidth: 780
    implicitHeight: 740
    color: "transparent"

    Shortcut {
        sequence: "Escape"
        onActivated: root.isOpen = false
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    property bool isAppliedSuccess: false
    property bool isApplyFailed: false
    property bool hasPendingChanges: false

    Timer { id: appliedSuccessTimer; interval: 2000; repeat: false; onTriggered: root.isAppliedSuccess = false }
    Timer { id: applyFailedTimer; interval: 4000; repeat: false; onTriggered: root.isApplyFailed = false }

    // --- HYPRLAND DRAFT & APPLIED OPTIONS ---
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

    // --- TOP NOTCH DRAFT & APPLIED OPTIONS ---
    property int notchAutoClose: 0
    property int notchCompactWidth: 130
    property int notchExpandedHeight: 136
    property int notchBottomRadius: 22
    property bool drippingEarsVal: true
    property real wallDurationVal: 0.5
    property string wallTypeVal: "outer"
    property string wallpaperDirVal: ""
    property bool workspaceOverlayVal: true
    property int workspaceTimeoutVal: 2500
    property string wsAnimTypeVal: "stretch"
    property bool buttonAnimsVal: true
    property int buttonSpeedVal: 180

    // --- NOTCH DROP SHADOW OPTIONS ---
    property bool notchShadowEnabledVal: true
    property string notchShadowColorVal: "#000000"
    property real notchShadowOpacityVal: 0.45
    property int notchShadowRadiusVal: 18
    property int notchShadowYOffsetVal: 4
    property real notchShadowSpreadVal: 0.10

    // --- VISUALIZER & SYSTEM OPTIONS ---
    property bool visualizerEnabledVal: true
    property string visualizerStyleVal: "bars"
    property int visualizerHeightVal: 16
    property int visualizerTimeoutVal: 0
    property int visualizerBarCountVal: 12
    property int visualizerWaveWidthVal: 2
    property real visualizerPulsarScaleVal: 1.2
    property int visualizerPauseDelayVal: 1000
    property int sysStatsIntervalVal: 2000
    property int osdTimeoutVal: 2000
    property string clockFormatVal: "h:mm A"
    property int clockFontSizeVal: 14
    property int batteryWarningThresholdVal: 20
    property real expandSpringTension: Style.springExpandTension
    property real expandSpringDamping: Style.springExpandDamping
    property real tabSpringTension: Style.springTabTension
    property real tabSpringDamping: Style.springTabDamping
    property string highlightAnimTypeVal: "spring"
    property real highlightSpringTensionVal: 5.5
    property real highlightSpringDampingVal: 0.25
    property int gridAnimDurationVal: 120

    readonly property string shadowPresetName: {
        var dark = (root.notchShadowColorVal === "#000000" || root.notchShadowColorVal === "#000");
        if (dark && root.notchShadowRadiusVal === 18 && Math.abs(root.notchShadowOpacityVal - 0.45) < 0.03 && root.notchShadowYOffsetVal === 4) return "subtle";
        if (dark && root.notchShadowRadiusVal === 24 && Math.abs(root.notchShadowOpacityVal - 0.55) < 0.03 && root.notchShadowYOffsetVal === 6) return "soft";
        if (dark && root.notchShadowRadiusVal === 32 && Math.abs(root.notchShadowOpacityVal - 0.80) < 0.03 && root.notchShadowYOffsetVal === 8) return "intense";
        if (root.notchShadowColorVal === "accent" && root.notchShadowRadiusVal === 20 && Math.abs(root.notchShadowOpacityVal - 0.60) < 0.03 && root.notchShadowYOffsetVal === 2) return "glow";
        return "custom";
    }

    readonly property string motionPresetName: {
        if (Math.abs(root.expandSpringTension - 4.5) < 0.15 && Math.abs(root.expandSpringDamping - 0.22) < 0.03) return "bouncy";
        if (Math.abs(root.expandSpringTension - 6.5) < 0.15 && Math.abs(root.expandSpringDamping - 0.45) < 0.03) return "snappy";
        if (Math.abs(root.expandSpringTension - 3.5) < 0.15 && Math.abs(root.expandSpringDamping - 0.35) < 0.03) return "gentle";
        return "custom";
    }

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
                    if (data.shadow_enabled !== undefined) root.notchShadowEnabledVal = data.shadow_enabled;
                    if (data.shadow_color !== undefined) root.notchShadowColorVal = data.shadow_color;
                    if (data.shadow_opacity !== undefined) root.notchShadowOpacityVal = data.shadow_opacity;
                    if (data.shadow_radius !== undefined) root.notchShadowRadiusVal = data.shadow_radius;
                    if (data.shadow_y_offset !== undefined) root.notchShadowYOffsetVal = data.shadow_y_offset;
                    if (data.shadow_spread !== undefined) root.notchShadowSpreadVal = data.shadow_spread;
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
                "shadow_enabled": root.notchShadowEnabledVal,
                "shadow_color": root.notchShadowColorVal,
                "shadow_opacity": root.notchShadowOpacityVal,
                "shadow_radius": root.notchShadowRadiusVal,
                "shadow_y_offset": root.notchShadowYOffsetVal,
                "shadow_spread": root.notchShadowSpreadVal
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
            root.notchCompactWidth = 130;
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
            root.notchShadowEnabledVal = true;
            root.notchShadowColorVal = "#000000";
            root.notchShadowOpacityVal = 0.45;
            root.notchShadowRadiusVal = 18;
            root.notchShadowYOffsetVal = 4;
            root.notchShadowSpreadVal = 0.10;
        } else if (root.currentTab === 2) {
            root.visualizerEnabledVal = true;
            root.visualizerStyleVal = "bars";
            root.visualizerHeightVal = 16;
            root.visualizerBarCountVal = 12;
            root.visualizerWaveWidthVal = 2;
            root.visualizerPulsarScaleVal = 1.2;
            root.visualizerTimeoutVal = 0;
            root.visualizerPauseDelayVal = 1000;
        } else if (root.currentTab === 3) {
            root.highlightAnimTypeVal = "spring";
            root.highlightSpringTensionVal = 5.5;
            root.highlightSpringDampingVal = 0.25;
            root.gridAnimDurationVal = 120;
            root.wallTypeVal = "outer";
            root.wallDurationVal = 0.5;
            root.clockFormatVal = "h:mm A";
            root.clockFontSizeVal = 14;
            root.batteryWarningThresholdVal = 20;
            root.osdTimeoutVal = 2000;
            root.sysStatsIntervalVal = 2000;
        }
        root.hasPendingChanges = true;
    }

    // =========================================================================
    // REUSABLE SETTING CARD & ROW COMPONENTS
    // =========================================================================

    component SettingsCard: Rectangle {
        id: cardRoot
        property string titleText: ""
        property string iconName: "settings"
        default property alias content: innerCol.data

        Layout.fillWidth: true
        implicitHeight: innerCol.implicitHeight + 28
        radius: 16
        color: Style.cardBg
        border.color: Style.cardBorder
        border.width: 1

        ColumnLayout {
            id: innerCol
            anchors.fill: parent
            anchors.margins: 14
            spacing: 12

            RowLayout {
                spacing: 8
                M3Icon { name: cardRoot.iconName; size: 14; color: Style.accent }
                Text {
                    text: cardRoot.titleText
                    font.family: Style.fontFamily
                    font.pixelSize: 12
                    font.weight: Style.fontWeightBold
                    color: Style.textSecondary
                }
            }
        }
    }

    component SliderRow: ColumnLayout {
        id: slRow
        property string label: ""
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
            Text {
                text: slRow.label
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeNormal
                font.weight: Style.fontWeightMedium
                color: Style.textPrimary
            }
            Item { Layout.fillWidth: true }
            Text {
                text: slRow.valueText
                font.family: Style.fontFamilyMono
                font.pixelSize: 12
                font.weight: Style.fontWeightBold
                color: Style.accent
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
        property bool checked: false
        signal toggledByUser(bool val)

        Layout.fillWidth: true
        Text {
            text: swRow.label
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeNormal
            font.weight: Style.fontWeightMedium
            color: Style.textPrimary
        }
        Item { Layout.fillWidth: true }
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
        property int controlWidth: 220
        property var options: [] // [{ label, value, clickable? }]
        property var currentValue: ""
        signal optionChosen(var val)

        Layout.fillWidth: true
        Text {
            text: optRow.label
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeNormal
            font.weight: Style.fontWeightMedium
            color: Style.textPrimary
        }
        Item { Layout.fillWidth: true }
        Rectangle {
            implicitWidth: optRow.controlWidth
            implicitHeight: 28
            radius: 14
            color: Style.cardBorder
            RowLayout {
                anchors.fill: parent
                spacing: 0
                Repeater {
                    model: optRow.options
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 14
                        readonly property bool isAct: optRow.currentValue === modelData.value
                        readonly property bool canClick: modelData.clickable !== false
                        color: isAct ? Style.accent : "transparent"
                        opacity: (!canClick && !isAct) ? 0.55 : 1.0
                        Behavior on color { ColorAnimation { duration: Style.animFast } }
                        Text {
                            anchors.centerIn: parent
                            text: modelData.label
                            font.family: Style.fontFamily
                            font.pixelSize: Style.fontSizeSmall
                            font.weight: Style.fontWeightBold
                            color: isAct ? Style.textOnAccent : Style.textPrimary
                        }
                        MouseArea {
                            anchors.fill: parent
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

    // --- MAIN WINDOW CONTAINER ---
    Rectangle {
        id: mainCard
        anchors.fill: parent
        anchors.margins: 16
        radius: 24
        color: Style.background
        border.color: Style.cardBorder
        border.width: 1
        clip: true

        scale: root.isOpen ? 1.0 : 0.96
        opacity: root.isOpen ? 1.0 : 0.0
        Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.28 } }
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutQuad } }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 16

            // --- HEADER BAR & 4-TAB SEGMENTED CONTROLLER ---
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                RowLayout {
                    spacing: 8
                    M3Icon { name: "settings"; size: 20; color: Style.accent }
                    Text {
                        text: "Settings"
                        font.family: Style.fontFamilyDisplay
                        font.pixelSize: 16
                        font.weight: Style.fontWeightBold
                        color: Style.textPrimary
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    implicitWidth: 460
                    implicitHeight: 36
                    radius: 18
                    color: Style.cardBg
                    border.color: Style.cardBorder
                    border.width: 1

                    Rectangle {
                        id: tabGlider
                        height: 30
                        radius: 15
                        color: Style.accent
                        anchors.top: parent.top
                        anchors.topMargin: 3
                        property var currentItem: (tabRepeater.count > 0) ? tabRepeater.itemAt(root.currentTab) : null
                        x: currentItem ? currentItem.x + 3 : 0
                        width: currentItem ? currentItem.width : 0
                        Behavior on x { enabled: tabGlider.width > 0; SpringAnimation { spring: root.tabSpringTension; damping: root.tabSpringDamping; epsilon: Style.springScaleEpsilon } }
                        Behavior on width { enabled: tabGlider.width > 0; SpringAnimation { spring: root.tabSpringTension; damping: root.tabSpringDamping; epsilon: Style.springScaleEpsilon } }
                    }

                    RowLayout {
                        id: tabRow
                        anchors.fill: parent
                        anchors.margins: 3
                        spacing: 0
                        z: 2

                        Repeater {
                            id: tabRepeater
                            model: [
                                { label: "Hyprland", icon: "desktop_windows" },
                                { label: "Notch Island", icon: "space_dashboard" },
                                { label: "Visualizer", icon: "graphic_eq" },
                                { label: "System & Apps", icon: "apps" }
                            ]
                            delegate: Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    M3Icon {
                                        name: modelData.icon
                                        size: 14
                                        color: root.currentTab === index ? Style.textOnAccent : (tabM.containsMouse ? Style.textPrimary : Style.textSecondary)
                                        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutQuad } }
                                    }
                                    Text {
                                        text: modelData.label
                                        font.family: Style.fontFamily
                                        font.pixelSize: Style.fontSizeSmall
                                        font.weight: root.currentTab === index ? Style.fontWeightBold : Style.fontWeightMedium
                                        color: root.currentTab === index ? Style.textOnAccent : (tabM.containsMouse ? Style.textPrimary : Style.textSecondary)
                                        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutQuad } }
                                    }
                                }
                                MouseArea {
                                    id: tabM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.currentTab = index
                                }
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    width: 32; height: 32; radius: 16
                    color: closeM.containsMouse ? Style.danger : Style.cardBg
                    border.color: Style.cardBorder
                    border.width: 1
                    scale: (root.buttonAnimsVal && closeM.pressed) ? 0.92 : ((root.buttonAnimsVal && closeM.containsMouse) ? 1.08 : 1.0)
                    Behavior on scale { enabled: root.buttonAnimsVal; SpringAnimation { spring: 5.5; damping: 0.25 } }
                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutQuad } }
                    M3Icon {
                        anchors.centerIn: parent
                        name: "close"
                        size: 14
                        color: closeM.containsMouse ? Style.textPrimary : Style.textSecondary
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

            // --- SCROLLABLE CONTENT VIEWPORT ---
            Flickable {
                id: flickView
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: activeCol.implicitHeight + 24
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
                        opacity: vScroll.active ? 0.85 : 0.25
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
                    implicitHeight: {
                        if (root.currentTab === 0) return tab0Col.implicitHeight;
                        if (root.currentTab === 1) return tab1Col.implicitHeight;
                        if (root.currentTab === 2) return tab2Col.implicitHeight;
                        if (root.currentTab === 3) return tab3Col.implicitHeight;
                        return 0;
                    }

                    // TAB 0: HYPRLAND OPTIONS
                    ColumnLayout {
                        id: tab0Col
                        width: parent.width
                        spacing: 14
                        visible: root.currentTab === 0

                        SettingsCard {
                            titleText: "Window Layout & Tiling"
                            iconName: "space_dashboard"
                            OptionPillsRow {
                                label: "Layout Engine"; controlWidth: 160
                                currentValue: root.layoutVal
                                options: [{ label: "Dwindle", value: "dwindle" }, { label: "Master", value: "master" }]
                                onOptionChosen: function(v) { root.layoutVal = v; }
                            }
                            SliderRow {
                                label: "Inner Window Gaps"; valueText: root.gapsInVal + " px"
                                from: 0; to: 30; stepSize: 1; value: root.gapsInVal
                                onValueChangedByUser: function(v) { root.gapsInVal = Math.round(v); }
                            }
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
                            SliderRow {
                                label: "Border Thickness"; valueText: root.borderWidthVal + " px"
                                from: 0; to: 8; stepSize: 1; value: root.borderWidthVal
                                onValueChangedByUser: function(v) { root.borderWidthVal = Math.round(v); }
                            }
                            SliderRow {
                                label: "Active Window Opacity"; valueText: Math.round(root.activeOpacityVal * 100) + " %"
                                from: 0.50; to: 1.00; stepSize: 0.05; value: root.activeOpacityVal
                                onValueChangedByUser: function(v) { root.activeOpacityVal = Number(v.toFixed(2)); }
                            }
                            SliderRow {
                                label: "Inactive Window Opacity"; valueText: Math.round(root.inactiveOpacityVal * 100) + " %"
                                from: 0.50; to: 1.00; stepSize: 0.05; value: root.inactiveOpacityVal
                                onValueChangedByUser: function(v) { root.inactiveOpacityVal = Number(v.toFixed(2)); }
                            }
                            SwitchRow {
                                label: "Dim Inactive Windows"; checked: root.dimInactiveVal
                                onToggledByUser: function(v) { root.dimInactiveVal = v; }
                            }
                        }

                        SettingsCard {
                            titleText: "Window Blur & Drop Shadows"
                            iconName: "blur_on"
                            SwitchRow {
                                label: "Dual Kawase Background Blur"; checked: root.blurEnabledVal
                                onToggledByUser: function(v) { root.blurEnabledVal = v; }
                            }
                            SliderRow {
                                visible: root.blurEnabledVal
                                label: "Blur Passes"; valueText: root.blurPassesVal.toString()
                                from: 1; to: 5; stepSize: 1; value: root.blurPassesVal
                                onValueChangedByUser: function(v) { root.blurPassesVal = Math.round(v); }
                            }
                            SwitchRow {
                                label: "Window Drop Shadow"; checked: root.shadowEnabledVal
                                onToggledByUser: function(v) { root.shadowEnabledVal = v; }
                            }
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
                                label: "Hyprland Window Animations"; checked: root.animationsEnabledVal
                                onToggledByUser: function(v) { root.animationsEnabledVal = v; }
                            }
                            SliderRow {
                                label: "Pointer Sensitivity"; valueText: root.inputSensitivityVal.toFixed(2)
                                from: -1.0; to: 1.0; stepSize: 0.05; value: root.inputSensitivityVal
                                onValueChangedByUser: function(v) { root.inputSensitivityVal = Number(v.toFixed(2)); }
                            }
                            SwitchRow {
                                label: "Touchpad Tap-to-Click"; checked: root.inputTapToClickVal
                                onToggledByUser: function(v) { root.inputTapToClickVal = v; }
                            }
                            SwitchRow {
                                label: "Touchpad Natural Scrolling"; checked: root.inputNaturalScrollVal
                                onToggledByUser: function(v) { root.inputNaturalScrollVal = v; }
                            }
                        }
                    }

                    // TAB 1: NOTCH ISLAND OPTIONS
                    ColumnLayout {
                        id: tab1Col
                        width: parent.width
                        spacing: 14
                        visible: root.currentTab === 1

                        SettingsCard {
                            titleText: "Notch Dimensions & Squircle Geometry"
                            iconName: "aspect_ratio"
                            SliderRow {
                                label: "Compact Idle Pill Width"; valueText: root.notchCompactWidth + " px"
                                from: 120; to: 220; stepSize: 5; value: root.notchCompactWidth
                                onValueChangedByUser: function(v) { root.notchCompactWidth = Math.round(v); }
                            }
                            SliderRow {
                                label: "Bottom Corner Squircle Radius"; valueText: root.notchBottomRadius + " px"
                                from: 16; to: 28; stepSize: 1; value: root.notchBottomRadius
                                onValueChangedByUser: function(v) { root.notchBottomRadius = Math.round(v); }
                            }
                            SwitchRow {
                                label: "Seamless Dripping Inverted Ears Canvas"; checked: root.drippingEarsVal
                                onToggledByUser: function(v) { root.drippingEarsVal = v; }
                            }
                        }

                        SettingsCard {
                            titleText: "Notch Elevation & Ambient Drop Shadow"
                            iconName: "blur_on"
                            SwitchRow {
                                label: "Enable Notch Drop Shadow"; checked: root.notchShadowEnabledVal
                                onToggledByUser: function(v) { root.notchShadowEnabledVal = v; }
                            }
                            OptionPillsRow {
                                visible: root.notchShadowEnabledVal
                                label: "Elevation Presets"; controlWidth: 320
                                currentValue: root.shadowPresetName
                                options: [
                                    { label: "Subtle", value: "subtle" },
                                    { label: "Soft", value: "soft" },
                                    { label: "Intense", value: "intense" },
                                    { label: "Glow", value: "glow" },
                                    { label: "Custom", value: "custom", clickable: false }
                                ]
                                onOptionChosen: function(v) {
                                    if (v === "subtle") {
                                        root.notchShadowRadiusVal = 18; root.notchShadowOpacityVal = 0.45;
                                        root.notchShadowYOffsetVal = 4; root.notchShadowSpreadVal = 0.10;
                                        root.notchShadowColorVal = "#000000";
                                    } else if (v === "soft") {
                                        root.notchShadowRadiusVal = 24; root.notchShadowOpacityVal = 0.55;
                                        root.notchShadowYOffsetVal = 6; root.notchShadowSpreadVal = 0.15;
                                        root.notchShadowColorVal = "#000000";
                                    } else if (v === "intense") {
                                        root.notchShadowRadiusVal = 32; root.notchShadowOpacityVal = 0.80;
                                        root.notchShadowYOffsetVal = 8; root.notchShadowSpreadVal = 0.25;
                                        root.notchShadowColorVal = "#000000";
                                    } else if (v === "glow") {
                                        root.notchShadowRadiusVal = 20; root.notchShadowOpacityVal = 0.60;
                                        root.notchShadowYOffsetVal = 2; root.notchShadowSpreadVal = 0.20;
                                        root.notchShadowColorVal = "accent";
                                    }
                                }
                            }
                            SliderRow {
                                visible: root.notchShadowEnabledVal
                                label: "Shadow Blur Radius"; valueText: root.notchShadowRadiusVal + " px"
                                from: 4; to: 36; stepSize: 1; value: root.notchShadowRadiusVal
                                onValueChangedByUser: function(v) { root.notchShadowRadiusVal = Math.round(v); }
                            }
                            SliderRow {
                                visible: root.notchShadowEnabledVal
                                label: "Vertical Drop Offset"; valueText: root.notchShadowYOffsetVal + " px"
                                from: 0; to: 16; stepSize: 1; value: root.notchShadowYOffsetVal
                                onValueChangedByUser: function(v) { root.notchShadowYOffsetVal = Math.round(v); }
                            }
                            SliderRow {
                                visible: root.notchShadowEnabledVal
                                label: "Shadow Density (Opacity)"; valueText: Math.round(root.notchShadowOpacityVal * 100) + " %"
                                from: 0.05; to: 1.0; stepSize: 0.05; value: root.notchShadowOpacityVal
                                onValueChangedByUser: function(v) { root.notchShadowOpacityVal = Number(v.toFixed(2)); }
                            }
                            SliderRow {
                                visible: root.notchShadowEnabledVal
                                label: "Shadow Spread"; valueText: (root.notchShadowSpreadVal * 100).toFixed(0) + " %"
                                from: 0.0; to: 0.50; stepSize: 0.02; value: root.notchShadowSpreadVal
                                onValueChangedByUser: function(v) { root.notchShadowSpreadVal = Number(v.toFixed(2)); }
                            }
                            OptionPillsRow {
                                visible: root.notchShadowEnabledVal
                                label: "Shadow Tint & Glow"; controlWidth: 190
                                currentValue: (root.notchShadowColorVal === "#000000" || root.notchShadowColorVal === "#000") ? "dark" : "accent"
                                options: [{ label: "Pure Dark", value: "dark" }, { label: "Wallust Glow", value: "accent" }]
                                onOptionChosen: function(v) { root.notchShadowColorVal = (v === "dark") ? "#000000" : "accent"; }
                            }
                        }

                        SettingsCard {
                            titleText: "Realtime Workspace Switch Overlay"
                            iconName: "view_carousel"
                            SwitchRow {
                                label: "Show Workspace Indicator on Switch"; checked: root.workspaceOverlayVal
                                onToggledByUser: function(v) { root.workspaceOverlayVal = v; }
                            }
                            SliderRow {
                                visible: root.workspaceOverlayVal
                                label: "Workspace Overlay Auto-Dismiss Timeout"; valueText: (root.workspaceTimeoutVal / 1000.0).toFixed(1) + " s"
                                from: 1000; to: 5000; stepSize: 500; value: root.workspaceTimeoutVal
                                onValueChangedByUser: function(v) { root.workspaceTimeoutVal = Math.round(v); }
                            }
                            OptionPillsRow {
                                visible: root.workspaceOverlayVal
                                label: "Indicator Physics Style"; controlWidth: 160
                                currentValue: root.wsAnimTypeVal
                                options: [{ label: "Stretch", value: "stretch" }, { label: "Smooth", value: "smooth" }]
                                onOptionChosen: function(v) { root.wsAnimTypeVal = v; }
                            }
                        }

                        SettingsCard {
                            titleText: "Spring Physics & Motion Dynamics"
                            iconName: "tune"
                            OptionPillsRow {
                                label: "Motion Dynamics Presets"; controlWidth: 260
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
                            SliderRow {
                                label: "Notch Expand / Collapse Spring Stiffness"; valueText: root.expandSpringTension.toFixed(1)
                                from: 2.0; to: 9.0; stepSize: 0.1; value: root.expandSpringTension
                                onValueChangedByUser: function(v) { root.expandSpringTension = Number(v.toFixed(1)); }
                            }
                            SliderRow {
                                label: "Notch Expand / Collapse Damping (Bounciness)"; valueText: root.expandSpringDamping.toFixed(2)
                                from: 0.10; to: 0.80; stepSize: 0.02; value: root.expandSpringDamping
                                onValueChangedByUser: function(v) { root.expandSpringDamping = Number(v.toFixed(2)); }
                            }
                            SliderRow {
                                label: "Tab Glider Switch Spring Stiffness"; valueText: root.tabSpringTension.toFixed(1)
                                from: 2.0; to: 9.0; stepSize: 0.1; value: root.tabSpringTension
                                onValueChangedByUser: function(v) { root.tabSpringTension = Number(v.toFixed(1)); }
                            }
                            SliderRow {
                                label: "Tab Glider Switch Damping (Bounciness)"; valueText: root.tabSpringDamping.toFixed(2)
                                from: 0.10; to: 0.80; stepSize: 0.02; value: root.tabSpringDamping
                                onValueChangedByUser: function(v) { root.tabSpringDamping = Number(v.toFixed(2)); }
                            }
                        }

                        SettingsCard {
                            titleText: "Tactile Button Micro-Animations"
                            iconName: "mouse"
                            SwitchRow {
                                label: "Interactive Button Micro-Animations"; checked: root.buttonAnimsVal
                                onToggledByUser: function(v) { root.buttonAnimsVal = v; }
                            }
                            OptionPillsRow {
                                visible: root.buttonAnimsVal
                                label: "Animation Dynamics Profile"; controlWidth: 210
                                currentValue: root.buttonSpeedVal
                                options: [{ label: "Fast", value: 120 }, { label: "Smooth", value: 180 }, { label: "Gentle", value: 250 }]
                                onOptionChosen: function(v) { root.buttonSpeedVal = v; }
                            }
                        }
                    }

                    // TAB 2: MUSIC VISUALIZER OPTIONS
                    ColumnLayout {
                        id: tab2Col
                        width: parent.width
                        spacing: 14
                        visible: root.currentTab === 2

                        SettingsCard {
                            titleText: "Music Visualizer Overlay & Styles"
                            iconName: "graphic_eq"
                            SwitchRow {
                                label: "Compact Music Visualizer Overlay"; checked: root.visualizerEnabledVal
                                onToggledByUser: function(v) { root.visualizerEnabledVal = v; }
                            }
                            OptionPillsRow {
                                visible: root.visualizerEnabledVal
                                label: "Visualizer Rendering Style"; controlWidth: 210
                                currentValue: root.visualizerStyleVal
                                options: [{ label: "Bars", value: "bars" }, { label: "Wave", value: "wave" }, { label: "Pulsar", value: "pulsar" }]
                                onOptionChosen: function(v) { root.visualizerStyleVal = v; }
                            }
                        }

                        SettingsCard {
                            titleText: "Spectrum Dimensions & Dynamics"
                            iconName: "tune"
                            SliderRow {
                                label: "Bars: Spectrum Count"; valueText: root.visualizerBarCountVal + " Bars"
                                from: 8; to: 24; stepSize: 2; value: root.visualizerBarCountVal
                                onValueChangedByUser: function(v) { root.visualizerBarCountVal = Math.round(v); }
                            }
                            SliderRow {
                                label: "Visualizer Peak Height"; valueText: root.visualizerHeightVal + " px"
                                from: 10; to: 24; stepSize: 1; value: root.visualizerHeightVal
                                onValueChangedByUser: function(v) { root.visualizerHeightVal = Math.round(v); }
                            }
                            SliderRow {
                                label: "Wave Line Stroke Width"; valueText: root.visualizerWaveWidthVal + " px"
                                from: 1; to: 4; stepSize: 1; value: root.visualizerWaveWidthVal
                                onValueChangedByUser: function(v) { root.visualizerWaveWidthVal = Math.round(v); }
                            }
                            SliderRow {
                                label: "Pulsar Aura Max Scale"; valueText: root.visualizerPulsarScaleVal.toFixed(1) + "x"
                                from: 1.0; to: 2.0; stepSize: 0.1; value: root.visualizerPulsarScaleVal
                                onValueChangedByUser: function(v) { root.visualizerPulsarScaleVal = Number(v.toFixed(1)); }
                            }
                        }

                        SettingsCard {
                            titleText: "Display Timers & DSP Smoothing"
                            iconName: "timer"
                            SliderRow {
                                label: "Visualizer Display Timeout"
                                valueText: root.visualizerTimeoutVal === 0 ? "Continuous" : (root.visualizerTimeoutVal / 1000.0).toFixed(0) + " s"
                                from: 0; to: 10000; stepSize: 1000; value: root.visualizerTimeoutVal
                                onValueChangedByUser: function(v) { root.visualizerTimeoutVal = Math.round(v); }
                            }
                            SliderRow {
                                label: "Pause / Stop Dismissal Delay"; valueText: (root.visualizerPauseDelayVal / 1000.0).toFixed(1) + " s"
                                from: 500; to: 3000; stepSize: 250; value: root.visualizerPauseDelayVal
                                onValueChangedByUser: function(v) { root.visualizerPauseDelayVal = Math.round(v); }
                            }
                        }
                    }

                    // TAB 3: SYSTEM & DRAWERS OPTIONS
                    ColumnLayout {
                        id: tab3Col
                        width: parent.width
                        spacing: 14
                        visible: root.currentTab === 3

                        SettingsCard {
                            titleText: "Application Launcher & Wallpapers Grid"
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
                            SliderRow {
                                visible: root.highlightAnimTypeVal === "spring"
                                label: "Magic Highlight Spring Stiffness"; valueText: root.highlightSpringTensionVal.toFixed(1)
                                from: 2.0; to: 9.0; stepSize: 0.1; value: root.highlightSpringTensionVal
                                onValueChangedByUser: function(v) { root.highlightSpringTensionVal = Number(v.toFixed(1)); }
                            }
                            SliderRow {
                                visible: root.highlightAnimTypeVal === "spring"
                                label: "Magic Highlight Damping (Bounciness)"; valueText: root.highlightSpringDampingVal.toFixed(2)
                                from: 0.10; to: 0.80; stepSize: 0.02; value: root.highlightSpringDampingVal
                                onValueChangedByUser: function(v) { root.highlightSpringDampingVal = Number(v.toFixed(2)); }
                            }
                            SliderRow {
                                visible: root.highlightAnimTypeVal === "smooth" || root.highlightAnimTypeVal === "linear"
                                label: "Grid Transition Duration"; valueText: root.gridAnimDurationVal + " ms"
                                from: 60; to: 400; stepSize: 20; value: root.gridAnimDurationVal
                                onValueChangedByUser: function(v) { root.gridAnimDurationVal = Math.round(v); }
                            }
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
                            SliderRow {
                                label: "Wallpaper Transition Duration"; valueText: root.wallDurationVal.toFixed(1) + " s"
                                from: 0.2; to: 2.0; stepSize: 0.1; value: root.wallDurationVal
                                onValueChangedByUser: function(v) { root.wallDurationVal = Number(v.toFixed(1)); }
                            }
                        }

                        SettingsCard {
                            titleText: "Clock Typography & Battery Alerts"
                            iconName: "schedule"
                            OptionPillsRow {
                                label: "Clock Time Format"; controlWidth: 180
                                currentValue: root.clockFormatVal
                                options: [{ label: "12-Hour", value: "h:mm A" }, { label: "24-Hour", value: "HH:mm" }]
                                onOptionChosen: function(v) { root.clockFormatVal = v; }
                            }
                            SliderRow {
                                label: "Clock Typography Size"; valueText: root.clockFontSizeVal + " px"
                                from: 12; to: 18; stepSize: 1; value: root.clockFontSizeVal
                                onValueChangedByUser: function(v) { root.clockFontSizeVal = Math.round(v); }
                            }
                            SliderRow {
                                label: "Low Battery Alert Threshold"; valueText: root.batteryWarningThresholdVal + " %"
                                from: 10; to: 35; stepSize: 5; value: root.batteryWarningThresholdVal
                                onValueChangedByUser: function(v) { root.batteryWarningThresholdVal = Math.round(v); }
                            }
                        }

                        SettingsCard {
                            titleText: "System Timers & Hardware Monitor"
                            iconName: "monitoring"
                            SliderRow {
                                label: "OSD Notification Timeout"; valueText: (root.osdTimeoutVal / 1000.0).toFixed(1) + " s"
                                from: 1000; to: 5000; stepSize: 500; value: root.osdTimeoutVal
                                onValueChangedByUser: function(v) { root.osdTimeoutVal = Math.round(v); }
                            }
                            SliderRow {
                                label: "Hardware Stats Polling Rate"; valueText: (root.sysStatsIntervalVal / 1000.0).toFixed(1) + " s"
                                from: 500; to: 5000; stepSize: 500; value: root.sysStatsIntervalVal
                                onValueChangedByUser: function(v) { root.sysStatsIntervalVal = Math.round(v); }
                            }
                        }
                    }
                }
            }

            // --- BOTTOM STICKY ACTION FOOTER ---
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 48
                radius: 16
                color: Style.cardBg
                border.color: Style.cardBorder
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 12

                    RowLayout {
                        spacing: 6
                        M3Icon {
                            name: root.isAppliedSuccess ? "done" : (root.isApplyFailed ? "error" : (root.hasPendingChanges ? "pending" : "check_circle"))
                            size: 14
                            color: root.isAppliedSuccess ? Style.success : (root.isApplyFailed ? Style.danger : (root.hasPendingChanges ? Style.warningYellow : Style.textSecondary))
                        }
                        Text {
                            text: root.isAppliedSuccess ? "Settings Applied Successfully!" : (root.isApplyFailed ? "Failed to apply settings" : (root.hasPendingChanges ? "Unsaved Changes" : "Configuration Synchronized"))
                            font.family: Style.fontFamily
                            font.pixelSize: 12
                            font.weight: Style.fontWeightMedium
                            color: root.isAppliedSuccess ? Style.success : (root.isApplyFailed ? Style.danger : (root.hasPendingChanges ? Style.warningYellow : Style.textSecondary))
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        implicitWidth: 120; implicitHeight: 32; radius: 16
                        color: resetM.containsMouse ? Style.cardBorder : "transparent"
                        border.color: Style.cardBorder
                        border.width: 1

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 6
                            M3Icon { name: "restart_alt"; size: 14; color: Style.textPrimary }
                            Text { text: "Reset Tab"; font.family: Style.fontFamily; font.pixelSize: Style.fontSizeSmall; font.weight: Style.fontWeightBold; color: Style.textPrimary }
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
                        implicitWidth: 130; implicitHeight: 32; radius: 16
                        color: root.hasPendingChanges ? Style.accent : Style.cardBorder

                        scale: applyM.pressed ? 0.95 : ((applyM.containsMouse && root.hasPendingChanges) ? 1.05 : 1.0)
                        Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.25 } }
                        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutQuad } }

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 6
                            M3Icon {
                                name: "done"
                                size: 14
                                color: root.hasPendingChanges ? Style.textOnAccent : Style.textSecondary
                            }
                            Text {
                                text: "Apply Changes"
                                font.family: Style.fontFamily; font.pixelSize: Style.fontSizeSmall
                                font.weight: Style.fontWeightBold
                                color: root.hasPendingChanges ? Style.textOnAccent : Style.textSecondary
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
