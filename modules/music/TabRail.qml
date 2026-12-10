import QtQuick
import QtQuick.Shapes
import qs.services
import qs.components

// TabRail — Inkform Music's borderless tab row (HANDOVER §3.3): text tabs 30 px apart over a hairline that fades to
// the right, and a hand-drawn brush underline that slides (x) and stretches (xScale) to the active tab. Roving focus:
// only the active tab is in the Tab order; ← / → move between tabs.
Item {
    id: rail
    required property var host
    property var tabs: [qsTr("Lyrics"), qsTr("Queue"), qsTr("Playlists"), qsTr("Album"), qsTr("Artist")]
    readonly property Item activeLabel: rep.count > host.tab ? rep.itemAt(host.tab) : null
    implicitHeight: 40

    Row {
        id: row
        spacing: 24
        Repeater {
            id: rep
            model: rail.tabs
            Text {
                id: tabTxt
                required property string modelData
                required property int index
                readonly property bool on: rail.host.tab === index
                text: modelData
                color: on ? Theme.signalInk : (tabMa.containsMouse || activeFocus ? Theme.text : Theme.textSecondary)
                font { family: Theme.font; pixelSize: rail.host.tRow; weight: on ? Font.DemiBold : Font.Normal }
                Behavior on color { ColorAnimation { duration: Theme.animMs(200) } }
                activeFocusOnTab: on
                Accessible.role: Accessible.PageTab
                Accessible.name: modelData
                Accessible.selected: on
                Accessible.onPressAction: rail.host.setTab(index)
                Keys.onLeftPressed: e => { rail.host.setTab((index + rail.tabs.length - 1) % rail.tabs.length); rep.itemAt(rail.host.tab).forceActiveFocus(); e.accepted = true }
                Keys.onRightPressed: e => { rail.host.setTab((index + 1) % rail.tabs.length); rep.itemAt(rail.host.tab).forceActiveFocus(); e.accepted = true }
                FocusRing { shown: tabTxt.activeFocus; controlRadius: 3 }
                MouseArea { id: tabMa; anchors { fill: parent; margins: -8 } hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: rail.host.setTab(tabTxt.index) }
            }
        }
    }

    // brush underline: 100×6 path stretched to the label width + 4 px each side
    Item {
        id: brush
        y: row.height + 4
        width: 100
        height: 6
        x: rail.activeLabel ? rail.activeLabel.x - 4 : 0
        Behavior on x { enabled: !Theme.reducedMotion; NumberAnimation { duration: Theme.animMs(400); easing.type: Easing.OutCubic } }
        transform: Scale {
            id: stretch
            xScale: rail.activeLabel ? (rail.activeLabel.width + 8) / 100 : 1
            Behavior on xScale { enabled: !Theme.reducedMotion; NumberAnimation { duration: Theme.animMs(400); easing.type: Easing.OutCubic } }
        }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "transparent"
                fillColor: Theme.signal
                PathSvg { path: "M0 4C20 1 40 5 60 2.5S90 3 100 4.5L98 5C70 4 50 6 30 4.5S8 6 0 4z" }
            }
        }
    }

    Rectangle {
        anchors { left: parent.left; right: parent.right; top: brush.bottom; topMargin: Theme.spaceSm }
        height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Theme.hairline }
            GradientStop { position: 0.7; color: Theme.hairline }
            GradientStop { position: 1.0; color: Qt.rgba(Theme.hairline.r, Theme.hairline.g, Theme.hairline.b, 0) }
        }
    }
}
