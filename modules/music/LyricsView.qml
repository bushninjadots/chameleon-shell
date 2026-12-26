import QtQuick
import QtQuick.Effects
import QtQuick.Controls as Controls
import qs.services
import qs.components

// LyricsView — synced lyrics (HANDOVER §3.4): the current line sits at 42 % of the view and the list follows it at
// rate 6/s (a jump under reduced motion); the current line gets a signal bar that grows in and a progress line to the
// next line; past lines dim. Click a line to seek. Plain lyrics without highlighting; "No lyrics" / "Loading…" states.
Item {
    id: lv
    required property var host
    readonly property var lyr: host.lyrics
    readonly property bool synced: lyr.synced && lyr.synced.length > 0
    readonly property var lines: synced ? lyr.synced : (lyr.plain || []).map(t => ({ time: -1, text: typeof t === "string" ? t : (t.text || "") }))
    readonly property int cur: synced ? lyr.index : -1
    readonly property real lineH: 26 + host.tSub * 0.6
    readonly property Item currentLine: cur >= 0 && cur < rows.count ? rows.itemAt(cur) : null
    readonly property real lineCenter: currentLine ? currentLine.y + currentLine.height / 2 : 0
    property real _scrollY: 0
    readonly property real _target: currentLine ? list.height * 0.42 - lineCenter : 0
    clip: true

    function stepScroll(dt) { _scrollY += (_target - _scrollY) * (Theme.reducedMotion ? 1 : Math.min(1, dt * 6)) }
    on_TargetChanged: if (Theme.reducedMotion || !lv.visible) _scrollY = _target
    onLinesChanged: if (scroll) scroll.contentY = 0

    ViewHeader {
        id: hdr
        width: parent.width
        host: lv.host
        label: qsTr("Lyrics")
        meta: lv.lyr.loading ? qsTr("Loading…") : lv.lines.length ? qsTr("%1 · %2 lines").arg(lv.host.player.title).arg(lv.lines.length) : ""
    }

    Item {
        id: list
        anchors { left: parent.left; right: parent.right; top: hdr.bottom; topMargin: 12; bottom: parent.bottom }
        clip: true
        // top 22 % and bottom 12 % fade out (plain lyrics: bottom only)
        layer.enabled: lv.visible && lv.synced
        layer.effect: MultiEffect { maskEnabled: true; maskSource: lyrMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
        FadeMask { id: lyrMask; anchors.fill: parent; fadeTop: lv.synced ? 0.22 : 0; fadeBottom: 0.12 }

        Text {
            textFormat: Text.PlainText
            visible: !lv.lyr.loading && lv.lines.length === 0
            anchors.centerIn: parent
            text: lv.host.player.hasPlayer ? qsTr("No lyrics for this track") : qsTr("Nothing playing")
            color: Theme.textSecondary
            font { family: Theme.font; pixelSize: lv.host.tRow }
        }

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
                y: lv.synced ? lv._scrollY : 0
                Repeater {
                    id: rows
                    model: lv.lines
                    Item {
                        id: line
                        required property var modelData
                        required property int index
                        readonly property bool isCur: index === lv.cur
                        readonly property bool past: lv.synced && index < lv.cur
                        width: col.width
                        height: Math.max(lv.lineH, lt.implicitHeight + 16)
                        Rectangle {
                            x: 0; width: 2; height: line.height - 10; anchors.verticalCenter: parent.verticalCenter
                            color: Theme.signal
                            transform: Scale { origin.y: (line.height - 10) / 2; yScale: line.isCur ? 1 : 0; Behavior on yScale { NumberAnimation { duration: Theme.animMs(450); easing.type: Easing.OutCubic } } }
                        }
                        Text {
                            id: lt
                            x: 14
                            width: parent.width - 14
                            anchors.verticalCenter: parent.verticalCenter
                            text: line.modelData.text || "·"
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap
                            opacity: line.past ? 0.72 : 1
                            color: line.isCur ? Theme.text : Theme.textSecondary
                            font { family: Theme.font; pixelSize: lv.host.tSub; weight: line.isCur ? Font.DemiBold : Font.Normal }
                            Behavior on color { ColorAnimation { duration: Theme.animMs(450) } }
                        }
                        Rectangle {
                            visible: line.isCur
                            x: 14; y: lt.y + lt.height + 2; height: 1
                            width: Math.round(Math.min(lt.contentWidth, lt.width) * lv.host.lyricProgress)
                            color: Theme.prismPrimary
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: lv.synced && lv.host.player.canSeek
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
