pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// lifted from ConnectionsDrawer.qml (was inline component SectionHeader)
// The meta text is capped at 55% of the header's width. The header's own size must not depend on that cap: as a bare
// RowLayout it did, so a parent row that resized it re-ran its layout until Qt gave up ("Detected recursive rearrange").
Item {
    id: sh
    property string title: ""
    property string meta: ""
    implicitWidth: titleLabel.implicitWidth + row.spacing + (metaLabel.visible ? row.spacing + Math.min(60, metaLabel.implicitWidth) : 0)
    implicitHeight: row.implicitHeight
    Layout.fillWidth: true
    Layout.minimumWidth: implicitWidth
    RowLayout {
        id: row
        anchors.fill: parent
        ConnLabel { id: titleLabel; text: sh.title; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        Item { Layout.fillWidth: true }
        ConnLabel { id: metaLabel; visible: sh.meta.length > 0; text: sh.meta; color: Theme.muted; font.pixelSize: Theme.sizeRead; font.weight: Font.Medium; elide: Text.ElideRight; Layout.maximumWidth: Math.max(60, Math.round(sh.width * 0.55)) }
    }
}
