import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Io
import "."

ShellRoot {
    id: root

    ThemeEngine { id: ui }

    readonly property color nord0:  ui.c0
    readonly property color nord1:  ui.c1
    readonly property color nord2:  ui.c2
    readonly property color nord3:  ui.c3
    readonly property color nord4:  ui.c4
    readonly property color nord6:  ui.c6
    readonly property color nord8:  ui.c8
    readonly property color nord9:  ui.c9
    readonly property color nord11: ui.c11
    readonly property color nord13: ui.c13

    function syncWallpaperToTheme(forceApply) {
        if (!root.wallpaperThemes || root.wallpaperThemes.length === 0) return false
        const target = (ui.activeTheme || "").toLowerCase()
        if (!target) return false

        const match = root.wallpaperThemes.find(t => t.toLowerCase() === target)
        if (!match) return false

        if (root.currentTheme !== match || forceApply) {
            root.selectTheme(match)
        }
        return true
    }

    Connections {
        target: ui
        function onActiveThemeChanged() {
            root.syncWallpaperToTheme(true)
        }
    }

    // Active MPRIS Player (prefers currently playing, falls back to first registered)
    readonly property var activePlayer: {
        const list = Mpris.players.values
        if (!list || list.length === 0) return null
        for (let i = 0; i < list.length; i++) {
            if (list[i].isPlaying) return list[i]
        }
        return list[0]
    }

    // System & Weather State
    property int cpuPercent: 0
    property real prevCpuTotal: 0
    property real prevCpuIdle: 0

    property string memText: "--G"
    property int memPercent: 0

    property string weatherText: "..."

    property int volumePercent: 0
    property string volumeText: "--%"
    property bool isMuted: false

    property string osText: "--"

    // Wallpaper State (~/Pictures/Wallpapers/<theme>/)
    property var wallpaperMap: ({})      // { "themeName": ["/full/path/img.png", ...], ... }
    property var wallpaperThemes: []     // ["all", "nord", ...]
    property string currentTheme: "all"
    property int wallpaperIndex: 0
    property string currentWallpaper: ""

    readonly property var currentThemeFiles: {
        const list = root.wallpaperMap[root.currentTheme]
        return list ? list : []
    }

    function scanWallpapers() {
        root.wallpaperMap = ({})
        wpScanProc.running = true
    }

    function applyWallpaperAt(idx) {
        const files = root.currentThemeFiles
        if (!files || files.length === 0) return
        const count = files.length
        const safeIdx = ((idx % count) + count) % count
        root.wallpaperIndex = safeIdx
        const filePath = files[safeIdx]
        root.currentWallpaper = filePath

        wpSetProc.command = [
            "/bin/sh", "-c",
            "wp=\"$1\"; " +
            "for m in $(hyprctl monitors | awk '/^Monitor / {print $2}'); do " +
            "  hyprctl hyprpaper wallpaper \"${m},${wp},cover\" >/dev/null 2>&1; " +
            "done",
            "sh", filePath
        ]
        wpSetProc.running = true
    }

    function randomWallpaper() {
        const files = root.currentThemeFiles
        if (!files || files.length === 0) return
        if (files.length === 1) {
            applyWallpaperAt(0)
            return
        }
        let nextIdx = Math.floor(Math.random() * (files.length - 1))
        if (nextIdx >= root.wallpaperIndex) {
            nextIdx += 1
        }
        applyWallpaperAt(nextIdx)
    }

    function nextWallpaper() {
        randomWallpaper()
    }

    function prevWallpaper() {
        applyWallpaperAt(root.wallpaperIndex - 1)
    }

    function selectTheme(themeName) {
        root.currentTheme = themeName
        root.wallpaperIndex = -1
        randomWallpaper()
    }

    // Scan ~/Pictures/Wallpapers and its theme subdirectories
    Process {
        id: wpScanProc
        command: [
            "/bin/sh", "-c",
            "DIR=\"$HOME/Pictures/Wallpapers\"; " +
            "[ -d \"$DIR\" ] || exit 0; " +
            "find -L \"$DIR\" -maxdepth 2 -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \\) | sort | while IFS= read -r f; do " +
            "  rel=\"${f#$DIR/}\"; " +
            "  case \"$rel\" in " +
            "    */*) theme=\"${rel%%/*}\" ;; " +
            "    *)   theme=\"root\" ;; " +
            "  esac; " +
            "  printf '%s|%s\\n' \"$theme\" \"$f\"; " +
            "done"
        ]
        running: true

        stdout: SplitParser {
            onRead: data => {
                const line = data.trim()
                const sep = line.indexOf("|")
                if (sep <= 0) return
                const theme = line.slice(0, sep)
                const path = line.slice(sep + 1)

                const map = Object.assign({}, root.wallpaperMap)
                if (!map["all"]) map["all"] = []
                map["all"] = map["all"].concat([path])

                if (!map[theme]) map[theme] = []
                map[theme] = map[theme].concat([path])

                root.wallpaperMap = map
            }
        }

        onExited: (exitCode, exitStatus) => {
            const keys = Object.keys(root.wallpaperMap).filter(k => k !== "all").sort()
            root.wallpaperThemes = (root.wallpaperMap["all"] && root.wallpaperMap["all"].length > 0)
                ? ["all"].concat(keys)
                : keys

            // Prefer the subdirectory matching ui.activeTheme (e.g., nord, tokyoNight, gruvbox)
            if (!root.syncWallpaperToTheme(true)) {
                if (root.wallpaperThemes.length > 0 && !root.wallpaperMap[root.currentTheme]) {
                    root.currentTheme = root.wallpaperThemes[0]
                }
                if (root.currentThemeFiles.length > 0 && root.currentWallpaper === "") {
                    root.wallpaperIndex = -1
                    root.randomWallpaper()
                }
            }
        }
    }

    Process {
        id: wpSetProc
    }

    // 0. System OS & Release Reader (uname -sr)
    Process {
        id: unameProc
        command: ["/usr/bin/uname", "-sr"]
        running: true

        stdout: SplitParser {
            onRead: data => {
                const trimmed = data.trim()
                if (trimmed.length > 0) {
                    root.osText = trimmed
                }
            }
        }
    }

    // 1. FreeBSD sysctl CPU & Memory Reader
    Process {
        id: sysctlProc
        command: [
            "/bin/sh", "-c",
            "printf '%s|%s\\n' \"$(sysctl -n kern.cp_time)\" \"$(sysctl -n hw.pagesize vm.stats.vm.v_page_count vm.stats.vm.v_free_count vm.stats.vm.v_inactive_count vm.stats.vm.v_laundry_count | tr '\\n' ' ')\""
        ]
        running: true

        stdout: SplitParser {
            onRead: data => {
                const parts = data.trim().split("|")
                if (parts.length !== 2) return

                const cpu = parts[0].trim().split(/\s+/).map(Number)
                if (cpu.length >= 5) {
                    const idle = cpu[4]
                    const total = cpu[0] + cpu[1] + cpu[2] + cpu[3] + idle
                    if (root.prevCpuTotal > 0 && total > root.prevCpuTotal) {
                        const dTotal = total - root.prevCpuTotal
                        const dIdle = idle - root.prevCpuIdle
                        root.cpuPercent = Math.max(0, Math.min(100, Math.round(((dTotal - dIdle) / dTotal) * 100)))
                    }
                    root.prevCpuTotal = total
                    root.prevCpuIdle = idle
                }

                const vm = parts[1].trim().split(/\s+/).map(Number)
                if (vm.length >= 5 && vm[1] > 0) {
                    const pageSize = vm[0]
                    const totalPages = vm[1]
                    const availPages = vm[2] + vm[3] + vm[4]
                    const usedBytes = Math.max(0, totalPages - availPages) * pageSize
                    const usedGiB = usedBytes / (1024 * 1024 * 1024)
                    root.memText = usedGiB.toFixed(1) + "G"
                    root.memPercent = Math.round(((totalPages - availPages) / totalPages) * 100)
                }
            }
        }
    }

    // 2. wttr.in Weather Reader (Fahrenheit, one-line condition + temp)
    Process {
        id: weatherProc
        command: [
            "/bin/sh", "-c",
            "curl -sf --max-time 5 'https://wttr.in/Pontiac,MI?format=%c+%t&u' | tr -s ' '"
        ]
        running: true

        stdout: SplitParser {
            onRead: data => {
                const trimmed = data.trim()
                if (trimmed.length > 0 && !trimmed.startsWith("Unknown")) {
                    root.weatherText = trimmed
                }
            }
        }
    }

    // 3. FreeBSD mixer(8) Volume & Mute Reader
    Process {
        id: mixerReadProc
        command: ["/usr/sbin/mixer", "-o", "vol"]
        running: true

        stdout: SplitParser {
            onRead: data => {
                const line = data.trim()
                if (line.startsWith("vol.volume=")) {
                    const match = line.match(/vol\.volume=([0-9]+(?:\.[0-9]+)?)/)
                    if (match) {
                        const pct = Math.round(parseFloat(match[1]) * 100)
                        if (Number.isFinite(pct)) {
                            root.volumePercent = Math.max(0, Math.min(100, pct))
                            root.volumeText = root.volumePercent + "%"
                        }
                    }
                } else if (line.startsWith("vol.mute=")) {
                    const val = line.split("=")[1]
                    root.isMuted = (val === "1" || val === "on")
                }
            }
        }
    }

    Process {
        id: mixerSetProc
        onExited: mixerReadProc.running = true
    }

    function runMixer(arg) {
        mixerSetProc.command = ["/usr/sbin/mixer", arg]
        mixerSetProc.running = true
    }

    // Timers: 2s for sysctl/mixer, 15m for wttr.in, 1s for clock
    Timer {
        interval: 2000
        running: true
        repeat: true
        onTriggered: {
            sysctlProc.running = true
            mixerReadProc.running = true
        }
    }

    Timer {
        interval: 900000
        running: true
        repeat: true
        onTriggered: weatherProc.running = true
    }

    property string clockText: ""

    function updateClock() {
        root.clockText = Qt.formatDateTime(new Date(), "ddd MMM d  h:mm AP")
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.updateClock()
    }

    // Top Bar Window per Screen
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: barWindow
            required property var modelData
            screen: modelData

            property bool mediaPinned: false
            property bool wpMenuOpen: false

            readonly property bool showMediaPopup: root.activePlayer !== null
                && (mediaPillHover.containsMouse || popupHover.containsMouse || mediaPinned)

            anchors {
                top: true
                left: true
                right: true
            }
            margins {
                top: (ui.barMode === "full" || ui.barMode === "notch") ? 0 : ui.barMargin
                left: ui.barMode === "dock" ? ui.barMargin : 0
                right: ui.barMode === "dock" ? ui.barMargin : 0
            }

            implicitHeight: ui.barHeight
            color: root.nord0

            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: root.nord3
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8

                // LEFT: Hyprland Named Workspaces (1-5: term, surf, edit, file, misc)
                Row {
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 4

                    Repeater {
                        model: ["term", "surf", "edit", "file", "misc"]

                        Rectangle {
                            required property int index
                            required property string modelData
                            readonly property int wsId: index + 1
                            readonly property var wsObj: Hyprland.workspaces.values.find(w => w.id === wsId)
                            readonly property bool isFocused: Hyprland.focusedWorkspace?.id === wsId
                            readonly property bool isOccupied: wsObj !== undefined

                            width: wsLabel.implicitWidth + 14
                            height: 22
                            radius: 4
                            color: isFocused ? root.nord8 : (wsMouse.containsMouse ? root.nord2 : (isOccupied ? root.nord1 : "transparent"))
                            border.width: isOccupied && !isFocused ? 1 : 0
                            border.color: root.nord3

                            Text {
                                id: wsLabel
                                anchors.centerIn: parent
                                text: modelData
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 12
                                font.bold: isFocused
                                color: isFocused ? root.nord0 : (isOccupied ? root.nord6 : root.nord3)
                            }

                            MouseArea {
                                id: wsMouse
                                anchors.fill: parent
                                z: 1
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton
                                cursorShape: Qt.PointingHandCursor

                                onClicked: {
                                    if (wsObj && typeof wsObj.activate === "function") {
                                        wsObj.activate()
                                    } else {
                                        Hyprland.dispatch("workspace " + wsId)
                                    }
                                }

                                onWheel: wheel => {
                                    const current = Hyprland.focusedWorkspace?.id ?? 1
                                    if (wheel.angleDelta.y > 0 && current > 1) {
                                        Hyprland.dispatch("workspace " + (current - 1))
                                    } else if (wheel.angleDelta.y < 0 && current < 5) {
                                        Hyprland.dispatch("workspace " + (current + 1))
                                    }
                                }
                            }
                        }
                    }
                }

                // CENTER: Active Window Title
                Text {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: Hyprland.activeToplevel?.title ?? "FreeBSD"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 12
                    color: root.nord4
                }

                // RIGHT: MPRIS | OS | CPU | RAM | Weather | Wallpaper | Volume | Clock | UI
                Row {
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 6

                    // MPRIS Now-Playing Pill
                    Rectangle {
                        id: mediaPill
                        visible: root.activePlayer !== null
                        height: 22
                        width: Math.min(240, mediaRow.implicitWidth + 16)
                        radius: 4
                        color: barWindow.mediaPinned ? root.nord2 : root.nord1
                        border.width: 1
                        border.color: root.activePlayer?.isPlaying ? root.nord8 : root.nord3

                        Row {
                            id: mediaRow
                            anchors.centerIn: parent
                            width: Math.min(224, implicitWidth)
                            spacing: 6

                            Text {
                                text: root.activePlayer?.isPlaying ? "▶" : "⏸"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                                color: root.activePlayer?.isPlaying ? root.nord8 : root.nord9
                            }

                            Text {
                                width: Math.min(196, implicitWidth)
                                text: {
                                    if (!root.activePlayer) return ""
                                    const artist = root.activePlayer.trackArtist
                                    const title = root.activePlayer.trackTitle || "Playing"
                                    return artist ? (artist + " - " + title) : title
                                }
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 12
                                color: root.nord6
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }
                        }

                        MouseArea {
                            id: mediaPillHover
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor

                            onClicked: mouse => {
                                if (!root.activePlayer) return
                                if (mouse.button === Qt.LeftButton && root.activePlayer.canTogglePlaying) {
                                    root.activePlayer.togglePlaying()
                                } else if (mouse.button === Qt.RightButton) {
                                    barWindow.mediaPinned = !barWindow.mediaPinned
                                }
                            }

                            onWheel: wheel => {
                                if (!root.activePlayer) return
                                if (wheel.angleDelta.y > 0 && root.activePlayer.canGoNext) {
                                    root.activePlayer.next()
                                } else if (wheel.angleDelta.y < 0 && root.activePlayer.canGoPrevious) {
                                    root.activePlayer.previous()
                                }
                            }
                        }
                    }

                    // OS & Release Pill (uname -sr)
                    Rectangle {
                        height: 22
                        width: osLabel.implicitWidth + 16
                        radius: 4
                        color: root.nord1
                        border.width: 1
                        border.color: root.nord3

                        Text {
                            id: osLabel
                            anchors.centerIn: parent
                            text: root.osText
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 12
                            color: root.nord6
                        }
                    }

                    // CPU Pill
                    Rectangle {
                        height: 22
                        width: cpuRow.implicitWidth + 16
                        radius: 4
                        color: root.nord1
                        border.width: 1
                        border.color: root.cpuPercent >= 85 ? root.nord11 : root.nord3

                        Row {
                            id: cpuRow
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: "CPU"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                                font.bold: true
                                color: root.cpuPercent >= 85 ? root.nord11 : (root.cpuPercent >= 60 ? root.nord13 : root.nord8)
                            }

                            Text {
                                text: root.cpuPercent + "%"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 12
                                color: root.nord6
                            }
                        }
                    }

                    // RAM Pill
                    Rectangle {
                        height: 22
                        width: memRow.implicitWidth + 16
                        radius: 4
                        color: root.nord1
                        border.width: 1
                        border.color: root.memPercent >= 85 ? root.nord11 : root.nord3

                        Row {
                            id: memRow
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: "RAM"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                                font.bold: true
                                color: root.memPercent >= 85 ? root.nord11 : root.nord9
                            }

                            Text {
                                text: root.memText
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 12
                                color: root.nord6
                            }
                        }
                    }

                    // Weather Pill (Click to force refresh)
                    Rectangle {
                        height: 22
                        width: weatherLabel.implicitWidth + 16
                        radius: 4
                        color: root.nord1
                        border.width: 1
                        border.color: root.nord3

                        Text {
                            id: weatherLabel
                            anchors.centerIn: parent
                            text: root.weatherText
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 12
                            color: root.nord6
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: weatherProc.running = true
                        }
                    }

                    // Wallpaper Pill (Left-click = Random, Wheel = Random/Prev, Right-click = Theme Subdir Menu)
                    Rectangle {
                        id: wpPill
                        height: 22
                        width: wpRow.implicitWidth + 16
                        radius: 4
                        color: barWindow.wpMenuOpen ? root.nord2 : root.nord1
                        border.width: 1
                        border.color: barWindow.wpMenuOpen ? root.nord8 : root.nord3

                        Row {
                            id: wpRow
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: "\uf03e"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 12
                                color: root.nord8
                            }

                            Text {
                                text: root.currentTheme
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 12
                                color: root.nord6
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor

                            onClicked: mouse => {
                                if (mouse.button === Qt.LeftButton) {
                                    root.nextWallpaper()
                                } else if (mouse.button === Qt.RightButton) {
                                    barWindow.wpMenuOpen = !barWindow.wpMenuOpen
                                }
                            }

                            onWheel: wheel => {
                                if (wheel.angleDelta.y > 0) {
                                    root.nextWallpaper()
                                } else if (wheel.angleDelta.y < 0) {
                                    root.prevWallpaper()
                                }
                            }
                        }
                    }

                    // Interactive Volume Pill (Click = Mute, Scroll = +/-5%)
                    Rectangle {
                        height: 22
                        width: volRow.implicitWidth + 16
                        radius: 4
                        color: root.nord1
                        border.width: 1
                        border.color: root.isMuted ? root.nord11 : root.nord3

                        Row {
                            id: volRow
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: {
                                    if (root.isMuted || root.volumePercent === 0)
                                        return "\uf026"
                                    if (root.volumePercent < 34)
                                        return "\uf027"
                                    return "\uf028"
                                }
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 12
                                color: root.isMuted ? root.nord11 : root.nord8
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.runMixer("vol.mute=toggle")
                            onWheel: wheel => {
                                if (wheel.angleDelta.y > 0) {
                                    root.runMixer("vol=+5%")
                                } else if (wheel.angleDelta.y < 0) {
                                    root.runMixer("vol=-5%")
                                }
                            }
                        }
                    }

                    // Date & Time Pill
                    Rectangle {
                        height: 22
                        width: clockLabel.implicitWidth + 16
                        radius: 4
                        color: root.nord1
                        border.width: 1
                        border.color: root.nord3

                        Text {
                            id: clockLabel
                            anchors.centerIn: parent
                            text: root.clockText
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 12
                            color: root.nord6
                        }
                    }

                    // UI Settings Toggle Pill
                    Rectangle {
                        height: 22
                        width: uiBtnLabel.implicitWidth + 14
                        radius: 4
                        color: ui.isOpen ? root.nord8 : root.nord1
                        border.width: 1
                        border.color: ui.isOpen ? root.nord8 : root.nord3

                        Text {
                            id: uiBtnLabel
                            anchors.centerIn: parent
                            text: "UI"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 11
                            font.bold: true
                            color: ui.isOpen ? root.nord0 : root.nord8
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ui.isOpen = !ui.isOpen
                        }
                    }
                }
            }

            // Wallpaper Theme Subdirectory Selector Popup
            PopupWindow {
                id: wpPopup
                anchor.window: barWindow
                anchor.rect.x: wpPill.mapToItem(null, 0, 0).x
                anchor.rect.y: barWindow.height + 6
                anchor.rect.width: wpPill.width
                anchor.rect.height: 1

                visible: barWindow.wpMenuOpen
                implicitWidth: 210
                implicitHeight: wpCol.implicitHeight + 16
                color: "transparent"

                Rectangle {
                    anchors.fill: parent
                    radius: 6
                    color: root.nord0
                    border.width: 2
                    border.color: root.nord8

                    ColumnLayout {
                        id: wpCol
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                Layout.fillWidth: true
                                text: "WALLPAPER THEME"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                                font.bold: true
                                color: root.nord8
                            }

                            // Rescan directory button
                            Rectangle {
                                width: 20
                                height: 18
                                radius: 4
                                color: rescanMouse.containsMouse ? root.nord2 : root.nord1
                                border.width: 1
                                border.color: root.nord3

                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf021"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                    color: root.nord6
                                }

                                MouseArea {
                                    id: rescanMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.scanWallpapers()
                                }
                            }
                        }

                        Repeater {
                            model: root.wallpaperThemes

                            Rectangle {
                                required property string modelData
                                readonly property bool isSelected: root.currentTheme === modelData
                                readonly property int itemCount: root.wallpaperMap[modelData] ? root.wallpaperMap[modelData].length : 0

                                Layout.fillWidth: true
                                height: 24
                                radius: 4
                                color: isSelected ? root.nord8 : (themeItemMouse.containsMouse ? root.nord2 : root.nord1)
                                border.width: 1
                                border.color: isSelected ? root.nord8 : root.nord3

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        font.bold: isSelected
                                        color: isSelected ? root.nord0 : root.nord6
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: itemCount
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 10
                                        color: isSelected ? root.nord0 : root.nord4
                                    }
                                }

                                MouseArea {
                                    id: themeItemMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.selectTheme(modelData)
                                        barWindow.wpMenuOpen = false
                                    }
                                }
                            }
                        }

                        Text {
                            visible: root.wallpaperThemes.length === 0
                            Layout.fillWidth: true
                            text: "No images in ~/Pictures/Wallpapers"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 10
                            color: root.nord4
                            wrapMode: Text.WordWrap
                        }
                    }
                }
            }

            // Album Art & Transport Popup anchored beneath mediaPill
            PopupWindow {
                id: mediaPopup
                anchor.window: barWindow
                anchor.rect.x: mediaPill.mapToItem(null, 0, 0).x
                anchor.rect.y: barWindow.height + 6
                anchor.rect.width: mediaPill.width
                anchor.rect.height: 1

                visible: barWindow.showMediaPopup
                implicitWidth: 320
                implicitHeight: 108
                color: "transparent"

                MouseArea {
                    id: popupHover
                    anchors.fill: parent
                    hoverEnabled: true
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 6
                    color: root.nord0
                    border.width: 2
                    border.color: root.nord8

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: 84
                            Layout.preferredHeight: 84
                            radius: 4
                            color: root.nord1
                            border.width: 1
                            border.color: root.nord3
                            clip: true

                            Image {
                                id: coverImg
                                anchors.fill: parent
                                source: root.activePlayer?.trackArtUrl ?? ""
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }

                            Text {
                                visible: coverImg.status !== Image.Ready
                                anchors.centerIn: parent
                                text: "♫"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 28
                                color: root.nord8
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 4

                            Text {
                                Layout.fillWidth: true
                                text: root.activePlayer?.trackTitle || "Unknown Title"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 12
                                font.bold: true
                                color: root.nord6
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.activePlayer?.trackArtist || "Unknown Artist"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                                color: root.nord8
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.activePlayer?.trackAlbum || (root.activePlayer?.identity ?? "")
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                                color: root.nord4
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }

                            Item { Layout.fillHeight: true }

                            Row {
                                spacing: 8

                                Rectangle {
                                    width: 28
                                    height: 22
                                    radius: 4
                                    color: prevMouse.containsMouse ? root.nord2 : root.nord1
                                    border.width: 1
                                    border.color: root.nord3
                                    opacity: root.activePlayer?.canGoPrevious ? 1.0 : 0.45

                                    Text {
                                        anchors.centerIn: parent
                                        text: "⏮"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        color: root.nord6
                                    }

                                    MouseArea {
                                        id: prevMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (root.activePlayer?.canGoPrevious) root.activePlayer.previous()
                                    }
                                }

                                Rectangle {
                                    width: 34
                                    height: 22
                                    radius: 4
                                    color: playMouse.containsMouse ? root.nord9 : root.nord8
                                    opacity: root.activePlayer?.canTogglePlaying ? 1.0 : 0.45

                                    Text {
                                        anchors.centerIn: parent
                                        text: root.activePlayer?.isPlaying ? "⏸" : "▶"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: root.nord0
                                    }

                                    MouseArea {
                                        id: playMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (root.activePlayer?.canTogglePlaying) root.activePlayer.togglePlaying()
                                    }
                                }

                                Rectangle {
                                    width: 28
                                    height: 22
                                    radius: 4
                                    color: nextMouse.containsMouse ? root.nord2 : root.nord1
                                    border.width: 1
                                    border.color: root.nord3
                                    opacity: root.activePlayer?.canGoNext ? 1.0 : 0.45

                                    Text {
                                        anchors.centerIn: parent
                                        text: "⏭"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        color: root.nord6
                                    }

                                    MouseArea {
                                        id: nextMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (root.activePlayer?.canGoNext) root.activePlayer.next()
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
