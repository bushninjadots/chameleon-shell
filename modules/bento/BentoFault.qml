import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services

RowLayout {
    id: fault
    property string message: ""
    visible: message.length > 0
    Layout.fillWidth: true
    spacing: Theme.spaceSm
    HazardBar { variant: "warning"; Layout.preferredWidth: 18; Layout.preferredHeight: 8 }
    BentoLabel {
        Layout.fillWidth: true
        text: "[!] " + fault.message
        color: Theme.warningInk
        font.pixelSize: Theme.sizeMd
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
}
