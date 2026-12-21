import Quickshell
import QtQuick

PopupWindow {
    id: popup
    required property Item anchorItem
    required property bool triggerHovered
    default property alias content: body.data

    property int popupWidth: 240
    property bool alignRight: false
    property bool pinned: false
    property bool openOnHover: true
    property bool forceOpen: false
    property bool keepOpen: forceOpen || pinned || (openOnHover && triggerHovered) || popupHover.hovered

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
        interval: 200
        onTriggered: if (!popup.keepOpen) popup.visible = false
    }

    anchor.item: anchorItem
    anchor.rect: Qt.rect(0, 0, anchorItem.width, anchorItem.height + 5)
    anchor.edges: alignRight ? (Edges.Bottom | Edges.Right) : (Edges.Bottom | Edges.Left)
    anchor.gravity: alignRight ? (Edges.Bottom | Edges.Left) : (Edges.Bottom | Edges.Right)

    implicitWidth: popupWidth
    implicitHeight: body.implicitHeight + 20
    color: "transparent"

    Rectangle {
        anchors.fill: parent
        radius: 10
        color: Qt.rgba(0.07, 0.08, 0.12, 0.76)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.12)

        HoverHandler { id: popupHover }

        Column {
            id: body
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 10
            spacing: 6
        }
    }
}
