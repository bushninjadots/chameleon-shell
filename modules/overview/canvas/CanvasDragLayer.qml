pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// CanvasDragLayer — floating drag proxy card & the drop choices (side by side, top and bottom, floating) by the targeted card.
Item {
    id: layer

    required property Item host
    readonly property var overRect: host.dropWs > 0 ? host.cardScreenRect(host.dropWs) : null
    readonly property var modeNames: ({ split: qsTr("Side by side"), stack: qsTr("Top and bottom"), float: qsTr("Floating") })
    TextMetrics { id: widest; font.family: Theme.font; font.pixelSize: Theme.sizeRead; font.weight: Font.DemiBold; text: layer.modeNames.stack }
    readonly property real chipW: Math.max(104, Math.ceil(widest.width) + 12)
    readonly property bool chipsVisible: Boolean(host.drag && overRect)
    property var lastRect: null                 // the chips fade out where they were, not at 0,0
    property var spot: ({ x: 0, y: 0, beside: false })
    // Where the choices have to cover the card itself (the short bar panel), crossing them on the way in is no pick:
    // they count once the pointer has rested, and then not the one it rests on until it has left it.
    property bool settled: true
    property string covered: ""
    onOverRectChanged: {
        if (!overRect) return
        lastRect = overRect; spot = place(overRect); covered = ""
        settled = !_hits(spot.x, spot.y, chips.width, chips.height, overRect)
        if (!settled) rest.restart()
    }
    Connections {
        target: layer.host
        enabled: !layer.settled
        function onDragXChanged() { rest.restart() }
        function onDragYChanged() { rest.restart() }
    }
    Timer { id: rest; interval: 220; onTriggered: { layer.covered = layer._chipUnder(layer.host.dragX, layer.host.dragY); layer.settled = true } }
    // width the choices need beside a card (the canvas sizes its cards to leave it free)
    readonly property real sideRoom: chips.width + 24

    function _hits(x, y, w, h, r) { return x < r.x + r.w && x + w > r.x && y < r.y + r.h && y + h > r.y }
    // The choices sit under the card; when that would cover another workspace, on the card's outer side instead.
    function place(r) {
        const w = chips.width, h = chips.height
        const inX = x => Math.max(16, Math.min(layer.width - w - 16, x))
        const below = { x: inX(r.x + r.w / 2 - w / 2), y: Math.max(4, Math.min(layer.height - h - 12, r.y + r.h + 38)), beside: false }
        const all = host.cardScreenRects ? host.cardScreenRects() : {}
        const others = Object.keys(all).filter(id => Number(id) !== host.dropWs).map(id => all[id])
        const free = p => p.x >= 8 && p.x + w <= layer.width - 8 && !others.some(o => _hits(p.x, p.y, w, h, o))
        if (free(below)) return below
        const y = Math.max(4, Math.min(layer.height - h - 12, r.y + r.h / 2 - h / 2))
        const left = { x: r.x - 12 - w, y: y, beside: true }, right = { x: r.x + r.w + 12, y: y, beside: true }
        const outer = r.x + r.w / 2 < layer.width / 2 ? [left, right] : [right, left]
        return outer.find(free) || below
    }

    // Hit-test the choices first, so that hovering over one does not clear the drop target
    function chipAt(px, py) {
        const id = chipsVisible && settled ? _chipUnder(px, py) : ""
        if (id !== covered) covered = ""
        return id === covered ? "" : id
    }
    function _chipUnder(px, py) {
        const q = chipRow.mapFromItem(layer, px, py)
        for (let i = 0; i < chipRep.count; i++) {
            const it = chipRep.itemAt(i)
            if (it && q.x >= it.x && q.x <= it.x + it.width && q.y >= it.y && q.y <= it.y + it.height)
                return it.modeId
        }
        return ""
    }

    function inChipBand(px, py) {
        if (!chipsVisible || !overRect) return false
        const x0 = Math.min(overRect.x, chips.x), x1 = Math.max(overRect.x + overRect.w, chips.x + chips.width)
        if (spot.beside) return px >= x0 && px <= x1 && py >= chips.y - 12 && py <= chips.y + chips.height + 12
        return px >= x0 - 24 && px <= x1 + 24 && py >= overRect.y && py <= chips.y + chips.height + 24
    }

    // Floating dragged window proxy
    Item {
        id: proxy
        visible: host.dragAddr !== "" && host.drag !== null
        // rides below-right of the pointer; where that would cover the drop choices it parks beside them instead
        readonly property bool dodge: layer.chipsVisible && layer._hits(host.dragX + 14, host.dragY + 14, width, height + 6, { x: chips.x, y: chips.y, w: chips.width, h: chips.height })
        readonly property real sideX: chips.x + chips.width + 10 + width <= layer.width - 8 ? chips.x + chips.width + 10 : chips.x - width - 10
        x: Math.max(8, Math.min(layer.width - width - 8, proxy.dodge ? proxy.sideX : host.dragX + 14))
        y: Math.max(8, Math.min(layer.height - height - 8, proxy.dodge ? chips.y : host.dragY + 14))
        width: Math.max(192, Math.min(300, dropLine.implicitWidth + 20))
        height: proxyCol.height + 20
        z: 40

        CanvasSurface {
            anchors.fill: parent
            active: true
            fillBase: Theme.elevated
            bgAlpha: 0.96
        }

        Column {
            id: proxyCol
            x: 10; y: 10; width: parent.width - 20
            spacing: 4
            Text {
                id: dropLine
                width: parent.width
                textFormat: Text.PlainText
                elide: Text.ElideRight
                text: host.dropWs > 0 ? qsTr("To workspace %1, %2").arg(host.dropWs).arg(layer.modeNames[host.dragMode].toLowerCase())
                                      : qsTr("Drop it on a workspace")
                font.family: Theme.font; font.pixelSize: Theme.sizeRead; font.weight: Font.DemiBold
                color: Theme.signal
            }
            Text {
                width: parent.width
                text: host.dragTitle || host.dragClass
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.family: Theme.font; font.pixelSize: Theme.sizeMd; font.weight: Font.DemiBold
                color: Theme.text
            }
        }
    }

    // Side by side, stacked or floating: drop previews by the target workspace. Each shows the workspace's tiles (outlined)
    // and where the carried window lands (filled); the picked one lifts and lights up.
    Item {
        id: chips
        readonly property bool shown: layer.chipsVisible
        visible: opacity > 0.01
        opacity: shown ? 1 : 0
        z: 35
        width: chipRow.width + 20
        height: chipRow.height + 34
        x: layer.spot.x
        y: layer.spot.y
        transform: Translate { y: chips.shown ? 0 : 8; Behavior on y { NumberAnimation { duration: Theme.animMs(180); easing.type: Easing.OutCubic } } }
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(150); easing.type: Easing.OutCubic } }

        CanvasSurface { anchors.fill: parent; active: true; fillBase: Theme.base; bgAlpha: 0.94 }
        Text {
            x: 12; y: 8
            text: qsTr("Place it")
            font.family: Theme.font; font.pixelSize: Theme.sizeRead; font.weight: Font.DemiBold
            color: Theme.textSecondary
        }
        Text {
            anchors.right: parent.right; anchors.rightMargin: 12; y: 8
            text: layer.host.dropWs > 0 ? qsTr("Workspace %1").arg(layer.host.dropWs) : ""
            font.family: Theme.font; font.pixelSize: Theme.sizeRead; font.weight: Font.DemiBold
            color: Theme.signal
        }

        Row {
            id: chipRow
            x: 10; y: 26
            spacing: 8

            Repeater {
                id: chipRep
                model: [
                    { id: "split", label: layer.modeNames.split, rects: [[0, 0, 0.485, 1, false], [0.515, 0, 0.485, 1, true]] },
                    { id: "stack", label: layer.modeNames.stack, rects: [[0, 0, 1, 0.47, false], [0, 0.53, 1, 0.47, true]] },
                    { id: "float", label: layer.modeNames.float, rects: [[0, 0, 1, 1, false], [0.2, 0.18, 0.6, 0.64, true]] }
                ]
                Item {
                    id: chip
                    required property var modelData
                    readonly property string modeId: modelData.id
                    readonly property bool on: layer.host.dragMode === modeId
                    width: layer.chipW; height: 64 + Math.round(Theme.sizeRead * 1.5)
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: chip.modelData.label
                    Accessible.checked: chip.on

                    Rectangle {
                        anchors.fill: parent
                        color: chip.on ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.1) : Theme.elevated
                        border.width: 1
                        border.color: chip.on ? Theme.signal : Theme.hairline
                        Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }
                    }
                    Item {
                        id: wireBox
                        x: 10; y: 10; width: parent.width - 20; height: 44
                        Repeater {
                            model: chip.modelData.rects
                            Rectangle {
                                required property var modelData
                                readonly property bool mine: modelData[4]
                                x: Math.round(modelData[0] * wireBox.width)
                                y: Math.round(modelData[1] * wireBox.height)
                                width: Math.round(modelData[2] * wireBox.width)
                                height: Math.round(modelData[3] * wireBox.height)
                                color: mine ? (chip.on ? Theme.signal : Theme.textSecondary) : "transparent"
                                border.width: mine ? 0 : 1
                                border.color: Theme.hairline
                                opacity: mine && !chip.on ? 0.55 : 1
                                Rectangle {    // the carried window's title strip
                                    visible: parent.mine
                                    x: 4; y: 4; width: Math.max(6, parent.width * 0.45); height: 3
                                    color: Theme.base; opacity: 0.6
                                }
                            }
                        }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 60
                        text: chip.modelData.label
                        font.family: Theme.font; font.pixelSize: Theme.sizeRead; font.weight: Font.DemiBold
                        color: chip.on ? Theme.signal : Theme.text
                    }
                }
            }
        }
    }
}
