import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "InkMath.js" as IM

// TrackRow — one track line in Inkform Music's Queue / Playlist / Album views: number (a grip on hover when
// reorderable), 44 px art, title + artist, duration. Hover adds a 4 % wash; the current track's title is Theme.signal.
Item {
    id: row
    required property var host
    property string num: ""
    property string title: ""
    property string meta: ""
    property real seconds: 0
    property string art: ""
    property bool current: false
    property bool reorderable: false
    property bool showArt: true
    readonly property bool hovered: ma.containsMouse || gripMa.containsMouse
    readonly property alias gripArea: gripMa
    signal activated()

    height: 56
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: row.title + (row.meta ? " — " + row.meta : "")
    Accessible.onPressAction: row.activated()
    Keys.onReturnPressed: row.activated()

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusLg
        color: row.hovered || row.activeFocus ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04) : "transparent"
    }
    RowLayout {
        anchors { fill: parent; leftMargin: Theme.spaceSm; rightMargin: Theme.spaceMd }
        spacing: Theme.spaceLg
        Item {
            Layout.preferredWidth: 24
            Layout.fillHeight: true
            Text {
                anchors.centerIn: parent
                visible: !(row.reorderable && row.hovered)
                text: row.num
                color: row.current ? Theme.signalInk : Theme.muted
                font { family: Theme.fontMono; pixelSize: row.host.tMeta; features: { "tnum": 1 } }
            }
            LineIcon { anchors.centerIn: parent; visible: row.reorderable && row.hovered; width: 14; height: 14; name: "grip"; color: Theme.textSecondary }
            MouseArea { id: gripMa; anchors.fill: parent; enabled: row.reorderable; hoverEnabled: true; cursorShape: Qt.SizeVerCursor; preventStealing: true }
        }
        Rectangle {
            visible: row.showArt
            Layout.preferredWidth: 44
            Layout.preferredHeight: 44
            radius: Theme.radiusMd
            color: Theme.surface
            clip: true
            LineIcon { anchors.centerIn: parent; visible: artImg.status !== Image.Ready; width: 14; height: 14; name: "note"; color: Theme.muted }
            Image { id: artImg; anchors.fill: parent; source: row.art; sourceSize: Qt.size(88, 88); fillMode: Image.PreserveAspectCrop; asynchronous: true }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Theme.spaceXxs
            Text { Layout.fillWidth: true; text: row.title; textFormat: Text.PlainText; elide: Text.ElideRight; color: row.current ? Theme.signalInk : Theme.text; font { family: Theme.font; pixelSize: row.host.tRow; weight: row.current ? Font.DemiBold : Font.Normal } }
            Text { Layout.fillWidth: true; visible: text !== ""; text: row.meta; textFormat: Text.PlainText; elide: Text.ElideRight; color: Theme.textSecondary; font { family: Theme.font; pixelSize: row.host.tMeta } }
        }
        Text { visible: row.seconds > 0; text: IM.fmt(row.seconds); color: Theme.textSecondary; font { family: Theme.fontMono; pixelSize: row.host.tMeta; features: { "tnum": 1 } } }
    }
    FocusRing { shown: row.activeFocus; controlRadius: 6 }
    MouseArea { id: ma; anchors { fill: parent; leftMargin: 36 } hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: row.activated() }
}
