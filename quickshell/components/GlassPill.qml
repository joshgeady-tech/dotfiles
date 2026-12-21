import QtQuick
import QtQuick.Layouts

Rectangle {
    id: pill
    default property alias content: innerRow.data
    property alias hovered: hoverHandler.hovered
    property int padX: 8

    implicitHeight: 26
    implicitWidth: innerRow.implicitWidth + (padX * 2)
    radius: 8
    color: hoverHandler.hovered
        ? Qt.rgba(0.14, 0.15, 0.22, 0.42)
        : Qt.rgba(0.07, 0.08, 0.12, 0.26)
    border.width: 1
    border.color: hoverHandler.hovered
        ? Qt.rgba(0.54, 0.71, 0.98, 0.28)
        : Qt.rgba(1, 1, 1, 0.09)

    Behavior on color { ColorAnimation { duration: 120 } }
    Behavior on border.color { ColorAnimation { duration: 120 } }

    HoverHandler { id: hoverHandler }

    RowLayout {
        id: innerRow
        anchors.centerIn: parent
        spacing: 5
    }
}
