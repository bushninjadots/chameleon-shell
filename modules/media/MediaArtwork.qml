import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

Rectangle {
    id: art

    property string playerName: ""
    Accessible.name: playerName ? playerName + " artwork" : "Track artwork"
    property url source
    property bool record: false
    readonly property bool ready: cover.status === Image.Ready
    readonly property string requested: visible ? MprisService.artworkUrl(source) : ""
    property string loaded: ""
    property string dataUrl: ""

    implicitWidth: 24
    implicitHeight: 24
    radius: record ? Math.min(width, height) / 2 : 0
    color: Theme.elevated
    clip: true

    onRequestedChanged: {
        dataUrl = ""
        loaded = ""
        fetchArtwork()
    }

    function fetchArtwork() {
        if (!requested || probe.running || loaded === requested) return
        loaded = requested
        probe.requestUrl = requested
        probe.command = [Quickshell.shellDir + "/tools/media-artwork.py", requested]
        probe.running = true
    }

    Process {
        id: probe
        property string requestUrl: ""
        stdout: StdioCollector {
            onStreamFinished: if (probe.requestUrl === art.requested)
                art.dataUrl = text.trim()
        }
        onExited: Qt.callLater(art.fetchArtwork)
    }

    Image {
        id: cover
        anchors.fill: parent
        source: art.dataUrl
        fillMode: Image.PreserveAspectCrop
        visible: art.ready
    }

    Item {
        visible: !art.ready
        anchors.centerIn: parent
        width: Math.round(Math.min(art.width, art.height) * 0.7)
        height: width

        Rectangle { anchors.fill: parent; radius: width / 2; color: Theme.surface; border.color: Theme.hairline }
        Rectangle { anchors.fill: parent; anchors.margins: Math.round(parent.width / 5); radius: width / 2; color: "transparent"; border.color: Theme.hairline }
        Rectangle { anchors.centerIn: parent; width: Math.max(2, Math.round(parent.width / 7)); height: width; radius: width / 2; color: Theme.textSecondary }
    }

    Rectangle { anchors.fill: parent; radius: art.radius; color: "transparent"; border.color: Theme.hairline }
}
