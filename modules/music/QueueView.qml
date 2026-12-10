import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "InkMath.js" as IM

// QueueView — MPD's real queue (HANDOVER §3.4, owner's choice: MPD backend). Now playing (signal bar, round art,
// progress line, 3-bar level meter while playing), Up next (drag the number/grip to reorder: a 2 px signal line marks
// the drop slot; click to play), Played. Other players get an explanation instead of a fake queue.
Item {
    id: qv
    required property var host
    readonly property var mpd: host.mpd
    readonly property var cur: mpd.current
    readonly property real upNextTime: mpd.upNext.reduce((s, t) => s + (t.time || 0), 0)
    property int dragFrom: -1
    property int dropAt: -1
    property int dragVersion: -1
    property int dragSong: -1
    property var dragIds: []

    function finishDrag(commit) {
        if (commit && dragVersion === mpd.status.version && dragSong === mpd.status.songid
                && dragFrom >= 0 && dropAt >= 0)
            mpd.move(dragIds[dragFrom], dragIds[dropAt], dragVersion, dragSong)
        dragFrom = -1
        dropAt = -1
        dragIds = []
    }

    Connections {
        target: qv.mpd
        function onStatusChanged() {
            if (qv.dragFrom >= 0 && (qv.dragVersion !== qv.mpd.status.version || qv.dragSong !== qv.mpd.status.songid))
                qv.finishDrag(false)
        }
    }

    ViewHeader {
        id: hdr
        width: parent.width
        host: qv.host
        label: qsTr("Now playing")
        meta: qv.host.mpdReady ? qsTr("%1 in queue").arg(qv.mpd.status.length) : ""
    }

    Text {
        visible: !qv.host.mpdReady
        anchors { top: hdr.bottom; topMargin: 40; left: parent.left; right: parent.right }
        wrapMode: Text.Wrap
        text: !qv.host.player.hasPlayer ? qsTr("Nothing playing.")
            : !qv.mpd.isMpd ? qsTr("The queue comes from MPD. %1 doesn't share its queue.").arg(qv.host.playerName)
            : qsTr("Connecting to MPD…")
        color: Theme.textSecondary
        font { family: Theme.font; pixelSize: qv.host.tRow }
    }

    Flickable {
        id: fl
        visible: qv.host.mpdReady
        anchors { left: parent.left; right: parent.right; top: hdr.bottom; topMargin: 14; bottom: parent.bottom }
        contentHeight: col.height + 80
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: fl.width
            spacing: Theme.spaceXs

            // now playing
            Item {
                width: col.width
                height: 88
                visible: qv.cur !== null
                Rectangle { width: 2; height: parent.height - 16; anchors.verticalCenter: parent.verticalCenter; color: Theme.signal }
                Rectangle {
                    id: npArt
                    x: 14; width: 64; height: 64; radius: 32
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.surface
                    clip: true
                    LineIcon { anchors.centerIn: parent; visible: npImg.status !== Image.Ready; width: 16; height: 16; name: "note"; color: Theme.muted }
                    Image { id: npImg; anchors.fill: parent; source: qv.host.artUrl; sourceSize: Qt.size(128, 128); fillMode: Image.PreserveAspectCrop; asynchronous: true }
                }
                ColumnLayout {
                    anchors { left: npArt.right; leftMargin: 14; right: meter.left; rightMargin: Theme.spaceLg; verticalCenter: parent.verticalCenter }
                    spacing: 3
                    Text { Layout.fillWidth: true; text: qv.cur ? qv.cur.title : ""; textFormat: Text.PlainText; elide: Text.ElideRight; color: Theme.signalInk; font { family: Theme.font; pixelSize: qv.host.tRow; weight: Font.DemiBold } }
                    Text { Layout.fillWidth: true; text: qv.cur ? qv.cur.artist : ""; textFormat: Text.PlainText; elide: Text.ElideRight; color: Theme.textSecondary; font { family: Theme.font; pixelSize: qv.host.tMeta } }
                    Item {
                        Layout.fillWidth: true; Layout.preferredHeight: 3; Layout.topMargin: Theme.spaceXs
                        Rectangle { anchors.fill: parent; radius: 1.5; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14) }
                        Rectangle { width: Math.round(parent.width * qv.host.progress); height: 3; radius: 1.5; color: Theme.prismPrimary }
                    }
                }
                Item {
                    id: meter
                    anchors { right: parent.right; rightMargin: Theme.spaceMd; verticalCenter: parent.verticalCenter }
                    width: qv.host.player.playing ? 22 : durTxt.width
                    height: 20
                    Row {
                        visible: qv.host.player.playing
                        anchors.bottom: parent.bottom
                        spacing: 3
                        Repeater {
                            model: [qv.host.bass, qv.host.mid, qv.host.high]
                            Rectangle { required property real modelData; width: 4; height: 20 * (0.25 + 0.75 * Math.min(1, modelData * 1.6)); anchors.bottom: parent.bottom; color: Theme.prismPrimary }
                        }
                    }
                    Text { id: durTxt; visible: !qv.host.player.playing; anchors.verticalCenter: parent.verticalCenter; text: IM.fmt(qv.cur ? qv.cur.time : 0); color: Theme.textSecondary; font { family: Theme.fontMono; pixelSize: qv.host.tMeta } }
                }
            }

            ViewHeader {
                width: col.width
                topPadding: 18
                host: qv.host
                label: qsTr("Up next")
                meta: qv.mpd.remaining > 0 ? qsTr("%1 tracks · %2%3").arg(qv.mpd.remaining).arg(IM.fmtLong(qv.upNextTime)).arg(qv.mpd.remaining > qv.mpd.upNext.length ? "+" : "") : ""
            }
            Text {
                visible: !!qv.mpd.status.random && qv.mpd.remaining > 0
                width: col.width
                wrapMode: Text.Wrap
                bottomPadding: Theme.spaceSm
                text: qsTr("Shuffle is on: MPD picks the next track at random, so this is queue order.")
                color: Theme.textSecondary
                font { family: Theme.font; pixelSize: qv.host.tMeta }
            }
            Text {
                visible: qv.mpd.remaining === 0
                topPadding: Theme.spaceMd
                text: qsTr("Nothing queued — pick a playlist.")
                color: Theme.textSecondary
                font { family: Theme.font; pixelSize: qv.host.tRow }
            }
            Item {
                id: upBox
                width: col.width
                height: upCol.height
                Column {
                    id: upCol
                    width: parent.width
                    Repeater {
                        model: qv.mpd.upNext
                        TrackRow {
                            id: tr
                            required property var modelData
                            required property int index
                            width: upCol.width
                            host: qv.host
                            num: String(index + 1).padStart(2, "0")
                            title: modelData.title
                            meta: modelData.artist
                            seconds: modelData.time
                            art: qv.mpd.artUrl(modelData.file)
                            reorderable: true
                            opacity: qv.dragFrom === index ? 0.4 : 1
                            onActivated: qv.mpd.playId(modelData.id)
                            Connections {
                                target: tr.gripArea
                                function onPressed() {
                                    qv.dragVersion = qv.mpd.status.version
                                    qv.dragSong = qv.mpd.status.songid
                                    qv.dragIds = qv.mpd.upNext.map(t => t.id)
                                    qv.dragFrom = tr.index
                                    qv.dropAt = tr.index
                                }
                                function onPositionChanged(m) {
                                    if (qv.dragFrom < 0) return
                                    const p = tr.gripArea.mapToItem(upBox, m.x, m.y)
                                    qv.dropAt = Math.max(0, Math.min(qv.dragIds.length - 1, Math.floor(p.y / tr.height)))
                                }
                                function onReleased() { qv.finishDrag(true) }
                                function onCanceled() { qv.finishDrag(false) }
                            }
                        }
                    }
                }
                Rectangle {
                    visible: qv.dragFrom >= 0 && qv.dropAt !== qv.dragFrom
                    width: parent.width; height: 2
                    y: (qv.dropAt + (qv.dropAt > qv.dragFrom ? 1 : 0)) * 56 - 1
                    color: Theme.signal
                }
            }
            Text {
                visible: qv.mpd.remaining > qv.mpd.upNext.length
                topPadding: Theme.spaceSm
                text: qsTr("+ %1 more in the queue").arg(qv.mpd.remaining - qv.mpd.upNext.length)
                color: Theme.textSecondary
                font { family: Theme.font; pixelSize: qv.host.tMeta }
            }

            ViewHeader { visible: qv.mpd.played.length > 0; width: col.width; topPadding: 18; host: qv.host; label: qsTr("Played"); meta: "" }
            Repeater {
                model: qv.mpd.played.slice().reverse()
                TrackRow {
                    required property var modelData
                    width: col.width
                    host: qv.host
                    num: "·"
                    title: modelData.title
                    meta: modelData.artist
                    seconds: modelData.time
                    art: qv.mpd.artUrl(modelData.file)
                    opacity: 0.7
                    onActivated: qv.mpd.playId(modelData.id)
                }
            }
        }
    }
    // the last 15 % fades out instead of ending at an edge
}
