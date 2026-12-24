/**
 * PowerMenu.qml — System Power Actions & Confirmation Overlay for QuickShell Notch
 *
 * Renders system session controls:
 *   - Shutdown, Reboot, Sleep, Logout
 *   - 5-second animated countdown confirmation dialog
 */

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../theme"

Item {
    id: root

    /** Whether power menu overlay is currently visible */
    required property bool isOpen
    /** Whether confirmation countdown screen is active */
    property bool isConfirming: false
    /** Currently focused power action index (0..4) */
    property int selectedIndex: 0
    /** Human-readable title of pending action (e.g. "Shutdown") */
    property string pendingTitle: ""
    /** Seconds remaining in auto-confirmation countdown */
    property int countdown: 5
    /** Shell command to execute upon confirmation */
    property string pendingCmd: ""

    /** Emitted when an action is initiated */
    signal triggered(string title, string cmd)
    /** Emitted when confirmation is cancelled */
    signal cancelled()
    /** Emitted when power command is executed */
    signal executed()
    /** Emitted when user dismisses power menu */
    signal closeRequested()

    anchors.fill: parent
    z: 99

    opacity: isOpen ? 1.0 : 0.0
    visible: opacity > 0.01

    Behavior on opacity { NumberAnimation { duration: root.isOpen ? 180 : 80; easing.type: Easing.OutQuad } }

    onIsOpenChanged: {
        if (!root.isOpen) {
            countdownTimer.stop();
            root.isConfirming = false;
        }
    }

    Process {
        id: powerProc
    }

    Timer {
        id: countdownTimer
        interval: 1000
        repeat: true
        running: root.isConfirming
        onTriggered: {
            if (root.countdown > 1) {
                root.countdown -= 1;
            } else {
                countdownTimer.stop();
                root.execute();
            }
        }
    }

    function trigger(title, cmd) {
        root.pendingTitle = title;
        root.pendingCmd = cmd;
        root.countdown = 5;
        root.isConfirming = true;
        countdownTimer.restart();
        root.triggered(title, cmd);
    }

    function execute() {
        if (!root.isOpen) return;
        if (root.pendingCmd !== "") {
            powerProc.command = ["bash", "-c", root.pendingCmd];
            powerProc.running = true;
        }
        root.isConfirming = false;
        root.executed();
    }

    function cancel() {
        countdownTimer.stop();
        root.isConfirming = false;
        root.cancelled();
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Style.drawerMargin
        spacing: Style.drawerSpacing

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 26
            spacing: 8

            M3Icon {
                name: "power"
                size: 16
                color: Style.danger
            }

            Text {
                text: root.isConfirming ? "Confirm Action" : "Power Options"
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeLarge
                font.weight: Style.fontWeightBold
                color: Style.textPrimary
                Layout.fillWidth: true
            }

            // Instant 1-click Lock Screen pill (no countdown)
            Rectangle {
                visible: !root.isConfirming
                Layout.preferredHeight: 24
                Layout.preferredWidth: lockRow.implicitWidth + 14
                radius: 12
                color: powerLockM.containsMouse ? Qt.alpha(Style.accent, 0.24) : Style.cardBg
                border.color: powerLockM.containsMouse ? Qt.alpha(Style.accent, 0.55) : Style.cardBorder
                border.width: 1
                scale: powerLockM.pressed ? 0.92 : (powerLockM.containsMouse ? 1.05 : 1.0)
                Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.30; epsilon: Style.springScaleEpsilon } }
                Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                Behavior on border.color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }

                RowLayout {
                    id: lockRow
                    anchors.centerIn: parent
                    spacing: 4
                    M3Icon { name: "lock"; size: 11; color: powerLockM.containsMouse ? Style.accent : Style.textLight }
                    Text {
                        text: "Lock"
                        font.family: Style.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: powerLockM.containsMouse ? Style.textPrimary : Style.textLight
                    }
                }
                MouseArea {
                    id: powerLockM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        powerProc.command = ["python3", Quickshell.shellDir + "/scripts/notch/notch_ipc.py", "lock"];
                        powerProc.running = true;
                        root.closeRequested();
                    }
                }
            }

            Rectangle {
                width: 24; height: 24; radius: 12
                color: powerCloseM.containsMouse ? Style.cardBgHover : Style.cardBg
                border.color: Style.cardBorder
                border.width: 1
                scale: powerCloseM.pressed ? 0.92 : (powerCloseM.containsMouse ? 1.06 : 1.0)
                Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.30; epsilon: Style.springScaleEpsilon } }
                Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                M3Icon {
                    anchors.centerIn: parent
                    name: "close"
                    size: 13
                    color: Style.textLight
                }
                MouseArea {
                    id: powerCloseM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: root.closeRequested()
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            GridLayout {
                anchors.fill: parent
                columns: 2
                rowSpacing: 10
                columnSpacing: 10

                opacity: root.isConfirming ? 0.0 : 1.0
                scale: root.isConfirming ? 0.94 : 1.0
                visible: opacity > 0.01

                Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                Repeater {
                    model: [
                        { title: "Shutdown", icon: "power_settings_new", color: Style.danger, cmd: "systemctl poweroff" },
                        { title: "Reboot", icon: "restart_alt", color: Style.warning, cmd: "systemctl reboot" },
                        { title: "Sleep", icon: "coffee", color: Style.teal, cmd: "systemctl suspend" },
                        { title: "Logout", icon: "logout", color: Style.purple, cmd: "hyprctl dispatch exit" }
                    ]

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Style.radiusMedium
                        color: index === root.selectedIndex ? Style.itemBgActive : (pCardM.containsMouse ? Style.itemBgHover : Style.itemBg)
                        border.color: index === root.selectedIndex ? modelData.color : Style.itemBorder
                        border.width: index === root.selectedIndex ? 2 : 1
                        scale: index === root.selectedIndex ? 1.04 : 1.0

                        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                        Behavior on color { ColorAnimation { duration: Style.animFast; easing.type: Easing.OutQuad } }
                        Behavior on border.color { ColorAnimation { duration: Style.animFast; easing.type: Easing.OutQuad } }

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 6

                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                width: 38; height: 38; radius: 19
                                color: Qt.alpha(modelData.color, index === root.selectedIndex ? 0.25 : 0.15)
                                border.color: Qt.alpha(modelData.color, 0.4)
                                border.width: 1
                                Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }

                                M3Icon {
                                    anchors.centerIn: parent
                                    name: modelData.icon
                                    size: 24
                                    color: modelData.color
                                }
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.title
                                font.family: Style.fontFamily
                                font.pixelSize: Style.fontSizeSmall
                                font.weight: Font.Bold
                                color: Style.textPrimary
                            }
                        }

                        MouseArea {
                            id: pCardM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.selectedIndex = index
                            onClicked: root.trigger(modelData.title, modelData.cmd)
                        }
                    }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                Layout.alignment: Qt.AlignCenter
                spacing: 12

                opacity: root.isConfirming ? 1.0 : 0.0
                scale: root.isConfirming ? 1.0 : 1.06
                visible: opacity > 0.01

                Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.pendingTitle + "?"
                    font.family: Style.fontFamilyDisplay
                    font.pixelSize: Style.fontSizeTitle
                    font.weight: Font.Bold
                    color: Style.textPrimary
                }

                Text {
                    id: countdownText
                    Layout.alignment: Qt.AlignHCenter
                    text: "Executing in " + root.countdown + "s"
                    font.family: Style.fontFamily
                    font.pixelSize: Style.fontSizeNormal
                    font.weight: Font.Bold
                    color: Style.accent
                    scale: 1.0

                    SequentialAnimation on scale {
                        running: root.isConfirming
                        loops: Animation.Infinite
                        NumberAnimation { to: 1.06; duration: 500; easing.type: Easing.OutQuad }
                        NumberAnimation { to: 1.0; duration: 500; easing.type: Easing.InQuad }
                    }
                }

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 12

                    Rectangle {
                        implicitWidth: 100
                        implicitHeight: 36
                        radius: 18
                        color: pCancelM.containsMouse ? Style.cardBgHover : Style.cardBg
                        border.color: Style.controlBorder
                        scale: pCancelM.pressed ? 0.95 : (pCancelM.containsMouse ? 1.04 : 1.0)
                        Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.30; epsilon: Style.springScaleEpsilon } }
                        Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }

                        Text {
                            anchors.centerIn: parent
                            text: "Cancel"
                            font.family: Style.fontFamily
                            font.pixelSize: Style.fontSizeNormal
                            font.weight: Font.Bold
                            color: Style.textPrimary
                        }

                        MouseArea {
                            id: pCancelM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.cancel()
                        }
                    }

                    Rectangle {
                        implicitWidth: 100
                        implicitHeight: 36
                        radius: 18
                        color: Style.danger

                        scale: pConfirmM.pressed ? 0.95 : (pConfirmM.containsMouse ? 1.05 : 1.0)
                        Behavior on scale { NumberAnimation { duration: Style.animFast; easing.type: Easing.OutQuad } }

                        Text {
                            anchors.centerIn: parent
                            text: "Confirm"
                            font.family: Style.fontFamily
                            font.pixelSize: Style.fontSizeNormal
                            font.weight: Font.Bold
                            color: Style.textPrimary
                        }

                        MouseArea {
                            id: pConfirmM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.execute()
                        }
                    }
                }
            }
        }
    }
}
