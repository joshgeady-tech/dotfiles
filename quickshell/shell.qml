import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "components"

ShellRoot {
    IpcHandler {
        target: "launcher"
        function toggle(): void { launcher.toggle() }
        function open(): void { launcher.open() }
        function close(): void { launcher.close() }
    }

    IpcHandler {
        target: "lock"
        function lock(): void { lockScreen.lock() }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: panelWin
            required property var modelData
            screen: modelData

            anchors {
                top: true
            }

            exclusiveZone: 0
            implicitWidth: barRow.implicitWidth + 18
            implicitHeight: expanded ? 29 : 4
            color: "transparent"

            property bool expanded: false
            property bool revealed: false
            property bool keepShown: barHover.hovered || wsCluster.anyOpen || centerCluster.anyOpen || rightCluster.anyOpen

            onKeepShownChanged: {
                if (keepShown) {
                    hideTimer.stop()
                    collapseTimer.stop()
                    expanded = true
                    revealed = true
                } else {
                    hideTimer.restart()
                }
            }

            Timer {
                id: hideTimer
                interval: 350
                onTriggered: {
                    if (!panelWin.keepShown) {
                        panelWin.revealed = false
                        collapseTimer.restart()
                    }
                }
            }

            Timer {
                id: collapseTimer
                interval: 190
                onTriggered: {
                    if (!panelWin.keepShown) {
                        panelWin.expanded = false
                    }
                }
            }

            HoverHandler {
                id: barHover
            }

            Rectangle {
                id: glassCard
                anchors.left: parent.left
                anchors.right: parent.right
                height: 29
                y: panelWin.revealed ? 0 : -29
                opacity: panelWin.revealed ? 1.0 : 0.0
                clip: true

                topLeftRadius: 0
                topRightRadius: 0
                bottomLeftRadius: 13
                bottomRightRadius: 13

                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(0.15, 0.17, 0.25, 0.44) }
                    GradientStop { position: 0.45; color: Qt.rgba(0.09, 0.11, 0.17, 0.34) }
                    GradientStop { position: 1.0; color: Qt.rgba(0.07, 0.09, 0.14, 0.46) }
                }

                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.24)

                Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                // Specular bottom rim refraction
                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    height: 1
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.42) }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                RowLayout {
                    id: barRow
                    anchors.centerIn: parent
                    spacing: 7

                    Workspaces {
                        id: wsCluster
                    }

                    Rectangle {
                        implicitWidth: 1
                        implicitHeight: 14
                        color: Qt.rgba(1, 1, 1, 0.20)
                    }

                    CenterCluster {
                        id: centerCluster
                    }

                    Rectangle {
                        implicitWidth: 1
                        implicitHeight: 14
                        color: Qt.rgba(1, 1, 1, 0.20)
                    }

                    RightCluster {
                        id: rightCluster
                    }
                }
            }
        }
    }

    Launcher {
        id: launcher
    }

    LockScreen {
        id: lockScreen
    }
}
