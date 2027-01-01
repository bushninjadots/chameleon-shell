import QtQuick
import qs.services
import qs.components

// BentoModule — center-notch Control Center trigger wrapped in BarWell.
// Vermilion active accent + bottom indicator strip while the 3-Bay Cockpit Slab is open.
Module {
    id: root
    readonly property bool open: root.bar ? root.bar.bentoView !== "" : false
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: "System control center"
    Accessible.onPressAction: root.toggle()
    Keys.onSpacePressed: root.toggle()
    Keys.onReturnPressed: root.toggle()

    tip: root.open ? "" : qsTr("Control Center")

    function toggle() {
        if (!root.bar || Ui.editMode) return
        if (root.bar.bentoOpener !== undefined) root.bar.bentoOpener = root
        root.bar.bentoAnchorX = root.mapToItem(null, root.width / 2, 0).x
        if (root.bar.bentoHost !== undefined && !root.bar.bentoView) root.bar.bentoHost = root.hostInfo()
        root.bar.toggleBento("")
    }

    // V-12: Bento opened from the keyboard or IPC anchors its connector here; every close
    // hands the anchor back to this trigger.
    Connections {
        target: root.bar
        function onBentoViewChanged() { if (root.bar.bentoView === "") root.claim() }
    }
    // Hidden clones inside DynamicPillHost share root.bar; claim only once visibly mounted.
    onEffectiveVisibleChanged: if (effectiveVisible && root.bar && root.bar.bentoView === "") root.claim()
    // the deferred call can land after a Loader (side rail / corner dock) already destroyed this module: guard it
    Component.onCompleted: Qt.callLater(() => { if (typeof root.claim === "function" && root.bar && root.bar.bentoView === "") root.claim() })
    // shortcuts open it on the bar that holds a button for it (shell.qml bentoBar)
    readonly property bool door: placed && effectiveVisible
    onDoorChanged: Ui.bentoDoor(root, door)
    Component.onDestruction: Ui.bentoDoor(root, false)
    // keyboard / IPC opens grow out of this module wherever it sits (DynamicBar.syncBentoHost)
    function claim() {
        if (!root.bar || !root.effectiveVisible) return
        if (root.bar.bentoOpener !== undefined) root.bar.bentoOpener = root
        root.bar.bentoAnchorX = root.mapToItem(null, root.width / 2, 0).x
    }

    BarWell {
        id: well
        mod: root
        active: root.open
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        Row {
            spacing: 6
            LineIcon {
                name: "bento"
                width: 13; height: 13
                anchors.verticalCenter: parent.verticalCenter
                color: root.open || root.activeFocus ? root.accentColor : (mouse.containsMouse ? Theme.text : Theme.textSecondary)
            }
            BarLabel {
                visible: !root.vertical && root.density === "full" && !root.compactPressure
                text: root.word("Control")
                font.pixelSize: Theme.sizeSm
                strong: true
                baseColor: root.open || root.activeFocus ? root.accentColor : Theme.text
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
    MouseArea {
        id: mouse
        anchors { fill: parent; margins: -4 }
        enabled: !Ui.editMode
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggle()
    }
}
