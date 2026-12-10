import QtQuick
import qs.services
import Quickshell.Widgets
import qs.components

// AlbumDisc — one discography entry in the Artist tab: round cover that turns 40° on hover, title, year. Albums you
// have locally play on click; the rest are dimmed and say so. The playing album's title is Theme.signal.
Item {
    id: d
    required property var host
    property string title: ""
    property string sub: ""
    property string cover: ""
    property var mine: null
    property bool playing: false
    readonly property bool hot: ma.containsMouse || activeFocus
    signal picked()

    height: width + 54
    opacity: mine ? 1 : 0.55
    activeFocusOnTab: !!mine
    Accessible.role: Accessible.Button
    Accessible.name: mine ? qsTr("Play %1").arg(title) : qsTr("%1, not in your library").arg(title)
    Accessible.onPressAction: if (d.mine) d.picked()
    Keys.onReturnPressed: if (d.mine) d.picked()

    ClippingRectangle {
        id: disc
        width: parent.width; height: width; radius: width / 2
        color: Theme.surface
        border.width: d.playing ? 2 : 0
        border.color: Theme.signal
        LineIcon { anchors.centerIn: parent; visible: img.status !== Image.Ready; width: 22; height: 22; name: "record"; color: Theme.muted }
        Image {
            id: img
            anchors { fill: parent; margins: d.playing ? 2 : 0 }
            source: d.cover
            sourceSize: Qt.size(250, 250)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            rotation: d.hot ? 40 : 0
            Behavior on rotation { enabled: !Theme.reducedMotion; NumberAnimation { duration: Theme.animMs(1200); easing.type: Easing.OutCubic } }
        }
        Rectangle { anchors.centerIn: parent; width: parent.width * 0.16; height: width; radius: width / 2; color: Theme.base }
    }
    Column {
        anchors { left: parent.left; right: parent.right; top: disc.bottom; topMargin: Theme.spaceMd }
        Text { width: parent.width; text: d.title; textFormat: Text.PlainText; elide: Text.ElideRight; color: d.playing ? Theme.signalInk : Theme.text; font { family: Theme.font; pixelSize: d.host.tRow; weight: d.playing ? Font.DemiBold : Font.Normal } }
        Text { width: parent.width; text: d.sub; textFormat: Text.PlainText; elide: Text.ElideRight; color: Theme.textSecondary; font { family: Theme.font; pixelSize: d.host.tMeta } }
    }
    FocusRing { shown: d.activeFocus; controlRadius: d.width / 2 }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: d.mine ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: if (d.mine) d.picked() }
}
