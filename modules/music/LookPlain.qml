import QtQuick
import qs.services
import qs.components

// LookPlain — what the player shows when the shell draws without a graphics card: the cover, still.
Item {
    id: look
    required property var host
    readonly property bool fast: false
    function tick(dt) { }
    readonly property real size: host.shape.wide ? Math.min(host.shape.x * 0.72, height * 0.66) : Math.min(width * 0.6, host.shape.title * 0.84)
    Rectangle {
        width: look.size; height: look.size
        x: ((look.host.shape.wide ? look.host.shape.x : look.width) - width) / 2
        y: look.host.shape.wide ? (look.height - height) / 2 : look.host.shape.title * 0.08
        color: look.host.sheet
        LineIcon { anchors.centerIn: parent; width: parent.width / 5; height: width; name: "note"; color: look.host.soft }
        Image { anchors.fill: parent; source: look.host.artUrl; sourceSize: Qt.size(900, 900); fillMode: Image.PreserveAspectCrop; asynchronous: true }
    }
}
