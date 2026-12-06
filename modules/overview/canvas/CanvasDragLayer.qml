pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// CanvasDragLayer — floating drag proxy card & SPLIT / STACK / FLOAT drop layout chips under targeted card.
Item {
    id: layer

    required property Item host
    readonly property var overRect: host.dropWs > 0 ? host.cardScreenRect(host.dropWs) : null
    readonly property bool chipsVisible: Boolean(host.drag && overRect)

    // Hit-test chips first so hovering over SPLIT / STACK / FLOAT does not clear dropTarget
    function chipAt(px, py) {
        if (!chipsVisible) return ""
        const q = chips.mapFromItem(layer, px, py)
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
        x: Math.max(8, Math.min(layer.width - width - 8, host.dragX + 14))
        y: Math.max(8, Math.min(layer.height - height - 8, host.dragY + 14))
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
                text: (host.dragClass ? host.dragClass.toUpperCase() : "WIN") + " // MOVE"
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 1
                color: Theme.signal
            }
            Text {
                width: parent.width
                text: host.dragTitle
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.family: Theme.font; font.pixelSize: Theme.sizeSm; font.weight: Font.DemiBold
                color: Theme.text
            }
        }
    }

    // SPLIT / STACK / FLOAT chips below the drop target card
    Row {
        id: chips
        visible: layer.chipsVisible
        z: 35
        spacing: 10
        x: layer.overRect ? Math.max(16, Math.min(layer.width - width - 16, layer.overRect.x + layer.overRect.w / 2 - width / 2)) : 0
        y: layer.overRect ? Math.min(layer.height - height - 16, layer.overRect.y + layer.overRect.h + 30) : 0

        Repeater {
            id: chipRep
            model: [
                { id: "split", label: "SPLIT", rects: [[0.06, 0.08, 0.40, 0.84, false], [0.54, 0.08, 0.40, 0.84, true]] },
                { id: "stack", label: "STACK", rects: [[0.06, 0.08, 0.88, 0.38, false], [0.06, 0.54, 0.88, 0.38, true]] },
                { id: "float", label: "FLOAT", rects: [[0.06, 0.08, 0.88, 0.84, false], [0.24, 0.22, 0.52, 0.56, true]] }
            ]
            Item {
                id: chip
                required property var modelData
                readonly property string modeId: modelData.id
                readonly property bool on: layer.host.dragMode === modeId
                width: 88; height: 64

                CanvasSurface {
                    anchors.fill: parent
                    active: chip.on
                    fillBase: Theme.elevated
                    bgAlpha: 0.96
                }

                Rectangle {
                    id: wireBox
                    x: 9; y: 8; width: parent.width - 18; height: 32
                    color: Theme.base
                    border.width: layer.host.faultline ? 0 : 1
                    border.color: Theme.hairline

                    Repeater {
                        model: chip.modelData.rects
                        Rectangle {
                            required property var modelData
                            x: Math.round(modelData[0] * wireBox.width)
                            y: Math.round(modelData[1] * wireBox.height)
                            width: Math.round(modelData[2] * wireBox.width)
                            height: Math.round(modelData[3] * wireBox.height)
                            color: modelData[4] ? Theme.signal : Theme.textSecondary
                            opacity: modelData[4] ? 1.0 : 0.42
                        }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 45
                    text: chip.modelData.label
                    font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 1.4
                    color: chip.on ? Theme.signal : Theme.textSecondary
                }
            }
        }
    }
}
