import QtQuick
import qs.services

// RelayReadout — a value that "scans in" when it changes (sandbox .holo): a left-to-right reveal in the second
// accent, then it settles to its own colour. Transform-only (two opposite Translates on a clipping item): no
// re-layout per frame. Static under reduced motion.
Item {
    id: root

    property string text: ""
    property color color: Theme.text
    property color flashColor: Theme.nominal
    property string family: Theme.fontDisplay
    property real pixelSize: Theme.sizeXl
    property int weight: Font.Medium
    property real spacing: 1
    property real maxWidth: -1                 // > 0: elide past this width
    property real p: 1                         // reveal progress 0..1
    property bool _ready: false

    implicitWidth: label.width
    implicitHeight: label.implicitHeight

    Accessible.role: Accessible.StaticText
    Accessible.name: root.text

    onTextChanged: if (_ready && Theme.animMs(420) > 0) scan.restart()
    Component.onCompleted: _ready = true

    SequentialAnimation {
        id: scan
        NumberAnimation { target: root; property: "p"; from: 0; to: 1; duration: Theme.animMs(420); easing.type: Easing.OutCubic }
        PauseAnimation { duration: Theme.animMs(280) }
    }

    Item {
        width: root.width
        height: root.height
        clip: scan.running
        transform: Translate { x: (root.p - 1) * root.width }

        Text {
            id: label
            transform: Translate { x: (1 - root.p) * root.width }
            text: root.text
            width: root.maxWidth > 0 ? Math.min(implicitWidth, root.maxWidth) : implicitWidth
            elide: root.maxWidth > 0 ? Text.ElideRight : Text.ElideNone
            color: scan.running ? root.flashColor : root.color
            font.family: root.family
            font.pixelSize: root.pixelSize
            font.weight: root.weight
            font.letterSpacing: root.spacing
            font.features: Theme.fontFeatures
            Behavior on color { ColorAnimation { duration: Theme.animMs(200) } }
        }
    }
}
