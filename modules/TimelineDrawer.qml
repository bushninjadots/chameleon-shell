pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.services
import qs.components
import qs.modules.island
import qs.modules.bento
import "../components/KeyNav.js" as KeyNav

// TimelineDrawer — searchable Inkform Unified Timeline combining notifications, clipboard, captures, notes, and Herdr.
PanelWindow {
    id: root
    property string filterKind: "all"
    property int currentIndex: 0
    readonly property var cats: [
        { k: "all", t: qsTr("ALL") },
        { k: "notif", t: qsTr("NOTIF") },
        { k: "clip", t: qsTr("CLIP") },
        { k: "shot", t: qsTr("SHOT") },
        { k: "note", t: qsTr("NOTE") },
        { k: "agent", t: qsTr("AGENT") }
    ]
    readonly property var entries: TimelineService.entriesFor(filterKind, searchField.text)

    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    anchors { top: true; right: true }
    readonly property real room: Shadows.room      // around the panel, for its shadow
    readonly property real inset: Math.max(Ui.panelInset, ShellState.bezelWidth + 8)
    margins { top: ShellState.topBarReservedHeight + Ui.panelGap - room; right: inset - room }
    implicitWidth: 2 * room + Math.min(432, Math.max(296, (screen?.width ?? 440) - 2 * ShellState.bezelWidth - 16))
    implicitHeight: 2 * room + Math.min(620, Math.max(280, (screen?.height ?? 720) - ShellState.topBarReservedHeight - 24))
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "chameleon-timeline"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    CornerClaim { name: "timeline"; active: root.visible; screen: root.screen; x1: root.screen ? root.screen.width - root.inset - root.implicitWidth + 2 * root.room : 0; x2: x1 + root.implicitWidth - 2 * root.room }
    UsersDemand { service: TimelineService; active: root.visible }
    UsersDemand { service: HerdrService; active: root.visible }

    HyprlandFocusGrab { windows: [root]; active: root.visible; onCleared: Ui.timelineOpen = false }

    mask: Region { item: panel }
    PanelShadows {}
    AdaptiveContainer {
        id: panel; casts: true
        anchors { fill: parent; margins: root.room }
        barId: "top"
        radius: Theme.corner(10)
        panelOpacity: inh("opacity", Hypr.blurEnabled ? 0.82 : 0.92)
        fillMode: inh("fill", Hypr.blurEnabled ? "glass" : "solid") === "none" ? "glass" : inh("fill", Hypr.blurEnabled ? "glass" : "solid")

        BentoInkBackdrop {
            id: inkBg
            useExternalPointer: true
            extMousePos: ptrInk.pointerPos
            extMouseStrength: ptrInk.pointerStrength
            anchors.fill: parent
            anchors.margins: 2
            shown: root.visible
            showAmbientOrb: false   // the ring crossed the text
            cornerRadius: Theme.corner(10)
        }
    }

    PointerInkLayer { id: ptrInk; anchors.fill: panel; z: 55; active: root.visible }
    Component.onCompleted: {
        if (Ui.timelineQuery) searchField.text = Ui.timelineQuery
        Qt.callLater(() => searchField.forceActiveFocus())
    }
    onEntriesChanged: if (currentIndex >= entries.length) currentIndex = Math.max(0, entries.length - 1)

    function stepCat(delta) {
        const i = cats.findIndex(c => c.k === filterKind)
        const next = KeyNav.nextIndex(i, delta, cats.length, true)
        if (next >= 0) { filterKind = cats[next].k; currentIndex = 0; inkBg.kick(delta) }
    }
    function activateCurrent() {
        const e = entries[currentIndex]
        if (!e) return
        Ui.timelineOpen = false
        TimelineService.activate(e)
    }

    ColumnLayout {
        anchors.fill: panel
        anchors.margins: 12
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Item {
                Layout.preferredWidth: 14; Layout.preferredHeight: 14
                Rectangle {
                    anchors.fill: parent; radius: 7; color: "transparent"
                    border.width: 1.5; border.color: Theme.prismPrimary
                    Rectangle { anchors.centerIn: parent; width: 4; height: 4; radius: 2; color: Theme.signal }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true; spacing: 0
                BentoLabel { Layout.fillWidth: true; text: "UNIFIED // TIMELINE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
                BentoLabel { Layout.fillWidth: true; text: qsTr("Activity History"); font.family: Theme.fontDisplay; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold; color: Theme.text }
            }
            BentoPillChip {
                iconName: "close"
                compact: true
                label: qsTr("Close")
                onActivated: Ui.timelineOpen = false
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            Repeater {
                model: root.cats
                BentoPillChip {
                    id: chip
                    required property var modelData
                    Layout.fillWidth: true
                    compact: true
                    checkable: true
                    text: modelData.t
                    active: root.filterKind === modelData.k
                    label: qsTr("Filter %1").arg(modelData.t)
                    onActivated: { root.filterKind = chip.modelData.k; root.currentIndex = 0; inkBg.kick(1) }
                }
            }
        }

        IslandField {
            id: searchField
            Layout.fillWidth: true
            placeholder: qsTr("Filter history…")
            Keys.onPressed: e => {
                const act = KeyNav.action(e.key, e.modifiers, { inTextInput: true, tabSwitches: false })
                if (act.kind === "move") {
                    root.currentIndex = KeyNav.nextIndex(root.currentIndex, act.delta, root.entries.length, true)
                    list.positionViewAtIndex(root.currentIndex, ListView.Contain)
                } else if (act.kind === "tab") root.stepCat(act.delta)
                else if (act.kind === "accept") root.activateCurrent()
                else if (act.kind === "dismiss") { if (text) text = ""; else Ui.timelineOpen = false }
                else return
                e.accepted = true
            }
        }

        ListView {
            id: list
            Layout.fillWidth: true; Layout.fillHeight: true
            clip: true; spacing: 4; boundsBehavior: Flickable.StopAtBounds
            model: root.entries
            Controls.ScrollBar.vertical: ChameleonScrollBar {}
            BentoLabel {
                anchors.centerIn: parent
                visible: list.count === 0 && !TimelineService.busy
                text: searchField.text || root.filterKind !== "all" ? qsTr("Nothing matches.") : qsTr("Nothing here yet.")
                color: Theme.textSecondary; font.pixelSize: Theme.sizeSm
            }

            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property bool selected: index === root.currentIndex
                width: list.width - (list.contentHeight > list.height ? 6 : 0)
                height: 46
                radius: Theme.corner(7)
                clip: true
                color: row.selected
                     ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.14)
                     : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.68)
                border.width: 1
                border.color: row.selected ? Theme.signal : Theme.outline

                InkPointerReaction { z: 0; selected: row.selected; radius: Theme.corner(7); showRail: true }
                MouseArea {
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.Button
                    Accessible.name: row.modelData.title
                    onEntered: root.currentIndex = row.index
                    onClicked: { root.currentIndex = row.index; root.activateCurrent() }
                }
                RowLayout {
                    anchors { fill: parent; leftMargin: 10; rightMargin: 8 }
                    spacing: 8
                    Rectangle {
                        Layout.preferredWidth: 46; Layout.preferredHeight: 19; radius: Theme.corner(5)
                        color: Theme.base; border.width: 1; border.color: row.selected ? Theme.signal : Theme.outline
                        BentoLabel { anchors.centerIn: parent; text: row.modelData.badge; font.pixelSize: Theme.sizeXs; color: row.selected ? Theme.signal : Theme.textSecondary }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 1
                        BentoLabel { Layout.fillWidth: true; text: row.modelData.title; font.pixelSize: Theme.sizeSm; font.weight: Font.Medium; color: Theme.text; elide: Text.ElideRight }
                        BentoLabel { Layout.fillWidth: true; text: row.modelData.body; font.pixelSize: Theme.sizeXs; color: Theme.textSecondary; elide: Text.ElideRight }
                    }
                    BentoLabel { text: row.modelData.kind === "clip" ? "" : TimelineService.ageLabel(row.modelData.ts);   /* the clipboard keeps no times */ font.pixelSize: Theme.sizeXs; color: Theme.muted }
                }
            }
        }

        KeyHints {
            Layout.fillWidth: true
            hints: [{ k: "↑↓", t: qsTr("move") }, { k: "Ctrl+Tab", t: qsTr("filter") }, { k: "⏎", t: qsTr("open") }, { k: "Esc", t: qsTr("close") }]
        }
    }
}
