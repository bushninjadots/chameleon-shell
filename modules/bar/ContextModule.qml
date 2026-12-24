import QtQuick
import qs.services
import qs.modules.bar

// ContextModule — the active context profile as a chip: a dot + its name ("AUTO · CODING", "GAMING", …; short codes on the
// rails). While it is off the chip stays, dimmed, so it can be switched back on. Click: Workspace Setups; middle click: toggles auto / off.
Module {
    id: root

    readonly property var codes: ({ normal: "NORMAL", coding: "CODE", gaming: "GAME", battery: "BATT", focus: "FOCUS", music: "MUSIC", presentation: "PRES" })
    readonly property bool on: ContextProfile.selection !== "off"
    readonly property string code: root.codes[ContextProfile.current] || String(ContextProfile.current).toUpperCase()
    readonly property string word: String(ContextProfile.current).toUpperCase()
    readonly property string label: !root.on ? qsTr("CONTEXT OFF") : ContextProfile.automatic ? "AUTO · " + root.word : root.word
    tip: (!root.on ? qsTr("Context switching is off") : ContextProfile.automatic ? qsTr("Automatic, now: %1").arg(root.word.toLowerCase()) : qsTr("Always: %1").arg(root.word.toLowerCase()))
        + (ContextProfile.automatic ? qsTr(" · click for setups, middle-click to turn off") : qsTr(" · click for setups, middle-click for automatic"))

    visible: true
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Context profile %1. Activate to open workspace setups").arg(root.label)
    Accessible.onPressAction: root.open()
    Keys.onSpacePressed: root.open()
    Keys.onReturnPressed: root.open()

    function open() { Ui.setupsOpen = true }
    function toggleAuto() { ShellState.set("layout", "contextProfile", ContextProfile.automatic ? "off" : "auto") }

    BarWell {
        id: well
        mod: root
        active: Ui.setupsOpen
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        Grid {
            columns: root.vertical || root.density === "icon" ? 1 : 2
            rowSpacing: 3
            columnSpacing: 4
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            Rectangle { width: 6; height: 6; radius: 3; color: root.on ? Theme.nominal : Theme.muted }
            BarLabel {
                text: root.density === "icon" ? "" : (!root.vertical ? root.label : root.on ? root.code : "OFF")
                visible: text !== ""
                baseColor: root.on ? Theme.text : Theme.textSecondary
                font.pixelSize: root.vertical ? Theme.sizeXs : Theme.sizeSm
                strong: true
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: !Ui.editMode
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: e => e.button === Qt.MiddleButton ? root.toggleAuto() : root.open()
    }
}
