/**
 * BottomAmbientGlow.qml — Full-Width Cyberpunk Dual-Neon Liquid Wave Visualizer
 *
 * Lives on WlrLayer.Bottom behind all windows with 100% click-through (empty mask).
 * Reuses TopNotch's existing live CAVA audio stream and 3-stop Aurora palette with:
 *   - 30 FPS Timer pacing (matches CAVA's native rate, zero 60Hz VSync wakeups)
 *   - 700ms silence hold timer (prevents abrupt fade-out/re-entry on quiet song dips)
 *   - Quantized uniform commits (zero redundant JS QVector4D allocations)
 *   - Complete unmap (0% CPU/GPU cost) when silent or disabled
 */

import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    required property bool glowEnabled
    required property int glowHeight
    required property real glowOpacity
    required property real glowSensitivity
    property bool glow60Fps: false
    /** Suppresses & fades out the waveform while locking/locked, then fades back in smoothly after unlock */
    property bool suppressed: false
    required property bool isAudioActive
    required property var visualizerBars
    required property real audioEnergy
    required property real beatLevel
    required property color colorDark
    required property color colorMid
    required property color colorBright

    anchors {
        bottom: true
        left: true
        right: true
    }

    implicitHeight: Math.max(60, Math.min(280, root.glowHeight))
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.exclusiveZone: 0
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}

    // Short silence hold stops quiet beats/bridges from snapping the wave in & out
    property bool _audioHold: root.isAudioActive
    onIsAudioActiveChanged: {
        if (root.isAudioActive) {
            silenceHoldTimer.stop();
            root._audioHold = true;
        } else {
            silenceHoldTimer.restart();
        }
    }
    Timer {
        id: silenceHoldTimer
        interval: 700
        repeat: false
        onTriggered: if (!root.isAudioActive) root._audioHold = false
    }

    // Hold suppression briefly after unlock so desktop compositing settles before fading waveform back in
    property bool _lockHold: root.suppressed
    property bool _postUnlockFade: false
    onSuppressedChanged: {
        if (root.suppressed) {
            unlockRevealDelayTimer.stop();
            root._postUnlockFade = false;
            root._lockHold = true;
        } else {
            unlockRevealDelayTimer.restart();
        }
    }
    Timer {
        id: unlockRevealDelayTimer
        interval: 180
        repeat: false
        onTriggered: {
            if (!root.suppressed) {
                root._postUnlockFade = root.glowEnabled && root._audioHold;
                root._lockHold = false;
            }
        }
    }

    // Fade via explicit NumberAnimation (100% deterministic even across PanelWindow unmap/remap!)
    readonly property bool shouldShow: root.glowEnabled && root._audioHold && !root._lockHold
    property real fade: 0.0
    NumberAnimation {
        id: fadeAnim
        target: root
        property: "fade"
        easing.type: Easing.OutQuad
    }
    function _syncFade() {
        fadeAnim.stop();
        var isPostUnlock = root.shouldShow && root._postUnlockFade;
        root._postUnlockFade = false;
        fadeAnim.to = root.shouldShow ? 1.0 : 0.0;
        fadeAnim.duration = root._lockHold ? 180 : (root.shouldShow ? (isPostUnlock ? 380 : 260) : 650);
        fadeAnim.start();
    }
    Component.onCompleted: if (root.shouldShow) root._syncFade()
    onShouldShowChanged: root._syncFade()

    // Map surface immediately when shouldShow turns true so the fade-in animation always ticks!
    // Unmaps completely once fade settles <= 0.005 (0% GPU/CPU when silent or locked).
    visible: root.glowEnabled && (root.shouldShow || root.fade > 0.005)

    // Plain-JS accumulator for 8 smoothly-interpolated mirrored bands (zero GC churn)
    property var _state: ({
        phase: 0.0,
        lastMs: 0,
        b: [0, 0, 0, 0, 0, 0, 0, 0],
        lastB: [-1, -1, -1, -1, -1, -1, -1, -1]
    })
    property real glowPhase: 0.0
    property vector4d bands0: Qt.vector4d(0, 0, 0, 0)
    property vector4d bands1: Qt.vector4d(0, 0, 0, 0)

    // Adaptive pacing: 30 FPS (33ms, matches CAVA) by default or silky 60 FPS (16ms) when toggled on
    Timer {
        id: glowTimer
        interval: root.glow60Fps ? 16 : 33
        repeat: true
        running: root.visible
        onRunningChanged: if (running) root._state.lastMs = Date.now()
        onTriggered: {
            var now = Date.now();
            var st = root._state;
            var dt = st.lastMs > 0 ? Math.min(0.08, Math.max(0.01, (now - st.lastMs) * 0.001)) : 0.033;
            st.lastMs = now;
            var dt60 = dt * 60.0;
            var b = st.b;
            var lb = st.lastB;
            var bars = root.isAudioActive ? root.visualizerBars : null;
            var gain = Math.max(0.2, root.glowSensitivity);
            var n = (bars && bars.length > 0) ? bars.length : 0;

            var attack = 1.0 - Math.pow(0.62, dt60);
            var release = 1.0 - Math.pow(0.90, dt60);

            var dirty0 = false;
            var dirty1 = false;
            for (var k = 0; k < 8; k++) {
                var target = 0.0;
                if (n > 0) {
                    var s0 = Math.floor((k * n) / 8);
                    var s1 = Math.max(s0 + 1, Math.floor(((k + 1) * n) / 8));
                    var sum = 0.0;
                    var cnt = 0;
                    for (var i = s0; i < s1 && i < n; i++) {
                        var v = Number(bars[i]) * 0.01;
                        if (!isNaN(v)) { sum += v; cnt++; }
                    }
                    if (cnt > 0) {
                        target = Math.min(1.0, (sum / cnt) * 1.25 * gain);
                    }
                }
                var prev = b[k];
                var next = prev + (target - prev) * (target > prev ? attack : release);
                next = (next < 0.004 && target === 0.0) ? 0.0 : next;
                b[k] = next;
                if (Math.abs(next - lb[k]) >= 0.004) {
                    if (k < 4) dirty0 = true;
                    else dirty1 = true;
                }
            }

            // Smooth phase wrapping cleanly at exact 1.0 (shader uses integer multipliers = ZERO snap!)
            var speed = 0.22 + root.audioEnergy * 0.30 + root.beatLevel * 0.26;
            st.phase = (st.phase + dt * speed) % 1.0;
            root.glowPhase = st.phase;

            if (dirty0) {
                lb[0] = b[0]; lb[1] = b[1]; lb[2] = b[2]; lb[3] = b[3];
                root.bands0 = Qt.vector4d(b[0], b[1], b[2], b[3]);
            }
            if (dirty1) {
                lb[4] = b[4]; lb[5] = b[5]; lb[6] = b[6]; lb[7] = b[7];
                root.bands1 = Qt.vector4d(b[4], b[5], b[6], b[7]);
            }
        }
    }

    ShaderEffect {
        id: glowShader
        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("../shaders/bottom_ambient_glow.frag.qsb")
        blending: true
        opacity: root.fade

        property real u_time: root.glowPhase
        property real u_energy: root.audioEnergy
        property real u_beat: root.beatLevel
        property real u_opacity: root.glowOpacity
        property color u_colorDark: root.colorDark
        property color u_colorMid: root.colorMid
        property color u_colorBright: root.colorBright
        property vector4d u_bands0: root.bands0
        property vector4d u_bands1: root.bands1
    }
}
