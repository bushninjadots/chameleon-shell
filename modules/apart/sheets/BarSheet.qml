pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import qs.modules.apart.hands

// BarSheet — the screen frame and every bar that is on, with what each one holds.
Item {
    id: root
    property var sheet: null
    readonly property real rim: ShellState.bezelWidth
    readonly property string style: (ShellState.layout || {}).barStyle || "classic"

    Rectangle {
        anchors.fill: parent
        visible: root.rim > 0
        color: "transparent"; antialiasing: true
        border.width: root.rim; border.color: Qt.alpha(Theme.base, Number((ShellState.geometry.bezel || {}).opacity ?? 1))
    }
    readonly property var carry: hands.item ? hands.item.carry : null
    Repeater {
        id: bars
        model: ["top", "bottom"]
        MiniBar { required property string modelData; carry: root.carry; barId: modelData; stageW: root.width; stageH: root.height; want: root.sheet && root.sheet.mine ? 1.7 : 1 }
    }
    Repeater {
        id: rails
        model: ["left", "right"]
        MiniRail { required property string modelData; carry: root.carry; barId: modelData; stageW: root.width; stageH: root.height }
    }
    Loader {
        id: hands
        anchors.fill: parent
        active: root.sheet !== null && root.sheet.mine
        sourceComponent: BarHands { sheet: root.sheet; bars: [{ id: "top", item: bars.itemAt(0) }, { id: "bottom", item: bars.itemAt(1) }, { id: "left", item: rails.itemAt(0) }, { id: "right", item: rails.itemAt(1) }] }
    }
}
