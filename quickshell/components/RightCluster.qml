import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts

Row {
    id: rightRoot
    spacing: 8

    PwObjectTracker {
        objects: [ Pipewire.defaultAudioSink ]
    }

    // 1. Wi-Fi Section
    GlassPill {
        id: wifiPill
        property string ssid: "Offline"

        Process {
            id: wifiProc
            running: true
            command: ["bash", "-c", "nmcli -t -f ACTIVE,SSID dev wifi | awk -F: '$1==\"yes\"{print $2; exit}'"]
            stdout: StdioCollector {
                onStreamFinished: {
                    const name = this.text.trim()
                    wifiPill.ssid = name !== "" ? name : "Offline"
                }
            }
        }

        Timer {
            interval: 5000
            running: true
            repeat: true
            onTriggered: wifiProc.running = true
        }

        Text {
            text: wifiPill.ssid !== "Offline" ? "wifi" : "wifi_off"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 16
            color: wifiPill.ssid !== "Offline" ? "#89b4fa" : "#6c7086"
        }
        Text {
            Layout.maximumWidth: 110
            elide: Text.ElideRight
            text: wifiPill.ssid
            font.family: "0xProto Nerd Font"
            font.pixelSize: 11
            color: "#cdd6f4"
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: Quickshell.execDetached(["bash", "-c", "$HOME/.config/waybar/wifi-menu.sh"])
        }
    }

    // 2. Bluetooth Section
    GlassPill {
        property bool btOn: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false

        Text {
            text: parent.btOn ? "bluetooth" : "bluetooth_disabled"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 16
            color: parent.btOn ? "#89b4fa" : "#6c7086"
        }
        Text {
            text: parent.btOn ? "On" : "Off"
            font.family: "0xProto Nerd Font"
            font.pixelSize: 11
            color: "#cdd6f4"
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: Quickshell.execDetached(["bash", "-c", "$HOME/.config/waybar/bluetooth-menu.sh"])
        }
    }

    // 3. Connected Bluetooth Device Battery Section (only shown when connected with battery)
    GlassPill {
        id: btDevPill
        property var activeDevice: {
            const list = Bluetooth.devices.values
            for (let i = 0; i < list.length; i++) {
                if (list[i].connected && list[i].batteryAvailable) return list[i]
            }
            return null
        }
        visible: activeDevice !== null

        Text {
            text: "headphones"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 16
            color: "#94e2d5"
        }
        Text {
            text: btDevPill.activeDevice
                ? Math.round(btDevPill.activeDevice.battery * 100) + "%"
                : ""
            font.family: "0xProto Nerd Font"
            font.pixelSize: 11
            color: "#94e2d5"
        }
    }

    // 4. Audio Section
    GlassPill {
        property var audio: Pipewire.defaultAudioSink?.audio
        property int vol: audio ? Math.round(audio.volume * 100) : 0

        Text {
            text: parent.audio?.muted ? "volume_off" : "volume_up"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 16
            color: parent.audio?.muted ? "#f38ba8" : "#cdd6f4"
        }
        Text {
            text: parent.vol + "%"
            font.family: "0xProto Nerd Font"
            font.pixelSize: 11
            color: "#cdd6f4"
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: if (parent.audio) parent.audio.muted = !parent.audio.muted
            onWheel: (wheel) => {
                if (!parent.audio) return
                const step = wheel.angleDelta.y > 0 ? 0.05 : -0.05
                parent.audio.volume = Math.max(0, Math.min(1.5, parent.audio.volume + step))
            }
        }
    }

    // 5. KDE Connect Section
    GlassPill {
        id: kdePill
        property string deviceId: ""
        property string label: "No phone"

        Process {
            id: kdeProc
            running: true
            command: [
                "bash", "-c",
                "line=$(kdeconnect-cli -a --id-name-only 2>/dev/null | head -n1); " +
                "[ -z \"$line\" ] && exit 0; " +
                "id=${line%%:*}; name=${line#*: }; " +
                "bat=$(gdbus call --session --dest org.kde.kdeconnect --object-path /modules/kdeconnect/devices/$id/battery --method org.freedesktop.DBus.Properties.Get org.kde.kdeconnect.device.battery charge 2>/dev/null | grep -oE '[0-9]+' | tail -n1); " +
                "echo \"$id|$name|$bat\""
            ]
            stdout: StdioCollector {
                onStreamFinished: {
                    const out = this.text.trim()
                    if (out === "") {
                        kdePill.deviceId = ""
                        kdePill.label = "No phone"
                    } else {
                        const parts = out.split("|")
                        kdePill.deviceId = parts[0] || ""
                        const name = parts[1] || "Phone"
                        const bat = parts[2] ? " " + parts[2] + "%" : ""
                        kdePill.label = name + bat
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
            text: kdePill.deviceId !== "" ? "smartphone" : "phonelink_off"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 16
            color: kdePill.deviceId !== "" ? "#f5c2e7" : "#6c7086"
        }
        Text {
            Layout.maximumWidth: 120
            elide: Text.ElideRight
            text: kdePill.label
            font.family: "0xProto Nerd Font"
            font.pixelSize: 11
            color: "#cdd6f4"
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (kdePill.deviceId !== "") {
                    Quickshell.execDetached(["kdeconnect-cli", "-d", kdePill.deviceId, "--ring"])
                } else {
                    Quickshell.execDetached(["kdeconnect-settings"])
                }
            }
        }
    }

    // 6. Battery Section
    GlassPill {
        visible: UPower.displayDevice.percentage > 0
        property int pct: Math.round(UPower.displayDevice.percentage * 100)
        property color batColor: !UPower.onBattery ? "#a6e3a1" : (pct <= 20 ? "#f38ba8" : "#cdd6f4")

        Text {
            text: !UPower.onBattery ? "battery_charging_full" : "battery_5_bar"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 16
            color: parent.batColor
        }
        Text {
            text: parent.pct + "%"
            font.family: "0xProto Nerd Font"
            font.pixelSize: 11
            color: parent.batColor
        }
    }
}
