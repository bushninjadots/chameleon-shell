import QtQuick
import qs.services
import qs.components

// HubFault — a fault line inside a hub panel: warning stripes + "[!]" text (Theme.warning is faults only).
// Hidden while message is empty.
Item {
    id: fault
    property string message: ""
    visible: fault.message.length > 0
    implicitHeight: visible ? Math.max(18, txt.implicitHeight + 6) : 0

    HazardBar {
        y: 5
        width: 18; height: 8
        variant: "warning"
    }
    HubText {
        id: txt
        x: 26; y: 2
        width: fault.width - 26
        text: "[!] " + fault.message
        color: Theme.warning
        font.pixelSize: Theme.sizeMd
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
}
