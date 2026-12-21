import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "components"

ShellRoot {
    Variants {
        model: Quickshell.screens

        PanelWindow {
            required property var modelData
            screen: modelData

            anchors {
                top: true
                left: true
                right: true
            }

            margins {
                top: 6
                left: 10
                right: 10
            }

            implicitHeight: 28
            color: "transparent"

            RowLayout {
                anchors.fill: parent

                Workspaces {}

                Item { Layout.fillWidth: true }

                CenterCluster {}

                Item { Layout.fillWidth: true }

                RightCluster {}
            }
        }
    }
}
