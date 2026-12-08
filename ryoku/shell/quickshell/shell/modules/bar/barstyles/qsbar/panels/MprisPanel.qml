import QtQuick
import Quickshell.Io
import "../../../../../components"
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Mpris
import shell.services
import "../modules"
import Ryoku.Ui.Singletons

// The now-playing card: the record on the left, the track and its transport on
// the right, and the desktop's 10-band equalizer underneath.
//
// It is the mpris widget's popup, so it opens where the widget is and closes on
// a click outside or Escape, like every other qsbar panel. The spectrum ringing
// the record is the shell's one cava feed (AudioBars), not a private analyser,
// and the equalizer is the Equalizer service: bands are live, and the filter only
// exists in the audio graph while the equalizer is on.
PanelWindow {
    id: mprisPanel
    required property var root

    screen: root.activePopupScreen

    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "ryoku-mpris"

    readonly property int barBottom: root.v2BarHeight
    readonly property int gap: 6

    // ── the player ──────────────────────────────────────────────────────────
    // Selection (incl. ghost-filtering) lives in MprisSelect so the bar widget
    // and this panel always agree on the active player.
    MprisSelect { id: sel }
    // RYOKU: DMS Bento media port
    property var chosenPlayer: null
    readonly property var availablePlayers: Mpris.players.values.filter(p => sel.isReal(p))
    // RYOKU: mpris pause player lock v3
    // Preserve a manually selected/latch player even when its status briefly
    // becomes Stopped; otherwise a different playing browser tab takes over.
    readonly property var player: chosenPlayer && Mpris.players.values.indexOf(chosenPlayer) >= 0
        ? chosenPlayer : sel.player
    readonly property string artUrl: artwork.source
    readonly property bool active: !!player
    readonly property bool playing: !!player && player.playbackState === MprisPlaybackState.Playing
    MprisArtwork { id: artwork; player: mprisPanel.player }
    Component.onCompleted: {
        if (root.mprisVisible && !chosenPlayer) chosenPlayer = sel.player
    }

    readonly property string playerName: {
        if (!player) return ""
        var n = player.identity || player.dbusName || ""
        return n.replace(/^org\.mpris\.MediaPlayer2\./, "")
    }

    // RYOKU: media capabilities (no Spotify heart bridge)
    property bool showLyrics: false
    readonly property bool lyricsHeld: visible && showLyrics && player === Music.player
    onLyricsHeldChanged: Music.hold(mprisPanel, lyricsHeld)
    // RYOKU: persistent visualizer options (separate from EQ and bar config).
    readonly property var defaultPlayerOptions: ({ layout: "bento", shape: "cookie", progress: "wave", animate: true, cards: false })
    property var playerOptions: Object.assign({}, defaultPlayerOptions)
    function loadPlayerOptions() {
        try {
            const v = JSON.parse(playerOptionsFile.text() || "{}")
            const d = defaultPlayerOptions
            playerOptions = {
                layout: ["bento", "material"].includes(v.layout) ? v.layout : d.layout,
                shape: ["cookie", "squircle", "disc", "rounded", "circle", "square", "slanted"].includes(v.shape) ? v.shape : d.shape,
                progress: ["wave", "straight", "hidden"].includes(v.progress) ? v.progress : d.progress,
                animate: typeof v.animate === "boolean" ? v.animate : d.animate,
                cards: typeof v.cards === "boolean" ? v.cards : d.cards
            }
        } catch(e) { playerOptions = Object.assign({}, defaultPlayerOptions) }
    }
    function setPlayerOption(key, value) {
        const next = Object.assign({}, playerOptions)
        next[key] = value
        playerOptions = next
        playerOptionsFile.setText(JSON.stringify(next, null, 2))
    }
    function resetPlayerOptions() {
        playerOptions = Object.assign({}, defaultPlayerOptions)
        playerOptionsFile.setText(JSON.stringify(playerOptions, null, 2))
    }
    FileView {
        id: playerOptionsFile
        path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/ryoku/player-visualizer.json"
        blockLoading: true
        printErrors: false
        atomicWrites: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: mprisPanel.loadPlayerOptions()
    }
    readonly property string repeatLabel: !player ? "Repetir" : player.loopState === MprisLoopState.Track ? "Repetir 1" : player.loopState === MprisLoopState.Playlist ? "Repetir tudo" : "Repetir"
    function mediaAction(action) {
        if (action === "lyrics") { showLyrics = !showLyrics; return }
        if (!player) return
        if (action === "restart" && player.canSeek) seekTo(0)
        else if (action === "shuffle" && player.shuffleSupported) player.shuffle = !player.shuffle
        else if (action === "repeat" && player.loopSupported) {
            player.loopState = player.loopState === MprisLoopState.None ? MprisLoopState.Playlist
                : player.loopState === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
        }
    }

    // ── live position ───────────────────────────────────────────────────────
    // Quickshell only refreshes `position` sporadically, so we extrapolate
    // locally while playing and resync whenever the player reports a fresh value.
    property real curPos: 0
    property real curLen: 0
    // RYOKU: reliable MPRIS duration v1
    property real _lastGoodLen: 0
    property string _lengthTrackKey: ""

    function _trackKey() {
        if (!mprisPanel.player) return ""
        return String(mprisPanel.player.dbusName || "") + "|"
            + String(mprisPanel.player.uniqueId || "") + "|"
            + String(mprisPanel.player.trackTitle || "")
    }

    function _metadataLengthSeconds() {
        if (!mprisPanel.player) return 0
        const meta = mprisPanel.player.metadata || ({})
        const raw = meta["mpris:length"]
        const n = Number(raw)
        if (!isFinite(n) || n <= 0) return 0
        return n > 100000 ? n / 1000000 : n
    }

    function syncTrackLength() {
        if (!mprisPanel.player) {
            _lengthTrackKey = ""
            _lastGoodLen = 0
            curLen = 0
            return
        }
        const key = _trackKey()
        if (key !== _lengthTrackKey) {
            _lengthTrackKey = key
            _lastGoodLen = 0
        }
        const direct = mprisPanel.player.lengthSupported
            ? Math.max(0, Number(mprisPanel.player.length) || 0) : 0
        const metadataLen = _metadataLengthSeconds()
        const candidate = direct > 0 ? direct : metadataLen
        if (candidate > 0) _lastGoodLen = candidate
        curLen = _lastGoodLen
    }
    property real _lastRead: -1
    property double seekDeadline: 0
    property real seekTarget: 0
    property string seekTrack: ""
    // RYOKU: pause-stable QS player v2
    property string _stableMediaKey: ""
    property real _heldPosition: 0
    property real _heldLength: 0
    property real _previousRaw: -1
    property real _seekGoal: -1
    property double _seekHoldUntil: 0
    property double _zeroSince: 0

    function _mediaKey(p) {
        if (!p) return ""
        const title = String(p.trackTitle || "")
        const ident = String(p.uniqueId || "")
        const artist = String(p.trackArtist || "")
        if (!title && !ident) return ""
        return String(p.dbusName || p.identity || "") + "|" + ident + "|" + title + "|" + artist
    }

    function syncReliablePosition() {
        const p = mprisPanel.player
        if (!p) return  // Temporary MPRIS disappearance must not erase the display.
        const key = _mediaKey(p)
        if (!key) return // Ignore incomplete metadata while browser changes state.
        const changed = key !== _stableMediaKey
        if (changed) {
            _stableMediaKey = key
            _heldPosition = 0
            _heldLength = 0
            _previousRaw = -1
            _seekGoal = -1
            _seekHoldUntil = 0
            _zeroSince = 0
        }

        const reportedLength = p.lengthSupported === true ? Number(p.length) : 0
        const metadataLength = Number((p.metadata || ({}))["mpris:length"])
        const altLength = isFinite(metadataLength) && metadataLength > 0
            ? (metadataLength > 100000 ? metadataLength / 1000000 : metadataLength) : 0
        const length = reportedLength > 0 ? reportedLength : altLength
        if (isFinite(length) && length > 0) _heldLength = length
        curLen = _heldLength

        const raw = Number(p.position)
        if (!isFinite(raw) || raw < 0) {
            curPos = _heldPosition
            return
        }
        const now = Date.now()
        if (_seekHoldUntil > now && _seekGoal >= 0) {
            if (Math.abs(raw - _seekGoal) > 1.5) {
                curPos = _heldPosition
                return
            }
            _seekHoldUntil = 0
            _seekGoal = -1
        }
        // Browser MPRIS can report 0 briefly when paused or resumed.
        // Ignore only zero for the *same track*, not a legitimate new track.
        if (!changed && raw < 0.1 && _heldPosition > 0.5) {
            if (!mprisPanel.playing) {
                _zeroSince = 0
                curPos = _heldPosition
                return
            }
            if (!_zeroSince) _zeroSince = now
            if (now - _zeroSince < 2500) {
                const cap = curLen > 0 ? curLen : 1e10
                _heldPosition = Math.min(cap, _heldPosition + 0.5)
                curPos = _heldPosition
                return
            }
            // A lasting zero while playing can be a real replay from the start.
        } else {
            _zeroSince = 0
        }
        if (_previousRaw >= 0 && Math.abs(raw - _previousRaw) < 0.05 && mprisPanel.playing) {
            const cap = curLen > 0 ? curLen : 1e10
            _heldPosition = Math.min(cap, _heldPosition + 0.5)
        } else {
            _heldPosition = curLen > 0 ? Math.min(raw, curLen) : raw
        }
        _previousRaw = raw
        curPos = _heldPosition
    }
    Timer {
        interval: 500
        repeat: true
        running: mprisPanel.visible && mprisPanel.active
        triggeredOnStart: true
        onTriggered: mprisPanel.syncReliablePosition()
    }

    onPlayerChanged: { if (player) syncReliablePosition() }
    onPlayingChanged: { if (player) syncReliablePosition() }
    function fmtTime(s) {
        if (!s || s < 0) return "0:00"
        var m = Math.floor(s / 60)
        var sec = Math.floor(s % 60)
        return m + ":" + (sec < 10 ? "0" + sec : "" + sec)
    }

    // Some players keep reporting a position past the end of the track (seen on
    // Sonora), which reads as 4:25 of a 3:42 song. The bar already clamps; so
    // does the readout beside it.
    readonly property real shownPos: mprisPanel.curLen > 0
        ? Math.min(mprisPanel.curPos, mprisPanel.curLen)
        : mprisPanel.curPos

    function seekTo(fraction) {
        if (!mprisPanel.player || !mprisPanel.player.canSeek || mprisPanel.curLen <= 0) return
        var target = Math.max(0, Math.min(1, fraction)) * mprisPanel.curLen
        mprisPanel.seekTarget = target
        mprisPanel.seekTrack = mprisPanel.player.trackTitle
        mprisPanel.seekDeadline = Date.now() + 2000
        mprisPanel.curPos = target
        _heldPosition = target
        _seekGoal = target
        _seekHoldUntil = Date.now() + 2000
        mprisPanel.player.position = target
    }

    // ── spectrum ────────────────────────────────────────────────────────────
    // One analyser serves every music surface; claim it only while the card is up.
    readonly property var levels: AudioBars.levels
    readonly property int bands: AudioBars.bars
    onVisibleChanged: {
        AudioBars.setActive(mprisPanel, false)
        // Ask the script what the graph actually looks like. The state file is
        // watched, but it is replaced by a rename, and a card that opens showing
        // last week's curve is worse than one that costs a process to be right.
        if (mprisPanel.visible)
            Equalizer.refresh()
    }
    Component.onDestruction: { AudioBars.setActive(mprisPanel, false); Music.hold(mprisPanel, false) }

    property real reveal: root.mprisVisible ? 1 : 0
    Behavior on reveal {
        NumberAnimation {
            duration: root.mprisVisible ? 160 : 120
            easing.type: root.mprisVisible ? Easing.OutCubic : Easing.InCubic
        }
    }
    visible: reveal > 0.001
    WlrLayershell.keyboardFocus: root.mprisVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // ── entry stagger ───────────────────────────────────────────────────────
    // The card assembles rather than appearing: the record swings in, then the
    // track, the transport, the equalizer and finally its presets. Each value is
    // an opacity AND the amount of travel left, so one number drives both.
    property real inCover: 0
    property real inText: 0
    property real inControls: 0
    property real inEq: 0
    property real inPresets: 0

    ParallelAnimation {
        id: intro
        NumberAnimation { target: mprisPanel; property: "inCover"; from: 0; to: 1; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 0.9 }
        SequentialAnimation {
            PauseAnimation { duration: 60 }
            NumberAnimation { target: mprisPanel; property: "inText"; from: 0; to: 1; duration: 340; easing.type: Easing.OutCubic }
        }
        SequentialAnimation {
            PauseAnimation { duration: 110 }
            NumberAnimation { target: mprisPanel; property: "inControls"; from: 0; to: 1; duration: 340; easing.type: Easing.OutCubic }
        }
        SequentialAnimation {
            PauseAnimation { duration: 160 }
            NumberAnimation { target: mprisPanel; property: "inEq"; from: 0; to: 1; duration: 380; easing.type: Easing.OutCubic }
        }
        SequentialAnimation {
            PauseAnimation { duration: 220 }
            NumberAnimation { target: mprisPanel; property: "inPresets"; from: 0; to: 1; duration: 380; easing.type: Easing.OutCubic }
        }
    }

    Connections {
        target: mprisPanel.root
        function onMprisVisibleChanged() {
            if (!mprisPanel.root.mprisVisible) return
            // Latch current player once per popup opening. The user can still
            // change the selection using the existing Players panel.
            mprisPanel.chosenPlayer = sel.player
            mprisPanel.inCover = 0; mprisPanel.inText = 0; mprisPanel.inControls = 0
            mprisPanel.inEq = 0; mprisPanel.inPresets = 0
            intro.restart()
        }
    }

    MouseArea { anchors.fill: parent; onClicked: root.mprisVisible = false }

    Rectangle {
        id: card
        // Wide enough for the record beside a full track block, and for ten band
        // sliders that still read as sliders rather than hairlines.
        width: Math.min(708, parent.width - 12)
        height: Math.min(col.implicitHeight + 28, Math.max(100, mprisPanel.height - barBottom - gap * 2))
        radius: reveal > 0.001 ? root.panelRadius : 0
        color: "transparent"
        border.color: root.panelBorder
        border.width: 0
        PillShadow { theme: root }
        ConnectedPanelSurface {
            root: mprisPanel.root
            ownerActive: mprisPanel.root.mprisVisible
            targetX: mprisPanel.root.mprisBarX
            reveal: mprisPanel.reveal
        }

        x: Math.round(Math.max(6, Math.min(root.mprisBarX - width / 2, parent.width - width - 6)))
        y: root.barPosition === "bottom"
            ? (parent.height - barBottom - gap - height) + 2 * (1 - mprisPanel.reveal)
            : (barBottom + gap) - 2 * (1 - mprisPanel.reveal)
        opacity: mprisPanel.reveal
        focus: root.mprisVisible

        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape) { root.mprisVisible = false; event.accepted = true }
            else if (event.key === Qt.Key_Space && mprisPanel.player) {
                mprisPanel.player.togglePlaying(); event.accepted = true
            }
        }

        MouseArea { anchors.fill: parent; onClicked: {} }

        Flickable {
            anchors.fill: parent
            anchors.margins: 14
            contentWidth: width
            contentHeight: col.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height
            Column {
                id: col
                width: parent.width
                spacing: 10

            DmsBentoChrome {
                width: parent.width
                host: mprisPanel
            }
            Rectangle { width: parent.width; height: 1; color: root.sep }

            // ── equalizer ───────────────────────────────────────────────────
            Item {
                width: parent.width
                height: 20
                opacity: mprisPanel.inEq
                transform: Translate { y: 8 * (1 - mprisPanel.inEq) }

                UiText {
                    anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                    text: I18n.tr("EQUALIZER")
                    color: root.ink; font.family: root.mono; font.pixelSize: 11
                    font.letterSpacing: 2; font.weight: Font.Medium
                }
                Row {
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    // The state, in the user's words: which curve is loaded, and
                    // whether the filter is actually in the audio graph.
                    UiText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Equalizer.presetLabel(Equalizer.preset)
                        color: root.sumiHi
                        font.family: root.mono; font.pixelSize: 10; font.letterSpacing: 1
                    }
                    Rectangle {
                        id: eqToggle
                        anchors.verticalCenter: parent.verticalCenter
                        width: 44; height: 20
                        radius: root.panelButtonRadius
                        color: Equalizer.on ? root.fillActive
                             : (eqToggleMa.containsMouse ? root.fillHover : root.fillIdle)
                        border.width: 1
                        border.color: (Equalizer.on || eqToggleMa.containsMouse) ? root.seal : root.sep
                        Behavior on color { ColorAnimation { duration: 120 } }
                        UiText {
                            anchors.centerIn: parent
                            text: Equalizer.on ? I18n.tr("ON") : I18n.tr("OFF")
                            color: Equalizer.on ? root.seal : Qt.rgba(root.seal.r, root.seal.g, root.seal.b, 0.45)
                            font.family: root.mono; font.pixelSize: 10; font.weight: Font.Medium
                        }
                        MouseArea {
                            id: eqToggleMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Equalizer.setOn(!Equalizer.on)
                        }
                    }
                }
            }

            // ── the ten bands ──
            Row {
                id: bandRow
                width: parent.width
                height: 132
                opacity: mprisPanel.inEq
                transform: Translate { y: 14 * (1 - mprisPanel.inEq) }

                Repeater {
                    model: Equalizer.bandCount
                    delegate: Item {
                        id: band
                        required property int index
                        width: bandRow.width / Equalizer.bandCount
                        height: bandRow.height

                        // While the finger is down the slider owns its value, so
                        // the service's answer (which arrives a few ms later, and
                        // once more after the debounce) can never yank it back.
                        property bool dragging: false
                        property int dragDb: 0
                        readonly property int db: dragging ? dragDb : Equalizer.gainAt(index)
                        readonly property real frac: (db + Equalizer.range) / (2 * Equalizer.range)

                        readonly property int trackHeight: band.height - 34
                        readonly property real handleSize: 13

                        function dbAt(y) {
                            var usable = band.trackHeight - band.handleSize
                            var t = 1 - Math.max(0, Math.min(1, (y - band.handleSize / 2) / usable))
                            return Math.round(t * 2 * Equalizer.range - Equalizer.range)
                        }

                        Timer {
                            id: livePush
                            interval: 110
                            onTriggered: Equalizer.setBand(band.index, band.dragDb)
                        }

                        Rectangle {
                            id: bandTrack
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: parent.top
                            width: 10
                            height: band.trackHeight
                            radius: 5
                            color: root.fillIdle
                            border.width: 1
                            border.color: bandMa.containsMouse || band.dragging ? root.seal : root.sep
                            Behavior on border.color { ColorAnimation { duration: 120 } }

                            // filled from the floor, the way a graphic EQ reads
                            Rectangle {
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.margins: 1
                                height: Math.max(0, (parent.height - 2) * band.frac)
                                radius: 4
                                color: Equalizer.on ? root.seal
                                     : Qt.rgba(root.seal.r, root.seal.g, root.seal.b, 0.35)
                                Behavior on height { NumberAnimation { duration: band.dragging ? 0 : 220; easing.type: Easing.OutCubic } }
                            }

                            // 0 dB, so a boost reads apart from a cut
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: (parent.height - 2) * 0.5
                                width: parent.width + 6
                                height: 1
                                color: Qt.rgba(root.ink.r, root.ink.g, root.ink.b, 0.22)
                            }
                        }

                        Rectangle {
                            id: handle
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: band.handleSize
                            height: width
                            radius: width / 2
                            y: (band.trackHeight - band.handleSize) * (1 - band.frac)
                            color: root.paper
                            border.width: 2
                            border.color: Equalizer.on ? root.seal
                                : Qt.rgba(root.seal.r, root.seal.g, root.seal.b, 0.45)
                            scale: band.dragging ? 1.18 : 1
                            Behavior on y { NumberAnimation { duration: band.dragging ? 0 : 220; easing.type: Easing.OutCubic } }
                            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        }

                        MouseArea {
                            id: bandMa
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: parent.top
                            width: 22
                            height: band.trackHeight
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onPressed: (m) => {
                                band.dragDb = band.dbAt(m.y)
                                band.dragging = true
                                livePush.restart()
                            }
                            onPositionChanged: (m) => {
                                if (!band.dragging) return
                                var next = band.dbAt(m.y)
                                if (next === band.dragDb) return
                                band.dragDb = next
                                if (!livePush.running) livePush.restart()
                            }
                            onReleased: {
                                livePush.stop()
                                Equalizer.setBand(band.index, band.dragDb)
                                band.dragging = false
                            }
                            onCanceled: {
                                livePush.stop()
                                band.dragging = false
                            }
                            onWheel: (w) => {
                                var step = w.angleDelta.y > 0 ? 1 : -1
                                Equalizer.setBand(band.index, Equalizer.gainAt(band.index) + step)
                            }
                        }

                        UiText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: bandTrack.bottom
                            anchors.topMargin: 4
                            text: bandMa.containsMouse || band.dragging
                                ? (band.db > 0 ? "+" + band.db : "" + band.db)
                                : Equalizer.bandLabels[band.index]
                            color: bandMa.containsMouse || band.dragging ? root.seal : root.sumi
                            font.family: root.mono; font.pixelSize: 9
                        }
                    }
                }
            }

            // ── presets ──
            Grid {
                width: parent.width
                columns: 4
                rows: 2
                columnSpacing: 6
                rowSpacing: 6
                opacity: mprisPanel.inPresets
                transform: Translate { y: 12 * (1 - mprisPanel.inPresets) }

                Repeater {
                    model: Equalizer.presets
                    delegate: Rectangle {
                        id: presetTile
                        required property string modelData
                        readonly property bool on: Equalizer.preset === modelData
                        width: (parent.width - 3 * 6) / 4
                        height: 24
                        radius: root.panelButtonRadius
                        color: presetTile.on ? root.fillActive
                             : (presetMa.containsMouse ? root.fillHover : root.fillIdle)
                        border.width: 1
                        border.color: (presetTile.on || presetMa.containsMouse) ? root.seal : root.sep
                        Behavior on color { ColorAnimation { duration: 120 } }
                        UiText {
                            anchors.centerIn: parent
                            text: Equalizer.presetLabel(presetTile.modelData)
                            color: presetTile.on ? root.seal : root.ink
                            font.family: root.mono; font.pixelSize: 10
                        }
                        MouseArea {
                            id: presetMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Equalizer.applyPreset(presetTile.modelData)
                        }
                    }
                }
            }
            }
        }
    }
}
