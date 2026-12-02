/**
 * HardwareStats.qml — System Resource Monitoring Dashboard for QuickShell Notch
 *
 * Renders PAGE 3 of the expanded notch:
 *   - CPU Usage percentage with history sparkline canvas
 *   - RAM Memory utilization percentage with history sparkline canvas
 *   - Network I/O throughput rate with auto-scaling unit formatting (B/s, KB/s, MB/s)
 *   - Disk Storage percentage with custom 2D radial arc canvas gauge
 */

import QtQuick
import QtQuick.Layouts
import "../theme"

Item {
    id: root

    /** Current CPU utilization percentage (0..100) */
    property int cpuUsage: 0
    /** Array of recent CPU usage history values for sparkline */
    property var cpuHistory: []

    /** Current RAM memory utilization percentage (0..100) */
    property int ramUsage: 0
    /** Array of recent RAM usage history values for sparkline */
    property var ramHistory: []

    /** Network receive throughput in bytes/second */
    property real netRxSpeed: 0
    /** Network transmit throughput in bytes/second */
    property real netTxSpeed: 0
    /** Array of recent network activity history values for sparkline */
    property var netHistory: []

    /** Current Root disk partition usage percentage (0..100) */
    property int diskUsage: 0

    /** True if this tab is currently visible, used to guard Canvas repaints */
    property bool isActiveTab: true

    /** Expose content height to parent for dynamic notch height sizing */
    readonly property int statsContentHeight: statsRow.implicitHeight

    /** Formats raw byte rates into human-readable network speed strings */
    function formatBytes(bytes) {
        if (bytes < 1024) return bytes + "B/s";
        if (bytes < 1024 * 1024) return (bytes / 1024).toFixed(0) + "K/s";
        return (bytes / (1024 * 1024)).toFixed(1) + "M/s";
    }

    component StatSparkCard: Rectangle {
        id: cardRoot
        property string iconName: "memory"
        property string titleText: ""
        property string valueText: ""
        property color cardAccent: Style.accent
        property var histData: []
        property int valNum: 0
        property bool useThresholds: false

        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.topMargin: 5
        Layout.bottomMargin: 5
        radius: Style.radiusLarge
        color: Style.cardBg
        border.color: Style.cardBorder
        border.width: 1

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 3

            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                M3Icon { name: cardRoot.iconName; color: cardRoot.cardAccent; size: 13 }
                Text { text: cardRoot.titleText; font.family: Style.fontFamily; font.pixelSize: 10; font.weight: Style.fontWeightBold; color: Style.textPrimary }
                Item { Layout.fillWidth: true }
                Text { text: cardRoot.valueText; font.family: Style.fontFamilyMono; font.pixelSize: 11; font.weight: Style.fontWeightBold; color: cardRoot.cardAccent }
            }

            SparklineCanvas {
                Layout.fillWidth: true
                Layout.fillHeight: true
                active: root.isActiveTab
                hist: cardRoot.histData
                currentVal: cardRoot.valNum
                thresholdColors: cardRoot.useThresholds
            }
        }
    }

    RowLayout {
        id: statsRow
        anchors.fill: parent
        anchors.leftMargin: 3
        anchors.rightMargin: 3
        spacing: 8

        StatSparkCard {
            iconName: "memory"
            titleText: "CPU"
            valueText: root.cpuUsage + "%"
            cardAccent: Style.accent
            histData: root.cpuHistory
            valNum: root.cpuUsage
            useThresholds: true
        }

        StatSparkCard {
            iconName: "memory"
            titleText: "RAM"
            valueText: root.ramUsage + "%"
            cardAccent: Style.purple
            histData: root.ramHistory
            valNum: root.ramUsage
            useThresholds: true
        }

        StatSparkCard {
            iconName: "wifi"
            titleText: "NET"
            valueText: "⇣" + root.formatBytes(root.netRxSpeed)
            cardAccent: Style.success
            histData: root.netHistory
            valNum: 0
            useThresholds: false
        }

        // Disk Storage Radial Gauge
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: 5
            Layout.bottomMargin: 5
            radius: Style.radiusLarge
            color: Style.cardBg
            border.color: Style.cardBorder
            border.width: 1

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 3

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    M3Icon { name: "hard_drive"; color: Style.warning; size: 13 }
                    Text { text: "DISK"; font.family: Style.fontFamily; font.pixelSize: 10; font.weight: Style.fontWeightBold; color: Style.textPrimary }
                    Item { Layout.fillWidth: true }
                    Text { text: root.diskUsage + "%"; font.family: Style.fontFamilyMono; font.pixelSize: 11; font.weight: Style.fontWeightBold; color: Style.warning }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Canvas {
                        id: diskRadial
                        anchors.fill: parent
                        property real val: root.diskUsage
                        onValChanged: if (visible && root.isActiveTab) requestPaint()
                        onVisibleChanged: if (visible && root.isActiveTab) requestPaint()

                        onPaint: {
                            var ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            var cx = width / 2;
                            var cy = height / 2;
                            var r = Math.min(width, height) / 2 - 3;

                            // Background track
                            ctx.beginPath();
                            ctx.arc(cx, cy, r, 0, 2 * Math.PI);
                            ctx.lineWidth = 4;
                            ctx.strokeStyle = Style.cardBorder;
                            ctx.stroke();

                            // Accent progress
                            ctx.beginPath();
                            var endAngle = (root.diskUsage / 100.0) * 2 * Math.PI;
                            ctx.arc(cx, cy, r, -Math.PI/2, -Math.PI/2 + endAngle);
                            ctx.strokeStyle = Style.warning;
                            ctx.lineWidth = 4;
                            ctx.lineCap = "round";
                            ctx.stroke();
                        }
                    }
                }
            }
        }
    }
}
