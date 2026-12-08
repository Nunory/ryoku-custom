import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import shell.services

Item {
    id: rootMod
    required property var root

    // shared player selection (ghost-filtering) - see MprisSelect.qml
    MprisSelect { id: sel }
    readonly property var  player:  sel.player
    readonly property bool active:  sel.active
    readonly property bool playing: sel.playing
    readonly property bool fullMode: root.mprisBarStyle === "full"
    readonly property int titleWidth: root.mprisTitleWidth
    readonly property bool motionAllowed: !Perf.reduceMotion && !Perf.pillFrozen
    readonly property color contentColor: root.widgetContentColor("G9", root.ink)
    readonly property color accentColor: root.widgetHasFill("G9")
        ? contentColor
        : root.seal

    readonly property string trackLabel: {
        if (!player) return ""
        var t = player.trackTitle  || ""
        var a = player.trackArtist || ""
        return a ? t + "  ·  " + a : t
    }

    // ── FULL / muse: compact real-audio waveform ───────────────────
    readonly property int museBands: 24
    property var museLevels: []

    function resetMuseLevels() {
        var rest = []
        for (var i = 0; i < museBands; i++) rest.push(0.04)
        museLevels = rest
    }

    Component.onCompleted: resetMuseLevels()

    Process {
        id: museCava
        running: rootMod.visible && rootMod.active && rootMod.fullMode && rootMod.playing && rootMod.motionAllowed
        command: ["bash", "-c",
            "command -v cava >/dev/null 2>&1 || exit 0; " +
            "exec cava -p <(printf '%s\\n' " +
            "'[general]' 'bars = 24' 'framerate = 60' 'autosens = 1' 'sleep_timer = 0' " +
            "'[input]' 'method = pipewire' 'source = auto' " +
            "'[output]' 'method = raw' 'raw_target = /dev/stdout' " +
            "'data_format = ascii' 'ascii_max_range = 100' " +
            "'[smoothing]' 'monstercat = 0' 'waves = 0' 'noise_reduction = 20')"
        ]
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: function(line) {
                if (!rootMod.playing || !rootMod.fullMode || !rootMod.motionAllowed) return
                var parts = line.split(";")
                var out = []
                for (var i = 0; i < rootMod.museBands; i++) {
                    var value = parseInt(parts[i])
                    out.push(isNaN(value) ? 0 : Math.min(1, value / 100))
                }
                rootMod.museLevels = out
            }
        }
    }

    // Python-inspired compact layout: artwork and live track position.
    MprisArtwork { id: compactArtwork; player: rootMod.player }
    property real compactPosition: 0
    property real compactLastRead: -1
    property real compactReadAt: 0
    // RYOKU: reliable compact MPRIS duration v1
    property real compactLength: 0
    property string compactLengthKey: ""

    function metadataDuration(p) {
        if (!p) return 0
        const meta = p.metadata || ({})
        const raw = meta["mpris:length"]
        const n = Number(raw)
        if (!isFinite(n) || n <= 0) return 0
        return n > 100000 ? n / 1000000 : n
    }

    function syncCompactLength() {
        if (!player) {
            compactLength = 0
            compactLengthKey = ""
            return
        }
        const key = String(player.dbusName || "") + "|"
            + String(player.uniqueId || "") + "|"
            + String(player.trackTitle || "")
        if (key !== compactLengthKey) {
            compactLengthKey = key
            compactLength = 0
        }
        const direct = player.lengthSupported
            ? Math.max(0, Number(player.length) || 0) : 0
        const metadataLen = metadataDuration(player)
        const candidate = direct > 0 ? direct : metadataLen
        if (candidate > 0) compactLength = candidate
    }
    function syncCompact(force) {
        rootMod.syncCompactLength()
        if (!player) { compactPosition = 0; compactLastRead = -1; compactReadAt = 0; return }
        const now = Date.now()
        const p = Math.max(0, Number(player.position) || 0)
        if (force || Math.abs(p - compactLastRead) > 0.05) {
            compactPosition = p; compactLastRead = p
        } else if (playing && compactReadAt > 0) {
            compactPosition += Math.max(0, Math.min(2, (now - compactReadAt) / 1000))
        }
        if (compactLength > 0) compactPosition = Math.min(compactLength, compactPosition)
        compactReadAt = now
    }
    function compactTime(seconds) {
        const n = Math.max(0, Math.floor(Number(seconds) || 0))
        const m = Math.floor(n / 60), s = n % 60
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s
    }
    Timer {
        interval: 500; repeat: true; triggeredOnStart: true
        running: rootMod.visible && rootMod.active && !rootMod.fullMode
        onTriggered: rootMod.syncCompact(false)
    }
    onPlayerChanged: syncCompact(true)
    onTrackLabelChanged: syncCompact(true)
    onPlayingChanged: { syncCompact(true); if (!playing) resetMuseLevels() }
    onMotionAllowedChanged: { if (!motionAllowed) resetMuseLevels() }
    onFullModeChanged: { resetMuseLevels(); syncCompact(true) }

    visible: implicitWidth > 0.5
    implicitWidth: root.modMpris
        ? (active
            ? ((fullMode ? fullRow.implicitWidth : defaultRow.implicitWidth) + 18)
            : (idleNote.implicitWidth + 16))
        : 0
    implicitHeight: 28
    opacity: root.modMpris ? 1 : 0

    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

    Behavior on implicitWidth {
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }

    // ── idle: a single music-note, clickable to open the no-song panel ──
    IconText {
        id: idleNote
        anchors.centerIn: parent
        visible: !rootMod.active
        text: ""   // music_note
        font.pixelSize: 15
        color: Qt.rgba(rootMod.contentColor.r, rootMod.contentColor.g, rootMod.contentColor.b, 0.45)
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.PointingHandCursor
            onClicked: root.mprisVisible = !root.mprisVisible
        }
    }

    // Compact player, styled like Python without importing its theme or settings.
    Row {
        id: defaultRow
        visible: rootMod.active && !rootMod.fullMode
        anchors.centerIn: parent
        spacing: 8

        Item {
            width: 26; height: 26
            anchors.verticalCenter: parent.verticalCenter
            Rectangle {
                anchors.fill: parent; radius: 6
                color: Qt.rgba(rootMod.contentColor.r, rootMod.contentColor.g, rootMod.contentColor.b, 0.10)
            }
            IconText {
                anchors.centerIn: parent
                text: ""; font.pixelSize: 15; color: rootMod.contentColor
                visible: compactArt.status !== Image.Ready
            }
            Image {
                id: compactArt
                anchors.fill: parent
                source: {
                    const url = compactArtwork.source
                    return url.startsWith("/") ? "file://" + url : url
                }
                sourceSize.width: 128; sourceSize.height: 128
                fillMode: Image.PreserveAspectCrop
                asynchronous: true; visible: false
            }
            Item {
                id: compactArtMask
                anchors.fill: parent; visible: false; layer.enabled: true
                Rectangle { anchors.fill: parent; radius: 6; color: "white" }
            }
            MultiEffect {
                anchors.fill: parent; source: compactArt
                maskEnabled: true; maskSource: compactArtMask
                visible: compactArt.status === Image.Ready
            }
            MouseArea {
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                onClicked: { tip.hide(); root.mprisVisible = !root.mprisVisible }
            }
        }
        Item {
            width: rootMod.titleWidth; height: 28
            anchors.verticalCenter: parent.verticalCenter
            Column {
                anchors.verticalCenter: parent.verticalCenter; width: parent.width
                spacing: -1
                Text {
                    width: parent.width
                    text: rootMod.player ? (rootMod.player.trackTitle || "") : ""
                    elide: Text.ElideRight; color: rootMod.contentColor
                    font.family: root.mono; font.pixelSize: 12; font.bold: true
                }
                Text {
                    width: parent.width
                    text: rootMod.compactTime(rootMod.compactPosition) + " / " + (rootMod.compactLength > 0 ? rootMod.compactTime(rootMod.compactLength) : "--:--")
                    elide: Text.ElideRight
                    color: Qt.rgba(rootMod.contentColor.r, rootMod.contentColor.g, rootMod.contentColor.b, 0.76)
                    font.family: root.mono; font.pixelSize: 10; font.bold: true
                }
            }
            MouseArea {
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                onClicked: { tip.hide(); root.mprisVisible = !root.mprisVisible }
            }
        }
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Repeater {
                model: 3
                delegate: Rectangle {
                    id: transportButton
                    required property int index
                    width: 28; height: 26; radius: 8
                    readonly property bool available: !!rootMod.player && (index === 0 ? rootMod.player.canGoPrevious : index === 1 ? rootMod.player.canTogglePlaying : rootMod.player.canGoNext)
                    color: Qt.rgba(rootMod.contentColor.r, rootMod.contentColor.g, rootMod.contentColor.b, transportMouse.containsMouse && available ? 0.20 : 0.09)
                    IconText {
                        anchors.centerIn: parent
                        text: transportButton.index === 0 ? "" : transportButton.index === 1 ? (rootMod.playing ? "" : "") : ""
                        font.pixelSize: transportButton.index === 1 ? 15 : 12
                        color: rootMod.contentColor
                        opacity: transportButton.available ? (transportButton.index === 1 || transportMouse.containsMouse ? 1 : 0.72) : 0.30
                    }
                    MouseArea {
                        id: transportMouse
                        anchors.fill: parent; hoverEnabled: true
                        enabled: transportButton.available
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!transportButton.available) return
                            if (transportButton.index === 0) rootMod.player.previous()
                            else if (transportButton.index === 1) rootMod.player.togglePlaying()
                            else rootMod.player.next()
                        }
                    }
                }
            }
        }
    }

    // ── FULL: muse-style vinyl · centered waveform · transport state ──
    Item {
        id: fullRow
        visible: rootMod.active && rootMod.fullMode
        anchors.centerIn: parent
        implicitWidth: fullMuseCore.width
        implicitHeight: 28

        Item {
            id: fullMuseCore
            anchors.centerIn: parent
            width: 144
            height: 28

            Row {
                id: museRow
                anchors.centerIn: parent
                spacing: 7

                Item {
                    id: vinylMark
                    width: 18
                    height: 18
                    anchors.verticalCenter: parent.verticalCenter
                    transformOrigin: Item.Center

                    Canvas {
                        id: vinylCanvas
                        anchors.fill: parent
                        antialiasing: true
                        property color tint: rootMod.accentColor
                        onTintChanged: requestPaint()
                        onPaint: {
                            var ctx = getContext("2d")
                            ctx.clearRect(0, 0, width, height)
                            ctx.strokeStyle = tint
                            ctx.fillStyle = tint
                            ctx.lineWidth = 1.4

                            ctx.beginPath()
                            ctx.arc(width / 2, height / 2, 7.2, 0, Math.PI * 2)
                            ctx.stroke()
                            ctx.globalAlpha = 0.55
                            ctx.beginPath()
                            ctx.arc(width / 2, height / 2, 4.6, -0.35, 2.35)
                            ctx.stroke()
                            ctx.beginPath()
                            ctx.arc(width / 2, height / 2, 4.6, 2.8, 5.5)
                            ctx.stroke()
                            ctx.globalAlpha = 1
                            ctx.beginPath()
                            ctx.arc(width / 2, height / 2, 1.45, 0, Math.PI * 2)
                            ctx.fill()
                        }
                        Component.onCompleted: requestPaint()
                    }

                    NumberAnimation on rotation {
                        from: 0
                        to: 360
                        duration: 3200
                        loops: Animation.Infinite
                        running: rootMod.visible && rootMod.fullMode && rootMod.playing && rootMod.motionAllowed
                    }
                }

                Item {
                    id: museWaveform
                    width: 96
                    height: 22
                    anchors.verticalCenter: parent.verticalCenter

                    Canvas {
                        id: museCanvas
                        anchors.fill: parent
                        antialiasing: true
                        property color tint: rootMod.accentColor
                        onTintChanged: requestPaint()
                        onPaint: {
                            var ctx = getContext("2d")
                            ctx.clearRect(0, 0, width, height)
                            var levels = rootMod.museLevels
                            var count = rootMod.museBands
                            var barWidth = 2
                            var gap = (width - count * barWidth) / (count - 1)
                            var centerY = height / 2
                            var maxHalf = centerY - 1
                            ctx.fillStyle = tint

                            for (var i = 0; i < count; i++) {
                                var level = levels && levels[i] !== undefined ? levels[i] : 0.04
                                var half = 1 + level * (maxHalf - 1)
                                var x = i * (barWidth + gap)
                                var y = centerY - half
                                var barHeight = half * 2
                                var radius = barWidth / 2

                                ctx.beginPath()
                                ctx.moveTo(x + radius, y)
                                ctx.arcTo(x + barWidth, y, x + barWidth, y + radius, radius)
                                ctx.lineTo(x + barWidth, y + barHeight - radius)
                                ctx.arcTo(x + barWidth, y + barHeight, x + radius, y + barHeight, radius)
                                ctx.arcTo(x, y + barHeight, x, y + barHeight - radius, radius)
                                ctx.lineTo(x, y + radius)
                                ctx.arcTo(x, y, x + radius, y, radius)
                                ctx.closePath()
                                ctx.fill()
                            }
                        }

                        Connections {
                            target: rootMod
                            function onMuseLevelsChanged() { museCanvas.requestPaint() }
                        }
                        Component.onCompleted: requestPaint()
                    }
                }

                Item {
                    id: transportMark
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    height: 18

                    Row {
                        anchors.centerIn: parent
                        spacing: 3
                        visible: rootMod.playing
                        Repeater {
                            model: 2
                            Rectangle {
                                width: 3
                                height: 10
                                radius: 1
                                color: rootMod.accentColor
                            }
                        }
                    }

                    Canvas {
                        id: playCanvas
                        anchors.centerIn: parent
                        width: 11
                        height: 12
                        visible: !rootMod.playing
                        antialiasing: true
                        property color tint: rootMod.accentColor
                        onTintChanged: requestPaint()
                        onPaint: {
                            var ctx = getContext("2d")
                            ctx.clearRect(0, 0, width, height)
                            ctx.fillStyle = tint
                            ctx.beginPath()
                            ctx.moveTo(2, 1)
                            ctx.lineTo(width - 1, height / 2)
                            ctx.lineTo(2, height - 1)
                            ctx.closePath()
                            ctx.fill()
                        }
                        Component.onCompleted: requestPaint()
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                z: 2
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton
                cursorShape: Qt.PointingHandCursor
                // Full mode shows no transport glyphs, so a click on it means the
                // same as a click on the compact title: open the now-playing card,
                // where play/pause (and Space) live. The wheel still skips tracks.
                onClicked: { tip.hide(); root.mprisVisible = !root.mprisVisible }
                onWheel: function(wheel) {
                    if (!rootMod.player || wheel.angleDelta.y === 0) return
                    if (wheel.angleDelta.y > 0) {
                        if (rootMod.player.canGoNext) rootMod.player.next()
                    } else if (rootMod.player.canGoPrevious) {
                        rootMod.player.previous()
                    }
                    wheel.accepted = true
                }
            }
        }
    }

    readonly property string tooltipText: player
        ? (player.trackArtist ? player.trackArtist + " - " + player.trackTitle : player.trackTitle)
        : ""

    TooltipMixin { id: tip; root: rootMod.root; owner: rootMod; text: rootMod.tooltipText }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.RightButton
        onEntered: { if (rootMod.tooltipText) tip.show() }
        onExited:  { tip.hide() }
        onClicked: { tip.hide(); root.mprisVisible = !root.mprisVisible }
    }
}
