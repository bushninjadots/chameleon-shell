import QtQuick
import qs.services
import "Inkwell.js" as I

// InkwellRow — one row of the list. `at` is the item it shows now: seven rows take turns, so a row keeps its item while it
// is in sight. Towards the middle it grows a little. What else can be done with it shows while it is pointed at, or in the
// middle once the keyboard has been used.
Item {
    id: row
    required property var host
    required property var drum
    required property int slot
    readonly property int at: { const b = Math.round(row.drum.pos) - 3; return b + (((row.slot - b) % 7) + 7) % 7 }
    readonly property var item: row.at >= 0 && row.at < row.drum.count ? row.drum.list.items[row.at] : null
    readonly property real d: row.at - row.drum.pos
    readonly property real big: I.rowBig(row.d)
    readonly property bool mid: row.at === row.drum.mid && Math.abs(row.d) < 0.4
    readonly property bool line: !!row.item && row.item.kind === "line"
    readonly property bool now: !!row.item && (row.line ? row.at === LyricsService.index && LyricsService.synced.length > 0 : row.drum.list.playing(row.item))
    readonly property real yy: I.rowY(row.d)
    readonly property bool flip: row.host.flip
    readonly property bool offers: !!row.item && (row.drum.hovered === row.at || row.mid && row.host.keyed)
    // a click plays the row, so only what a click does not say is offered
    readonly property var deeds: row.offers ? row.drum.list.deeds(row.item).filter(x => x.a !== "play" || row.item.kind === "bio" || row.item.kind === "release") : []

    visible: !!row.item && opacity > 0.02
    opacity: I.rowClear(row.d) * I.smooth(row.drum.height / 2 + 10, row.drum.height / 2 - 14, Math.abs(row.yy))
    width: row.drum.width
    height: 0
    y: row.drum.height / 2 + row.yy
    // from the cover's side outward: where the row starts, its picture, its words
    readonly property real start: row.host.lay.R + 30 + I.rowX(row.yy, row.host.lay.rw)
    readonly property real artR: row.line ? 0 : I.mix(15, 24, row.big)
    readonly property real textAt: row.start + (row.line ? 6 : 24 + row.artR + 14)
    readonly property real textW: Math.max(40, row.width - row.textAt - 22 - (acts.visible ? acts.width + 10 : 0))

    InkwellCover {
        visible: !row.line
        width: 48; height: 48                    // scaled, so scrolling never lays it out again
        scale: row.artR / 24
        x: (row.flip ? row.width - row.start - 24 : row.start + 24) - 24
        y: -24
        note: true
        url: row.visible ? row.drum.list.artOf(row.item) : ""
    }
    Item {
        x: row.flip ? row.width - row.textAt - row.textW : row.textAt
        width: row.textW
        Text {
            id: title
            // laid out at its full size and scaled, so scrolling never re-flows the text
            readonly property real k: I.mix(InkwellState.textMain / InkwellState.textTitle, 1, row.line ? row.big * 0.4 : row.big)
            width: row.textW / title.k
            transformOrigin: row.flip ? Item.TopRight : Item.TopLeft
            x: row.flip ? row.textW - width : 0
            y: sub.visible ? -height * title.k + I.mix(3, 2, row.big) : -height * title.k / 2
            scale: title.k
            horizontalAlignment: row.flip ? Text.AlignRight : Text.AlignLeft
            textFormat: Text.PlainText
            text: row.item ? row.item.title : ""
            elide: Text.ElideRight
            wrapMode: row.line && row.mid ? Text.WordWrap : Text.NoWrap
            maximumLineCount: row.line && row.mid ? 2 : 1
            color: row.now ? Theme.prismPrimary : Theme.text
            font.family: Theme.font
            font.pixelSize: InkwellState.textTitle
            font.weight: row.mid ? Font.Medium : Font.Normal
        }
        Text {
            id: sub
            width: row.textW
            y: I.mix(3, 6, row.big)
            visible: text !== ""
            horizontalAlignment: row.flip ? Text.AlignRight : Text.AlignLeft
            textFormat: Text.PlainText
            readonly property string time: !row.now || row.line || !row.mid ? "" : MprisService.live ? qsTr("on air") : I.fmt(row.host.media.shownPos) + qsTr(" of ") + I.fmt(row.host.media.len)
            text: row.item && !row.line ? [row.item.sub || "", time].filter(s => s).join("   ") : ""
            elide: Text.ElideRight
            wrapMode: row.mid && row.item && row.item.long ? Text.WordWrap : Text.NoWrap
            maximumLineCount: row.mid && row.item && row.item.long ? 2 : 1
            color: Theme.textSecondary
            font.family: Theme.font
            font.pixelSize: InkwellState.textSub
            font.features: Theme.fontFeatures
        }
    }
    Row {
        id: acts
        visible: row.deeds.length > 0
        spacing: 2
        x: row.flip ? 22 : row.width - 22 - width
        y: -height / 2
        Repeater {
            model: row.deeds
            Loader {
                id: act
                required property var modelData
                sourceComponent: act.modelData.a === "play" ? worded : small
                Component { id: worded; InkwellChip { text: act.modelData.t; onPicked: row.drum.list.act(row.item, "play") } }
                Component { id: small; InkwellButton { size: 32; icon: act.modelData.a === "remove" ? "close" : "playNext"; label: act.modelData.t; onPicked: row.drum.list.act(row.item, act.modelData.a) } }
            }
        }
    }
    Accessible.role: Accessible.ListItem
    Accessible.name: row.item ? row.item.title + (row.item.sub ? ", " + row.item.sub : "") : ""
    Accessible.selected: row.mid
}
