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
    property string weatherDetails: ""
    property var forecastDays: []

    property int volumePercent: 0
    property string volumeText: "--%"
    property bool isMuted: false

    property string osText: "--"
    property string uptimeText: "up --"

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

    function weatherIconForDesc(desc) {
        const d = (desc || "").toLowerCase()
        if (d.includes("thunder")) return "⛈"
        if (d.includes("snow") || d.includes("blizzard") || d.includes("sleet") || d.includes("ice")) return "❄"
        if (d.includes("rain") || d.includes("drizzle") || d.includes("shower")) return "🌧"
        if (d.includes("fog") || d.includes("mist") || d.includes("haze")) return "🌫"
        if (d.includes("overcast")) return "☁"
        if (d.includes("partly") || d.includes("cloud")) return "⛅"
        if (d.includes("clear") || d.includes("sunny")) return "☀"
        return "🌡"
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

    Process {
        id: themeApplyProc
    }

    function applyDesktopTheme(themeName) {
        ui.activeTheme = themeName
        themeApplyProc.command = [
            "/bin/sh", "-c",
            "\"$HOME/.config/quickshell/apply-theme.sh\" \"$1\"",
            "sh", themeName
        ]
        themeApplyProc.running = true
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

            // Prefer the subdirectory matching ui.activeTheme (e.g., nord, tokyoNight, gruvbox, miami)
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

    // 0b. System Uptime Reader (refreshed when calendar opens)
    Process {
        id: uptimeProc
        command: ["/bin/sh", "-c", "uptime | sed 's/.*up \\([^,]*\\).*/up \\1/'"]

        stdout: SplitParser {
            onRead: data => {
                const trimmed = data.trim()
                if (trimmed.length > 0) {
                    root.uptimeText = trimmed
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

    // 2. wttr.in JSON Reader (Current + 3-Day Forecast for Pontiac, MI)
    Process {
        id: weatherProc
        command: [
            "/bin/sh", "-c",
            "curl -sf --max-time 8 'https://wttr.in/Pontiac,MI?format=j1' | tr -d '\\n'"
        ]
        running: true

        stdout: SplitParser {
            onRead: data => {
                const raw = data.trim()
                if (!raw.startsWith("{")) return
                try {
                    const obj = JSON.parse(raw)
                    const cur = obj.current_condition && obj.current_condition[0]
                    if (cur) {
                        const desc = (cur.weatherDesc && cur.weatherDesc[0] && cur.weatherDesc[0].value) || ""
                        const tempF = cur.temp_F || "--"
                        const feelsF = cur.FeelsLikeF || tempF
                        const humidity = cur.humidity || "--"
                        const windMph = cur.windspeedMiles || "--"
                        const icon = root.weatherIconForDesc(desc)

                        root.weatherText = icon + " +" + tempF + "°F"
                        root.weatherDetails = desc + " • Feels " + feelsF + "°F • Humidity " + humidity + "% • Wind " + windMph + " mph"
                    }

                    if (Array.isArray(obj.weather)) {
                        const days = []
                        const dayNames = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
                        for (let i = 0; i < Math.min(3, obj.weather.length); i++) {
                            const w = obj.weather[i]
                            const slots = w.hourly || []
                            const mid = slots[Math.min(4, Math.floor(slots.length / 2))] || {}
                            const wDesc = (mid.weatherDesc && mid.weatherDesc[0] && mid.weatherDesc[0].value) || ""
                            const chanceRain = mid.chanceofrain || "0"

                            let label = w.date
                            if (i === 0) {
                                label = "Today"
                            } else if (w.date) {
                                const parts = w.date.split("-").map(Number)
                                if (parts.length === 3) {
                                    const dt = new Date(parts[0], parts[1] - 1, parts[2])
                                    label = dayNames[dt.getDay()] + " " + parts[1] + "/" + parts[2]
                                }
                            }

                            days.push({
                                label: label,
                                icon: root.weatherIconForDesc(wDesc),
                                desc: wDesc,
                                highF: w.maxtempF || "--",
                                lowF: w.mintempF || "--",
                                rain: chanceRain + "%"
                            })
                        }
                        root.forecastDays = days
                    }
                } catch (e) {
                    // Keep previous valid weather state on transient network/parse error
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
        root.clockText = Qt.formatDateTime(new Date(), "ddd, MMM d  h:mm AP")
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
            property bool calendarOpen: false
            property bool weatherMenuOpen: false
            property bool themeMenuOpen: false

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

                // Spacer pushing right pills to the right edge while clockPill stays dead-center
                Item {
                    Layout.fillWidth: true
                }

                // RIGHT: MPRIS | OS | CPU | RAM | Weather | Wallpaper | Volume | UI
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

                    // Weather Pill (Left-click = 3-Day Forecast Popup, Right-click = Force Refresh)
                    Rectangle {
                        id: weatherPill
                        height: 22
                        width: weatherLabel.implicitWidth + 16
                        radius: 4
                        color: barWindow.weatherMenuOpen || weatherMouse.containsMouse ? root.nord2 : root.nord1
                        border.width: 1
                        border.color: barWindow.weatherMenuOpen ? root.nord8 : root.nord3

                        Text {
                            id: weatherLabel
                            anchors.centerIn: parent
                            text: root.weatherText
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 12
                            color: root.nord6
                        }

                        MouseArea {
                            id: weatherMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.LeftButton) {
                                    barWindow.weatherMenuOpen = !barWindow.weatherMenuOpen
                                } else if (mouse.button === Qt.RightButton) {
                                    weatherProc.running = true
                                }
                            }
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

                    // UI Settings Toggle (Left) + Theme Switcher Menu (Right)
                    Rectangle {
                        id: uiPill
                        height: 22
                        width: uiBtnLabel.implicitWidth + 14
                        radius: 4
                        color: (ui.isOpen || barWindow.themeMenuOpen) ? root.nord8 : root.nord1
                        border.width: 1
                        border.color: (ui.isOpen || barWindow.themeMenuOpen) ? root.nord8 : root.nord3

                        Text {
                            id: uiBtnLabel
                            anchors.centerIn: parent
                            text: "UI"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 11
                            font.bold: true
                            color: (ui.isOpen || barWindow.themeMenuOpen) ? root.nord0 : root.nord8
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.LeftButton) {
                                    barWindow.themeMenuOpen = false
                                    ui.isOpen = !ui.isOpen
                                } else if (mouse.button === Qt.RightButton) {
                                    barWindow.themeMenuOpen = !barWindow.themeMenuOpen
                                }
                            }
                        }
                    }
                }
            }

            // Dismiss theme popup when clicking anywhere outside
            HyprlandFocusGrab {
                windows: [ themePopup ]
                active: barWindow.themeMenuOpen
                onCleared: barWindow.themeMenuOpen = false
            }

            // Quick Desktop Theme Switcher Popup anchored beneath uiPill
            PopupWindow {
                id: themePopup
                anchor.window: barWindow
                anchor.rect.x: Math.max(10, uiPill.mapToItem(null, 0, 0).x + uiPill.width - implicitWidth)
                anchor.rect.y: barWindow.height + 6
                anchor.rect.width: implicitWidth
                anchor.rect.height: 1

                visible: barWindow.themeMenuOpen
                implicitWidth: 190
                implicitHeight: themeCol.implicitHeight + 16
                color: "transparent"

                Rectangle {
                    anchors.fill: parent
                    radius: 6
                    color: root.nord0
                    border.width: 2
                    border.color: root.nord8

                    ColumnLayout {
                        id: themeCol
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 4

                        Text {
                            Layout.fillWidth: true
                            text: "DESKTOP THEME"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 10
                            font.bold: true
                            color: root.nord8
                        }

                        Repeater {
                            model: [
                                { id: "miami",      label: "miami",      swatch: "#8cd4e6" },
                                { id: "nord",       label: "nord",       swatch: "#88c0d0" },
                                { id: "tokyoNight", label: "tokyoNight", swatch: "#bb9af7" },
                                { id: "gruvbox",    label: "gruvbox",    swatch: "#fabd2f" }
                            ]

                            Rectangle {
                                required property var modelData
                                readonly property bool isCurrent: (ui.activeTheme || "").toLowerCase() === modelData.id.toLowerCase()

                                Layout.fillWidth: true
                                height: 24
                                radius: 4
                                color: isCurrent ? root.nord8 : (themeBtnMouse.containsMouse ? root.nord2 : root.nord1)
                                border.width: 1
                                border.color: isCurrent ? root.nord8 : root.nord3

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    Rectangle {
                                        width: 10
                                        height: 10
                                        radius: 2
                                        color: modelData.swatch
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.label
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        font.bold: isCurrent
                                        color: isCurrent ? root.nord0 : root.nord6
                                    }
                                }

                                MouseArea {
                                    id: themeBtnMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.applyDesktopTheme(modelData.id)
                                        barWindow.themeMenuOpen = false
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // CENTER: Clickable Date & Time Pill (locked to horizontal midpoint of barWindow)
            Rectangle {
                id: clockPill
                anchors.centerIn: parent
                height: 22
                width: clockRow.implicitWidth + 16
                radius: 4
                color: barWindow.calendarOpen || clockMouse.containsMouse ? root.nord2 : root.nord1
                border.width: 1
                border.color: barWindow.calendarOpen ? root.nord8 : root.nord3

                Row {
                    id: clockRow
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        text: "󰥔"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 12
                        color: root.nord8
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        id: clockLabel
                        text: root.clockText
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 12
                        color: root.nord6
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: clockMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: barWindow.calendarOpen = !barWindow.calendarOpen
                }
            }

            // Dismiss calendar popup when clicking anywhere outside
            HyprlandFocusGrab {
                windows: [ calendarPopup ]
                active: barWindow.calendarOpen
                onCleared: barWindow.calendarOpen = false
            }

            // Omarchy / Ryuku-Style Minimalist Calendar Popup
            PopupWindow {
                id: calendarPopup
                anchor.window: barWindow
                anchor.rect.x: Math.round((barWindow.width - implicitWidth) / 2)
                anchor.rect.y: barWindow.height + 6
                anchor.rect.width: implicitWidth
                anchor.rect.height: 1

                visible: barWindow.calendarOpen
                implicitWidth: 276
                implicitHeight: calCol.implicitHeight + 24
                color: "transparent"

                property date viewDate: new Date()
                readonly property date today: new Date()

                function shiftMonth(delta) {
                    viewDate = new Date(viewDate.getFullYear(), viewDate.getMonth() + delta, 1)
                }

                function resetToday() {
                    viewDate = new Date()
                }

                function isoWeekNumber(d) {
                    const date = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()))
                    const dayNum = date.getUTCDay() || 7
                    date.setUTCDate(date.getUTCDate() + 4 - dayNum)
                    const yearStart = new Date(Date.UTC(date.getUTCFullYear(), 0, 1))
                    return Math.ceil((((date - yearStart) / 86400000) + 1) / 7)
                }

                function buildDays(refDate) {
                    const year = refDate.getFullYear()
                    const month = refDate.getMonth()
                    const firstWeekday = new Date(year, month, 1).getDay()
                    const daysInMonth = new Date(year, month + 1, 0).getDate()
                    const daysInPrev = new Date(year, month, 0).getDate()

                    const cells = []
                    for (let i = firstWeekday - 1; i >= 0; i--) {
                        cells.push({ day: daysInPrev - i, currentMonth: false, isToday: false })
                    }
                    for (let d = 1; d <= daysInMonth; d++) {
                        const isNow = (d === today.getDate() &&
                                       month === today.getMonth() &&
                                       year === today.getFullYear())
                        cells.push({ day: d, currentMonth: true, isToday: isNow })
                    }
                    const rem = 42 - cells.length
                    for (let n = 1; n <= rem; n++) {
                        cells.push({ day: n, currentMonth: false, isToday: false })
                    }
                    return cells
                }

                onVisibleChanged: {
                    if (visible) {
                        resetToday()
                        uptimeProc.running = true
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 6
                    color: root.nord0
                    border.width: 2
                    border.color: root.nord8

                    ColumnLayout {
                        id: calCol
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        // Header: Month Year (click to jump back to today) + Prev/Next controls
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                Layout.fillWidth: true
                                text: Qt.formatDateTime(calendarPopup.viewDate, "MMMM yyyy")
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 13
                                font.bold: true
                                color: root.nord6

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: calendarPopup.resetToday()
                                }
                            }

                            Rectangle {
                                width: 24
                                height: 22
                                radius: 4
                                color: prevMonthMouse.containsMouse ? root.nord2 : root.nord1
                                border.width: 1
                                border.color: root.nord3

                                Text {
                                    anchors.centerIn: parent
                                    text: "‹"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 14
                                    color: root.nord6
                                }

                                MouseArea {
                                    id: prevMonthMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: calendarPopup.shiftMonth(-1)
                                }
                            }

                            Rectangle {
                                width: 24
                                height: 22
                                radius: 4
                                color: nextMonthMouse.containsMouse ? root.nord2 : root.nord1
                                border.width: 1
                                border.color: root.nord3

                                Text {
                                    anchors.centerIn: parent
                                    text: "›"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 14
                                    color: root.nord6
                                }

                                MouseArea {
                                    id: nextMonthMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: calendarPopup.shiftMonth(1)
                                }
                            }
                        }

                        // Thin divider
                        Rectangle {
                            Layout.fillWidth: true
                            height: 1
                            color: root.nord3
                        }

                        // Weekday Header Row
                        Grid {
                            Layout.fillWidth: true
                            columns: 7

                            Repeater {
                                model: ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"]

                                delegate: Item {
                                    required property int index
                                    required property string modelData
                                    width: calCol.width / 7
                                    height: 20

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: (index === 0 || index === 6) ? root.nord8 : root.nord4
                                    }
                                }
                            }
                        }

                        // 6x7 Calendar Day Grid
                        Grid {
                            Layout.fillWidth: true
                            columns: 7

                            Repeater {
                                model: calendarPopup.buildDays(calendarPopup.viewDate)

                                delegate: Item {
                                    required property var modelData
                                    width: calCol.width / 7
                                    height: 26

                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 24
                                        height: 22
                                        radius: 4
                                        color: modelData.isToday
                                               ? root.nord8
                                               : (dayHover.containsMouse && modelData.currentMonth
                                                  ? root.nord2
                                                  : "transparent")

                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.day
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 11
                                            font.bold: modelData.isToday
                                            color: modelData.isToday
                                                   ? root.nord0
                                                   : (modelData.currentMonth ? root.nord6 : root.nord3)
                                        }

                                        MouseArea {
                                            id: dayHover
                                            anchors.fill: parent
                                            hoverEnabled: modelData.currentMonth
                                        }
                                    }
                                }
                            }
                        }

                        // Footer Divider
                        Rectangle {
                            Layout.fillWidth: true
                            height: 1
                            color: root.nord3
                        }

                        // Bottom Footer: ISO Week Number + FreeBSD Uptime
                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                Layout.fillWidth: true
                                text: "Wk " + calendarPopup.isoWeekNumber(calendarPopup.viewDate)
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                                font.bold: true
                                color: root.nord8
                            }

                            Text {
                                text: root.uptimeText
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                                color: root.nord4
                            }
                        }
                    }
                }
            }

            // Dismiss weather popup when clicking anywhere outside
            HyprlandFocusGrab {
                windows: [ weatherPopup ]
                active: barWindow.weatherMenuOpen
                onCleared: barWindow.weatherMenuOpen = false
            }

            // 3-Day Forecast Popup anchored beneath weatherPill
            PopupWindow {
                id: weatherPopup
                anchor.window: barWindow
                anchor.rect.x: Math.min(
                    barWindow.width - implicitWidth - 10,
                    Math.max(10, weatherPill.mapToItem(null, 0, 0).x + Math.round((weatherPill.width - implicitWidth) / 2))
                )
                anchor.rect.y: barWindow.height + 6
                anchor.rect.width: implicitWidth
                anchor.rect.height: 1

                visible: barWindow.weatherMenuOpen
                implicitWidth: 320
                implicitHeight: weatherCol.implicitHeight + 24
                color: "transparent"

                Rectangle {
                    anchors.fill: parent
                    radius: 6
                    color: root.nord0
                    border.width: 2
                    border.color: root.nord8

                    ColumnLayout {
                        id: weatherCol
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        // Header: Location + Refresh Button
                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                Layout.fillWidth: true
                                text: "PONTIAC, MI • 3-DAY FORECAST"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                                font.bold: true
                                color: root.nord8
                            }

                            Rectangle {
                                width: 20
                                height: 18
                                radius: 4
                                color: wxRefreshMouse.containsMouse ? root.nord2 : root.nord1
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
                                    id: wxRefreshMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: weatherProc.running = true
                                }
                            }
                        }

                        // Current Conditions Summary Line
                        Text {
                            visible: root.weatherDetails.length > 0
                            Layout.fillWidth: true
                            text: root.weatherDetails
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 11
                            color: root.nord4
                            wrapMode: Text.WordWrap
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 1
                            color: root.nord3
                        }

                        // 3-Day Cards
                        Repeater {
                            model: root.forecastDays

                            Rectangle {
                                required property var modelData
                                required property int index
                                Layout.fillWidth: true
                                height: 34
                                radius: 4
                                color: index === 0 ? root.nord2 : root.nord1
                                border.width: 1
                                border.color: index === 0 ? root.nord8 : root.nord3

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    Text {
                                        Layout.preferredWidth: 64
                                        text: modelData.label
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        font.bold: index === 0
                                        color: index === 0 ? root.nord8 : root.nord6
                                    }

                                    Text {
                                        text: modelData.icon
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 13
                                        color: root.nord6
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.desc
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        color: root.nord4
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: "💧" + modelData.rain
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 10
                                        color: root.nord9
                                    }

                                    Text {
                                        text: modelData.highF + "° / " + modelData.lowF + "°"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: root.nord6
                                    }
                                }
                            }
                        }

                        Text {
                            visible: root.forecastDays.length === 0
                            Layout.fillWidth: true
                            text: "Loading forecast..."
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 11
                            color: root.nord4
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
