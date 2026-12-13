pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// lifted from ConnectionsDrawer.qml (was inline component SectionHeader)
RowLayout {
    id: sh
    property string title: ""
    property string meta: ""
    Layout.fillWidth: true
    ConnLabel { text: sh.title; color: Theme.signal; font.pixelSize: Theme.sizeXs }
    Item { Layout.fillWidth: true }
    ConnLabel { visible: sh.meta.length > 0; text: sh.meta; color: Theme.muted; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium; elide: Text.ElideRight; Layout.maximumWidth: Math.max(60, Math.round(sh.width * 0.55)) }
}
