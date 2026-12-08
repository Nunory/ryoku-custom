import QtQuick
import Ryoku.Ui.Singletons
import Quickshell
import Quickshell.Io
import shell.services as Svc

Item {
    id: rootMod
    required property var root
    signal activated()

    readonly property date now: clk.date
    readonly property color contentColor: root.widgetContentColor("G8", root.ink)

    function pad(n) { return n < 10 ? "0" + n : String(n) }

    // QS custom: independent time formats; system keeps the original preference.
    readonly property string timeStr: {
        var style = root.clockTimeStyle
        var h = now.getHours(), m = pad(now.getMinutes()), sec = pad(now.getSeconds())
        if (style === "12h" || style === "12h-seconds" || (style === "system" && root.clock12h))
            return (h % 12 || 12) + ":" + m + (style === "12h-seconds" ? ":" + sec : "") + (h < 12 ? " AM" : " PM")
        if (style === "24h-seconds" || style === "iso-time") return pad(h) + ":" + m + ":" + sec
        return (style === "short" ? String(h) : pad(h)) + ":" + m
    }

    // weekday/month names follow the shell's regional-formats locale (Hub ->
    // Region), so a Brazilian desktop reads its own names with an English UI.
    readonly property string tooltipText: rootMod.now.toLocaleDateString(Svc.Config.formatLoc, Locale.LongFormat)

    readonly property bool useMaterial: root.clockLayout === "Material"
    implicitWidth: rootMod.useMaterial ? materialClock.implicitWidth : classicClockRow.implicitWidth
    implicitHeight: 28

    SystemClock {
        id: clk
        precision: rootMod.useMaterial ? SystemClock.Seconds : (["24h-seconds", "12h-seconds", "iso-time"].indexOf(root.clockTimeStyle) >= 0 ? SystemClock.Seconds : SystemClock.Minutes)
    }

    // RYOKU: classic clock icon
    Row {
        id: classicClockRow
        anchors.centerIn: parent
        visible: !rootMod.useMaterial
        spacing: 5
        // RYOKU: classic solid clock face
        Canvas {
            id: classicClockFace
            width: 16
            height: 16
            anchors.verticalCenter: parent.verticalCenter
            readonly property color faceColor: Qt.rgba(rootMod.contentColor.r, rootMod.contentColor.g, rootMod.contentColor.b, 0.70)
            onFaceColorChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Component.onCompleted: requestPaint()
            onPaint: {
                var ctx = getContext("2d")
                ctx.globalCompositeOperation = "source-over"
                ctx.clearRect(0, 0, width, height)
                ctx.save()
                ctx.scale(width / 16, height / 16)
                ctx.fillStyle = faceColor
                ctx.beginPath()
                ctx.arc(8, 8, 7.25, 0, Math.PI * 2, false)
                ctx.fill()
                // The dark hands are actual transparent cutouts, so the
                // icon follows any bar background without hardcoded black.
                ctx.globalCompositeOperation = "destination-out"
                ctx.strokeStyle = "#ffffff"
                ctx.lineWidth = 1.35
                ctx.lineCap = "round"
                ctx.lineJoin = "round"
                ctx.beginPath()
                ctx.moveTo(8, 4.1)
                ctx.lineTo(8, 8)
                ctx.lineTo(11, 10)
                ctx.stroke()
                ctx.restore()
                ctx.globalCompositeOperation = "source-over"
            }
        }
        UiText {
            id: label
            visible: !rootMod.useMaterial
            anchors.verticalCenter: parent.verticalCenter
            text: rootMod.timeStr
            color: rootMod.contentColor
            font.family: root.mono
            font.pixelSize: 12
            font.letterSpacing: 1
        }
    }


    // CUSTOM: optional Material clock; native date/tooltip and click routing.
    Row {
        id: materialClock
        visible: rootMod.useMaterial
        anchors.centerIn: parent
        spacing: 3
        UiText {
            anchors.verticalCenter: parent.verticalCenter
            text: root.clock12h ? String(rootMod.now.getHours() % 12 || 12) : rootMod.pad(rootMod.now.getHours())
            color: rootMod.contentColor
            font.family: root.mono
            font.pixelSize: 22
            font.weight: Font.Bold
            font.letterSpacing: -0.7
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: -1
            Row {
                spacing: 2
                UiText {
                    text: rootMod.pad(rootMod.now.getMinutes())
                    color: rootMod.contentColor
                    font.family: root.mono
                    font.pixelSize: 11
                    font.weight: Font.Bold
                }
                UiText {
                    visible: root.clock12h
                    anchors.bottom: parent.bottom
                    text: rootMod.now.getHours() < 12 ? "AM" : "PM"
                    color: rootMod.contentColor
                    font.family: root.mono
                    font.pixelSize: 8
                    font.weight: Font.DemiBold
                }
            }
            UiText {
                x: 1
                text: rootMod.pad(rootMod.now.getSeconds())
                color: rootMod.contentColor
                font.family: root.mono
                font.pixelSize: 10
                font.weight: Font.DemiBold
                opacity: 0.8
            }
        }
    }

    TooltipMixin { id: tip; root: rootMod.root; owner: rootMod; text: rootMod.tooltipText }


    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onEntered: { tip.show(); }
        onExited: { tip.hide(); }
        onClicked: (e) => {
            tip.hide();
            if (e.button === Qt.RightButton) TimeFormat.set24h(root.clock12h);
            else rootMod.activated();
        }
    }
}
