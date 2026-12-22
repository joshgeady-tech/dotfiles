import Quickshell
import QtQuick

PopupWindow {
    id: popup
    required property Item anchorItem
    required property bool triggerHovered
    default property alias content: body.data

    property int popupWidth: 230
    property bool alignRight: false
    property bool pinned: false
    property bool openOnHover: true
    property bool forceOpen: false
    property bool wantOpen: forceOpen || pinned || (openOnHover && triggerHovered) || popupHover.hovered
    property bool openState: false

    onWantOpenChanged: {
        if (wantOpen) {
            closeTimer.stop()
            hideDelayTimer.stop()
            const wasClosed = !popup.openState
            popup.visible = true
            popup.openState = true
            if (wasClosed) shimmerAnim.restart()
        } else {
            closeTimer.restart()
        }
    }

    Timer {
        id: closeTimer
        interval: 180
        onTriggered: {
            if (!popup.wantOpen) {
                popup.openState = false
                hideDelayTimer.restart()
            }
        }
    }

    Timer {
        id: hideDelayTimer
        interval: 270
        onTriggered: if (!popup.wantOpen) popup.visible = false
    }

    anchor.item: anchorItem
    anchor.edges: alignRight ? (Edges.Bottom | Edges.Right) : (Edges.Bottom | Edges.Left)
    anchor.gravity: alignRight ? (Edges.Bottom | Edges.Left) : (Edges.Bottom | Edges.Right)

    implicitWidth: popupWidth
    implicitHeight: body.implicitHeight + 28
    color: "transparent"

    Rectangle {
        id: card
        anchors.left: parent.left
        anchors.right: parent.right
        height: body.implicitHeight + 20
        y: popup.openState ? 5 : -8
        radius: 13
        clip: true

        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0.14, 0.16, 0.24, 0.62) }
            GradientStop { position: 0.35; color: Qt.rgba(0.09, 0.11, 0.17, 0.54) }
            GradientStop { position: 1.0; color: Qt.rgba(0.06, 0.08, 0.13, 0.64) }
        }

        border.width: 1
        border.color: popup.openState ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.08)

        opacity: popup.openState ? 1.0 : 0.0

        // Directional GPU scale anchored near the triggering bar segment
        transform: Scale {
            origin.x: popup.alignRight ? Math.max(18, card.width - 18) : 18
            origin.y: 0
            xScale: popup.openState ? 1.0 : 0.92
            yScale: popup.openState ? 1.0 : 0.82

            Behavior on xScale {
                NumberAnimation {
                    duration: popup.openState ? 420 : 240
                    easing.type: popup.openState ? Easing.OutBack : Easing.InCubic
                    easing.overshoot: 1.1
                }
            }
            Behavior on yScale {
                NumberAnimation {
                    duration: popup.openState ? 450 : 250
                    easing.type: popup.openState ? Easing.OutBack : Easing.InCubic
                    easing.overshoot: 1.2
                }
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: popup.openState ? 320 : 230
                easing.type: Easing.OutCubic
            }
        }
        Behavior on y {
            NumberAnimation {
                duration: popup.openState ? 410 : 250
                easing.type: popup.openState ? Easing.OutCubic : Easing.InCubic
            }
        }
        Behavior on border.color {
            ColorAnimation { duration: 320 }
        }

        // Specular top rim highlight
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.50) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        // One-shot glass light sweep scaled to each dropdown's width
        Rectangle {
            id: shimmerSweep
            y: 0
            width: Math.max(110, card.width * 0.55)
            x: -width
            height: parent.height
            visible: opacity > 0
            opacity: 0.0
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.16) }
                GradientStop { position: 1.0; color: "transparent" }
            }

            ParallelAnimation {
                id: shimmerAnim
                NumberAnimation {
                    target: shimmerSweep
                    property: "x"
                    from: -shimmerSweep.width
                    to: card.width
                    duration: 700
                    easing.type: Easing.OutCubic
                }
                SequentialAnimation {
                    NumberAnimation {
                        target: shimmerSweep
                        property: "opacity"
                        from: 0.0
                        to: 1.0
                        duration: 200
                    }
                    NumberAnimation {
                        target: shimmerSweep
                        property: "opacity"
                        from: 1.0
                        to: 0.0
                        duration: 500
                        easing.type: Easing.OutQuad
                    }
                }
            }
        }

        HoverHandler { id: popupHover }

        // Staggered inner content settle
        Column {
            id: body
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: popup.openState ? 10 : 18
            spacing: 7
            opacity: popup.openState ? 1.0 : 0.0

            Behavior on anchors.topMargin {
                NumberAnimation {
                    duration: popup.openState ? 460 : 200
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on opacity {
                NumberAnimation {
                    duration: popup.openState ? 400 : 190
                    easing.type: Easing.OutCubic
                }
            }
        }
    }
}
