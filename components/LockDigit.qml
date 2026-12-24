/**
 * LockDigit.qml — Juicy Bouncy Fat Stacked Clock Pair (HH or MM)
 *
 * Uses bundled Fredoka variable font (rounded plump display) with:
 *   - Liquid vertical squish-and-roll transition whenever the text updates
 *   - Subtle audio-reactive breathing glow & scale pulse when music plays
 *   - Soft chromatic halo backing for crisp depth over any wallpaper
 */

import QtQuick

Item {
    id: root

    property string text: "00"
    property string fontFamily: "Fredoka"
    property real fontSize: 180
    property int fontWeightVal: Font.Bold
    property real fontWidthAxis: 112
    property color textColor: "#FFFFFF"
    property color glowColor: "#64D2FF"
    property real audioEnergy: 0.0
    property real beatLevel: 0.0
    property bool isPlaying: false
    property real letterSpacing: -4

    implicitWidth: Math.ceil(Math.max(currLabel.implicitWidth, prevLabel.implicitWidth)) + 28
    implicitHeight: Math.ceil(root.fontSize * 0.88)

    property string _displayed: root.text
    property string _outgoing: ""
    property real _enterY: 0
    property real _enterScaleX: 1.0
    property real _enterScaleY: 1.0
    property real _enterOpacity: 1.0
    property real _exitY: 0
    property real _exitScaleX: 1.0
    property real _exitScaleY: 1.0
    property real _exitOpacity: 0.0

    onTextChanged: {
        if (root.text === root._displayed) return;
        root._outgoing = root._displayed;
        root._displayed = root.text;
        tickAnim.restart();
    }

    ParallelAnimation {
        id: tickAnim

        // Outgoing digit squishes & drops softly away
        SequentialAnimation {
            PropertyAction { target: root; property: "_exitY"; value: 0 }
            PropertyAction { target: root; property: "_exitScaleX"; value: 1.0 }
            PropertyAction { target: root; property: "_exitScaleY"; value: 1.0 }
            PropertyAction { target: root; property: "_exitOpacity"; value: 1.0 }
            ParallelAnimation {
                NumberAnimation { target: root; property: "_exitY"; to: root.fontSize * 0.36; duration: 220; easing.type: Easing.InBack }
                NumberAnimation { target: root; property: "_exitScaleX"; to: 1.16; duration: 220; easing.type: Easing.OutQuad }
                NumberAnimation { target: root; property: "_exitScaleY"; to: 0.62; duration: 220; easing.type: Easing.OutQuad }
                NumberAnimation { target: root; property: "_exitOpacity"; to: 0.0; duration: 190; easing.type: Easing.OutQuad }
            }
            PropertyAction { target: root; property: "_outgoing"; value: "" }
        }

        // Incoming digit springs in with juicy liquid squash-stretch overshoot
        SequentialAnimation {
            PropertyAction { target: root; property: "_enterY"; value: -root.fontSize * 0.42 }
            PropertyAction { target: root; property: "_enterScaleX"; value: 0.78 }
            PropertyAction { target: root; property: "_enterScaleY"; value: 1.28 }
            PropertyAction { target: root; property: "_enterOpacity"; value: 0.0 }
            ParallelAnimation {
                NumberAnimation { target: root; property: "_enterOpacity"; to: 1.0; duration: 180; easing.type: Easing.OutQuad }
                NumberAnimation { target: root; property: "_enterY"; to: 0; duration: 540; easing.type: Easing.OutElastic; easing.amplitude: 0.9; easing.period: 0.42 }
                SequentialAnimation {
                    NumberAnimation { target: root; property: "_enterScaleX"; to: 1.14; duration: 160; easing.type: Easing.OutQuad }
                    NumberAnimation { target: root; property: "_enterScaleX"; to: 1.0; duration: 420; easing.type: Easing.OutElastic; easing.amplitude: 0.8; easing.period: 0.40 }
                }
                SequentialAnimation {
                    NumberAnimation { target: root; property: "_enterScaleY"; to: 0.82; duration: 160; easing.type: Easing.OutQuad }
                    NumberAnimation { target: root; property: "_enterScaleY"; to: 1.0; duration: 420; easing.type: Easing.OutElastic; easing.amplitude: 0.8; easing.period: 0.40 }
                }
            }
        }
    }

    // Subtle audio breathing scale when playing
    property real breathScale: root.isPlaying
        ? (1.0 + Math.min(0.035, root.audioEnergy * 0.022 + root.beatLevel * 0.025))
        : 1.0

    Behavior on breathScale {
        NumberAnimation { duration: 110; easing.type: Easing.OutQuad }
    }

    // Zero-FBO soft layered depth shadow (0ms Frame-1 stall on integrated GPUs, silky depth!)
    Text {
        id: shadowWide
        anchors.centerIn: currLabel
        anchors.verticalCenterOffset: 6
        text: root._displayed
        font.family: root.fontFamily
        font.pixelSize: root.fontSize
        font.weight: root.fontWeightVal
        font.variableAxes: ({ "wght": 700, "wdth": root.fontWidthAxis })
        font.letterSpacing: root.letterSpacing
        color: "#000000"
        opacity: 0.14 * root._enterOpacity
        scale: root.breathScale
        transform: [
            Scale { origin.x: shadowWide.width / 2; origin.y: shadowWide.height / 2; xScale: root._enterScaleX; yScale: root._enterScaleY },
            Translate { y: root._enterY }
        ]
    }
    Text {
        id: shadowTight
        anchors.centerIn: currLabel
        anchors.verticalCenterOffset: 3
        text: root._displayed
        font.family: root.fontFamily
        font.pixelSize: root.fontSize
        font.weight: root.fontWeightVal
        font.variableAxes: ({ "wght": 700, "wdth": root.fontWidthAxis })
        font.letterSpacing: root.letterSpacing
        color: "#000000"
        opacity: 0.22 * root._enterOpacity
        scale: root.breathScale
        transform: [
            Scale { origin.x: shadowTight.width / 2; origin.y: shadowTight.height / 2; xScale: root._enterScaleX; yScale: root._enterScaleY },
            Translate { y: root._enterY }
        ]
    }

    // Outgoing digit during minute tick roll
    Text {
        id: prevLabel
        anchors.centerIn: parent
        text: root._outgoing
        font.family: root.fontFamily
        font.pixelSize: root.fontSize
        font.weight: root.fontWeightVal
        font.variableAxes: ({ "wght": 700, "wdth": root.fontWidthAxis })
        font.letterSpacing: root.letterSpacing
        color: root.textColor
        opacity: root._exitOpacity
        visible: root._outgoing !== "" && opacity > 0.01
        style: Text.Raised
        styleColor: Qt.rgba(0, 0, 0, 0.35)
        transform: [
            Scale { origin.x: prevLabel.width / 2; origin.y: prevLabel.height / 2; xScale: root._exitScaleX; yScale: root._exitScaleY },
            Translate { y: root._exitY }
        ]
    }

    // Active fat rounded digit (clean shadow comes from FastBlur above, no hard Raised edge)
    Text {
        id: currLabel
        anchors.centerIn: parent
        text: root._displayed
        font.family: root.fontFamily
        font.pixelSize: root.fontSize
        font.weight: root.fontWeightVal
        font.variableAxes: ({ "wght": 700, "wdth": root.fontWidthAxis })
        font.letterSpacing: root.letterSpacing
        color: root.textColor
        opacity: root._enterOpacity
        scale: root.breathScale
        transform: [
            Scale { origin.x: currLabel.width / 2; origin.y: currLabel.height / 2; xScale: root._enterScaleX; yScale: root._enterScaleY },
            Translate { y: root._enterY }
        ]
    }
}
