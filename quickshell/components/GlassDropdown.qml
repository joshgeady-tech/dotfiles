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
            popup.visible = true
            popup.openState = true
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
        interval: 185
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
        y: popup.openState ? 5 : -4
        radius: 13
        clip: true

        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0.14, 0.16, 0.24, 0.56) }
            GradientStop { position: 0.35; color: Qt.rgba(0.09, 0.11, 0.17, 0.48) }
            GradientStop { position: 1.0; color: Qt.rgba(0.06, 0.08, 0.13, 0.58) }
        }

        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.26)

        transformOrigin: Item.Top
        opacity: popup.openState ? 1.0 : 0.0
        scale: popup.openState ? 1.0 : 0.94

        Behavior on opacity { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 190; easing.type: Easing.OutBack; easing.overshoot: 0.7 } }
        Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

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
                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.45) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        HoverHandler { id: popupHover }

        Column {
            id: body
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 10
            spacing: 7
        }
    }
}
