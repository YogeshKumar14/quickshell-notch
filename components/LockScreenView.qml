/**
 * LockScreenView.qml — Bouncy & Fluid Lock Screen UI Surface
 *
 * Pure visual + input layer rendered inside WlSessionLockSurface (primary & extra monitors).
 * Features:
 *   - Blurred active wallpaper with smooth lock/unlock zoom & unblur transitions
 *   - Wallpaper-synced ambient aurora vignette shader (keystroke pulse + crimson error flash)
 *   - Massive stacked 2-line fat Fredoka digits (HH crisp white, MM Aurora accent)
 *   - Top-center minimal status capsule (lock icon, battery, Wi-Fi, BT, unread notif count)
 *   - Live media pill + mini equalizer (only when music is playing)
 *   - Hidden-until-needed smoked-glass password pill (type ANY key or click to bounce up;
 *     auto-hides after 10s idle; juicy bouncy bullet dots, Caps Lock chip, LoadingSpinner)
 *   - Bottom-right quick power capsule (Sleep / Restart / Shutdown with 2-click confirm safety)
 */

import QtQuick
import QtQuick.Layouts
import Quickshell
import "../theme"

FocusScope {
    id: root

    /** Whether this surface is on the primary monitor (full widgets + unlock pill) */
    property bool isPrimary: true
    /** Fast RAM-only live desktop snapshot (crossfaded cleanly into/from blur inside WlSessionLockSurface) */
    property string snapshotPath: ""
    /** Active sharp screen-sized wallpaper JPEG (~62KB, instant decode fallback) */
    property string wallpaperPath: ""
    /** Pre-blurred half-res wallpaper JPEG (~11KB, zero per-frame GPU blur!) */
    property string blurredWallpaperPath: ""
    /** Font family loaded by LockScreen (Fredoka variable font) */
    property string displayFontFamily: "Fredoka"
    /** Clock format preference ("h:mm A" or "HH:mm") */
    property string clockFormat: "HH:mm"

    // Shared Aurora palette
    property color colorDark: "#0A2A4A"
    property color colorMid: "#0A84FF"
    property color colorBright: "#64D2FF"

    // Live system status
    property int batteryLevel: 100
    property string batteryStatus: "Discharging"
    property bool wifiPower: true
    property bool btPower: false
    property int notifCount: 0

    // Live media state
    property bool isPlaying: false
    property string trackTitle: ""
    property string trackArtist: ""
    property string trackArtUrl: ""
    property var visualizerBars: []
    property real audioEnergy: 0.0
    property real beatLevel: 0.0

    // Auth state managed by parent LockScreen
    property bool authBusy: false
    property string errorMessage: ""
    property string passwordBuffer: ""
    property bool unlockTransitioning: false
    property bool capsLockOn: false

    // Internal UI state
    property bool promptVisible: false
    property string armedPowerAction: "" // "sleep" | "reboot" | "poweroff" | ""
    property real keyPulse: 0.0
    property real errorFlash: 0.0
    property real shakeX: 0.0
    property real introProgress: 0.0

    // Auto-boost minute accent contrast over soft/pastel or overly dark wallpapers
    readonly property color minuteColor: {
        var c = Qt.color(root.colorBright);
        var h = (c.hslHue < 0 || isNaN(c.hslHue)) ? 0.58 : c.hslHue;
        var s = (c.hslSaturation < 0.12) ? 0.18 : Math.max(0.72, Math.min(0.96, c.hslSaturation * 1.18));
        var lum = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
        // Soft/pastel (too bright & pale) -> deepen slightly into richer jewel tone; very dark -> lift cleanly
        var l = lum > 0.62 ? 0.56 : (lum < 0.30 ? 0.64 : Math.max(0.50, Math.min(0.64, c.hslLightness)));
        return Qt.hsla(h, s, l, 1.0);
    }

    property string hourText: "00"
    property string minText: "00"
    property string dateText: ""

    signal submitPassword(string password)
    signal passwordEdited(string password)
    signal powerActionRequested(string cmd)

    focus: true
    clip: true

    function _updateClock() {
        var now = new Date();
        var use12h = root.clockFormat.indexOf("A") !== -1 || root.clockFormat.indexOf("a") !== -1;
        var h = now.getHours();
        if (use12h) {
            h = h % 12;
            if (h === 0) h = 12;
        }
        root.hourText = (h < 10 ? "0" : "") + h;
        var m = now.getMinutes();
        root.minText = (m < 10 ? "0" : "") + m;
        root.dateText = Qt.formatDate(now, "dddd · MMMM d");
    }

    function revealPrompt() {
        if (!root.isPrimary || root.unlockTransitioning) return;
        root.promptVisible = true;
        idleHideTimer.restart();
    }

    function hidePrompt() {
        if (root.authBusy) return;
        root.promptVisible = false;
        idleHideTimer.stop();
        root.errorMessage = "";
    }

    function triggerKeyPulse() {
        keyPulseAnim.restart();
    }

    function triggerErrorShake(msg) {
        if (msg && msg !== "") root.errorMessage = msg;
        errorShakeAnim.restart();
        errorFlashAnim.restart();
        idleHideTimer.restart();
    }

    function triggerEnterAnimation() {
        introAnim.restart();
    }

    Component.onCompleted: {
        root._updateClock();
        // Wait 1 compositor frame so snapshot + blur textures are uploaded BEFORE animating (zero eaten frames!)
        introKickTimer.restart();
    }

    Timer {
        id: introKickTimer
        interval: 16
        repeat: false
        onTriggered: introAnim.restart()
    }

    // 1-second clock refresh (zero cost when unlocked because surface is destroyed)
    Timer {
        interval: 1000
        repeat: true
        running: true
        onTriggered: root._updateClock()
    }

    // Auto-hide password pill after 10s idle
    Timer {
        id: idleHideTimer
        interval: 10000
        repeat: false
        onTriggered: {
            if (!root.authBusy && root.passwordBuffer.length === 0) {
                root.promptVisible = false;
                root.errorMessage = "";
            } else if (!root.authBusy) {
                root.promptVisible = false;
                root.passwordBuffer = "";
                root.passwordEdited("");
                root.errorMessage = "";
            }
        }
    }

    // Auto-disarm power confirmation after 4s
    Timer {
        id: powerDisarmTimer
        interval: 4000
        repeat: false
        onTriggered: root.armedPowerAction = ""
    }

    // Fluid entry reveal on lock (runs cleanly after Frame-1 texture upload)
    NumberAnimation {
        id: introAnim
        target: root
        property: "introProgress"
        from: 0.0
        to: 1.0
        duration: 300
        easing.type: Easing.OutCubic
    }

    // Tactile keystroke Aurora rim pulse
    SequentialAnimation {
        id: keyPulseAnim
        NumberAnimation { target: root; property: "keyPulse"; to: 1.0; duration: 75; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "keyPulse"; to: 0.0; duration: 360; easing.type: Easing.OutCubic }
    }

    // Crimson error Aurora flash
    SequentialAnimation {
        id: errorFlashAnim
        NumberAnimation { target: root; property: "errorFlash"; to: 1.0; duration: 90; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "errorFlash"; to: 0.0; duration: 540; easing.type: Easing.OutCubic }
    }

    // Damped horizontal jelly shake on wrong password
    SequentialAnimation {
        id: errorShakeAnim
        NumberAnimation { target: root; property: "shakeX"; to: -20; duration: 52; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "shakeX"; to: 16;  duration: 58; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "shakeX"; to: -11; duration: 56; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "shakeX"; to: 7;   duration: 54; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "shakeX"; to: -3;  duration: 48; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "shakeX"; to: 0;   duration: 60; easing.type: Easing.OutQuad }
    }

    // Keyboard capture across entire lock screen
    Keys.onPressed: function(event) {
        if (!root.isPrimary || root.unlockTransitioning) return;

        if (event.key === Qt.Key_CapsLock) {
            event.accepted = true;
            return;
        }

        if (event.key === Qt.Key_Escape) {
            root.passwordBuffer = "";
            root.passwordEdited("");
            root.errorMessage = "";
            root.armedPowerAction = "";
            root.hidePrompt();
            event.accepted = true;
            return;
        }

        if (root.authBusy) {
            event.accepted = true;
            return;
        }

        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (!root.promptVisible) {
                root.revealPrompt();
            } else if (root.passwordBuffer.length > 0) {
                idleHideTimer.stop();
                root.submitPassword(root.passwordBuffer);
            }
            event.accepted = true;
            return;
        }

        if (event.key === Qt.Key_Backspace) {
            if (root.passwordBuffer.length > 0) {
                if (event.modifiers & Qt.ControlModifier) {
                    root.passwordBuffer = "";
                } else {
                    root.passwordBuffer = root.passwordBuffer.slice(0, -1);
                }
                root.passwordEdited(root.passwordBuffer);
                root.errorMessage = "";
                idleHideTimer.restart();
            }
            event.accepted = true;
            return;
        }

        // Ignore pure modifier / function shortcuts, accept printable characters
        var hasCtrlAlt = (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) !== 0;
        if (!hasCtrlAlt && event.text && event.text.length > 0 && event.text.charCodeAt(0) >= 32) {
            if (!root.promptVisible) root.revealPrompt();
            if (root.passwordBuffer.length < 128) {
                root.passwordBuffer += event.text;
                root.passwordEdited(root.passwordBuffer);
                root.errorMessage = "";
                root.triggerKeyPulse();
                idleHideTimer.restart();
            }
            event.accepted = true;
        }
    }

    // Derived unlock / intro factor (1 = locked & settled, 0 = entering or unlocking)
    property real visualFactor: root.unlockTransitioning ? 0.0 : root.introProgress
    Behavior on visualFactor {
        enabled: root.unlockTransitioning
        NumberAnimation { duration: 320; easing.type: Easing.InCubic }
    }

    // Click anywhere to wake password pill (and disarm power button)
    MouseArea {
        anchors.fill: parent
        enabled: root.isPrimary && !root.unlockTransitioning
        onClicked: {
            root.armedPowerAction = "";
            if (!root.promptVisible) root.revealPrompt();
            else idleHideTimer.restart();
            root.forceActiveFocus();
        }
    }

    // =========================================================================
    // 1. BACKGROUND: LIVE-WINDOW SNAPSHOT <-> PRE-BLURRED CROSSFADE + DIM
    //    (100% inside WlSessionLockSurface: ZERO LayerShell race, ZERO snap!)
    // =========================================================================
    Rectangle {
        anchors.fill: parent
        color: "#0A0C12"
    }

    // Layer A: Exact live desktop snapshot (kept resident while locked so unlock has ZERO re-decode stutter!)
    Image {
        id: baseFrameImg
        anchors.fill: parent
        readonly property string resolvedBase: root.snapshotPath !== "" ? root.snapshotPath : root.wallpaperPath
        source: resolvedBase !== ""
            ? (resolvedBase.startsWith("file://") ? resolvedBase : ("file://" + resolvedBase))
            : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
        cache: true
        smooth: true
    }

    // Layer B: Tiny pre-blurred wallpaper (~11KB JPEG, crossfades smoothly at 0.05ms GPU cost!)
    Image {
        id: blurWallImg
        anchors.fill: parent
        source: root.blurredWallpaperPath !== ""
            ? (root.blurredWallpaperPath.startsWith("file://") ? root.blurredWallpaperPath : ("file://" + root.blurredWallpaperPath))
            : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
        cache: true
        smooth: true
        opacity: root.unlockTransitioning ? 0.0 : root.introProgress
        scale: root.unlockTransitioning ? 1.05 : 1.0
        Behavior on opacity {
            enabled: root.unlockTransitioning
            NumberAnimation { duration: 170; easing.type: Easing.OutQuad }
        }
        Behavior on scale {
            enabled: root.unlockTransitioning
            NumberAnimation { duration: 175; easing.type: Easing.OutQuad }
        }
    }

    // Simple uniform neutral dark dim (keeps white + accent clock crisp without colored blooms)
    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: root.unlockTransitioning ? 0.0 : (0.34 * root.introProgress)
        Behavior on opacity {
            enabled: root.unlockTransitioning
            NumberAnimation { duration: 170; easing.type: Easing.OutQuad }
        }
    }

    // Brief subtle crimson tint ONLY on wrong password (zero idle color pulse)
    Rectangle {
        anchors.fill: parent
        color: Style.danger
        opacity: root.errorFlash * 0.16
        visible: opacity > 0.005
    }

    // =========================================================================
    // 2. TOP-CENTER MINIMAL STATUS CAPSULE (Primary Monitor)
    // =========================================================================
    Rectangle {
        id: statusCapsule
        visible: root.isPrimary
        anchors.top: parent.top
        anchors.topMargin: 18
        anchors.horizontalCenter: parent.horizontalCenter
        width: statusRow.implicitWidth + 28
        height: 32
        radius: 16
        color: Qt.rgba(0.05, 0.05, 0.08, 0.56)
        border.color: Qt.rgba(1, 1, 1, 0.14)
        border.width: 1

        opacity: root.unlockTransitioning ? 0.0 : root.introProgress
        transform: Translate {
            y: root.unlockTransitioning ? -28 : (1.0 - root.introProgress) * -26
        }
        Behavior on opacity { enabled: root.unlockTransitioning; NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }

        RowLayout {
            id: statusRow
            anchors.centerIn: parent
            spacing: 12

            // Pre-mounted lock/unlock icons (ZERO SVG load/rasterize hitch on unlock frame!)
            Item {
                Layout.preferredWidth: 13
                Layout.preferredHeight: 13
                scale: root.unlockTransitioning ? 1.25 : 1.0
                Behavior on scale { enabled: root.unlockTransitioning; NumberAnimation { duration: 160; easing.type: Easing.OutQuad } }

                M3Icon {
                    anchors.centerIn: parent
                    name: "lock"
                    size: 13
                    color: root.errorFlash > 0.2 ? Style.danger : root.colorBright
                    opacity: root.unlockTransitioning ? 0.0 : 1.0
                    Behavior on opacity { enabled: root.unlockTransitioning; NumberAnimation { duration: 100 } }
                }
                M3Icon {
                    anchors.centerIn: parent
                    name: "lock.open.fill"
                    size: 13
                    color: Style.success
                    opacity: root.unlockTransitioning ? 1.0 : 0.0
                    Behavior on opacity { enabled: root.unlockTransitioning; NumberAnimation { duration: 100 } }
                }
            }

            Rectangle { width: 1; height: 12; color: Qt.rgba(1, 1, 1, 0.16) }

            // Battery icon + percentage
            RowLayout {
                spacing: 5
                readonly property bool isCharging: root.batteryStatus === "Charging" || root.batteryStatus === "Full"
                readonly property color battCol: isCharging
                    ? Style.success
                    : (root.batteryLevel <= 20 ? Style.danger : (root.batteryLevel <= 35 ? Style.warning : Style.textPrimary))

                M3Icon {
                    name: parent.isCharging
                        ? "battery_charging_full"
                        : (root.batteryLevel <= 20 ? "battery_alert" : (root.batteryLevel <= 35 ? "battery.25percent" : (root.batteryLevel <= 65 ? "battery.50percent" : (root.batteryLevel <= 85 ? "battery.75percent" : "battery_full"))))
                    size: 14
                    color: parent.battCol
                }
                Text {
                    text: root.batteryLevel + "%"
                    font.family: Style.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: parent.battCol
                }
            }

            M3Icon {
                name: root.wifiPower ? "wifi" : "wifi_off"
                size: 13
                color: root.wifiPower ? Style.textBright : Style.textMuted
            }

            M3Icon {
                name: root.btPower ? "bluetooth" : "bluetooth_disabled"
                size: 13
                color: root.btPower ? Style.textBright : Style.textMuted
            }

            // Optional unread notification count pill (count ONLY — zero private body text)
            Rectangle {
                visible: root.notifCount > 0
                Layout.preferredHeight: 18
                Layout.preferredWidth: notifBadgeRow.implicitWidth + 10
                radius: 9
                color: Qt.alpha(root.colorBright, 0.22)
                border.color: Qt.alpha(root.colorBright, 0.45)
                border.width: 1

                RowLayout {
                    id: notifBadgeRow
                    anchors.centerIn: parent
                    spacing: 3
                    M3Icon { name: "notifications"; size: 10; color: root.colorBright }
                    Text {
                        text: root.notifCount > 99 ? "99+" : root.notifCount.toString()
                        font.family: Style.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: Style.textPrimary
                    }
                }
            }
        }
    }

    // =========================================================================
    // 3. MASSIVE STACKED 2-LINE FAT CLOCK (HH crisp white / MM Aurora accent)
    // =========================================================================
    readonly property real clockFontSize: Math.round(Math.max(132, Math.min(235, height * 0.255)))

    Column {
        id: clockStack
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: root.promptVisible
            ? -Math.round(height * 0.17)
            : (root.isPlaying ? -Math.round(height * 0.08) : -Math.round(height * 0.04))
        spacing: -Math.round(root.clockFontSize * 0.13)

        opacity: root.unlockTransitioning ? 0.0 : root.introProgress
        scale: root.unlockTransitioning ? 1.08 : (0.94 + 0.06 * root.introProgress)

        transform: Translate {
            y: root.unlockTransitioning ? -28 : (1.0 - root.introProgress) * 38
        }

        Behavior on anchors.verticalCenterOffset {
            SpringAnimation { spring: 4.2; damping: 0.34; epsilon: 0.2 }
        }
        Behavior on opacity { enabled: root.unlockTransitioning; NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
        Behavior on scale { enabled: root.unlockTransitioning; NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }

        LockDigit {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.hourText
            fontFamily: root.displayFontFamily
            fontSize: root.clockFontSize
            textColor: "#F7F9FF"
            glowColor: root.colorBright
            audioEnergy: root.audioEnergy
            beatLevel: root.beatLevel
            isPlaying: root.isPlaying
        }

        LockDigit {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.minText
            fontFamily: root.displayFontFamily
            fontSize: root.clockFontSize
            textColor: root.minuteColor
            glowColor: root.minuteColor
            audioEnergy: root.audioEnergy
            beatLevel: root.beatLevel
            isPlaying: root.isPlaying
        }

        // Crisp date pill tucked right under MM
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: datePill.width
            height: Math.round(root.clockFontSize * 0.30)

            Rectangle {
                id: datePill
                anchors.centerIn: parent
                anchors.verticalCenterOffset: Math.round(root.clockFontSize * 0.09)
                width: dateLabel.implicitWidth + 28
                height: 30
                radius: 15
                color: Qt.rgba(0.06, 0.06, 0.09, 0.42)
                border.color: Qt.rgba(1, 1, 1, 0.12)
                border.width: 1

                Text {
                    id: dateLabel
                    anchors.centerIn: parent
                    text: root.dateText
                    font.family: Style.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    font.letterSpacing: 0.5
                    color: Qt.rgba(1, 1, 1, 0.88)
                }
            }
        }
    }

    // =========================================================================
    // 4. LIVE MEDIA PILL + MINI EQUALIZER (Only when playing, Primary Monitor)
    // =========================================================================
    readonly property bool showMediaPill: root.isPrimary && root.isPlaying && root.trackTitle !== "" && root.trackTitle !== "No Media Playing"

    Rectangle {
        id: mediaPill
        visible: opacity > 0.01
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.promptVisible ? 162 : 70
        width: Math.min(340, Math.max(210, mediaRow.implicitWidth + 28))
        height: 48
        radius: 24
        color: Qt.rgba(0.05, 0.05, 0.08, 0.62)
        border.color: Qt.alpha(root.colorBright, 0.25 + root.beatLevel * 0.25)
        border.width: 1

        opacity: (root.showMediaPill && !root.unlockTransitioning) ? root.introProgress : 0.0
        scale: (root.showMediaPill && !root.unlockTransitioning) ? 1.0 : 0.86

        Behavior on anchors.bottomMargin { SpringAnimation { spring: 4.5; damping: 0.34; epsilon: 0.2 } }
        Behavior on opacity { enabled: root.unlockTransitioning || root.introProgress >= 0.99; NumberAnimation { duration: 220; easing.type: Easing.OutQuad } }
        Behavior on scale { enabled: root.unlockTransitioning || root.introProgress >= 0.99; SpringAnimation { spring: 4.8; damping: 0.30; epsilon: 0.002 } }

        RowLayout {
            id: mediaRow
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 14
            spacing: 10

            // Squircle album art
            Item {
                Layout.preferredWidth: 32
                Layout.preferredHeight: 32

                Image {
                    id: lockArtImg
                    anchors.fill: parent
                    source: root.trackArtUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Qt.size(96, 96)
                    visible: false
                    layer.enabled: status === Image.Ready
                }
                Rectangle {
                    anchors.fill: parent
                    radius: 9
                    color: Qt.rgba(1, 1, 1, 0.08)
                    visible: lockArtImg.status !== Image.Ready
                    M3Icon { anchors.centerIn: parent; name: "music_note"; size: 15; color: root.colorBright }
                }
                ShaderEffect {
                    anchors.fill: parent
                    fragmentShader: Qt.resolvedUrl("../shaders/rounded_mask.frag.qsb")
                    blending: true
                    visible: lockArtImg.status === Image.Ready
                    property variant source: lockArtImg
                    property real u_width: width
                    property real u_height: height
                    property real u_radius: 9
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Text {
                    Layout.fillWidth: true
                    text: root.trackTitle
                    font.family: Style.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    color: Style.textPrimary
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    text: root.trackArtist
                    font.family: Style.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.Medium
                    color: Style.textSecondary
                    elide: Text.ElideRight
                    visible: root.trackArtist !== ""
                }
            }

            // 4-bar bouncy mini equalizer (fixed-height container so bars move independently, never shifting the whole row!)
            Item {
                Layout.preferredWidth: 20
                Layout.preferredHeight: 18
                Layout.alignment: Qt.AlignVCenter

                Repeater {
                    model: 4
                    Rectangle {
                        id: eqBar
                        width: 3
                        radius: 1.5
                        x: Math.round(index * 5.5)
                        anchors.bottom: parent.bottom
                        color: root.minuteColor
                        antialiasing: true

                        // Average each bar's own frequency slice with gentle treble boost for lively independent motion
                        readonly property real bandVal: {
                            var bars = root.visualizerBars;
                            var n = (bars && bars.length > 0) ? bars.length : 0;
                            if (n === 0) return 0.0;
                            var s0 = Math.floor((index * n) / 4);
                            var s1 = Math.max(s0 + 1, Math.floor(((index + 1) * n) / 4));
                            var sum = 0.0;
                            var cnt = 0;
                            for (var i = s0; i < s1 && i < n; i++) {
                                var v = Number(bars[i]) * 0.01;
                                if (!isNaN(v)) { sum += v; cnt++; }
                            }
                            if (cnt === 0) return 0.0;
                            var gain = 1.0 + index * 0.16;
                            var avg = (sum / cnt) * gain;
                            return avg < 0.05 ? 0.0 : Math.min(1.0, avg);
                        }

                        height: Math.max(4, Math.min(18, Math.round(4 + eqBar.bandVal * 14)))
                        Behavior on height {
                            SpringAnimation {
                                spring: 5.2 + index * 0.85
                                damping: 0.56 - index * 0.05
                                epsilon: 0.15
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 5. SUBTLE UNLOCK HINT (Visible while password pill is hidden)
    // =========================================================================
    Text {
        visible: root.isPrimary && opacity > 0.01
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 24
        text: "Type or click to unlock"
        font.family: Style.fontFamily
        font.pixelSize: 12
        font.weight: Font.Medium
        font.letterSpacing: 0.6
        color: Qt.rgba(1, 1, 1, 0.52)
        opacity: (!root.promptVisible && !root.unlockTransitioning) ? root.introProgress : 0.0
        Behavior on opacity { enabled: root.unlockTransitioning || root.introProgress >= 0.99; NumberAnimation { duration: 220; easing.type: Easing.OutQuad } }
    }

    // =========================================================================
    // 6. SMOKED-GLASS BOUNCY PASSWORD PILL (Slides up on key/click)
    // =========================================================================
    Item {
        id: promptHost
        visible: root.isPrimary && opacity > 0.01
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.promptVisible ? 64 : 18
        width: 320
        height: 82

        opacity: (root.promptVisible && !root.unlockTransitioning) ? 1.0 : 0.0
        scale: (root.promptVisible && !root.unlockTransitioning) ? 1.0 : 0.80

        Behavior on anchors.bottomMargin { SpringAnimation { spring: 4.8; damping: 0.28; epsilon: 0.2 } }
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutQuad } }
        Behavior on scale { SpringAnimation { spring: 5.0; damping: 0.28; epsilon: 0.002 } }

        transform: Translate { x: root.shakeX }

        MouseArea {
            anchors.fill: parent
            onClicked: {
                idleHideTimer.restart();
                root.forceActiveFocus();
            }
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 8

            // Password glass pill
            Rectangle {
                id: pwPill
                Layout.fillWidth: true
                Layout.preferredHeight: 52
                radius: 26
                color: Qt.rgba(0.05, 0.05, 0.08, 0.72)
                border.color: root.errorFlash > 0.1
                    ? Qt.alpha(Style.danger, 0.85)
                    : Qt.alpha(root.colorBright, 0.28 + root.keyPulse * 0.48)
                border.width: root.errorFlash > 0.1 ? 1.8 : 1.2

                Behavior on border.color { ColorAnimation { duration: 120; easing.type: Easing.OutQuad } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 10
                    spacing: 10

                    // Lock glyph / Caps warning
                    M3Icon {
                        name: "lock"
                        size: 15
                        color: root.errorFlash > 0.1 ? Style.danger : root.colorBright
                    }

                    // Morphing geometric password shapes (auto-slides left so latest shape never clips!)
                    Item {
                        id: shapesViewport
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.authBusy ? "Unlocking..." : "Enter password"
                            font.family: Style.fontFamily
                            font.pixelSize: 13
                            font.weight: Font.Medium
                            color: Qt.rgba(1, 1, 1, 0.42)
                            opacity: root.passwordBuffer.length === 0 ? 1.0 : 0.0
                            Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }
                        }

                        Row {
                            id: shapesRow
                            anchors.verticalCenter: parent.verticalCenter
                            x: shapesRow.width > shapesViewport.width ? (shapesViewport.width - shapesRow.width) : 0
                            spacing: 7
                            Behavior on x { SpringAnimation { spring: 5.5; damping: 0.34; epsilon: 0.2 } }

                            // Morphing geometric shapes (Material You Expressive style)
                            Repeater {
                                model: Math.min(24, root.passwordBuffer.length)
                                Item {
                                    id: shapeHost
                                    width: 12
                                    height: 14
                                    anchors.verticalCenter: parent.verticalCenter

                                    // Deterministic playful shape pick (0: circle, 1: squircle, 2: diamond, 3: tilted pill)
                                    readonly property int shapeKind: (index * 3 + 1) % 4
                                    readonly property real targetRot: shapeKind === 2 ? 45 : (shapeKind === 3 ? (index % 2 === 0 ? -14 : 14) : 0)
                                    readonly property color targetCol: root.errorFlash > 0.1
                                        ? Style.danger
                                        : (index % 3 === 1 ? root.minuteColor : "#FFFFFF")

                                    scale: 0.0
                                    rotation: shapeHost.targetRot + 52
                                    Component.onCompleted: {
                                        shapeHost.scale = 1.0;
                                        shapeHost.rotation = shapeHost.targetRot;
                                    }

                                    Behavior on scale {
                                        SpringAnimation { spring: 6.0; damping: 0.23; epsilon: 0.004 }
                                    }
                                    Behavior on rotation {
                                        SpringAnimation { spring: 5.2; damping: 0.28; epsilon: 0.15 }
                                    }

                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: shapeHost.shapeKind === 2 ? 9 : (shapeHost.shapeKind === 3 ? 7 : 11)
                                        height: shapeHost.shapeKind === 2 ? 9 : (shapeHost.shapeKind === 3 ? 13 : 11)
                                        radius: shapeHost.shapeKind === 0 ? 5.5
                                              : (shapeHost.shapeKind === 1 ? 3.2
                                              : (shapeHost.shapeKind === 2 ? 2.2 : 3.5))
                                        color: shapeHost.targetCol
                                        antialiasing: true
                                        smooth: true
                                        Behavior on color { ColorAnimation { duration: 120 } }
                                    }
                                }
                            }
                        }
                    }

                    // Caps Lock warning chip
                    Rectangle {
                        visible: root.capsLockOn
                        Layout.preferredHeight: 20
                        Layout.preferredWidth: capsLbl.implicitWidth + 10
                        radius: 6
                        color: Qt.alpha(Style.warning, 0.22)
                        border.color: Qt.alpha(Style.warning, 0.65)
                        border.width: 1
                        Text {
                            id: capsLbl
                            anchors.centerIn: parent
                            text: "CAPS"
                            font.family: Style.fontFamily
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            color: Style.warning
                        }
                    }

                    // Enter button / inline zero-wobble LoadingSpinner
                    Rectangle {
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 34
                        radius: 17
                        color: root.authBusy
                            ? Qt.rgba(1, 1, 1, 0.10)
                            : (root.passwordBuffer.length > 0 ? root.colorBright : Qt.rgba(1, 1, 1, 0.10))
                        scale: enterM.pressed ? 0.88 : (enterM.containsMouse ? 1.08 : 1.0)
                        Behavior on scale { SpringAnimation { spring: 5.8; damping: 0.28; epsilon: 0.004 } }
                        Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutQuad } }

                        Loader {
                            anchors.centerIn: parent
                            active: root.authBusy
                            sourceComponent: LoadingSpinner {
                                size: 16
                                running: true
                                color: root.colorBright
                            }
                        }

                        M3Icon {
                            anchors.centerIn: parent
                            name: "chevron_right"
                            size: 15
                            visible: !root.authBusy
                            color: root.passwordBuffer.length > 0 ? "#081018" : Qt.rgba(1, 1, 1, 0.55)
                        }

                        MouseArea {
                            id: enterM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            enabled: !root.authBusy && root.passwordBuffer.length > 0
                            onClicked: {
                                idleHideTimer.stop();
                                root.submitPassword(root.passwordBuffer);
                            }
                        }
                    }
                }
            }

            // Inline error caption
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: root.errorMessage
                font.family: Style.fontFamily
                font.pixelSize: 11
                font.weight: Font.DemiBold
                color: Style.danger
                opacity: root.errorMessage !== "" ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
            }
        }
    }

    // =========================================================================
    // 7. BOTTOM-RIGHT QUICK POWER CAPSULE (2-click safety confirm)
    // =========================================================================
    Rectangle {
        visible: root.isPrimary
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 22
        anchors.bottomMargin: 20
        width: powerPillRow.implicitWidth + 16
        height: 40
        radius: 20
        color: Qt.rgba(0.05, 0.05, 0.08, 0.56)
        border.color: root.armedPowerAction !== "" ? Qt.alpha(Style.danger, 0.50) : Qt.rgba(1, 1, 1, 0.14)
        border.width: 1

        opacity: root.unlockTransitioning ? 0.0 : root.introProgress
        Behavior on opacity { enabled: root.unlockTransitioning; NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
        Behavior on border.color { ColorAnimation { duration: 160; easing.type: Easing.OutQuad } }

        RowLayout {
            id: powerPillRow
            anchors.centerIn: parent
            spacing: 4

            Repeater {
                model: [
                    { key: "sleep",    icon: "moon.fill",   tint: Style.teal,    cmd: "systemctl suspend",  label: "Sleep?" },
                    { key: "reboot",   icon: "restart_alt", tint: Style.warning, cmd: "systemctl reboot",   label: "Reboot?" },
                    { key: "poweroff", icon: "power",       tint: Style.danger,  cmd: "systemctl poweroff", label: "Off?" }
                ]

                Rectangle {
                    readonly property bool isArmed: root.armedPowerAction === modelData.key
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: isArmed ? (pBtnRow.implicitWidth + 18) : 30
                    radius: 15
                    color: isArmed
                        ? Qt.alpha(modelData.tint, 0.28)
                        : (pBtnM.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent")
                    border.color: isArmed ? Qt.alpha(modelData.tint, 0.72) : "transparent"
                    border.width: 1
                    scale: pBtnM.pressed ? 0.90 : (pBtnM.containsMouse ? 1.07 : 1.0)

                    Behavior on Layout.preferredWidth { SpringAnimation { spring: 5.0; damping: 0.32; epsilon: 0.2 } }
                    Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutQuad } }
                    Behavior on scale { SpringAnimation { spring: 5.8; damping: 0.28; epsilon: 0.004 } }

                    RowLayout {
                        id: pBtnRow
                        anchors.centerIn: parent
                        spacing: 5
                        M3Icon {
                            name: modelData.icon
                            size: 14
                            color: (isArmed || pBtnM.containsMouse) ? modelData.tint : Qt.rgba(1, 1, 1, 0.78)
                        }
                        Text {
                            visible: isArmed
                            text: modelData.label
                            font.family: Style.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            color: modelData.tint
                        }
                    }

                    MouseArea {
                        id: pBtnM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.armedPowerAction === modelData.key) {
                                powerDisarmTimer.stop();
                                root.armedPowerAction = "";
                                root.powerActionRequested(modelData.cmd);
                            } else {
                                root.armedPowerAction = modelData.key;
                                powerDisarmTimer.restart();
                            }
                        }
                    }
                }
            }
        }
    }
}
