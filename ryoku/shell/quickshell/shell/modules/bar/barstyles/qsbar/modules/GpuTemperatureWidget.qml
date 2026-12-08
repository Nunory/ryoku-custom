import QtQuick
import Ryoku.Ui.Singletons

Item {
    id: sensor
    required property var root
    readonly property real barContentLeftInset: 9
    readonly property real barContentRightInset: 9
    readonly property color contentColor: root.widgetContentColor("G21", root.widgetIconColor)
    readonly property bool available: root.gpuTemperatureC > 0
    implicitWidth: root.modGpuTemperature ? row.implicitWidth + 18 : 0
    implicitHeight: 28
    visible: implicitWidth > 0
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 4
        // CUSTOM: hardware text only; keep actual sensor values.
        UiText {
            anchors.verticalCenter: parent.verticalCenter
            text: sensor.available ? root.gpuTemperatureC + "°C" : "—°C"
            color: sensor.contentColor
            font.family: root.mono; font.pixelSize: 12
        }
    }
    TooltipMixin { id: tip; root: sensor.root; owner: sensor; text: sensor.available ? "GPU · " + root.gpuTemperatureC + "°C" : "Sensor de temperatura da GPU indisponível" }
    MouseArea { anchors.fill: parent; hoverEnabled: true; onEntered: tip.show(); onExited: tip.hide() }
}
