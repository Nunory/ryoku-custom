pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as QQC
import Ryoku.Ui.Singletons
import shell.services

Item {
    id: root
    required property real s
    required property bool active
    implicitHeight: batteryButton.implicitHeight
    implicitWidth: batteryButton.implicitWidth
    readonly property var labels: ({
        "power-saver": "Economizador de energia",
        "balanced": "Equilibrado",
        "performance": "Desempenho"
    })
    onActiveChanged: {
        PowerProfiles.setActive(root, root.active)
        if (!active) powerMenu.close()
    }
    Component.onCompleted: PowerProfiles.setActive(root, root.active)
    Component.onDestruction: PowerProfiles.setActive(root, false)

    CornerButton {
        id: batteryButton
        subtle: true
        s: root.s
        glyph: PowerProfiles.profile === "power-saver" ? "battery_saver" : PowerProfiles.profile === "performance" ? "battery_charging_full" : "battery_full"
        checked: powerMenu.opened
        Accessible.name: "Perfil de energia: " + (root.labels[PowerProfiles.profile] || "Indisponível")
        onClicked: {
            if (powerMenu.opened) { powerMenu.close(); return }
            powerMenu.open()
        }
    }

    QQC.Popup {
        id: powerMenu
        parent: QQC.Overlay.overlay || root
        width: Math.min(240 * root.s, parent.width)
        padding: 8 * root.s
        implicitHeight: menuColumn.implicitHeight + topPadding + bottomPadding
        modal: false
        focus: true
        closePolicy: QQC.Popup.CloseOnEscape | QQC.Popup.CloseOnPressOutside
        onAboutToShow: {
            var pos = batteryButton.mapToItem(parent, 0, 0)
            x = Math.max(0, Math.min(parent.width-width, pos.x))
            var below = pos.y + batteryButton.height + 6 * root.s
            y = below + implicitHeight <= parent.height ? below : Math.max(0,pos.y-implicitHeight-6*root.s)
        }
        background: Rectangle {
            radius: Tokens.radius * root.s
            color: Tokens.paperLift
            border.width: Tokens.border
            border.color: Tokens.lineStrong
        }
        contentItem: Column {
            id: menuColumn
            spacing: Tokens.s1 * root.s
            Repeater {
                model: PowerProfiles.available ? PowerProfiles.profiles : []
                delegate: CornerButton {
                    required property string modelData
                    width: menuColumn.width
                    s: root.s
                    text: root.labels[modelData] || modelData
                    glyph: modelData === PowerProfiles.profile ? "check" : ""
                    checked: modelData === PowerProfiles.profile
                    onClicked: { PowerProfiles.setProfile(modelData); powerMenu.close() }
                }
            }
            Text {
                width: parent.width
                visible: !PowerProfiles.available
                text: "Perfis de energia indisponíveis"
                color: Tokens.inkMuted
                font.family: Tokens.ui
                font.pixelSize: Tokens.fSmall * root.s
                wrapMode: Text.WordWrap
            }
        }
    }
}
