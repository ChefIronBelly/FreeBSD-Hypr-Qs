import QtQuick
import Quickshell
import Quickshell.Io
import "."

Item {
    id: engine

    property string barMode: "full"
    property int barHeight: 32
    property int barMargin: 8
    property int cornerRadius: 6
    property bool widgetFill: true
    property bool widgetBorder: true
    property string activeTheme: "nord"
    property bool _syncingExternal: false
    property alias isOpen: settingsPanel.isOpen

    onBarModeChanged: { adapter.barMode = barMode; stateFile.writeAdapter() }
    onBarHeightChanged: { adapter.barHeight = barHeight; stateFile.writeAdapter() }
    onBarMarginChanged: { adapter.barMargin = barMargin; stateFile.writeAdapter() }
    onCornerRadiusChanged: {
        adapter.cornerRadius = cornerRadius
        stateFile.writeAdapter()
        syncSystemTheme()
    }
    onWidgetFillChanged: { adapter.widgetFill = widgetFill; stateFile.writeAdapter() }
    onWidgetBorderChanged: { adapter.widgetBorder = widgetBorder; stateFile.writeAdapter() }
    onActiveThemeChanged: {
        adapter.activeTheme = activeTheme
        stateFile.writeAdapter()
        if (!_syncingExternal) {
            syncSystemTheme()
        }
    }

    FileView {
        id: stateFile
        path: Qt.resolvedUrl("state.json")
        onLoaded: {
            engine.barMode = adapter.barMode
            engine.barHeight = adapter.barHeight
            engine.barMargin = adapter.barMargin
            engine.cornerRadius = adapter.cornerRadius
            engine.widgetFill = adapter.widgetFill
            engine.widgetBorder = adapter.widgetBorder
            engine.activeTheme = adapter.activeTheme
        }
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound) {
                writeAdapter()
            }
        }

        JsonAdapter {
            id: adapter
            property string barMode: "full"
            property int barHeight: 32
            property int barMargin: 8
            property int cornerRadius: 6
            property bool widgetFill: true
            property bool widgetBorder: true
            property string activeTheme: "nord"
        }
    }

    FileView {
        id: activeThemeWatcher
        path: Qt.resolvedUrl("active_theme")
        watchChanges: true
        blockLoading: true
        onFileChanged: reload()
        onLoaded: {
            const externalTheme = text().trim()
            if (externalTheme !== "" && externalTheme !== engine.activeTheme && engine.palettes[externalTheme]) {
                engine._syncingExternal = true
                engine.activeTheme = externalTheme
                engine._syncingExternal = false
            }
        }
    }

    readonly property var palettes: ({
        nord: {
            bg: "#2E3440", surface: "#3B4252", elevated: "#434C5E", border: "#4C566A",
            fg: "#D8DEE9", bright: "#ECEFF4", muted: "#81A1C1", accent: "#88C0D0",
            alert: "#BF616A", warn: "#EBCB8B"
        },
        tokyoNight: {
            bg: "#1a1b26", surface: "#24283b", elevated: "#2f3549", border: "#414868",
            fg: "#c0caf5", bright: "#c0caf5", muted: "#565f89", accent: "#7aa2f7",
            alert: "#f7768e", warn: "#e0af68"
        },
        gruvbox: {
            bg: "#282828", surface: "#3c3836", elevated: "#504945", border: "#665c54",
            fg: "#ebdbb2", bright: "#fbf1c7", muted: "#928374", accent: "#fabd2f",
            alert: "#fb4934", warn: "#fe8019"
        },
        miami: {
            bg: "#160e22", surface: "#201530", elevated: "#2e1f42", border: "#5c4573",
            fg: "#f3ebf6", bright: "#ffffff", muted: "#9d81af", accent: "#8cd4e6",
            alert: "#f195a6", warn: "#f4c487"
        }
    })

    readonly property var curPal: palettes[activeTheme] || palettes.nord

    readonly property color themeBg:      curPal.bg
    readonly property color themeSurface: curPal.surface
    readonly property color themeBorder:  curPal.border
    readonly property color themeFg:      curPal.bright
    readonly property color themeMuted:   curPal.muted
    readonly property color themeAccent:  curPal.accent

    readonly property color c0:  curPal.bg
    readonly property color c1:  curPal.surface
    readonly property color c2:  curPal.elevated
    readonly property color c3:  curPal.border
    readonly property color c4:  curPal.fg
    readonly property color c6:  curPal.bright
    readonly property color c8:  curPal.accent
    readonly property color c9:  curPal.muted
    readonly property color c11: curPal.alert
    readonly property color c13: curPal.warn

    function syncSystemTheme() {
        const scriptPath = Qt.resolvedUrl("apply-theme.sh").toString().replace(/^file:\/\//, "")
        Quickshell.execDetached(["/bin/sh", scriptPath, activeTheme, cornerRadius.toString()])
    }

    Component.onCompleted: syncSystemTheme()

    Settings {
        id: settingsPanel
        shell: engine
        isOpen: false
    }
}
