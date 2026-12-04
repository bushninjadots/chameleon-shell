pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "WsIndexMath.js" as WM

// WorkspaceIndexRow — one line of the workspace index (sandbox .wsx-row): display numeral, tracked name, a hairline
// that unrolls only on the selected (or drop-target) row, the row's windows sitting on that baseline, a "live" mark on
// the current workspace and a window count. Everything hangs off one baseline at `base`.
Item {
    id: row
    required property var entry          // WsIndexMath.rows() entry { id, name, wins }
    required property int index
    property bool selected: false
    property bool dropTarget: false
    property bool isNow: false
    property real reveal: 1              // staggered open progress 0..1
    property real numeralPx: Theme.sizeXl * 3
    property real numW: 60
    property real nameW: 90
    property real gap: 20
    property real padV: 10
    property real digitH: 40
    property string dragAddr: ""
    property Item space: null
    signal hovered(int index)
    signal activated(int id)
    signal grabbed(var win, Item source, real x, real y)
    signal dragged(real x, real y)
    signal dropped()
    signal cancelled()

    function chip(j) { return chipRep.itemAt(j) }
    readonly property bool lit: row.selected || row.dropTarget
    readonly property int count: row.entry.wins.length
    readonly property real base: row.padV + row.digitH
    readonly property real lineX: row.numW + row.gap + row.nameW + row.gap
    readonly property real lineW: Math.max(0, row.width - row.lineX - row.gap - countText.width)

    implicitHeight: row.base + row.padV
    opacity: row.reveal
    transform: Translate { y: 12 * (1 - row.reveal) }

    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Workspace %1, %2, %3 windows").arg(row.entry.id).arg(row.entry.name).arg(row.count)
    Accessible.focused: row.activeFocus

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: row.hovered(row.index)
        onClicked: row.activated(row.entry.id)
    }

    Text {                               // .wsx-n
        id: numeral
        y: row.base - baselineOffset
        width: row.numW
        text: WM.pad2(row.entry.id)
        textFormat: Text.PlainText
        color: row.lit ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.32)
        font.family: Theme.fontDisplay
        font.pixelSize: row.numeralPx
        font.letterSpacing: -0.035 * row.numeralPx
        font.features: Theme.fontFeatures
        Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }
    }
    Text {                               // .wsx-name
        x: row.numW + row.gap
        y: row.base - 8 - baselineOffset
        width: row.nameW
        text: row.entry.name.toUpperCase()
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: row.lit ? Theme.text : Theme.muted
        font.family: Theme.font
        font.pixelSize: Theme.sizeMd
        font.weight: Font.DemiBold
        font.letterSpacing: 0.2 * Theme.sizeMd
        Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }
    }

    Rectangle {                          // .wsx-line::after — unrolls from the left on the selected row
        x: row.lineX
        y: row.base - 1
        width: row.lineW
        height: 1
        color: row.lit ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
        transform: Scale {
            xScale: row.lit ? 1 : 0.14
            Behavior on xScale { NumberAnimation { duration: Theme.animMs(240); easing.type: Easing.OutCubic } }
        }
        Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }
    }
    Row {                                // .wsx-wins, sitting on the hairline
        id: wins
        x: row.lineX
        y: row.base - 6 - height
        spacing: 10
        Repeater {
            id: chipRep
            model: row.entry.wins
            WorkspaceIndexChip {
                required property var modelData
                win: modelData
                rowSelected: row.selected
                lifted: row.dragAddr !== "" && row.dragAddr === modelData.addr
                space: row.space
                onGrabbed: (w, src, x, y) => row.grabbed(w, src, x, y)
                onDragged: (x, y) => row.dragged(x, y)
                onDropped: row.dropped()
                onCancelled: row.cancelled()
            }
        }
    }
    Text {                               // .wsx-live
        x: row.lineX + row.lineW - width
        y: row.base - 7 - baselineOffset
        visible: row.lineW > wins.width + width + 24
        text: qsTr("LIVE")
        textFormat: Text.PlainText
        color: Theme.nominal
        opacity: row.isNow ? 1 : 0
        font.family: Theme.fontMono
        font.pixelSize: Theme.sizeSm
        font.letterSpacing: 0.2 * Theme.sizeSm
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(120) } }
    }
    Text {                               // .wsx-c
        id: countText
        x: row.width - width
        y: row.base - 7 - baselineOffset
        width: Math.max(implicitWidth, Theme.sizeRead * 2.4)
        horizontalAlignment: Text.AlignRight
        text: row.count ? WM.pad2(row.count) : "—"
        textFormat: Text.PlainText
        color: row.selected ? Theme.text
             : row.count ? Theme.muted : Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.45)
        font.family: Theme.fontMono
        font.pixelSize: Theme.sizeRead
        font.letterSpacing: 0.12 * Theme.sizeRead
        font.features: Theme.fontFeatures
    }
}
