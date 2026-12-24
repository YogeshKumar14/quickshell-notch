/**
 * NotificationHistory.qml — Notification Drawer & History Stack for QuickShell Notch
 *
 * Renders the drop-down notification center:
 *   - Scrollable card stack populated from global NotificationServer ListModel
 *   - Expandable notification cards with full message body preview
 *   - Clear All button with smooth card dismiss animations
 *   - Automatic notch container height adaptation
 */

import QtQuick
import QtQuick.Layouts
import "../theme"

Item {
    id: root

    /** Whether notification history drawer is open */
    required property bool isOpen
    /** Reference to global notification ListModel */
    property ListModel notifModel: null

    /** Emitted when drawer close is requested */
    signal closeRequested()

    /** Number of notifications in the model */
    property int notifCount: notifModel ? notifModel.count : 0
    /** Alias for parent notch orchestrator */
    readonly property int activeCount: notifCount
    /** Whether clear-all fade animation is active */
    property bool isClearing: false
    /** Currently expanded notification card index */
    property int expandedIndex: -1
    /** Additional height consumed by expanded card body */
    property real currentExpandedExtraHeight: 0
    readonly property real expandedExtraHeight: (expandedIndex >= 0 && expandedIndex < (notifModel ? notifModel.count : 0)) ? currentExpandedExtraHeight : 0
    /** Spring tension for card expansion */
    property real expandSpringTension: 4.5
    /** Spring damping for card expansion */
    property real expandSpringDamping: 0.28

    // Geometry parameters exposed for parent notch height calculation
    readonly property int notifStackChrome: 60
    readonly property int notifStackMaxHeight: 450
    readonly property int notifStackEmptyHeight: 130
    readonly property int notifStackHeight: notifCount > 0
        ? Math.min(notifStackMaxHeight, notifStackChrome + (notifCount * 60) - 4 + expandedExtraHeight)
        : notifStackEmptyHeight

    anchors.fill: parent
    z: 99

    // Swallow clicks outside interactive children so they don't fall through
    // to the compact notch click area while the stack is open
    MouseArea {
        anchors.fill: parent
        z: -1
        acceptedButtons: Qt.AllButtons
        cursorShape: Qt.ArrowCursor
        onClicked: root.closeRequested()
    }

    opacity: isOpen ? 1.0 : 0.0
    visible: isOpen || opacity > 0.01

    Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

    onIsOpenChanged: {
        if (!isOpen) {
            expandedIndex = -1;
            currentExpandedExtraHeight = 0;
            isClearing = false;
            clearTimer.stop();
            finishClearTimer.stop();
        }
    }

    Timer {
        id: clearTimer
        interval: 180
        repeat: true
        onTriggered: {
            if (root.notifModel && root.notifModel.count > 0) {
                root.notifModel.remove(0);
                if (root.notifModel.count === 0) {
                    // Allow last card's 150ms removal animation to finish smoothly
                    finishClearTimer.start();
                    stop();
                }
            } else {
                root.isClearing = false;
                stop();
            }
        }
    }

    Timer {
        id: finishClearTimer
        interval: 160
        onTriggered: {
            root.isClearing = false;
            root.closeRequested();
        }
    }

    function dismissNotification(index) {
        if (!notifModel || index < 0 || index >= notifModel.count) return;
        if (root.expandedIndex === index) {
            root.expandedIndex = -1;
            root.currentExpandedExtraHeight = 0;
        } else if (root.expandedIndex > index) {
            root.expandedIndex--;
        }
        notifModel.remove(index);
        if (notifModel.count === 0) {
            root.expandedIndex = -1;
            root.currentExpandedExtraHeight = 0;
        }
    }

    function clearAll() {
        if (notifModel && notifModel.count > 0 && !isClearing) {
            root.expandedIndex = -1;
            root.currentExpandedExtraHeight = 0;
            isClearing = true;
            clearTimer.start();
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Style.drawerMargin
        spacing: Style.drawerSpacing

        // Unified Header
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 26
            spacing: 8

            M3Icon {
                name: "notifications"
                size: 16
                color: Style.accent
            }

            Text {
                text: "Notifications" + (root.notifCount > 0 ? " (" + root.notifCount + ")" : "")
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeLarge
                font.weight: Style.fontWeightBold
                color: Style.textPrimary
                Layout.fillWidth: true
            }

            // Clear All Button
            Rectangle {
                readonly property bool showClear: root.notifCount > 0
                Layout.preferredWidth: showClear ? (clearAllText.implicitWidth + 14) : 0
                height: 24
                radius: 12
                color: clearAllM.containsMouse ? Style.cardBgHover : Style.cardBg
                border.color: Style.cardBorder
                border.width: showClear ? 1 : 0
                opacity: showClear ? 1.0 : 0.0
                scale: clearAllM.pressed ? 0.94 : (clearAllM.containsMouse ? 1.04 : 1.0)
                clip: true
                visible: Layout.preferredWidth > 0.5 || opacity > 0.01

                Behavior on Layout.preferredWidth { NumberAnimation { duration: Style.animNormal; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.30; epsilon: Style.springScaleEpsilon } }
                Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }

                Text {
                    id: clearAllText
                    anchors.centerIn: parent
                    text: "Clear All"
                    font.family: Style.fontFamily
                    font.pixelSize: Style.fontSizeCaption
                    font.weight: Style.fontWeightBold
                    color: Style.accent
                }

                MouseArea {
                    id: clearAllM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.clearAll()
                }
            }

            Rectangle {
                width: 24; height: 24; radius: 12
                color: notifCloseM.containsMouse ? Style.cardBgHover : Style.cardBg
                border.color: Style.cardBorder
                border.width: 1
                scale: notifCloseM.pressed ? 0.92 : (notifCloseM.containsMouse ? 1.06 : 1.0)
                Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.30; epsilon: Style.springScaleEpsilon } }
                Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                M3Icon {
                    anchors.centerIn: parent
                    name: "close"
                    size: 13
                    color: Style.textLight
                }
                MouseArea {
                    id: notifCloseM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: root.closeRequested()
                }
            }
        }

        // Empty State
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: "transparent"
            opacity: root.notifCount === 0 ? 1.0 : 0.0
            visible: opacity > 0.01

            Behavior on opacity { NumberAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }

            Column {
                anchors.centerIn: parent
                spacing: 8

                M3Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: "notifications_none"
                    size: 32
                    color: Style.textMuted
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "No notifications"
                    font.family: Style.fontFamily
                    font.pixelSize: Style.fontSizeNormal
                    color: Style.textSecondary
                }
            }
        }

        // Notification List
        ListView {
            id: notifList
            Layout.fillWidth: true
            Layout.fillHeight: true
            model: root.notifModel
            clip: true
            spacing: 4
            opacity: root.notifCount > 0 ? 1.0 : 0.0
            visible: opacity > 0.01

            Behavior on opacity { NumberAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }

            remove: Transition {
                ParallelAnimation {
                    NumberAnimation { property: "opacity"; to: 0; duration: 150; easing.type: Easing.OutCubic }
                    NumberAnimation { property: "x"; to: 60; duration: 150; easing.type: Easing.OutCubic }
                }
            }

            displaced: Transition {
                SpringAnimation {
                    properties: "y"
                    spring: root.expandSpringTension
                    damping: root.expandSpringDamping
                    epsilon: 0.25
                }
            }

            delegate: Item {
                id: delegateWrapper
                width: notifList.width
                height: isExpanded ? Math.max(56, delegateContent.implicitHeight + 16) : 56
                clip: true

                property bool isExpanded: root.expandedIndex === index
                property real dragOffset: 0
                property bool isDragging: false

                onIsExpandedChanged: {
                    if (isExpanded) {
                        root.currentExpandedExtraHeight = Math.max(0, delegateContent.implicitHeight + 16 - 56);
                    }
                }

                Behavior on height {
                    SpringAnimation {
                        spring: root.expandSpringTension
                        damping: root.expandSpringDamping
                        epsilon: 0.25
                    }
                }

                Rectangle {
                    id: notifCard
                    x: delegateWrapper.dragOffset
                    y: 0
                    width: parent.width
                    height: parent.height
                    opacity: 1.0 - Math.min(0.8, Math.abs(delegateWrapper.dragOffset) / 160)
                    radius: Style.radiusTile
                    color: notifItemM.containsMouse ? Style.itemBgHover : Style.itemBg
                    border.color: delegateWrapper.isExpanded ? Style.accent : (notifItemM.containsMouse ? Style.borderStrong : Style.cardBorder)
                    border.width: 1
                    scale: notifItemM.pressed ? 0.99 : 1.0

                    Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.36; epsilon: Style.springScaleEpsilon } }
                    Behavior on color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                    Behavior on border.color { ColorAnimation { duration: Style.animNormal; easing.type: Easing.OutQuad } }
                    Behavior on x {
                        enabled: !delegateWrapper.isDragging
                        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                    }
                    Behavior on opacity {
                        enabled: !delegateWrapper.isDragging
                        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                    }

                    RowLayout {
                        id: delegateContent
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.topMargin: 8
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        onImplicitHeightChanged: {
                            if (delegateWrapper.isExpanded) {
                                root.currentExpandedExtraHeight = Math.max(0, delegateContent.implicitHeight + 16 - 56);
                            }
                        }

                        // App icon or default bell
                        M3Icon {
                            name: "notifications"
                            color: Style.accent
                            size: 16
                            Layout.alignment: Qt.AlignTop
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                text: model.summary || "Notification"
                                font.family: Style.fontFamily
                                font.pixelSize: Style.fontSizeSmall
                                font.weight: Font.Bold
                                color: Style.textPrimary
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }

                            Text {
                                text: model.body || ""
                                font.family: Style.fontFamily
                                font.pixelSize: Style.fontSizeCaption
                                color: Style.textSecondary
                                Layout.fillWidth: true
                                wrapMode: delegateWrapper.isExpanded ? Text.WordWrap : Text.NoWrap
                                elide: delegateWrapper.isExpanded ? Text.ElideNone : Text.ElideRight
                                maximumLineCount: delegateWrapper.isExpanded ? -1 : 1
                                visible: text !== ""
                            }

                            Text {
                                text: model.appName || ""
                                font.family: Style.fontFamily
                                font.pixelSize: Style.fontSizeTiny
                                color: Style.textMuted
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                visible: text !== ""
                            }
                        }

                        Text {
                            text: model.timestamp || ""
                            font.family: Style.fontFamilyMono
                            font.pixelSize: Style.fontSizeTiny
                            color: Style.textMuted
                            Layout.alignment: Qt.AlignTop
                        }
                    }
                }

                // Swipe-to-dismiss + click-to-expand
                MouseArea {
                    id: notifItemM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: delegateWrapper.isDragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

                    property real startX: 0

                    onPressed: function(mouse) {
                        startX = mouse.x;
                        delegateWrapper.isDragging = false;
                    }

                    onPositionChanged: function(mouse) {
                        if (pressed) {
                            var dx = mouse.x - startX;
                            if (Math.abs(dx) > 10) {
                                delegateWrapper.isDragging = true;
                                delegateWrapper.dragOffset = dx;
                            }
                        }
                    }

                    onReleased: {
                        if (delegateWrapper.isDragging) {
                            if (Math.abs(delegateWrapper.dragOffset) > 80) {
                                root.dismissNotification(index);
                            } else {
                                delegateWrapper.dragOffset = 0;
                            }
                            delegateWrapper.isDragging = false;
                        } else {
                            if (root.expandedIndex === index) {
                                root.expandedIndex = -1;
                            } else {
                                root.expandedIndex = index;
                                notifList.positionViewAtIndex(index, ListView.Contain);
                            }
                        }
                    }

                    onCanceled: {
                        delegateWrapper.dragOffset = 0;
                        delegateWrapper.isDragging = false;
                    }
                }
            }
        }
    }
}
