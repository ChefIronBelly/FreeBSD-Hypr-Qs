pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property string barMode: "dock"
    property int barHeight: 38
    property int barMargin: 8
    property int cornerRadius: 12
    property bool widgetFill: true
    property bool widgetBorder: true
    property string activeTheme: "tokyoNight"

    onBarModeChanged: { adapter.barMode = barMode; stateFile.writeAdapter() }
    onBarHeightChanged: { adapter.barHeight = barHeight; stateFile.writeAdapter() }
    onBarMarginChanged: { adapter.barMargin = barMargin; stateFile.writeAdapter() }
    onCornerRadiusChanged: { adapter.cornerRadius = cornerRadius; stateFile.writeAdapter() }
    onWidgetFillChanged: { adapter.widgetFill = widgetFill; stateFile.writeAdapter() }
    onWidgetBorderChanged: { adapter.widgetBorder = widgetBorder; stateFile.writeAdapter() }
    onActiveThemeChanged: { adapter.activeTheme = activeTheme; stateFile.writeAdapter() }

    FileView {
        id: stateFile
        path: Qt.resolvedUrl("state.json")
        onLoaded: {
            root.barMode = adapter.barMode
            root.barHeight = adapter.barHeight
            root.barMargin = adapter.barMargin
            root.cornerRadius = adapter.cornerRadius
            root.widgetFill = adapter.widgetFill
            root.widgetBorder = adapter.widgetBorder
            root.activeTheme = adapter.activeTheme
        }
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound) {
                writeAdapter()
            }
        }

        JsonAdapter {
            id: adapter
            property string barMode: "dock"
            property int barHeight: 38
            property int barMargin: 8
            property int cornerRadius: 12
            property bool widgetFill: true
            property bool widgetBorder: true
            property string activeTheme: "tokyoNight"
        }
    }
}
