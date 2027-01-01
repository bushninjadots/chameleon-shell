import QtQuick
import Quickshell
import qs.services

// BarTipWindow — BarTip's own window, for hosts too small to show a hint inside themselves. It never takes the pointer.
PopupWindow {
    id: win
    property Item owner: null      // a Module; not by its type, which needs this file
    required property Item target
    property string text: ""
    readonly property var bar: owner ? owner.bar : null
    readonly property bool isRight: Boolean(bar && bar.isRight)
    readonly property int side: bar && bar.vertical ? (isRight ? Edges.Left : Edges.Right) : bar && bar.isBottom ? Edges.Top : Edges.Bottom

    readonly property point at: target.mapToItem(null, 0, 0)   // a hint lives for one hover, so once is enough

    visible: true
    color: "transparent"
    mask: Region {}
    anchor.window: target.QsWindow.window
    anchor.rect.x: Math.round(at.x)
    anchor.rect.y: Math.round(at.y)
    anchor.rect.width: target.width
    anchor.rect.height: target.height
    anchor.edges: side
    anchor.gravity: side
    readonly property real gap: 12   // kept inside the window, as clear space around the hint
    implicitWidth: Math.ceil(label.width) + 16 + gap * 2
    implicitHeight: Math.ceil(label.height) + 8 + gap * 2

    Rectangle {
        anchors.fill: parent; anchors.margins: win.gap
        radius: Theme.corner(3)
        color: Theme.elevated
        border { width: 1; color: Theme.outline }
        Text {
            id: label
            anchors.centerIn: parent
            width: Math.min(implicitWidth, 320)
            text: win.text
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            color: Theme.text
            font { family: Theme.font; pixelSize: Theme.sizeMd; features: Theme.fontFeatures }
        }
    }
}
