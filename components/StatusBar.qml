/**
 * StatusBar.qml — Expanded Notch Header Bar & Quick Actions for QuickShell Notch
 *
 * Renders the top header row of the expanded notch matching macOS NotchNook:
 *   - Clean borderless macOS tab icons ("home", "inbox", "eyedropper", "trending_up")
 *   - Center green hardware camera privacy indicator dot
 *   - Quick-action toggles: Wi-Fi, Bluetooth, Notification Bell with badge, Power
 *   - Settings gear icon
 *   - macOS Battery capsule placed on far right: [percentage]% [battery pill]
 */

import QtQuick
import QtQuick.Layouts
import "../theme"

Item {
    id: root

    /** Currently active tab index (0=Media, 1=Apps, 2=Walls, 3=Stats) */
    property int currentPage: 0
    /** Spring tension for tab highlight sliding */
    property real tabSpringTension: 4.5
    /** Spring damping for tab highlight sliding */
    property real tabSpringDamping: 0.30
    /** Micro-interaction animation duration in milliseconds */
    property int buttonSpeed: 180
    /** Whether button scale micro-animations are enabled */
    property bool buttonAnims: true

    /** Whether the notch is currently expanded */
    property bool isExpanded: false
    /** Whether hardware camera is currently active */
    property bool cameraActive: false

    /** Current battery percentage (0..100) */
    property int batteryLevel: 100
    /** Current battery status string ("Charging", "Discharging", "Full") */
    property string batteryStatus: "Discharging"
    /** Battery low-power warning threshold percentage */
    property int batteryWarningThreshold: 20

    /** Current Wi-Fi power state */
    property bool wifiPower: true
    /** Whether Wi-Fi sub-menu overlay is open */
    property bool isWifiMenuOpen: false

    /** Current Bluetooth power state */
    property bool btPower: false
    /** Whether Bluetooth sub-menu overlay is open */
    property bool isBluetoothMenuOpen: false

    /** Unread notification badge count */
    property int notifCount: 0
    /** Whether notification history drawer is open */
    property bool isNotifMenuOpen: false

    /** Whether power confirmation menu is open */
    property bool isPowerMenuOpen: false

    /** Helper function determining battery color per Apple HIG guidelines */
    function getBatteryColor(level, status, warningThreshold) {
        if (status === "Charging") return Style.iosGreen;
        if (level <= 10) return Style.iosRed;
        if (level <= warningThreshold) return Style.iosYellow;
        return Style.textPrimary;
    }

    /** Emitted when user selects a tab */
    signal tabSelected(int index)
    /** Emitted when user toggles Wi-Fi menu */
    signal wifiToggled()
    /** Emitted when user toggles Bluetooth menu */
    signal bluetoothToggled()
    /** Emitted when user toggles Notification menu */
    signal notifToggled()
    /** Emitted when user toggles Power menu */
    signal powerToggled()
    /** Emitted when user clicks Settings gear */
    signal settingsClicked()

    implicitHeight: 20

    // Center Hardware Camera Privacy Indicator Dot (Exact Mathematical Center of Notch)
    Rectangle {
        id: cameraIndicator
        anchors.centerIn: parent
        width: 4; height: 4; radius: 2
        color: Style.success
        visible: root.isExpanded && root.cameraActive
        opacity: visible ? 0.95 : 0.0
        z: 10

        SequentialAnimation {
            id: cameraPulseAnim
            loops: Animation.Infinite
            running: root.isExpanded && root.cameraActive
            NumberAnimation { target: cameraIndicator; property: "opacity"; from: 0.95; to: 0.4; duration: 1200; easing.type: Easing.InOutQuad }
            NumberAnimation { target: cameraIndicator; property: "opacity"; from: 0.4; to: 0.95; duration: 1200; easing.type: Easing.InOutQuad }
            onRunningChanged: {
                if (!running) {
                    cameraIndicator.opacity = (root.isExpanded && root.cameraActive) ? 0.95 : 0.0;
                }
            }
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 6

        // Left: macOS Tab Switcher (Matching Reference: Home, Tray, Walls, Stats)
        Row {
            id: tabRow
            spacing: 12
            Layout.alignment: Qt.AlignVCenter

            Repeater {
                id: tabRepeater
                model: [ "home", "inbox", "eyedropper", "trending_up" ]

                Item {
                    width: 16
                    height: 16

                    property bool isSelected: root.currentPage === index
                    property bool isHovered: tabMouse.containsMouse

                    scale: (root.buttonAnims && tabMouse.pressed) ? 0.85 : ((root.buttonAnims && (isSelected || isHovered)) ? 1.15 : 1.0)
                    Behavior on scale { enabled: root.buttonAnims; SpringAnimation { spring: root.tabSpringTension; damping: root.tabSpringDamping; epsilon: Style.springScaleEpsilon } }

                    M3Icon {
                        anchors.centerIn: parent
                        name: modelData
                        size: 13
                        color: isSelected ? Style.textPrimary : (isHovered ? Style.textBright : Style.textSecondary)
                        Behavior on color { ColorAnimation { duration: root.buttonSpeed; easing.type: Easing.OutQuad } }
                    }

                    MouseArea {
                        id: tabMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.tabSelected(index)
                    }
                }
            }
        }

        Item { Layout.fillWidth: true }

        // Right Controls: Quick Toggles, Settings, and macOS Battery Display
        RowLayout {
            spacing: 8
            Layout.alignment: Qt.AlignVCenter

            // WiFi Status Button (Borderless Glyph)
            Item {
                width: 14; height: 16
                scale: (root.buttonAnims && wifiM.pressed) ? 0.85 : ((root.buttonAnims && wifiM.containsMouse) ? 1.15 : 1.0)
                Behavior on scale { enabled: root.buttonAnims; SpringAnimation { spring: root.tabSpringTension; damping: root.tabSpringDamping; epsilon: Style.springScaleEpsilon } }

                M3Icon {
                    anchors.centerIn: parent
                    name: root.wifiPower ? "wifi" : "wifi_off"
                    size: 13
                    color: root.isWifiMenuOpen ? Style.accent : (wifiM.containsMouse ? Style.textPrimary : (root.wifiPower ? Style.textLight : Style.textMuted))
                    Behavior on color { ColorAnimation { duration: root.buttonSpeed; easing.type: Easing.OutQuad } }
                }

                MouseArea {
                    id: wifiM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.wifiToggled()
                }
            }

            // Bluetooth Status Button (Borderless Glyph)
            Item {
                width: 14; height: 16
                scale: (root.buttonAnims && btM.pressed) ? 0.85 : ((root.buttonAnims && btM.containsMouse) ? 1.15 : 1.0)
                Behavior on scale { enabled: root.buttonAnims; SpringAnimation { spring: root.tabSpringTension; damping: root.tabSpringDamping; epsilon: Style.springScaleEpsilon } }

                M3Icon {
                    anchors.centerIn: parent
                    name: root.btPower ? "bluetooth" : "bluetooth_disabled"
                    size: 13
                    color: root.isBluetoothMenuOpen ? Style.accent : (btM.containsMouse ? Style.textPrimary : (root.btPower ? Style.textLight : Style.textMuted))
                    Behavior on color { ColorAnimation { duration: root.buttonSpeed; easing.type: Easing.OutQuad } }
                }

                MouseArea {
                    id: btM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.bluetoothToggled()
                }
            }

            // Notification Bell Icon (Borderless Glyph)
            Item {
                width: 14; height: 16
                scale: (root.buttonAnims && notifM.pressed) ? 0.85 : ((root.buttonAnims && notifM.containsMouse) ? 1.15 : 1.0)
                Behavior on scale { enabled: root.buttonAnims; SpringAnimation { spring: root.tabSpringTension; damping: root.tabSpringDamping; epsilon: Style.springScaleEpsilon } }

                M3Icon {
                    anchors.centerIn: parent
                    name: "notifications"
                    size: 13
                    color: root.isNotifMenuOpen ? Style.accent : (notifM.containsMouse ? Style.textPrimary : (root.notifCount > 0 ? Style.accent : Style.textLight))
                    Behavior on color { ColorAnimation { duration: root.buttonSpeed; easing.type: Easing.OutQuad } }
                }

                // Notification count badge with spring entrance pop
                Rectangle {
                    visible: root.notifCount > 0
                    scale: root.notifCount > 0 ? 1.0 : 0.0
                    Behavior on scale { SpringAnimation { spring: 6.0; damping: 0.4 } }
                    width: 8; height: 8; radius: 4
                    color: Style.accent
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: 0
                    anchors.rightMargin: -2

                    Text {
                        anchors.centerIn: parent
                        text: root.notifCount > 9 ? "9+" : root.notifCount.toString()
                        font.family: Style.fontFamily
                        font.pixelSize: 6
                        font.weight: Font.Bold
                        color: Style.textOnAccent
                    }
                }

                MouseArea {
                    id: notifM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.notifToggled()
                }
            }

            // Power Button (Borderless Glyph)
            Item {
                width: 14; height: 16
                scale: (root.buttonAnims && powerM.pressed) ? 0.85 : ((root.buttonAnims && powerM.containsMouse) ? 1.15 : 1.0)
                Behavior on scale { enabled: root.buttonAnims; SpringAnimation { spring: root.tabSpringTension; damping: root.tabSpringDamping; epsilon: Style.springScaleEpsilon } }

                M3Icon {
                    anchors.centerIn: parent
                    name: "power"
                    size: 13
                    color: root.isPowerMenuOpen ? Style.danger : (powerM.containsMouse ? Style.danger : Style.textLight)
                    Behavior on color { ColorAnimation { duration: root.buttonSpeed; easing.type: Easing.OutQuad } }
                }

                MouseArea {
                    id: powerM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.powerToggled()
                }
            }

            // Subtle spacer separating system quick-toggles from NotchNook tools
            Item { width: 4; height: 16 }

            // Settings Gear Icon (Matching Reference)
            Item {
                width: 14; height: 16
                scale: (root.buttonAnims && gearM.pressed) ? 0.85 : ((root.buttonAnims && gearM.containsMouse) ? 1.15 : 1.0)
                Behavior on scale { enabled: root.buttonAnims; SpringAnimation { spring: root.tabSpringTension; damping: root.tabSpringDamping; epsilon: Style.springScaleEpsilon } }

                M3Icon {
                    anchors.centerIn: parent
                    name: "settings"
                    size: 13
                    color: gearM.containsMouse ? Style.textPrimary : Style.textLight
                    Behavior on color { ColorAnimation { duration: root.buttonSpeed; easing.type: Easing.OutQuad } }
                }

                MouseArea {
                    id: gearM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.settingsClicked()
                }
            }

            // macOS Battery Display (Matching Reference: [43%] [Battery Pill] at far right)
            RowLayout {
                id: batteryDisplayRow
                spacing: 4
                Layout.alignment: Qt.AlignVCenter

                readonly property color batColor: root.getBatteryColor(root.batteryLevel, root.batteryStatus, root.batteryWarningThreshold)

                // Crisp Percentage Text
                Text {
                    text: root.batteryLevel + "%"
                    font.family: Style.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                    color: Style.textPrimary
                    Layout.alignment: Qt.AlignVCenter
                }

                // Rounded Battery Capsule
                Item {
                    implicitWidth: 20
                    implicitHeight: 11
                    Layout.alignment: Qt.AlignVCenter

                    // Outer Pill Body
                    Rectangle {
                        id: batBody
                        width: 18
                        height: 10
                        radius: 3
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        color: "transparent"
                        border.color: batteryDisplayRow.batColor
                        border.width: 1.0

                        Behavior on border.color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }

                        // Fluid Inner Fill Bar
                        Rectangle {
                            id: batFill
                            x: 1
                            y: 1
                            height: parent.height - 2
                            width: Math.max(0, Math.min(parent.width - 2, Math.round((parent.width - 2) * (root.batteryLevel / 100.0))))
                            radius: 2
                            color: batteryDisplayRow.batColor
                            opacity: 0.92

                            Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutQuad } }
                            Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                        }

                        // Centered Bolt Icon when Charging
                        M3Icon {
                            name: "bolt"
                            size: 8
                            color: Style.batteryBolt
                            visible: root.batteryStatus === "Charging"
                            anchors.centerIn: parent
                            z: 5
                        }
                    }

                    // Positive Terminal Cap
                    Rectangle {
                        anchors.left: batBody.right
                        anchors.leftMargin: 0.8
                        anchors.verticalCenter: batBody.verticalCenter
                        width: 1.2
                        height: 3.5
                        radius: 0.6
                        color: batteryDisplayRow.batColor

                        Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                    }
                }
            }
        }
    }
}
