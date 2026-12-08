import QtQuick
import Ryoku.Ui.Singletons

Item {
    id: rootMod
    required property var root
    readonly property color contentColor: root.widgetContentColor("G16", root.widgetIconColor)

    readonly property int temperature: root.barTemperatureC
    readonly property string sourceLabel: root.barTemperatureSourceLabel(root.barTemperatureSource)
    readonly property string tooltipText: ((root.barTemperatureSource === "cpu" || root.barTemperatureSource === "core") ? "CPU" : sourceLabel) + " · " + temperature + "°C"

    visible: implicitWidth > 0.5
    implicitWidth: root.modCpuTemperature && root.barTemperatureAvailable
        ? row.implicitWidth + 18
        : 0
    implicitHeight: 28
    opacity: root.modCpuTemperature && root.barTemperatureAvailable ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 4
        // CUSTOM: hardware text only; keep actual sensor values.
        UiText {
            anchors.verticalCenter: parent.verticalCenter
            text: rootMod.temperature + "°C"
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
        onClicked: { tip.hide(); root.thermalVisible = !root.thermalVisible }
    }
}
