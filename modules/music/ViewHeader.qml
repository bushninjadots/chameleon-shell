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
        Text { text: vh.label.toUpperCase(); color: Theme.textSecondary; font { family: Theme.fontMono; pixelSize: vh.host.tLabel; letterSpacing: 1.6 } }
        Item { Layout.fillWidth: true }
        Text { text: vh.meta; textFormat: Text.PlainText; elide: Text.ElideLeft; Layout.maximumWidth: vh.width * 0.6; color: Theme.textSecondary; font { family: Theme.font; pixelSize: vh.host.tMeta } }
    }
}
