import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts

PanelWindow {
    id: launcher
    property bool isOpen: false
    property int selectedIndex: 0
    property int appRefreshTick: 0

    function open() {
        closeTimer.stop()
        appRefreshTick += 1
        searchInput.text = ""
        selectedIndex = 0
        visible = true
        isOpen = true
        searchInput.forceActiveFocus()
    }

    function close() {
        isOpen = false
        closeTimer.restart()
    }

    function toggle() {
        if (isOpen) close()
        else open()
    }

    Timer {
        id: closeTimer
        interval: 165
        onTriggered: if (!launcher.isOpen) launcher.visible = false
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    visible: false
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property string rawQuery: searchInput.text
    property string trimmedQuery: rawQuery.trim()
    property string mode: {
        if (trimmedQuery.startsWith("@")) return "windows"
        if (trimmedQuery.startsWith(">")) return "shell"
        if (trimmedQuery.startsWith("=")) return "calc"
        return "apps"
    }

    function iconForApp(entry) {
        const name = entry?.icon || ""
        return name !== ""
            ? Quickshell.iconPath(name, true)
            : Quickshell.iconPath("application-x-executable", true)
    }

    function iconForWindow(win) {
        const appId = win.wayland?.appId || win.lastIpcObject?.class || ""
        const entry = appId !== "" ? (DesktopEntries.heuristicLookup(appId) ?? DesktopEntries.byId(appId)) : null
        const name = entry?.icon || appId.toLowerCase()
        return name !== ""
            ? Quickshell.iconPath(name, true)
            : Quickshell.iconPath("application-x-executable", true)
    }

    function fuzzyScore(query, target) {
        if (!query) return 1
        if (!target) return -1
        const q = query.toLowerCase()
        const t = target.toLowerCase()
        if (t === q) return 120
        if (t.startsWith(q)) return 100 - Math.min(20, t.length - q.length)
        const wordIdx = t.indexOf(" " + q)
        if (wordIdx !== -1) return 85
        const subIdx = t.indexOf(q)
        if (subIdx !== -1) return 70 - Math.min(20, subIdx)

        let qi = 0
        let score = 35
        let consecutive = 0
        for (let ti = 0; ti < t.length && qi < q.length; ti++) {
            if (t[ti] === q[qi]) {
                qi++
                consecutive++
                score += consecutive * 3
            } else {
                consecutive = 0
            }
        }
        return qi === q.length ? score : -1
    }

    function evalMath(raw) {
        let expr = raw.trim()
        if (expr.startsWith("=")) expr = expr.slice(1).trim()
        if (expr === "") return null

        const explicit = raw.trim().startsWith("=")
        if (!explicit && !(/[0-9]/.test(expr) && /[+\-*/%^()]/.test(expr))) {
            return null
        }

        let normalized = expr
            .replace(/\^/g, "**")
            .replace(/\bpi\b/gi, "Math.PI")
            .replace(/\be\b/gi, "Math.E")
            .replace(/\b(sqrt|sin|cos|tan|abs|round|floor|ceil|log)\s*\(/gi, (_, fn) => "Math." + fn.toLowerCase() + "(")

        const stripped = normalized.replace(/Math\.(PI|E|sqrt|sin|cos|tan|abs|round|floor|ceil|log)/g, "")
        if (!/^[0-9+\-*/().%\s]+$/.test(stripped)) return null

        try {
            const val = Function("\"use strict\"; return (" + normalized + ");")()
            if (typeof val === "number" && isFinite(val)) {
                const rounded = Math.round(val * 1e10) / 1e10
                return String(rounded)
            }
        } catch (e) {}
        return null
    }

    property var results: {
        const _tick = appRefreshTick
        const q = trimmedQuery
        let items = []

        // 1. Window Switcher Mode (@)
        if (mode === "windows") {
            const wq = q.slice(1).trim()
            const wins = Hyprland.toplevels.values
            for (let i = 0; i < wins.length; i++) {
                const w = wins[i]
                const title = w.title || w.wayland?.appId || "Window"
                const cls = w.wayland?.appId || w.lastIpcObject?.class || ""
                const wsId = w.workspace ? w.workspace.id : 0
                const score = wq === ""
                    ? (100 - i)
                    : Math.max(fuzzyScore(wq, title), fuzzyScore(wq, cls))
                if (score >= 0) {
                    items.push({
                        kind: "window",
                        title: title,
                        subtitle: (cls !== "" ? cls : "Window") + (wsId > 0 ? "  •  ws-" + wsId : ""),
                        badge: wsId > 0 ? "ws-" + wsId : "",
                        iconUrl: iconForWindow(w),
                        glyph: "web_asset",
                        accent: "#89b4fa",
                        winObj: w,
                        score: score
                    })
                }
            }
            items.sort((a, b) => b.score - a.score)
            return items
        }

        // 2. Shell Command Mode (>)
        if (mode === "shell") {
            const cmd = q.slice(1).trim()
            if (cmd !== "") {
                items.push({
                    kind: "shell",
                    title: cmd,
                    subtitle: "Run command in background shell",
                    badge: "EXEC",
                    iconUrl: "",
                    glyph: "terminal",
                    accent: "#a6e3a1",
                    cmdText: cmd,
                    score: 200
                })
            }
            const presets = [
                { cmd: "hyprctl reload", desc: "Reload Hyprland configuration" },
                { cmd: "pkill -x quickshell; setsid -f quickshell", desc: "Restart Quickshell bar & launcher" },
                { cmd: "systemctl suspend", desc: "Suspend session" }
            ]
            for (let i = 0; i < presets.length; i++) {
                const p = presets[i]
                if (cmd === "" || p.cmd.toLowerCase().indexOf(cmd.toLowerCase()) !== -1) {
                    items.push({
                        kind: "shell",
                        title: p.cmd,
                        subtitle: p.desc,
                        badge: "SH",
                        iconUrl: "",
                        glyph: "terminal",
                        accent: "#94e2d5",
                        cmdText: p.cmd,
                        score: 100 - i
                    })
                }
            }
            return items
        }

        // 3. Inline Calculator Result (Automatic or "=" prefix)
        const mathVal = evalMath(q)
        if (mathVal !== null) {
            items.push({
                kind: "calc",
                title: "= " + mathVal,
                subtitle: "Press Enter to copy result to clipboard",
                badge: "COPY",
                iconUrl: "",
                glyph: "calculate",
                accent: "#f9e2af",
                copyText: mathVal,
                score: 999
            })
        }

        if (mode === "calc") return items

        // 4. Desktop Applications Fuzzy Search
        const apps = DesktopEntries.applications.values
        let appMatches = []
        for (let i = 0; i < apps.length; i++) {
            const app = apps[i]
            if (!app || app.noDisplay) continue
            const name = app.name || ""
            if (name === "") continue
            const generic = app.genericName || app.comment || ""
            const sName = fuzzyScore(q, name)
            const sGen = q !== "" ? fuzzyScore(q, generic) - 12 : 0
            const sId = q !== "" ? fuzzyScore(q, app.id || "") - 15 : 0
            const best = q === "" ? 1 : Math.max(sName, sGen, sId)
            if (best >= 0) {
                appMatches.push({
                    kind: "app",
                    title: name,
                    subtitle: generic !== "" ? generic : (app.id || "Application"),
                    badge: app.runInTerminal ? "TTY" : "",
                    iconUrl: iconForApp(app),
                    glyph: "apps",
                    accent: "#cba6f7",
                    appObj: app,
                    score: best
                })
            }
        }

        if (q === "") {
            appMatches.sort((a, b) => a.title.localeCompare(b.title))
        } else {
            appMatches.sort((a, b) => b.score - a.score || a.title.localeCompare(b.title))
        }

        return items.concat(appMatches.slice(0, 40))
    }

    onResultsChanged: {
        if (selectedIndex >= results.length) {
            selectedIndex = Math.max(0, results.length - 1)
        }
    }

    function activateCurrent() {
        if (results.length === 0) return
        const idx = Math.max(0, Math.min(selectedIndex, results.length - 1))
        const item = results[idx]
        if (!item) return

        if (item.kind === "app" && item.appObj) {
            item.appObj.execute()
        } else if (item.kind === "window" && item.winObj) {
            if (item.winObj.workspace) item.winObj.workspace.activate()
            if (item.winObj.wayland) item.winObj.wayland.activate()
        } else if (item.kind === "calc" && item.copyText) {
            Quickshell.execDetached(["wl-copy", item.copyText])
        } else if (item.kind === "shell" && item.cmdText) {
            Quickshell.execDetached(["bash", "-c", item.cmdText])
        }
        close()
    }

    // Subtle Fullscreen Scrim + Click-Outside-To-Close
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.03, 0.04, 0.07, launcher.isOpen ? 0.32 : 0.0)
        Behavior on color { ColorAnimation { duration: 150 } }

        MouseArea {
            anchors.fill: parent
            onClicked: launcher.close()
        }
    }

    // Centered Liquid-Glass Launcher Card
    Rectangle {
        id: card
        anchors.horizontalCenter: parent.horizontalCenter
        y: launcher.isOpen ? Math.round(parent.height * 0.20) : Math.round(parent.height * 0.18)
        width: 540
        height: mainCol.implicitHeight + 24
        radius: 16
        clip: true

        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0.14, 0.16, 0.24, 0.66) }
            GradientStop { position: 0.35; color: Qt.rgba(0.09, 0.11, 0.17, 0.58) }
            GradientStop { position: 1.0; color: Qt.rgba(0.06, 0.08, 0.13, 0.68) }
        }

        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.28)

        opacity: launcher.isOpen ? 1.0 : 0.0
        scale: launcher.isOpen ? 1.0 : 0.96

        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 175; easing.type: Easing.OutBack; easing.overshoot: 0.6 } }
        Behavior on y { NumberAnimation { duration: 165; easing.type: Easing.OutCubic } }

        // Specular Top Rim Highlight
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.50) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: mainCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 12
            spacing: 10

            // Recessed Glass Search Input Pill
            Rectangle {
                width: parent.width
                height: 42
                radius: 11
                color: Qt.rgba(1, 1, 1, 0.07)
                border.width: 1
                border.color: Qt.rgba(0.54, 0.71, 0.98, 0.45)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 10
                    spacing: 9

                    Text {
                        text: launcher.mode === "windows" ? "web_asset"
                            : (launcher.mode === "shell" ? "terminal"
                            : (launcher.mode === "calc" ? "calculate" : "search"))
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 20
                        font.weight: Font.Black
                        font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                        color: launcher.mode === "windows" ? "#89b4fa"
                            : (launcher.mode === "shell" ? "#a6e3a1"
                            : (launcher.mode === "calc" ? "#f9e2af" : "#cba6f7"))
                    }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        font.family: "0xProto Nerd Font"
                        font.pixelSize: 13
                        font.bold: true
                        color: "#eef2ff"
                        selectionColor: Qt.rgba(0.54, 0.71, 0.98, 0.45)
                        selectedTextColor: "#ffffff"
                        clip: true

                        onTextChanged: launcher.selectedIndex = 0

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            visible: searchInput.text === ""
                            text: "Search apps, @ windows, = math, > shell..."
                            font.family: "0xProto Nerd Font"
                            font.pixelSize: 12
                            color: "#7f849c"
                        }

                        Keys.onEscapePressed: launcher.close()
                        Keys.onReturnPressed: launcher.activateCurrent()
                        Keys.onEnterPressed: launcher.activateCurrent()
                        Keys.onUpPressed: {
                            if (launcher.results.length > 0) {
                                launcher.selectedIndex = (launcher.selectedIndex - 1 + launcher.results.length) % launcher.results.length
                                resultList.positionViewAtIndex(launcher.selectedIndex, ListView.Contain)
                            }
                        }
                        Keys.onDownPressed: {
                            if (launcher.results.length > 0) {
                                launcher.selectedIndex = (launcher.selectedIndex + 1) % launcher.results.length
                                resultList.positionViewAtIndex(launcher.selectedIndex, ListView.Contain)
                            }
                        }
                        Keys.onPressed: (event) => {
                            if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_U) {
                                searchInput.text = ""
                                event.accepted = true
                            } else if (((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_N) || event.key === Qt.Key_Tab) {
                                if (launcher.results.length > 0) {
                                    launcher.selectedIndex = (launcher.selectedIndex + 1) % launcher.results.length
                                    resultList.positionViewAtIndex(launcher.selectedIndex, ListView.Contain)
                                }
                                event.accepted = true
                            } else if (((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_P) || event.key === Qt.Key_Backtab) {
                                if (launcher.results.length > 0) {
                                    launcher.selectedIndex = (launcher.selectedIndex - 1 + launcher.results.length) % launcher.results.length
                                    resultList.positionViewAtIndex(launcher.selectedIndex, ListView.Contain)
                                }
                                event.accepted = true
                            }
                        }
                    }

                    // Clear Button
                    Text {
                        visible: searchInput.text !== ""
                        text: "close"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 17
                        font.weight: Font.Black
                        font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                        color: "#9399b2"
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                searchInput.text = ""
                                searchInput.forceActiveFocus()
                            }
                        }
                    }
                }
            }

            // Quick Mode Filter Pills
            RowLayout {
                width: parent.width
                spacing: 6

                Repeater {
                    model: [
                        { id: "apps",    label: "Apps",      prefix: "",  icon: "apps",      col: "#cba6f7" },
                        { id: "windows", label: "@ Windows", prefix: "@", icon: "web_asset", col: "#89b4fa" },
                        { id: "calc",    label: "= Math",    prefix: "=", icon: "calculate", col: "#f9e2af" },
                        { id: "shell",   label: "> Shell",   prefix: ">", icon: "terminal",  col: "#a6e3a1" }
                    ]
                    delegate: Rectangle {
                        id: modePill
                        required property var modelData
                        property bool active: launcher.mode === modelData.id

                        implicitWidth: pillRow.implicitWidth + 14
                        implicitHeight: 22
                        radius: 6
                        color: active
                            ? Qt.rgba(1, 1, 1, 0.16)
                            : (pillHover.hovered ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.04))
                        border.width: 1
                        border.color: active ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.10)

                        HoverHandler { id: pillHover }

                        Row {
                            id: pillRow
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modePill.modelData.icon
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 13
                                font.weight: Font.Black
                                font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                                color: modePill.active ? modePill.modelData.col : "#9399b2"
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modePill.modelData.label
                                font.family: "0xProto Nerd Font"
                                font.pixelSize: 9
                                font.bold: modePill.active
                                color: modePill.active ? "#eef2ff" : "#9399b2"
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                searchInput.text = modePill.modelData.prefix
                                searchInput.forceActiveFocus()
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: launcher.results.length + (launcher.results.length === 1 ? " match" : " matches")
                    font.family: "0xProto Nerd Font"
                    font.pixelSize: 9
                    color: "#7f849c"
                }
            }

            // Empty State
            Text {
                visible: launcher.results.length === 0
                width: parent.width
                height: 64
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: "No matching results"
                font.family: "0xProto Nerd Font"
                font.pixelSize: 11
                color: "#7f849c"
            }

            // Results List
            ListView {
                id: resultList
                visible: launcher.results.length > 0
                width: parent.width
                height: Math.min(344, launcher.results.length * 43)
                clip: true
                spacing: 3
                model: launcher.results
                currentIndex: launcher.selectedIndex
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    id: rowCard
                    required property var modelData
                    required property int index
                    property bool isSelected: index === launcher.selectedIndex

                    width: resultList.width
                    height: 40
                    radius: 9
                    color: isSelected
                        ? Qt.rgba(0.54, 0.71, 0.98, 0.22)
                        : (rowHover.hovered ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
                    border.width: isSelected ? 1 : 0
                    border.color: Qt.rgba(0.54, 0.71, 0.98, 0.55)

                    Behavior on color { ColorAnimation { duration: 90 } }

                    HoverHandler {
                        id: rowHover
                        onHoveredChanged: if (hovered) launcher.selectedIndex = rowCard.index
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 9
                        anchors.rightMargin: 10
                        spacing: 10

                        Rectangle {
                            width: 26
                            height: 26
                            radius: 7
                            color: Qt.rgba(1, 1, 1, 0.08)
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.16)

                            IconImage {
                                anchors.centerIn: parent
                                width: 18
                                height: 18
                                visible: rowCard.modelData.iconUrl !== ""
                                source: rowCard.modelData.iconUrl
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: rowCard.modelData.iconUrl === ""
                                text: rowCard.modelData.glyph
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 16
                                font.weight: Font.Black
                                font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                                color: rowCard.modelData.accent
                            }
                        }

                        Column {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: rowCard.modelData.title
                                font.family: "0xProto Nerd Font"
                                font.pixelSize: 11
                                font.bold: true
                                color: rowCard.isSelected ? "#ffffff" : "#eef2ff"
                            }

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: rowCard.modelData.subtitle
                                font.family: "0xProto Nerd Font"
                                font.pixelSize: 9
                                color: rowCard.isSelected ? "#bac2de" : "#7f849c"
                            }
                        }

                        Rectangle {
                            visible: rowCard.modelData.badge !== ""
                            implicitWidth: badgeTxt.implicitWidth + 10
                            implicitHeight: 17
                            radius: 5
                            color: Qt.rgba(1, 1, 1, 0.10)
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.18)

                            Text {
                                id: badgeTxt
                                anchors.centerIn: parent
                                text: rowCard.modelData.badge
                                font.family: "0xProto Nerd Font"
                                font.pixelSize: 8
                                font.bold: true
                                color: rowCard.modelData.accent
                            }
                        }

                        Text {
                            visible: rowCard.isSelected
                            text: "keyboard_return"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 15
                            font.weight: Font.Black
                            font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                            color: "#89b4fa"
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            launcher.selectedIndex = rowCard.index
                            launcher.activateCurrent()
                        }
                    }
                }
            }
        }
    }
}
