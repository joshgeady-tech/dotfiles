import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Layouts

Row {
    id: centerRoot
    spacing: 8

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    // 1. Date & Time Section + Calendar Hover Dropdown
    GlassPill {
        id: datePill

        Text {
            text: "calendar_today"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 15
            color: "#89b4fa"
        }
        Text {
            text: Qt.formatDateTime(clock.date, "ddd dd MMM  HH:mm")
            font.family: "0xProto Nerd Font"
            font.pixelSize: 12
            font.bold: true
            color: "#cdd6f4"
        }

        HoverDropdown {
            anchorItem: datePill
            triggerHovered: datePill.hovered
            popupWidth: 250

            Text {
                text: Qt.formatDateTime(clock.date, "dddd, MMMM d, yyyy")
                font.family: "0xProto Nerd Font"
                font.pixelSize: 12
                font.bold: true
                color: "#89b4fa"
            }
            Text {
                text: "Time: " + Qt.formatDateTime(clock.date, "HH:mm:ss")
                font.family: "0xProto Nerd Font"
                font.pixelSize: 11
                color: "#bac2de"
            }

            Grid {
                columns: 7
                columnSpacing: 6
                rowSpacing: 4
                property int year: clock.date.getFullYear()
                property int month: clock.date.getMonth()
                property int today: clock.date.getDate()
                property int firstDay: new Date(year, month, 1).getDay()
                property int daysInMonth: new Date(year, month + 1, 0).getDate()

                Repeater {
                    model: ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"]
                    Text {
                        required property string modelData
                        width: 24
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        font.family: "0xProto Nerd Font"
                        font.pixelSize: 10
                        font.bold: true
                        color: "#a6adc8"
                    }
                }
                Repeater {
                    model: parent.firstDay + parent.daysInMonth
                    Rectangle {
                        required property int index
                        property int dayNum: index - parent.firstDay + 1
                        width: 24
                        height: 20
                        radius: 5
                        color: dayNum === parent.today ? "#89b4fa" : "transparent"

                        Text {
                            anchors.centerIn: parent
                            visible: parent.dayNum > 0
                            text: parent.dayNum
                            font.family: "0xProto Nerd Font"
                            font.pixelSize: 10
                            font.bold: parent.dayNum === parent.parent.today
                            color: parent.dayNum === parent.parent.today ? "#11111b" : "#cdd6f4"
                        }
                    }
                }
            }
        }
    }

    // 2. Media Player Section + Track Details & Controls Hover Dropdown
    GlassPill {
        id: mediaPill
        property var player: {
            const list = Mpris.players.values
            for (let i = 0; i < list.length; i++) {
                if (list[i].playbackState === MprisPlaybackState.Playing) return list[i]
            }
            return list.length > 0 ? list[0] : null
        }
        property bool isPlaying: player && player.playbackState === MprisPlaybackState.Playing

        Text {
            text: mediaPill.isPlaying ? "graphic_eq" : "music_note"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 16
            color: mediaPill.isPlaying ? "#cba6f7" : "#a6adc8"
        }
        Text {
            Layout.maximumWidth: 180
            elide: Text.ElideRight
            text: mediaPill.player && mediaPill.player.trackTitle !== ""
                ? mediaPill.player.trackTitle
                : "No media"
            font.family: "0xProto Nerd Font"
            font.pixelSize: 12
            color: "#cdd6f4"
        }

        HoverDropdown {
            anchorItem: mediaPill
            triggerHovered: mediaPill.hovered
            popupWidth: 280

            Row {
                spacing: 10
                Image {
                    width: 52
                    height: 52
                    fillMode: Image.PreserveAspectCrop
                    visible: mediaPill.player && mediaPill.player.trackArtUrl !== ""
                    source: mediaPill.player ? mediaPill.player.trackArtUrl : ""
                }
                Column {
                    width: 190
                    spacing: 3
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: mediaPill.player?.trackTitle || "Nothing Playing"
                        font.family: "0xProto Nerd Font"
                        font.pixelSize: 12
                        font.bold: true
                        color: "#cdd6f4"
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: mediaPill.player?.trackArtist || "Unknown Artist"
                        font.family: "0xProto Nerd Font"
                        font.pixelSize: 11
                        color: "#cba6f7"
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: mediaPill.player?.trackAlbum || ""
                        font.family: "0xProto Nerd Font"
                        font.pixelSize: 10
                        color: "#a6adc8"
                    }
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 22
                Text {
                    text: "skip_previous"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 22
                    color: "#cdd6f4"
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (mediaPill.player) mediaPill.player.previous()
                    }
                }
                Text {
                    text: mediaPill.isPlaying ? "pause_circle" : "play_circle"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 24
                    color: "#cba6f7"
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (mediaPill.player) mediaPill.player.togglePlaying()
                    }
                }
                Text {
                    text: "skip_next"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 22
                    color: "#cdd6f4"
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (mediaPill.player) mediaPill.player.next()
                    }
                }
            }
        }
    }

    // 3. Weather Section + Forecast Details Hover Dropdown
    GlassPill {
        id: weatherPill
        property string temp: "--°"
        property string city: "Loading..."
        property string desc: "Fetching weather"
        property string feelsLike: "--"
        property string humidity: "--"
        property string wind: "--"

        Process {
            id: weatherProc
            running: true
            command: ["curl", "-fsSL", "https://wttr.in/?format=j1"]
            stdout: StdioCollector {
                onStreamFinished: {
                    try {
                        const data = JSON.parse(this.text)
                        const cur = data.current_condition[0]
                        const area = data.nearest_area[0]
                        weatherPill.temp = cur.temp_C + "°C"
                        weatherPill.city = area.areaName[0].value
                        weatherPill.desc = cur.weatherDesc[0].value
                        weatherPill.feelsLike = cur.FeelsLikeC + "°C"
                        weatherPill.humidity = cur.humidity + "%"
                        weatherPill.wind = cur.windspeedKmph + " km/h"
                    } catch (e) {}
                }
            }
        }

        Timer {
            interval: 900000
            running: true
            repeat: true
            onTriggered: weatherProc.running = true
        }

        Text {
            text: "partly_cloudy_day"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 16
            color: "#f9e2af"
        }
        Text {
            text: weatherPill.temp
            font.family: "0xProto Nerd Font"
            font.pixelSize: 12
            color: "#cdd6f4"
        }

        HoverDropdown {
            anchorItem: weatherPill
            triggerHovered: weatherPill.hovered
            popupWidth: 230

            Text {
                text: weatherPill.city + " • " + weatherPill.temp
                font.family: "0xProto Nerd Font"
                font.pixelSize: 12
                font.bold: true
                color: "#f9e2af"
            }
            Text {
                text: weatherPill.desc
                font.family: "0xProto Nerd Font"
                font.pixelSize: 11
                color: "#cdd6f4"
            }
            Text {
                text: "Feels like: " + weatherPill.feelsLike + "\nHumidity:   " + weatherPill.humidity + "\nWind:       " + weatherPill.wind
                font.family: "0xProto Nerd Font"
                font.pixelSize: 11
                color: "#bac2de"
            }
        }
    }
}
