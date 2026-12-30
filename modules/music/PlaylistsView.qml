import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "InkMath.js" as IM

// PlaylistsView — MPD playlists (HANDOVER §3.4): a two-column grid of square covers (first track's art, bottom
// gradient, name + count, a play badge that rises in on hover/focus). A card opens the detail in the same tab:
// "‹ All playlists", 112 px cover, Play all (replaces the queue and switches to Queue), numbered rows.
Item {
    id: pv
    required property var host
    readonly property var mpd: host.mpd
    property string openName: ""
    property var detail: null           // { total, tracks }

    function open(name) { openName = name; detail = null; mpd.playlist(name, r => { if (pv.openName === name) pv.detail = r }) }
    function playAll(name) { mpd.loadPlay(name); host.setTab(1) }

    ViewHeader {
        id: hdr
        width: parent.width
        host: pv.host
        label: qsTr("Your playlists")
        meta: pv.host.mpdReady ? qsTr("%1 saved").arg(pv.mpd.playlists.length) : ""
    }
    Text {
        visible: !pv.host.mpdReady || pv.mpd.playlists.length === 0
        anchors { top: hdr.bottom; topMargin: 40; left: parent.left; right: parent.right }
        wrapMode: Text.Wrap
        text: !pv.host.mpdReady ? qsTr("Playlists come from MPD.") : qsTr("No playlists yet. Add a track with + to start one.")
        color: pv.host.soft
        font { family: Theme.font; pixelSize: pv.host.tRow }
    }

    // grid
    Flickable {
        id: grid
        visible: pv.host.mpdReady && pv.openName === ""
        anchors { left: parent.left; right: parent.right; top: hdr.bottom; topMargin: 12; bottom: parent.bottom }
        contentHeight: flow.height + 80
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Flow {
            id: flow
            width: grid.width
            spacing: 16
            Repeater {
                model: pv.mpd.playlists
                Item {
                    id: card
                    required property var modelData
                    readonly property bool hot: cMa.containsMouse || activeFocus
                    width: (flow.width - 16) / 2
                    height: width
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: qsTr("%1, %2").arg(modelData.name).arg(IM.songs(modelData.count))
                    Accessible.onPressAction: pv.open(modelData.name)
                    Keys.onReturnPressed: pv.open(modelData.name)
                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.corner(10)
                        color: pv.host.sheet
                        clip: true
                        LineIcon { anchors.centerIn: parent; visible: cImg.status !== Image.Ready; width: 28; height: 28; name: "note"; color: pv.host.soft }
                        Image { id: cImg; anchors.fill: parent; source: pv.mpd.artUrl(card.modelData.first); sourceSize: Qt.size(320, 320); fillMode: Image.PreserveAspectCrop; asynchronous: true }
                        Rectangle {
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                            height: parent.height * 0.55
                            gradient: Gradient {
                                GradientStop { position: 0; color: Qt.alpha(pv.host.ground, 0) }
                                GradientStop { position: 1; color: Qt.alpha(pv.host.ground, 0.85) }
                            }
                        }
                        Column {
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 12 }
                            Text { width: parent.width; text: card.modelData.name.replace(/\.m3u8?$/i, ""); textFormat: Text.PlainText; elide: Text.ElideRight; color: pv.host.ink; font { family: Theme.font; pixelSize: pv.host.tRow; weight: Font.DemiBold } }
                            Text { text: IM.songs(card.modelData.count); color: pv.host.soft; font { family: Theme.font; pixelSize: pv.host.tMeta; features: { "tnum": 1 } } }
                        }
                    }
                    MusicButton {
                        host: pv.host
                        anchors { right: parent.right; top: parent.top; margins: 10 }
                        size: 40
                        icon: "play"
                        filled: true
                        label: qsTr("Play %1").arg(card.modelData.name)
                        opacity: card.hot ? 1 : 0
                        transform: Translate { y: card.hot ? 0 : 6; Behavior on y { enabled: !Theme.reducedMotion; NumberAnimation { duration: Theme.animMs(250); easing.type: Easing.OutCubic } } }
                        Behavior on opacity { enabled: !Theme.reducedMotion; NumberAnimation { duration: Theme.animMs(250) } }
                        Rectangle { anchors.fill: parent; z: -1; radius: width / 2; color: pv.host.ground }
                        onClicked: pv.playAll(card.modelData.name)
                    }
                    FocusRing { shown: card.activeFocus; controlRadius: Theme.corner(10) }
                    MouseArea { id: cMa; anchors.fill: parent; z: -1; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pv.open(card.modelData.name) }
                }
            }
        }
    }

    // detail
    Flickable {
        id: det
        visible: pv.openName !== ""
        anchors { left: parent.left; right: parent.right; top: hdr.bottom; topMargin: 10; bottom: parent.bottom }
        contentHeight: dCol.height + 80
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: dCol
            width: det.width
            spacing: 6
            Text {
                id: backTxt
                text: qsTr("‹ All playlists")
                color: bMa.containsMouse || activeFocus ? pv.host.ink : pv.host.soft
                font { family: Theme.font; pixelSize: pv.host.tMeta }
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("All playlists")
                Keys.onReturnPressed: pv.openName = ""
                FocusRing { shown: backTxt.activeFocus }
                MouseArea { id: bMa; anchors { fill: parent; margins: -6 } hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pv.openName = "" }
            }
            RowLayout {
                width: dCol.width
                spacing: 16
                Rectangle {
                    Layout.preferredWidth: 112; Layout.preferredHeight: 112
                    radius: Theme.corner(10); color: pv.host.sheet; clip: true
                    readonly property var pl: pv.mpd.playlists.find(p => p.name === pv.openName)
                    LineIcon { anchors.centerIn: parent; visible: dImg.status !== Image.Ready; width: 22; height: 22; name: "note"; color: pv.host.soft }
                    Image { id: dImg; anchors.fill: parent; source: parent.pl ? pv.mpd.artUrl(parent.pl.first) : ""; sourceSize: Qt.size(224, 224); fillMode: Image.PreserveAspectCrop; asynchronous: true }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Text { Layout.fillWidth: true; text: pv.openName.replace(/\.m3u8?$/i, ""); textFormat: Text.PlainText; elide: Text.ElideRight; color: pv.host.ink; font { family: Theme.fontDisplay; pixelSize: pv.host.tSub; weight: Font.DemiBold } }
                    Text { text: pv.detail ? IM.songs(pv.detail.total) : qsTr("Loading…"); color: pv.host.soft; font { family: Theme.font; pixelSize: pv.host.tMeta } }
                    Rectangle {
                        id: pill
                        Layout.topMargin: 4
                        Layout.preferredWidth: pillTxt.implicitWidth + 28; Layout.preferredHeight: 30; radius: 15
                        color: "transparent"
                        border.width: 1.5
                        border.color: pv.host.accent
                        activeFocusOnTab: true
                        Accessible.role: Accessible.Button
                        Accessible.name: qsTr("Play all — replaces the queue")
                        Keys.onReturnPressed: pv.playAll(pv.openName)
                        Text { id: pillTxt; anchors.centerIn: parent; text: qsTr("Play all"); color: pv.host.ink; font { family: Theme.font; pixelSize: pv.host.tMeta; weight: Font.DemiBold } }
                        FocusRing { shown: pill.activeFocus; controlRadius: 15 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pv.playAll(pv.openName) }
                    }
                }
            }
            Item { width: 1; height: 8 }
            Repeater {
                model: pv.detail ? pv.detail.tracks : []
                TrackRow {
                    required property var modelData
                    required property int index
                    width: dCol.width
                    host: pv.host
                    showArt: false
                    num: String(index + 1).padStart(2, "0")
                    title: modelData.title
                    meta: modelData.artist
                    seconds: modelData.time
                    current: modelData.file === pv.mpd.currentFile
                    onActivated: pv.mpd.playFile(modelData.file)
                }
            }
            Text {
                visible: !!pv.detail && pv.detail.total > pv.detail.tracks.length
                topPadding: 6
                text: qsTr("+ %1 more. Play all puts them in the queue.").arg(pv.detail ? pv.detail.total - pv.detail.tracks.length : 0)
                color: pv.host.soft
                font { family: Theme.font; pixelSize: pv.host.tMeta }
            }
        }
    }
}
