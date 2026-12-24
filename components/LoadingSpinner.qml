/**
 * LoadingSpinner.qml — Modern Zero-Wobble Circular Activity Spinner
 *
 * Paints a crisp, mathematically centered circular track and tapered rounded arc
 * once to an FBO canvas, then rotates it smoothly on the GPU with zero optical wobble.
 */

import QtQuick
import "../theme"

Item {
    id: root

    property int size: 14
    property real strokeWidth: Math.max(1.6, size * 0.14)
    property color color: Style.accent
    property bool running: true
    property int duration: 800

    implicitWidth: size
    implicitHeight: size
    width: size
    height: size

    opacity: running ? 1.0 : 0.0
    Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }

    Canvas {
        id: arcCanvas
        anchors.fill: parent
        canvasSize: Qt.size(Math.max(1, Math.round(root.size * 2)), Math.max(1, Math.round(root.size * 2)))
        renderTarget: Canvas.FramebufferObject
        antialiasing: true
        transformOrigin: Item.Center

        onPaint: {
            var ctx = getContext("2d");
            var w = width;
            var h = height;
            if (w <= 0 || h <= 0) return;

            ctx.clearRect(0, 0, w, h);
            var cx = w * 0.5;
            var cy = h * 0.5;
            var sw = root.strokeWidth;
            var r = Math.max(1, Math.min(cx, cy) - sw * 0.75);
            var c = Qt.color(root.color);

            // Subtle full circular guide track
            ctx.beginPath();
            ctx.arc(cx, cy, r, 0, Math.PI * 2, false);
            ctx.lineWidth = sw;
            ctx.strokeStyle = Qt.rgba(c.r, c.g, c.b, 0.18).toString();
            ctx.stroke();

            // Tapered sweeping arc (12 smooth steps for comet-like tail fade, exact center!)
            var steps = 12;
            var sweep = Math.PI * 1.15;
            var startBase = -Math.PI * 0.5;
            ctx.lineCap = "round";
            ctx.lineWidth = sw;
            for (var i = 0; i < steps; i++) {
                var t0 = i / steps;
                var t1 = (i + 1) / steps;
                var a0 = startBase + t0 * sweep;
                var a1 = startBase + t1 * sweep + 0.03;
                var alpha = 0.12 + 0.88 * (t1 * t1);
                ctx.beginPath();
                ctx.arc(cx, cy, r, a0, a1, false);
                ctx.strokeStyle = Qt.rgba(c.r, c.g, c.b, alpha).toString();
                ctx.stroke();
            }
        }

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()

        Connections {
            target: root
            function onColorChanged() { arcCanvas.requestPaint(); }
            function onStrokeWidthChanged() { arcCanvas.requestPaint(); }
            function onSizeChanged() { arcCanvas.requestPaint(); }
        }

        RotationAnimation on rotation {
            running: root.running || root.opacity > 0.01
            from: 0
            to: 360
            loops: Animation.Infinite
            duration: root.duration
            onRunningChanged: if (!running) arcCanvas.rotation = 0
        }
    }
}
