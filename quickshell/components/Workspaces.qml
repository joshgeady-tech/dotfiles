import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts

BarSegment {
    id: root
    padX: 5
    readonly property bool anyOpen: wsDrop.visible
    property string wallpaperSource: ""

    // Resolve active wallpaper (mpvpaper video frame, swww, hyprpaper, or swaybg)
    Process {
        id: wallProc
        running: true
        command: [
            "bash", "-c",
            "wall=''; " +
            "for arg in $(ps -eo args | awk '/[m]pvpaper/{for(i=2;i<=NF;i++) print $i}'); do " +
            "  clean=\"${arg#file://}\"; clean=\"${clean/#\\~/$HOME}\"; " +
            "  if [ -f \"$clean\" ]; then wall=\"$clean\"; break; fi; " +
            "done; " +
            "if [ -z \"$wall\" ] && command -v swww >/dev/null 2>&1; then " +
            "  wall=$(swww query 2>/dev/null | sed -n 's/.*image: //p' | head -n1); " +
            "fi; " +
            "if [ -z \"$wall\" ] && command -v hyprctl >/dev/null 2>&1; then " +
            "  wall=$(hyprctl hyprpaper listloaded 2>/dev/null | grep -E '^/' | head -n1); " +
            "fi; " +
            "if [ -z \"$wall\" ]; then " +
            "  for arg in $(ps -eo args | awk '/[s]waybg/{for(i=2;i<=NF;i++) print $i}'); do " +
            "    clean=\"${arg#file://}\"; clean=\"${clean/#\\~/$HOME}\"; " +
            "    if [ -f \"$clean\" ]; then wall=\"$clean\"; break; fi; " +
            "  done; " +
            "fi; " +
            "[ -z \"$wall\" ] && exit 0; " +
            "case \"${wall,,}\" in " +
            "  *.mp4|*.mkv|*.webm|*.mov|*.avi|*.gif) " +
            "    out=/tmp/qs_wall_preview.jpg; " +
            "    if command -v ffmpeg >/dev/null 2>&1; then " +
            "      ffmpeg -y -loglevel error -ss 00:00:02 -i \"$wall\" -frames:v 1 -vf 'scale=480:-1' \"$out\" 2>/dev/null || " +
            "      ffmpeg -y -loglevel error -i \"$wall\" -frames:v 1 -vf 'scale=480:-1' \"$out\" 2>/dev/null; " +
            "      [ -f \"$out\" ] && echo \"$out\"; " +
            "    fi ;; " +
            "  *) echo \"$wall\" ;; " +
            "esac"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = this.text.trim()
                if (p !== "") root.wallpaperSource = "file://" + p
            }
        }
    }

    function windowsForWorkspace(wsId) {
        const list = Hyprland.toplevels.values
        let out = []
        for (let i = 0; i < list.length; i++) {
            const win = list[i]
            if (win.workspace && win.workspace.id === wsId) out.push(win)
        }
        return out
    }

    function iconForWindow(win) {
        const appId = win.wayland?.appId || win.lastIpcObject?.class || ""
        const entry = appId !== "" ? (DesktopEntries.heuristicLookup(appId) ?? DesktopEntries.byId(appId)) : null
        const name = entry?.icon || appId.toLowerCase()
        return name !== ""
            ? Quickshell.iconPath(name, true)
            : Quickshell.iconPath("application-x-executable", true)
    }

    function windowGeometry(win, idx, count) {
        const mon = Hyprland.focusedMonitor || (Hyprland.monitors.values.length > 0 ? Hyprland.monitors.values[0] : null)
        const scale = (mon && mon.scale > 0) ? mon.scale : 1.0
        const monX = mon ? mon.x : 0
        const monY = mon ? mon.y : 0
        const monW = (mon && mon.width > 0) ? (mon.width / scale) : 1920
        const monH = (mon && mon.height > 0) ? (mon.height / scale) : 1080

        const ipc = win.lastIpcObject
        if (ipc && ipc.at && ipc.size && ipc.size[0] > 0 && ipc.size[1] > 0) {
            const nx = Math.max(0.0, Math.min(0.92, (ipc.at[0] - monX) / monW))
            const ny = Math.max(0.0, Math.min(0.90, (ipc.at[1] - monY) / monH))
            const nw = Math.max(0.12, Math.min(1.0 - nx, ipc.size[0] / monW))
            const nh = Math.max(0.14, Math.min(1.0 - ny, ipc.size[1] / monH))
            const focusRank = (typeof ipc.focusHistoryID === "number") ? ipc.focusHistoryID : idx
            return {
                x: nx,
                y: ny,
                w: nw,
                h: nh,
                z: Math.max(1, 50 - focusRank)
            }
        }

        const cols = Math.max(1, count)
        const slotW = 1.0 / cols
        return {
            x: idx * slotW + 0.02,
            y: 0.06,
            w: Math.max(0.15, slotW - 0.04),
            h: 0.88,
            z: idx + 1
        }
    }

    property var activeWindows: {
        const wsId = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : -1
        return windowsForWorkspace(wsId)
    }

    property var overviewWorkspaces: {
        const activeList = Hyprland.workspaces.values
        let byId = {}
        let maxId = 6
        for (let i = 0; i < activeList.length; i++) {
            const ws = activeList[i]
            if (ws.id > 0) {
                byId[ws.id] = ws
                if (ws.id > maxId) maxId = ws.id
            }
        }
        let result = []
        for (let id = 1; id <= maxId; id++) {
            const ws = byId[id] || null
            result.push({
                wsId: id,
                wsObj: ws,
                focused: ws ? ws.focused : false,
                occupied: ws !== null
            })
        }
        return result
    }

    // Top-bar Workspace Pills
    Row {
        spacing: 3
        Repeater {
            model: Hyprland.workspaces
            delegate: Rectangle {
                required property var modelData
                height: 17
                width: modelData.focused ? 23 : 17
                radius: 5
                color: modelData.focused
                    ? Qt.rgba(0.54, 0.71, 0.98, 0.92)
                    : Qt.rgba(1, 1, 1, 0.11)

                Behavior on width { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 130 } }

                Text {
                    anchors.centerIn: parent
                    text: modelData.id
                    font.family: "0xProto Nerd Font"
                    font.pixelSize: 10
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
        implicitWidth: 1
        implicitHeight: 13
        color: Qt.rgba(1, 1, 1, 0.14)
    }

    // Active Workspace App Icons
    Row {
        visible: root.activeWindows.length > 0
        spacing: 4
        Repeater {
            model: root.activeWindows
            delegate: Rectangle {
                required property var modelData
                width: 18
                height: 18
                radius: 4
                color: modelData.activated ? Qt.rgba(0.54, 0.71, 0.98, 0.25) : "transparent"

                IconImage {
                    anchors.centerIn: parent
                    width: 14
                    height: 14
                    source: root.iconForWindow(modelData)
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (modelData.wayland) modelData.wayland.activate()
                }
            }
        }
    }

    // Live Desktop Preview Dropdown
    GlassDropdown {
        id: wsDrop
        anchorItem: root
        triggerHovered: root.hovered
        popupWidth: 396

        onVisibleChanged: {
            if (visible && root.wallpaperSource === "" && !wallProc.running) {
                wallProc.running = true
            }
        }

        RowLayout {
            width: parent.width
            Text {
                text: "desktop_windows"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 17
                font.weight: Font.Black
                font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                color: "#89b4fa"
            }
            Text {
                text: "Desktops"
                Layout.fillWidth: true
                font.family: "0xProto Nerd Font"
                font.pixelSize: 10
                font.bold: true
                color: "#eef2ff"
            }
            Text {
                text: Hyprland.workspaces.values.length + " active"
                font.family: "0xProto Nerd Font"
                font.pixelSize: 9
                color: "#9399b2"
            }
        }

        Grid {
            width: parent.width
            columns: 2
            columnSpacing: 8
            rowSpacing: 8

            Repeater {
                model: root.overviewWorkspaces
                delegate: Rectangle {
                    id: wsCard
                    required property var modelData
                    property var wsWindows: root.windowsForWorkspace(modelData.wsId)
                    property real cardW: (parent.width - 8) / 2
                    property real screenH: Math.round(cardW * 9 / 16)

                    width: cardW
                    height: screenH + 24
                    radius: 10
                    clip: true
                    color: modelData.focused
                        ? Qt.rgba(0.54, 0.71, 0.98, 0.16)
                        : (wsCardHover.hovered ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(1, 1, 1, 0.04))
                    border.width: modelData.focused ? 1.5 : 1
                    border.color: modelData.focused
                        ? "#89b4fa"
                        : (wsCardHover.hovered ? Qt.rgba(1, 1, 1, 0.30) : Qt.rgba(1, 1, 1, 0.12))

                    Behavior on border.color { ColorAnimation { duration: 120 } }

                    HoverHandler { id: wsCardHover }

                    // Click empty desktop area to switch workspace
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (wsCard.modelData.wsObj) {
                                wsCard.modelData.wsObj.activate()
                            } else {
                                Hyprland.dispatch("workspace " + wsCard.modelData.wsId)
                            }
                        }
                    }

                    // 16:9 Miniature Desktop Viewport with Live Wallpaper
                    Rectangle {
                        id: monitorStage
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: wsCard.screenH
                        clip: true

                        gradient: Gradient {
                            GradientStop {
                                position: 0.0
                                color: wsCard.modelData.focused
                                    ? Qt.rgba(0.14, 0.19, 0.32, 0.92)
                                    : Qt.rgba(0.08, 0.10, 0.16, 0.92)
                            }
                            GradientStop {
                                position: 1.0
                                color: Qt.rgba(0.05, 0.06, 0.10, 0.96)
                            }
                        }

                        // Wallpaper Preview Background
                        Image {
                            anchors.fill: parent
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            visible: root.wallpaperSource !== ""
                            source: root.wallpaperSource
                        }

                        // Subtle Contrast Vignette Over Wallpaper
                        Rectangle {
                            anchors.fill: parent
                            visible: root.wallpaperSource !== ""
                            color: wsCard.modelData.focused
                                ? Qt.rgba(0.04, 0.05, 0.09, 0.10)
                                : Qt.rgba(0.04, 0.05, 0.09, 0.24)
                        }

                        // Miniature Top-Center Island Indicator
                        Rectangle {
                            anchors.top: parent.top
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 34
                            height: 3
                            bottomLeftRadius: 2
                            bottomRightRadius: 2
                            color: Qt.rgba(1, 1, 1, 0.34)
                            z: 200
                        }

                        // Live Proportional Window Previews
                        Repeater {
                            model: wsCard.wsWindows
                            delegate: Rectangle {
                                id: miniWin
                                required property var modelData
                                required property int index
                                property var geom: root.windowGeometry(modelData, index, wsCard.wsWindows.length)

                                x: Math.round(geom.x * monitorStage.width) + 2
                                y: Math.round(geom.y * monitorStage.height) + 2
                                width: Math.max(18, Math.round(geom.w * monitorStage.width) - 4)
                                height: Math.max(14, Math.round(geom.h * monitorStage.height) - 4)
                                z: winHover.hovered ? 150 : geom.z

                                radius: 4
                                clip: true
                                color: Qt.rgba(0.11, 0.13, 0.20, 0.92)
                                border.width: 1
                                border.color: winHover.hovered
                                    ? "#cba6f7"
                                    : (modelData.activated ? "#89b4fa" : Qt.rgba(1, 1, 1, 0.32))

                                HoverHandler { id: winHover }

                                // Live Wayland Toplevel Stream
                                ScreencopyView {
                                    id: liveFeed
                                    anchors.fill: parent
                                    captureSource: miniWin.modelData.wayland ?? null
                                    live: wsDrop.visible
                                }

                                // Frosted Fallback Tile When Compositor Has No Frame Yet
                                Item {
                                    anchors.fill: parent
                                    visible: !liveFeed.hasContent

                                    Rectangle {
                                        anchors.top: parent.top
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        height: 6
                                        color: Qt.rgba(1, 1, 1, 0.10)
                                    }

                                    IconImage {
                                        anchors.centerIn: parent
                                        width: Math.min(20, Math.min(parent.width, parent.height) * 0.52)
                                        height: width
                                        source: root.iconForWindow(miniWin.modelData)
                                    }
                                }

                                // Corner App Badge When Live Feed Is Active
                                Rectangle {
                                    visible: liveFeed.hasContent && miniWin.width >= 26 && miniWin.height >= 20
                                    anchors.bottom: parent.bottom
                                    anchors.right: parent.right
                                    anchors.margins: 2
                                    width: 13
                                    height: 13
                                    radius: 3
                                    color: Qt.rgba(0.06, 0.07, 0.12, 0.80)
                                    border.width: 1
                                    border.color: Qt.rgba(1, 1, 1, 0.22)

                                    IconImage {
                                        anchors.centerIn: parent
                                        width: 10
                                        height: 10
                                        source: root.iconForWindow(miniWin.modelData)
                                    }
                                }

                                // Hover Title Pill
                                Rectangle {
                                    visible: winHover.hovered
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    height: 13
                                    color: Qt.rgba(0.06, 0.07, 0.12, 0.88)

                                    Text {
                                        anchors.fill: parent
                                        anchors.leftMargin: 3
                                        anchors.rightMargin: 3
                                        verticalAlignment: Text.AlignVCenter
                                        elide: Text.ElideRight
                                        text: miniWin.modelData.title || miniWin.modelData.wayland?.appId || "Window"
                                        font.family: "0xProto Nerd Font"
                                        font.pixelSize: 7
                                        font.bold: true
                                        color: "#eef2ff"
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (wsCard.modelData.wsObj) {
                                            wsCard.modelData.wsObj.activate()
                                        } else {
                                            Hyprland.dispatch("workspace " + wsCard.modelData.wsId)
                                        }
                                        if (miniWin.modelData.wayland) {
                                            miniWin.modelData.wayland.activate()
                                        }
                                    }
                                }
                            }
                        }

                        // Bottom Divider Line
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 1
                            color: Qt.rgba(1, 1, 1, 0.16)
                        }
                    }

                    // Liquid-Glass Card Footer Label
                    RowLayout {
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 7
                        anchors.rightMargin: 7
                        height: 24
                        spacing: 5

                        Rectangle {
                            width: 15
                            height: 15
                            radius: 4
                            color: wsCard.modelData.focused
                                ? "#89b4fa"
                                : (wsCard.modelData.occupied ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.07))

                            Text {
                                anchors.centerIn: parent
                                text: wsCard.modelData.wsId
                                font.family: "0xProto Nerd Font"
                                font.pixelSize: 8
                                font.bold: true
                                color: wsCard.modelData.focused ? "#11111b" : "#eef2ff"
                            }
                        }

                        Text {
                            text: "Desktop " + wsCard.modelData.wsId
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            font.family: "0xProto Nerd Font"
                            font.pixelSize: 9
                            font.bold: wsCard.modelData.focused
                            color: wsCard.modelData.focused ? "#89b4fa" : (wsCard.modelData.occupied ? "#eef2ff" : "#7f849c")
                        }

                        Text {
                            text: wsCard.wsWindows.length === 0
                                ? "Empty"
                                : wsCard.wsWindows.length + (wsCard.wsWindows.length === 1 ? " win" : " wins")
                            font.family: "0xProto Nerd Font"
                            font.pixelSize: 8
                            color: "#9399b2"
                        }
                    }
                }
            }
        }
    }
}
