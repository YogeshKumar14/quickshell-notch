/**
 * WifiMenu.qml — Wi-Fi Network Selector & Connection Drawer for QuickShell Notch
 *
 * Features:
 *   - FocusScope keyboard support (Escape dismisses prompt/drawer, Enter connects)
 *   - Instant cached list load (~65ms) with non-destructive background rescan
 *   - Signal-sorted deduplicated SSIDs, security/saved indicators, disconnect & forget
 *   - Inline error reporting & automatic password prompt on authentication failures
 */

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../theme"

FocusScope {
    id: root

    required property bool isOpen
    property bool wifiPower: false
    property string activeSsid: ""
    property alias wifiActiveSsid: root.activeSsid
    property int activeSignal: 0
    property var networks: []
    property alias wifiNetworks: root.networks

    property bool isPasswordPromptOpen: false
    property string promptSsid: ""
    property string passwordText: ""
    property bool showPassword: false

    property string pendingAction: ""
    property string pendingSsid: ""
    property string errorMsg: ""
    property bool _didAutoScan: false

    signal closeRequested()
    signal powerToggled(bool state)

    anchors.fill: parent
    z: 99

    opacity: isOpen ? 1.0 : 0.0
    visible: opacity > 0.01

    Behavior on opacity { NumberAnimation { duration: root.isOpen ? 200 : 150; easing.type: Easing.OutQuad } }

    function applyPayload(data, fromAction) {
        if (!data) return;
        if (data.power !== undefined) root.wifiPower = data.power;
        root.wifiActiveSsid = data.active || "";
        root.activeSignal = data.active_signal || 0;
        if (Array.isArray(data.networks)) {
            root.wifiNetworks = data.networks;
        }
        if (data.ok === false && data.error) {
            root.errorMsg = data.error;
            errorHideTimer.restart();
            if (fromAction && data.needs_auth && root.pendingSsid !== "") {
                root.promptSsid = root.pendingSsid;
                root.passwordText = "";
                root.showPassword = false;
                root.isPasswordPromptOpen = true;
                wifiPasswordInput.forceActiveFocus();
            }
        } else if (fromAction && data.ok !== false) {
            root.errorMsg = "";
        }
    }

    onIsOpenChanged: {
        if (!isOpen) {
            isPasswordPromptOpen = false;
            passwordText = "";
            promptSsid = "";
            showPassword = false;
            pendingAction = "";
            pendingSsid = "";
            errorMsg = "";
            _didAutoScan = false;
            wifiScanner.running = false;
            wifiRescanner.running = false;
        } else {
            forceActiveFocus();
            _didAutoScan = false;
            if (!wifiScanner.running && !wifiToggler.running) {
                wifiScanner.running = true;
            }
        }
    }

    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape) {
            if (root.isPasswordPromptOpen) {
                root.isPasswordPromptOpen = false;
            } else {
                root.closeRequested();
            }
            event.accepted = true;
        }
    }

    Timer {
        id: errorHideTimer
        interval: 6000
        repeat: false
        onTriggered: root.errorMsg = ""
    }

    // Fast cached scan (--rescan no) — populates UI immediately, then kicks off background hardware rescan
    Process {
        id: wifiScanner
        command: ["python3", Quickshell.shellDir + "/scripts/network/manage_wifi.py", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.applyPayload(JSON.parse(this.text), false);
                } catch (e) {}
                if (root.isOpen && root.wifiPower && !root._didAutoScan && !wifiRescanner.running) {
                    root._didAutoScan = true;
                    wifiRescanner.running = true;
                }
            }
        }
    }

    // Active hardware rescan (--rescan yes) — keeps cached list visible while scanning
    Process {
        id: wifiRescanner
        command: ["python3", Quickshell.shellDir + "/scripts/network/manage_wifi.py", "rescan"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.applyPayload(JSON.parse(this.text), false);
                } catch (e) {}
            }
        }
    }

    // Connection / radio mutation runner
    Process {
        id: wifiToggler
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.applyPayload(JSON.parse(this.text), true);
                } catch (e) {}
                root.pendingAction = "";
                root.pendingSsid = "";
            }
        }
    }

    function runWifiCommand(actionName, ssid, args) {
        root.pendingAction = actionName;
        root.pendingSsid = ssid || "";
        root.errorMsg = "";
        wifiToggler.running = false;
        wifiToggler.command = ["python3", Quickshell.shellDir + "/scripts/network/manage_wifi.py"].concat(args);
        wifiToggler.running = true;
    }

    function connect(ssid, password) {
        var args = ["connect", ssid];
        if (password) args.push(password);
        runWifiCommand("connect", ssid, args);
    }

    function disconnectActive() {
        runWifiCommand("disconnect", root.wifiActiveSsid, ["disconnect"]);
    }

    function forgetNetwork(ssid) {
        runWifiCommand("forget", ssid, ["forget", ssid]);
    }

    function togglePower(val) {
        root.wifiPower = val;
        root.powerToggled(val);
        runWifiCommand("power", "", [val ? "on" : "off"]);
    }

    function rescan() {
        if (wifiRescanner.running) return;
        if (!root.wifiPower) return;
        wifiRescanner.running = true;
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Style.drawerMargin
        spacing: Style.drawerSpacing

        // === Unified Drawer Header ===
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 26
            spacing: 8

            M3Icon {
                name: root.wifiPower ? "wifi" : "wifi_off"
                size: 16
                color: root.wifiPower ? Style.accent : Style.textMuted
            }

            Text {
                Layout.fillWidth: true
                text: root.isPasswordPromptOpen ? "Enter Password" : "Wi-Fi Network"
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeLarge
                font.weight: Style.fontWeightBold
                color: Style.textPrimary
                elide: Text.ElideRight
            }

            Rectangle {
                readonly property bool isRefreshing: wifiRescanner.running || wifiScanner.running || wifiToggler.running
                width: 24; height: 24; radius: 12
                color: wifiRefM.containsMouse ? Style.cardBgHover : Style.cardBg
                border.color: isRefreshing ? Style.accent : Style.cardBorder
                border.width: 1
                visible: !root.isPasswordPromptOpen && root.wifiPower
                scale: wifiRefM.pressed ? 0.92 : (wifiRefM.containsMouse ? 1.06 : 1.0)
                Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.30; epsilon: Style.springScaleEpsilon } }
                Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                Behavior on border.color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                M3Icon {
                    anchors.centerIn: parent
                    name: "restart_alt"
                    size: 13
                    color: Style.textPrimary
                    opacity: parent.isRefreshing ? 0.0 : 1.0
                    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }
                }
                LoadingSpinner {
                    anchors.centerIn: parent
                    size: 13
                    color: Style.accent
                    running: parent.isRefreshing
                }
                MouseArea {
                    id: wifiRefM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: root.rescan()
                }
            }

            CustomSwitch {
                visible: !root.isPasswordPromptOpen
                checked: root.wifiPower
                onToggled: function(val) { root.togglePower(val); }
            }

            Rectangle {
                width: 24; height: 24; radius: 12
                color: wifiCloseM.containsMouse ? Style.cardBgHover : Style.cardBg
                border.color: Style.cardBorder
                border.width: 1
                scale: wifiCloseM.pressed ? 0.92 : (wifiCloseM.containsMouse ? 1.06 : 1.0)
                Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.30; epsilon: Style.springScaleEpsilon } }
                Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                M3Icon {
                    anchors.centerIn: parent
                    name: "close"
                    size: 13
                    color: Style.textLight
                }
                MouseArea {
                    id: wifiCloseM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.isPasswordPromptOpen) root.isPasswordPromptOpen = false;
                        else root.closeRequested();
                    }
                }
            }
        }

        // === Inline Error Banner ===
        Rectangle {
            readonly property bool showErr: root.errorMsg !== ""
            Layout.fillWidth: true
            Layout.preferredHeight: showErr ? 30 : 0
            opacity: showErr ? 1.0 : 0.0
            clip: true
            radius: Style.radiusTile
            color: Qt.rgba(Style.danger.r, Style.danger.g, Style.danger.b, 0.14)
            border.color: Style.danger
            border.width: showErr ? 1 : 0
            visible: Layout.preferredHeight > 0.5 || opacity > 0.01

            Behavior on Layout.preferredHeight { NumberAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
            Behavior on opacity { NumberAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10; anchors.rightMargin: 8
                spacing: 6
                M3Icon { name: "warning"; size: 14; color: Style.danger }
                Text {
                    Layout.fillWidth: true
                    text: root.errorMsg
                    font.family: Style.fontFamily; font.pixelSize: Style.fontSizeCaption
                    font.weight: Style.fontWeightMedium
                    color: Style.textPrimary
                    elide: Text.ElideRight
                }
                MouseArea {
                    width: 18; height: 18; cursorShape: Qt.PointingHandCursor
                    onClicked: root.errorMsg = ""
                    M3Icon { anchors.centerIn: parent; name: "close"; size: 11; color: Style.textSecondary }
                }
            }
        }

        Item {
            Layout.fillWidth: true; Layout.fillHeight: true

            // === Password Prompt View ===
            ColumnLayout {
                anchors.fill: parent
                spacing: 10
                opacity: root.isPasswordPromptOpen ? 1.0 : 0.0
                scale: root.isPasswordPromptOpen ? 1.0 : 0.94
                visible: opacity > 0.01

                Behavior on opacity { NumberAnimation { duration: Style.animNormal; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: Style.animSlow; easing.type: Easing.OutCubic } }

                Text {
                    Layout.alignment: Qt.AlignLeft
                    text: "Connecting to: " + root.promptSsid
                    font.family: Style.fontFamily
                    font.pixelSize: Style.fontSizeNormal
                    font.weight: Style.fontWeightSemibold
                    color: Style.textSecondary
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 40
                    radius: Style.radiusTile
                    color: Style.surfaceSubtle
                    border.color: wifiPasswordInput.activeFocus ? Style.accent : Style.cardBorder
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10; anchors.rightMargin: 10
                        spacing: 8

                        M3Icon { name: "lock"; color: Style.textMuted; size: 16 }

                        TextInput {
                            id: wifiPasswordInput
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            font.family: Style.fontFamily
                            font.pixelSize: Style.fontSizeNormal
                            color: Style.textPrimary
                            selectByMouse: true
                            echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                            text: root.passwordText
                            focus: root.isPasswordPromptOpen
                            onTextChanged: root.passwordText = text
                            verticalAlignment: TextInput.AlignVCenter
                            KeyNavigation.tab: wifiCancelBtn
                            onAccepted: {
                                root.connect(root.promptSsid, root.passwordText);
                                root.isPasswordPromptOpen = false;
                            }
                        }

                        Rectangle {
                            width: 24; height: 24; radius: 12
                            color: "transparent"
                            M3Icon {
                                anchors.centerIn: parent
                                name: root.showPassword ? "visibility" : "visibility_off"
                                size: 16
                                color: wifiEyeM.containsMouse ? Style.textPrimary : Style.textMuted
                            }
                            MouseArea {
                                id: wifiEyeM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: root.showPassword = !root.showPassword
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignRight
                    spacing: 8

                    Rectangle {
                        id: wifiCancelBtn
                        implicitWidth: 84; implicitHeight: 32; radius: 16
                        color: wifiCancelM.containsMouse ? Style.cardBgHover : Style.cardBg
                        border.color: Style.controlBorder
                        border.width: 1
                        Behavior on color { ColorAnimation { duration: Style.animFast; easing.type: Easing.OutQuad } }
                        Text {
                            anchors.centerIn: parent; text: "Cancel"
                            font.family: Style.fontFamily; font.pixelSize: Style.fontSizeSmall; font.weight: Style.fontWeightBold
                            color: Style.textPrimary
                        }
                        MouseArea {
                            id: wifiCancelM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: root.isPasswordPromptOpen = false
                        }
                    }

                    Rectangle {
                        implicitWidth: 84; implicitHeight: 32; radius: 16
                        color: Style.accent
                        opacity: root.passwordText.length > 0 ? 1.0 : 0.65
                        Text {
                            anchors.centerIn: parent; text: "Connect"
                            font.family: Style.fontFamily; font.pixelSize: Style.fontSizeSmall; font.weight: Style.fontWeightBold
                            color: Style.textOnAccent
                        }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.connect(root.promptSsid, root.passwordText);
                                root.isPasswordPromptOpen = false;
                            }
                        }
                    }
                }
            }

            // === Network List View ===
            ColumnLayout {
                anchors.fill: parent
                spacing: 6
                opacity: root.isPasswordPromptOpen ? 0.0 : 1.0
                scale: root.isPasswordPromptOpen ? 0.94 : 1.0
                visible: opacity > 0.01

                Behavior on opacity { NumberAnimation { duration: Style.animNormal; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: Style.animSlow; easing.type: Easing.OutCubic } }

                // Status / Connected Banner
                Rectangle {
                    readonly property bool showConn: root.wifiPower && (root.wifiActiveSsid !== "" || (wifiToggler.running && root.pendingAction === "connect"))
                    Layout.fillWidth: true
                    Layout.preferredHeight: showConn ? 36 : 0
                    opacity: showConn ? 1.0 : 0.0
                    clip: true
                    radius: Style.radiusTile
                    color: Style.surfaceSubtle
                    border.color: Style.accent
                    border.width: showConn ? 1 : 0
                    visible: Layout.preferredHeight > 0.5 || opacity > 0.01

                    Behavior on Layout.preferredHeight { NumberAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                    Behavior on opacity { NumberAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10; anchors.rightMargin: 8
                        spacing: 8

                        Item {
                            Layout.preferredWidth: 16
                            Layout.preferredHeight: 16
                            LoadingSpinner {
                                anchors.centerIn: parent
                                size: 15
                                color: Style.accent
                                running: wifiToggler.running
                            }
                            M3Icon {
                                anchors.centerIn: parent
                                name: "wifi"
                                color: Style.accent; size: 16
                                opacity: wifiToggler.running ? 0.0 : 1.0
                                Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }
                            }
                        }

                        Text {
                            text: (wifiToggler.running && root.pendingAction === "connect")
                                ? "Connecting to " + root.pendingSsid + "..."
                                : (root.pendingAction === "disconnect" && wifiToggler.running)
                                    ? "Disconnecting..."
                                    : root.wifiActiveSsid
                            font.family: Style.fontFamily; font.pixelSize: Style.fontSizeSmall
                            font.weight: Style.fontWeightSemibold
                            color: Style.textPrimary
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            readonly property bool showDisc: root.wifiActiveSsid !== "" && !wifiToggler.running
                            opacity: showDisc ? 1.0 : 0.0
                            Layout.preferredWidth: showDisc ? (discLbl.implicitWidth + 14) : 0
                            height: 22
                            clip: true
                            visible: Layout.preferredWidth > 0.5 || opacity > 0.01
                            radius: 11
                            color: discM.containsMouse ? Style.cardBgHover : Style.cardBg
                            border.color: discM.containsMouse ? Style.danger : Style.cardBorder
                            border.width: 1
                            scale: discM.pressed ? 0.94 : (discM.containsMouse ? 1.04 : 1.0)
                            Behavior on Layout.preferredWidth { NumberAnimation { duration: Style.animNormal; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                            Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.30; epsilon: Style.springScaleEpsilon } }
                            Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                            Behavior on border.color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                            Text {
                                id: discLbl
                                anchors.centerIn: parent
                                text: "Disconnect"
                                font.family: Style.fontFamily; font.pixelSize: Style.fontSizeCaption
                                font.weight: Style.fontWeightSemibold
                                color: discM.containsMouse ? Style.danger : Style.textLight
                                Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                            }
                            MouseArea {
                                id: discM; anchors.fill: parent; hoverEnabled: true; enabled: parent.showDisc; cursorShape: Qt.PointingHandCursor
                                onClicked: root.disconnectActive()
                            }
                        }
                    }
                }

                // Empty / Off State
                Rectangle {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    color: "transparent"
                    visible: !root.wifiPower || !root.wifiNetworks || root.wifiNetworks.length === 0

                    Column {
                        anchors.centerIn: parent
                        spacing: 8
                        Item {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 30; height: 30
                            M3Icon {
                                anchors.centerIn: parent
                                name: "wifi_off"
                                size: 30
                                color: Style.textMuted
                                opacity: !root.wifiPower ? 1.0 : 0.0
                                Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutQuad } }
                            }
                            LoadingSpinner {
                                anchors.centerIn: parent
                                size: 24
                                strokeWidth: 2.4
                                color: Style.accent
                                running: root.wifiPower && (wifiScanner.running || wifiRescanner.running)
                            }
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: !root.wifiPower
                                ? "Wi-Fi is Powered Off"
                                : (wifiScanner.running || wifiRescanner.running)
                                    ? "Scanning nearby networks..."
                                    : "No Wi-Fi networks found"
                            font.family: Style.fontFamily; font.pixelSize: Style.fontSizeSmall
                            color: Style.textSecondary
                        }
                    }
                }

                // Network List
                ListView {
                    id: wifiList
                    readonly property bool hasNets: root.wifiPower && root.wifiNetworks && root.wifiNetworks.length > 0
                    Layout.fillWidth: true; Layout.fillHeight: hasNets
                    Layout.preferredHeight: hasNets ? -1 : 0
                    model: hasNets ? root.wifiNetworks : []
                    clip: true
                    spacing: 4
                    opacity: hasNets ? 1.0 : 0.0
                    visible: opacity > 0.01

                    Behavior on opacity { NumberAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }

                    add: Transition {
                        ParallelAnimation {
                            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 200; easing.type: Easing.OutQuad }
                            NumberAnimation { property: "scale"; from: 0.96; to: 1; duration: 200; easing.type: Easing.OutQuad }
                        }
                    }
                    remove: Transition {
                        ParallelAnimation {
                            NumberAnimation { property: "opacity"; to: 0; duration: 150; easing.type: Easing.OutQuad }
                            NumberAnimation { property: "scale"; to: 0.95; duration: 150; easing.type: Easing.OutQuad }
                        }
                    }
                    displaced: Transition {
                        SpringAnimation { properties: "y"; spring: 5.0; damping: 0.45; epsilon: 0.25 }
                    }

                    delegate: Rectangle {
                        width: wifiList.width
                        height: Style.drawerItemHeight
                        radius: Style.radiusTile
                        readonly property bool isBusy: wifiToggler.running && root.pendingSsid === modelData.ssid
                        readonly property bool isHovered: netM.containsMouse || forgetM.containsMouse
                        color: modelData.active ? Style.itemBgActive : (isHovered ? Style.itemBgHover : Style.itemBg)
                        border.color: modelData.active ? Style.accent : (isHovered ? Style.borderStrong : Style.cardBorder)
                        border.width: 1
                        scale: netM.pressed ? 0.985 : 1.0

                        Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.35; epsilon: Style.springScaleEpsilon } }
                        Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                        Behavior on border.color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }

                        MouseArea {
                            id: netM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (wifiToggler.running) return;
                                if (modelData.active) {
                                    root.disconnectActive();
                                } else if (modelData.security && !modelData.saved) {
                                    root.promptSsid = modelData.ssid;
                                    root.passwordText = "";
                                    root.showPassword = false;
                                    root.isPasswordPromptOpen = true;
                                    wifiPasswordInput.forceActiveFocus();
                                } else {
                                    root.connect(modelData.ssid, "");
                                }
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10; anchors.rightMargin: 8
                            spacing: 8

                            M3Icon {
                                name: "wifi"
                                color: modelData.active ? Style.accent : (isHovered ? Style.textBright : Style.textSecondary)
                                size: 15
                                opacity: modelData.signal > 75 ? 1.0 : (modelData.signal > 50 ? 0.8 : (modelData.signal > 25 ? 0.55 : 0.35))
                                Behavior on opacity { NumberAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                            }

                            Text {
                                text: modelData.ssid
                                font.family: Style.fontFamily; font.pixelSize: Style.fontSizeSmall
                                font.weight: modelData.active ? Style.fontWeightSemibold : Style.fontWeightRegular
                                color: isHovered ? Style.textPrimary : Style.textBright
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                            }

                            Text {
                                text: modelData.signal + "%"
                                font.family: Style.fontFamilyMono; font.pixelSize: Style.fontSizeCaption
                                color: isHovered ? Style.textSecondary : Style.textMuted
                                Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                            }

                            // Forget button slides smoothly open on hover (zero snap!)
                            Rectangle {
                                readonly property bool showForget: modelData.saved === true && isHovered && !isBusy
                                Layout.preferredWidth: showForget ? 24 : 0
                                Layout.preferredHeight: 24
                                opacity: showForget ? 1.0 : 0.0
                                scale: forgetM.pressed ? 0.86 : (showForget ? 1.0 : 0.65)
                                visible: Layout.preferredWidth > 0.5 || opacity > 0.01
                                clip: true
                                radius: 12
                                color: forgetM.containsMouse ? Qt.rgba(Style.danger.r, Style.danger.g, Style.danger.b, 0.22) : "transparent"

                                Behavior on Layout.preferredWidth { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
                                Behavior on opacity { NumberAnimation { duration: 170; easing.type: Easing.OutQuad } }
                                Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.34; epsilon: Style.springScaleEpsilon } }
                                Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }

                                M3Icon {
                                    anchors.centerIn: parent
                                    name: "delete"
                                    size: 13
                                    color: forgetM.containsMouse ? Style.danger : Style.textSecondary
                                }
                                MouseArea {
                                    id: forgetM; anchors.fill: parent; hoverEnabled: true; enabled: parent.showForget
                                    cursorShape: parent.showForget ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: function(mouse) {
                                        mouse.accepted = true;
                                        root.forgetNetwork(modelData.ssid);
                                    }
                                }
                            }

                            Item {
                                readonly property bool showSlot: isBusy || modelData.active || modelData.security
                                Layout.preferredWidth: showSlot ? 14 : 0
                                Layout.preferredHeight: 14
                                opacity: showSlot ? 1.0 : 0.0
                                visible: Layout.preferredWidth > 0.5 || opacity > 0.01
                                Behavior on Layout.preferredWidth { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                                Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutQuad } }

                                LoadingSpinner {
                                    anchors.centerIn: parent
                                    size: 14
                                    color: Style.accent
                                    running: isBusy
                                }
                                M3Icon {
                                    anchors.centerIn: parent
                                    name: modelData.active ? "done" : "lock"
                                    color: modelData.active ? Style.accent : (modelData.saved ? Style.textLight : Style.textMuted)
                                    size: 14
                                    opacity: (!isBusy && (modelData.active || modelData.security)) ? 1.0 : 0.0
                                    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
