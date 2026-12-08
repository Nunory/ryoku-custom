import QtQuick
import "../modules"
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../RyokuPower.js" as RyokuPower
import Ryoku.Ui.Singletons

PanelWindow {
    id: briPanel
    required property var root

    screen: root.activePopupScreen

    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "ryoku-brightness"

    readonly property int barBottom: root.v2BarHeight
    readonly property int gap: 6

    // RYOKU: shared brightness v1
    readonly property int percent: brightness.available ? brightness.percent : 0
    BrightnessBackend {
        id: brightness
        screen: briPanel.screen
        active: briPanel.root.brightnessVisible
    }

    property real reveal: root.brightnessVisible ? 1 : 0
    Behavior on reveal {
        NumberAnimation {
            duration: root.brightnessVisible ? 160 : 120
            easing.type: root.brightnessVisible ? Easing.OutCubic : Easing.InCubic
        }
    }
    visible: reveal > 0.001
    WlrLayershell.keyboardFocus: root.brightnessVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    MouseArea { anchors.fill: parent; onClicked: root.brightnessVisible = false }

    function refresh() { brightness.refresh() }
    function requestSetPercent(p) { brightness.setPercent(p) }
    function runStep(up) { brightness.step(up) }

    Rectangle {
        id: card
        width: 280
        height: col.implicitHeight + 24
        radius: reveal > 0.001 ? root.panelRadius : 0
        color: "transparent"
        border.color: root.panelBorder
        border.width: 0
        PillShadow { theme: root }
        ConnectedPanelSurface {
            root: briPanel.root
            ownerActive: briPanel.root.brightnessVisible
            targetX: briPanel.root.brightnessBarX
            reveal: briPanel.reveal
        }

        x: Math.round(Math.max(6, Math.min(root.brightnessBarX - width / 2, parent.width - width - 6)))
        y: root.barPosition === "bottom"
            ? (parent.height - barBottom - gap - height) + 2 * (1 - briPanel.reveal)
            : (barBottom + gap) - 2 * (1 - briPanel.reveal)
        opacity: briPanel.reveal
        focus: root.brightnessVisible

        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape) { root.brightnessVisible = false; event.accepted = true }
        }

        MouseArea { anchors.fill: parent; onClicked: {} }

        Column {
            id: col
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            Item {
                width: parent.width
                height: 24
                UiText {
                    anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                    text: I18n.tr("Brightness")
                    color: root.ink; font.family: root.mono; font.pixelSize: 13
                    font.letterSpacing: 2; font.weight: Font.Medium
                }
                UiText {
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    text: "✕"; color: closeMa.containsMouse ? root.seal : root.sumi; font.pixelSize: 12
                    Behavior on color { ColorAnimation { duration: 120 } }
                    MouseArea { id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.brightnessVisible = false }
                }
            }

            Rectangle { width: parent.width; height: 1; color: root.sep }

            // ── interactive bar ──
            Item {
                width: parent.width
                height: 30
                UiText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    text: brightness.available ? briPanel.percent + "%" : (brightness.pending ? "Detectando monitor…" : "DDC/CI indisponível")
                    color: root.seal
                    font.family: root.mono; font.pixelSize: 11; font.weight: Font.Medium
                }
                Rectangle {
                    id: track
                    anchors.bottom: parent.bottom
                    width: parent.width; height: 8; radius: 4
                    color: root.fillActive
                    Rectangle {
                        width: parent.width * briPanel.percent / 100
                        height: parent.height; radius: 4; color: root.seal
                        Behavior on width { NumberAnimation { duration: 150 } }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        enabled: brightness.available
                        onPressed: (e) => setFromX(e.x)
                        onPositionChanged: (e) => { if (pressed) setFromX(e.x) }
                        function setFromX(px) {
                            var p = Math.max(1, Math.min(100, Math.round(px / track.width * 100)))
                            briPanel.requestSetPercent(p)
                        }
                    }
                }
            }

            Rectangle { width: parent.width; height: 1; color: root.sep }

            // ── +/- buttons ──
            Row {
                width: parent.width
                spacing: 8
                Rectangle {
                    id: btnDown
                    width: root.evenW((parent.width - 8) / 2); height: 28; radius: root.panelButtonRadius
                    color: _dn.containsMouse ? root.fillHover : root.fillIdle
                    border.color: _dn.containsMouse ? root.seal : root.sep
                    border.width: 1
                    Behavior on color { ColorAnimation { duration: 120 } }
                    UiText {
                        anchors.centerIn: parent
                        text: "− 5%"; color: _dn.containsMouse ? root.seal : root.sumi
                        font.family: root.mono; font.pixelSize: 11
                    }
                    MouseArea {
                        id: _dn
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true
                        enabled: brightness.available
                        onClicked: briPanel.runStep(false)
                    }
                }
                Rectangle {
                    id: btnUp
                    width: root.evenW((parent.width - 8) / 2); height: 28; radius: root.panelButtonRadius
                    color: _up.containsMouse ? root.fillHover : root.fillIdle
                    border.color: _up.containsMouse ? root.seal : root.sep
                    border.width: 1
                    Behavior on color { ColorAnimation { duration: 120 } }
                    UiText {
                        anchors.centerIn: parent
                        text: "+ 5%"; color: _up.containsMouse ? root.seal : root.sumi
                        font.family: root.mono; font.pixelSize: 11
                    }
                    MouseArea {
                        id: _up
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true
                        enabled: brightness.available
                        onClicked: briPanel.runStep(true)
                    }
                }
            }
        }
    }

    onVisibleChanged: { if (visible) refresh() }
}
