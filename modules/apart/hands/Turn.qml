import QtQuick
import qs.services

// Turn — a card you turn over: a click shows its other side, which is the next choice.
Item {
    id: turn
    property var sheet: null
    property string name: ""
    property string now: ""                // the side you see, in words
    signal turned()
    property real angle: 0
    readonly property bool live: sheet !== null && sheet.mine
    function go() { if (Theme.reducedMotion) { turned(); return } if (!spin.running) spin.start() }
    transform: Rotation { origin.x: turn.width / 2; origin.y: turn.height / 2; axis { x: 0; y: 1; z: 0 } angle: turn.angle }
    SequentialAnimation {
        id: spin
        NumberAnimation { target: turn; property: "angle"; from: 0; to: 90; duration: Theme.animMs(170); easing.type: Easing.InCubic }
        ScriptAction { script: turn.turned() }
        NumberAnimation { target: turn; property: "angle"; from: -90; to: 0; duration: Theme.animMs(230); easing.type: Easing.OutCubic }
    }
    activeFocusOnTab: live || activeFocus
    Accessible.role: Accessible.Button
    Accessible.name: name + ": " + now
    Accessible.description: qsTr("Turns it over to the next look")
    Accessible.onPressAction: go()
    Keys.onReturnPressed: go()
    Keys.onEnterPressed: go()
    Keys.onSpacePressed: go()
    readonly property real px: sheet ? sheet.px : 1
    Rectangle {
        anchors.fill: parent; anchors.margins: -6 * turn.px
        z: 5
        visible: turn.live && (area.containsMouse || turn.activeFocus)
        color: "transparent"; radius: Theme.corner(12) * turn.px; antialiasing: true
        border.width: 1.5 * turn.px; border.color: Theme.signal
    }
    Rectangle {                          // what it is, on its lower edge
        z: 5
        visible: turn.live
        anchors.horizontalCenter: parent.horizontalCenter
        y: turn.height - height / 2
        width: say.implicitWidth + 20 * turn.px; height: say.implicitHeight + 10 * turn.px; radius: Theme.corner(6) * turn.px; antialiasing: true
        color: Theme.base; border.width: turn.px; border.color: Qt.alpha(Theme.text, 0.26)
        Text { id: say; anchors.centerIn: parent; textFormat: Text.PlainText; text: turn.name + ": " + turn.now; color: Theme.text; font { family: Theme.font; pixelSize: Math.round(Theme.sizeText * turn.px) } }
    }
    MouseArea { id: area; z: 6; anchors.fill: parent; enabled: turn.live; hoverEnabled: enabled; cursorShape: Qt.PointingHandCursor; Accessible.ignored: true; onClicked: { turn.forceActiveFocus(); turn.go() } }
}
