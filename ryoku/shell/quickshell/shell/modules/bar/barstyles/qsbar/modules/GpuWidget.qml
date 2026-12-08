import QtQuick
import Ryoku.Ui.Singletons

Item {
    id: rootMod
    required property var root
    readonly property color contentColor: root.widgetContentColor("G17", root.widgetIconColor)

    readonly property int percent: root.gpuPercent
    readonly property string tooltipText: "GPU · " + percent + "%"

    visible: implicitWidth > 0.5
    implicitWidth: root.modGpu && root.gpuAvailable ? row.implicitWidth + 18 : 0
    implicitHeight: 28
    opacity: root.modGpu && root.gpuAvailable ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 4
        // CUSTOM: hardware text only; keep actual sensor values.
        UiText {
            anchors.verticalCenter: parent.verticalCenter
            text: String(Math.min(100, rootMod.percent)).padStart(2, "0") + "%"
            color: rootMod.contentColor
            font.family: root.mono
            font.pixelSize: 12
        }
    }

    TooltipMixin { id: tip; root: rootMod.root; owner: rootMod; text: rootMod.tooltipText }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: tip.show()
        onExited: tip.hide()
        onClicked: { tip.hide(); root.gpuVisible = !root.gpuVisible }
    }
}
