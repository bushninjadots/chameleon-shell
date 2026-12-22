import QtQuick
import qs.services
import qs.modules.bar

// ContextModule — the active context profile as a chip: a dot + a short code ("AUTO · CODE", "GAME", "BATT", …).
// Folds to zero width while the profile is off. Click: Workspace Setups; middle click: toggles auto / off.
Module {
    id: root

    readonly property var codes: ({ normal: "NORMAL", coding: "CODE", gaming: "GAME", battery: "BATT", focus: "FOCUS", music: "MUSIC", presentation: "PRES" })
    readonly property bool shown: ContextProfile.selection !== "off"
    readonly property string code: root.codes[ContextProfile.current] || String(ContextProfile.current).toUpperCase()
    readonly property string label: ContextProfile.automatic ? "AUTO · " + root.code : root.code

    visible: true
    implicitWidth: root.shown ? well.implicitWidth : 0
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.shown && root.bar !== null && !Ui.editMode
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
        active: root.shown
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        Grid {
            columns: root.vertical ? 1 : 2
            rowSpacing: 3
            columnSpacing: 4
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            Rectangle { width: 6; height: 6; radius: 3; color: Theme.nominal }
            BarLabel {
                text: root.density === "icon" ? "" : (root.vertical ? root.code : root.label)
                visible: text !== ""
                baseColor: Theme.text
                font.pixelSize: root.vertical ? Theme.sizeXs : Theme.sizeSm
                strong: true
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: !Ui.editMode && root.shown
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: e => e.button === Qt.MiddleButton ? root.toggleAuto() : root.open()
    }
}
