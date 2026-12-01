import QtQuick

// PanelResizeGrips — right / bottom / corner drag targets for the SYS.CFG chassis.
// The host panel is a fixed full-screen layer; these resize the chassis inside it (no compositor feedback).
Item {
    id: root
    required property var panel
    readonly property Item chassis: root.parent

    anchors.fill: parent
    z: 45

    Item {
        x: root.width - 7; y: 8
        width: 7; height: Math.max(0, root.height - 16)
        HoverHandler { cursorShape: Qt.SizeHorCursor }
        DragHandler {
            target: null
            property real startW: 0
            onActiveChanged: if (active) startW = root.chassis.width
            onTranslationChanged: if (active) root.panel.resizeTo(startW + translation.x, -1)
        }
    }
    Item {
        x: 8; y: root.height - 7
        width: Math.max(0, root.width - 16); height: 7
        HoverHandler { cursorShape: Qt.SizeVerCursor }
        DragHandler {
            target: null
            property real startH: 0
            onActiveChanged: if (active) startH = root.chassis.height
            onTranslationChanged: if (active) root.panel.resizeTo(-1, startH + translation.y)
        }
    }
    Item {
        x: root.width - 14; y: root.height - 14
        width: 14; height: 14
        HoverHandler { cursorShape: Qt.SizeFDiagCursor }
        DragHandler {
            target: null
            property real startW: 0
            property real startH: 0
            onActiveChanged: if (active) { startW = root.chassis.width; startH = root.chassis.height }
            onTranslationChanged: if (active) root.panel.resizeTo(startW + translation.x, startH + translation.y)
        }
    }
}
