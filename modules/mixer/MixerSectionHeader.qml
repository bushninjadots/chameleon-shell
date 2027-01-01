pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// lifted from MixerDrawer.qml (was inline component SectionHeader)
RowLayout {
    id: sh
    property string title: ""
    property string meta: ""
    Layout.fillWidth: true
    MixerLabel { text: sh.title; color: Theme.signal; font.pixelSize: Theme.sizeRead }
    Item { Layout.fillWidth: true }
    MixerLabel { visible: sh.meta.length > 0; text: sh.meta; color: Theme.muted; font.pixelSize: Theme.sizeRead; font.weight: Font.Medium }
}
