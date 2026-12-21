import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Notifications
import QtQuick
import QtQuick.Layouts

RowLayout {
    id: centerRoot
    spacing: 2
    readonly property bool anyOpen: centerDrop.visible
    property int activeTab: 0
    property int monthOffset: 0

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

    property var notifList: {
        const vals = notifServer.trackedNotifications.values
        let out = []
        for (let i = 0; i < vals.length && i < 5; i++) out.push(vals[i])
        return out
    }

    function formatTime(sec) {
        if (!sec || sec < 0) return "0:00"
        const s = Math.floor(sec)
        const mins = Math.floor(s / 60)
        const rem = s % 60
        return mins + ":" + (rem < 10 ? "0" + rem : rem)
    }

    // Widened Center Segment: Cover Art + Song Title + Clear 7-Bar Visualizer + Clock
    BarSegment {
        id: centerSeg
        padX: 10
        Layout.minimumWidth: 255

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
            running: centerDrop.visible && centerRoot.activeTab === 0 && centerSeg.isPlaying
            repeat: true
            onTriggered: if (centerSeg.player) centerSeg.player.positionChanged()
        }

        // Album Art or Bold Music Icon
        Rectangle {
            width: 16
            height: 16
            radius: 4
            clip: true
            color: Qt.rgba(1, 1, 1, 0.12)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.22)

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
                font.pixelSize: 14
                font.weight: Font.Black
                font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                color: centerSeg.isPlaying ? "#cba6f7" : "#9399b2"
            }
        }

        // Song Title with Comfortable Width
        Text {
            Layout.fillWidth: true
            Layout.minimumWidth: 95
            Layout.maximumWidth: 150
            elide: Text.ElideRight
            text: centerSeg.player && centerSeg.player.trackTitle !== ""
                ? centerSeg.player.trackTitle
                : "Idle"
            font.family: "0xProto Nerd Font"
            font.pixelSize: 10
            font.bold: true
            color: "#eef2ff"
        }

        // Clear 7-Bar Recessed Glass Audio Visualizer
        Rectangle {
            implicitWidth: visRow.implicitWidth + 10
            implicitHeight: 17
            radius: 6
            color: Qt.rgba(1, 1, 1, 0.08)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.14)

            Row {
                id: visRow
                anchors.centerIn: parent
                height: 13
                spacing: 3

                Repeater {
                    model: [
                        { minH: 3, maxH: 9,  dur: 270, col: "#89b4fa" },
                        { minH: 4, maxH: 12, dur: 205, col: "#b4befe" },
                        { minH: 5, maxH: 13, dur: 175, col: "#cba6f7" },
                        { minH: 3, maxH: 11, dur: 240, col: "#f5c2e7" },
                        { minH: 5, maxH: 13, dur: 190, col: "#cba6f7" },
                        { minH: 4, maxH: 11, dur: 225, col: "#b4befe" },
                        { minH: 3, maxH: 8,  dur: 285, col: "#89b4fa" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        width: 2.5
                        radius: 1.5
                        y: (13 - height) / 2
                        color: centerSeg.isPlaying ? modelData.col : Qt.rgba(1, 1, 1, 0.32)
                        height: centerSeg.isPlaying ? modelData.maxH : 3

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
        }

        Text {
            text: "•"
            font.pixelSize: 9
            color: Qt.rgba(1, 1, 1, 0.30)
        }

        // Compact Clock + Unread Notification Dot
        Text {
            text: Qt.formatDateTime(clock.date, "HH:mm")
            font.family: "0xProto Nerd Font"
            font.pixelSize: 10
            font.bold: true
            color: "#eef2ff"
        }

        Rectangle {
            visible: notifServer.trackedNotifications.values.length > 0
            width: 5
            height: 5
            radius: 3
            color: "#89b4fa"
        }

        // Weather Fetcher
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

        // Tabbed Liquid-Glass Center Dropdown
        GlassDropdown {
            id: centerDrop
            anchorItem: centerSeg
            triggerHovered: centerSeg.hovered
            popupWidth: 330

            // Segmented Liquid-Glass Tab Strip
            Rectangle {
                width: parent.width
                height: 28
                radius: 9
                color: Qt.rgba(1, 1, 1, 0.06)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.14)

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 3
                    spacing: 3

                    Repeater {
                        model: [
                            { icon: "music_note",        label: "Media",    badge: 0 },
                            { icon: "calendar_month",    label: "Calendar", badge: 0 },
                            { icon: "partly_cloudy_day", label: "Weather",  badge: 0 },
                            { icon: "notifications",     label: "Notifs",   badge: notifServer.trackedNotifications.values.length }
                        ]
                        delegate: Rectangle {
                            id: tabBtn
                            required property var modelData
                            required property int index
                            property bool isSelected: centerRoot.activeTab === index

                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 6
                            color: isSelected
                                ? Qt.rgba(1, 1, 1, 0.16)
                                : (tabHover.hovered ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
                            border.width: isSelected ? 1 : 0
                            border.color: Qt.rgba(1, 1, 1, 0.28)

                            Behavior on color { ColorAnimation { duration: 120 } }

                            HoverHandler { id: tabHover }

                            Row {
                                anchors.centerIn: parent
                                spacing: 4

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: tabBtn.modelData.icon
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 15
                                    font.weight: Font.Black
                                    font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                                    color: tabBtn.isSelected ? "#cba6f7" : "#9399b2"
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: tabBtn.modelData.label
                                    font.family: "0xProto Nerd Font"
                                    font.pixelSize: 9
                                    font.bold: tabBtn.isSelected
                                    color: tabBtn.isSelected ? "#eef2ff" : "#9399b2"
                                }

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: tabBtn.modelData.badge > 0
                                    width: 13
                                    height: 13
                                    radius: 7
                                    color: "#89b4fa"

                                    Text {
                                        anchors.centerIn: parent
                                        text: tabBtn.modelData.badge
                                        font.family: "0xProto Nerd Font"
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: "#11111b"
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: centerRoot.activeTab = tabBtn.index
                            }
                        }
                    }
                }
            }

            // TAB 0: Rich Ambient Album-Art Liquid-Glass Media Player
            Rectangle {
                visible: centerRoot.activeTab === 0
                width: parent.width
                height: mediaHeroCol.implicitHeight + 22
                radius: 11
                clip: true
                color: Qt.rgba(1, 1, 1, 0.05)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.20)

                // Ambient Album Cover Backdrop
                Image {
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    visible: centerSeg.player && centerSeg.player.trackArtUrl !== ""
                    source: centerSeg.player ? centerSeg.player.trackArtUrl : ""
                    opacity: 0.28
                }

                // Liquid-Glass Gradient Scrim
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(0.14, 0.12, 0.24, 0.42) }
                        GradientStop { position: 0.55; color: Qt.rgba(0.08, 0.09, 0.15, 0.72) }
                        GradientStop { position: 1.0; color: Qt.rgba(0.06, 0.07, 0.12, 0.88) }
                    }
                }

                // Top Specular Highlight
                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 1
                    color: Qt.rgba(1, 1, 1, 0.28)
                }

                Column {
                    id: mediaHeroCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 11
                    spacing: 10

                    // Cover Art + Track Metadata + Source Badge
                    RowLayout {
                        width: parent.width
                        spacing: 11

                        Rectangle {
                            width: 64
                            height: 64
                            radius: 9
                            clip: true
                            color: Qt.rgba(1, 1, 1, 0.10)
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.28)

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
                                font.pixelSize: 30
                                font.weight: Font.Black
                                font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                                color: "#cba6f7"
                            }
                        }

                        Column {
                            Layout.fillWidth: true
                            spacing: 3

                            // Source Player Pill
                            Rectangle {
                                implicitWidth: srcRow.implicitWidth + 10
                                implicitHeight: 16
                                radius: 5
                                color: Qt.rgba(1, 1, 1, 0.10)
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.18)

                                Row {
                                    id: srcRow
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 5
                                        height: 5
                                        radius: 3
                                        color: centerSeg.isPlaying ? "#a6e3a1" : "#cba6f7"
                                    }
                                    Text {
                                        text: centerSeg.player?.identity || "Media"
                                        font.family: "0xProto Nerd Font"
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: "#cdd6f4"
                                    }
                                }
                            }

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: centerSeg.player?.trackTitle || "Nothing Playing"
                                font.family: "0xProto Nerd Font"
                                font.pixelSize: 12
                                font.bold: true
                                color: "#ffffff"
                            }
                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: centerSeg.player?.trackArtist || "Unknown Artist"
                                font.family: "0xProto Nerd Font"
                                font.pixelSize: 10
                                font.bold: true
                                color: "#cba6f7"
                            }
                            Text {
                                visible: (centerSeg.player?.trackAlbum || "") !== ""
                                width: parent.width
                                elide: Text.ElideRight
                                text: centerSeg.player?.trackAlbum || ""
                                font.family: "0xProto Nerd Font"
                                font.pixelSize: 9
                                color: "#a6adc8"
                            }
                        }
                    }

                    // Glowing Gradient Scrubber + Playhead Thumb
                    Column {
                        width: parent.width
                        spacing: 4
                        visible: centerSeg.player && centerSeg.player.length > 0

                        Item {
                            id: progArea
                            width: parent.width
                            height: 12

                            property real ratio: centerSeg.player && centerSeg.player.length > 0
                                ? Math.max(0, Math.min(1, centerSeg.player.position / centerSeg.player.length))
                                : 0

                            Rectangle {
                                id: progBg
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: 5
                                radius: 2.5
                                color: Qt.rgba(1, 1, 1, 0.14)
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.12)

                                Rectangle {
                                    height: parent.height
                                    radius: 2.5
                                    width: parent.width * progArea.ratio
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: "#89b4fa" }
                                        GradientStop { position: 1.0; color: "#cba6f7" }
                                    }
                                }
                            }

                            // Glowing Playhead Thumb
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                x: Math.max(0, Math.min(progArea.width - width, (progArea.width * progArea.ratio) - (width / 2)))
                                width: progHover.hovered ? 12 : 10
                                height: progHover.hovered ? 12 : 10
                                radius: 6
                                color: "#ffffff"
                                border.width: 2
                                border.color: "#cba6f7"

                                Behavior on width { NumberAnimation { duration: 100 } }
                                Behavior on height { NumberAnimation { duration: 100 } }
                            }

                            HoverHandler { id: progHover }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: (mouse) => {
                                    if (centerSeg.player && centerSeg.player.canSeek && centerSeg.player.length > 0) {
                                        centerSeg.player.position = (mouse.x / progArea.width) * centerSeg.player.length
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
                                font.bold: true
                                color: "#bac2de"
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: centerRoot.formatTime(centerSeg.player?.length || 0)
                                font.family: "0xProto Nerd Font"
                                font.pixelSize: 8
                                color: "#9399b2"
                            }
                        }
                    }

                    // Tactile Liquid-Glass Transport Row
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 16

                        // Previous Pill
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 30
                            height: 28
                            radius: 9
                            color: prevHover.hovered ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.18)

                            HoverHandler { id: prevHover }

                            Text {
                                anchors.centerIn: parent
                                text: "skip_previous"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 19
                                font.weight: Font.Black
                                font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                                color: "#eef2ff"
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: if (centerSeg.player) centerSeg.player.previous()
                            }
                        }

                        // Elevated Frosted Play / Pause Button
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 38
                            height: 36
                            radius: 12
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.36)

                            gradient: Gradient {
                                GradientStop {
                                    position: 0.0
                                    color: playHover.hovered ? Qt.rgba(0.84, 0.72, 0.99, 0.55) : Qt.rgba(0.80, 0.65, 0.97, 0.40)
                                }
                                GradientStop {
                                    position: 1.0
                                    color: playHover.hovered ? Qt.rgba(0.58, 0.74, 0.99, 0.45) : Qt.rgba(0.54, 0.71, 0.98, 0.30)
                                }
                            }

                            HoverHandler { id: playHover }

                            Text {
                                anchors.centerIn: parent
                                text: centerSeg.isPlaying ? "pause" : "play_arrow"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 23
                                font.weight: Font.Black
                                font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                                color: "#ffffff"
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: if (centerSeg.player) centerSeg.player.togglePlaying()
                            }
                        }

                        // Next Pill
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 30
                            height: 28
                            radius: 9
                            color: nextHover.hovered ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.18)

                            HoverHandler { id: nextHover }

                            Text {
                                anchors.centerIn: parent
                                text: "skip_next"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 19
                                font.weight: Font.Black
                                font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                                color: "#eef2ff"
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: if (centerSeg.player) centerSeg.player.next()
                            }
                        }
                    }
                }
            }

            // TAB 1: Interactive Calendar
            Column {
                visible: centerRoot.activeTab === 1
                width: parent.width
                spacing: 6

                RowLayout {
                    width: parent.width
                    Text {
                        text: "chevron_left"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 19
                        font.weight: Font.Black
                        font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                        color: "#bac2de"
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: centerRoot.monthOffset -= 1
                        }
                    }
                    Text {
                        text: Qt.formatDateTime(calGrid.displayDate, "MMMM yyyy")
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        font.family: "0xProto Nerd Font"
                        font.pixelSize: 11
                        font.bold: true
                        color: "#89b4fa"
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: centerRoot.monthOffset = 0
                        }
                    }
                    Text {
                        text: "chevron_right"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 19
                        font.weight: Font.Black
                        font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                        color: "#bac2de"
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: centerRoot.monthOffset += 1
                        }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDateTime(clock.date, "dddd, MMM d • HH:mm:ss")
                    font.family: "0xProto Nerd Font"
                    font.pixelSize: 9
                    color: "#bac2de"
                }

                Grid {
                    id: calGrid
                    columns: 7
                    columnSpacing: 10
                    rowSpacing: 4
                    anchors.horizontalCenter: parent.horizontalCenter
                    property date displayDate: new Date(clock.date.getFullYear(), clock.date.getMonth() + centerRoot.monthOffset, 1)
                    property int year: displayDate.getFullYear()
                    property int month: displayDate.getMonth()
                    property bool isCurrentMonth: year === clock.date.getFullYear() && month === clock.date.getMonth()
                    property int today: clock.date.getDate()
                    property int firstDay: new Date(year, month, 1).getDay()
                    property int daysInMonth: new Date(year, month + 1, 0).getDate()

                    Repeater {
                        model: ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"]
                        Text {
                            required property string modelData
                            width: 28
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData
                            font.family: "0xProto Nerd Font"
                            font.pixelSize: 9
                            font.bold: true
                            color: "#9399b2"
                        }
                    }
                    Repeater {
                        model: calGrid.firstDay + calGrid.daysInMonth
                        Rectangle {
                            id: dayCell
                            required property int index
                            property int dayNum: index - calGrid.firstDay + 1
                            property bool isToday: calGrid.isCurrentMonth && dayNum === calGrid.today
                            width: 28
                            height: 19
                            radius: 5
                            color: isToday ? "#89b4fa" : "transparent"

                            Text {
                                anchors.centerIn: parent
                                visible: dayCell.dayNum > 0
                                text: dayCell.dayNum
                                font.family: "0xProto Nerd Font"
                                font.pixelSize: 10
                                font.bold: dayCell.isToday
                                color: dayCell.isToday ? "#11111b" : "#eef2ff"
                            }
                        }
                    }
                }
            }

            // TAB 2: Detailed Weather Report
            Column {
                visible: centerRoot.activeTab === 2
                width: parent.width
                spacing: 8

                RowLayout {
                    width: parent.width
                    spacing: 10
                    Text {
                        text: "partly_cloudy_day"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 30
                        font.weight: Font.Black
                        font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                        color: "#f9e2af"
                    }
                    Column {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            text: centerSeg.city
                            font.family: "0xProto Nerd Font"
                            font.pixelSize: 11
                            font.bold: true
                            color: "#eef2ff"
                        }
                        Text {
                            text: centerSeg.desc
                            font.family: "0xProto Nerd Font"
                            font.pixelSize: 10
                            color: "#bac2de"
                        }
                    }
                    Text {
                        text: centerSeg.temp
                        font.family: "0xProto Nerd Font"
                        font.pixelSize: 16
                        font.bold: true
                        color: "#f9e2af"
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Qt.rgba(1, 1, 1, 0.14)
                }

                Grid {
                    columns: 2
                    columnSpacing: 28
                    rowSpacing: 5
                    Text {
                        text: "High/Low: " + centerSeg.highLow
                        font.family: "0xProto Nerd Font"
                        font.pixelSize: 10
                        color: "#cdd6f4"
                    }
                    Text {
                        text: "Feels:    " + centerSeg.feelsLike
                        font.family: "0xProto Nerd Font"
                        font.pixelSize: 10
                        color: "#cdd6f4"
                    }
                    Text {
                        text: "Humidity: " + centerSeg.humidity
                        font.family: "0xProto Nerd Font"
                        font.pixelSize: 10
                        color: "#cdd6f4"
                    }
                    Text {
                        text: "Wind:     " + centerSeg.wind
                        font.family: "0xProto Nerd Font"
                        font.pixelSize: 10
                        color: "#cdd6f4"
                    }
                }
            }

            // TAB 3: Notifications
            Column {
                visible: centerRoot.activeTab === 3
                width: parent.width
                spacing: 6

                RowLayout {
                    width: parent.width
                    Text {
                        text: "Notifications (" + notifServer.trackedNotifications.values.length + ")"
                        Layout.fillWidth: true
                        font.family: "0xProto Nerd Font"
                        font.pixelSize: 10
                        font.bold: true
                        color: "#eef2ff"
                    }
                    Text {
                        visible: notifServer.trackedNotifications.values.length > 0
                        text: "Clear all"
                        font.family: "0xProto Nerd Font"
                        font.pixelSize: 9
                        font.bold: true
                        color: "#f38ba8"
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const vals = notifServer.trackedNotifications.values
                                let copy = []
                                for (let i = 0; i < vals.length; i++) copy.push(vals[i])
                                for (let i = 0; i < copy.length; i++) copy[i].dismiss()
                            }
                        }
                    }
                }

                Text {
                    visible: notifServer.trackedNotifications.values.length === 0
                    text: "All caught up"
                    font.family: "0xProto Nerd Font"
                    font.pixelSize: 10
                    color: "#9399b2"
                }

                Repeater {
                    model: centerRoot.notifList
                    delegate: Rectangle {
                        required property var modelData
                        width: parent.width
                        height: nRow.implicitHeight + 10
                        radius: 8
                        color: Qt.rgba(1, 1, 1, 0.08)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.14)

                        RowLayout {
                            id: nRow
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 5
                            spacing: 6

                            Column {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: modelData.summary || modelData.appName || "Notification"
                                    font.family: "0xProto Nerd Font"
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: "#eef2ff"
                                }
                                Text {
                                    visible: modelData.body !== ""
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: modelData.body
                                    font.family: "0xProto Nerd Font"
                                    font.pixelSize: 9
                                    color: "#bac2de"
                                }
                            }

                            Text {
                                text: "close"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 16
                                font.weight: Font.Black
                                font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                                color: "#9399b2"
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
