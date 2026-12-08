import QtQuick
import Quickshell
import Quickshell.Io
import Ryoku.Ui.Singletons

Item {
    id: rootMod
    required property var root

    visible: implicitWidth > 0.5
    implicitWidth: root.modMemory ? row.implicitWidth + 18 : 0
    implicitHeight: 28
    opacity: root.modMemory ? 1 : 0

    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

    readonly property int percent: root.systemMemPercent
    readonly property real usedGiB: root.systemMemUsedGiB
    readonly property real totalGiB: root.systemMemTotalGiB
    readonly property string usedLabel: usedGiB.toFixed(1) + "G"
    readonly property string percentLabel: percent + "%"
    readonly property string ramValue: root.ramDisplayFormat === "Porcentagem" ? percentLabel
        : root.ramDisplayFormat === "Ambos" ? usedLabel + " · " + percentLabel : usedLabel
    readonly property string tooltipText: usedGiB.toFixed(1) + "/" + totalGiB.toFixed(0) + "G"
    readonly property color contentColor: root.widgetContentColor("G4", root.widgetIconColor)

    // RYOKU: text RAM monitor
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 4

        // RYOKU: RAM prefix is rendered by the shared hardwareLabel
        UiText {
            visible: !root.iconOnly("G4") || root.barUnlocked
                || root.widgetHasFill("G4") || root.widgetHasBorder("G4")
            anchors.verticalCenter: parent.verticalCenter
            text: rootMod.ramValue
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
        onExited: { tip.hide() }
        onClicked: { tip.hide(); root.memVisible = !root.memVisible }
    }
}
