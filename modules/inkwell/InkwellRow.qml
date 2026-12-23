import QtQuick
import qs.services
import "Inkwell.js" as I

// InkwellRow — one row of the wheel. `at` is the item it shows now: nine rows take turns, so a row keeps its item while
// it is in sight. In the middle it is large and shows what can be done with it.
Item {
    id: row
    required property var host
    required property var drum
    required property int slot
    readonly property int at: { const b = Math.round(row.drum.pos) - 4; return b + (((row.slot - b) % 9) + 9) % 9 }
    readonly property var item: row.at >= 0 && row.at < row.drum.count ? row.drum.list.items[row.at] : null
    readonly property real d: row.at - row.drum.pos
    readonly property real near: Math.max(0, 1 - Math.abs(row.d))
    readonly property bool mid: row.at === row.drum.target && row.near > 0.6
    readonly property bool line: !!row.item && row.item.kind === "line"
    readonly property bool now: !!row.item && (row.line ? row.at === LyricsService.index && LyricsService.synced.length > 0 : row.drum.list.playing(row.item) || row.drum.list.home < 0)
    readonly property real yy: I.rowY(row.d, row.host.step1, row.host.step2)
    readonly property real curve: -I.rowIn(row.yy, row.host.rc)
    readonly property real came: I.smooth(0, 1, (row.drum.enter * 1.6 - 0.15 * Math.min(4, Math.abs(row.d))) / 1)
    readonly property real k: I.rowScale(row.d)
    readonly property bool flip: row.host.flip
    readonly property var deeds: row.mid && row.item ? row.drum.list.deeds(row.item) : []
    readonly property bool details: row.mid && !!row.item && !row.line && (row.deeds.length > 0 || row.now)

    visible: !!row.item && row.opacity > 0.02
    opacity: row.came * I.smooth(row.drum.height / 2 + 6, row.drum.height / 2 - 30, Math.abs(row.yy)) * I.mix(0.86, 1, row.near)
    width: row.drum.width
    height: 0
    y: row.drum.height / 2 + row.yy
    // the rows hug the well: nearer to it above and below the middle
    readonly property real inset: 44 - Math.min(40, row.curve) + (1 - row.came) * 22
    readonly property real padL: row.flip ? 14 : row.inset
    readonly property real padR: row.flip ? row.inset : 14
    readonly property real artSize: row.line ? 0 : 52 * I.mix(0.74, 1, row.near)
    readonly property real textX: row.padL + (row.line ? (row.flip ? 0 : 6) : row.artSize + 14)
    readonly property real textW: Math.max(40, row.width - row.textX - row.padR)

    Rectangle {
        id: artBox
        visible: !row.line
        x: row.padL
        y: -height / 2 - (row.details ? 1 : 0)
        width: row.artSize; height: width
        radius: Theme.corner(5)
        color: Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, 0.22)
        Text { anchors.centerIn: parent; visible: art.status !== Image.Ready; text: "♪"; color: Theme.text; font.family: Theme.font; font.pixelSize: InkwellState.textTitle; Accessible.ignored: true }
        Image {
            id: art
            anchors.fill: parent
            source: row.visible || row.near > 0 ? row.drum.list.artOf(row.item) : ""
            sourceSize: Qt.size(104, 104)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            smooth: true
        }
    }
    Column {
        id: words
        x: row.textX
        y: -height / 2
        width: row.textW
        spacing: row.mid ? 3 : 1
        Text {
            id: title
            // laid out at its full size and scaled, so turning the wheel never re-flows the text
            readonly property real s: row.k
            width: row.textW / title.s
            height: implicitHeight * title.s
            transformOrigin: Item.TopLeft
            scale: title.s
            textFormat: Text.PlainText
            text: row.item ? row.item.title : ""
            elide: Text.ElideRight
            wrapMode: row.line && row.mid ? Text.WordWrap : Text.NoWrap
            maximumLineCount: row.line && row.mid ? 2 : 1
            color: row.now && !row.mid ? Theme.prismPrimary : Theme.text
            font.family: Theme.font
            font.pixelSize: InkwellState.textTitle
            font.weight: row.now ? Font.DemiBold : Font.Normal
        }
        Text {
            width: row.textW
            visible: text !== ""
            textFormat: Text.PlainText
            text: row.item && !row.line ? row.item.sub || "" : ""
            elide: Text.ElideRight
            wrapMode: row.mid && row.item && row.item.long ? Text.WordWrap : Text.NoWrap
            maximumLineCount: row.mid && row.item && row.item.long ? 3 : 1
            color: Theme.textSecondary
            font.family: Theme.font
            font.pixelSize: row.mid ? InkwellState.textMain : InkwellState.textSub
        }
        Row {
            visible: row.details
            topPadding: 4
            spacing: 8
            Repeater {
                model: row.deeds
                InkwellChip { required property var modelData; text: modelData.t; onPicked: row.drum.list.act(row.item, modelData.a) }
            }
            Text {
                visible: text !== ""
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: 2
                textFormat: Text.PlainText
                text: row.now ? (MprisService.live ? qsTr("On air. It can’t skip") : I.fmt(row.host.media.shownPos) + qsTr(" of ") + I.fmt(row.host.media.len)) : row.item && row.item.len ? I.fmt(row.item.len) : ""
                color: Theme.textSecondary
                font.family: Theme.font
                font.pixelSize: InkwellState.textMain
                font.features: Theme.fontFeatures
            }
        }
    }
    Accessible.role: Accessible.ListItem
    Accessible.name: row.item ? row.item.title + (row.item.sub ? ", " + row.item.sub : "") : ""
    Accessible.selected: row.mid
}
