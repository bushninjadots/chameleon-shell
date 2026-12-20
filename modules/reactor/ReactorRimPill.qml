import QtQuick
import qs.services

// ReactorRimPill — the smoked pill the two rim buttons (ReactorDialSwitch: face switch + ⚙) sit in, spanning their
// centres and turned to the angle between them; fades with the first content slot like the buttons.
Rectangle {
    id: pill
    required property var host
    required property Item a
    required property Item b
    readonly property real ax: pill.a.x + 12
    readonly property real ay: pill.a.y + 12
    readonly property real bx: pill.b.x + 12
    readonly property real by: pill.b.y + 12
    width: Math.hypot(pill.bx - pill.ax, pill.by - pill.ay) + 32
    height: 32
    radius: 16
    x: (pill.ax + pill.bx) / 2 - width / 2
    y: (pill.ay + pill.by) / 2 - height / 2
    rotation: Math.atan2(pill.by - pill.ay, pill.bx - pill.ax) * 180 / Math.PI
    visible: pill.a.visible
    opacity: pill.host.c0
    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.88)
    border.width: 1
    border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
    Accessible.ignored: true
}
