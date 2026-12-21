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
    readonly property bool anyOpen: wifiDrop.visible || btDrop.visible || powerDrop.visible

    PwObjectTracker {
        objects: [ Pipewire.defaultAudioSink ]
    }

    // 1. Wi-Fi Segment (locks to connected icon whenever an active Wi-Fi connection exists)
    BarSegment {
        id: wifiSeg
        padX: 5
        property bool wifiEnabled: true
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
                "active=$(nmcli -t -f TYPE,STATE,CONNECTION connection show --active | awk -F: '$1==\"802-11-wireless\" && $2==\"activated\"{print $3; exit}'); " +
                "echo \"ACTIVE:$active\"; " +
                "echo \"RADIO:$(nmcli radio wifi)\"; " +
                "nmcli -t -f NAME connection show | sed 's/^/SAVED:/'; " +
                "nmcli -t -f IN-USE,SIGNAL,SECURITY,SSID device wifi list | sed 's/^/NET:/'"
            ]
            stdout: StdioCollector {
                onStreamFinished: {
                    const lines = this.text.split("\n")
                    let activeConn = ""
                    let enabled = true
                    let saved = []
                    let nets = []
                    let seen = {}
                    let scanActive = ""

                    for (let i = 0; i < lines.length; i++) {
                        const line = lines[i]
                        if (line.startsWith("ACTIVE:")) {
                            activeConn = line.slice(7).trim()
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
                    wifiSeg.activeSsid = enabled ? (activeConn !== "" ? activeConn : scanActive) : ""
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
            text: !wifiSeg.wifiEnabled ? "wifi_off" : (wifiSeg.activeSsid !== "" ? "wifi" : "wifi_find")
            font.family: "Material Symbols Rounded"
            font.pixelSize: 16
            font.weight: Font.Bold
            color: wifiSeg.wifiEnabled && wifiSeg.activeSsid !== "" ? "#89b4fa" : "#7f849c"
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
                    text: wifiSeg.activeSsid !== "" ? wifiSeg.activeSsid : (wifiSeg.wifiEnabled ? "Wi-Fi" : "Wi-Fi Off")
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
                    font.pixelSize: 15
                    font.weight: Font.Bold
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
                        font.pixelSize: 15
                        font.weight: Font.Bold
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
                            font.pixelSize: 14
                            font.weight: Font.Bold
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
                            font.pixelSize: 12
                            font.weight: Font.Bold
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
            font.pixelSize: 16
            font.weight: Font.Bold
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
                    font.pixelSize: 15
                    font.weight: Font.Bold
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
                            font.pixelSize: 14
                            font.weight: Font.Bold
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
                            font.pixelSize: 14
                            font.weight: Font.Bold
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
            font.pixelSize: 16
            font.weight: Font.Bold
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

    // 4. KDE Connect Segment
    BarSegment {
        id: kdeSeg
        padX: 5
        property string deviceId: ""
        property string bat: ""

        Process {
            id: kdeProc
            running: true
            command: [
                "bash", "-c",
                "id=$(kdeconnect-cli -a --id-only 2>/dev/null | head -n1); " +
                "[ -z \"$id\" ] && exit 0; " +
                "bat=$(gdbus call --session --dest org.kde.kdeconnect --object-path /modules/kdeconnect/devices/$id/battery --method org.freedesktop.DBus.Properties.Get org.kde.kdeconnect.device.battery charge 2>/dev/null | grep -oE '[0-9]+' | tail -n1); " +
                "echo \"$id|$bat\""
            ]
            stdout: StdioCollector {
                onStreamFinished: {
                    const out = this.text.trim()
                    if (out === "") {
                        kdeSeg.deviceId = ""
                        kdeSeg.bat = ""
                    } else {
                        const parts = out.split("|")
                        kdeSeg.deviceId = parts[0] || ""
                        kdeSeg.bat = parts[1] ? parts[1] + "%" : ""
                    }
                }
            }
        }

        Timer {
            interval: 15000
            running: true
            repeat: true
            onTriggered: kdeProc.running = true
        }

        Text {
            text: kdeSeg.deviceId !== "" ? "smartphone" : "phonelink_off"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 16
            font.weight: Font.Bold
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
                if (kdeSeg.deviceId !== "") {
                    Quickshell.execDetached(["kdeconnect-cli", "-d", kdeSeg.deviceId, "--ring"])
                } else {
                    Quickshell.execDetached(["kdeconnect-settings"])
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
            font.pixelSize: 16
            font.weight: Font.Bold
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
            font.pixelSize: 16
            font.weight: Font.Bold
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
                    { label: "Shutdown", icon: "power_settings_new", color: "#f38ba8", cmd: ["systemctl", "poweroff"] },
                    { label: "Reboot",   icon: "restart_alt",        color: "#fab387", cmd: ["systemctl", "reboot"] },
                    { label: "Suspend",  icon: "bedtime",            color: "#89b4fa", cmd: ["systemctl", "suspend"] },
                    { label: "Lock",     icon: "lock",               color: "#a6e3a1", cmd: ["loginctl", "lock-session"] }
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
                            font.pixelSize: 15
                            font.weight: Font.Bold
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
