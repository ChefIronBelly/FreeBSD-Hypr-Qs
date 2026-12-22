import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: settingsWin
    required property var shell
    property bool isOpen: true
    visible: isOpen

    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        right: true
    }
    margins {
        top: Math.round(shell.barHeight + shell.barMargin + 8)
        right: 12
    }

    implicitWidth: 340
    implicitHeight: 460
    color: "transparent"

    Rectangle {
        anchors.fill: parent
        color: shell.themeBg
        border.color: shell.themeBorder
        border.width: 1
        radius: shell.cornerRadius

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            Text {
                text: "Bar Layout & Colors"
                color: shell.themeFg
                font.pixelSize: 16
                font.bold: true
            }

            // 1. Form Factor
            Text { text: "Form Factor"; color: shell.themeMuted; font.pixelSize: 12 }
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: ["full", "fit", "dock", "notch"]
                    Rectangle {
                        required property string modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        radius: 6
                        color: shell.barMode === modelData ? shell.themeAccent : shell.themeSurface
                        border.color: shell.themeBorder
                        border.width: 1
                        Text {
                            anchors.centerIn: parent
                            text: modelData.toUpperCase()
                            color: shell.barMode === modelData ? shell.themeBg : shell.themeFg
                            font.pixelSize: 11
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: shell.barMode = modelData
                        }
                    }
                }
            }

            // 2. Bar Height
            Text { text: "Height: " + shell.barHeight + "px"; color: shell.themeMuted; font.pixelSize: 12 }
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: [30, 34, 38, 44]
                    Rectangle {
                        required property int modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        radius: 6
                        color: shell.barHeight === modelData ? shell.themeAccent : shell.themeSurface
                        border.color: shell.themeBorder
                        border.width: 1
                        Text {
                            anchors.centerIn: parent
                            text: modelData
                            color: shell.barHeight === modelData ? shell.themeBg : shell.themeFg
                            font.pixelSize: 11
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: shell.barHeight = modelData
                        }
                    }
                }
            }

            // 3. Corner Radius
            Text { text: "Corner Radius: " + shell.cornerRadius + "px"; color: shell.themeMuted; font.pixelSize: 12 }
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: [0, 6, 12, 18]
                    Rectangle {
                        required property int modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        radius: 6
                        color: shell.cornerRadius === modelData ? shell.themeAccent : shell.themeSurface
                        border.color: shell.themeBorder
                        border.width: 1
                        Text {
                            anchors.centerIn: parent
                            text: modelData
                            color: shell.cornerRadius === modelData ? shell.themeBg : shell.themeFg
                            font.pixelSize: 11
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: shell.cornerRadius = modelData
                        }
                    }
                }
            }

            // 4. Widget Style
            Text { text: "Widget Style"; color: shell.themeMuted; font.pixelSize: 12 }
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    radius: 6
                    color: shell.widgetFill ? shell.themeAccent : shell.themeSurface
                    border.color: shell.themeBorder
                    border.width: 1
                    Text {
                        anchors.centerIn: parent
                        text: "Fill: " + (shell.widgetFill ? "ON" : "OFF")
                        color: shell.widgetFill ? shell.themeBg : shell.themeFg
                        font.pixelSize: 11
                        font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: shell.widgetFill = !shell.widgetFill
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    radius: 6
                    color: shell.widgetBorder ? shell.themeAccent : shell.themeSurface
                    border.color: shell.themeBorder
                    border.width: 1
                    Text {
                        anchors.centerIn: parent
                        text: "Border: " + (shell.widgetBorder ? "ON" : "OFF")
                        color: shell.widgetBorder ? shell.themeBg : shell.themeFg
                        font.pixelSize: 11
                        font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: shell.widgetBorder = !shell.widgetBorder
                    }
                }
            }

			// 5. Color Palette
            Text { text: "Color Palette"; color: shell.themeMuted; font.pixelSize: 12 }
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: [
                        { id: "tokyoNight", label: "Tokyo Night" },
                        { id: "nord", label: "Nord" },
                        { id: "gruvbox", label: "Gruvbox" },
                        { id: "miami", label: "Miami" }
                    ]
                    Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        radius: 6
                        color: shell.activeTheme === modelData.id ? shell.themeAccent : shell.themeSurface
                        border.color: shell.themeBorder
                        border.width: 1
                        Text {
                            anchors.centerIn: parent
                            text: modelData.label
                            color: shell.activeTheme === modelData.id ? shell.themeBg : shell.themeFg
                            font.pixelSize: 11
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: shell.activeTheme = modelData.id
                        }
                    }
                }
            }

            Item { Layout.fillHeight: true }
        }
    }
}
