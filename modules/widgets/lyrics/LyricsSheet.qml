pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import qs.services
import "../../music" as Music

// LyricsSheet — the whole song as a column that follows the line being sung. The wheel reads ahead (it comes back after
// three seconds), a click plays from a line. Words without times stand still at one brightness and scroll by hand.
Item {
    id: sheet
    required property var host
    readonly property bool still: host.untimed
    readonly property var lines: still ? LyricsService.plain.map(l => ({ text: String(l) })) : host.steps
    readonly property int cur: still ? -1 : host.at
    readonly property int px: Math.round(Math.max(Theme.sizeXl, Math.min(Theme.sizeXl * 3, width * 0.076, height * 0.24)))
    readonly property real small: 0.72
    readonly property Item row: rows.count > 0 ? rows.itemAt(Math.max(0, cur)) : null
    readonly property real aim: row ? height * 0.42 - row.y - row.height / 2 : 0
    property real peek: 0
    property var widths: []                       // of each line, so a wrapped one breaks into even parts

    clip: true
    layer.enabled: host.gpu && visible
    layer.effect: MultiEffect { maskEnabled: true; maskSource: fade; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
    Music.FadeMask { id: fade; anchors.fill: parent; fadeTop: sheet.still ? 0 : 0.14; fadeBottom: 0.16 }

    onLinesChanged: { peek = 0; flick.contentY = 0; later.restart() }
    onWidthChanged: later.restart()
    Component.onCompleted: even()
    function even() { widths = lines.map(l => ruler.even(l.text, width, px)) }
    Timer { id: later; interval: 0; onTriggered: sheet.even() }      // not Qt.callLater: that still calls once the sheet is gone
    LyricsRuler { id: ruler }

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: sheet.still ? column.height + height * 0.2 : height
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
                    height: rest ? sheet.px * 1.4 : words.implicitHeight * (sheet.still ? sheet.small : 1) + sheet.px * (sheet.still ? 0.2 : 0.4)
                    opacity: now || hit.containsMouse || hit.activeFocus ? 1 : sheet.still ? 0.95 : near ? 0.62 : 0.36
                    Behavior on opacity { NumberAnimation { duration: Theme.animMs(320) } }
                    Item {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width; height: line.rest ? dots.height : words.implicitHeight
                        transformOrigin: Item.Left
                        scale: line.now ? 1 : sheet.small
                        Behavior on scale { enabled: sheet.host.motionOn; NumberAnimation { duration: Theme.animMs(420); easing.type: Easing.OutCubic } }
                        Text {
                            id: words
                            visible: !line.rest
                            width: sheet.widths[line.index] || parent.width
                            textFormat: Text.PlainText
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
                        enabled: !sheet.still && !sheet.host.sample && MprisService.canSeek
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
