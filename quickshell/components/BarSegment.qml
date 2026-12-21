import QtQuick
import QtQuick.Layouts

Rectangle {
    id: seg
    default property alias content: innerRow.data
    property alias hovered: hoverHandler.hovered
    property int padX: 6

    implicitHeight: 22
    implicitWidth: innerRow.implicitWidth + (padX * 2)
    radius: 7
    color: hoverHandler.hovered ? Qt.rgba(1, 1, 1, 0.13) : "transparent"
    border.width: hoverHandler.hovered ? 1 : 0
    border.color: Qt.rgba(1, 1, 1, 0.20)

    Behavior on color { ColorAnimation { duration: 120 } }

    HoverHandler { id: hoverHandler }

    RowLayout {
        id: innerRow
        anchors.centerIn: parent
        spacing: 5
    }
}
