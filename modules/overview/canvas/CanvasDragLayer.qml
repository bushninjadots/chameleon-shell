pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// CanvasDragLayer — floating drag proxy card & SPLIT / STACK / FLOAT drop layout chips under targeted card.
Item {
    id: layer

    required property Item host
    readonly property var overRect: host.dropWs > 0 ? host.cardScreenRect(host.dropWs) : null
    readonly property bool chipsVisible: Boolean(host.drag && overRect)
    property var lastRect: null                 // the chips fade out where they were, not at 0,0
    onOverRectChanged: if (overRect) lastRect = overRect

    // Hit-test chips first so hovering over SPLIT / STACK / FLOAT does not clear dropTarget
    function chipAt(px, py) {
        if (!chipsVisible) return ""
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
        const x0 = Math.min(overRect.x, chips.x) - 24
        const x1 = Math.max(overRect.x + overRect.w, chips.x + chips.width) + 24
        return px >= x0 && px <= x1 && py >= overRect.y && py <= chips.y + chips.height + 24
    }

    // Floating dragged window proxy
    Item {
        id: proxy
        visible: host.dragAddr !== "" && host.drag !== null
        // rides below-right of the pointer; when that would cover the drop chips (the short compact strip) it parks
        // beside the chip panel instead, level with it
        readonly property bool dodge: layer.chipsVisible && host.dragY + 14 + height > chips.y - 6
        readonly property real sideX: chips.x + chips.width + 10 + width <= layer.width - 8 ? chips.x + chips.width + 10 : chips.x - width - 10
        x: Math.max(8, Math.min(layer.width - width - 8, proxy.dodge ? proxy.sideX : host.dragX + 14))
        y: Math.max(8, Math.min(layer.height - height - 8, proxy.dodge ? chips.y : host.dragY + 14))
        width: 192
        height: 68
        z: 40

        CanvasSurface {
            anchors.fill: parent
            active: true
            fillBase: Theme.elevated
            bgAlpha: 0.96
        }

        Column {
            anchors { fill: parent; margins: 10 }
            spacing: 4
            Text {
                width: parent.width
                textFormat: Text.PlainText
                elide: Text.ElideRight
                text: host.dropWs > 0 ? qsTr("→ WS %1 · %2").arg(host.dropWs).arg(host.dragMode.toUpperCase())
                                      : qsTr("MOVE · %1").arg(host.dragClass ? host.dragClass.toUpperCase() : "WIN")
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold; font.letterSpacing: 1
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

    // SPLIT / STACK / FLOAT: drop previews under the target workspace. Each shows the workspace's tiles (outlined)
    // and where the carried window lands (filled); the picked one lifts and lights up.
    Item {
        id: chips
        readonly property bool shown: layer.chipsVisible
        visible: opacity > 0.01
        opacity: shown ? 1 : 0
        z: 35
        width: chipRow.width + 20
        height: chipRow.height + 34
        x: layer.lastRect ? Math.max(16, Math.min(layer.width - width - 16, layer.lastRect.x + layer.lastRect.w / 2 - width / 2)) : 0
        y: layer.lastRect ? Math.max(4, Math.min(layer.height - height - 12, layer.lastRect.y + layer.lastRect.h + 38)) : 0
        transform: Translate { y: chips.shown ? 0 : 8; Behavior on y { NumberAnimation { duration: Theme.animMs(180); easing.type: Easing.OutCubic } } }
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(150); easing.type: Easing.OutCubic } }

        CanvasSurface { anchors.fill: parent; active: true; fillBase: Theme.base; bgAlpha: 0.94 }
        Text {
            x: 12; y: 8
            text: qsTr("DROP AS")
            font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold; font.letterSpacing: 1.6
            color: Theme.textSecondary
        }
        Text {
            anchors.right: parent.right; anchors.rightMargin: 12; y: 8
            text: layer.host.dropWs > 0 ? qsTr("WS %1").arg(String(layer.host.dropWs).padStart(2, "0")) : ""
            font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold; font.letterSpacing: 1.6
            color: Theme.signal
        }

        Row {
            id: chipRow
            x: 10; y: 26
            spacing: 8

            Repeater {
                id: chipRep
                model: [
                    { id: "split", label: qsTr("SPLIT"), hint: qsTr("side by side"), rects: [[0, 0, 0.485, 1, false], [0.515, 0, 0.485, 1, true]] },
                    { id: "stack", label: qsTr("STACK"), hint: qsTr("top / bottom"), rects: [[0, 0, 1, 0.47, false], [0, 0.53, 1, 0.47, true]] },
                    { id: "float", label: qsTr("FLOAT"), hint: qsTr("on top"), rects: [[0, 0, 1, 1, false], [0.2, 0.18, 0.6, 0.64, true]] }
                ]
                Item {
                    id: chip
                    required property var modelData
                    readonly property string modeId: modelData.id
                    readonly property bool on: layer.host.dragMode === modeId
                    width: 104; height: 92
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: chip.modelData.label + ", " + chip.modelData.hint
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
                        font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold; font.letterSpacing: 1.4
                        color: chip.on ? Theme.signal : Theme.text
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 75
                        text: chip.modelData.hint
                        font.family: Theme.font; font.pixelSize: Theme.sizeSm
                        color: Theme.textSecondary
                    }
                }
            }
        }
    }
}
