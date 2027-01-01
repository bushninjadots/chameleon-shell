import QtQuick
import qs.services

// VisShapeChoice — one row of the Shape panel with a few named choices. The first is the default, saved as nothing.
Item {
    id: choice
    required property var host           // VisShapePanel
    required property string key
    required property string label
    required property var options        // [{ v, t }]
    implicitHeight: 22
    width: parent ? parent.width : 0
    Text { anchors.verticalCenter: parent.verticalCenter; text: choice.label; color: Theme.textSecondary
           font.family: Theme.font; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold; font.letterSpacing: 0.8 }
    Row {
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        spacing: 4
        Repeater {
            model: choice.options
            VisShapeChip {
                id: opt
                required property var modelData
                required property int index
                text: opt.modelData.t
                on: String(choice.host.wd[choice.key] || choice.options[0].v) === opt.modelData.v
                onHit: { const p = {}; p[choice.key] = opt.index ? opt.modelData.v : null; choice.host.put(p) }
            }
        }
    }
}
