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

PanelWindow {
    id: root
    readonly property var trigger: StashService.anchorModule
    readonly property var bar: trigger?.bar ?? null
    readonly property var placement: {
        const displayWidth = screen?.width ?? implicitWidth
        const displayHeight = screen?.height ?? implicitHeight
        const inset = Math.max(Ui.panelInset, ShellState.bezelWidth + 8)
        const fallback = { x: displayWidth - implicitWidth - inset,
                           y: ShellState.topBarReservedHeight + Ui.panelGap }
        if (!bar || !trigger) return fallback
        const point = trigger.mapToItem(bar.contentItem, 0, 0)
        const edge = bar.edge || "top"
        const host = bar.isCorner || bar.vertical ? null : trigger.hostInfo()
        return Placement.position(edge, {
            x: bar.screenOriginX + point.x, y: bar.screenOriginY + point.y,
            width: trigger.width, height: trigger.height,
            edgeY: host ? bar.screenOriginY + host.T : null
        }, displayWidth, displayHeight, implicitWidth, implicitHeight, inset)
    }
    screen: bar?.screen ?? Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    anchors { top: true; left: true }
    margins { left: root.placement.x; top: root.placement.y }
    implicitWidth: Math.min(404, Math.max(240, (screen?.width ?? 420) - 2 * ShellState.bezelWidth - 16))
    implicitHeight: content.implicitHeight + 20
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "chameleon-stash"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    HudFrame {   // same chassis as the other floating panels (notifications, privacy, clipboard)
        anchors.fill: parent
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
    PointerInkLayer { id: stashPtrInk; anchors.fill: parent; z: 55; active: root.visible }   // pointer ink wake (layout.pointerInk)

    // No focus grab here, unlike the other floating panels: picking a file, reading a note or starting a drag all press
    // outside the drawer, and a grab would close the drop target first. Esc, × or the bar button close it.

    Component.onCompleted: Qt.callLater(() => content.forceActiveFocus())

    FileDialog {
        id: files
        title: qsTr("Add files to the stash")
        fileMode: FileDialog.OpenFiles
        onAccepted: StashService.addUrls(selectedFiles, false)
    }

    ColumnLayout {
        id: content
        anchors.fill: parent
        anchors.margins: 10
        spacing: 8
        focus: true
        Keys.onEscapePressed: StashService.opened = false

        PanelHeader {
            Layout.fillWidth: true
            eyebrow: "STASH // BOX"
            title: qsTr("Stash")
            onCloseRequested: StashService.opened = false
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            BentoLabel {
                text: qsTr("PHONE")
                color: Theme.textSecondary
                font.pixelSize: Theme.sizeXs
            }
            IslandField {
                id: phoneField
                Layout.fillWidth: true
                placeholder: qsTr("LocalSend name or IP")
                text: PhoneSendService.target
                onAccepted: PhoneSendService.setTarget(text)
            }
            IslandButton {
                text: qsTr("Set")
                onActivated: PhoneSendService.setTarget(phoneField.text)
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 55
            radius: Theme.corner(6)
            color: Theme.surface
            border.width: 1
            border.color: drop.containsDrag ? Theme.signal : Theme.hairline

            BentoLabel {
                anchors.centerIn: parent
                text: drop.containsDrag ? qsTr("Release to save") : qsTr("Drop files, links, or text here")
            }

            DropArea {
                id: drop
                anchors.fill: parent
                onEntered: event => { event.accepted = StashService.accepts(event) }
                onDropped: event => StashService.drop(event, false)
            }
        }

        RowLayout {
            IslandButton { text: qsTr("Add files"); enabled: !StashService.busy; onActivated: files.open() }
            IslandButton { text: qsTr("Paste"); enabled: !StashService.busy; onActivated: StashService.run("paste") }
            IslandButton { text: qsTr("Feed Cham"); enabled: !StashService.busy; onActivated: StashService.feedCham() }
            Item { Layout.fillWidth: true }
        }

        BentoLabel {
            visible: text.length > 0
            text: StashService.busy ? qsTr("Saving…") : StashService.status
            color: StashService.status ? Theme.warning : Theme.textSecondary
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            Layout.fillWidth: true
        }

        BentoLabel {
            visible: PhoneSendService.status.length > 0
            text: PhoneSendService.status
            color: PhoneSendService.statusFault ? Theme.warning : Theme.nominal
            font.pixelSize: Theme.sizeSm
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }

        ListView {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(count * 36, 280)
            clip: true
            spacing: 4
            model: StashService.items
            delegate: StashItem { width: ListView.view.width; height: 32 }
        }

        BentoLabel {
            visible: !StashService.items.length && !StashService.busy
            text: qsTr("Nothing stashed yet")
            color: Theme.textSecondary
        }
        KeyHints {
            Layout.fillWidth: true
            hints: [{ k: "Tab", t: qsTr("focus") }, { k: "Esc", t: qsTr("close") }]
        }
    }
}
