// Python's launcher preview for Ryoku Settings. Visual only: the bar-attached
// search pill with its app rows and the Files tab switch, drawn in the style's
// dark palette. Nothing here is editable.

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Ryoku.Ui
import Ryoku.Ui.Singletons

Item {
    id: root

    property var settings: ({})
    signal editRequested(string key, var value)

    implicitWidth: 720
    // RYOKU: Python launcher layout preferences
    readonly property string chosenEdge: String(settings.pythonPosition || "top")
    readonly property int chosenWidth: Math.max(300, Math.min(1600, Number(settings.pythonWidth) || 600))
    readonly property int chosenCount: Math.max(1, Math.min(12, Number(settings.pythonItemCount) || 6))
    implicitHeight: Math.max(250, 144 + chosenCount * 32)
    readonly property color bg: "#1e1e2e"
    readonly property color pill: "#313244"
    readonly property color pillHi: "#45475a"
    readonly property color accent: "#cba6f7"
    readonly property color ink: "#cdd6f4"
    readonly property color dim: "#a6adc8"

    Rectangle {
        anchors.fill: parent
        color: "#11111b"
    }

    // the bar strip the pill attaches under
    Rectangle {
        id: bar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Tokens.s4
        height: 26
        radius: 13
        color: root.bg

        Row {
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 5
            Repeater {
                model: 5
                Rectangle {
                    required property int index
                    width: index === 0 ? 18 : 9
                    height: 9
                    radius: 5
                    color: index === 0 ? root.accent : root.pillHi
                }
            }
        }
        Text {
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            text: "21:26"
            color: root.ink
            font.family: Tokens.mono
            font.pixelSize: Tokens.fSmall
        }
    }

    // the launcher pill, docked under the bar's left edge
    Rectangle {
        id: pill
        width: Math.min(root.width - 24, root.chosenWidth * 0.42)
        height: 76 + root.chosenCount * 32
        x: root.chosenEdge === "left" ? 12 : root.chosenEdge === "right" ? root.width - width - 12 : (root.width - width) / 2
        y: root.chosenEdge === "top" ? bar.y + bar.height + 4 : root.chosenEdge === "bottom" ? root.height - height - 12 : Math.max(bar.y + bar.height + 4, (root.height - height) / 2)
        radius: 16
        color: root.bg
        border.color: Qt.alpha(root.pillHi, 0.6)
        border.width: 1

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Rectangle {
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 20
                    radius: 10
                    color: root.pill
                    Text {
                        anchors.centerIn: parent
                        text: "Apps"
                        color: root.accent
                        font.family: Tokens.ui
                        font.pixelSize: 9
                        font.bold: true
                    }
                }
                Rectangle {
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 20
                    radius: 10
                    color: "transparent"
                    border.color: root.pillHi
                    border.width: 1
                    Text {
                        anchors.centerIn: parent
                        text: "Files"
                        color: root.dim
                        font.family: Tokens.ui
                        font.pixelSize: 9
                    }
                }
                Item { Layout.fillWidth: true }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 22
                radius: 8
                color: root.pill
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    spacing: 5
                    Text {
                        text: "⌕"
                        color: root.dim
                        font.pixelSize: 11
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "firefox"
                        color: root.ink
                        font.family: Tokens.ui
                        font.pixelSize: 10
                    }
                }
            }

            Repeater {
                model: root.chosenCount
                delegate: Rectangle {
                    id: pythonPreviewRow
                    required property int index
                    readonly property var exampleNames: ["Firefox", "Arquivos", "Kitty", "Spotify", "Configurações", "Editor", "Calculadora", "Navegador", "Imagens", "Música", "Vídeos", "Calendário"]
                    Layout.fillWidth: true
                    Layout.preferredHeight: 26
                    radius: 8
                    color: index === 0 ? Qt.alpha(root.accent, 0.16) : "transparent"
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 7
                        Rectangle {
                            Layout.preferredWidth: 14
                            Layout.preferredHeight: 14
                            radius: 4
                            color: index === 0 ? root.accent : root.pillHi
                        }
                        Text {
                            text: pythonPreviewRow.exampleNames[pythonPreviewRow.index]
                            color: root.ink
                            font.family: Tokens.ui
                            font.pixelSize: 10
                            font.bold: index === 0
                        }
                        Text {
                            Layout.fillWidth: true
                            text: ""
                            color: root.dim
                            font.family: Tokens.ui
                            font.pixelSize: 8
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }
}
