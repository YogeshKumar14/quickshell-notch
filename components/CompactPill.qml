/**
 * CompactPill.qml — Collapsed Notch Pill Subsystem for QuickShell Notch
 *
 * Renders the compact state of the notch, managing 3 distinct dynamic modes:
 *   1. Default Clock Display + Notification Count Badge
 *   2. Realtime Workspace Overlay with spring-animated stretch/bounce indicator
 *   3. CAVA Audio Visualizer Overlay (Bars, Wave, Pulsar) with track title ticker
 */

import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import "../theme"

Item {
    id: root

    /** Formatted clock time string */
    property string timeStr: ""
    /** Clock typography size */
    property int clockFontSize: 14
    /** Unread notification badge count */
    property int notifCount: 0

    /** Realtime container dimensions from notch pill for spring bounce synchronization */
    property real containerWidth: width
    property real containerHeight: height
    property real targetWidth: width
    property real targetHeight: height
    property bool isExpanded: false

    /** Active Hyprland workspace ID (1..10) */
    property int activeWorkspace: 1
    /** Array of occupied workspace IDs */
    property var occupiedWorkspaces: [1]
    /** Workspace indicator animation mode ("stretch" or "smooth") */
    property string wsAnimType: "stretch"
    /** Whether workspace indicator is currently active/visible */
    property bool isWorkspaceActive: false
    /** Left coordinate for stretch handle */
    property real handleLeft: 0
    /** Right coordinate for stretch handle */
    property real handleRight: 16
    /** Position for smooth single-handle mode */
    property real singleHandleX: 0

    /** Whether audio visualizer overlay is active */
    property bool showVisualizer: false
    /** Visualizer rendering style ("bars", "wave", "pulsar") */
    property string visualizerStyle: "bars"
    /** Configured visualizer bar count */
    property int visualizerBarCount: 12
    /** Visualizer peak bar height in pixels */
    property int visualizerHeight: 16
    /** Wave canvas line stroke width */
    property int visualizerWaveWidth: 2
    /** Pulsar aura scaling multiplier */
    property real visualizerPulsarScale: 1.2
    /** Current audio frame amplitude array */
    property var visualizerFrame: []
    /** Current MPRIS playing track title */
    property string trackTitle: ""
    /** Current MPRIS playing track album art URL */
    property string trackArtUrl: ""
    /** True if OSD overlay is taking priority */
    property bool isOsdActive: false
    /** Whether visualizer was active prior to expansion / during collapse handoff */
    property bool wasVisualizerActive: false

    /** Exact unclipped text width of track title (computed via TextMetrics to avoid binding loops) */
    readonly property real trackTitleWidth: Math.max(titleMetrics.advanceWidth, titleMetrics.boundingRect.width)

    /** Symmetric spacing constants for the compact visualizer pill */
    readonly property int visLeftMargin: Math.round((Style.notchHeightCompact - 18) / 2)
    readonly property int visRightMargin: 12
    readonly property int visNoTitleRightMargin: 10
    readonly property int visGap: 12
    readonly property bool hasTrackTitle: root.trackTitle.trim().length > 0
    readonly property real clampedTitleWidth: root.hasTrackTitle ? Math.min(160, Math.ceil(root.trackTitleWidth) + 2) : 0
    readonly property real activeVisualizerWidth: {
        if (root.visualizerStyle === "wave") return waveCanvas.implicitWidth;
        if (root.visualizerStyle === "pulsar") return 90;
        return barContainer.implicitWidth;
    }
    /** Exact intrinsic pill width matching the rendered Row (zero clipping, zero dead air) */
    readonly property real idealVisualizerWidth: Math.ceil(
        root.visLeftMargin
        + 18
        + root.visGap
        + root.activeVisualizerWidth
        + (root.hasTrackTitle ? (root.visGap + root.clampedTitleWidth + root.visRightMargin) : root.visNoTitleRightMargin)
    )

    TextMetrics {
        id: titleMetrics
        font.family: Style.fontFamily
        font.pixelSize: Style.fontSizeSmall
        font.weight: Font.Bold
        text: root.trackTitle
    }

    // Realtime deviation factors driven by SpringAnimation on notchBox
    readonly property real hDelta: root.targetHeight > 0
        ? (root.containerHeight - root.targetHeight) / root.targetHeight
        : 0
    readonly property real wDelta: root.targetWidth > 0
        ? (root.containerWidth - root.targetWidth) / root.targetWidth
        : 0

    // Bound deviation inputs so macro-transitions glide smoothly into spring bounds
    readonly property real clampedH: Math.max(-0.25, Math.min(0.35, root.hDelta))
    readonly property real clampedW: Math.max(-0.45, Math.min(0.35, root.wDelta))

    // Realtime spring bounce scale synchronized with notch pill physical motion
    readonly property real pillSpringScale: {
        if (root.isExpanded) {
            // Smoothly follow outward expansion with the notch body
            var expDeltaW = (root.containerWidth - root.targetWidth) / Math.max(1, root.targetWidth);
            var expDeltaH = (root.containerHeight - root.targetHeight) / Math.max(1, root.targetHeight);
            var expProgress = (Math.max(0.0, expDeltaW) * 0.40) + (Math.max(0.0, expDeltaH) * 0.60);
            return 1.0 + Math.min(0.18, expProgress * 0.12);
        }

        // Dynamic spring scale:
        // Vertical compression squashes down on impact, rebounds past 1.0, and settles to 1.0.
        // Horizontal breathing flexes with width settling.
        var scaleVal = 1.0 + (root.clampedH * 0.45) + (root.clampedW * 0.35);
        return Math.max(0.80, Math.min(1.18, scaleVal));
    }

    // Vertical center follow-through clamped to physical notch bounds
    readonly property real bounceCenterY: {
        if (root.isExpanded) return 0;
        var diff = (root.containerHeight - root.targetHeight) * 0.5;
        return Math.max(-3.0, Math.min(3.0, diff));
    }

    /** Emitted when user clicks compact pill to expand notch */
    signal expandRequested()
    /** Emitted when user clicks a specific workspace dot */
    signal workspaceSwitchRequested(int wsNum)

    // 1. COMPACT CLOCK DISPLAY
    Item {
        id: clockDisplay
        anchors.fill: parent
        opacity: (!root.isWorkspaceActive && !root.showVisualizer && !root.isOsdActive) ? 1.0 : 0.0
        visible: opacity > 0.01

        Behavior on opacity {
            NumberAnimation {
                duration: (root.isOsdActive || root.isWorkspaceActive || root.isExpanded) ? 60 : 140
                easing.type: Easing.OutQuad
            }
        }

        RowLayout {
            id: clockRow
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: root.bounceCenterY
            spacing: 6

            transformOrigin: Item.Center
            scale: root.pillSpringScale

            Text {
                text: root.timeStr
                font.family: Style.fontFamily
                font.pixelSize: root.clockFontSize
                font.weight: Font.Bold
                font.letterSpacing: 0.8
                style: Text.Raised
                styleColor: Style.background
                color: Style.textPrimary
                smooth: true
            }

            Rectangle {
                width: 14; height: 14; radius: 7
                color: Style.accent
                visible: scale > 0.01
                smooth: true
                antialiasing: true

                scale: root.notifCount > 0 ? 1.0 : 0.0
                Behavior on scale {
                    SpringAnimation { spring: 5.5; damping: 0.3 }
                }

                Text {
                    anchors.centerIn: parent
                    text: root.notifCount > 9 ? "9+" : root.notifCount.toString()
                    font.family: Style.fontFamily
                    font.pixelSize: 8
                    font.weight: Font.Bold
                    color: Style.background
                }
            }
        }
    }

    // 2. REALTIME WORKSPACE OVERLAY
    Item {
        anchors.fill: parent
        opacity: (root.isWorkspaceActive && !root.isOsdActive) ? 1.0 : 0.0
        visible: opacity > 0.01

        Behavior on opacity {
            NumberAnimation {
                duration: (root.isOsdActive || root.isExpanded) ? 60 : 140
                easing.type: Easing.OutQuad
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.expandRequested()
        }

        Item {
            id: workspaceRow
            anchors.centerIn: parent
            anchors.verticalCenterOffset: root.bounceCenterY
            width: 218
            height: 14

            transformOrigin: Item.Center
            scale: root.pillSpringScale

            Row {
                anchors.centerIn: parent
                spacing: 16

                Repeater {
                    model: 10

                    Item {
                        width: 6; height: 6

                        property int wsNum: index + 1
                        property bool isOccupied: root.occupiedWorkspaces.indexOf(wsNum) !== -1

                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width; height: parent.height; radius: 3
                            color: isOccupied ? Style.textPrimary : Style.controlBorder

                            Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutQuad } }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (wsNum === root.activeWorkspace) {
                                    root.expandRequested();
                                } else {
                                    root.workspaceSwitchRequested(wsNum);
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                x: root.wsAnimType === "stretch" ? Math.min(root.handleLeft, root.handleRight) : root.singleHandleX
                width: root.wsAnimType === "stretch" ? Math.max(16, Math.abs(root.handleRight - root.handleLeft)) : 16
                height: 7
                radius: 4
                color: Style.accent
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    // 3. REALTIME CAVA MUSIC VISUALIZER OVERLAY
    Item {
        anchors.fill: parent
        opacity: (root.showVisualizer && !root.isOsdActive && !root.isWorkspaceActive) ? 1.0 : 0.0
        visible: opacity > 0.01

        Behavior on opacity {
            NumberAnimation {
                duration: (root.isOsdActive || root.isWorkspaceActive || root.isExpanded) ? 60 : 140
                easing.type: Easing.OutQuad
            }
        }

        Row {
            id: visRow
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: root.bounceCenterY
            // Exact 6px left symmetry / 12px right padding when fitted; cleanly centered at min compactWidth
            x: Math.max(root.visLeftMargin, Math.round((parent.width - width) * 0.5) - (root.hasTrackTitle ? Math.round((root.visRightMargin - root.visLeftMargin) * 0.5) : 0))
            height: Style.notchHeightCompact
            spacing: root.visGap

            transformOrigin: Item.Center
            scale: root.pillSpringScale

            // Mini Squircle Album Art Thumbnail (18x18px) with OpacityMask
            Item {
                id: compactArtBox
                width: 18
                height: 18
                anchors.verticalCenter: parent.verticalCenter

                readonly property real albumRadius: Math.max(4, Math.round(width * ((Style.bottomRadius > 0 ? Style.bottomRadius : Style.radiusLarge) / 78.0)))

                // 1. Source Image (native layer texture avoids Qt5Compat & preserves AspectCrop)
                Image {
                    id: compactArtImg
                    anchors.fill: parent
                    source: root.trackArtUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: false
                    layer.enabled: source.toString() !== "" && status === Image.Ready
                    sourceSize.width: 64
                    sourceSize.height: 64
                    smooth: true
                    mipmap: true
                    antialiasing: true
                }

                // 2. Fallback Placeholder Icon
                Rectangle {
                    id: compactArtFallback
                    anchors.fill: parent
                    radius: compactArtBox.albumRadius
                    color: Style.cardBgHover
                    border.color: Style.surfaceTrack
                    border.width: 0.5
                    visible: compactArtImg.source.toString() === "" || compactArtImg.status !== Image.Ready
                    smooth: true
                    antialiasing: true

                    Behavior on radius { NumberAnimation { duration: 180; easing.type: Easing.OutQuad } }

                    M3Icon {
                        anchors.centerIn: parent
                        name: "music_note"
                        size: 11
                        color: Style.accent
                    }
                }

                // 3. SDF Rounded-Rect Masked Squircle Artwork (replaces Qt5Compat OpacityMask)
                ShaderEffect {
                    anchors.fill: parent
                    fragmentShader: Qt.resolvedUrl("../shaders/rounded_mask.frag.qsb")
                    blending: true
                    visible: compactArtImg.source.toString() !== "" && compactArtImg.status === Image.Ready
                    property variant source: compactArtImg
                    property real u_width: width
                    property real u_height: height
                    property real u_radius: compactArtBox.albumRadius
                    Behavior on u_radius { NumberAnimation { duration: 180; easing.type: Easing.OutQuad } }
                }

                // 5. Crisp Structural Border Overlay
                Rectangle {
                    anchors.fill: parent
                    radius: compactArtBox.albumRadius
                    color: "transparent"
                    border.color: Qt.rgba(255, 255, 255, 0.15)
                    border.width: 0.5
                    smooth: true
                    antialiasing: true

                    Behavior on radius { NumberAnimation { duration: 180; easing.type: Easing.OutQuad } }
                }
            }

            // Style 1: BARS (30 Hz direct organic inertia — zero 60 FPS SpringAnimation engine overhead!)
            Item {
                id: barContainer
                anchors.verticalCenter: parent.verticalCenter
                visible: root.visualizerStyle === "bars"

                property int barCount: Math.max(8, root.visualizerBarCount)
                property real barSpacing: barCount > 16 ? 1.5 : (barCount > 12 ? 2.0 : 2.5)
                property real barW: barCount > 16 ? 2.5 : (barCount > 12 ? 3.0 : 3.5)
                property var _smoothed: []

                implicitWidth: Math.round(barCount * barW + (barCount - 1) * barSpacing)
                implicitHeight: root.visualizerHeight
                width: implicitWidth
                height: implicitHeight

                function _applyFrame(frame) {
                    if (!root.showVisualizer || root.visualizerStyle !== "bars") return;
                    var n = barContainer.barCount;
                    var maxH = root.visualizerHeight;
                    var minH = Math.max(2.5, maxH * 0.12);
                    var sm = barContainer._smoothed;
                    if (!sm || sm.length !== n) {
                        sm = [];
                        for (var k = 0; k < n; k++) sm.push(minH);
                        barContainer._smoothed = sm;
                    }
                    var denom = Math.max(1, n - 1);
                    for (var i = 0; i < n; i++) {
                        var raw = (frame && i < frame.length) ? Number(frame[i]) : 0;
                        var clean = (isNaN(raw) || raw < 6) ? 0 : raw;
                        var target = Math.max(minH, Math.min(maxH, minH + (clean / 100.0) * (maxH - minH)));
                        // Bass has heavier inertia; treble snaps faster (matches original SpringAnimation curve)
                        var frac = i / denom;
                        var alpha = target > sm[i] ? (0.48 + frac * 0.22) : (0.28 + frac * 0.16);
                        var next = sm[i] + (target - sm[i]) * alpha;
                        if (Math.abs(next - target) < 0.2) next = target;
                        sm[i] = next;
                        var item = barRepeater.itemAt(i);
                        if (item) item.height = Math.round(next * 2) * 0.5;
                    }
                }

                Connections {
                    target: root
                    function onVisualizerFrameChanged() { barContainer._applyFrame(root.visualizerFrame); }
                    function onShowVisualizerChanged() { if (root.showVisualizer) barContainer._applyFrame(root.visualizerFrame); }
                }

                Repeater {
                    id: barRepeater
                    model: barContainer.barCount

                    Rectangle {
                        width: barContainer.barW
                        x: Math.round(index * (barContainer.barW + barContainer.barSpacing))
                        anchors.bottom: parent.bottom
                        height: Math.max(2.5, root.visualizerHeight * 0.12)
                        radius: width / 2
                        color: Style.accent
                        smooth: true
                        antialiasing: true
                    }
                }
            }

            // Style 2: WAVE (Smooth Frequency Sine Soundwave)
            Canvas {
                id: waveCanvas
                implicitWidth: Math.max(70, Math.min(120, root.visualizerBarCount * 6))
                implicitHeight: root.visualizerHeight
                width: implicitWidth
                height: implicitHeight
                anchors.verticalCenter: parent.verticalCenter
                visible: root.visualizerStyle === "wave"

                onPaint: {
                    var ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    ctx.strokeStyle = Style.accent;
                    ctx.lineWidth = Math.max(1.5, root.visualizerWaveWidth);
                    ctx.lineCap = "round";
                    ctx.lineJoin = "round";
                    ctx.beginPath();

                    var count = (root.visualizerFrame && root.visualizerFrame.length > 0) ? root.visualizerFrame.length : 12;
                    var step = width / Math.max(1, count - 1);
                    var midY = height / 2;
                    for (var i = 0; i < count; i++) {
                        var x = i * step;
                        var val = (root.visualizerFrame && i < root.visualizerFrame.length) ? root.visualizerFrame[i] : 0;
                        var cleanVal = val < 6 ? 0 : val;
                        var amp = (cleanVal / 100.0) * (height / 2 - 1);
                        var y = midY + (i % 2 === 0 ? -amp : amp);
                        if (i === 0) ctx.moveTo(x, y);
                        else ctx.lineTo(x, y);
                    }
                    ctx.stroke();
                }

                Connections {
                    target: root
                    function onVisualizerFrameChanged() {
                        if (root.showVisualizer && root.visualizerStyle === "wave") {
                            waveCanvas.requestPaint();
                        }
                    }
                }
            }

            // Style 3: PULSAR (Dynamic Core Pill + Concentric Aura Rings)
            Item {
                id: pulsarContainer
                implicitWidth: 90
                implicitHeight: Style.notchHeightCompact
                width: implicitWidth
                height: implicitHeight
                anchors.verticalCenter: parent.verticalCenter
                visible: root.visualizerStyle === "pulsar"

                function calcAvgAmp() {
                    if (!root.visualizerFrame || root.visualizerFrame.length === 0) return 0;
                    var sum = 0;
                    for (var i = 0; i < root.visualizerFrame.length; i++) sum += root.visualizerFrame[i];
                    return Math.min(1.0, ((sum / root.visualizerFrame.length) / 100.0) * root.visualizerPulsarScale);
                }

                // Outer Concentric Glow Ring 2
                Rectangle {
                    anchors.centerIn: parent
                    width: Math.max(20, 78 * parent.calcAvgAmp())
                    height: Math.max(6, (root.visualizerHeight + 4) * parent.calcAvgAmp())
                    radius: height / 2
                    color: "transparent"
                    border.color: Style.accent
                    border.width: 1
                    opacity: 0.35 * parent.calcAvgAmp()
                }

                // Outer Concentric Glow Ring 1
                Rectangle {
                    anchors.centerIn: parent
                    width: Math.max(16, 60 * parent.calcAvgAmp())
                    height: Math.max(5, (root.visualizerHeight + 2) * parent.calcAvgAmp())
                    radius: height / 2
                    color: "transparent"
                    border.color: Style.accent
                    border.width: 1.5
                    opacity: 0.6 * parent.calcAvgAmp()
                }

                // Inner Solid Glowing Core Pill
                Rectangle {
                    anchors.centerIn: parent
                    width: Math.max(14, 46 * parent.calcAvgAmp())
                    height: Math.max(4, root.visualizerHeight * parent.calcAvgAmp())
                    radius: height / 2
                    color: Style.accent
                }
            }

            Text {
                id: trackTitleText
                text: root.trackTitle
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeSmall
                font.weight: Font.Bold
                color: Style.textPrimary
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
                width: root.clampedTitleWidth
                height: Style.notchHeightCompact
                visible: root.hasTrackTitle
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
}
