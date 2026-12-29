pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import qs.services
import "../../music" as Music

// LyricsSheet — the whole song as a column that follows the line being sung. The wheel reads ahead (it comes back after
// three seconds), a click plays from a line. Words without times stand still at one brightness and scroll by hand.
// There a line fades as it leaves the sheet and is gone before it would be cut; the moving song fades softly at both ends.
Item {
    id: sheet
    required property var host
    readonly property bool still: host.untimed
    readonly property var lines: still ? LyricsService.plain.map(l => ({ text: String(l) })) : host.steps
    readonly property int cur: still ? -1 : host.at
    readonly property bool centred: host.style === "line"
    readonly property real small: 0.72
    readonly property int px: Math.round(Math.max(Theme.sizeXl, Math.min(Theme.sizeXl * 3, width * 0.076, height * 0.24) * (still ? small : 1)))
    readonly property real spill: px * 0.4             // how far past the edge the last of a line is seen
    readonly property Item row: rows.count > 0 ? rows.itemAt(Math.max(0, cur)) : null
    readonly property real aim: row ? height * 0.42 - row.y - row.height / 2 : 0
    property real peek: 0
    property var widths: []                       // of each line, so a wrapped one breaks into even parts

    layer.enabled: !still && host.gpu && visible
    layer.effect: MultiEffect { maskEnabled: true; maskSource: fade; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
    Music.FadeMask { id: fade; anchors.fill: parent; fadeTop: 0.14; fadeBottom: 0.16 }

    // Words without times: 1 for a line on the sheet, down to 0 for one that is `spill` past its edge; one taller than the sheet may stick out
    function onSheet(top, tall) {
        if (!still) return 1
        const past = Math.max(-top, top + tall - height) - Math.max(0, tall - height)
        return Math.max(0, Math.min(1, 1 - past / spill))
    }

    onLinesChanged: { peek = 0; flick.contentY = 0; later.restart() }
    onWidthChanged: later.restart()
    onPxChanged: later.restart()
    Component.onCompleted: even()
    function even() { widths = lines.map(l => ruler.even(l.text, width, px)) }
    Timer { id: later; interval: 0; onTriggered: sheet.even() }      // not Qt.callLater: that still calls once the sheet is gone
    LyricsRuler { id: ruler }

    Item {      // cuts only what is out of sight
        anchors { fill: parent; topMargin: -room; bottomMargin: -room }
        readonly property real room: sheet.still ? sheet.spill : 0
        clip: true
        Flickable {
            id: flick
            anchors { fill: parent; topMargin: parent.room; bottomMargin: parent.room }
            contentWidth: width
            contentHeight: sheet.still ? column.height : height
            interactive: sheet.still
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: column
                width: parent.width
                y: sheet.still ? 0 : sheet.aim + sheet.peek
                Behavior on y { enabled: !sheet.still && sheet.host.motionOn; NumberAnimation { duration: Theme.animMs(550); easing.type: Easing.OutCubic } }
                Repeater {
                    id: rows
                    model: sheet.lines
                    Item {
                        id: line
                        required property var modelData
                        required property int index
                        readonly property bool now: index === sheet.cur
                        readonly property bool rest: !sheet.still && modelData.text === ""
                        readonly property bool near: Math.abs(index - sheet.cur) <= 2
                        width: column.width
                        height: rest ? sheet.px * 1.4 : words.implicitHeight + sheet.px * (sheet.still ? 0.2 : 0.4)
                        readonly property real edge: sheet.onSheet(column.y + y - flick.contentY, height)
                        property real bright: now || hit.containsMouse || hit.activeFocus || sheet.still ? 1 : near ? 0.62 : 0.36
                        Behavior on bright { NumberAnimation { duration: Theme.animMs(320) } }
                        opacity: bright * edge
                        Item {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width; height: line.rest ? dots.height : words.implicitHeight
                            transformOrigin: Item.Left
                            scale: line.now || sheet.still ? 1 : sheet.small
                            Behavior on scale { enabled: sheet.host.motionOn; NumberAnimation { duration: Theme.animMs(420); easing.type: Easing.OutCubic } }
                            Text {
                                id: words
                                visible: !line.rest
                                width: sheet.widths[line.index] || parent.width
                                x: sheet.centred ? Math.round((parent.width - width) / 2) : 0
                                horizontalAlignment: sheet.centred ? Text.AlignHCenter : Text.AlignLeft
                                textFormat: Text.PlainText
                                renderType: Text.CurveRendering      // the usual one gives these letters coloured fringes
                                wrapMode: Text.Wrap
                                text: line.modelData.text
                                color: hit.containsMouse || hit.activeFocus ? sheet.host.widgetInk.signal : sheet.host.widgetInk.text
                                style: sheet.host.contour ? Text.Outline : Text.Normal
                                styleColor: sheet.host.contourColor
                                lineHeight: ruler.leading
                                font { family: Theme.fontDisplay; pixelSize: sheet.px; weight: Font.ExtraBold; letterSpacing: -sheet.px * 0.02 }
                                Accessible.ignored: true
                            }
                            LyricsDots { id: dots; visible: line.rest; host: sheet.host; part: line.now ? sheet.host.part : line.index < sheet.cur ? 1 : 0; size: Math.round(sheet.px * 0.34) }
                        }
                        MouseArea {
                            id: hit
                            anchors.fill: parent
                            enabled: line.edge > 0.5 && !sheet.still && !sheet.host.sample && MprisService.canSeek
                            hoverEnabled: enabled
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            Accessible.role: enabled ? Accessible.Button : Accessible.StaticText
                            Accessible.name: line.rest ? qsTr("Music only") : line.modelData.text
                            Accessible.onPressAction: if (enabled) sheet.host.playFrom(line.index)
                            onClicked: { sheet.peek = 0; sheet.host.playFrom(line.index) }
                        }
                    }
                }
            }
        }
    }
    WheelHandler {
        enabled: !sheet.still
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: e => {
            const by = e.pixelDelta.y || e.angleDelta.y / 120 * sheet.px * 1.6
            sheet.peek = Math.max(sheet.height * 0.42 - column.height - sheet.aim, Math.min(sheet.height * 0.42 - sheet.aim, sheet.peek + by))
            home.restart()
        }
    }
    Timer { id: home; interval: 3000; onTriggered: sheet.peek = 0 }
}
