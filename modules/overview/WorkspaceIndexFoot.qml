pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// WorkspaceIndexFoot — the key hints under the workspace index (sandbox .wsx-foot): mono key, muted label.
Item {
    id: foot
    property real topGap: 24
    readonly property var hints: [
        { k: "↑↓", t: qsTr("select") }, { k: "⇧↑↓", t: qsTr("carry window") }, { k: qsTr("drag"), t: qsTr("move between") },
        { k: "↵", t: qsTr("go") }, { k: qsTr("esc"), t: "" }
    ]
    implicitHeight: foot.topGap + flow.implicitHeight
    Accessible.ignored: true

    Flow {
        id: flow
        y: foot.topGap
        width: foot.width
        spacing: 18
        Repeater {
            model: foot.hints
            Row {
                id: hint
                required property var modelData
                spacing: 6
                Text {
                    anchors.baseline: lbl.baseline
                    text: hint.modelData.k
                    textFormat: Text.PlainText
                    color: Theme.text
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.sizeRead
                }
                Text {
                    id: lbl
                    text: hint.modelData.t
                    textFormat: Text.PlainText
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: Theme.sizeMd
                }
            }
        }
    }
}
