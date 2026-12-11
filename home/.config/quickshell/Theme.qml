import "."
pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: root

    readonly property var palettes: ({
        tokyoNight: {
            bg: "#1a1b26",
            surface: "#24283b",
            border: "#414868",
            fg: "#c0caf5",
            muted: "#565f89",
            accent: "#7aa2f7"
        },
        nord: {
            bg: "#2e3440",
            surface: "#3b4252",
            border: "#4c566a",
            fg: "#eceff4",
            muted: "#81a1c1",
            accent: "#88c0d0"
        },
        gruvbox: {
            bg: "#282828",
            surface: "#3c3836",
            border: "#504945",
            fg: "#ebdbb2",
            muted: "#928374",
            accent: "#fabd2f"
        }
    })

    // Explicitly depend on State.activeTheme in every color binding
    readonly property color bg: (palettes[State.activeTheme] || palettes.tokyoNight).bg
    readonly property color surface: (palettes[State.activeTheme] || palettes.tokyoNight).surface
    readonly property color border: (palettes[State.activeTheme] || palettes.tokyoNight).border
    readonly property color fg: (palettes[State.activeTheme] || palettes.tokyoNight).fg
    readonly property color muted: (palettes[State.activeTheme] || palettes.tokyoNight).muted
    readonly property color accent: (palettes[State.activeTheme] || palettes.tokyoNight).accent

    function syncSystemTheme() {
        const p = palettes[State.activeTheme] || palettes.tokyoNight
        const scriptPath = Qt.resolvedUrl("apply-theme.sh").toString().replace(/^file:\/\//, "")
        console.log("Syncing theme via:", scriptPath, State.activeTheme)
        Quickshell.execDetached([
            "/bin/sh",
            scriptPath,
            State.activeTheme,
            p.bg,
            p.surface,
            p.border,
            p.fg,
            p.accent
        ])
    }

    Component.onCompleted: syncSystemTheme()
    Connections {
        target: State
        function onActiveThemeChanged() {
            console.log("Theme detected State.activeTheme change:", State.activeTheme)
            root.syncSystemTheme()
        }
    }
}
