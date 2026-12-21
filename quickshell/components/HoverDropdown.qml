import Quickshell
import QtQuick

PopupWindow {
    id: popup
    required property Item anchorItem
    required property bool triggerHovered
    default property alias content: body.data

    property int popupWidth: 260
    property int popupHeight: body.implicitHeight + 24
    property bool keepOpen: triggerHovered || popupHover.hovered

    onKeepOpenChanged: {
        if (keepOpen) {
            closeTimer.stop()
            popup.visible = true
        } else {
            closeTimer.restart()
        }
    }

    Timer {
        id: closeTimer
        interval: 220
        onTriggered: if (!popup.keepOpen) popup.visible = false
    }

    anchor.item: anchorItem
    anchor.edges: Edges.Bottom | Edges.Left
    anchor.gravity: Edges.Bottom | Edges.Right
    anchor.margins.top: 6

    implicitWidth: popupWidth
    implicitHeight: popupHeight
    color: "transparent"

    Rectangle {
        anchors.fill: parent
        radius: 13
        color: Qt.rgba(0.08, 0.09, 0.14, 0.78)
        border.width: 1
        border.color: Qt.rgba(0.80, 0.84, 0.96, 0.22)

        HoverHandler { id: popupHover }

        Column {
            id: body
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 12
            spacing: 8
        }
    }
}
