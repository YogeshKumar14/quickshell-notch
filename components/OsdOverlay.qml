/**
 * OsdOverlay.qml — Volume & Brightness On-Screen Display Overlay for QuickShell Notch
 *
 * Renders the compact OSD popup when triggered via IPC (osd:vol:<0-150> or osd:bri:<0-100>):
 *   - Separate volume & rotating macOS SF Symbol icon (±45° spring impulse on brightness only)
 *   - Dynamic smooth progress fill bar with animated value interpolation
 *   - Crisp SF typography percentage readout
 */

import QtQuick
import QtQuick.Layouts
import "../theme"

Item {
    id: root

    /** Whether OSD popup is currently visible */
    property bool isOsdActive: false
    /** Active OSD kind ("volume" or "brightness") */
    property string osdType: ""
    /** Icon name */
    property string osdIcon: "volume_up"
    /** Target OSD percentage value (0..150 for volume, 0..100 for brightness) */
    property int osdValue: 50
    /** Spring-interpolated percentage value for smooth bar animations */
    property real animatedOsdValue: root.osdValue
    /** Dynamic accent/warning tint color */
    property color osdColor: Style.accent
    /** Spring-driven icon rotation angle in degrees (brightness only) */
    property real osdIconRotation: 0

    /** True only when the current icon name represents a brightness symbol */
    readonly property bool _hasBrightnessIcon: root.osdIcon === "brightness_low"
        || root.osdIcon === "brightness_high"
        || root.osdIcon === "light_mode"
        || root.osdIcon === "sun.max.fill"
        || root.osdIcon === "sun.min.fill"

    /** True only when rendering a brightness OSD (isolates sun rotation from speaker icon) */
    readonly property bool isBrightnessOsd: root.osdType !== ""
        ? (root.osdType === "bri" || root.osdType === "brightness")
        : root._hasBrightnessIcon

    /** Active brightness SpringAnimation instance (recreated per brightness session to clear residual velocity) */
    property var _brightnessSpinAnim: null

    function _destroyBrightnessSpin() {
        if (root._brightnessSpinAnim) {
            root._brightnessSpinAnim.stop();
            root._brightnessSpinAnim.destroy();
            root._brightnessSpinAnim = null;
        }
    }

    function _syncBrightnessRotation() {
        if (!root.isBrightnessOsd) {
            _destroyBrightnessSpin();
            brightnessIconItem.rotation = 0;
            return;
        }
        var needsSpin = (root._brightnessSpinAnim && root._brightnessSpinAnim.running)
            || Math.abs(brightnessIconItem.rotation - root.osdIconRotation) > 0.25;
        if (needsSpin) {
            if (!root._brightnessSpinAnim) {
                root._brightnessSpinAnim = brightnessSpinComponent.createObject(osdIconContainer);
            }
            if (root._brightnessSpinAnim) {
                root._brightnessSpinAnim.to = root.osdIconRotation;
                root._brightnessSpinAnim.restart();
            }
        } else {
            _destroyBrightnessSpin();
            brightnessIconItem.rotation = root.osdIconRotation;
        }
    }

    onIsBrightnessOsdChanged: _syncBrightnessRotation()
    onOsdIconRotationChanged: _syncBrightnessRotation()
    onVisibleChanged: {
        if (!visible && !root.isOsdActive) {
            _destroyBrightnessSpin();
            brightnessIconItem.rotation = root.isBrightnessOsd ? root.osdIconRotation : 0;
        }
    }
    Component.onCompleted: _syncBrightnessRotation()
    Component.onDestruction: _destroyBrightnessSpin()

    anchors.fill: parent
    z: 10
    opacity: root.isOsdActive ? 1.0 : 0.0
    scale: root.isOsdActive ? 1.0 : 0.92
    visible: opacity > 0.01

    Behavior on opacity {
        NumberAnimation { duration: 180; easing.type: Easing.OutQuad }
    }
    Behavior on scale {
        NumberAnimation { duration: Style.animSlow; easing.type: Easing.OutQuad }
    }

    RowLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 20
        anchors.rightMargin: 20
        spacing: 12

        Item {
            id: osdIconContainer
            implicitWidth: 20
            implicitHeight: 20
            Layout.alignment: Qt.AlignVCenter

            M3Icon {
                id: volumeIconItem
                anchors.fill: parent
                name: (!root.isBrightnessOsd && !root._hasBrightnessIcon) ? root.osdIcon : "volume_up"
                size: 20
                color: root.osdColor
                animateColor: false
                asynchronous: false
                visible: !root.isBrightnessOsd
                rotation: 0
            }

            M3Icon {
                id: brightnessIconItem
                anchors.fill: parent
                name: (root.isBrightnessOsd && root._hasBrightnessIcon) ? root.osdIcon : "brightness_high"
                size: 20
                color: root.osdColor
                animateColor: false
                asynchronous: false
                visible: root.isBrightnessOsd
                rotation: 0
            }

            Component {
                id: brightnessSpinComponent
                SpringAnimation {
                    target: brightnessIconItem
                    property: "rotation"
                    spring: Style.springExpandTension
                    damping: Style.springExpandDamping
                    epsilon: 0.25
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 6
            radius: 3
            color: Style.surfaceTrack
            Layout.alignment: Qt.AlignVCenter
            clip: true

            Rectangle {
                height: parent.height
                width: Math.max(0, Math.min(parent.width, parent.width * (root.animatedOsdValue / 100.0)))
                radius: 3
                color: (!root.isBrightnessOsd && root.animatedOsdValue > 100) ? Style.warning : root.osdColor
            }
        }

        Text {
            text: Math.round(root.animatedOsdValue) + "%"
            font.family: Style.fontFamily
            font.pixelSize: 12
            font.weight: Font.Bold
            color: Style.textPrimary
            Layout.alignment: Qt.AlignVCenter
            Layout.minimumWidth: 32
        }
    }
}
