pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "../../components/Spring.js" as Spring
import "ReactorGeom.js" as G

// ReactorLyrics — the panel's synced lyrics (sandbox .rx-lyr): every LRC line in a column that glides (spring) so the
// sung line sits in the middle; the sung line grows and fills left to right in the accent as it is sung (karaoke wipe,
// done at 82 % of the gap to the next line); past lines dim; click a line to seek to it. Unsynced lyrics show as
// plain text; none / fetching say so. Holds LyricsService only while the panel is open.
Item {
    id: lyr
    required property var host
    property bool open: false
    clip: true

    property bool _held: false
    function hold(on) {
        if (on === lyr._held) return
        lyr._held = on
        LyricsService.users = Math.max(0, LyricsService.users + (on ? 1 : -1))
    }
    onOpenChanged: { lyr.hold(lyr.open); if (lyr.open) lyr.snap() }
    Component.onCompleted: lyr.hold(lyr.open)
    Component.onDestruction: lyr.hold(false)

    readonly property var lines: LyricsService.synced
    readonly property bool synced: lyr.lines.length > 0
    readonly property int at: lyr.synced ? G.lineAt(lyr.lines, lyr.host.pos) : -1
    readonly property real wipe: G.lineProgress(lyr.lines, lyr.at, lyr.host.pos)
    readonly property real lh: 30
    readonly property real goal: Math.max(0, lyr.at)

    // scroll spring (in lines)
    property real scroll: 0
    property real scrollV: 0
    function snap() { lyr.scroll = lyr.goal; lyr.scrollV = 0 }
    onLinesChanged: lyr.snap()
    onGoalChanged: if (Theme.reducedMotion || !lyr.visible) lyr.snap()
    FrameAnimation {
        running: lyr.open && lyr.visible && !Theme.reducedMotion && (lyr.scroll !== lyr.goal || lyr.scrollV !== 0)
        onTriggered: {
            const s = Spring.step(lyr.scroll, lyr.scrollV, lyr.goal, 120, 2 * Math.sqrt(120) * 0.9, Math.min(0.05, frameTime))
            const still = Math.abs(s.x - lyr.goal) < 0.002 && Math.abs(s.v) < 0.002
            lyr.scroll = still ? lyr.goal : s.x
            lyr.scrollV = still ? 0 : s.v
        }
    }

    Column {
        id: col
        visible: lyr.synced
        width: lyr.width
        y: -lyr.scroll * lyr.lh + (lyr.height - lyr.lh) / 2
        Repeater {
            model: lyr.synced ? lyr.lines : []
            Item {
                id: line
                required property var modelData
                required property int index
                readonly property bool cur: line.index === lyr.at
                readonly property bool past: line.index < lyr.at
                readonly property bool inst: !String(line.modelData.text || "").trim()
                readonly property string label: line.inst ? "· · · instrumental · · ·" : line.modelData.text
                width: col.width
                height: lyr.lh
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Seek to lyric: ") + line.label
                Accessible.onPressAction: MprisService.seekTo(line.modelData.t)

                Item {
                    id: words
                    width: parent.width
                    height: parent.height
                    transformOrigin: Item.Left
                    scale: line.cur ? 1.13 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.animMs(200); easing.type: Easing.OutCubic } }
                    Text {
                        id: base
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width / words.scale
                        text: line.label
                        elide: Text.ElideRight
                        color: line.cur ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.85)
                            : lineArea.containsMouse ? Theme.text : line.past ? Theme.muted : Theme.textSecondary
                        font.family: line.inst ? Theme.fontMono : Theme.font
                        font.pixelSize: line.inst ? Theme.sizeXs : Theme.sizeLg
                        font.weight: line.cur ? Font.Bold : Font.Normal
                        font.letterSpacing: line.inst ? 3 : 0.3
                    }
                    Item {                                   // karaoke wipe over the sung line
                        visible: line.cur && !line.inst
                        clip: true
                        width: Math.min(base.width, base.contentWidth) * lyr.wipe
                        height: parent.height
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: base.width
                            text: base.text
                            elide: Text.ElideRight
                            color: Theme.signal
                            font: base.font
                        }
                    }
                }
                MouseArea { id: lineArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: MprisService.seekTo(line.modelData.t) }
            }
        }
    }

    // unsynced: plain text, scrollable
    Flickable {
        anchors.fill: parent
        visible: !lyr.synced && LyricsService.plain.length > 0 && !LyricsService.none
        contentHeight: plain.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        Text {
            id: plain
            width: parent.width
            text: LyricsService.plain.join("\n")
            color: Theme.textSecondary
            font.family: Theme.font
            font.pixelSize: Theme.sizeMd
            wrapMode: Text.Wrap
            lineHeight: 1.25
        }
    }
    Text {
        anchors.centerIn: parent
        visible: !lyr.synced && (LyricsService.plain.length === 0 || LyricsService.none)
        text: !MprisService.hasPlayer ? qsTr("NO PLAYER") : LyricsService.loading ? qsTr("FETCHING LRC…") : qsTr("NO LYRICS FOR THIS TRACK")
        color: Theme.textSecondary
        font.family: Theme.fontMono
        font.pixelSize: Theme.sizeXs
        font.letterSpacing: 2
    }

    // soft top / bottom edges (sandbox mask-image fade)
    component Fade: Rectangle {
        property bool flip: false
        width: lyr.width
        height: lyr.height * 0.22
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.92) }
            GradientStop { position: 1; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0) }
        }
        rotation: flip ? 180 : 0
    }
    Fade { visible: lyr.synced }
    Fade { visible: lyr.synced; flip: true; y: lyr.height - height }
}
