import QtQuick
import QtQuick.Layouts
import qs.services

// ViewHeader — the label / meta row every Inkform Music view starts with (topPadding spaces sections in a Column).
Item {
    id: vh
    required property var host
    property string label: ""
    property string meta: ""
    property real topPadding: 0
    implicitHeight: topPadding + row.implicitHeight
    height: implicitHeight
    RowLayout {
        id: row
        y: vh.topPadding
        width: vh.width
        Text { text: vh.label; color: vh.host.soft; font { family: Theme.font; pixelSize: vh.host.tMeta; weight: Font.Medium } }
        Item { Layout.fillWidth: true }
        Text { text: vh.meta; textFormat: Text.PlainText; elide: Text.ElideLeft; Layout.maximumWidth: vh.width * 0.6; color: vh.host.soft; font { family: Theme.font; pixelSize: vh.host.tMeta } }
    }
}
