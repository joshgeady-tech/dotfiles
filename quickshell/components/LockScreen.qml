import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pam
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import QtMultimedia

Scope {
    id: lockScreen
    property bool isLocked: false
    property bool ambientVisible: false
    property bool loginRevealed: false

    property string passwordText: ""
    property bool showPassword: false
    property bool authenticating: false
    property bool isError: false
    property string statusText: ""

    // Fingerprint state
    property bool fpAvailable: true
    property bool fpPrompted: false
    property bool fpError: false
    property string fpStatus: "Use fingerprint to unlock"
    property int fpPulseTick: 0

    // Default video wallpaper (overridable via ~/.config/quickshell/lock_wallpaper)
    property string defaultVideoPath: "/home/ammar/Videos/5964e0bca4_moonlit-rooftop-cat-live-wallpaper-wallsflow-com.mp4"
    property bool isVideo: true
    property bool videoFailed: false
    property string wallpaperUrl: "file://" + defaultVideoPath
    property string fallbackImageUrl: ""

    property string activeLayout: "FR"
    property var now: new Date()
    property int shakeTick: 0

    function lock() {
        if (isLocked) return
        unlockTimer.stop()
        fpRestartTimer.stop()
        passwordText = ""
        showPassword = false
        authenticating = false
        isError = false
        statusText = ""
        fpPrompted = false
        fpError = false
        fpStatus = fpAvailable ? "Use fingerprint to unlock" : "No fingerprint enrolled"
        loginRevealed = false
        now = new Date()

        if (!wallProc.running) wallProc.running = true
        if (!kbdProc.running) kbdProc.running = true

        isLocked = true
        sessionLock.locked = true
        ambientTimer.restart()
    }

    function revealLogin() {
        if (!isLocked || loginRevealed) return
        loginRevealed = true
        fpPrompted = false
        fpError = false
        if (fpAvailable) {
            fpStatus = "Touch fingerprint sensor"
            if (!fprintProc.running) fprintProc.running = true
        }
    }

    function hideLogin() {
        if (!isLocked || !loginRevealed) return
        loginRevealed = false
        passwordText = ""
        isError = false
        statusText = ""
        fpPrompted = false
        fpError = false
        fpRestartTimer.stop()
        if (fprintProc.running) fprintProc.running = false
    }

    function promptFingerprint() {
        fpPrompted = true
        fpError = false
        fpPulseTick += 1
        if (fpAvailable) {
            fpStatus = "Place your finger on the sensor"
            if (!fprintProc.running) fprintProc.running = true
        } else {
            fpStatus = "No fingerprint enrolled — enter password"
        }
    }

    function finishUnlock() {
        fpRestartTimer.stop()
        if (fprintProc.running) fprintProc.running = false
        loginRevealed = false
        ambientVisible = false
        unlockTimer.restart()
    }

    function triggerShake() {
        shakeTick += 1
    }

    function submitPassword() {
        if (authenticating) return
        if (passwordText.length === 0) {
            promptFingerprint()
            return
        }
        authenticating = true
        isError = false
        statusText = "Verifying..."
        if (!pam.start()) {
            authenticating = false
            isError = true
            statusText = "Unable to start PAM authentication"
            triggerShake()
        }
    }

    Timer {
        id: ambientTimer
        interval: 20
        onTriggered: lockScreen.ambientVisible = true
    }

    Timer {
        id: unlockTimer
        interval: 180
        onTriggered: {
            sessionLock.locked = false
            lockScreen.isLocked = false
            lockScreen.loginRevealed = false
            lockScreen.passwordText = ""
            lockScreen.statusText = ""
            lockScreen.isError = false
        }
    }

    Timer {
        id: fpRestartTimer
        interval: 650
        onTriggered: {
            if (lockScreen.isLocked && lockScreen.loginRevealed && lockScreen.fpAvailable && !fprintProc.running) {
                lockScreen.fpError = false
                lockScreen.fpStatus = "Touch fingerprint sensor"
                fprintProc.running = true
            }
        }
    }

    // Ticks only while locked
    Timer {
        interval: 1000
        running: lockScreen.isLocked
        repeat: true
        triggeredOnStart: true
        onTriggered: lockScreen.now = new Date()
    }

    // Resolve wallpaper (~/.config/quickshell/lock_wallpaper > defaultVideoPath) and cache poster frame
    Process {
        id: wallProc
        running: true
        command: [
            "bash", "-c",
            "wall=\"" + lockScreen.defaultVideoPath + "\"; " +
            "if [ -e \"$HOME/.config/quickshell/lock_wallpaper\" ]; then " +
            "  wall=$(readlink -f \"$HOME/.config/quickshell/lock_wallpaper\"); " +
            "fi; " +
            "[ ! -f \"$wall\" ] && exit 0; " +
            "case \"${wall,,}\" in " +
            "  *.mp4|*.mkv|*.webm|*.mov|*.avi|*.m4v) " +
            "    poster=/tmp/qs_wall_preview.jpg; " +
            "    if [ ! -f \"$poster\" ] && command -v ffmpeg >/dev/null 2>&1; then " +
            "      ffmpeg -y -loglevel error -ss 00:00:02 -i \"$wall\" -frames:v 1 -vf 'scale=1280:-1' \"$poster\" 2>/dev/null; " +
            "    fi; " +
            "    echo \"VIDEO|$wall|$poster\" ;; " +
            "  *) echo \"IMAGE|$wall|$wall\" ;; " +
            "esac"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = this.text.trim().split("|")
                if (parts.length >= 2 && parts[1] !== "") {
                    lockScreen.isVideo = (parts[0] === "VIDEO")
                    lockScreen.wallpaperUrl = "file://" + parts[1]
                    if (parts[2] && parts[2] !== "") {
                        lockScreen.fallbackImageUrl = "file://" + parts[2]
                    }
                }
            }
        }
    }

    // Query active Hyprland keyboard layout
    Process {
        id: kbdProc
        command: [
            "bash", "-c",
            "hyprctl devices -j 2>/dev/null | python3 -c 'import sys,json; d=json.load(sys.stdin); kb=[k for k in d.get(\"keyboards\",[]) if k.get(\"main\")]; print((kb[0][\"active_keymap\"][:2] if kb else \"FR\").upper())' 2>/dev/null || echo FR"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = this.text.trim()
                if (l !== "") lockScreen.activeLayout = l
            }
        }
    }

    // Concurrent Fingerprint Verification via fprintd-verify
    Process {
        id: fprintProc
        command: ["fprintd-verify"]
        stdout: SplitParser {
            onRead: (line) => {
                const s = line.trim()
                if (s.indexOf("verify-match") !== -1) {
                    lockScreen.fpError = false
                    lockScreen.fpStatus = "Fingerprint verified"
                    lockScreen.finishUnlock()
                } else if (s.indexOf("verify-no-match") !== -1) {
                    lockScreen.fpError = true
                    lockScreen.fpPrompted = true
                    lockScreen.fpStatus = "Fingerprint not recognized — try again"
                    lockScreen.fpPulseTick += 1
                    fpRestartTimer.restart()
                } else if (s.indexOf("verify-retry-scan") !== -1 || s.indexOf("verify-finger-not-centered") !== -1 || s.indexOf("verify-swipe-too-short") !== -1) {
                    lockScreen.fpError = true
                    lockScreen.fpStatus = "Adjust finger on sensor"
                } else if (s.indexOf("Verifying:") !== -1) {
                    lockScreen.fpAvailable = true
                    if (!lockScreen.fpError) {
                        lockScreen.fpStatus = lockScreen.fpPrompted
                            ? "Place your finger on the sensor"
                            : "Touch fingerprint sensor"
                    }
                }
            }
        }
        stderr: SplitParser {
            onRead: (line) => {
                const s = line.trim()
                if (s.indexOf("No devices") !== -1 || s.indexOf("no fingers enrolled") !== -1) {
                    lockScreen.fpAvailable = false
                    lockScreen.fpStatus = "No fingerprint enrolled — enter password"
                }
            }
        }
    }

    // Fast Password-Only PAM Context (~30ms verification without fprintd blocking)
    PamContext {
        id: pam
        configDirectory: Quickshell.env("HOME") + "/.config/quickshell/pam"
        config: "qs-password"

        onPamMessage: {
            if (responseRequired) {
                respond(lockScreen.passwordText)
            } else if (messageIsError && message !== "") {
                lockScreen.statusText = message
                lockScreen.isError = true
            }
        }
        onCompleted: (result) => {
            lockScreen.authenticating = false
            if (result === PamResult.Success) {
                lockScreen.passwordText = ""
                lockScreen.statusText = ""
                lockScreen.isError = false
                lockScreen.finishUnlock()
            } else {
                lockScreen.passwordText = ""
                lockScreen.isError = true
                if (lockScreen.statusText === "" || lockScreen.statusText === "Verifying...") {
                    lockScreen.statusText = lockScreen.fpAvailable
                        ? "Incorrect password — or use fingerprint"
                        : "Incorrect password"
                }
                lockScreen.triggerShake()
            }
        }
        onError: (err) => {
            lockScreen.authenticating = false
            lockScreen.isError = true
            lockScreen.statusText = "Authentication error"
            lockScreen.triggerShake()
        }
    }

    WlSessionLock {
        id: sessionLock
        locked: false

        WlSessionLockSurface {
            id: surface
            color: "#06080d"

            onVisibleChanged: if (visible) hiddenInput.forceActiveFocus()

            Connections {
                target: lockScreen
                function onAmbientVisibleChanged() {
                    if (lockScreen.ambientVisible) hiddenInput.forceActiveFocus()
                }
                function onLoginRevealedChanged() {
                    hiddenInput.forceActiveFocus()
                }
            }

            // 1. Live Video / Image Wallpaper Source
            Item {
                id: wallpaperLayer
                anchors.fill: parent

                Image {
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    visible: lockScreen.fallbackImageUrl !== ""
                    source: lockScreen.fallbackImageUrl
                }

                VideoOutput {
                    id: bgVideo
                    anchors.fill: parent
                    fillMode: VideoOutput.PreserveAspectCrop
                    visible: lockScreen.isVideo && !lockScreen.videoFailed
                }

                MediaPlayer {
                    id: videoPlayer
                    source: lockScreen.isVideo ? lockScreen.wallpaperUrl : ""
                    loops: MediaPlayer.Infinite
                    autoPlay: lockScreen.isLocked
                    videoOutput: bgVideo
                    audioOutput: AudioOutput {
                        muted: true
                        volume: 0.0
                    }
                    Component.onCompleted: {
                        if (lockScreen.isLocked && lockScreen.isVideo && !lockScreen.videoFailed) {
                            play()
                        }
                    }
                    onErrorOccurred: (error, errorString) => {
                        console.warn("LockScreen video error:", error, errorString)
                        lockScreen.videoFailed = true
                    }
                }
            }

            // 2. Frosted Blur Layer (fades in smoothly only when login reveals)
            MultiEffect {
                anchors.fill: wallpaperLayer
                source: wallpaperLayer
                autoPaddingEnabled: false
                blurEnabled: true
                blurMax: 48
                blur: 0.88
                opacity: lockScreen.loginRevealed ? 1.0 : 0.0
                visible: opacity > 0

                Behavior on opacity {
                    NumberAnimation { duration: 340; easing.type: Easing.OutCubic }
                }
            }

            // 3. Adaptive Contrast Tint
            Rectangle {
                anchors.fill: parent
                color: lockScreen.loginRevealed
                    ? Qt.rgba(0.04, 0.06, 0.11, 0.48)
                    : Qt.rgba(0.03, 0.04, 0.08, 0.16)

                Behavior on color {
                    ColorAnimation { duration: 320; easing.type: Easing.OutCubic }
                }
            }

            // Click anywhere: wakes login from Stage 1, or focuses input in Stage 2
            MouseArea {
                anchors.fill: parent
                onClicked: {
                    if (!lockScreen.loginRevealed) {
                        lockScreen.revealLogin()
                    }
                    hiddenInput.forceActiveFocus()
                }
            }

            // Global Key Capture (Stage 1 any-key wake + Stage 2 password / Enter->fingerprint)
            TextInput {
                id: hiddenInput
                width: 1
                height: 1
                opacity: 0
                echoMode: TextInput.Password
                text: lockScreen.passwordText
                onTextEdited: {
                    if (!lockScreen.loginRevealed) lockScreen.revealLogin()
                    lockScreen.passwordText = text
                    if (lockScreen.isError) {
                        lockScreen.isError = false
                        lockScreen.statusText = ""
                    }
                }
                Keys.onPressed: (event) => {
                    if (!lockScreen.loginRevealed) {
                        lockScreen.revealLogin()
                        const isPrintable = event.text && event.text.length === 1
                            && event.key !== Qt.Key_Return
                            && event.key !== Qt.Key_Enter
                            && event.key !== Qt.Key_Space
                            && event.key !== Qt.Key_Escape
                            && event.key !== Qt.Key_Tab
                            && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
                        if (isPrintable) {
                            lockScreen.passwordText += event.text
                        }
                        event.accepted = true
                        return
                    }

                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        if (lockScreen.passwordText.length === 0) {
                            lockScreen.promptFingerprint()
                        } else {
                            lockScreen.submitPassword()
                        }
                        event.accepted = true
                    } else if (event.key === Qt.Key_Escape) {
                        if (lockScreen.passwordText.length > 0) {
                            lockScreen.passwordText = ""
                            lockScreen.isError = false
                            lockScreen.statusText = ""
                        } else {
                            lockScreen.hideLogin()
                        }
                        event.accepted = true
                    }
                }
            }

            // =========================================================================
            // STAGE 1: Ambient Video View (Time + User + Subtle Wake Hint)
            // =========================================================================
            Item {
                anchors.fill: parent
                opacity: (lockScreen.ambientVisible && !lockScreen.loginRevealed) ? 1.0 : 0.0
                visible: opacity > 0

                Behavior on opacity {
                    NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
                }

                Column {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -20
                    spacing: 12

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatTime(lockScreen.now, "HH:mm")
                        font.family: "0xProto Nerd Font"
                        font.pixelSize: 88
                        font.bold: true
                        color: "#ffffff"
                        style: Text.Outline
                        styleColor: Qt.rgba(0.03, 0.04, 0.08, 0.45)
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatDate(lockScreen.now, "dddd, MMMM d")
                        font.family: "0xProto Nerd Font"
                        font.pixelSize: 15
                        font.bold: true
                        color: "#eef2ff"
                        style: Text.Outline
                        styleColor: Qt.rgba(0.03, 0.04, 0.08, 0.45)
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        implicitWidth: ambientUserRow.implicitWidth + 24
                        height: 32
                        radius: 16
                        color: Qt.rgba(0.08, 0.10, 0.16, 0.42)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.28)

                        Row {
                            id: ambientUserRow
                            anchors.centerIn: parent
                            spacing: 8

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "person"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 17
                                font.weight: Font.Black
                                font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                                color: "#89b4fa"
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "ammar"
                                font.family: "0xProto Nerd Font"
                                font.pixelSize: 13
                                font.bold: true
                                color: "#ffffff"
                            }
                        }
                    }
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 28
                    anchors.horizontalCenter: parent.horizontalCenter
                    implicitWidth: wakeRow.implicitWidth + 22
                    height: 28
                    radius: 14
                    color: Qt.rgba(0.07, 0.09, 0.14, 0.42)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.20)

                    Row {
                        id: wakeRow
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "touch_app"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 15
                            font.weight: Font.Black
                            font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                            color: "#89b4fa"
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Press any key to unlock"
                            font.family: "0xProto Nerd Font"
                            font.pixelSize: 10
                            font.bold: true
                            color: "#cdd6f4"
                        }
                    }
                }
            }

            // =========================================================================
            // STAGE 2: Blurred Liquid-Glass Login Card + Fingerprint Prompt
            // =========================================================================
            Item {
                anchors.fill: parent
                opacity: lockScreen.loginRevealed ? 1.0 : 0.0
                visible: opacity > 0

                Behavior on opacity {
                    NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
                }

                // Top Status Island
                Rectangle {
                    anchors.top: parent.top
                    anchors.topMargin: 18
                    anchors.horizontalCenter: parent.horizontalCenter
                    implicitWidth: topStatusRow.implicitWidth + 24
                    height: 30
                    radius: 15

                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(0.15, 0.17, 0.25, 0.56) }
                        GradientStop { position: 1.0; color: Qt.rgba(0.07, 0.09, 0.14, 0.62) }
                    }
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.24)

                    RowLayout {
                        id: topStatusRow
                        anchors.centerIn: parent
                        spacing: 10

                        Row {
                            spacing: 5
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "lock"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 15
                                font.weight: Font.Black
                                font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                                color: "#89b4fa"
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Locked"
                                font.family: "0xProto Nerd Font"
                                font.pixelSize: 10
                                font.bold: true
                                color: "#eef2ff"
                            }
                        }

                        Rectangle {
                            width: 1
                            height: 12
                            color: Qt.rgba(1, 1, 1, 0.18)
                        }

                        Row {
                            spacing: 4
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "keyboard"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 14
                                font.weight: Font.Black
                                font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                                color: "#cba6f7"
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: lockScreen.activeLayout
                                font.family: "0xProto Nerd Font"
                                font.pixelSize: 10
                                font.bold: true
                                color: "#cdd6f4"
                            }
                        }

                        Row {
                            visible: UPower.displayDevice.percentage > 0
                            spacing: 4
                            property int pct: Math.round(UPower.displayDevice.percentage * 100)
                            property color bCol: !UPower.onBattery ? "#a6e3a1" : (pct <= 20 ? "#f38ba8" : "#cdd6f4")

                            Rectangle {
                                width: 1
                                height: 12
                                anchors.verticalCenter: parent.verticalCenter
                                color: Qt.rgba(1, 1, 1, 0.18)
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: !UPower.onBattery ? "battery_charging_full" : "battery_5_bar"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 15
                                font.weight: Font.Black
                                font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                                color: parent.bCol
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: parent.pct + "%"
                                font.family: "0xProto Nerd Font"
                                font.pixelSize: 10
                                font.bold: true
                                color: parent.bCol
                            }
                        }
                    }
                }

                // Center Liquid-Glass Authentication Card
                Rectangle {
                    id: centerCard
                    anchors.centerIn: parent
                    width: 392
                    height: cardCol.implicitHeight + 44
                    radius: 22
                    clip: true

                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(0.15, 0.17, 0.26, 0.62) }
                        GradientStop { position: 0.45; color: Qt.rgba(0.09, 0.11, 0.18, 0.52) }
                        GradientStop { position: 1.0; color: Qt.rgba(0.06, 0.08, 0.13, 0.66) }
                    }

                    border.width: 1
                    border.color: lockScreen.isError
                        ? Qt.rgba(0.95, 0.55, 0.66, 0.72)
                        : Qt.rgba(1, 1, 1, 0.28)

                    transform: Scale {
                        origin.x: centerCard.width / 2
                        origin.y: centerCard.height / 2
                        xScale: lockScreen.loginRevealed ? 1.0 : 0.93
                        yScale: lockScreen.loginRevealed ? 1.0 : 0.93

                        Behavior on xScale { NumberAnimation { duration: 280; easing.type: Easing.OutBack; easing.overshoot: 0.85 } }
                        Behavior on yScale { NumberAnimation { duration: 280; easing.type: Easing.OutBack; easing.overshoot: 0.85 } }
                    }

                    // Specular Top Rim Highlight
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 22
                        anchors.rightMargin: 22
                        height: 1
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.58) }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                    }

                    Column {
                        id: cardCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 22
                        spacing: 13

                        // Compact Clock & Date
                        Column {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 2

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: Qt.formatTime(lockScreen.now, "HH:mm")
                                font.family: "0xProto Nerd Font"
                                font.pixelSize: 54
                                font.bold: true
                                color: "#eef2ff"
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: Qt.formatDate(lockScreen.now, "dddd, MMM d")
                                font.family: "0xProto Nerd Font"
                                font.pixelSize: 11
                                font.bold: true
                                color: "#89b4fa"
                            }
                        }

                        Rectangle {
                            width: parent.width - 24
                            anchors.horizontalCenter: parent.horizontalCenter
                            height: 1
                            color: Qt.rgba(1, 1, 1, 0.14)
                        }

                        // User Identity Badge
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 8

                            Rectangle {
                                width: 26
                                height: 26
                                radius: 13
                                color: Qt.rgba(0.54, 0.71, 0.98, 0.22)
                                border.width: 1
                                border.color: "#89b4fa"

                                Text {
                                    anchors.centerIn: parent
                                    text: "person"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 16
                                    font.weight: Font.Black
                                    font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                                    color: "#89b4fa"
                                }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "ammar"
                                font.family: "0xProto Nerd Font"
                                font.pixelSize: 13
                                font.bold: true
                                color: "#eef2ff"
                            }
                        }

                        // Interactive Fingerprint Prompt Pill (highlights when pressing Enter)
                        Rectangle {
                            id: fpCard
                            width: parent.width
                            height: 38
                            radius: 12
                            color: lockScreen.fpError
                                ? Qt.rgba(0.95, 0.55, 0.66, 0.18)
                                : (lockScreen.fpPrompted
                                    ? Qt.rgba(0.54, 0.71, 0.98, 0.24)
                                    : Qt.rgba(1, 1, 1, 0.06))
                            border.width: lockScreen.fpPrompted || lockScreen.fpError ? 1.3 : 1
                            border.color: lockScreen.fpError
                                ? "#f38ba8"
                                : (lockScreen.fpPrompted ? "#89b4fa" : Qt.rgba(1, 1, 1, 0.16))

                            property real pulseScale: 1.0
                            transform: Scale {
                                origin.x: fpCard.width / 2
                                origin.y: fpCard.height / 2
                                xScale: fpCard.pulseScale
                                yScale: fpCard.pulseScale
                            }

                            Connections {
                                target: lockScreen
                                function onFpPulseTickChanged() {
                                    fpPulseAnim.restart()
                                }
                            }

                            SequentialAnimation {
                                id: fpPulseAnim
                                NumberAnimation { target: fpCard; property: "pulseScale"; to: 1.04; duration: 110; easing.type: Easing.OutQuad }
                                NumberAnimation { target: fpCard; property: "pulseScale"; to: 1.0; duration: 160; easing.type: Easing.OutBack }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    lockScreen.promptFingerprint()
                                    hiddenInput.forceActiveFocus()
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 9

                                Text {
                                    text: "fingerprint"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 20
                                    font.weight: Font.Black
                                    font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                                    color: lockScreen.fpError
                                        ? "#f38ba8"
                                        : (lockScreen.fpPrompted ? "#89b4fa" : "#94e2d5")
                                }

                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: lockScreen.fpStatus
                                    font.family: "0xProto Nerd Font"
                                    font.pixelSize: 10
                                    font.bold: lockScreen.fpPrompted || lockScreen.fpError
                                    color: lockScreen.fpError
                                        ? "#f38ba8"
                                        : (lockScreen.fpPrompted ? "#ffffff" : "#cdd6f4")
                                }
                            }
                        }

                        // Recessed Glass Password Capsule
                        Rectangle {
                            id: passCapsule
                            width: parent.width
                            height: 44
                            radius: 13
                            color: Qt.rgba(1, 1, 1, 0.08)
                            border.width: 1.2
                            border.color: lockScreen.isError
                                ? "#f38ba8"
                                : (lockScreen.authenticating ? "#f9e2af" : Qt.rgba(0.54, 0.71, 0.98, 0.45))

                            property real shakeOffset: 0
                            transform: Translate { x: passCapsule.shakeOffset }

                            Connections {
                                target: lockScreen
                                function onShakeTickChanged() {
                                    shakeAnim.restart()
                                }
                            }

                            SequentialAnimation {
                                id: shakeAnim
                                NumberAnimation { target: passCapsule; property: "shakeOffset"; to: -10; duration: 45 }
                                NumberAnimation { target: passCapsule; property: "shakeOffset"; to: 10; duration: 55 }
                                NumberAnimation { target: passCapsule; property: "shakeOffset"; to: -7; duration: 50 }
                                NumberAnimation { target: passCapsule; property: "shakeOffset"; to: 7; duration: 50 }
                                NumberAnimation { target: passCapsule; property: "shakeOffset"; to: 0; duration: 45 }
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: hiddenInput.forceActiveFocus()
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 13
                                anchors.rightMargin: 10
                                spacing: 8

                                Text {
                                    text: lockScreen.authenticating ? "hourglass_top" : "key"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 18
                                    font.weight: Font.Black
                                    font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                                    color: lockScreen.isError
                                        ? "#f38ba8"
                                        : (lockScreen.authenticating ? "#f9e2af" : "#cba6f7")
                                }

                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideLeft
                                    text: lockScreen.passwordText.length === 0
                                        ? "Or type password..."
                                        : (lockScreen.showPassword
                                            ? lockScreen.passwordText
                                            : "•".repeat(lockScreen.passwordText.length))
                                    font.family: "0xProto Nerd Font"
                                    font.pixelSize: lockScreen.passwordText.length === 0 ? 11 : 14
                                    font.bold: lockScreen.passwordText.length > 0
                                    color: lockScreen.passwordText.length === 0 ? "#7f849c" : "#eef2ff"
                                }

                                Text {
                                    visible: lockScreen.passwordText.length > 0 && !lockScreen.authenticating
                                    text: lockScreen.showPassword ? "visibility_off" : "visibility"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 17
                                    font.weight: Font.Black
                                    font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                                    color: "#9399b2"

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            lockScreen.showPassword = !lockScreen.showPassword
                                            hiddenInput.forceActiveFocus()
                                        }
                                    }
                                }

                                Rectangle {
                                    width: 28
                                    height: 28
                                    radius: 8
                                    color: lockScreen.passwordText.length > 0
                                        ? Qt.rgba(0.54, 0.71, 0.98, 0.28)
                                        : Qt.rgba(1, 1, 1, 0.06)
                                    border.width: 1
                                    border.color: lockScreen.passwordText.length > 0
                                        ? "#89b4fa"
                                        : Qt.rgba(1, 1, 1, 0.14)

                                    Text {
                                        anchors.centerIn: parent
                                        text: "arrow_forward"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 16
                                        font.weight: Font.Black
                                        font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                                        color: lockScreen.passwordText.length > 0 ? "#89b4fa" : "#6c7086"
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            hiddenInput.forceActiveFocus()
                                            lockScreen.submitPassword()
                                        }
                                    }
                                }
                            }
                        }

                        // Password Status Line
                        Text {
                            visible: lockScreen.statusText !== ""
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: lockScreen.statusText
                            font.family: "0xProto Nerd Font"
                            font.pixelSize: 10
                            font.bold: true
                            color: lockScreen.isError ? "#f38ba8" : "#f9e2af"
                        }
                    }
                }

                // Bottom Quick Power Strip
                Row {
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 22
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 10

                    Repeater {
                        model: [
                            { label: "Suspend", icon: "bedtime",     col: "#89b4fa", cmd: ["systemctl", "suspend"] },
                            { label: "Reboot",  icon: "restart_alt", col: "#fab387", cmd: ["systemctl", "reboot"] }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            implicitWidth: pwrPillRow.implicitWidth + 20
                            height: 30
                            radius: 15
                            color: pwrPillHover.hovered
                                ? Qt.rgba(1, 1, 1, 0.14)
                                : Qt.rgba(0.10, 0.12, 0.18, 0.56)
                            border.width: 1
                            border.color: pwrPillHover.hovered
                                ? Qt.rgba(1, 1, 1, 0.32)
                                : Qt.rgba(1, 1, 1, 0.18)

                            HoverHandler { id: pwrPillHover }

                            Row {
                                id: pwrPillRow
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.icon
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 15
                                    font.weight: Font.Black
                                    font.variableAxes: ({ "wght": 700, "GRAD": 200, "FILL": 1 })
                                    color: modelData.col
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.label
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
    }
}
