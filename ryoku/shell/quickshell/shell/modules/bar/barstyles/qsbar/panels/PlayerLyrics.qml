pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import shell.services as Ryoku

// Independent lyric viewport: manual browsing never seeks or changes playback.
Item {
    id: root
    required property color ink
    required property color dim
    required property color accent
    required property string face
    property bool following: true
    readonly property bool synced: Ryoku.Music.synced
    readonly property bool plain: Ryoku.Music.unsynced
    readonly property var lines: synced ? Ryoku.Music.lines : plain ? Ryoku.Music.plain : []
    readonly property int currentIndex: Ryoku.Music.index
    readonly property string trackKey: Ryoku.Music.title + "|" + Ryoku.Music.artist + "|" + Ryoku.Music.album
    // RYOKU: stable lyric tracking v3. Normal consecutive lines glide;
    // seeking and rapid scrubbing snap directly to the requested verse.
    property int followedIndex: -1
    property double lastFollowAt: 0
    clip: true
    function clamp(y) {
        return Math.max(0, Math.min(Math.max(0, view.contentHeight-view.height), y))
    }
    function follow() {
        if (!following || !synced || view.dragging || rows.count < 1) return
        const wanted = Math.max(0, Math.min(currentIndex, rows.count-1))
        const row = rows.itemAt(wanted)
        if (!row) return
        const target = clamp(transcript.y + row.y + row.height/2 - view.height/2)
        const now = Date.now()
        const rapid = lastFollowAt > 0 && now - lastFollowAt < 180
        const seek = followedIndex < 0 || Math.abs(wanted-followedIndex) > 1
            || rapid || Math.abs(target-view.contentY) > view.height*0.72
        followedIndex = wanted
        lastFollowAt = now
        followMotion.stop()
        if (seek) {
            view.contentY = target
        } else if (Math.abs(target-view.contentY) > 0.5) {
            followMotion.from = view.contentY
            followMotion.to = target
            followMotion.restart()
        }
    }
    function resume() {
        view.cancelFlick()
        following = true
        followedIndex = -1
        lastFollowAt = 0
        follow()
    }
    function browse() {
        // Manual wheel/drag always wins over automatic lyric following.
        followMotion.stop()
        following = false
    }
    function scrollBy(amount) {
        view.cancelFlick()
        browse()
        view.contentY = clamp(view.contentY + amount)
    }
    onCurrentIndexChanged: Qt.callLater(root.follow)
    onTrackKeyChanged: Qt.callLater(() => {
        view.cancelFlick()
        followMotion.stop()
        following = true
        followedIndex = -1
        lastFollowAt = 0
        view.contentY = 0
        root.follow()
    })
    onSyncedChanged: Qt.callLater(root.follow)
    onHeightChanged: Qt.callLater(root.follow)
    Component.onCompleted: Qt.callLater(root.follow)
    NumberAnimation {
        id: followMotion
        target: view
        property: "contentY"
        duration: 230
        easing.type: Easing.OutCubic
    }
    Flickable {
        id: view
        anchors.fill: parent
        visible: root.synced || root.plain
        contentWidth: width
        contentHeight: transcript.y + transcript.height + (root.synced ? height/2 : 12)
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        acceptedButtons: Qt.LeftButton
        clip: true
        onMovementStarted: { followMotion.stop(); root.browse() }
        Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded; onPressedChanged: if (pressed) root.browse() }
        Column {
            id: transcript
            x: 10
            y: root.synced ? view.height/2 : 8
            width: Math.max(1, view.width-20)
            spacing: 12
            onHeightChanged: Qt.callLater(root.follow)
            Repeater {
                id: rows
                model: root.lines
                onCountChanged: Qt.callLater(root.follow)
                delegate: Text {
                    id: lyric
                    required property var modelData
                    required property int index
                    readonly property bool current: root.synced && index === root.currentIndex
                    width: transcript.width
                    text: root.synced ? (modelData.text || "♪") : String(modelData)
                    textFormat: Text.PlainText
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                    font.family: root.face
                    // A linha ativa não muda a geometria da coluna. Alterar o
                    // tamanho aqui fazia todas as linhas saltarem e se sobreporem.
                    font.pixelSize: 18
                    font.weight: current ? Font.DemiBold : Font.Medium
                    color: current ? root.accent : root.ink
                    opacity: current ? 1 : root.following && root.synced ? 0.53 : 0.87
                    Behavior on opacity { NumberAnimation { duration: 120 } }
                }
            }
        }
        // Accept the wheel here, before the containing player can scroll.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.NoButton
            scrollGestureEnabled: true
            onWheel: event => {
                const delta = event.pixelDelta.y !== 0 ? event.pixelDelta.y : event.angleDelta.y / 120 * 58
                if (delta !== 0) {
                    root.scrollBy(-delta)
                    event.accepted = true
                }
            }
        }
    }
    Text {
        anchors.centerIn: parent
        width: Math.max(1, parent.width-20)
        visible: !root.synced && !root.plain
        text: Ryoku.Music.searching ? "Procurando letras…" : "Letra indisponível para esta música."
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        color: root.dim
        font.family: root.face
        font.pixelSize: 15
    }
    Rectangle {
        width: Math.min(parent.width-12, resumeLabel.implicitWidth+26)
        height: 34
        radius: 17
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 5
        visible: root.synced && !root.following
        color: root.accent
        Text {
            id: resumeLabel
            anchors.centerIn: parent
            text: "Seguir reprodução"
            font.family: root.face
            font.pixelSize: 12
            font.weight: Font.DemiBold
            color: root.accent.hslLightness > 0.5 ? "#181818" : "#ffffff"
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.resume() }
    }
}
