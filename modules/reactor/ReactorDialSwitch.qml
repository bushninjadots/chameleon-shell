import QtQuick
import qs.services
import qs.components

// ReactorDialSwitch — a round button on the dial's rim while the bar is out: HUD dial ⇄ the album as a record
// (layout.reactor.dial), or (settings: true) ⚙ CUSTOMIZE, which opens the shelf's settings page. Both fade with the
// first content slot.
Rectangle {
    id: sw
    required property var host
    property bool settings: false
    readonly property bool vinyl: sw.host.dialStyle === "vinyl"
    readonly property bool lit: sw.settings && sw.host.shelfKind === "customize"
    function flip() {
        if (sw.settings) sw.host.shelfKind === "customize" ? sw.host.closeShelf() : sw.host.openShelf("customize")
        else ShellState.set("layout", "reactor.dial", sw.vinyl ? "hud" : "vinyl")
    }
    // on the rim, on the side away from the screen edge: the two sit side by side around 60° in one pill (R-2), spread
    // by whatever angle puts their centres 30 px apart at this rim radius
    readonly property real rimR: sw.host.r0 * 1.5
    readonly property real spread: Math.asin(Math.min(1, 15 / Math.max(15, sw.rimR)))
    readonly property real ang: 60 * Math.PI / 180 + (sw.settings ? sw.spread : -sw.spread)
    x: sw.host.cx + (sw.host.atLeft ? 1 : -1) * Math.cos(sw.ang) * sw.host.r0 * 1.5 - 12
    y: sw.host.cy + (sw.host.atTop ? 1 : -1) * Math.sin(sw.ang) * sw.host.r0 * 1.5 - 12
    width: sw.host.c0 > 0.02 ? 24 : 0
    height: 24
    radius: Theme.radiusXxl
    opacity: sw.host.c0
    visible: sw.host.c0 > 0.02
    color: sw.lit ? Theme.signal : switchArea.containsMouse ? Theme.elevated : Theme.surface
    border.width: 1
    border.color: sw.activeFocus ? Theme.signal : Theme.hairline
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: sw.settings ? qsTr("Customize the music bar") : sw.vinyl ? qsTr("Show the reactor dial") : qsTr("Show the album as a record")
    Accessible.onPressAction: sw.flip()
    Keys.onSpacePressed: sw.flip()
    Keys.onReturnPressed: sw.flip()
    Text {
        visible: sw.settings
        anchors.centerIn: parent
        text: "⚙"
        color: sw.lit ? Theme.base : switchArea.containsMouse ? Theme.text : Theme.textSecondary
        font.pixelSize: Theme.sizeLg
    }
    Rectangle {                                      // icon: a record (or the dial's ring when the record is up)
        visible: !sw.settings
        anchors.centerIn: parent
        width: 14; height: 14; radius: 7
        color: sw.vinyl ? "transparent" : Theme.textSecondary
        border.width: sw.vinyl ? 1.5 : 0
        border.color: sw.host.accent
        Rectangle { anchors.centerIn: parent; width: 5; height: 5; radius: 2.5; color: sw.vinyl ? sw.host.accent : sw.host.accent }
    }
    ChameleonTooltip { visible: switchArea.containsMouse; delay: 400; text: sw.Accessible.name }
    MouseArea { id: switchArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sw.flip() }
}
