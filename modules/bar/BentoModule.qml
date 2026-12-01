import QtQuick
import qs.services
import qs.components

// BentoModule — opens the Bento Control Center (the system panel) under itself.
// icon: 2×2 tile glyph · compact: + SYS · full: + SYS // CTRL. Vermilion while the panel is open.
Module {
    id: root
    readonly property bool open: root.bar ? root.bar.bentoView !== "" : false
    implicitWidth: row.implicitWidth
    implicitHeight: 20
    Accessible.role: Accessible.Button
    Accessible.name: "System control (Bento)"
    Accessible.onPressAction: root.toggle()

    function toggle() {
        if (!root.bar || Ui.editMode) return
        root.bar.bentoAnchorX = root.mapToItem(null, root.width / 2, 0).x
        root.bar.toggleBento("")
    }

    // V-12: Bento opened from the keyboard or IPC anchors its connector here, not at a fixed width - 230: every close
    // hands the anchor back to this (the SYS trigger); modules that open a view set their own first
    Connections {
        target: root.bar
        function onBentoViewChanged() { if (root.bar.bentoView === "") root.bar.bentoAnchorX = root.mapToItem(null, root.width / 2, 0).x }
    }
    Component.onCompleted: Qt.callLater(() => { if (root.bar && root.bar.bentoView === "") root.bar.bentoAnchorX = root.mapToItem(null, root.width / 2, 0).x })

    Row {
        id: row
        spacing: 5
        anchors.verticalCenter: parent.verticalCenter
        LineIcon {
            name: "bento"
            width: 12; height: 12
            anchors.verticalCenter: parent.verticalCenter
            color: root.open ? Theme.signal : (mouse.containsMouse ? Theme.text : Theme.textSecondary)
        }
        BarLabel {
            visible: root.density !== "icon"
            text: root.density === "full" ? "SYS // CTRL" : "SYS"
            baseColor: root.open ? Theme.signal : Theme.text
            anchors.verticalCenter: parent.verticalCenter
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        anchors.margins: -4
        enabled: !Ui.editMode
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggle()
    }
}
