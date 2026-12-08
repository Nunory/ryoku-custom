pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import Ryoku.Ui
import Ryoku.Ui.Singletons
import shell.services

Rectangle {
    id: root
    required property real s
    required property var screen
    property bool active: false
    property string mode: "tools"
    property string tool: ""
    property string query: ""
    property real maximumHeight: 640 * s
    signal requestClose()
    signal modeRequested(string mode)
    implicitHeight: Math.min(maximumHeight, content.implicitHeight + Tokens.s4 * s * 2)
    radius: Tokens.radius * s
    color: Tokens.paper
    border.width: Tokens.border
    border.color: Tokens.lineStrong
    clip: true
    function focusField() { Qt.callLater(() => field.forceActiveFocus()); }
    Column {
        id: content
        anchors.fill: parent
        anchors.margins: Tokens.s4 * root.s
        spacing: Tokens.s3 * root.s
        Controls.TextField {
            id: field
            width: parent.width
            text: root.query
            placeholderText: root.mode === "web" ? I18n.tr("Search the web") : I18n.tr("Search tools or paste a link")
            onTextEdited: root.query = text
            Keys.onReturnPressed: if (root.mode === "web") web.activate(); else tools.activate(root.query)
            Keys.onUpPressed: if (root.mode === "web") web.move(-1); else tools.move(-1)
            Keys.onDownPressed: if (root.mode === "web") web.move(1); else tools.move(1)
            Keys.onEscapePressed: root.requestClose()
        }
        Row {
            spacing: Tokens.s2 * root.s
            Controls.Button { text: I18n.tr("Tools"); onClicked: root.modeRequested("tools") }
            Controls.Button { text: I18n.tr("Web"); onClicked: root.modeRequested("web") }
            Controls.Button { text: I18n.tr("Close"); onClicked: root.requestClose() }
        }
        AskTools {
            id: tools
            width: parent.width
            s: root.s
            active: root.active && root.mode === "tools"
            visible: root.mode === "tools"
            query: root.query
            tool: root.tool
            maximumHeight: Math.max(90 * root.s, root.maximumHeight - 100 * root.s)
            onAccepted: root.query = ""
        }
        AskWeb {
            id: web
            width: parent.width
            s: root.s
            active: root.active && root.mode === "web"
            visible: root.mode === "web"
            query: root.query
        }
    }
}
