import QtQuick
import QtQuick.Effects
import QtQuick.Controls as Controls
import qs.services
import qs.components

// LyricsView — the words of the song, large: the line that is sung stands a third down in full light and the others
// follow it. Click a line to go there. Words without times scroll by hand.
Item {
    id: lv
    required property var host
    readonly property var lyr: host.lyrics
    readonly property bool synced: lyr.synced && lyr.synced.length > 0
    readonly property var lines: synced ? lyr.synced : (lyr.plain || []).map(t => ({ time: -1, text: typeof t === "string" ? t : (t.text || "") }))
    readonly property int cur: synced ? lyr.index : -1
    readonly property Item currentLine: cur >= 0 && cur < rows.count ? rows.itemAt(cur) : rows.count > 0 ? rows.itemAt(0) : null
    readonly property real place: synced && currentLine ? height * 0.34 - currentLine.y - currentLine.height / 2 : 0
    clip: true
    onLinesChanged: scroll.contentY = 0

    Text {
        visible: lv.lines.length === 0
        width: parent.width
        wrapMode: Text.Wrap
        text: lv.lyr.loading ? qsTr("Looking for the words…") : lv.host.player.hasPlayer ? qsTr("No lyrics for this song") : ""
        textFormat: Text.PlainText
        color: lv.host.soft
        font { family: Theme.font; pixelSize: lv.host.tRow }
    }
    Item {
        anchors.fill: parent
        clip: true
        layer.enabled: lv.visible && lv.lines.length > 0 && !lv.host.plain
        layer.effect: MultiEffect { maskEnabled: true; maskSource: mask; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
        FadeMask { id: mask; anchors.fill: parent; fadeTop: lv.synced ? 0.2 : 0; fadeBottom: 0.15 }
        Flickable {
            id: scroll
            anchors.fill: parent
            contentWidth: width
            contentHeight: col.height
            interactive: !lv.synced
            boundsBehavior: Flickable.StopAtBounds
            Controls.ScrollBar.vertical: ChameleonScrollBar { visible: !lv.synced }
            Column {
                id: col
                width: scroll.width - (lv.synced ? 0 : 12)
                spacing: (lv.synced ? 24 : 6) * lv.host.k
                y: lv.place
                Behavior on y { enabled: lv.visible && lv.cur > 0; NumberAnimation { duration: Theme.animMs(550); easing.type: Easing.OutCubic } }
                Repeater {
                    id: rows
                    model: lv.lines
                    Text {
                        id: line
                        required property var modelData
                        required property int index
                        readonly property bool isCur: index === lv.cur
                        readonly property bool past: lv.synced && index < lv.cur
                        width: col.width
                        text: line.modelData.text || "·"
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        lineHeight: lv.synced ? 1 : 1.2
                        opacity: line.past ? 0.72 : 1
                        color: line.isCur ? lv.host.ink : lv.host.soft
                        font { family: Theme.font; pixelSize: lv.synced ? lv.host.tWord : lv.host.tRow; letterSpacing: lv.synced ? -lv.host.tWord * 0.03 : 0 }
                        Behavior on color { ColorAnimation { duration: Theme.animMs(300) } }
                        MouseArea {
                            anchors.fill: parent
                            enabled: lv.synced && lv.host.canSeek
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            Accessible.role: Accessible.Button
                            Accessible.name: qsTr("Seek to lyric: %1").arg(line.modelData.text || "")
                            Accessible.onPressAction: if (enabled) lv.host.seekTo(lv.lyr.playFrom(line.modelData.t))
                            onClicked: lv.host.seekTo(lv.lyr.playFrom(line.modelData.t))
                        }
                    }
                }
            }
        }
    }
}
