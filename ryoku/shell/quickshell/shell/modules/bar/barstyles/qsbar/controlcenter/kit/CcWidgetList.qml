import QtQuick
import "Widgets.js" as Widgets
import "../../modules"
import Ryoku.Ui
import Ryoku.Ui.Singletons

// The widget sheet both the Widgets and the Community routes are built from: one
// titled card of rows, one per catalogue entry handed in through `entries`. A
// row carries the widget's glyph, its name and gloss, a PLUGIN tag when it is
// one, and an on/off switch; selecting it expands to its density (icon only), its
// per-widget colour, its own settings from the catalogue rendered by type
// through the root barWidget seam, and, for a community plugin, its author line
// and its EXPORT / SHARE / REMOVE actions. The colour popover and the plugin
// CLI runs live at route level, so the sheet only asks for them (signals).
SettingCard {
    id: list
    property var root: null
    property var tk: null
    property var entries: []
    property string selId: ""      // the expanded widget row
    property string colorGid: ""   // the widget whose colour popover the route has open
    signal colorRequested(string gid, string label)
    // the route runs these through the plugin CLI and shows the result.
    signal exportRequested(string id)
    signal shareRequested(string id)
    signal removeRequested(string id)

    // Per-widget colour is gated on widgetHasFill so the sheet stays error-free if
    // the live Theme (or the offscreen probe) does not expose the helpers.
    readonly property bool colorSupported: !!(list.root && list.root.widgetHasFill)

    // Every setting value goes through the root barWidget seam. Reads are reactive
    // because barWidgetGet reads a live Theme property (or pluginSettings) during
    // evaluation, so a control reflects a change without a manual refresh.
    function getW(id, key) {
        return (list.root && list.root.barWidgetGet) ? list.root.barWidgetGet(id, key) : undefined
    }
    function setW(id, key, val) {
        if (list.root && list.root.barWidgetSet) list.root.barWidgetSet(id, key, val)
    }
    function showW(id, on) {
        if (list.root && list.root.barLayoutShow) list.root.barLayoutShow(id, on)
    }
    // density (icon-only) is keyed by gid, not id.
    function isIcon(gid) { return !!(list.root && list.root.iconOnly && list.root.iconOnly(gid)) }
    function toggleDensity(gid) { if (list.root && list.root.toggleIconOnly) list.root.toggleIconOnly(gid) }
    // one catalogue setting, rendered by type; options may be plain strings
    // (built-in) or {value,label} objects (a plugin manifest).
    component WSetting: Column {
        id: ws
        property string wid: ""
        property var setting: null
        readonly property string skey: ws.setting ? String(ws.setting.key) : ""
        readonly property string stype: ws.setting ? String(ws.setting.type) : ""
        readonly property var opts: ws.optionValues(ws.setting)
        readonly property var optLabels: ws.optionLabelMap(ws.setting)
        readonly property bool allStrings: ws.optionsAllStrings(ws.setting)

        width: parent ? parent.width : 0
        spacing: list.tk ? list.tk.gap / 2 : 6

        function optionValues(s) {
            var o = (s && s.options) ? s.options : []
            var out = []
            for (var i = 0; i < o.length; i++)
                out.push((o[i] && typeof o[i] === "object") ? String(o[i].value) : String(o[i]))
            return out
        }
        function optionLabelMap(s) {
            var o = (s && s.options) ? s.options : []
            var m = ({})
            for (var i = 0; i < o.length; i++)
                if (o[i] && typeof o[i] === "object") m[String(o[i].value)] = String(o[i].label)
            return m
        }
        function optionsAllStrings(s) {
            var o = (s && s.options) ? s.options : []
            for (var i = 0; i < o.length; i++)
                if (o[i] && typeof o[i] === "object") return false
            return true
        }

        UiText {
            text: ws.wid === "atalhos-web-qs" && ws.skey === "links" ? "Links dos sites" : I18n.tr(ws.setting ? ws.setting.label : "")
            color: Tokens.inkMuted
            font.family: Tokens.mono
            font.pixelSize: Tokens.fTiny
            font.letterSpacing: Tokens.trackLabel
        }

        Component {
            id: segK
            Seg {
                options: ws.opts
                current: { var v = list.getW(ws.wid, ws.skey); return v === undefined ? "" : String(v) }
                onChose: (k) => list.setW(ws.wid, ws.skey, k)
            }
        }
        Component {
            id: chipsK
            Chips {
                width: ws.width
                options: ws.opts
                labels: ws.optLabels
                current: { var v = list.getW(ws.wid, ws.skey); return v === undefined ? "" : String(v) }
                onChose: (k) => list.setW(ws.wid, ws.skey, k)
            }
        }
        Component {
            id: swK
            Sw {
                on: list.getW(ws.wid, ws.skey) === true
                onToggled: (v) => list.setW(ws.wid, ws.skey, v)
            }
        }
        Component {
            id: multiK
            Multi {
                width: ws.width
                options: ws.opts
                chosen: { var v = list.getW(ws.wid, ws.skey); return Array.isArray(v) ? v : [] }
                onToggled: (k) => {
                    var cur = list.getW(ws.wid, ws.skey)
                    var arr = Array.isArray(cur) ? cur.slice() : []
                    var i = arr.indexOf(k)
                    if (i >= 0) arr.splice(i, 1); else arr.push(k)
                    list.setW(ws.wid, ws.skey, arr)
                }
            }
        }
        Component {
            id: stepK
            // the number sits beside its stepper: a Step alone shows no readout,
            // and a plugin's int setting has no SettingRow value slot to use.
            Row {
                spacing: list.tk ? list.tk.gap : 12
                UiText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: String(stepCtl.value)
                    color: Tokens.ink
                    font.family: Tokens.ui
                    font.pixelSize: Tokens.fBody
                    font.weight: Font.Light
                }
                Step {
                    id: stepCtl
                    anchors.verticalCenter: parent.verticalCenter
                    from: (ws.setting && ws.setting.min !== undefined) ? ws.setting.min : 0
                    to: (ws.setting && ws.setting.max !== undefined) ? ws.setting.max : 100
                    stepBy: ws.wid === "cava" && (ws.skey === "cavaWidth" || ws.skey === "cavaBars") ? 1 : ((to - from) > 60 ? 4 : 1)
                    value: { var v = Number(list.getW(ws.wid, ws.skey)); return isNaN(v) ? from : v }
                    onModified: (v) => list.setW(ws.wid, ws.skey, v)
                }
            }
        }
        // RYOKU_WEB_LINK_EDITOR_V3 -- only atalhos-web-qs / links uses this editor.
        Component {
            id: webLinksK
            Column {
                id: webEditor
                width: ws.width
                spacing: 8

                readonly property string stored: {
                    var value = list.getW(ws.wid, ws.skey)
                    return typeof value === "string" ? value : ""
                }
                property var sites: []
                ListModel { id: siteModel }
                // Reorder existing delegates, instead of recreating the page
                // and the rows every time the saved URL sequence changes.
                function syncSites() {
                    var next = parseLinks(stored)
                    if (JSON.stringify(next) === JSON.stringify(sites)) return
                    for (var i = siteModel.count - 1; i >= 0; --i) {
                        if (next.indexOf(siteModel.get(i).siteUrl) < 0) siteModel.remove(i)
                    }
                    for (var at = 0; at < next.length; ++at) {
                        var found = -1
                        for (var j = at; j < siteModel.count; ++j) {
                            if (siteModel.get(j).siteUrl === next[at]) { found = j; break }
                        }
                        if (found < 0) siteModel.insert(at, {siteUrl: next[at]})
                        else if (found !== at) siteModel.move(found, at, 1)
                    }
                    sites = next
                    rowsRevision++
                }
                property bool editorReady: false
                Component.onCompleted: { editorReady = true; syncSites() }
                property bool waiting: false
                property string expected: ""
                property bool clearAfterSave: false
                property string notice: ""
                property int dragFrom: -1
                property int dragTo: -1
                property bool dragging: false
                property real dragY: 0
                property real grabOffset: 0
                property int rowsRevision: 0
                readonly property real rowGap: 5
                readonly property bool busy: waiting || dragFrom >= 0
                readonly property var previewOrder: {
                    var order = []
                    for (var i = 0; i < sites.length; ++i) order.push(i)
                    if (dragFrom >= 0 && dragTo >= 0
                            && dragFrom < order.length && dragTo < order.length) {
                        order.splice(dragFrom, 1)
                        order.splice(dragTo, 0, dragFrom)
                    }
                    return order
                }
                property var scrollView: null
                property real pointerY: 0

                function normalizedUrl(raw) {
                    var value = String(raw || "").trim()
                    if (!value || /[\s\\<>"'\u0000-\u001f\u007f]/.test(value)) return ""
                    if (!/^https?:\/\//i.test(value)) {
                        if (!/^(?:localhost(?=[:/?#]|$)|(?:[A-Za-z0-9-]+\.)+[A-Za-z0-9-]+(?=[:/?#]|$))/i.test(value)) return ""
                        value = "https://" + value
                    }
                    var match = /^https?:\/\/([^/?#]+)(?:[/?#].*)?$/i.exec(value)
                    if (!match || !/^(?:[A-Za-z0-9](?:[A-Za-z0-9.-]*[A-Za-z0-9])?|\[[0-9a-fA-F:]+\])(?::[0-9]{1,5})?$/.test(match[1])) return ""
                    var port = /:(\d{1,5})$/.exec(match[1])
                    if (port && (Number(port[1]) < 1 || Number(port[1]) > 65535)) return ""
                    return value
                }

                function parseLinks(value) {
                    var list = []
                    var tokens = String(value || "").trim().split(/\s+/)
                    for (var i = 0; i < tokens.length; i++) {
                        var raw = tokens[i]
                        // Existing V1 prefixes are accepted; every configured link is pinned now.
                        var url = normalizedUrl(raw.charAt(0) === "+" ? raw.slice(1) : raw)
                        if (url && list.indexOf(url) < 0) list.push(url)
                    }
                    return list
                }

                // Save through the exact same setting API as the original field.
                // A previous "+" pin prefix is accepted; all sites are fixed in v2.
                function persist(next, clearDraft) {
                    if (waiting) return
                    var value = next.join(" ")
                    if (value === stored) return
                    expected = value
                    clearAfterSave = clearDraft
                    notice = ""
                    waiting = true
                    saveTimeout.restart()
                    list.setW(ws.wid, ws.skey, value)
                }

                onStoredChanged: {
                    if (!editorReady) return
                    if (waiting && stored === expected) {
                        saveTimeout.stop()
                        if (clearAfterSave) urlInput.text = ""
                        clearAfterSave = false
                        waiting = false
                        notice = ""
                        resetDrag()
                    } else if (dragFrom >= 0) {
                        resetDrag()
                    }
                    syncSites()
                }

                Timer {
                    id: saveTimeout
                    interval: 6000
                    repeat: false
                    onTriggered: {
                        webEditor.waiting = false
                        webEditor.clearAfterSave = false
                        webEditor.resetDrag()
                        webEditor.notice = "Não foi possível confirmar a alteração. Tente novamente."
                    }
                }

                function addSite() {
                    if (busy) return
                    var url = normalizedUrl(urlInput.text)
                    if (!url) {
                        notice = "Digite um único endereço de site válido."
                        urlInput.forceActiveFocus()
                        return
                    }
                    if (sites.indexOf(url) >= 0) {
                        notice = "Este site já está na lista."
                        return
                    }
                    var next = sites.slice()
                    next.push(url)
                    persist(next, true)
                }

                function removeSite(index) {
                    if (busy || index < 0 || index >= sites.length) return
                    var next = sites.slice()
                    next.splice(index, 1)
                    persist(next, false)
                }

                function moveSite(from, to) {
                    if (waiting || from === to || from < 0 || to < 0
                            || from >= sites.length || to >= sites.length) return
                    var next = sites.slice()
                    var site = next.splice(from, 1)[0]
                    next.splice(to, 0, site)
                    persist(next, false)
                }

                // Keep the saved model stable during the drag. The moving card
                // follows the actual pointer; its neighbors animate to the preview
                // order. Persist once, after the drop animation finishes.
                function rowHeight(i) {
                    void(rowsRevision)
                    var item = siteRepeater.itemAt(i)
                    return item ? item.height : 36
                }

                function rowsHeight() {
                    void(rowsRevision)
                    var n = siteRepeater.count
                    var height = 0
                    for (var i = 0; i < n; ++i) height += rowHeight(i)
                    return height + Math.max(0, n - 1) * rowGap
                }

                function previewY(index) {
                    var y = 0
                    for (var i = 0; i < previewOrder.length; ++i) {
                        var at = previewOrder[i]
                        if (at === index) return y
                        y += rowHeight(at) + rowGap
                    }
                    return y
                }

                function updateTarget(y) {
                    if (!dragging || dragFrom < 0) return
                    var maxY = Math.max(0, siteRows.height - rowHeight(dragFrom))
                    dragY = Math.max(0, Math.min(maxY, y - grabOffset))
                    if (siteRepeater.count <= 1 || dragY <= 0) {
                        dragTo = 0
                        return
                    }
                    if (dragY >= maxY) {
                        dragTo = siteRepeater.count - 1
                        return
                    }
                    // Compare the moving center to fixed, pre-drag row centers,
                    // not the animated positions (which would cause oscillation).
                    var center = dragY + rowHeight(dragFrom) / 2
                    var best = Infinity
                    var target = dragTo
                    var top = 0
                    for (var i = 0; i < siteRepeater.count; ++i) {
                        var h = rowHeight(i)
                        var d = Math.abs(center - (top + h / 2))
                        if (d < best) { best = d; target = i }
                        top += h + rowGap
                    }
                    dragTo = target
                }

                function beginDrag(index, area, x, y) {
                    if (busy || index < 0 || index >= sites.length) return
                    var row = siteRepeater.itemAt(index)
                    if (!row) return
                    var point = area.mapToItem(siteRows, x, y)
                    grabOffset = point.y - row.y
                    dragY = row.y
                    dragFrom = index
                    dragTo = index
                    dragging = true
                    scrollView = null
                    var ancestor = webEditor.parent
                    while (ancestor) {
                        if (ancestor.contentY !== undefined && ancestor.contentHeight !== undefined
                                && ancestor.flickableDirection !== undefined) {
                            scrollView = ancestor
                            break
                        }
                        ancestor = ancestor.parent
                    }
                    if (scrollView) pointerY = area.mapToItem(scrollView, x, y).y
                }

                function trackDrag(area, x, y) {
                    if (!dragging) return
                    var point = area.mapToItem(siteRows, x, y)
                    updateTarget(point.y)
                    if (scrollView) pointerY = area.mapToItem(scrollView, x, y).y
                }

                function resetDrag() {
                    settleTimer.stop()
                    dragging = false
                    dragFrom = -1
                    dragTo = -1
                    scrollView = null
                }

                function cancelDrag() {
                    if (!dragging) return
                    dragTo = dragFrom
                    finishDrag()
                }

                function finishDrag() {
                    if (!dragging) return
                    dragging = false
                    scrollView = null
                    settleTimer.restart()
                }

                Timer {
                    id: settleTimer
                    interval: 190
                    repeat: false
                    onTriggered: {
                        var from = webEditor.dragFrom
                        var to = webEditor.dragTo
                        if (from < 0 || from === to) {
                            webEditor.resetDrag()
                            return
                        }
                        webEditor.moveSite(from, to)
                        if (!webEditor.waiting) webEditor.resetDrag()
                    }
                }

                Timer {
                    interval: 30
                    repeat: true
                    running: webEditor.dragging && webEditor.scrollView !== null
                    onTriggered: {
                        var f = webEditor.scrollView
                        if (!f) return
                        var edge = Math.min(48, f.height / 4)
                        var d = webEditor.pointerY < edge ? -10
                            : (webEditor.pointerY > f.height - edge ? 10 : 0)
                        if (d === 0) return
                        var low = f.originY
                        var high = low + Math.max(0, f.contentHeight - f.height)
                        f.contentY = Math.max(low, Math.min(high, f.contentY + d))
                        webEditor.updateTarget(f.mapToItem(siteRows, 0, webEditor.pointerY).y)
                    }
                }

                Row {
                    width: parent.width
                    spacing: 8
                    Rectangle {
                        width: Math.max(0, parent.width - addButton.width - parent.spacing)
                        height: Math.max(Tokens.ctlH, addButton.height)
                        radius: Tokens.radius
                        color: Tokens.tint5
                        border.width: 1
                        border.color: urlInput.activeFocus ? Tokens.ink : Tokens.line
                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: Text.AlignVCenter
                            text: "https://exemplo.com"
                            visible: urlInput.text.length === 0
                            elide: Text.ElideRight
                            color: Tokens.inkFaint
                            font.family: Tokens.ui
                            font.pixelSize: Tokens.fSmall
                        }
                        TextInput {
                            id: urlInput
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            enabled: !webEditor.busy
                            clip: true
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: Tokens.ui
                            font.pixelSize: Tokens.fSmall
                            color: Tokens.ink
                            selectionColor: Tokens.inkDim
                            selectedTextColor: Tokens.paperLift
                            selectByMouse: true
                            inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoPredictiveText
                            Keys.onReturnPressed: webEditor.addSite()
                            Keys.onEnterPressed: webEditor.addSite()
                            onTextChanged: if (!webEditor.waiting) webEditor.notice = ""
                        }
                    }
                    Btn {
                        id: addButton
                        text: "ADICIONAR"
                        primary: true
                        enabled: !webEditor.busy && urlInput.text.trim() !== ""
                        onAct: webEditor.addSite()
                    }
                }

                UiText {
                    width: parent.width
                    text: webEditor.waiting ? "Salvando..." :
                        webEditor.dragging ? "Solte para mudar a posição." :
                        (webEditor.notice !== "" ? webEditor.notice :
                        (webEditor.sites.length ? "Arraste os sites para mudar a ordem na barra." :
                        "Nenhum site adicionado."))
                    color: webEditor.notice !== "" ? Tokens.ink : Tokens.inkMuted
                    font.family: Tokens.ui
                    font.pixelSize: Tokens.fSmall
                    wrapMode: Text.WordWrap
                }

                Item {
                    id: siteRows
                    width: parent.width
                    height: webEditor.rowsHeight()

                    // The gap marks the drop position even when the floating row
                    // is between slots or being scrolled at the edge of the page.
                    Rectangle {
                        width: siteRows.width
                        y: webEditor.previewY(webEditor.dragFrom)
                        height: webEditor.dragFrom >= 0 ? webEditor.rowHeight(webEditor.dragFrom) : 0
                        radius: Tokens.radius
                        visible: webEditor.dragging
                        color: Tokens.tint5
                        border.color: Tokens.inkDim
                        border.width: 1
                        opacity: 0.5
                        Behavior on y { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    }

                    Repeater {
                        id: siteRepeater
                        model: siteModel
                        onItemAdded: webEditor.rowsRevision++
                        onItemRemoved: webEditor.rowsRevision++
                        delegate: Rectangle {
                            id: siteRow
                            required property string siteUrl
                            required property int index
                            width: siteRows.width
                            height: Math.max(36, siteTitle.implicitHeight + 14, deleteButton.height + 10)
                            radius: Tokens.radius
                            readonly property bool pickedUp: webEditor.dragging && webEditor.dragFrom === index
                            y: pickedUp ? webEditor.dragY : webEditor.previewY(index)
                            z: webEditor.dragFrom === index ? 10 : 1
                            color: pickedUp ? Qt.rgba(Tokens.paperLift.r, Tokens.paperLift.g, Tokens.paperLift.b, 1) : (dragArea.containsMouse ? Tokens.tint5 : "transparent")
                            border.width: pickedUp ? 2 : 1
                            border.color: pickedUp ? Tokens.ink : Tokens.line
                            Behavior on y {
                                enabled: webEditor.dragFrom >= 0 && !siteRow.pickedUp
                                NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                            }
                            Behavior on color { ColorAnimation { duration: 100 } }
                            Behavior on border.color { ColorAnimation { duration: 100 } }

                            IconText {
                                id: grip
                                anchors.left: parent.left
                                anchors.leftMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: "drag_indicator"
                                color: Tokens.inkDim
                                font.pixelSize: Tokens.fRow
                            }
                            UiText {
                                id: siteTitle
                                anchors.left: grip.right
                                anchors.leftMargin: 8
                                anchors.right: deleteButton.left
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: siteRow.siteUrl
                                textFormat: Text.PlainText
                                wrapMode: Text.WrapAnywhere
                                color: Tokens.ink
                                font.family: Tokens.ui
                                font.pixelSize: Tokens.fSmall
                            }
                            Btn {
                                id: deleteButton
                                anchors.right: parent.right
                                anchors.rightMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                text: "REMOVER"
                                enabled: !webEditor.busy
                                onAct: webEditor.removeSite(siteRow.index)
                            }
                            MouseArea {
                                id: dragArea
                                anchors.left: parent.left
                                anchors.right: deleteButton.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                enabled: !webEditor.waiting
                                hoverEnabled: true
                                preventStealing: true
                                acceptedButtons: Qt.LeftButton
                                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                onPressed: (mouse) => webEditor.beginDrag(siteRow.index, dragArea, mouse.x, mouse.y)
                                onPositionChanged: (mouse) => {
                                    if (pressed && siteRow.pickedUp) webEditor.trackDrag(dragArea, mouse.x, mouse.y)
                                }
                                onReleased: (mouse) => {
                                    if (!siteRow.pickedUp) return
                                    webEditor.trackDrag(dragArea, mouse.x, mouse.y)
                                    webEditor.finishDrag()
                                }
                                onCanceled: if (siteRow.pickedUp) webEditor.cancelDrag()
                            }
                        }
                    }
                }
            }
        }

        Component {
            id: fieldK
            Field {
                width: Math.min(ws.width, 260)
                tabular: true
                text: { var v = list.getW(ws.wid, ws.skey); return v === undefined ? "" : String(v) }
                onCommitted: (v) => list.setW(ws.wid, ws.skey, v)
            }
        }

        // Only the controls that lay out across the column take its width; a
        // switch, a segment bar or a stepper keep their natural size (a Loader
        // with a width forces the loaded item to it, which stretched a switch
        // across the whole row).
        Loader {
            readonly property bool wide: ws.stype === "multi" || ws.stype === "text"
                || (ws.stype === "choice" && !(ws.allStrings && ws.opts.length <= 4))
            width: wide ? ws.width : (item ? item.implicitWidth : 0)
            sourceComponent: {
                switch (ws.stype) {
                case "toggle": return swK
                case "multi":  return multiK
                case "int":    return stepK
                case "text": return ws.wid === "atalhos-web-qs" && ws.skey === "links" ? webLinksK : fieldK
                case "choice": return (ws.allStrings && ws.opts.length <= 4) ? segK : chipsK
                default:       return null
                }
            }
        }
    }

    Repeater {
        id: rep
        model: list.entries

        delegate: Column {
            id: wr
            required property var modelData
            required property int index
            readonly property string wid: wr.modelData.id
            readonly property string gid: wr.modelData.gid || ""
            readonly property bool isPlugin: wr.modelData.kind === "plugin"
            readonly property bool expanded: list.selId === wr.wid
            readonly property var settings: wr.modelData.settings || []
            readonly property string glyph: Widgets.glyphFor(wr.wid)
            width: parent ? parent.width : 0

            // ── the row header ──
            Rectangle {
                width: parent.width
                height: list.tk ? list.tk.rowH : 40
                color: (headMa.containsMouse || wr.expanded) ? Tokens.tint5 : "transparent"
                Behavior on color { ColorAnimation { duration: Tokens.snap } }

                Rectangle {
                    visible: wr.index > 0
                    anchors { top: parent.top; left: parent.left; right: parent.right }
                    anchors.leftMargin: list.tk ? list.tk.pad : 24
                    anchors.rightMargin: list.tk ? list.tk.pad : 24
                    height: 1
                    color: Tokens.lineSoft
                }

                IconText {
                    id: rowGlyph
                    visible: wr.glyph !== ""
                    anchors.left: parent.left
                    anchors.leftMargin: list.tk ? list.tk.pad : 24
                    anchors.verticalCenter: parent.verticalCenter
                    text: wr.glyph
                    color: wr.modelData.shown ? Tokens.inkDim : Tokens.inkFaint
                    font.pixelSize: Tokens.fRow
                }
                UiText {
                    id: rowInitial
                    visible: wr.glyph === ""
                    anchors.left: parent.left
                    anchors.leftMargin: list.tk ? list.tk.pad : 24
                    anchors.verticalCenter: parent.verticalCenter
                    text: Widgets.initialFor(wr.modelData.label)
                    color: wr.modelData.shown ? Tokens.inkDim : Tokens.inkFaint
                    font.family: Tokens.mono
                    font.pixelSize: Tokens.fBody
                    font.weight: Font.DemiBold
                }
                Row {
                    anchors.left: (wr.glyph !== "" ? rowGlyph.right : rowInitial.right)
                    anchors.leftMargin: list.tk ? list.tk.gap : 12
                    anchors.right: tag.left
                    anchors.rightMargin: list.tk ? list.tk.gap : 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: list.tk ? list.tk.gap / 2 : 6
                    UiText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: I18n.tr(wr.modelData.label)
                        color: Tokens.ink
                        font.family: Tokens.ui
                        font.pixelSize: Tokens.fRow
                        font.weight: Font.Medium
                    }
                    UiText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: UiPreferences.text(wr.modelData.gloss || "", "")
                        color: Tokens.inkFaint
                        font.family: Tokens.jp
                        font.pixelSize: Tokens.fSmall
                    }
                }
                UiText {
                    id: tag
                    anchors.right: caret.left
                    anchors.rightMargin: list.tk ? list.tk.gap : 12
                    anchors.verticalCenter: parent.verticalCenter
                    visible: wr.isPlugin
                    text: I18n.tr("PLUGIN")
                    color: Tokens.inkFaint
                    font.family: Tokens.mono
                    font.pixelSize: Tokens.fTiny
                    font.letterSpacing: Tokens.trackLabel
                }
                UiText {
                    id: caret
                    anchors.right: sw.left
                    anchors.rightMargin: list.tk ? list.tk.gap : 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\u276f"
                    rotation: wr.expanded ? 90 : 0
                    color: Tokens.inkFaint
                    font.family: Tokens.mono
                    font.pixelSize: Tokens.fTiny
                    Behavior on rotation { NumberAnimation { duration: Tokens.snap; easing.type: Tokens.easeSnap } }
                }
                Sw {
                    id: sw
                    anchors.right: parent.right
                    anchors.rightMargin: list.tk ? list.tk.pad : 24
                    anchors.verticalCenter: parent.verticalCenter
                    enabled: Widgets.hideable(wr.wid)
                    on: wr.modelData.shown === true
                    onToggled: (v) => list.showW(wr.wid, v)
                }

                // expand on a click anywhere left of the switch.
                MouseArea {
                    id: headMa
                    anchors.left: parent.left
                    anchors.right: sw.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: list.selId = wr.expanded ? "" : wr.wid
                }
            }

            // ── the expansion ──
            Item {
                width: parent.width
                clip: true
                height: wr.expanded ? detail.implicitHeight + (list.tk ? list.tk.gap * 2 : 24) : 0
                Behavior on height { NumberAnimation { duration: Tokens.swap; easing.type: Tokens.ease } }

                Column {
                    id: detail
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.topMargin: list.tk ? list.tk.gap : 12
                    anchors.leftMargin: list.tk ? list.tk.pad : 24
                    anchors.rightMargin: list.tk ? list.tk.pad : 24
                    spacing: list.tk ? list.tk.gap : 12

                    // density (icon-only), for the widgets that have it.
                    Column {
                        width: parent.width
                        visible: Widgets.densitySupported(wr.wid) && wr.gid !== ""
                        spacing: list.tk ? list.tk.gap / 2 : 6
                        UiText {
                            text: I18n.tr("DENSITY")
                            color: Tokens.inkMuted
                            font.family: Tokens.mono
                            font.pixelSize: Tokens.fTiny
                            font.letterSpacing: Tokens.trackLabel
                        }
                        Seg {
                            options: ["Full", "Icon"]
                            current: list.isIcon(wr.gid) ? "Icon" : "Full"
                            onChose: (k) => { if ((k === "Icon") !== list.isIcon(wr.gid)) list.toggleDensity(wr.gid) }
                        }
                    }

                    // per-widget colour: opens the colour popover.
                    Column {
                        width: parent.width
                        visible: list.colorSupported && wr.gid !== ""
                        spacing: list.tk ? list.tk.gap / 2 : 6
                        UiText {
                            text: I18n.tr("COLOUR")
                            color: Tokens.inkMuted
                            font.family: Tokens.mono
                            font.pixelSize: Tokens.fTiny
                            font.letterSpacing: Tokens.trackLabel
                        }
                        Row {
                            spacing: list.tk ? list.tk.gap : 12
                            Rectangle {
                                id: swatch
                                readonly property bool assigned: list.colorSupported && list.root.widgetHasFill(wr.gid)
                                readonly property bool menuOpen: list.colorGid === wr.gid   // set by the route while its popover is open
                                width: Tokens.ctlH
                                height: Tokens.ctlH
                                radius: Tokens.radius
                                color: swatch.assigned ? list.root.widgetAssignedColor(wr.gid)
                                    : (swatchMa.containsMouse ? Tokens.tint5 : "transparent")
                                border.width: (swatch.menuOpen || swatch.assigned) ? 2 : 1
                                border.color: (swatch.menuOpen || swatch.assigned) ? Tokens.bone
                                    : (swatchMa.containsMouse ? Tokens.ink : Tokens.line)
                                Behavior on color { ColorAnimation { duration: Tokens.snap } }
                                Behavior on border.color { ColorAnimation { duration: Tokens.snap } }
                                IconText {
                                    anchors.centerIn: parent
                                    visible: !swatch.assigned
                                    text: "palette"
                                    color: swatchMa.containsMouse ? Tokens.inkMuted : Tokens.inkFaint
                                    font.pixelSize: Tokens.fSmall
                                }
                                MouseArea {
                                    id: swatchMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: list.colorRequested(wr.gid, wr.modelData.label)
                                }
                            }
                            UiText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: swatch.assigned ? I18n.tr("Tinted. Tap to change.") : I18n.tr("Give this widget its own accent.")
                                color: Tokens.inkFaint
                                font.family: Tokens.ui
                                font.pixelSize: Tokens.fSmall
                            }
                        }
                    }

                    // the widget's own catalogue settings.
                    Repeater {
                        model: wr.settings
                        delegate: WSetting {
                            required property var modelData
                            wid: wr.wid
                            setting: modelData
                        }
                    }

                    // a community plugin: who wrote it, and its three doors: out
                    // (REMOVE), to a folder (EXPORT), to the catalogue (SHARE).
                    Column {
                        visible: wr.isPlugin && !wr.modelData.official
                        width: parent.width
                        spacing: list.tk ? list.tk.gap / 2 : 6
                        UiText {
                            width: parent.width
                            text: (wr.modelData.author ? wr.modelData.author : I18n.tr("Unknown author"))
                                + (wr.modelData.version ? "  v" + wr.modelData.version : "")
                            color: Tokens.inkFaint
                            font.family: Tokens.mono
                            font.pixelSize: Tokens.fTiny
                            elide: Text.ElideRight
                        }
                        Flow {
                            width: parent.width
                            spacing: list.tk ? list.tk.gap / 2 : 6
                            Btn {
                                text: I18n.tr("EXPORT")
                                onAct: list.exportRequested(wr.wid)
                            }
                            Btn {
                                text: I18n.tr("SHARE TO RYOSTORE")
                                onAct: list.shareRequested(wr.wid)
                            }
                            Btn {
                                text: I18n.tr("REMOVE")
                                onAct: list.removeRequested(wr.wid)
                            }
                        }
                    }

                }
            }
        }
    }
}
