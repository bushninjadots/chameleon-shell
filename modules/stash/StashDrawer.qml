pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.services
import qs.components
import qs.modules.island
import qs.modules.bento
import "StashPlacement.js" as Placement

// StashDrawer — the Stash's panel under its bar button: a grid of pictures, the selected one's actions, and Undo. A drop is taken
// anywhere on it. modules/stash/StashInk moves the pictures; rectFor() tells it where a tile is on the screen.
PanelWindow {
    id: root
    readonly property var trigger: StashService.anchorModule
    readonly property var bar: trigger?.bar ?? null
    readonly property var placement: {
        const displayWidth = screen?.width ?? panelW
        const displayHeight = screen?.height ?? panelH
        const inset = Math.max(Ui.panelInset, ShellState.bezelWidth + 8)
        const fallback = { x: displayWidth - panelW - inset,
                           y: ShellState.topBarReservedHeight + Ui.panelGap }
        if (!bar || !trigger) return fallback
        const point = trigger.mapToItem(bar.contentItem, 0, 0)
        const edge = bar.edge || "top"
        const host = bar.isCorner || bar.vertical ? null : trigger.hostInfo()
        return Placement.position(edge, {
            x: bar.screenOriginX + point.x, y: bar.screenOriginY + point.y,
            width: trigger.width, height: trigger.height,
            edgeY: host ? bar.screenOriginY + host.T : null
        }, displayWidth, displayHeight, panelW, panelH, inset)
    }
    screen: bar?.screen ?? Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    anchors { top: true; left: true }
    margins { left: root.placement.x - room; top: root.placement.y - room }
    readonly property real room: Shadows.room      // around the panel, for its shadow
    implicitWidth: panelW + 2 * room
    implicitHeight: panelH + 2 * room
    mask: Region { item: panel }
    readonly property real panelW: Math.min(404, Math.max(240, (screen?.width ?? 420) - 2 * ShellState.bezelWidth - 16))
    readonly property real panelH: content.implicitHeight + 20
    exclusionMode: ExclusionMode.Ignore
    CornerClaim { name: "stash"; low: root.placement.y >= (root.screen?.height ?? 0) / 2; active: root.visible; screen: root.screen; x1: root.placement.x; x2: x1 + root.panelW }
    color: "transparent"
    WlrLayershell.namespace: "chameleon-stash"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    PanelShadows {}
    HudFrame {   // same chassis as the other floating panels (notifications, privacy, clipboard)
        id: panel
        anchors { fill: parent; margins: root.room }
        barId: root.bar?.barId ?? ""
        frameStyle: "hairline"
        radiusOverride: Theme.corner(10)
        BentoInkBackdrop {   // global layout.inkBackdrop silk inside the chassis, driven by stashPtrInk
            anchors.fill: parent
            anchors.margins: 2
            clip: true
            shown: root.visible
            showAmbientOrb: false
            cornerRadius: Theme.corner(10)
            silkOpacity: 0.24
            useExternalPointer: true
            extMousePos: stashPtrInk.pointerPos
            extMouseStrength: stashPtrInk.pointerStrength
        }
    }
    PointerInkLayer { id: stashPtrInk; anchors.fill: panel; z: 55; active: root.visible }   // pointer ink wake (layout.pointerInk)

    // No focus grab here, unlike the other floating panels: picking a file, reading a note or starting a drag all press
    // outside the drawer, and a grab would close the drop target first. Esc, × or the bar button close it.

    readonly property string screenName: root.screen?.name ?? ""
    property string picked: ""                              // the selected entry's id
    readonly property var chosen: StashService.items.find(item => item.id === root.picked) ?? null
    property bool phoneShown: false
    property var note: null                                 // the note being read
    function rectFor(id) {
        const p = grid.mapToItem(null, 0, 0)
        return Placement.tileRect(StashService.items.findIndex(item => item.id === id), root.placement.x - root.room + p.x, root.placement.y - root.room + p.y, grid.width, grid.height, grid.contentY)
    }
    function origin(x, y) { return { screen: root.screenName, x: root.placement.x + x, y: root.placement.y + y } }
    function openItem(item) { if (item.kind === "text") root.note = item; else StashService.openItem(item) }
    function send(item) { if (PhoneSendService.target) PhoneSendService.sendItem(item); else { root.phoneShown = true; phoneField.forceActiveFocus() } }

    Component.onCompleted: { StashService.drawer = root; Qt.callLater(() => content.forceActiveFocus()) }
    Component.onDestruction: if (StashService.drawer === root) StashService.drawer = null
    Connections {
        target: StashService
        function onArrived() { grid.contentY = 0 }
    }

    FileDialog {
        id: files
        title: qsTr("Add files to the stash")
        fileMode: FileDialog.OpenFiles
        onAccepted: StashService.addUrls(selectedFiles, false)
    }
    LazyLoader {
        active: root.note !== null
        StashNote { text: root.note ? root.note.value : ""; onClosing: Qt.callLater(() => { root.note = null }) }
    }

    DropArea {
        id: drop
        anchors.fill: panel
        onEntered: event => { event.accepted = StashService.accepts(event) }
        onDropped: event => StashService.drop(event, false, root.origin(event.x, event.y))
    }

    ColumnLayout {
        id: content
        anchors.fill: panel
        anchors.margins: 12
        spacing: 8
        focus: true
        Keys.onEscapePressed: StashService.close()

        PanelHeader {
            Layout.fillWidth: true
            title: drop.containsDrag ? qsTr("Let go to save") : qsTr("Stash")
            note: StashService.items.length === 1 ? qsTr("1 item") : StashService.items.length ? qsTr("%1 items").arg(StashService.items.length) : ""
            onCloseRequested: StashService.close()
        }

        Flow {
            Layout.fillWidth: true
            spacing: 6
            IslandButton { text: qsTr("Add files"); onActivated: files.open() }
            IslandButton {
                id: paste
                text: qsTr("Paste")
                onActivated: {
                    const p = paste.mapToItem(null, paste.width / 2, paste.height / 2)
                    StashService.run("paste", "", false, root.origin(p.x - root.room, p.y - root.room))
                }
            }
            IslandButton { text: qsTr("Phone"); selected: root.phoneShown; onActivated: root.phoneShown = !root.phoneShown }
            IslandButton { text: qsTr("Feed Cham"); onActivated: StashService.feedCham() }
        }

        RowLayout {
            visible: root.phoneShown
            Layout.fillWidth: true
            spacing: 6
            IslandField {
                id: phoneField
                Layout.fillWidth: true
                placeholder: qsTr("Phone's LocalSend name or IP")
                text: PhoneSendService.target
                onAccepted: PhoneSendService.setTarget(text)
            }
            IslandButton { text: qsTr("Set"); onActivated: PhoneSendService.setTarget(phoneField.text) }
        }

        RowLayout {
            visible: StashService.status.length > 0
            Layout.fillWidth: true
            spacing: 8
            HazardBar { variant: "warning"; Layout.preferredWidth: 20; Layout.preferredHeight: 12; Layout.alignment: Qt.AlignTop }
            BentoLabel {
                text: "[!] " + StashService.status
                color: Theme.warning
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                Layout.fillWidth: true
            }
        }
        BentoLabel {
            visible: PhoneSendService.status.length > 0
            text: PhoneSendService.status
            color: PhoneSendService.statusFault ? Theme.warning : Theme.nominal
            font.pixelSize: Theme.sizeRead
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }

        Rectangle {
            visible: !StashService.items.length
            Layout.fillWidth: true
            implicitHeight: Placement.TILE.cell
            radius: Theme.corner(8)
            color: "transparent"
            border.width: 1
            border.color: drop.containsDrag ? Theme.signal : Theme.hairline
            BentoLabel {
                anchors.centerIn: parent
                text: StashService.saving ? qsTr("Saving…") : qsTr("Drop files, links or text here")
                color: Theme.textSecondary
            }
        }
        GridView {
            id: grid
            visible: count > 0
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(Math.ceil(StashService.items.length / Placement.TILE.across), Placement.TILE.rows) * Placement.TILE.cell
            clip: true
            interactive: false                              // a press on a tile starts a drag; the wheel scrolls
            activeFocusOnTab: true
            cellWidth: Math.floor(width / Placement.TILE.across)
            cellHeight: Placement.TILE.cell
            keyNavigationEnabled: true
            model: ScriptModel { objectProp: "id"; values: StashService.items }
            delegate: StashTile {
                width: grid.cellWidth; height: grid.cellHeight
                selected: modelData.id === root.picked
                ringed: grid.activeFocus && GridView.isCurrentItem
                onPicked: { grid.currentIndex = index; root.picked = modelData.id }
                onOpened: root.openItem(modelData)
            }
            move: Transition { NumberAnimation { properties: "x,y"; duration: Theme.animMs(200); easing.type: Easing.OutCubic } }
            displaced: Transition { NumberAnimation { properties: "x,y"; duration: Theme.animMs(200); easing.type: Easing.OutCubic } }
            Accessible.role: Accessible.List
            Accessible.name: qsTr("Stashed items")
            onCurrentIndexChanged: if (grid.activeFocus && grid.currentItem) root.picked = grid.currentItem.modelData.id
            Keys.onReturnPressed: if (root.chosen) root.openItem(root.chosen)
            Keys.onDeletePressed: if (root.chosen) StashService.remove(root.chosen)
            WheelHandler {
                onWheel: event => { grid.contentY = Math.max(0, Math.min(grid.contentHeight - grid.height, grid.contentY - event.angleDelta.y / 120 * grid.cellHeight)) }
            }
            Rectangle {     // how far down it is scrolled
                visible: grid.contentHeight > grid.height + 1
                anchors.right: parent.right
                width: 2; radius: 1
                height: grid.height * grid.height / Math.max(1, grid.contentHeight)
                y: grid.height * grid.contentY / Math.max(1, grid.contentHeight)
                color: Theme.textSecondary
            }
        }

        Flow {
            visible: root.chosen !== null
            Layout.fillWidth: true
            spacing: 6
            IslandButton { text: root.chosen?.kind === "text" ? qsTr("Read") : qsTr("Open"); onActivated: root.openItem(root.chosen) }
            IslandButton { text: qsTr("Copy"); onActivated: StashService.copy(root.chosen) }
            IslandButton { text: qsTr("Send to phone"); onActivated: root.send(root.chosen) }
            IslandButton { text: qsTr("Remove"); label: qsTr("Remove %1").arg(root.chosen?.name ?? ""); onActivated: StashService.remove(root.chosen) }
        }
        RowLayout {
            visible: StashService.lastRemoved !== null
            Layout.fillWidth: true
            spacing: 8
            BentoLabel {
                Layout.fillWidth: true
                text: qsTr("Removed %1").arg(StashService.lastRemoved?.name ?? "")
                color: Theme.textSecondary
                elide: Text.ElideMiddle
            }
            IslandButton { text: qsTr("Undo"); onActivated: StashService.undo() }
        }
        KeyHints {
            Layout.fillWidth: true
            hints: [{ k: "Tab", t: qsTr("focus") }, { k: "Del", t: qsTr("remove") }, { k: "Esc", t: qsTr("close") }]
        }
    }
    Rectangle {
        visible: drop.containsDrag
        anchors.fill: panel
        anchors.margins: 1
        color: "transparent"
        radius: Theme.corner(10)
        border.width: 2
        border.color: Theme.signal
    }
}
