/**
 * AudioMenu.qml — Audio Devices & Volume Drawer for QuickShell Notch
 *
 * Unified FocusScope drawer for 1-click Output Sink & Input Source routing via PipeWire wpctl.
 */

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../theme"

FocusScope {
    id: root

    required property bool isOpen
    property bool waitReveal: false
    property int volumeLevel: 50
    property bool volumeMuted: false
    property int micLevel: 50
    property bool micMuted: false
    property var sinks: []
    property var sources: []

    signal closeRequested()

    // Fixed drawer size prevents ColumnLayout/ListView per-frame reflow jitter during close
    width: Style.notchWidthExpanded
    height: 190
    anchors.top: parent ? parent.top : undefined
    anchors.horizontalCenter: parent ? parent.horizontalCenter : undefined
    z: 99

    opacity: (isOpen && !waitReveal) ? 1.0 : 0.0
    visible: opacity > 0.01

    Behavior on opacity { NumberAnimation { duration: (root.isOpen && !root.waitReveal) ? 130 : 50; easing.type: Easing.OutQuad } }

    onIsOpenChanged: {
        if (isOpen) {
            forceActiveFocus();
            refresh();
        }
    }

    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape) {
            root.closeRequested();
            event.accepted = true;
        }
    }

    Process {
        id: audioProc
        command: ["python3", Quickshell.shellDir + "/scripts/desktop/manage_audio.py", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var data = JSON.parse(this.text);
                    root.sinks = Array.isArray(data.sinks) ? data.sinks : [];
                    root.sources = Array.isArray(data.sources) ? data.sources : [];
                } catch (e) {}
            }
        }
    }

    Process {
        id: audioActionProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var data = JSON.parse(this.text);
                    root.sinks = Array.isArray(data.sinks) ? data.sinks : [];
                    root.sources = Array.isArray(data.sources) ? data.sources : [];
                } catch (e) {}
            }
        }
    }

    function refresh() {
        if (!audioProc.running) audioProc.running = true;
    }

    function setSink(id) {
        audioActionProc.command = ["python3", Quickshell.shellDir + "/scripts/desktop/manage_audio.py", "set-sink", id.toString()];
        audioActionProc.running = true;
    }

    function setSource(id) {
        audioActionProc.command = ["python3", Quickshell.shellDir + "/scripts/desktop/manage_audio.py", "set-source", id.toString()];
        audioActionProc.running = true;
    }

    function getSinkIcon(name) {
        var lower = name.toLowerCase();
        if (lower.indexOf("airpod") !== -1) return "airpods";
        if (lower.indexOf("headphone") !== -1 || lower.indexOf("headset") !== -1) return "headphones";
        if (lower.indexOf("bluetooth") !== -1 || lower.indexOf("thunder") !== -1 || lower.indexOf("buds") !== -1) return "bluetooth";
        if (lower.indexOf("tv") !== -1 || lower.indexOf("hdmi") !== -1 || lower.indexOf("displayport") !== -1) return "display";
        return "volume_up";
    }

    component AudioColumnCard: Rectangle {
        id: colCard
        property string sectionTitle: ""
        property string headerIcon: "volume_up"
        property color headerColor: Style.accent
        property var devicesModel: []
        property bool isSink: true

        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: Style.radiusMedium
        color: Style.cardBg
        border.color: Style.cardBorder
        border.width: 1

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                M3Icon {
                    name: colCard.headerIcon
                    size: 12
                    color: colCard.headerColor
                }

                Text {
                    text: colCard.sectionTitle + " (" + colCard.devicesModel.length + ")"
                    font.family: Style.fontFamily
                    font.pixelSize: Style.fontSizeCaption
                    font.weight: Style.fontWeightBold
                    color: Style.textSecondary
                    Layout.fillWidth: true
                }
            }

            ListView {
                id: devList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                model: colCard.devicesModel

                add: Transition {
                    ParallelAnimation {
                        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 180; easing.type: Easing.OutQuad }
                        NumberAnimation { property: "scale"; from: 0.96; to: 1; duration: 180; easing.type: Easing.OutQuad }
                    }
                }
                displaced: Transition {
                    SpringAnimation { properties: "y"; spring: 5.0; damping: 0.45; epsilon: 0.25 }
                }

                delegate: Rectangle {
                    width: devList.width
                    height: 30
                    radius: Style.radiusTile
                    color: modelData.active ? Style.itemBgActive : (itemMA.containsMouse ? Style.surfaceElevated : Style.surfaceSubtle)
                    border.color: modelData.active ? Style.accent : (itemMA.containsMouse ? Style.borderStrong : Style.cardBorder)
                    border.width: 1
                    scale: itemMA.pressed ? 0.985 : 1.0

                    Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.35; epsilon: Style.springScaleEpsilon } }
                    Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                    Behavior on border.color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8; anchors.rightMargin: 8
                        spacing: 7

                        M3Icon {
                            name: colCard.isSink ? root.getSinkIcon(modelData.name) : "mic"
                            size: 13
                            color: modelData.active ? Style.accent : (itemMA.containsMouse ? Style.textBright : Style.textSecondary)
                        }

                        Text {
                            text: modelData.name
                            font.family: Style.fontFamily
                            font.pixelSize: Style.fontSizeSmall
                            font.weight: modelData.active ? Style.fontWeightSemibold : Style.fontWeightRegular
                            color: itemMA.containsMouse ? Style.textPrimary : Style.textBright
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                            Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                        }

                        M3Icon {
                            name: "done"
                            size: 14
                            color: Style.accent
                            opacity: modelData.active ? 1.0 : 0.0
                            scale: modelData.active ? 1.0 : 0.65
                            visible: opacity > 0.01
                            Behavior on opacity { NumberAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                            Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.32; epsilon: Style.springScaleEpsilon } }
                        }
                    }

                    MouseArea {
                        id: itemMA
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: colCard.isSink ? root.setSink(modelData.id) : root.setSource(modelData.id)
                    }
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.ArrowCursor
        onClicked: root.closeRequested()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Style.drawerMargin
        spacing: Style.drawerSpacing

        // Unified Drawer Header
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 26
            spacing: 8

            M3Icon {
                name: "volume_up"
                size: 16
                color: Style.accent
            }

            Text {
                text: "Audio Output & Input"
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeLarge
                font.weight: Style.fontWeightBold
                color: Style.textPrimary
                Layout.fillWidth: true
            }

            Rectangle {
                readonly property bool isRefreshing: audioProc.running || audioActionProc.running
                width: 24; height: 24; radius: 12
                color: rescanMA.containsMouse ? Style.cardBgHover : Style.cardBg
                border.color: isRefreshing ? Style.accent : Style.cardBorder
                border.width: 1
                scale: rescanMA.pressed ? 0.92 : (rescanMA.containsMouse ? 1.06 : 1.0)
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
                    id: rescanMA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: root.refresh()
                }
            }

            Rectangle {
                width: 24; height: 24; radius: 12
                color: closeMA.containsMouse ? Style.cardBgHover : Style.cardBg
                border.color: Style.cardBorder
                border.width: 1
                scale: closeMA.pressed ? 0.92 : (closeMA.containsMouse ? 1.06 : 1.0)
                Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.30; epsilon: Style.springScaleEpsilon } }
                Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                M3Icon {
                    anchors.centerIn: parent
                    name: "close"
                    size: 13
                    color: Style.textLight
                }
                MouseArea {
                    id: closeMA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: root.closeRequested()
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10

            AudioColumnCard {
                sectionTitle: "OUTPUT"
                headerIcon: "volume_up"
                headerColor: Style.accent
                devicesModel: root.sinks
                isSink: true
            }

            AudioColumnCard {
                sectionTitle: "INPUT"
                headerIcon: "mic"
                headerColor: Style.success
                devicesModel: root.sources
                isSink: false
            }
        }
    }
}
