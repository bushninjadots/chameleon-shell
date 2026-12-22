import QtQuick
import qs.services
import qs.components

// ReactorDialSwitch — a round button on the dial's rim while the bar is out: Monolith C-ring → HUD dial → the album as
// a record → Monolith (layout.reactor.dial), or (settings: true) ⚙ CUSTOMIZE, which opens the shelf's settings page. Both fade with the
// first content slot.
Rectangle {
    id: sw
    required property var host
    property bool settings: false
    readonly property string style: sw.host.dialStyle
    readonly property string next: sw.style === "monolith" ? "hud" : sw.style === "hud" ? "vinyl" : "monolith"
    readonly property bool lit: sw.settings && sw.host.shelfKind === "customize"
    function flip() {
        if (sw.settings) sw.host.shelfKind === "customize" ? sw.host.closeShelf() : sw.host.openShelf("customize")
        else ShellState.set("layout", "reactor.dial", sw.next)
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
    radius: 12
    opacity: sw.host.c0
    visible: sw.host.c0 > 0.02
    color: sw.lit ? Theme.signal : switchArea.containsMouse ? Theme.elevated : Theme.surface
    border.width: 1
    border.color: sw.activeFocus ? Theme.signal : Theme.hairline
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: sw.settings ? qsTr("Music bar settings") : sw.next === "hud" ? qsTr("Change the dial to a gauge") : sw.next === "vinyl" ? qsTr("Change the dial to a record") : qsTr("Change the dial to the ink ring")
    Accessible.onPressAction: sw.flip()
    Keys.onSpacePressed: sw.flip()
    Keys.onReturnPressed: sw.flip()
    Text {
        visible: sw.settings
        anchors.centerIn: parent
        text: "⚙"
        color: sw.lit ? Theme.base : switchArea.containsMouse ? Theme.text : Theme.textSecondary
        font.pixelSize: ReactorState.textMain
    }
    // icon: the face the next click shows: Monolith = an open ring with a dot, HUD = a ring, record = a filled disc
    Rectangle {
        visible: !sw.settings
        anchors.centerIn: parent
        width: 14; height: 14; radius: 7
        color: sw.next === "vinyl" ? Theme.textSecondary : "transparent"
        border.width: sw.next === "vinyl" ? 0 : 1.5
        border.color: sw.host.accent
        Rectangle {   // the Monolith ring's opening
            visible: sw.next === "monolith"
            x: parent.width - 5; y: parent.height / 2 - 3; width: 6; height: 6
            color: sw.color
        }
        Rectangle { anchors.centerIn: parent; visible: sw.next !== "hud"; width: 5; height: 5; radius: 2.5; color: sw.host.accent }
    }
    ChameleonTooltip { visible: switchArea.containsMouse; delay: 400; text: sw.Accessible.name }
    MouseArea { id: switchArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sw.flip() }
}
