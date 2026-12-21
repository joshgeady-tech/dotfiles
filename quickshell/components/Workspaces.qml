import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts

GlassPill {
    id: root
    padX: 10

    property var activeWindows: {
        const wsId = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : -1
        const list = Hyprland.toplevels.values
        let out = []
        for (let i = 0; i < list.length; i++) {
            const win = list[i]
            if (win.workspace && win.workspace.id === wsId) {
                out.push(win)
            }
        }
        return out
    }

    Row {
        spacing: 5
        Repeater {
            model: Hyprland.workspaces
            delegate: Rectangle {
                required property var modelData
                height: 22
                width: modelData.focused ? 28 : 22
                radius: 7
                color: modelData.focused
                    ? Qt.rgba(0.54, 0.71, 0.98, 0.88)
                    : Qt.rgba(1, 1, 1, 0.08)

                Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 140 } }

                Text {
                    anchors.centerIn: parent
                    text: modelData.id
                    font.family: "0xProto Nerd Font"
                    font.pixelSize: 11
                    font.bold: true
                    color: modelData.focused ? "#11111b" : "#cdd6f4"
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: modelData.activate()
                }
            }
        }
    }

    Rectangle {
        visible: root.activeWindows.length > 0
        width: 1
        height: 16
        color: Qt.rgba(0.80, 0.84, 0.96, 0.22)
    }

    Row {
        visible: root.activeWindows.length > 0
        spacing: 6
        Repeater {
            model: root.activeWindows
            delegate: Rectangle {
                required property var modelData
                width: 22
                height: 22
                radius: 6
                color: modelData.activated ? Qt.rgba(0.54, 0.71, 0.98, 0.24) : "transparent"

                property string appId: modelData.wayland?.appId || modelData.lastIpcObject?.class || ""
                property var entry: appId !== "" ? (DesktopEntries.heuristicLookup(appId) ?? DesktopEntries.byId(appId)) : null
                property string iconUrl: {
                    const name = entry?.icon || appId.toLowerCase()
                    return name !== ""
                        ? Quickshell.iconPath(name, true)
                        : Quickshell.iconPath("application-x-executable", true)
                }

                IconImage {
                    anchors.centerIn: parent
                    width: 15
                    height: 15
                    source: parent.iconUrl
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (modelData.wayland) modelData.wayland.activate()
                }
            }
        }
    }
}
