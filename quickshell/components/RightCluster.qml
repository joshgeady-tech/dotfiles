import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts

Row {
    id: rightRoot
    spacing: 2
    readonly property bool anyOpen: wifiDrop.visible || btDrop.visible || kdeDrop.visible || powerDrop.visible

    PwObjectTracker {
        objects: [ Pipewire.defaultAudioSink ]
    }

    // 1. Wi-Fi Segment (LC_ALL=C + --rescan no prevents false scanning icon when connected)
    BarSegment {
        id: wifiSeg
        padX: 5
        property bool wifiEnabled: true
        property bool wifiConnected: false
        property string activeSsid: ""
        property var networks: []
        property var savedNames: []
        property bool askPassword: false
        property string pendingSsid: ""

        function refreshWifi() {
            if (!wifiScanProc.running) wifiScanProc.running = true
        }

        Process {
            id: wifiScanProc
            running: true
            command: [
                "bash", "-c",
                "export LC_ALL=C; " +
                "radio=$(nmcli radio wifi 2>/dev/null); " +
                "echo \"RADIO:$radio\"; " +
                "conn=$(nmcli -t -f TYPE,STATE,CONNECTION connection show --active 2>/dev/null | awk -F: '$1==\"802-11-wireless\" && $2==\"activated\"{print $3; exit}'); " +
                "devstate=$(nmcli -t -f TYPE,STATE device 2>/dev/null | awk -F: '$1==\"wifi\" && $2==\"connected\"{print \"1\"; exit}'); " +
                "echo \"CONN:$conn\"; " +
                "echo \"DEV:$devstate\"; " +
                "nmcli -t -f NAME connection show 2>/dev/null | sed 's/^/SAVED:/'; " +
                "nmcli -t -f IN-USE,SIGNAL,SECURITY,SSID device wifi list --rescan no 2>/dev/null | sed 's/^/NET:/'"
            ]
            stdout: StdioCollector {
                onStreamFinished: {
                    const lines = this.text.split("\n")
                    let activeConn = ""
                    let devConnected = false
                    let enabled = true
                    let saved = []
                    let nets = []
                    let seen = {}
                    let scanActive = ""

                    for (let i = 0; i < lines.length; i++) {
                        const line = lines[i]
                        if (line.startsWith("CONN:")) {
                            activeConn = line.slice(5).trim()
                        } else if (line.startsWith("DEV:")) {
                            devConnected = line.slice(4).trim() === "1"
                        } else if (line.startsWith("RADIO:")) {
                            enabled = line.slice(6).trim() === "enabled"
                        } else if (line.startsWith("SAVED:")) {
                            saved.push(line.slice(6).trim())
                        } else if (line.startsWith("NET:")) {
                            const parts = line.slice(4).split(":")
                            if (parts.length < 4) continue
                            const inUse = parts[0] === "*"
                            const signal = parseInt(parts[1]) || 0
                            const sec = parts[2]
                            const ssid = parts.slice(3).join(":").replace(/\\:/g, ":").trim()
                            if (ssid === "" || seen[ssid]) continue
                            seen[ssid] = true
                            if (inUse) scanActive = ssid
                            nets.push({
                                ssid: ssid,
                                signal: signal,
                                secure: sec !== "" && sec !== "--",
                                active: inUse
                            })
                        }
                    }
                    wifiSeg.wifiEnabled = enabled
                    wifiSeg.savedNames = saved
                    if (nets.length > 0) wifiSeg.networks = nets.slice(0, 8)
                    const resolvedSsid = scanActive !== "" ? scanActive : activeConn
                    wifiSeg.activeSsid = enabled ? resolvedSsid : ""
                    wifiSeg.wifiConnected = enabled && (devConnected || resolvedSsid !== "")
                }
            }
        }

        Process {
            id: wifiCmdProc
            onExited: wifiSeg.refreshWifi()
        }

        Timer {
            interval: 8000
            running: true
            repeat: true
            onTriggered: wifiSeg.refreshWifi()
        }

        Text {
            text: !wifiSeg.wifiEnabled
                ? "wifi_off"
                : (wifiSeg.wifiConnected ? "wifi" : "wifi_find")
            font.family: "Material Symbols Rounded"
            font.pixelSize: 18
            font.weight: Font.Black
            font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
            color: wifiSeg.wifiEnabled && wifiSeg.wifiConnected ? "#89b4fa" : "#7f849c"
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                wifiDrop.pinned = !wifiDrop.pinned
                if (wifiDrop.pinned) wifiSeg.refreshWifi()
            }
        }

        GlassDropdown {
            id: wifiDrop
            anchorItem: wifiSeg
            triggerHovered: wifiSeg.hovered
            alignRight: true
            popupWidth: 240
            forceOpen: wifiSeg.askPassword

            onVisibleChanged: if (visible) wifiSeg.refreshWifi()

            RowLayout {
                width: parent.width
                Text {
                    text: wifiSeg.activeSsid !== ""
                        ? wifiSeg.activeSsid
                        : (wifiSeg.wifiConnected ? "Connected" : (wifiSeg.wifiEnabled ? "Wi-Fi" : "Wi-Fi Off"))
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    font.family: "0xProto Nerd Font"
                    font.pixelSize: 10
                    font.bold: true
                    color: "#cdd6f4"
                }
                Text {
                    visible: wifiSeg.wifiEnabled
                    text: "refresh"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 17
                    font.weight: Font.Black
                    font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                    color: "#a6adc8"
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            wifiCmdProc.command = ["nmcli", "device", "wifi", "rescan"]
                            wifiCmdProc.running = true
                        }
                    }
                }
                Rectangle {
                    width: 28
                    height: 15
                    radius: 8
                    color: wifiSeg.wifiEnabled ? "#89b4fa" : Qt.rgba(1, 1, 1, 0.14)
                    Rectangle {
                        width: 11
                        height: 11
                        radius: 6
                        y: 2
                        x: wifiSeg.wifiEnabled ? 15 : 2
                        color: "#11111b"
                        Behavior on x { NumberAnimation { duration: 110 } }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const next = !wifiSeg.wifiEnabled
                            wifiSeg.wifiEnabled = next
                            wifiSeg.askPassword = false
                            wifiCmdProc.command = ["nmcli", "radio", "wifi", next ? "on" : "off"]
                            wifiCmdProc.running = true
                        }
                    }
                }
            }

            Rectangle {
                visible: wifiSeg.askPassword
                width: parent.width
                height: 26
                radius: 6
                color: Qt.rgba(1, 1, 1, 0.08)
                border.width: 1
                border.color: "#89b4fa"

                MouseArea {
                    anchors.fill: parent
                    onClicked: passInput.forceActiveFocus()
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 6
                    spacing: 4

                    TextInput {
                        id: passInput
                        Layout.fillWidth: true
                        echoMode: TextInput.Password
                        font.family: "0xProto Nerd Font"
                        font.pixelSize: 10
                        color: "#cdd6f4"
                        clip: true

                        Text {
                            anchors.fill: parent
                            visible: passInput.text === ""
                            text: "Password..."
                            font.family: "0xProto Nerd Font"
                            font.pixelSize: 10
                            color: "#6c7086"
                        }

                        Keys.onReturnPressed: {
                            wifiCmdProc.command = ["nmcli", "device", "wifi", "connect", wifiSeg.pendingSsid, "password", passInput.text]
                            wifiCmdProc.running = true
                            passInput.text = ""
                            wifiSeg.askPassword = false
                        }
                        Keys.onEscapePressed: {
                            passInput.text = ""
                            wifiSeg.askPassword = false
                        }
                    }

                    Text {
                        text: "arrow_forward"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 17
                        font.weight: Font.Black
                        font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                        color: "#89b4fa"
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                wifiCmdProc.command = ["nmcli", "device", "wifi", "connect", wifiSeg.pendingSsid, "password", passInput.text]
                                wifiCmdProc.running = true
                                passInput.text = ""
                                wifiSeg.askPassword = false
                            }
                        }
                    }
                }
            }

            Repeater {
                model: wifiSeg.wifiEnabled ? wifiSeg.networks : []
                delegate: Rectangle {
                    required property var modelData
                    width: parent.width
                    height: 24
                    radius: 6
                    color: netHover.hovered ? Qt.rgba(1, 1, 1, 0.08) : "transparent"

                    HoverHandler { id: netHover }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 6
                        anchors.rightMargin: 6
                        spacing: 6

                        Text {
                            text: (modelData.active || modelData.ssid === wifiSeg.activeSsid) ? "check_circle" : "wifi"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 16
                            font.weight: Font.Black
                            font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                            color: (modelData.active || modelData.ssid === wifiSeg.activeSsid) ? "#a6e3a1" : "#89b4fa"
                        }
                        Text {
                            text: modelData.ssid
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                            font.family: "0xProto Nerd Font"
                            font.pixelSize: 10
                            font.bold: modelData.active || modelData.ssid === wifiSeg.activeSsid
                            color: (modelData.active || modelData.ssid === wifiSeg.activeSsid) ? "#a6e3a1" : "#cdd6f4"
                        }
                        Text {
                            visible: modelData.secure
                            text: "lock"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 14
                            font.weight: Font.Black
                            font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                            color: "#7f849c"
                        }
                        Text {
                            text: modelData.signal + "%"
                            font.family: "0xProto Nerd Font"
                            font.pixelSize: 9
                            color: "#7f849c"
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (modelData.active || modelData.ssid === wifiSeg.activeSsid) {
                                wifiCmdProc.command = ["nmcli", "connection", "down", "id", modelData.ssid]
                                wifiCmdProc.running = true
                            } else if (wifiSeg.savedNames.indexOf(modelData.ssid) !== -1 || !modelData.secure) {
                                wifiCmdProc.command = ["nmcli", "device", "wifi", "connect", modelData.ssid]
                                wifiCmdProc.running = true
                            } else {
                                wifiSeg.pendingSsid = modelData.ssid
                                passInput.text = ""
                                wifiSeg.askPassword = true
                                passInput.forceActiveFocus()
                            }
                        }
                    }
                }
            }
        }
    }

    // 2. Merged Bluetooth + Connected Device Battery Segment
    BarSegment {
        id: btSeg
        padX: 5
        property var adapter: Bluetooth.defaultAdapter
        property bool btOn: adapter ? adapter.enabled : false
        property var batteryDevice: {
            const list = Bluetooth.devices.values
            for (let i = 0; i < list.length; i++) {
                if (list[i].connected && list[i].batteryAvailable) return list[i]
            }
            return null
        }
        property bool anyConnected: {
            const list = Bluetooth.devices.values
            for (let i = 0; i < list.length; i++) {
                if (list[i].connected) return true
            }
            return false
        }
        property var pairedDevices: {
            const list = Bluetooth.devices.values
            let out = []
            for (let i = 0; i < list.length; i++) {
                if (list[i].paired) out.push(list[i])
            }
            return out
        }
        property var nearbyDevices: {
            const list = Bluetooth.devices.values
            let out = []
            for (let i = 0; i < list.length; i++) {
                if (!list[i].paired && list[i].name !== "") out.push(list[i])
            }
            return out.slice(0, 5)
        }

        Text {
            text: !btSeg.btOn ? "bluetooth_disabled" : (btSeg.anyConnected ? "bluetooth_connected" : "bluetooth")
            font.family: "Material Symbols Rounded"
            font.pixelSize: 18
            font.weight: Font.Black
            font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
            color: btSeg.btOn ? (btSeg.anyConnected ? "#94e2d5" : "#89b4fa") : "#7f849c"
        }

        Text {
            visible: btSeg.btOn && btSeg.batteryDevice !== null
            text: btSeg.batteryDevice
                ? Math.round(btSeg.batteryDevice.battery * 100) + "%"
                : ""
            font.family: "0xProto Nerd Font"
            font.pixelSize: 10
            font.bold: true
            color: "#94e2d5"
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: btDrop.pinned = !btDrop.pinned
        }

        GlassDropdown {
            id: btDrop
            anchorItem: btSeg
            triggerHovered: btSeg.hovered
            alignRight: true
            popupWidth: 230

            onVisibleChanged: {
                if (!visible && btSeg.adapter && btSeg.adapter.discovering) {
                    btSeg.adapter.discovering = false
                }
            }

            RowLayout {
                width: parent.width
                Text {
                    text: btSeg.btOn ? "Bluetooth" : "Bluetooth Off"
                    Layout.fillWidth: true
                    font.family: "0xProto Nerd Font"
                    font.pixelSize: 10
                    font.bold: true
                    color: "#cdd6f4"
                }
                Text {
                    visible: btSeg.btOn
                    text: btSeg.adapter?.discovering ? "sync" : "radar"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 17
                    font.weight: Font.Black
                    font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                    color: btSeg.adapter?.discovering ? "#89b4fa" : "#a6adc8"
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (btSeg.adapter) btSeg.adapter.discovering = !btSeg.adapter.discovering
                    }
                }
                Rectangle {
                    width: 28
                    height: 15
                    radius: 8
                    color: btSeg.btOn ? "#89b4fa" : Qt.rgba(1, 1, 1, 0.14)
                    Rectangle {
                        width: 11
                        height: 11
                        radius: 6
                        y: 2
                        x: btSeg.btOn ? 15 : 2
                        color: "#11111b"
                        Behavior on x { NumberAnimation { duration: 110 } }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (btSeg.adapter) btSeg.adapter.enabled = !btSeg.adapter.enabled
                    }
                }
            }

            Repeater {
                model: btSeg.btOn ? btSeg.pairedDevices : []
                delegate: Rectangle {
                    required property var modelData
                    width: parent.width
                    height: 24
                    radius: 6
                    color: devHover.hovered ? Qt.rgba(1, 1, 1, 0.08) : "transparent"

                    HoverHandler { id: devHover }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 6
                        anchors.rightMargin: 6
                        spacing: 6

                        Text {
                            text: modelData.connected ? "bluetooth_connected" : "bluetooth"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 16
                            font.weight: Font.Black
                            font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                            color: modelData.connected ? "#a6e3a1" : "#7f849c"
                        }
                        Text {
                            text: modelData.name || modelData.address
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                            font.family: "0xProto Nerd Font"
                            font.pixelSize: 10
                            font.bold: modelData.connected
                            color: modelData.connected ? "#a6e3a1" : "#cdd6f4"
                        }
                        Text {
                            visible: modelData.connected && modelData.batteryAvailable
                            text: Math.round(modelData.battery * 100) + "%"
                            font.family: "0xProto Nerd Font"
                            font.pixelSize: 9
                            font.bold: true
                            color: "#94e2d5"
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: modelData.connected = !modelData.connected
                    }
                }
            }

            Repeater {
                model: btSeg.btOn && btSeg.adapter?.discovering ? btSeg.nearbyDevices : []
                delegate: Rectangle {
                    required property var modelData
                    width: parent.width
                    height: 24
                    radius: 6
                    color: newHover.hovered ? Qt.rgba(1, 1, 1, 0.08) : "transparent"

                    HoverHandler { id: newHover }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 6
                        anchors.rightMargin: 6
                        spacing: 6

                        Text {
                            text: "add_circle"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 16
                            font.weight: Font.Black
                            font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                            color: "#89b4fa"
                        }
                        Text {
                            text: modelData.name
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                            font.family: "0xProto Nerd Font"
                            font.pixelSize: 10
                            color: "#bac2de"
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            modelData.pair()
                            modelData.trusted = true
                            modelData.connected = true
                        }
                    }
                }
            }
        }
    }

    // 3. Audio Segment
    BarSegment {
        id: audioSeg
        padX: 5
        property var audio: Pipewire.defaultAudioSink?.audio
        property int vol: audio ? Math.round(audio.volume * 100) : 0

        Text {
            text: audioSeg.audio?.muted ? "volume_off" : "volume_up"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 18
            font.weight: Font.Black
            font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
            color: audioSeg.audio?.muted ? "#f38ba8" : "#cdd6f4"
        }
        Text {
            text: audioSeg.vol + "%"
            font.family: "0xProto Nerd Font"
            font.pixelSize: 10
            font.bold: true
            color: "#cdd6f4"
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: if (audioSeg.audio) audioSeg.audio.muted = !audioSeg.audio.muted
            onWheel: (wheel) => {
                if (!audioSeg.audio) return
                const step = wheel.angleDelta.y > 0 ? 0.05 : -0.05
                audioSeg.audio.volume = Math.max(0, Math.min(1.5, audioSeg.audio.volume + step))
            }
        }
    }

    // 4. KDE Connect Segment with Classic Dropdown Menu
    BarSegment {
        id: kdeSeg
        padX: 5
        property string deviceId: ""
        property string deviceName: ""
        property string bat: ""
        property bool charging: false

        function refreshKde() {
            if (!kdeProc.running) kdeProc.running = true
        }

        Process {
            id: kdeProc
            running: true
            command: [
                "bash", "-c",
                "export LC_ALL=C; " +
                "line=$(kdeconnect-cli -a 2>/dev/null | head -n1); " +
                "[ -z \"$line\" ] && exit 0; " +
                "id=$(echo \"$line\" | sed -n 's/^- .*: \\([^ ]*\\) (.*/\\1/p'); " +
                "name=$(echo \"$line\" | sed -n 's/^- \\(.*\\): [^ ]* (.*/\\1/p'); " +
                "[ -z \"$id\" ] && id=$(kdeconnect-cli -a --id-only 2>/dev/null | head -n1); " +
                "[ -z \"$id\" ] && exit 0; " +
                "bat=$(gdbus call --session --dest org.kde.kdeconnect --object-path /modules/kdeconnect/devices/$id/battery --method org.freedesktop.DBus.Properties.Get org.kde.kdeconnect.device.battery charge 2>/dev/null | grep -oE '[0-9]+' | tail -n1); " +
                "chg=$(gdbus call --session --dest org.kde.kdeconnect --object-path /modules/kdeconnect/devices/$id/battery --method org.freedesktop.DBus.Properties.Get org.kde.kdeconnect.device.battery isCharging 2>/dev/null | grep -oE 'true|false' | tail -n1); " +
                "echo \"$id|$name|$bat|$chg\""
            ]
            stdout: StdioCollector {
                onStreamFinished: {
                    const out = this.text.trim()
                    if (out === "") {
                        kdeSeg.deviceId = ""
                        kdeSeg.deviceName = ""
                        kdeSeg.bat = ""
                        kdeSeg.charging = false
                    } else {
                        const parts = out.split("|")
                        kdeSeg.deviceId = parts[0] || ""
                        kdeSeg.deviceName = parts[1] || "Phone"
                        kdeSeg.bat = parts[2] ? parts[2] + "%" : ""
                        kdeSeg.charging = parts[3] === "true"
                    }
                }
            }
        }

        Timer {
            interval: 15000
            running: true
            repeat: true
            onTriggered: kdeSeg.refreshKde()
        }

        Text {
            text: kdeSeg.deviceId !== "" ? "smartphone" : "phonelink_off"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 18
            font.weight: Font.Black
            font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
            color: kdeSeg.deviceId !== "" ? "#f5c2e7" : "#7f849c"
        }
        Text {
            visible: kdeSeg.bat !== ""
            text: kdeSeg.bat
            font.family: "0xProto Nerd Font"
            font.pixelSize: 10
            font.bold: true
            color: "#f5c2e7"
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                kdeDrop.pinned = !kdeDrop.pinned
                if (kdeDrop.pinned) kdeSeg.refreshKde()
            }
        }

        GlassDropdown {
            id: kdeDrop
            anchorItem: kdeSeg
            triggerHovered: kdeSeg.hovered
            alignRight: true
            popupWidth: 225

            onVisibleChanged: if (visible) kdeSeg.refreshKde()

            // Device Header
            RowLayout {
                width: parent.width
                spacing: 6

                Text {
                    text: kdeSeg.deviceId !== "" ? "smartphone" : "phonelink_off"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 16
                    font.weight: Font.Black
                    font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                    color: kdeSeg.deviceId !== "" ? "#f5c2e7" : "#7f849c"
                }

                Text {
                    text: kdeSeg.deviceId !== "" ? kdeSeg.deviceName : "No Device Connected"
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    font.family: "0xProto Nerd Font"
                    font.pixelSize: 10
                    font.bold: true
                    color: "#eef2ff"
                }

                Row {
                    visible: kdeSeg.bat !== ""
                    spacing: 2
                    Text {
                        text: kdeSeg.charging ? "battery_charging_full" : "battery_5_bar"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 14
                        font.weight: Font.Black
                        font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                        color: kdeSeg.charging ? "#a6e3a1" : "#f5c2e7"
                    }
                    Text {
                        text: kdeSeg.bat
                        font.family: "0xProto Nerd Font"
                        font.pixelSize: 9
                        font.bold: true
                        color: kdeSeg.charging ? "#a6e3a1" : "#f5c2e7"
                    }
                }

                Text {
                    text: "refresh"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 16
                    font.weight: Font.Black
                    font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                    color: "#a6adc8"
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Quickshell.execDetached(["kdeconnect-cli", "--refresh"])
                            kdeSeg.refreshKde()
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Qt.rgba(1, 1, 1, 0.12)
            }

            // Classic KDE Connect Actions (When Connected)
            Column {
                visible: kdeSeg.deviceId !== ""
                width: parent.width
                spacing: 3

                Repeater {
                    model: [
                        {
                            label: "Ring Device",
                            icon: "notifications_active",
                            color: "#f5c2e7",
                            action: "ring"
                        },
                        {
                            label: "Send File...",
                            icon: "upload_file",
                            color: "#89b4fa",
                            action: "file"
                        },
                        {
                            label: "Send Clipboard",
                            icon: "content_paste_go",
                            color: "#94e2d5",
                            action: "clipboard"
                        },
                        {
                            label: "Send SMS",
                            icon: "chat",
                            color: "#a6e3a1",
                            action: "sms"
                        },
                        {
                            label: "Browse Device",
                            icon: "folder_open",
                            color: "#f9e2af",
                            action: "browse"
                        }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        width: parent.width
                        height: 24
                        radius: 6
                        color: kdeActHover.hovered ? Qt.rgba(1, 1, 1, 0.09) : "transparent"

                        HoverHandler { id: kdeActHover }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            spacing: 8

                            Text {
                                text: modelData.icon
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 16
                                font.weight: Font.Black
                                font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                                color: modelData.color
                            }

                            Text {
                                text: modelData.label
                                Layout.fillWidth: true
                                font.family: "0xProto Nerd Font"
                                font.pixelSize: 10
                                font.bold: true
                                color: "#cdd6f4"
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const id = kdeSeg.deviceId
                                if (id === "") return
                                if (modelData.action === "ring") {
                                    Quickshell.execDetached(["kdeconnect-cli", "-d", id, "--ring"])
                                } else if (modelData.action === "file") {
                                    Quickshell.execDetached([
                                        "bash", "-c",
                                        "f=$(zenity --file-selection 2>/dev/null || kdialog --getopenfilename 2>/dev/null); [ -n \"$f\" ] && kdeconnect-cli -d \"$1\" --share \"$f\"",
                                        "_", id
                                    ])
                                } else if (modelData.action === "clipboard") {
                                    Quickshell.execDetached([
                                        "bash", "-c",
                                        "txt=$(wl-paste 2>/dev/null || xclip -o -selection clipboard 2>/dev/null); [ -n \"$txt\" ] && kdeconnect-cli -d \"$1\" --share-text \"$txt\"",
                                        "_", id
                                    ])
                                } else if (modelData.action === "sms") {
                                    Quickshell.execDetached(["kdeconnect-sms"])
                                } else if (modelData.action === "browse") {
                                    Quickshell.execDetached([
                                        "bash", "-c",
                                        "gdbus call --session --dest org.kde.kdeconnect --object-path /modules/kdeconnect/devices/$1/sftp --method org.kde.kdeconnect.device.sftp.mount >/dev/null 2>&1; sleep 0.4; xdg-open \"/run/user/$(id -u)/$1\"",
                                        "_", id
                                    ])
                                }
                            }
                        }
                    }
                }
            }

            // KDE Connect Settings Footer Action (Always Available)
            Rectangle {
                width: parent.width
                height: 24
                radius: 6
                color: kdeSetHover.hovered ? Qt.rgba(1, 1, 1, 0.09) : "transparent"

                HoverHandler { id: kdeSetHover }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    spacing: 8

                    Text {
                        text: "settings"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 16
                        font.weight: Font.Black
                        font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                        color: "#bac2de"
                    }

                    Text {
                        text: kdeSeg.deviceId !== "" ? "KDE Connect Settings" : "Pair / Open Settings"
                        Layout.fillWidth: true
                        font.family: "0xProto Nerd Font"
                        font.pixelSize: 10
                        font.bold: true
                        color: "#bac2de"
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Quickshell.execDetached(["kdeconnect-settings"])
                }
            }
        }
    }

    // 5. Laptop Battery Segment
    BarSegment {
        id: batSeg
        padX: 5
        visible: UPower.displayDevice.percentage > 0
        property int pct: Math.round(UPower.displayDevice.percentage * 100)
        property color batColor: !UPower.onBattery ? "#a6e3a1" : (pct <= 20 ? "#f38ba8" : "#cdd6f4")

        Text {
            text: !UPower.onBattery ? "battery_charging_full" : "battery_5_bar"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 18
            font.weight: Font.Black
            font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
            color: batSeg.batColor
        }
        Text {
            text: batSeg.pct + "%"
            font.family: "0xProto Nerd Font"
            font.pixelSize: 10
            font.bold: true
            color: batSeg.batColor
        }
    }

    // 6. Shutdown / Power Segment
    BarSegment {
        id: powerSeg
        padX: 5

        Text {
            text: "power_settings_new"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 18
            font.weight: Font.Black
            font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
            color: "#f38ba8"
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: powerDrop.pinned = !powerDrop.pinned
        }

        GlassDropdown {
            id: powerDrop
            anchorItem: powerSeg
            triggerHovered: powerSeg.hovered
            alignRight: true
            popupWidth: 165

            Repeater {
                model: [
                    { label: "Shutdown", icon: "power_settings_new", color: "#f38ba8", cmd: ["systemctl", "poweroff","--no-wall"] },
                    { label: "Reboot",   icon: "restart_alt",        color: "#fab387", cmd: ["systemctl", "reboot","--no-wall"] },
                    { label: "Suspend",  icon: "bedtime",            color: "#89b4fa", cmd: ["systemctl", "suspend"] },
                    { label: "Lock",     icon: "lock",               color: "#a6e3a1", cmd: ["qs", "ipc", "call", "lock", "lock"] }
                ]
                delegate: Rectangle {
                    required property var modelData
                    width: parent.width
                    height: 24
                    radius: 6
                    color: pwrHover.hovered ? Qt.rgba(1, 1, 1, 0.08) : "transparent"

                    HoverHandler { id: pwrHover }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 6
                        anchors.rightMargin: 6
                        spacing: 8

                        Text {
                            text: modelData.icon
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 17
                            font.weight: Font.Black
                            font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                            color: modelData.color
                        }
                        Text {
                            text: modelData.label
                            Layout.fillWidth: true
                            font.family: "0xProto Nerd Font"
                            font.pixelSize: 10
                            font.bold: true
                            color: "#cdd6f4"
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(modelData.cmd)
                    }
                }
            }
        }
    }
}
