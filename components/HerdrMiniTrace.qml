import QtQuick
import qs.services

// 12 × 5-minute buckets of the last hour (Figma Herdr/MiniTrace, 35×12).
// needs = signal (full height), working = nominal (2/3), quiet = muted stub.
Row {
    id: root
    property var buckets: []
    spacing: 1
    height: 12
    Accessible.role: Accessible.Chart
    Accessible.name: qsTr("Agent activity, last hour")

    Repeater {
        model: root.buckets
        delegate: Item {
            id: cell
            required property string modelData
            width: 2
            height: 12
            Rectangle {
                width: 2
                anchors.bottom: parent.bottom
                height: cell.modelData === "needs" ? 12 : cell.modelData === "working" ? 8 : 3
                color: cell.modelData === "needs" ? Theme.signal : cell.modelData === "working" ? Theme.nominal : Theme.muted
                opacity: cell.modelData === "quiet" ? 0.7 : 1
            }
        }
    }
}
