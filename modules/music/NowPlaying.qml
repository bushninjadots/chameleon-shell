import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell.Services.Mpris
import qs.services
import qs.components
import "InkMath.js" as IM

// NowPlaying — Inkform Music's centre column (HANDOVER §3.2): status, title block, Like / Add (MPD sticker /
// stored playlist), seek with the 64-bar spectrum behind it, transport and volume. Reads everything from the host.
ColumnLayout {
    id: np
    required property var host
    readonly property var p: host.player
    readonly property string playlistTrack: host.mpdReady ? host.mpd.currentFile : ""
    spacing: 28

    // status line
    Row {
        spacing: 10
        Rectangle {
            width: 6; height: 6; radius: Theme.radiusSm
            anchors.verticalCenter: parent.verticalCenter
            color: np.p.playing ? Theme.prismPrimary : Theme.textSecondary
            SequentialAnimation on opacity {
                running: np.p.playing && np.host.live && !Theme.reducedMotion
                loops: Animation.Infinite
                onRunningChanged: if (!running) parent.opacity = 1
                NumberAnimation { to: 0.3; duration: Theme.animMs(800) }
                NumberAnimation { to: 1; duration: Theme.animMs(800) }
            }
        }
        Text {
            text: np.host.actionError ? qsTr("[!] MPD ACTION FAILED") : !np.p.hasPlayer ? qsTr("NO PLAYER") : np.p.playing ? qsTr("NOW PLAYING") : qsTr("PAUSED")
            Accessible.description: np.host.actionError
            color: np.host.actionError ? Theme.warningInk : Theme.textSecondary
            font { family: Theme.fontMono; pixelSize: np.host.tLabel; letterSpacing: 1.8 }
        }
    }

    // title block
    ColumnLayout {
        Layout.fillWidth: true
        spacing: Theme.spaceSm
        Text {
            Layout.fillWidth: true
            text: np.p.title
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            color: Theme.text
            font { family: Theme.fontDisplay; pixelSize: np.host.tTitle; weight: Font.DemiBold }
            lineHeight: 1.05
        }
        Text {
            Layout.fillWidth: true
            visible: text !== ""
            text: np.p.artist
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Theme.text
            font { family: Theme.font; pixelSize: np.host.tSub }
        }
        Text {
            Layout.fillWidth: true
            visible: text !== ""
            text: np.p.album
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Theme.textSecondary
            font { family: Theme.font; pixelSize: np.host.tRow }
        }
    }

    // Like / Add
    Row {
        id: acts
        spacing: 10
        Repeater {
            model: [
                { id: "like", icon: "heart", label: qsTr("Like (L)") },
                { id: "add", icon: "plus", label: qsTr("Add to playlist") }
            ]
            Rectangle {
                id: sq
                required property var modelData
                readonly property bool isLike: modelData.id === "like"
                readonly property bool on: isLike ? np.host.mpd.liked : addMenu.visible
                readonly property bool usable: np.playlistTrack !== ""
                width: 54; height: 46; radius: Theme.radiusLg
                color: sqMa.containsMouse && usable ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.05) : "transparent"
                border.width: 1
                border.color: Theme.hairline
                opacity: usable ? 1 : 0.5
                activeFocusOnTab: usable
                Accessible.role: Accessible.Button
                Accessible.name: modelData.label + (usable ? "" : " — " + qsTr("needs MPD"))
                Accessible.checkable: isLike
                Accessible.checked: isLike && np.host.mpd.liked
                Accessible.onPressAction: sq.press()
                Keys.onSpacePressed: e => { sq.press(); e.accepted = true }
                Keys.onReturnPressed: e => { sq.press(); e.accepted = true }
                function press() {
                    if (!usable) return
                    if (isLike) { np.host.mpd.toggleLike(); np.host.kick(0.6) }
                    else if (addMenu.visible) addMenu.close()
                    else { addMenu.track = np.playlistTrack; addMenu.open() }
                }
                scale: sqMa.pressed ? 0.92 : 1
                Behavior on scale { NumberAnimation { duration: Theme.animMs(150); easing.type: Easing.OutCubic } }
                LineIcon {
                    anchors.centerIn: parent
                    width: 18; height: 18
                    name: sq.isLike ? "heart" : (np.host.addedFlash ? "check" : "plus")
                    color: sq.isLike && np.host.mpd.liked ? Theme.nominal : Theme.text
                    fill: sq.isLike && np.host.mpd.liked ? Theme.nominal : "transparent"
                }
                FocusRing { shown: sq.activeFocus; controlRadius: 6 }
                MouseArea { id: sqMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sq.press() }
            }
        }
    }

    // Add picker: stored playlists, plus a new one MPD creates on the first add
    Controls.Popup {
        id: addMenu
        parent: np
        property string track: ""
        readonly property var names: np.host.mpd.storedPlaylists.map(x => x.name).concat([qsTr("Inkform picks")]).filter((v, i, a) => a.indexOf(v) === i)
        y: acts.y + acts.height
        width: Math.min(280, np.width)
        height: Math.min(270, 42 + names.length * 30)
        margins: Theme.spaceLg
        padding: Theme.spaceMd
        focus: true
        closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutside
        onOpened: { addList.currentIndex = 0; addList.forceActiveFocus() }
        background: Rectangle { radius: Theme.radiusLg; color: Theme.surface; border.width: 1; border.color: Theme.hairline }
        contentItem: ColumnLayout {
            Text { text: qsTr("ADD TO"); color: Theme.textSecondary; font { family: Theme.fontMono; pixelSize: np.host.tLabel; letterSpacing: 1.4 } bottomPadding: Theme.spaceSm }
            ListView {
                id: addList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: addMenu.names
                Controls.ScrollBar.vertical: ChameleonScrollBar {}
                Keys.onReturnPressed: currentItem?.pick()
                Keys.onSpacePressed: currentItem?.pick()
                delegate: Rectangle {
                    id: addRow
                    required property string modelData
                    width: addList.width; height: 30; radius: Theme.radiusMd
                    color: arMa.containsMouse || (ListView.isCurrentItem && addList.activeFocus) ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.06) : "transparent"
                    Accessible.role: Accessible.Button
                    Accessible.name: qsTr("Add to %1").arg(modelData)
                    Accessible.onPressAction: pick()
                    function pick() {
                        if (addMenu.track === np.playlistTrack)
                            np.host.mpd.addTo(modelData, addMenu.track, () => np.host.flashAdded())
                        addMenu.close()
                    }
                    Text { anchors.verticalCenter: parent.verticalCenter; x: 8; width: parent.width - 20; elide: Text.ElideRight; text: addRow.modelData; textFormat: Text.PlainText; color: Theme.text; font { family: Theme.font; pixelSize: np.host.tMeta } }
                    MouseArea { id: arMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: addRow.pick() }
                }
            }
        }
    }
    onPlaylistTrackChanged: if (addMenu.visible && addMenu.track !== playlistTrack) addMenu.close()

    // seek: spectrum behind the rail, times under it
    ColumnLayout {
        Layout.fillWidth: true
        spacing: Theme.spaceMd
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 28
            Row {
                id: specRow
                anchors { left: parent.left; right: parent.right; bottom: parent.verticalCenter; bottomMargin: 3 }
                height: 20
                opacity: 0.6
                spacing: Theme.spaceXxs
                Repeater {
                    model: 64
                    Rectangle {
                        required property int index
                        readonly property real v: np.host.spectrum && np.host.spectrum.length ? Number(np.host.spectrum[Math.floor(index / 2)]) || 0 : 0
                        width: (specRow.width - 63 * 2) / 64
                        height: 1 + v * 18
                        anchors.bottom: parent.bottom
                        color: index / 64 < np.host.progress ? Theme.prismPrimary : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.33)
                    }
                }
            }
            MusicSlider {
                id: seek
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                label: qsTr("Seek")
                readOnly: !np.p.canSeek || np.p.length <= 0
                value: np.host.progress
                step: np.p.length > 0 ? 5 / np.p.length : 0.03
                onCommitted: v => np.host.seekTo(v * np.p.length)
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Text { text: IM.fmt(seek.dragging ? seek._dragV * np.p.length : np.host.pos); color: Theme.textSecondary; font { family: Theme.fontMono; pixelSize: np.host.tMeta; features: { "tnum": 1 } } }
            Item { Layout.fillWidth: true }
            Text { text: IM.fmt(np.p.length); color: Theme.textSecondary; font { family: Theme.fontMono; pixelSize: np.host.tMeta; features: { "tnum": 1 } } }
        }
    }

    // transport
    Row {
        Layout.alignment: Qt.AlignHCenter
        spacing: 10
        readonly property bool live: np.p.hasPlayer
        MusicButton { anchors.verticalCenter: parent.verticalCenter; icon: "shuffle"; label: qsTr("Shuffle (S)"); checkable: true; on: np.p.shuffle; enabledState: parent.live; onClicked: np.p.toggleShuffle() }
        MusicButton { anchors.verticalCenter: parent.verticalCenter; icon: "prev"; label: qsTr("Previous (P)"); enabledState: parent.live; onClicked: np.host.previous() }
        MusicButton { anchors.verticalCenter: parent.verticalCenter; icon: "back"; sub: "10"; label: qsTr("Back 10 seconds"); enabledState: parent.live && np.p.canSeek; onClicked: np.host.seekTo(np.host.pos - 10) }
        MusicButton { anchors.verticalCenter: parent.verticalCenter; icon: np.p.playing ? "pause" : "play"; size: 72; ring: true; filled: !np.p.playing; label: np.p.playing ? qsTr("Pause (Space)") : qsTr("Play (Space)"); enabledState: parent.live; onClicked: np.p.togglePlay() }
        MusicButton { anchors.verticalCenter: parent.verticalCenter; icon: "fwd"; sub: "10"; label: qsTr("Forward 10 seconds"); enabledState: parent.live && np.p.canSeek; onClicked: np.host.seekTo(np.host.pos + 10) }
        MusicButton { anchors.verticalCenter: parent.verticalCenter; icon: "next"; label: qsTr("Next (N)"); enabledState: parent.live; onClicked: { np.p.next(); np.host.kick(0.8) } }
        MusicButton {
            anchors.verticalCenter: parent.verticalCenter
            icon: np.p.loopStatus === MprisLoopState.Track ? "repeatOne" : "repeat"
            label: np.p.loopStatus === MprisLoopState.Track ? qsTr("Repeat one (R)") : np.p.loopStatus === MprisLoopState.Playlist ? qsTr("Repeat all (R)") : qsTr("Repeat off (R)")
            checkable: true
            on: np.p.loopStatus !== MprisLoopState.None
            enabledState: parent.live
            onClicked: np.p.cycleLoop()
        }
    }

    // volume
    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.spaceLg
        MusicButton { icon: np.host.audio.muted ? "volMute" : "vol"; size: 36; label: qsTr("Mute (M)"); checkable: true; on: np.host.audio.muted; onClicked: np.host.audio.toggleMute() }
        MusicSlider {
            Layout.fillWidth: true
            label: qsTr("Volume")
            fillColor: Theme.prismPrimary
            value: np.host.audio.volume
            onMoved: v => { if (np.host.audio.muted) np.host.audio.toggleMute(); np.host.audio.setVolume(v) }
        }
        Text { text: Math.round(np.host.audio.volume * 100) + "%"; color: Theme.textSecondary; font { family: Theme.fontMono; pixelSize: np.host.tMeta; features: { "tnum": 1 } } }
    }
}
