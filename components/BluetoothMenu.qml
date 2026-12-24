/**
 * BluetoothMenu.qml — Bluetooth Device Manager Drawer for QuickShell Notch
 *
 * Features:
 *   - FocusScope keyboard support (Escape closes drawer cleanly)
 *   - Fast BlueZ D-Bus snapshot (~90ms) + active nearby device discovery (Scan)
 *   - Device-type icons (headphones, speaker, mouse, keyboard, laptop, display)
 *   - Battery percentage badge, paired/connected status, per-row busy spinner & Forget
 *   - Inline error & rfkill hardware-block notices
 */

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../theme"

FocusScope {
    id: root

    required property bool isOpen
    property bool btPower: false
    property bool btBlocked: false
    property var btDevices: []
    property alias devices: root.btDevices

    property string pendingAction: ""
    property string pendingMac: ""
    property string pendingName: ""
    property string errorMsg: ""

    signal closeRequested()
    signal powerToggled(bool state)

    anchors.fill: parent
    z: 99

    opacity: isOpen ? 1.0 : 0.0
    visible: opacity > 0.01

    Behavior on opacity { NumberAnimation { duration: root.isOpen ? 200 : 150; easing.type: Easing.OutQuad } }

    function applyPayload(data, fromAction) {
        if (!data) return;
        if (data.power !== undefined) root.btPower = data.power;
        if (data.blocked !== undefined) root.btBlocked = data.blocked;
        if (Array.isArray(data.devices)) root.btDevices = data.devices;
        if (data.ok === false && data.error) {
            root.errorMsg = data.error;
            errorHideTimer.restart();
        } else if (fromAction && data.ok !== false) {
            root.errorMsg = "";
        }
    }

    function deviceIcon(dev) {
        var ic = (dev && dev.icon) ? dev.icon.toLowerCase() : "";
        if (ic.indexOf("headset") !== -1 || ic.indexOf("headphone") !== -1) return "headphones";
        if (ic.indexOf("audio-card") !== -1 || ic.indexOf("speaker") !== -1) return "speaker";
        if (ic.indexOf("mouse") !== -1) return "mouse";
        if (ic.indexOf("keyboard") !== -1) return "keyboard";
        if (ic.indexOf("computer") !== -1 || ic.indexOf("phone") !== -1) return "laptopcomputer";
        if (ic.indexOf("display") !== -1) return "display";
        return "bluetooth";
    }

    onIsOpenChanged: {
        if (!isOpen) {
            btScanner.running = false;
            btDiscoverer.running = false;
            pendingAction = "";
            pendingMac = "";
            errorMsg = "";
        } else {
            forceActiveFocus();
            if (!btScanner.running && !btToggler.running) {
                btScanner.running = true;
            }
        }
    }

    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape) {
            root.closeRequested();
            event.accepted = true;
        }
    }

    Timer {
        id: errorHideTimer
        interval: 6000
        repeat: false
        onTriggered: root.errorMsg = ""
    }

    // Fast BlueZ D-Bus snapshot
    Process {
        id: btScanner
        command: ["python3", Quickshell.shellDir + "/scripts/network/manage_bluetooth.py", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.applyPayload(JSON.parse(this.text), false);
                } catch (e) {}
            }
        }
    }

    // Bounded discovery scan (~4.5s) to find nearby unpaired peripherals
    Process {
        id: btDiscoverer
        command: ["python3", Quickshell.shellDir + "/scripts/network/manage_bluetooth.py", "scan"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.applyPayload(JSON.parse(this.text), true);
                } catch (e) {}
            }
        }
    }

    // Connection / pair / remove / power actions
    Process {
        id: btToggler
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.applyPayload(JSON.parse(this.text), true);
                } catch (e) {}
                root.pendingAction = "";
                root.pendingMac = "";
                root.pendingName = "";
            }
        }
    }

    Timer {
        id: autoScanTimer
        interval: 5000
        running: root.isOpen && root.btPower && !btToggler.running && !btDiscoverer.running
        repeat: true
        onTriggered: if (!btScanner.running) btScanner.running = true
    }

    function runBtCommand(actionName, mac, devName, args) {
        root.pendingAction = actionName;
        root.pendingMac = mac || "";
        root.pendingName = devName || "";
        root.errorMsg = "";
        btToggler.running = false;
        btToggler.command = ["python3", Quickshell.shellDir + "/scripts/network/manage_bluetooth.py"].concat(args);
        btToggler.running = true;
    }

    function handleDeviceClick(dev) {
        if (btToggler.running) return;
        var action = dev.paired ? "toggle_conn" : "pair";
        runBtCommand(action, dev.mac, dev.name, [action, dev.mac]);
    }

    function removeDevice(dev) {
        if (btToggler.running) return;
        runBtCommand("remove", dev.mac, dev.name, ["remove", dev.mac]);
    }

    function togglePower(val) {
        root.btPower = val;
        root.powerToggled(val);
        runBtCommand("power", "", "", [val ? "on" : "off"]);
    }

    function refreshList() {
        if (!btScanner.running && !btToggler.running) btScanner.running = true;
    }

    function discoverNearby() {
        if (!root.btPower || btDiscoverer.running || btToggler.running) return;
        root.errorMsg = "";
        btDiscoverer.running = true;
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
                name: root.btPower ? "bluetooth" : "bluetooth_disabled"
                size: 16
                color: root.btPower ? Style.accent : Style.textMuted
            }

            Text {
                Layout.fillWidth: true
                text: "Bluetooth"
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeLarge
                font.weight: Style.fontWeightBold
                color: Style.textPrimary
                elide: Text.ElideRight
            }

            // Scan Nearby Devices button (fixed compact width + smooth pulse when active, zero overflow)
            Rectangle {
                visible: root.btPower
                Layout.preferredWidth: scanBtnLbl.implicitWidth + 32
                height: 24; radius: 12
                color: btDiscoverer.running
                    ? Style.itemBgActive
                    : (btScanM.containsMouse ? Style.cardBgHover : Style.cardBg)
                border.color: btDiscoverer.running ? Style.accent : Style.cardBorder
                border.width: 1
                scale: btScanM.pressed ? 0.94 : (btScanM.containsMouse ? 1.04 : 1.0)
                Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.30; epsilon: Style.springScaleEpsilon } }
                Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                Behavior on border.color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                RowLayout {
                    id: scanRow
                    anchors.centerIn: parent
                    spacing: 4
                    M3Icon {
                        id: scanIcon
                        name: "radiowaves"
                        size: 12
                        color: btDiscoverer.running ? Style.accent : Style.textLight
                        SequentialAnimation on opacity {
                            running: btDiscoverer.running
                            loops: Animation.Infinite
                            NumberAnimation { to: 0.35; duration: 550; easing.type: Easing.InOutQuad }
                            NumberAnimation { to: 1.0; duration: 550; easing.type: Easing.InOutQuad }
                            onRunningChanged: if (!running) scanIcon.opacity = 1.0
                        }
                    }
                    Text {
                        id: scanBtnLbl
                        text: "Scan"
                        font.family: Style.fontFamily; font.pixelSize: Style.fontSizeCaption
                        font.weight: Style.fontWeightSemibold
                        color: btDiscoverer.running ? Style.accent : Style.textLight
                        Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                    }
                }
                MouseArea {
                    id: btScanM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: root.discoverNearby()
                }
            }

            // Refresh Snapshot button (crossfades cleanly to zero-wobble LoadingSpinner)
            Rectangle {
                readonly property bool isRefreshing: btScanner.running || btToggler.running || btDiscoverer.running
                width: 24; height: 24; radius: 12
                color: btRefM.containsMouse ? Style.cardBgHover : Style.cardBg
                border.color: isRefreshing ? Style.accent : Style.cardBorder
                border.width: 1
                visible: root.btPower
                scale: btRefM.pressed ? 0.92 : (btRefM.containsMouse ? 1.06 : 1.0)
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
                    id: btRefM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: root.refreshList()
                }
            }

            CustomSwitch {
                checked: root.btPower
                onToggled: function(val) { root.togglePower(val); }
            }

            Rectangle {
                width: 24; height: 24; radius: 12
                color: btCloseM.containsMouse ? Style.cardBgHover : Style.cardBg
                border.color: Style.cardBorder
                border.width: 1
                scale: btCloseM.pressed ? 0.92 : (btCloseM.containsMouse ? 1.06 : 1.0)
                Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.30; epsilon: Style.springScaleEpsilon } }
                Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                M3Icon {
                    anchors.centerIn: parent
                    name: "close"
                    size: 13
                    color: Style.textLight
                }
                MouseArea {
                    id: btCloseM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: root.closeRequested()
                }
            }
        }

        // === Error / Hardware Block Banner ===
        Rectangle {
            readonly property bool showBanner: root.errorMsg !== "" || root.btBlocked
            Layout.fillWidth: true
            Layout.preferredHeight: showBanner ? 30 : 0
            opacity: showBanner ? 1.0 : 0.0
            clip: true
            radius: Style.radiusTile
            color: Qt.rgba(Style.danger.r, Style.danger.g, Style.danger.b, 0.14)
            border.color: Style.danger
            border.width: showBanner ? 1 : 0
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
                    text: root.errorMsg !== "" ? root.errorMsg : "Bluetooth is blocked by rfkill"
                    font.family: Style.fontFamily; font.pixelSize: Style.fontSizeCaption
                    font.weight: Style.fontWeightMedium
                    color: Style.textPrimary
                    elide: Text.ElideRight
                }
                MouseArea {
                    visible: root.errorMsg !== ""
                    width: 18; height: 18; cursorShape: Qt.PointingHandCursor
                    onClicked: root.errorMsg = ""
                    M3Icon { anchors.centerIn: parent; name: "close"; size: 11; color: Style.textSecondary }
                }
            }
        }

        // === Active Pairing / Connecting Status Bar ===
        Rectangle {
            readonly property bool showBusyBar: root.btPower && btToggler.running && root.pendingMac !== ""
            Layout.fillWidth: true
            Layout.preferredHeight: showBusyBar ? 34 : 0
            opacity: showBusyBar ? 1.0 : 0.0
            clip: true
            radius: Style.radiusTile
            color: Style.surfaceSubtle
            border.color: Style.accent
            border.width: showBusyBar ? 1 : 0
            visible: Layout.preferredHeight > 0.5 || opacity > 0.01

            Behavior on Layout.preferredHeight { NumberAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
            Behavior on opacity { NumberAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10; anchors.rightMargin: 10
                spacing: 8
                LoadingSpinner {
                    size: 14
                    color: Style.accent
                    running: btToggler.running
                }
                Text {
                    text: (root.pendingAction === "pair" ? "Pairing " : (root.pendingAction === "remove" ? "Removing " : "Updating "))
                          + (root.pendingName || root.pendingMac) + "..."
                    font.family: Style.fontFamily; font.pixelSize: Style.fontSizeSmall
                    font.weight: Style.fontWeightSemibold
                    color: Style.textPrimary
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
            }
        }

        // === Empty / Off State ===
        Rectangle {
            readonly property bool isEmpty: !root.btPower || !root.btDevices || root.btDevices.length === 0
            Layout.fillWidth: true; Layout.fillHeight: isEmpty
            Layout.preferredHeight: isEmpty ? -1 : 0
            color: "transparent"
            opacity: isEmpty ? 1.0 : 0.0
            visible: opacity > 0.01

            Behavior on opacity { NumberAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }

            Column {
                anchors.centerIn: parent
                spacing: 8
                M3Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: !root.btPower ? "bluetooth_disabled" : "radiowaves"
                    size: 30
                    color: Style.textMuted
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: !root.btPower
                        ? "Bluetooth is Powered Off"
                        : btDiscoverer.running
                            ? "Scanning for nearby Bluetooth devices..."
                            : "No devices found — click Scan to discover"
                    font.family: Style.fontFamily; font.pixelSize: Style.fontSizeSmall
                    color: Style.textSecondary
                }
            }
        }

        // === Device List ===
        ListView {
            id: btList
            readonly property bool hasItems: root.btPower && root.btDevices && root.btDevices.length > 0
            Layout.fillWidth: true; Layout.fillHeight: hasItems
            Layout.preferredHeight: hasItems ? -1 : 0
            model: hasItems ? root.btDevices : []
            clip: true
            spacing: 4
            opacity: hasItems ? 1.0 : 0.0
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
                width: btList.width
                height: Style.drawerItemHeight
                radius: Style.radiusTile
                readonly property bool isBusy: btToggler.running && root.pendingMac === modelData.mac
                readonly property bool isHovered: devM.containsMouse || rmM.containsMouse
                color: modelData.connected ? Style.itemBgActive : (isHovered ? Style.itemBgHover : Style.itemBg)
                border.color: modelData.connected ? Style.accent : (isHovered ? Style.borderStrong : Style.cardBorder)
                border.width: 1
                scale: devM.pressed ? 0.985 : 1.0

                Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.35; epsilon: Style.springScaleEpsilon } }
                Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                Behavior on border.color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }

                MouseArea {
                    id: devM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: root.handleDeviceClick(modelData)
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10; anchors.rightMargin: 8
                    spacing: 8

                    M3Icon {
                        name: root.deviceIcon(modelData)
                        color: modelData.connected ? Style.accent : (isHovered ? Style.textBright : Style.textSecondary)
                        size: 16
                    }

                    Text {
                        text: modelData.name
                        font.family: Style.fontFamily; font.pixelSize: Style.fontSizeSmall
                        font.weight: modelData.connected ? Style.fontWeightSemibold : Style.fontWeightRegular
                        color: isHovered ? Style.textPrimary : Style.textBright
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                    }

                    // Battery percentage pill when BlueZ reports Battery1
                    Rectangle {
                        visible: modelData.battery !== null && modelData.battery !== undefined
                        implicitWidth: batLbl.implicitWidth + 10
                        height: 18; radius: 9
                        color: Style.cardBg
                        border.color: Style.cardBorder
                        border.width: 1
                        Text {
                            id: batLbl
                            anchors.centerIn: parent
                            text: modelData.battery + "%"
                            font.family: Style.fontFamilyMono; font.pixelSize: Style.fontSizeTiny
                            color: modelData.battery <= 20 ? Style.warningYellow : Style.success
                        }
                    }

                    // Status tag (Connected / Paired / Pair)
                    Text {
                        opacity: !isBusy ? 1.0 : 0.0
                        Layout.preferredWidth: !isBusy ? implicitWidth : 0
                        clip: true
                        text: modelData.connected ? "Connected" : (modelData.paired ? "Paired" : "Pair")
                        font.family: Style.fontFamily; font.pixelSize: Style.fontSizeCaption
                        font.weight: modelData.connected ? Style.fontWeightSemibold : Style.fontWeightRegular
                        color: modelData.connected ? Style.accent : (modelData.paired ? (isHovered ? Style.textSecondary : Style.textMuted) : Style.systemBlue)
                        Behavior on opacity { NumberAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                        Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                    }

                    // Forget / Unpair icon button slides smoothly open on hover (zero snap!)
                    Rectangle {
                        readonly property bool showRm: modelData.paired === true && isHovered && !isBusy
                        Layout.preferredWidth: showRm ? 24 : 0
                        Layout.preferredHeight: 24
                        opacity: showRm ? 1.0 : 0.0
                        scale: rmM.pressed ? 0.86 : (showRm ? 1.0 : 0.65)
                        visible: Layout.preferredWidth > 0.5 || opacity > 0.01
                        clip: true
                        radius: 12
                        color: rmM.containsMouse ? Qt.rgba(Style.danger.r, Style.danger.g, Style.danger.b, 0.22) : "transparent"

                        Behavior on Layout.preferredWidth { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
                        Behavior on opacity { NumberAnimation { duration: 170; easing.type: Easing.OutQuad } }
                        Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.34; epsilon: Style.springScaleEpsilon } }
                        Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }

                        M3Icon {
                            anchors.centerIn: parent
                            name: "delete"
                            size: 13
                            color: rmM.containsMouse ? Style.danger : Style.textSecondary
                        }
                        MouseArea {
                            id: rmM; anchors.fill: parent; hoverEnabled: true; enabled: parent.showRm
                            cursorShape: parent.showRm ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: function(mouse) {
                                mouse.accepted = true;
                                root.removeDevice(modelData);
                            }
                        }
                    }

                    Item {
                        readonly property bool showSlot: isBusy || modelData.connected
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
                            name: "done"
                            color: Style.accent
                            size: 14
                            opacity: (!isBusy && modelData.connected) ? 1.0 : 0.0
                            Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }
                        }
                    }
                }
            }
        }
    }
}
