import QtQuick
import QtQuick.Layouts

Rectangle {
    id: pill
    default property alias content: innerRow.data
    property alias hovered: hoverHandler.hovered
    property int padX: 12

    implicitHeight: 32
    implicitWidth: innerRow.implicitWidth + (padX * 2)
    radius: 11
    color: hoverHandler.hovered
        ? Qt.rgba(0.14, 0.15, 0.23, 0.48)
        : Qt.rgba(0.08, 0.08, 0.13, 0.34)
    border.width: 1
    border.color: hoverHandler.hovered
        ? Qt.rgba(0.54, 0.71, 0.98, 0.35)
        : Qt.rgba(0.80, 0.84, 0.96, 0.16)

    Behavior on color { ColorAnimation { duration: 130 } }
    Behavior on border.color { ColorAnimation { duration: 130 } }

    HoverHandler { id: hoverHandler }

    RowLayout {
        id: innerRow
        anchors.centerIn: parent
        spacing: 8
    }
}
