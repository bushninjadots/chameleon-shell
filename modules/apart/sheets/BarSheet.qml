pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import qs.modules.apart.hands

// BarSheet — the screen frame and every bar that is on, with what each one holds.
Item {
    id: root
    property var sheet: null
    readonly property point closeAt: Qt.point(0, 0)          // the corner of the frame, its line and the start of the bar
    readonly property string output: sheet ? sheet.stage.panel.outputName : ""

    FramePicture { anchors.fill: parent; output: root.output; px: root.sheet ? root.sheet.px : 1
        plays: Ui.frameLives && root.sheet !== null && root.sheet.mine && root.sheet.stage.section === "frame" }
    readonly property var carry: hands.item ? hands.item.carry : null
    Repeater {
        id: bars
        model: ["top", "bottom"]
        MiniBar { required property string modelData; carry: root.carry; output: root.output; barId: modelData; stageW: root.width; stageH: root.height; want: root.sheet && root.sheet.mine ? 1.7 : 1 }
    }
    Repeater {
        id: rails
        model: ["left", "right"]
        MiniRail { required property string modelData; output: root.output; roof: { const t = bars.itemAt(0); return t && t.visible ? t.y + t.height * t.grow + 6 : 0 } carry: root.carry; barId: modelData; stageW: root.width; stageH: root.height }
    }
    Repeater {
        id: corners
        model: ["tl", "tr", "bl", "br"]
        MiniCorner { required property string modelData; cornerId: modelData; output: root.output; carry: root.carry; stageW: root.width; stageH: root.height }
    }
    Loader {
        id: hands
        anchors.fill: parent
        active: root.sheet !== null && root.sheet.mine
        sourceComponent: BarHands { sheet: root.sheet; bars: [{ id: "top", item: bars.itemAt(0) }, { id: "bottom", item: bars.itemAt(1) }, { id: "left", item: rails.itemAt(0) }, { id: "right", item: rails.itemAt(1) }] }
    }
}
