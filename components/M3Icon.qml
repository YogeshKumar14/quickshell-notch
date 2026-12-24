/**
 * M3Icon.qml — macOS SF Symbols Vector Icon Renderer
 *
 * Maps icon names, SF Symbol identifiers, and legacy glyphs to local SVG assets:
 *   - Automatically resolves SVG assets relative to component directory
 *   - Applies dynamic ColorOverlay with animated color transitions
 *   - High-fidelity vector SVG rendering without box-filter mipmap blurring
 *   - Clean single-FBO ColorOverlay pipeline with dynamic color transitions
 *   - Native vector resolution for UI icons with auto-scaling for sizes > 48px
 */

import QtQuick
import Qt5Compat.GraphicalEffects
import "../theme"
import "../theme/Icons.js" as Icons

Item {
    id: root

    /** Icon name (e.g. "volume_up", "settings", "speaker.wave.3.fill") or Unicode glyph */
    property string name: ""
    /** Tint color applied via ColorOverlay */
    property color color: Style.textPrimary
    /** Square dimension in pixels */
    property int size: 24
    /** Whether internal color changes animate smoothly (disable when parent already animates color) */
    property bool animateColor: true
    /** Whether SVG rasterization runs asynchronously (disable for immediate OSD icon swaps) */
    property bool asynchronous: true

    implicitWidth: size
    implicitHeight: size

    /** Returns resolved SVG basename for a given input glyph/name */
    function getSvgName(inputName) {
        return Icons.resolve(inputName);
    }

    Image {
        id: img
        anchors.fill: parent
        source: name !== "" ? Qt.resolvedUrl("../assets/icons/" + getSvgName(name) + ".svg") : ""
        sourceSize: Qt.size(Math.max(24, Math.ceil(root.size * 2)), Math.max(24, Math.ceil(root.size * 2)))
        fillMode: Image.PreserveAspectFit
        asynchronous: root.asynchronous
        cache: true
        smooth: true
        mipmap: root.size > 48
        antialiasing: true
        visible: false
    }

    ColorOverlay {
        id: colorOverlay
        anchors.fill: img
        source: img
        color: root.color
        cached: false
        smooth: true
        antialiasing: true
        visible: name !== "" && img.status === Image.Ready

        Behavior on color {
            enabled: root.animateColor
            ColorAnimation { duration: 150; easing.type: Easing.OutQuad }
        }
    }
}
