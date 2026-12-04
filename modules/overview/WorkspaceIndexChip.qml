pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// WorkspaceIndexChip — one window sitting on an index row's baseline (sandbox .wsx-win): app icon, and its name while
// the row is selected. Focused = signal ink, hidden = faded, lifted (being carried) = ghosted. Press / move / release
// are reported in `space` coordinates so the index can carry the window to another row.
Item {
    id: chip
    required property var win            // WsIndexMath.rows() window entry
    property bool rowSelected: false
    property bool lifted: false
    property Item space: null
    signal grabbed(var win, Item source, real x, real y)
    signal dragged(real x, real y)
    signal dropped()
    signal cancelled()

    readonly property var entry: AppCatalog.entryForClass(chip.win.cls)
    readonly property string label: AppCatalog.labelForEntry(chip.entry, chip.win.cls || chip.win.title)
    readonly property bool hot: mouse.containsMouse && chip.rowSelected
    readonly property color ink: chip.win.focused ? Theme.signal
                               : chip.hot ? Theme.text
                               : chip.rowSelected ? Theme.textSecondary : Theme.muted

    implicitWidth: icon.width + (lbl.visible ? 6 + lbl.implicitWidth : 0)
    implicitHeight: Math.max(icon.height, lbl.implicitHeight)
    opacity: chip.lifted ? 0.15 : chip.win.hidden ? 0.4 : 1
    Behavior on opacity { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }
    transform: Translate {
        y: chip.hot ? -2 : 0
        Behavior on y { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }
    }

    AppIcon {
        id: icon
        anchors.verticalCenter: parent.verticalCenter
        size: 14
        entry: chip.entry
        appId: chip.entry ? chip.entry.id : chip.win.cls
        fallbackColor: chip.ink
    }
    Text {
        id: lbl
        visible: chip.rowSelected
        x: icon.width + 6
        anchors.verticalCenter: parent.verticalCenter
        text: chip.label
        textFormat: Text.PlainText
        color: chip.ink
        font.family: Theme.font
        font.pixelSize: Theme.sizeMd
        font.weight: Font.Medium
        font.letterSpacing: 0.1
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        anchors.margins: -4
        hoverEnabled: true
        preventStealing: true
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        function at(m) { return chip.space ? mapToItem(chip.space, m.x, m.y) : Qt.point(m.x, m.y) }
        onPressed: m => { const p = at(m); chip.grabbed(chip.win, chip, p.x, p.y) }
        onPositionChanged: m => { if (pressed) { const p = at(m); chip.dragged(p.x, p.y) } }
        onReleased: chip.dropped()
        onCanceled: chip.cancelled()
    }
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Window %1%2").arg(chip.label).arg(chip.win.focused ? qsTr(", focused") : "")
}
