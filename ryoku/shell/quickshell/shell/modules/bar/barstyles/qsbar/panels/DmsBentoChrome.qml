// Adapted from Avenge Media LLC, BentoChrome.qml and MediaTransport.qml (MIT).
// Upstream commit cb88a3749ed2f48c75cfb3cd0143c42bca852707.
// DMS presentation geometry retained; Ryoku service and widget adapters below.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import Ryoku.Ui as Ui
import Ryoku.Ui.Singletons as UiTokens
import Quickshell.Services.Mpris
import Quickshell.Widgets
import shell.services as Ryoku
import "../modules"
import "../../../../../components" as Components

Item {
    id: root
    required property var host
    readonly property var player: host.player
    readonly property var barTheme: host.root
    readonly property color accent: barTheme.seal
    readonly property color textColor: barTheme.ink
    readonly property color mutedColor: barTheme.sumiHi
    readonly property color tonal: Qt.tint(barTheme.paper, Qt.rgba(accent.r, accent.g, accent.b, 0.19))
    readonly property color strongTonal: Qt.tint(barTheme.paper, Qt.rgba(accent.r, accent.g, accent.b, 0.34))
    readonly property color onAccent: Qt.hsla(accent.hslHue, 0.12, accent.hslLightness > 0.5 ? 0.08 : 0.94, 1)
    readonly property string title: player?.trackTitle || "Nenhuma reprodução"
    readonly property string artist: player?.trackArtist || ""
    readonly property string album: player?.trackAlbum || ""
    readonly property string face: Ryoku.Theme.fontPrimary
    readonly property bool materialLayout: host.playerOptions.layout === "material"
    readonly property string artShape: host.playerOptions.shape
    readonly property bool shaderShape: artShape === "cookie" || artShape === "disc"
    readonly property bool motionOn: host.playerOptions.animate && host.visible && host.playing && !lyricsShown
    readonly property real contentWidth: width
    readonly property bool compact: width < 480
    readonly property real artColumnWidth: compact ? contentWidth : Math.round((contentWidth - 24) * 0.5)
    readonly property real deckWidth: compact ? contentWidth : contentWidth - artColumnWidth - 24
    readonly property real artworkSize: Math.round(Math.min(artColumnWidth, materialLayout ? 260 : 336))
    readonly property bool lyricsShown: host.showLyrics && host.visible && !!player
    readonly property bool seekShown: !!player && host.playerOptions.progress !== "hidden"
    readonly property bool hasSeekbar: !!player && host.curLen > 0
    readonly property real deckFixedHeight: sourceRow.height + titleBlock.height + (seekShown ? seekBlock.height + 16 : 0) + optionGroup.height + 24 * 2 + 16
    readonly property real transportSize: Math.round(Math.max(56, Math.min(70, artworkSize - deckFixedHeight)))
    readonly property real stageWidth: lyricsShown && !compact ? artColumnWidth : artworkSize
    readonly property real stageHeight: lyricsShown && !compact ? Math.max(artworkSize, deck.height) : artworkSize
    readonly property real columnHeight: compact ? stageHeight + 24 + deck.height : Math.max(stageHeight, deck.height)
    property string panel: ""
    property real volumeDeckHeight: 0
    onPlayerChanged: panel = ""
    implicitHeight: columnHeight
    height: implicitHeight
    // RYOKU: configurable media appearance v2

    // DMS Bento stage: the lyrics replace the artwork in place.
    Item {
        id: stage
        x: root.compact ? Math.round((root.width-width)/2) : (root.materialLayout ? root.width-root.artColumnWidth : 0) + Math.round((root.artColumnWidth - width) / 2)
        y: root.compact ? 0 : Math.round((parent.height - height) / 2)
        width: root.stageWidth
        height: root.stageHeight

        Item {
            id: art
            anchors.centerIn: parent
            width: root.artworkSize * (root.artShape === "slanted" || root.artShape === "squircle" ? 0.9 : 1); height: width
            visible: opacity > 0
            opacity: root.lyricsShown ? 0 : 1
            scale: root.lyricsShown ? 0.88 : 1
            Behavior on opacity { NumberAnimation { duration: 180 } }
            Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            property real swayAngle: 0
            rotation: root.artShape === "slanted" ? -6 : root.artShape === "squircle" && root.motionOn ? swayAngle : 0
            SequentialAnimation on swayAngle {
                running: root.artShape === "squircle" && root.motionOn
                loops: Animation.Infinite
                NumberAnimation { to: 5; duration: 1500; easing.type: Easing.InOutSine }
                NumberAnimation { to: -5; duration: 3000; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0; duration: 1500; easing.type: Easing.InOutSine }
            }
            layer.enabled: visible && root.shaderShape
            // Original DMS art-shape shader and Fourier terms from its MaterialShapes cookie12.
            layer.effect: ShaderEffect {
                property real morph: 1 // RYOKU: pause-stable QS player v2
                Behavior on morph { NumberAnimation { duration: 450; easing.type: Easing.InOutCubic } }
                property real spinAngle: 0
                property real sizePx: art.width
                property real lobes: 12
                property vector4d terms: Qt.vector4d(0.4689801704599048, 0.022477932157658878, -0.0012952687177835067, -0.0010018935108988196)
                property real disc: root.artShape === "disc" ? 1 : 0
                fragmentShader: Qt.resolvedUrl("dms-art_shape.frag.qsb")
                NumberAnimation on spinAngle {
                    from: 0; to: 6.283185307; duration: 30000; loops: Animation.Infinite
                    running: root.motionOn && root.shaderShape
                }
            }
            ClippingRectangle {
                anchors.fill: parent
                radius: root.artShape === "circle" ? width/2 : root.artShape === "rounded" ? 24
                    : root.artShape === "squircle" ? width*0.22 : root.artShape === "slanted" ? 12 : 0
                color: root.tonal
                IconText { anchors.centerIn: parent; text: "music_note"; color: root.accent; font.pixelSize: 56 }
                Image {
                    anchors.fill: parent
                    source: root.host.artUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize.width: 672; sourceSize.height: 672
                }
            }
        }
        Loader {
            anchors.fill: parent
            active: root.lyricsShown
            sourceComponent: Item {
                clip: true
                PlayerLyrics {
                    anchors.fill: parent
                    visible: root.host.player === Ryoku.Music.player
                    ink: root.textColor; dim: root.mutedColor; accent: root.accent
                    face: root.face
                }
                Text {
                    anchors.centerIn: parent; width: parent.width
                    visible: root.host.player !== Ryoku.Music.player
                    text: "Letras indisponíveis para este reprodutor."
                    wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter
                    font.family: root.face; font.pixelSize: 14; color: root.mutedColor
                }
            }
        }
    }

    Item {
        id: deck
        x: root.compact || root.materialLayout ? 0 : parent.width - width
        y: root.compact ? stage.height + 24 : Math.round((parent.height - height) / 2)
        width: root.deckWidth
        height: root.panel === "volume" && root.volumeDeckHeight > 0 ? root.volumeDeckHeight : root.panel === "settings" ? Math.max(controls.height, 380) : controls.height
        Rectangle {
            x: controls.x + deckCard.x; y: controls.y + deckCard.y
            width: deckCard.width; height: deckCard.height
            visible: root.host.playerOptions.cards && root.panel === ""
            radius: 18
            color: root.tonal
        }
        Column {
            id: controls
            width: parent.width
            spacing: 24
            opacity: root.panel === "" ? 1 : 0
            enabled: root.panel === ""
            // Keep the controls in the layout even while transparent.
            visible: true
            transform: Translate { x: root.panel === "" ? 0 : -30 }
            Behavior on opacity { NumberAnimation { duration: 160 } }

            Item {
                id: sourceRow
                width: parent.width; height: 32
                Row {
                    anchors.centerIn: parent
                    spacing: 8
                    Text {
                        id: sourceLabel
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, sourceRow.width / 2)
                        text: "Ouvindo de"
                        color: root.mutedColor; font.family: root.face; font.pixelSize: 13; elide: Text.ElideRight
                    }
                    Rectangle {
                        width: Math.max(44, Math.min(sourceName.implicitWidth + 28, sourceRow.width - sourceLabel.width - parent.spacing))
                        height: 32; radius: height / 2; color: root.tonal
                        Text {
                            id: sourceName
                            anchors.centerIn: parent; width: parent.width - 20
                            horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                            font.family: root.face; font.pixelSize: 13
                            text: root.host.playerName || "Mídia"; color: root.textColor
                        }
                        MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: !!root.player; onClicked: root.panel = "players" }
                    }
                }
            }

            Column {
                id: deckCard
                width: parent.width; spacing: 24
                Column {
                    id: titleBlock
                    width: parent.width; spacing: 4
                    TextMetrics { id: titleMeasure; text: root.title; font.family: root.face; font.pixelSize: 36; font.weight: Font.Bold }
                    Text {
                        width: parent.width
                        height: 46
                        text: root.title
                        color: root.accent
                        font.family: root.face
                        font.pixelSize: Math.max(24, Math.min(36, Math.floor(36 * width / Math.max(1, titleMeasure.advanceWidth))))
                        font.weight: Font.Bold
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        text: [root.artist, root.album].filter(Boolean).join(" · ") || " "
                        color: root.mutedColor; font.family: root.face; font.pixelSize: 14
                        horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                    }
                }

                Column {
                    id: controlsBlock
                    width: parent.width; spacing: 16
                    Column {
                        id: seekBlock
                        width: parent.width; spacing: 4; visible: root.seekShown
                        Item {
                            id: seekbar
                            property real dragFraction: 0
                            readonly property real value: seekMouse.pressed ? dragFraction : root.host.curLen > 0 ? Math.max(0, Math.min(1, root.host.shownPos / root.host.curLen)) : 0
                            width: parent.width; height: 30
                            opacity: root.hasSeekbar ? 1 : 0.35
                            Canvas {
                                id: wave
                                anchors.fill: parent
                                // RYOKU: animated wave sync with launcher v1
                                property real phase: 0
                                onPaint: {
                                    var c = getContext("2d"); c.reset()
                                    var w = width, mid = height/2, end = Math.max(0, Math.min(w, w*seekbar.value))
                                    c.lineWidth=4; c.lineCap="round"; c.strokeStyle=root.tonal
                                    c.beginPath(); c.moveTo(2,mid); c.lineTo(w-2,mid); c.stroke()
                                    c.strokeStyle=root.accent; c.beginPath()
                                    for(var x=2;x<=Math.max(2,end-2);x+=1) {
                                        var y=mid+(root.host.playerOptions.progress === "wave"
                                            ? 3*Math.sin(x*2*Math.PI/24 + wave.phase) : 0)
                                        if(x===2)c.moveTo(x,y);else c.lineTo(x,y)
                                    }
                                    c.stroke()
                                }
                                Connections { target: seekbar; function onValueChanged() { wave.requestPaint() } }
                                Connections { target: root; function onAccentChanged() { wave.requestPaint() } function onTonalChanged() { wave.requestPaint() } }
                                Connections { target: root.host; function onPlayerOptionsChanged() { wave.requestPaint() } }
                                onWidthChanged: requestPaint()
                                onHeightChanged: requestPaint()
                            }
                            FrameAnimation {
                                running: root.host.playing && root.host.visible
                                    && seekbar.visible && root.host.playerOptions.progress === "wave"
                                onTriggered: {
                                    wave.phase = Date.now() / 400
                                    wave.requestPaint()
                                }
                            }
                            Connections {
                                target: root.host
                                function onPlayingChanged() { wave.requestPaint() }
                            }
                            Rectangle { x: Math.max(0, Math.min(parent.width-width, parent.width*seekbar.value-width/2)); anchors.verticalCenter: parent.verticalCenter; width: 5; height: 28; radius: 3; color: root.accent }
                            MouseArea {
                                id: seekMouse
                                anchors.fill: parent; enabled: root.hasSeekbar && root.player?.canSeek
                                cursorShape: Qt.PointingHandCursor
                                preventStealing: true
                                property var dragPlayer: null
                                property string dragTrack: ""
                                function preview(x) { seekbar.dragFraction = Math.max(0, Math.min(1, x / Math.max(1, width))) }
                                onPressed: mouse => { dragPlayer = root.player; dragTrack = root.title; preview(mouse.x) }
                                onPositionChanged: mouse => { if (seekMouse.pressed) preview(mouse.x) }
                                onReleased: mouse => {
                                    preview(mouse.x)
                                    if (dragPlayer === root.player && dragTrack === root.title)
                                        root.host.seekTo(seekbar.dragFraction)
                                }
                            }
                        }
                        Item {
                            width: parent.width; height: 16
                            Text { anchors.left: parent.left; text: root.host.fmtTime(seekMouse.pressed ? seekbar.dragFraction * root.host.curLen : root.host.shownPos); font.family: root.face; font.pixelSize: 12; color: root.mutedColor }
                            Text { anchors.right: parent.right; text: root.host.fmtTime(root.host.curLen); font.family: root.face; font.pixelSize: 12; color: root.mutedColor }
                        }
                    }
                    // DMS MediaTransport: the center control has the larger weight.
                    RowLayout {
                        id: transport
                        width: parent.width; height: root.transportSize; spacing: 6
                        TransportButton {
                            glyph: "skip_previous"; hint: "Anterior ou reiniciar"
                            enabled: !!root.player && (root.player.canGoPrevious || root.player.canSeek)
                            onActivated: {
                                if (root.host.shownPos > 3 && root.player.canSeek) root.host.seekTo(0)
                                else if (root.player.canGoPrevious) root.player.previous()
                                else root.host.seekTo(0)
                            }
                        }
                        TransportButton {
                            glyph: root.host.playing ? "pause" : "play_arrow"; hint: root.host.playing ? "Pausar" : "Reproduzir"
                            weight: 1.5; primary: true
                            enabled: !!root.player && root.player.canTogglePlaying
                            onActivated: root.player.togglePlaying()
                        }
                        TransportButton {
                            glyph: "skip_next"; hint: "Próxima"
                            enabled: !!root.player && root.player.canGoNext
                            onActivated: root.player.next()
                        }
                    }
                    // DMS optionGroup: one segmented row of icon controls.
                    Row {
                        id: optionGroup
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 2; height: 40
                        readonly property var segments: [lyricsButton, shuffleButton, repeatButton, volumeButton, outputButton, settingsButton]
                        readonly property var shownSegments: segments.filter(segment => segment.visible)
                        readonly property real segmentWidth: Math.max(28, Math.min(48, (controlsBlock.width-(shownSegments.length-1)*spacing)/Math.max(1,shownSegments.length)))
                        readonly property real outerRadius: height/2
                        function joinRadius(segment) { return segment.pressed ? 5 : segment.checked ? outerRadius : 8 }
                        function leadingRadius(segment) { return segment === shownSegments[0] ? outerRadius : joinRadius(segment) }
                        function trailingRadius(segment) { return segment === shownSegments[shownSegments.length-1] ? outerRadius : joinRadius(segment) }
                        OptionButton {
                            id: lyricsButton; glyph: "lyrics"; hint: "Letras"; enabled: !!root.player; checked: root.lyricsShown
                            onActivated: root.host.mediaAction("lyrics")
                        }
                        OptionButton {
                            id: shuffleButton; glyph: "shuffle"; hint: "Aleatório"; enabled: !!root.player?.shuffleSupported
                            checked: !!root.player?.shuffle; onActivated: root.host.mediaAction("shuffle")
                        }
                        OptionButton {
                            id: repeatButton
                            glyph: root.player?.loopState === MprisLoopState.Track ? "repeat_one" : "repeat"
                            hint: root.host.repeatLabel; enabled: !!root.player?.loopSupported
                            checked: !!root.player && root.player.loopState !== MprisLoopState.None
                            onActivated: root.host.mediaAction("repeat")
                        }
                        OptionButton {
                            id: volumeButton; glyph: "volume_up"; hint: "Volume"; enabled: !!root.player?.volumeSupported || !!Ryoku.Audio.sink?.audio
                            onActivated: { root.volumeDeckHeight = deck.height; root.panel = "volume" }
                        }
                        OptionButton {
                            id: outputButton; glyph: "speaker"; hint: "Dispositivos de áudio"; enabled: Ryoku.Audio.outputs.length > 0
                            onActivated: root.panel = "devices"
                        }
                        OptionButton {
                            id: settingsButton; glyph: "settings"; hint: "Configurar player"
                            onActivated: root.panel = "settings"
                        }
                    }
                }
            }
        }

        // The sheet takes the deck's place, as in the DMS Bento component.
        Column {
            anchors.fill: parent; spacing: 10
            visible: root.panel !== ""
            Row {
                spacing: UiTokens.Tokens.s2
                Ui.Btn {
                    activeFocusOnTab: true
                    width: implicitWidth; height: 32
                    anchors.verticalCenter: parent.verticalCenter
                    text: "‹ VOLTAR"
                    onAct: root.panel = ""
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.panel === "volume" ? "Volume do sistema" : root.panel === "devices" ? "Saída de áudio" : root.panel === "settings" ? "Configurar player" : "Reprodutores"
                    font.family: UiTokens.Tokens.ui
                    font.pixelSize: UiTokens.Tokens.fBody
                    font.weight: Font.DemiBold
                    color: UiTokens.Tokens.ink
                }
            }
            // RYOKU: native system volume v3. The local drag value is
            // independent while pressed, then follows the real PipeWire sink.
            Item {
                id: systemVolumePane
                width: parent.width
                height: Math.max(0, deck.height - 50)
                visible: root.panel === "volume"

                AudioData { id: nativePlayerAudio }
                readonly property var sinkAudio: nativePlayerAudio.sink && nativePlayerAudio.sink.ready ? nativePlayerAudio.sink.audio : null
                readonly property real level: Math.max(0, Math.min(1, nativePlayerAudio.volume / 100))
                readonly property string outputName: Ryoku.Audio.nodeLabel(nativePlayerAudio.sink) || "Saída padrão"

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: volumeCard.implicitHeight + UiTokens.Tokens.s4 * 2
                    radius: UiTokens.Tokens.radius * 2
                    color: UiTokens.Tokens.paperLift
                    border.width: UiTokens.Tokens.border
                    border.color: UiTokens.Tokens.lineSoft

                    Column {
                        id: volumeCard
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: UiTokens.Tokens.s4
                        anchors.rightMargin: UiTokens.Tokens.s4
                        spacing: UiTokens.Tokens.s3

                        Row {
                            width: parent.width
                            height: 24
                            Text {
                                width: parent.width - levelText.width
                                anchors.verticalCenter: parent.verticalCenter
                                text: "VOLUME"
                                color: UiTokens.Tokens.inkMuted
                                font.family: UiTokens.Tokens.ui
                                font.pixelSize: UiTokens.Tokens.fMicro
                                font.weight: Font.DemiBold
                                font.letterSpacing: UiTokens.Tokens.trackLabel
                            }
                            Text {
                                id: levelText
                                anchors.verticalCenter: parent.verticalCenter
                                text: Math.round(volumeRail.shown * 100) + "%"
                                color: UiTokens.Tokens.ink
                                font.family: UiTokens.Tokens.mono
                                font.pixelSize: UiTokens.Tokens.fBody
                                font.weight: Font.DemiBold
                            }
                        }

                        Item {
                            id: volumeRail
                            width: parent.width
                            height: 38
                            property real shown: systemVolumePane.level

                            function sync() {
                                if (!volumeMouse.pressed)
                                    shown = systemVolumePane.level
                            }
                            function setAt(px) {
                                const next = Math.max(0, Math.min(1, (px-track.x)/Math.max(1, track.width)))
                                shown = next
                                var s = nativePlayerAudio.sink
                                if (!s || !s.ready || !s.audio) return
                                if (s.audio.muted && next > 0) s.audio.muted = false
                                s.audio.volume = next
                            }

                            Connections {
                                target: systemVolumePane
                                function onLevelChanged() { volumeRail.sync() }
                            }
                            Timer {
                                id: volumeResync
                                interval: 140
                                onTriggered: volumeRail.sync()
                            }

                            Rectangle {
                                id: track
                                x: 8
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.max(1, parent.width - 16)
                                height: 5
                                radius: height / 2
                                color: UiTokens.Tokens.line
                                Rectangle {
                                    width: volumeRail.shown * parent.width
                                    height: parent.height
                                    radius: parent.radius
                                    color: UiTokens.Tokens.sun
                                }
                            }
                            Rectangle {
                                x: Math.max(0, Math.min(parent.width-width,
                                    track.x + volumeRail.shown*track.width - width/2))
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16; height: 16; radius: 8
                                color: UiTokens.Tokens.bone
                                border.width: 2
                                border.color: UiTokens.Tokens.sun
                            }
                            MouseArea {
                                id: volumeMouse
                                anchors.fill: parent
                                enabled: !!systemVolumePane.sinkAudio
                                preventStealing: true
                                acceptedButtons: Qt.LeftButton
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onPressed: mouse => volumeRail.setAt(mouse.x)
                                onPositionChanged: mouse => { if (volumeMouse.pressed) volumeRail.setAt(mouse.x) }
                                onReleased: volumeResync.restart()
                                onCanceled: volumeResync.restart()
                            }
                        }

                        Text {
                            width: parent.width
                            text: systemVolumePane.outputName
                            color: UiTokens.Tokens.inkMuted
                            font.family: UiTokens.Tokens.ui
                            font.pixelSize: UiTokens.Tokens.fSmall
                            elide: Text.ElideMiddle
                            horizontalAlignment: Text.AlignHCenter
                        }
                    }
                }
            }
            // RYOKU: native Ryoku controls; no generic Qt dropdowns.
            Flickable {
                id: visualSettings
                width: parent.width
                height: Math.max(0, deck.height - 50)
                visible: root.panel === "settings"
                clip: true
                contentWidth: width
                contentHeight: settingsRows.implicitHeight + 3
                boundsBehavior: Flickable.StopAtBounds
                Controls.ScrollBar.vertical: Ui.ScrollRail { policy: Controls.ScrollBar.AsNeeded }
                Ui.WheelScroll { }
                Column {
                    id: settingsRows
                    width: Math.max(1, visualSettings.width - 10)
                    spacing: 7

                    Text {
                        width: parent.width
                        text: "APARÊNCIA"
                        font.family: UiTokens.Tokens.ui
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                        font.letterSpacing: UiTokens.Tokens.trackLabel
                        color: UiTokens.Tokens.inkMuted
                    }
                    Rectangle { width: parent.width; height: 1; color: UiTokens.Tokens.lineSoft }

                    Repeater {
                        model: [
                            { label: "Estilo do player", key: "layout", values: ["bento","material"],
                              labels: { bento: "Capa à esquerda", material: "Capa à direita" } },
                            { label: "Formato da capa", key: "shape", values: ["cookie","squircle","disc","rounded","circle","square","slanted"],
                              labels: { cookie: "Flor giratória", squircle: "Oscilante", disc: "Vinil", rounded: "Arredondado", circle: "Círculo", square: "Quadrado", slanted: "Inclinado" } },
                            { label: "Barra de progresso", key: "progress", values: ["wave","straight","hidden"],
                              labels: { wave: "Ondulada", straight: "Reta", hidden: "Oculta" } }
                        ]
                        delegate: Column {
                            id: row
                            required property var modelData
                            width: settingsRows.width
                            spacing: 5
                            Text {
                                text: row.modelData.label
                                color: UiTokens.Tokens.ink
                                font.family: UiTokens.Tokens.ui
                                font.pixelSize: UiTokens.Tokens.fBody
                            }
                            Ui.Seg {
                                width: row.width
                                options: row.modelData.values
                                labels: row.modelData.labels
                                current: root.host.playerOptions[row.modelData.key]
                                onChose: key => root.host.setPlayerOption(row.modelData.key, key)
                            }
                            Rectangle { width: parent.width; height: 1; color: UiTokens.Tokens.lineSoft }
                        }
                    }

                    Repeater {
                        model: [
                            { label: "Animação da capa", key: "animate" },
                            { label: "Fundo dos cartões", key: "cards" }
                        ]
                        delegate: Column {
                            id: toggleRow
                            required property var modelData
                            width: settingsRows.width
                            spacing: 6
                            Item {
                                width: parent.width
                                height: 28
                                Text {
                                    anchors.left: parent.left
                                    anchors.right: optSwitch.left
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: toggleRow.modelData.label
                                    elide: Text.ElideRight
                                    font.family: UiTokens.Tokens.ui
                                    font.pixelSize: UiTokens.Tokens.fBody
                                    color: UiTokens.Tokens.ink
                                }
                                Ui.Sw {
                                    id: optSwitch
                                    width: implicitWidth; height: implicitHeight
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    on: root.host.playerOptions[toggleRow.modelData.key] === true
                                    onToggled: value => root.host.setPlayerOption(toggleRow.modelData.key, value)
                                }
                            }
                            Rectangle { width: parent.width; height: 1; color: UiTokens.Tokens.lineSoft }
                        }
                    }
                    Ui.Btn {
                        width: Math.min(parent.width, implicitWidth)
                        height: implicitHeight
                        activeFocusOnTab: true
                        text: "RESTAURAR PADRÕES"
                        onAct: root.host.resetPlayerOptions()
                    }
                }
            }
            ListView {
                width: parent.width
                height: Math.max(0, deck.height-58)
                visible: root.panel === "players" || root.panel === "devices"
                clip: true; spacing: 4
                model: root.panel === "players" ? root.host.availablePlayers : root.panel === "devices" ? Ryoku.Audio.outputs : []
                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width; height: 42; radius: 12
                    color: root.panel === "players" && modelData === root.player || root.panel === "devices" && modelData === Ryoku.Audio.sink ? root.strongTonal : root.tonal
                    Text { anchors.fill: parent; anchors.margins: 10; text: root.panel === "players" ? (parent.modelData.identity || parent.modelData.dbusName || "") : Ryoku.Audio.nodeLabel(parent.modelData); elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter; color: root.textColor; font.family: root.face; font.pixelSize: 13 }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { if(root.panel==="players")root.host.chosenPlayer=parent.modelData;else Ryoku.Audio.setOutput(parent.modelData);root.panel="" } }
                }
            }
        }
    }

    component IconButton: Rectangle {
        id: button
        property string glyph: ""
        property string hint: ""
        property bool checked: false
        property bool primary: false
        readonly property bool pressed: area.pressed
        signal activated()
        radius: height/2
        color: checked ? root.accent : area.containsMouse || primary ? root.strongTonal : root.tonal
        opacity: enabled ? 1 : 0.38
        Behavior on color { ColorAnimation { duration: 120 } }
        IconText { anchors.centerIn: parent; text: button.glyph; fill: button.checked || button.primary ? 1 : 0; font.pixelSize: button.primary ? 32 : 24; color: button.checked ? root.onAccent : root.textColor }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: button.activated() }
        Controls.ToolTip.visible: area.containsMouse
        Controls.ToolTip.text: hint
        Controls.ToolTip.delay: 450
        Accessible.role: Accessible.Button
        Accessible.name: hint
        Accessible.onPressAction: if (button.enabled) button.activated()
        activeFocusOnTab: enabled
        Keys.onSpacePressed: if (button.enabled) button.activated()
        Keys.onReturnPressed: if (button.enabled) button.activated()
    }
    component TransportButton: IconButton {
        property real weight: 1
        Layout.fillWidth: true
        Layout.preferredWidth: 48 * weight * (pressed ? 0.92 : 1)
        Layout.minimumWidth: 32
        Layout.preferredHeight: root.transportSize
        radius: pressed ? 12 : 22
    }
    component OptionButton: IconButton {
        width: optionGroup.segmentWidth; height: optionGroup.height
        topLeftRadius: optionGroup.leadingRadius(this); bottomLeftRadius: topLeftRadius
        topRightRadius: optionGroup.trailingRadius(this); bottomRightRadius: topRightRadius
        Behavior on topLeftRadius { NumberAnimation { duration: 150 } }
        Behavior on topRightRadius { NumberAnimation { duration: 150 } }
    }
}
