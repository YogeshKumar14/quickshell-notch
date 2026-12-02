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

    Behavior on opacity { NumberAnimation { duration: root.isOpen ? Style.animNormal : 80; easing.type: Easing.OutQuad } }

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
                text: btDiscoverer.running ? "Scanning Nearby..." : "Bluetooth"
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeLarge
                font.weight: Style.fontWeightBold
                color: Style.textPrimary
            }

            Item { Layout.fillWidth: true }

            // Scan Nearby Devices button
            Rectangle {
                visible: root.btPower
                implicitWidth: scanRow.implicitWidth + 14
                height: 24; radius: 12
                color: btDiscoverer.running
                    ? Style.itemBgActive
                    : (btScanM.containsMouse ? Style.cardBgHover : Style.cardBg)
                border.color: btDiscoverer.running ? Style.accent : Style.cardBorder
                border.width: 1
                RowLayout {
                    id: scanRow
                    anchors.centerIn: parent
                    spacing: 4
                    M3Icon {
                        name: "radiowaves"
                        size: 12
                        color: btDiscoverer.running ? Style.accent : Style.textLight
                    }
                    Text {
                        text: btDiscoverer.running ? "Scanning" : "Scan"
                        font.family: Style.fontFamily; font.pixelSize: Style.fontSizeCaption
                        font.weight: Style.fontWeightSemibold
                        color: btDiscoverer.running ? Style.accent : Style.textLight
                    }
                }
                MouseArea {
                    id: btScanM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: root.discoverNearby()
                }
            }

            // Refresh Snapshot button
            Rectangle {
                width: 24; height: 24; radius: 12
                color: btRefM.containsMouse ? Style.cardBgHover : Style.cardBg
                border.color: Style.cardBorder
                border.width: 1
                visible: root.btPower
                M3Icon {
                    id: btRefIcon
                    anchors.centerIn: parent
                    name: "restart_alt"
                    size: 14
                    color: Style.textPrimary
                    transformOrigin: Item.Center
                    RotationAnimation on rotation {
                        running: btScanner.running || btToggler.running || btDiscoverer.running
                        from: 0; to: 360; loops: Animation.Infinite; duration: Style.animSpinner
                        onRunningChanged: if (!running) btRefIcon.rotation = 0
                    }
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
            Layout.fillWidth: true
            height: 30
            radius: Style.radiusTile
            color: Qt.rgba(Style.danger.r, Style.danger.g, Style.danger.b, 0.14)
            border.color: Style.danger
            border.width: 1
            visible: root.errorMsg !== "" || root.btBlocked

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
            Layout.fillWidth: true
            height: 34
            radius: Style.radiusTile
            color: Style.surfaceSubtle
            border.color: Style.accent
            border.width: 1
            visible: root.btPower && btToggler.running && root.pendingMac !== ""

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10; anchors.rightMargin: 10
                spacing: 8
                M3Icon {
                    id: btActiveIcon
                    name: "restart_alt"
                    color: Style.accent; size: 15
                    transformOrigin: Item.Center
                    RotationAnimation on rotation {
                        running: btToggler.running
                        from: 0; to: 360; loops: Animation.Infinite; duration: Style.animSpinner
                        onRunningChanged: if (!running) btActiveIcon.rotation = 0
                    }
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
            Layout.fillWidth: true; Layout.fillHeight: true
            color: "transparent"
            visible: !root.btPower || !root.btDevices || root.btDevices.length === 0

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
            Layout.fillWidth: true; Layout.fillHeight: true
            model: root.btPower && root.btDevices ? root.btDevices : []
            clip: true
            spacing: 4
            visible: root.btPower && root.btDevices && root.btDevices.length > 0

            delegate: Rectangle {
                width: btList.width
                height: Style.drawerItemHeight
                radius: Style.radiusTile
                readonly property bool isBusy: btToggler.running && root.pendingMac === modelData.mac
                color: modelData.connected ? Style.itemBgActive : (devM.containsMouse ? Style.itemBgHover : Style.itemBg)
                border.color: modelData.connected ? Style.accent : Style.cardBorder
                border.width: 1

                Behavior on color { ColorAnimation { duration: Style.animFast; easing.type: Easing.OutQuad } }
                Behavior on border.color { ColorAnimation { duration: Style.animFast; easing.type: Easing.OutQuad } }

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
                        color: modelData.connected ? Style.accent : Style.textSecondary
                        size: 16
                    }

                    Text {
                        text: modelData.name
                        font.family: Style.fontFamily; font.pixelSize: Style.fontSizeSmall
                        font.weight: modelData.connected ? Style.fontWeightSemibold : Style.fontWeightRegular
                        color: Style.textPrimary
                        Layout.fillWidth: true
                        elide: Text.ElideRight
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
                        visible: !isBusy
                        text: modelData.connected ? "Connected" : (modelData.paired ? "Paired" : "Pair")
                        font.family: Style.fontFamily; font.pixelSize: Style.fontSizeCaption
                        font.weight: modelData.connected ? Style.fontWeightSemibold : Style.fontWeightRegular
                        color: modelData.connected ? Style.accent : (modelData.paired ? Style.textMuted : Style.systemBlue)
                    }

                    // Forget / Unpair icon button on paired devices
                    Rectangle {
                        visible: modelData.paired === true && (devM.containsMouse || rmM.containsMouse) && !isBusy
                        width: 22; height: 22; radius: 11
                        color: rmM.containsMouse ? Qt.rgba(Style.danger.r, Style.danger.g, Style.danger.b, 0.2) : "transparent"
                        M3Icon {
                            anchors.centerIn: parent
                            name: "delete"
                            size: 13
                            color: rmM.containsMouse ? Style.danger : Style.textMuted
                        }
                        MouseArea {
                            id: rmM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: function(mouse) {
                                mouse.accepted = true;
                                root.removeDevice(modelData);
                            }
                        }
                    }

                    M3Icon {
                        id: devBusyIcon
                        name: isBusy ? "restart_alt" : (modelData.connected ? "done" : "")
                        color: Style.accent
                        size: 14
                        visible: name !== ""
                        transformOrigin: Item.Center
                        RotationAnimation on rotation {
                            running: isBusy
                            from: 0; to: 360; loops: Animation.Infinite; duration: Style.animSpinner
                            onRunningChanged: if (!running) devBusyIcon.rotation = 0
                        }
                    }
                }
            }
        }
    }
}
