import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Notifications
import QtQuick
import QtQuick.Layouts

Row {
    id: centerRoot
    spacing: 2
    readonly property bool anyOpen: centerDrop.visible

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    NotificationServer {
        id: notifServer
        keepOnReload: true
        onNotification: (notification) => {
            notification.tracked = true
        }
    }

    function formatTime(sec) {
        if (!sec || sec < 0) return "0:00"
        const s = Math.floor(sec)
        const mins = Math.floor(s / 60)
        const rem = s % 60
        return mins + ":" + (rem < 10 ? "0" + rem : rem)
    }

    // Unified Center Segment: Reduced Title + Audio Visualizer + Clock
    BarSegment {
        id: centerSeg
        padX: 6
        property var player: {
            const list = Mpris.players.values
            for (let i = 0; i < list.length; i++) {
                if (list[i].playbackState === MprisPlaybackState.Playing) return list[i]
            }
            return list.length > 0 ? list[0] : null
        }
        property bool isPlaying: player && player.playbackState === MprisPlaybackState.Playing

        Timer {
            interval: 1000
            running: centerDrop.visible && centerSeg.isPlaying
            repeat: true
            onTriggered: if (centerSeg.player) centerSeg.player.positionChanged()
        }

        // Album Art or Bold Music Icon
        Rectangle {
            width: 15
            height: 15
            radius: 3
            clip: true
            color: Qt.rgba(1, 1, 1, 0.08)

            Image {
                anchors.fill: parent
                fillMode: Image.PreserveAspectCrop
                visible: centerSeg.player && centerSeg.player.trackArtUrl !== ""
                source: centerSeg.player ? centerSeg.player.trackArtUrl : ""
            }

            Text {
                anchors.centerIn: parent
                visible: !centerSeg.player || centerSeg.player.trackArtUrl === ""
                text: "music_note"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 13
                font.weight: Font.Bold
                color: centerSeg.isPlaying ? "#cba6f7" : "#7f849c"
            }
        }

        // Reduced Song Title
        Text {
            Layout.maximumWidth: 96
            elide: Text.ElideRight
            text: centerSeg.player && centerSeg.player.trackTitle !== ""
                ? centerSeg.player.trackTitle
                : "Idle"
            font.family: "0xProto Nerd Font"
            font.pixelSize: 10
            font.bold: true
            color: "#cdd6f4"
        }

        // Animated Audio Visualizer
        Row {
            height: 16
            spacing: 2

            Repeater {
                model: [
                    { minH: 4, maxH: 13, dur: 250 },
                    { minH: 5, maxH: 15, dur: 185 },
                    { minH: 3, maxH: 12, dur: 300 },
                    { minH: 5, maxH: 14, dur: 215 }
                ]
                delegate: Rectangle {
                    required property var modelData
                    width: 2
                    radius: 1
                    y: (16 - height) / 2
                    color: centerSeg.isPlaying ? "#cba6f7" : "#6c7086"
                    height: centerSeg.isPlaying ? modelData.maxH : 4

                    SequentialAnimation on height {
                        running: centerSeg.isPlaying
                        loops: Animation.Infinite
                        NumberAnimation {
                            from: modelData.minH
                            to: modelData.maxH
                            duration: modelData.dur
                            easing.type: Easing.InOutSine
                        }
                        NumberAnimation {
                            from: modelData.maxH
                            to: modelData.minH
                            duration: modelData.dur
                            easing.type: Easing.InOutSine
                        }
                    }
                }
            }
        }

        Text {
            text: "•"
            font.pixelSize: 9
            color: Qt.rgba(1, 1, 1, 0.24)
        }

        // Compact Clock
        Text {
            text: Qt.formatDateTime(clock.date, "HH:mm")
            font.family: "0xProto Nerd Font"
            font.pixelSize: 10
            font.bold: true
            color: "#cdd6f4"
        }

        // Weather Fetcher (populates the unified dropdown)
        property string temp: "--°"
        property string city: "Loading..."
        property string desc: "Fetching weather"
        property string feelsLike: "--"
        property string humidity: "--"
        property string wind: "--"
        property string highLow: "-- / --"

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
                        const day = data.weather[0]
                        centerSeg.temp = cur.temp_C + "°C"
                        centerSeg.city = area.areaName[0].value
                        centerSeg.desc = cur.weatherDesc[0].value
                        centerSeg.feelsLike = cur.FeelsLikeC + "°C"
                        centerSeg.humidity = cur.humidity + "%"
                        centerSeg.wind = cur.windspeedKmph + " km/h"
                        centerSeg.highLow = day.maxtempC + "° / " + day.mintempC + "°"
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

        // Unified Dashboard Hover Dropdown
        GlassDropdown {
            id: centerDrop
            anchorItem: centerSeg
            triggerHovered: centerSeg.hovered
            popupWidth: 500

            RowLayout {
                width: parent.width
                spacing: 12

                // LEFT COLUMN: Detailed Media Player + Detailed Weather
                Column {
                    Layout.preferredWidth: 235
                    Layout.alignment: Qt.AlignTop
                    spacing: 10

                    // 1. Detailed Media Player
                    Rectangle {
                        width: parent.width
                        height: mediaCol.implicitHeight + 16
                        radius: 8
                        color: Qt.rgba(1, 1, 1, 0.04)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.07)

                        Column {
                            id: mediaCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 8
                            spacing: 8

                            Row {
                                width: parent.width
                                spacing: 10

                                Rectangle {
                                    width: 50
                                    height: 50
                                    radius: 6
                                    clip: true
                                    color: Qt.rgba(1, 1, 1, 0.08)

                                    Image {
                                        anchors.fill: parent
                                        fillMode: Image.PreserveAspectCrop
                                        visible: centerSeg.player && centerSeg.player.trackArtUrl !== ""
                                        source: centerSeg.player ? centerSeg.player.trackArtUrl : ""
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: !centerSeg.player || centerSeg.player.trackArtUrl === ""
                                        text: "album"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 24
                                        font.weight: Font.Bold
                                        color: "#cba6f7"
                                    }
                                }

                                Column {
                                    width: parent.width - 60
                                    spacing: 2
                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: centerSeg.player?.trackTitle || "Nothing Playing"
                                        font.family: "0xProto Nerd Font"
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: "#cdd6f4"
                                    }
                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: centerSeg.player?.trackArtist || "Unknown Artist"
                                        font.family: "0xProto Nerd Font"
                                        font.pixelSize: 10
                                        color: "#cba6f7"
                                    }
                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: centerSeg.player?.trackAlbum || ""
                                        font.family: "0xProto Nerd Font"
                                        font.pixelSize: 9
                                        color: "#7f849c"
                                    }
                                }
                            }

                            // Track Progress Bar
                            Column {
                                width: parent.width
                                spacing: 3
                                visible: centerSeg.player && centerSeg.player.length > 0

                                Rectangle {
                                    id: progBg
                                    width: parent.width
                                    height: 4
                                    radius: 2
                                    color: Qt.rgba(1, 1, 1, 0.12)

                                    Rectangle {
                                        height: parent.height
                                        radius: 2
                                        color: "#cba6f7"
                                        width: centerSeg.player && centerSeg.player.length > 0
                                            ? Math.max(0, Math.min(parent.width, parent.width * (centerSeg.player.position / centerSeg.player.length)))
                                            : 0
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: (mouse) => {
                                            if (centerSeg.player && centerSeg.player.canSeek && centerSeg.player.length > 0) {
                                                centerSeg.player.position = (mouse.x / progBg.width) * centerSeg.player.length
                                            }
                                        }
                                    }
                                }

                                RowLayout {
                                    width: parent.width
                                    Text {
                                        text: centerRoot.formatTime(centerSeg.player?.position || 0)
                                        font.family: "0xProto Nerd Font"
                                        font.pixelSize: 8
                                        color: "#7f849c"
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: centerRoot.formatTime(centerSeg.player?.length || 0)
                                        font.family: "0xProto Nerd Font"
                                        font.pixelSize: 8
                                        color: "#7f849c"
                                    }
                                }
                            }

                            // Playback Controls
                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 22
                                Text {
                                    text: "skip_previous"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 20
                                    font.weight: Font.Bold
                                    color: "#cdd6f4"
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (centerSeg.player) centerSeg.player.previous()
                                    }
                                }
                                Text {
                                    text: centerSeg.isPlaying ? "pause_circle" : "play_circle"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 24
                                    font.weight: Font.Bold
                                    color: "#cba6f7"
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (centerSeg.player) centerSeg.player.togglePlaying()
                                    }
                                }
                                Text {
                                    text: "skip_next"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 20
                                    font.weight: Font.Bold
                                    color: "#cdd6f4"
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (centerSeg.player) centerSeg.player.next()
                                    }
                                }
                            }
                        }
                    }

                    // 2. Detailed Weather Report
                    Rectangle {
                        width: parent.width
                        height: weatherCol.implicitHeight + 16
                        radius: 8
                        color: Qt.rgba(1, 1, 1, 0.04)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.07)

                        Column {
                            id: weatherCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 8
                            spacing: 6

                            RowLayout {
                                width: parent.width
                                Text {
                                    text: "partly_cloudy_day"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 20
                                    font.weight: Font.Bold
                                    color: "#f9e2af"
                                }
                                Column {
                                    Layout.fillWidth: true
                                    Text {
                                        text: centerSeg.city
                                        font.family: "0xProto Nerd Font"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: "#cdd6f4"
                                    }
                                    Text {
                                        text: centerSeg.desc
                                        font.family: "0xProto Nerd Font"
                                        font.pixelSize: 9
                                        color: "#a6adc8"
                                    }
                                }
                                Text {
                                    text: centerSeg.temp
                                    font.family: "0xProto Nerd Font"
                                    font.pixelSize: 14
                                    font.bold: true
                                    color: "#f9e2af"
                                }
                            }

                            Grid {
                                columns: 2
                                columnSpacing: 16
                                rowSpacing: 3
                                Text {
                                    text: "H/L:   " + centerSeg.highLow
                                    font.family: "0xProto Nerd Font"
                                    font.pixelSize: 9
                                    color: "#bac2de"
                                }
                                Text {
                                    text: "Feels: " + centerSeg.feelsLike
                                    font.family: "0xProto Nerd Font"
                                    font.pixelSize: 9
                                    color: "#bac2de"
                                }
                                Text {
                                    text: "Hum:   " + centerSeg.humidity
                                    font.family: "0xProto Nerd Font"
                                    font.pixelSize: 9
                                    color: "#bac2de"
                                }
                                Text {
                                    text: "Wind:  " + centerSeg.wind
                                    font.family: "0xProto Nerd Font"
                                    font.pixelSize: 9
                                    color: "#bac2de"
                                }
                            }
                        }
                    }
                }

                // Vertical Hairline Divider
                Rectangle {
                    implicitWidth: 1
                    Layout.fillHeight: true
                    color: Qt.rgba(1, 1, 1, 0.09)
                }

                // RIGHT COLUMN: Calendar + Notifications
                Column {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    spacing: 10

                    // 3. Calendar
                    Rectangle {
                        width: parent.width
                        height: calCol.implicitHeight + 16
                        radius: 8
                        color: Qt.rgba(1, 1, 1, 0.04)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.07)

                        Column {
                            id: calCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 8
                            spacing: 6

                            RowLayout {
                                width: parent.width
                                Text {
                                    text: Qt.formatDateTime(clock.date, "MMMM yyyy")
                                    font.family: "0xProto Nerd Font"
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: "#89b4fa"
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: Qt.formatDateTime(clock.date, "ddd, MMM d")
                                    font.family: "0xProto Nerd Font"
                                    font.pixelSize: 9
                                    color: "#a6adc8"
                                }
                            }

                            Grid {
                                id: calGrid
                                columns: 7
                                columnSpacing: 5
                                rowSpacing: 3
                                anchors.horizontalCenter: parent.horizontalCenter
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
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: "#7f849c"
                                    }
                                }
                                Repeater {
                                    model: calGrid.firstDay + calGrid.daysInMonth
                                    Rectangle {
                                        required property int index
                                        property int dayNum: index - calGrid.firstDay + 1
                                        width: 24
                                        height: 17
                                        radius: 4
                                        color: dayNum === calGrid.today ? "#89b4fa" : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            visible: parent.dayNum > 0
                                            text: parent.dayNum
                                            font.family: "0xProto Nerd Font"
                                            font.pixelSize: 9
                                            font.bold: parent.dayNum === calGrid.today
                                            color: parent.dayNum === calGrid.today ? "#11111b" : "#cdd6f4"
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 4. Notifications
                    Rectangle {
                        width: parent.width
                        height: notifCol.implicitHeight + 16
                        radius: 8
                        color: Qt.rgba(1, 1, 1, 0.04)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.07)

                        Column {
                            id: notifCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 8
                            spacing: 6

                            RowLayout {
                                width: parent.width
                                Text {
                                    text: "notifications"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 15
                                    font.weight: Font.Bold
                                    color: "#89b4fa"
                                }
                                Text {
                                    text: "Notifications (" + notifServer.trackedNotifications.values.length + ")"
                                    Layout.fillWidth: true
                                    font.family: "0xProto Nerd Font"
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: "#cdd6f4"
                                }
                                Text {
                                    visible: notifServer.trackedNotifications.values.length > 0
                                    text: "Clear"
                                    font.family: "0xProto Nerd Font"
                                    font.pixelSize: 9
                                    color: "#f38ba8"
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            const list = notifServer.trackedNotifications.values.slice()
                                            for (let i = 0; i < list.length; i++) {
                                                list[i].dismiss()
                                            }
                                        }
                                    }
                                }
                            }

                            Text {
                                visible: notifServer.trackedNotifications.values.length === 0
                                text: "All caught up"
                                font.family: "0xProto Nerd Font"
                                font.pixelSize: 9
                                color: "#6c7086"
                            }

                            Repeater {
                                model: notifServer.trackedNotifications.values.slice(0, 4)
                                delegate: Rectangle {
                                    required property var modelData
                                    width: parent.width
                                    height: nRow.implicitHeight + 8
                                    radius: 6
                                    color: Qt.rgba(1, 1, 1, 0.05)

                                    RowLayout {
                                        id: nRow
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.margins: 4
                                        spacing: 6

                                        Column {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text {
                                                width: parent.width
                                                elide: Text.ElideRight
                                                text: modelData.summary || modelData.appName || "Notification"
                                                font.family: "0xProto Nerd Font"
                                                font.pixelSize: 9
                                                font.bold: true
                                                color: "#cdd6f4"
                                            }
                                            Text {
                                                visible: modelData.body !== ""
                                                width: parent.width
                                                elide: Text.ElideRight
                                                text: modelData.body
                                                font.family: "0xProto Nerd Font"
                                                font.pixelSize: 8
                                                color: "#a6adc8"
                                            }
                                        }

                                        Text {
                                            text: "close"
                                            font.family: "Material Symbols Rounded"
                                            font.pixelSize: 13
                                            font.weight: Font.Bold
                                            color: "#7f849c"
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: modelData.dismiss()
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
