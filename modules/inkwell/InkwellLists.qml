import QtQuick
import QtQuick.Shapes
import qs.services
import "Inkwell.js" as I

// InkwellLists — the open player: a large cover and the songs beside it, on a soft dark patch instead of a panel. The
// arrows go round the lists: up next, playlists, songs, favourites, the artist and the lyrics.
Item {
    id: lists
    required property var host
    readonly property var lay: lists.host.lay
    readonly property var kinds: [
        { k: "queue", t: qsTr("Up next") }, { k: "lists", t: qsTr("Playlists") }, { k: "songs", t: qsTr("Songs") },
        { k: "favs", t: qsTr("Favourites") }, { k: "artist", t: qsTr("Artist") }, { k: "lyrics", t: qsTr("Lyrics") }]
    readonly property int at: Math.max(0, lists.kinds.findIndex(x => x.k === lists.host.tab))
    readonly property alias wheel: wheel
    readonly property alias hit: hit
    readonly property alias field: field
    function go(d) { lists.host.setTab(lists.kinds[(lists.at + d + 6) % 6].k) }
    // a distance from the cover's middle towards the list, whichever side that is
    function out(d) { return lists.lay.ox + lists.lay.hand * d }

    Item {                                                // darkest behind the rows, gone at its edge
        id: shade
        readonly property real rx: lists.lay.box.w * 0.6
        readonly property real ry: lists.lay.box.h * 0.62
        x: lists.lay.box.x + lists.lay.box.w / 2
        y: lists.lay.box.y + lists.lay.box.h * 0.52
        transform: Scale { yScale: shade.ry / shade.rx }
        function tone(a) { return Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, a) }
        Shape {
            x: -shade.rx; y: -shade.rx; width: shade.rx * 2; height: width
            ShapePath {
                strokeWidth: 0; strokeColor: "transparent"
                fillGradient: RadialGradient {
                    centerX: shade.rx; centerY: shade.rx; centerRadius: shade.rx; focalX: centerX; focalY: centerY
                    GradientStop { position: 0; color: shade.tone(0.92) }
                    GradientStop { position: 0.62; color: shade.tone(0.84) }
                    GradientStop { position: 0.84; color: shade.tone(0.46) }
                    GradientStop { position: 1; color: shade.tone(0) }
                }
                PathRectangle { width: shade.rx * 2; height: shade.rx * 2 }
            }
        }
    }
    MouseArea {                                           // a click beside a row is not a click on the desktop
        x: lists.lay.box.x; y: lists.lay.box.y; width: lists.lay.box.w; height: lists.lay.box.h
        onPressed: lists.host.takeFocus()
        onWheel: w => wheel.scroll(w)
    }
    InkwellWheel {
        id: wheel
        host: lists.host
        x: lists.lay.box.x; y: lists.lay.oy - lists.lay.vh
        width: lists.lay.box.w; height: lists.lay.vh * 2
        opacity: lists.host.fade
    }
    InkwellDial { host: lists.host; r: lists.lay.R; x: lists.lay.ox - r; y: lists.lay.oy - r }
    InkwellHit { id: hit; host: lists.host; large: true; width: lists.lay.R * 2; x: lists.lay.ox - r; y: lists.lay.oy - r; focus: true }

    // ── the row above ──
    readonly property real near: lists.lay.rw + 4
    readonly property real far: lists.lay.hand * (lists.lay.hand > 0 ? lists.lay.box.x + lists.lay.box.w - lists.lay.ox : lists.lay.box.x - lists.lay.ox) - 34
    component Key: InkwellButton { property real d; x: lists.out(d) - width / 2; y: lists.lay.box.y + 30 - height / 2 }
    Key { d: lists.near + (lists.lay.hand > 0 ? 0 : 140); icon: "chevron"; turn: 90; visible: !lists.host.finding; label: qsTr("Before: %1").arg(lists.kinds[(lists.at + 5) % 6].t); onPicked: lists.go(-1) }
    Key { d: lists.near + (lists.lay.hand > 0 ? 140 : 0); icon: "chevron"; turn: -90; visible: !lists.host.finding; label: qsTr("Next: %1").arg(lists.kinds[(lists.at + 1) % 6].t); onPicked: lists.go(1) }
    Text {
        visible: !lists.host.finding
        x: lists.out(lists.near + 70) - width / 2
        y: lists.lay.box.y + 30 - height / 2
        textFormat: Text.PlainText
        text: lists.kinds[lists.at].t
        color: Theme.text
        font.family: Theme.font
        font.pixelSize: InkwellState.textMain
        Accessible.role: Accessible.Heading
        Accessible.name: text
    }
    Key { d: lists.far - 40; icon: "lens"; floor: true; visible: MpdService.isMpd || lists.host.finding; label: lists.host.finding ? qsTr("Close search") : qsTr("Find a song"); onPicked: lists.host.find(!lists.host.finding) }
    Key { d: lists.far; icon: "close"; floor: true; label: qsTr("Close the lists"); onPicked: lists.host.fold() }
    Item {
        visible: lists.host.finding
        readonly property real a: lists.out(lists.near - 14)
        readonly property real b: lists.out(lists.far - 66)
        x: Math.min(a, b); width: Math.abs(b - a)
        y: lists.lay.box.y + 12; height: 34
        TextInput {
            id: field
            anchors.fill: parent
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.text
            selectionColor: Theme.signal
            font.family: Theme.font
            font.pixelSize: InkwellState.textMain
            clip: true
            activeFocusOnTab: lists.host.finding
            Accessible.role: Accessible.EditableText
            Accessible.name: qsTr("Find a song, artist or album")
            onTextChanged: lists.host.query = field.text
            Keys.onPressed: e => lists.host.fieldKey(e)
        }
        Text {
            anchors.fill: field
            verticalAlignment: Text.AlignVCenter
            visible: field.text === ""
            text: qsTr("Song, artist or album")
            color: Theme.textSecondary
            font: field.font
            Accessible.ignored: true
        }
        Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: field.activeFocus ? 2 : 1; color: field.activeFocus ? Theme.signal : Theme.hairline }
    }
}
