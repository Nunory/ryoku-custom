pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import QtQuick.Controls as QQC
import Ryoku.Blobs
import Ryoku.Ui.Singletons
import shell.services
import "cards" as Cards

Item {
    id: root

    required property real s
    required property var screen
    required property bool active
    property string page: "controls"
    property Item card: null
    signal requestClose()
    // RYOKU: controls block editor
    property bool editingLayout: false
    property var editorOrder: []
    property var editorSizes: ({})
    property var editorSpans: ({})
    readonly property var nativeEditorSections: root.splitLevelSections(SidebarState.visibleSections)
    function splitLevelSections(entries) {
        var result = []
        for (var i=0;i<entries.length;i++) {
            var e = entries[i]
            if (e.id === "powerProfile") continue // RYOKU: power in footer
            if (e.id !== "levels") { result.push(e); continue }
            if (SidebarState.elementVisible("volume")) result.push({id:"volumeLevel",visible:true})
            if (SidebarState.elementVisible("brightness")) result.push({id:"brightnessLevel",visible:true})
        }
        return result
    }
    readonly property var editorSections: {
        var rank = root.editorOrder.reduce((a,id) => a.concat(id === "levels" ? ["volumeLevel","brightnessLevel"] : [id]), [])
        var result = root.nativeEditorSections.slice()
        if (rank.length === 0) return result
        result.sort((a,b) => {
            var ai = rank.indexOf(a.id), bi = rank.indexOf(b.id)
            return (ai < 0 ? rank.length : ai) - (bi < 0 ? rank.length : bi)
        })
        return result
    }
    function editorSpan(id) {
        var n = Number(root.editorSpans[id])
        return id === "powerProfile" ? 1 : (isFinite(n) && n >= 2 ? Math.max(2,Math.min(4,Math.round(n))) : (id === "volumeLevel" || id === "brightnessLevel" ? 2 : 4)) // RYOKU: compact power tile
    }
    function editorWidth(id) {
        return Math.max(1,(overview.width + overview.spacing)*root.editorSpan(id)/4 - overview.spacing)
    }
    function editorScale(id) {
        var n = Number(root.editorSizes[id])
        return isFinite(n) && n > 0 ? Math.max(0.8, Math.min(1.15,n)) : 1
    }
    function editorName(id) {
        var names = ({vitals:"Monitoramento do sistema",connections:"Conexões",powerProfile:"Perfil de energia",media:"Reprodução",levels:"Volume e brilho",volumeLevel:"Volume",brightnessLevel:"Brilho",bottomControls:"Sessão e atalhos",customTray:"Bandeja",customNotifications:"Notificações"})
        return names[id] || id
    }
    function saveEditorLayout() {
        editorFile.setText(JSON.stringify({order:root.editorOrder,sizes:root.editorSizes,spans:root.editorSpans}))
    }
    function resetEditorLayout() {
        root.editorOrder = []
        root.editorSizes = ({})
        root.editorSpans = ({})
        root.saveEditorLayout()
    }
    function resizeSection(id, delta) {
        var next = Object.assign({},root.editorSpans)
        next[id] = Math.max(2,Math.min(4,root.editorSpan(id)+(delta>0?1:-1)))
        root.editorSpans = next
        root.saveEditorLayout()
    }
    function moveSection(from,to) {
        var ids = root.editorSections.map(e => e.id)
        if (from < 0 || to < 0 || from >= ids.length || to >= ids.length || from === to) return
        ids.splice(to,0,ids.splice(from,1)[0])
        root.editorOrder = ids
        root.saveEditorLayout()
    }
    function dropSection(from,x,y) {
        var to = from, best = Infinity
        for (var i=0;i<sectionRepeater.count;i++) {
            var row = sectionRepeater.itemAt(i)
            if (!row) continue
            var dx = x-(row.x+row.width/2), dy = y-(row.y+row.height/2)
            var dist = dx*dx + dy*dy
            if (dist < best) { best = dist; to = i }
        }
        root.moveSection(from,to)
    }
    FileView {
        id: editorFile
        path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/ryoku/controls-editor.json"
        blockLoading: true
        atomicWrites: true
        printErrors: false
        onLoaded: {
            try {
                var o = JSON.parse(text())
                root.editorOrder = Array.isArray(o.order) ? o.order : []
                root.editorSizes = o.sizes && typeof o.sizes === "object" ? o.sizes : ({})
                root.editorSpans = o.spans && typeof o.spans === "object" ? o.spans : ({})
            } catch(e) {}
        }
    }
    onActiveChanged: if (!active) editingLayout = false

    readonly property string currentPage: ["wifi", "bluetooth"].indexOf(page) >= 0 ? page : "controls"
    readonly property bool overviewActive: active && currentPage === "controls"
    readonly property bool motionAllowed: !Tokens.reduceMotion && !Motion.reduce

    implicitHeight: currentPage === "controls" ? overview.implicitHeight : Tokens.cellH * 4 * s

    function showPage(value): void {
        SidebarState.selectTab(root.screen, value);
    }

    function session(action): void {
        root.requestClose();
        SessionActions.run(action);
    }

    Flickable {
        id: overviewScroll
        anchors.fill: parent
        visible: root.currentPage === "controls"
        clip: true
        contentWidth: width
        contentHeight: overview.implicitHeight + (overview.implicitHeight > height ? Tokens.s2 * root.s : 0)
        boundsBehavior: Flickable.StopAtBounds
        acceptedButtons: Qt.LeftButton

        Flow {
            id: overview
            width: overviewScroll.width
            spacing: Tokens.s3 * root.s

            Repeater {
                id: sectionRepeater
                model: root.editorSections

                delegate: Item {
                    id: sectionCell
                    required property var modelData
                    required property int index
                    // RYOKU: expanded split level uses full row
                width: ((modelData.id === "volumeLevel" || modelData.id === "brightnessLevel")
                    && sectionLoader.item
                    && sectionLoader.item.implicitHeight > 105 * root.s)
                    ? overview.width
                    : root.editorWidth(modelData.id)
                    height: sectionLoader.height * sectionLoader.scale + (root.editingLayout ? editorStrip.height + 4 * root.s : 0)
                    z: dragHandle.pressed ? 100 : 0
                    transform: Translate { x: dragHandle.pressed ? dragHandle.deltaX : 0; y: dragHandle.pressed ? dragHandle.delta : 0 }
                    Rectangle {
                        anchors.fill: parent
                        visible: root.editingLayout
                        color: "transparent"
                        border.width: 1
                        border.color: dragHandle.pressed ? Tokens.sun : Tokens.lineStrong
                        radius: Tokens.radius
                        z: 2
                    }
                    Row {
                        id: editorStrip
                        visible: root.editingLayout
                        width: parent.width
                        height: 36 * root.s
                        spacing: 4 * root.s
                        Item {
                            width: Math.max(0,parent.width - (sectionCell.modelData.id === "powerProfile" ? 0 : smaller.width + larger.width + 2 * parent.spacing))
                            height: parent.height
                            Text {
                                anchors.fill: parent
                                anchors.leftMargin: 10 * root.s
                                verticalAlignment: Text.AlignVCenter
                                text: "↕  " + root.editorName(sectionCell.modelData.id) + "  ·  " + root.editorSpan(sectionCell.modelData.id)*25 + "%"
                                color: Tokens.ink
                                font.family: Tokens.ui
                                font.pixelSize: Tokens.fSmall * root.s
                                elide: Text.ElideRight
                            }
                            MouseArea {
                                id: dragHandle
                                anchors.fill: parent
                                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                preventStealing: true
                                property real startY: 0
                                property real startX: 0
                                property real deltaX: 0
                                property real delta: 0
                                onPressed: m => { var p = mapToItem(overviewScroll,m.x,m.y); startY = p.y; startX = p.x; delta = 0; deltaX = 0 }
                                onPositionChanged: m => {
                                    if (pressed) { var p = mapToItem(overviewScroll,m.x,m.y); delta = p.y-startY; deltaX = p.x-startX }
                                }
                                onReleased: m => {
                                    var x = sectionCell.x + sectionCell.width/2 + deltaX
                                    var y = sectionCell.y + sectionCell.height/2 + delta
                                    delta = 0; deltaX = 0
                                    root.dropSection(sectionCell.index,x,y)
                                }
                                onCanceled: { delta = 0; deltaX = 0 }
                            }
                        }

                        CornerButton { id: smaller; visible: sectionCell.modelData.id !== "powerProfile"; s: root.s; glyph: "remove"; Accessible.name: "Diminuir bloco"; onClicked: root.resizeSection(sectionCell.modelData.id,-0.05) }
                        CornerButton { id: larger; visible: sectionCell.modelData.id !== "powerProfile"; s: root.s; glyph: "add"; Accessible.name: "Aumentar bloco"; onClicked: root.resizeSection(sectionCell.modelData.id,0.05) }
                    }
                    Loader {
                    id: sectionLoader
                    readonly property var modelData: sectionCell.modelData
                    readonly property real sectionScale: root.s
                    y: root.editingLayout ? editorStrip.height + 4 * root.s : 0
                    width: modelData.id === "volumeLevel" || modelData.id === "brightnessLevel" || modelData.id === "powerProfile" ? sectionCell.width : overview.width
                    scale: sectionCell.width / Math.max(1,width)
                    transformOrigin: Item.TopLeft
                    active: root.currentPage === "controls"
                    enabled: !root.editingLayout
                    onLoaded: {
                        if (item && "s" in item) item.s = Qt.binding(() => sectionLoader.sectionScale)
                        if (item && (modelData.id === "volumeLevel" || modelData.id === "brightnessLevel" || modelData.id === "powerProfile"))
                            item.width = Qt.binding(() => sectionLoader.width)
                    }
                    sourceComponent: modelData.id === "vitals" ? vitalsSection
                        : modelData.id === "connections" ? connectionsSection
                        : modelData.id === "powerProfile" ? profileSection
                        : modelData.id === "media" ? mediaSection
                        : modelData.id === "volumeLevel" ? volumeLevelSection
                        : modelData.id === "brightnessLevel" ? brightnessLevelSection
                        : modelData.id === "levels" ? levelsSection
                        : bottomSection
                    height: item ? item.implicitHeight : 0
                    opacity: active ? 1 : 0
                    transform: Translate { y: sectionLoader.active ? 0 : Tokens.s2 * root.s }

                    Behavior on opacity {
                        enabled: root.motionAllowed
                        NumberAnimation {
                            duration: SidebarState.motionDuration(Tokens.swap)
                            easing.type: Tokens.ease
                        }
                    }
                    }
                }
            }
        }
    }

    Component {
        id: vitalsSection
        ControlsHero {
            width: overview.width
            height: implicitHeight
            s: root.s
            active: root.overviewActive
        }
    }

    Component {
        id: connectionsSection
        ControlsConnections {
            width: overview.width
            height: implicitHeight
            s: root.s
            screen: root.screen
            active: root.overviewActive
            onOpenPage: page => root.showPage(page)
        }
    }

    Component {
        id: profileSection
        PowerProfileControl {
            width: overview.width
            height: implicitHeight
            s: root.s
            active: root.overviewActive
        }
    }

    Component {
        id: mediaSection
        ControlsMedia {
            width: overview.width
            height: implicitHeight
            s: root.s
            active: root.overviewActive
        }
    }

    Component {
        id: volumeLevelSection
        ControlsLevels {
            levelMode: "volume"
            height: implicitHeight
            s: root.s
            screen: root.screen
            active: root.overviewActive
        }
    }
    Component {
        id: brightnessLevelSection
        ControlsLevels {
            levelMode: "brightness"
            height: implicitHeight
            s: root.s
            screen: root.screen
            active: root.overviewActive
        }
    }

    Component {
        id: levelsSection
        ControlsLevels {
            width: overview.width
            height: implicitHeight
            s: root.s
            screen: root.screen
            active: root.overviewActive
        }
    }

    Component {
        id: bottomSection
        ControlsBar {
            width: overview.width
            height: implicitHeight
            s: root.s
            screen: root.screen
            card: root.card
            active: root.overviewActive
            onSession: action => root.session(action)
            onOpenExtensions: root.showPage("plugins")
            onRequestClose: root.requestClose()
        }
    }

    QQC.ScrollView {
        id: detailScroll
        anchors.fill: parent
        visible: root.currentPage !== "controls"
        clip: true
        contentWidth: availableWidth
        QQC.ScrollBar.horizontal.policy: QQC.ScrollBar.AlwaysOff

        Loader {
            width: detailScroll.availableWidth
            active: root.currentPage !== "controls"
            sourceComponent: root.currentPage === "wifi" ? wifiPage : bluetoothPage
        }
    }

    Component {
        id: wifiPage
        Cards.SystemWifiPage {
            s: root.s
            card: root.card
            active: root.active && root.currentPage === "wifi"
            onBackRequested: root.showPage("controls")
        }
    }
    Component {
        id: bluetoothPage
        Cards.SystemBluetoothPage {
            s: root.s
            active: root.active && root.currentPage === "bluetooth"
            onBackRequested: root.showPage("controls")
        }
    }
}
