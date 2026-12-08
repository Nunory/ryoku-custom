import QtQuick
import Quickshell
import Quickshell.Io
import Ryoku.Ui.Singletons

// Gerenciador de remoção dos rices salvos na biblioteca local.
Item {
    id: root
    required property PickerState state
    anchors.fill: parent
    visible: root.state && root.state.riceDeleteOpen
    z: 50
    focus: visible

    readonly property LibraryView view: root.state ? root.state.view : null
    property string selectedSlug: ""
    property string selectedName: ""
    property string output: ""
    readonly property bool busy: deleteProc.running
    Keys.onEscapePressed: root.close()

    function close() {
        if (root.busy) return
        root.selectedSlug = ""
        root.selectedName = ""
        if (root.state) root.state.riceDeleteOpen = false
    }
    function choose(entry) {
        if (root.busy || !entry) return
        const full = Library.entry("rices", String(entry.key || ""))
        if (!full) return
        const slug = String(full.slug || entry.key || "")
        if (!slug) return
        root.selectedSlug = slug
        root.selectedName = String(full.name || slug)
    }
    function removeSelected() {
        if (root.busy || root.selectedSlug === "") return
        root.output = ""
        deleteProc.command = ["ryoku-hub", "rice", "delete", root.selectedSlug]
        deleteProc.running = true
    }

    Process {
        id: deleteProc
        stdout: SplitParser { splitMarker: ""; onRead: data => root.output += data }
        stderr: SplitParser { splitMarker: ""; onRead: data => root.output += data }
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0) {
                if (root.state) root.state.toast("Personalização removida: " + root.selectedName, "success")
                root.close()
            } else {
                var lines = root.output.trim().split("\n")
                var reason = lines.length ? lines[lines.length - 1] : ""
                if (root.state) root.state.toast("Falha ao remover: " + (reason || "comando recusado"), "error")
                root.selectedSlug = ""
                root.selectedName = ""
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "#aa000000"
        MouseArea { anchors.fill: parent; onClicked: root.close() }
    }
    Rectangle {
        id: dialog
        anchors.centerIn: parent
        width: Math.min(parent.width - 50 * Theme.scale, 610 * Theme.scale)
        height: Math.min(parent.height - 70 * Theme.scale, 500 * Theme.scale)
        color: Theme.withAlpha(Theme.surface, 0.99)
        border.width: 1
        border.color: Theme.withAlpha(Theme.outline, 0.7)
        MouseArea { anchors.fill: parent }

        Column {
            anchors.fill: parent
            anchors.margins: 22 * Theme.scale
            spacing: 13 * Theme.scale
            Text {
                text: "GERENCIAR PERSONALIZAÇÕES"
                color: Theme.withAlpha(Theme.surfaceText, 0.64)
                font.family: Theme.sans
                font.pixelSize: Theme.fontFine
                font.letterSpacing: 1.5
            }
            Text {
                text: "Remover rice salvo"
                color: Theme.surfaceText
                font.family: Theme.display
                font.pixelSize: Theme.fontSegment
            }
            Text {
                width: parent.width
                text: root.selectedSlug !== ""
                    ? "Excluir “" + root.selectedName + "” definitivamente?"
                    : "Escolha a personalização que deseja excluir. A aparência aplicada não será alterada."
                wrapMode: Text.WordWrap
                color: Theme.withAlpha(Theme.surfaceText, 0.75)
                font.family: Theme.sans
                font.pixelSize: Theme.fontBase
            }

            Rectangle {
                width: parent.width
                height: Math.max(70 * Theme.scale, dialog.height - 205 * Theme.scale)
                color: Theme.withAlpha(Theme.surfaceContainer, 0.3)
                border.width: 1
                border.color: Theme.withAlpha(Theme.outline, 0.35)
                clip: true

                Flickable {
                    anchors.fill: parent
                    anchors.margins: 5 * Theme.scale
                    contentWidth: width
                    contentHeight: entries.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Column {
                        id: entries
                        width: parent.width
                        spacing: 5 * Theme.scale
                        Repeater {
                            model: root.view && root.state.collection === "rices" ? root.view.count : 0
                            delegate: Rectangle {
                                id: line
                                required property int index
                                readonly property var summary: root.view ? root.view.get(index) : null
                                readonly property var full: summary ? Library.entry("rices", String(summary.key || "")) : null
                                readonly property string slug: full ? String(full.slug || summary.key || "") : ""
                                readonly property string title: full ? String(full.name || slug) : ""
                                readonly property bool chosen: root.selectedSlug !== "" && root.selectedSlug === slug
                                width: entries.width
                                height: 47 * Theme.scale
                                color: chosen ? Theme.withAlpha(Theme.surfaceText, 0.12) : "transparent"
                                border.width: 1
                                border.color: chosen ? Theme.surfaceText : Theme.withAlpha(Theme.outline, 0.28)
                                Text {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 13 * Theme.scale
                                    anchors.right: indicator.left
                                    anchors.rightMargin: 12 * Theme.scale
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: line.title
                                    elide: Text.ElideRight
                                    color: Theme.surfaceText
                                    font.family: Theme.sans
                                    font.pixelSize: Theme.fontBase
                                }
                                Text {
                                    id: indicator
                                    anchors.right: parent.right
                                    anchors.rightMargin: 12 * Theme.scale
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: line.chosen ? "✓" : "Selecionar"
                                    color: Theme.withAlpha(Theme.surfaceText, 0.8)
                                    font.family: Theme.sans
                                    font.pixelSize: Theme.fontBase
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    enabled: !root.busy
                                    onClicked: root.choose(line.summary)
                                }
                            }
                        }
                        Text {
                            visible: root.view && root.view.count === 0
                            text: "Nenhum rice salvo."
                            color: Theme.withAlpha(Theme.surfaceText, 0.65)
                            font.family: Theme.sans
                            font.pixelSize: Theme.fontBase
                        }
                    }
                }
            }
            Row {
                spacing: 9 * Theme.scale
                FixedButton {
                    mode: "action"
                    label: "Cancelar"
                    enabled: !root.busy
                    onTriggered: root.close()
                }
                FixedButton {
                    mode: "action"
                    label: root.busy ? "Removendo..." : (root.selectedSlug ? "Confirmar exclusão" : "Selecione um rice")
                    active: root.selectedSlug !== ""
                    enabled: !root.busy && root.selectedSlug !== ""
                    onTriggered: root.removeSelected()
                }
            }
        }
    }
}
