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

// TimelineDrawer — searchable Inkform activity history: one list of notifications, clipboard, captures, notes, and coding agents.
PanelWindow {
    id: root
    property string filterKind: "all"
    property int currentIndex: 0
    readonly property var cats: [
        { k: "all", t: qsTr("All") },
        { k: "notif", t: qsTr("Alerts") },
        { k: "clip", t: qsTr("Copied") },
        { k: "shot", t: qsTr("Shots") },
        { k: "note", t: qsTr("Notes") },
        { k: "agent", t: qsTr("Agents") }
    ]
    // icon and name per kind; a badge that says more (a picture, a recording, a task) has its own
    readonly property var looks: ({
        notif: { icon: "bell", t: qsTr("Notification") }, clip: { icon: "list", t: qsTr("Copied text") }, IMG: { icon: "camera", t: qsTr("Copied picture") },
        shot: { icon: "camera", t: qsTr("Screenshot") }, REC: { icon: "record", t: qsTr("Recording") }, note: { icon: "pen", t: qsTr("Note") },
        DONE: { icon: "check", t: qsTr("Finished task") }, TODO: { icon: "ring", t: qsTr("Task") }, agent: { icon: "agents", t: qsTr("Coding agent") }
    })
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
        Keys.onEscapePressed: Ui.timelineOpen = false      // from the filters and the close button too; the search field clears itself first
        SpokenChoice { readonly property var e: root.entries[root.currentIndex]; active: root.visible; text: e ? String(e.title || "") : "" }

        PanelHeader {
            Layout.fillWidth: true
            title: qsTr("Activity history")
            onCloseRequested: Ui.timelineOpen = false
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
            placeholder: qsTr("Search your history…")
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
                color: Theme.textSecondary; font.pixelSize: Theme.sizeText
            }

            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property bool selected: index === root.currentIndex
                readonly property var look: root.looks[modelData.badge] ?? root.looks[modelData.kind]
                readonly property string kindName: look.t
                width: list.width - (list.contentHeight > list.height ? 6 : 0)
                height: Math.max(48, rowText.implicitHeight + 16)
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
                    Accessible.name: row.kindName + ": " + row.modelData.title
                    onEntered: root.currentIndex = row.index
                    onClicked: { root.currentIndex = row.index; root.activateCurrent() }
                }
                RowLayout {
                    anchors { fill: parent; leftMargin: 10; rightMargin: 8 }
                    spacing: 8
                    Rectangle {
                        Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: Theme.corner(6)
                        color: Theme.base
                        LineIcon { anchors.centerIn: parent; width: 14; height: 14; name: row.look.icon; color: row.selected ? Theme.signal : Theme.textSecondary }
                    }
                    ColumnLayout {
                        id: rowText
                        Layout.fillWidth: true; spacing: 2
                        BentoLabel { Layout.fillWidth: true; text: row.modelData.title; font.pixelSize: Theme.sizeText; font.weight: Font.Medium; font.letterSpacing: 0; color: Theme.text; elide: Text.ElideRight }
                        BentoLabel { Layout.fillWidth: true; text: /^\d{4}-\d\d-\d\d$/.test(row.modelData.body) ? qsTr("For %1").arg(Qt.formatDate(new Date(row.modelData.body + "T12:00:00"), "d MMM")) : row.modelData.body; font.pixelSize: Theme.sizeRead; font.weight: Font.Normal; font.letterSpacing: 0; color: Theme.textSecondary; elide: Text.ElideRight }
                    }
                    BentoLabel { text: row.modelData.kind === "clip" ? "" : TimelineService.ageLabel(row.modelData.ts);   /* the clipboard keeps no times */ font.pixelSize: Theme.sizeRead; font.weight: Font.Normal; color: Theme.textSecondary }
                }
            }
        }

        KeyHints {
            Layout.fillWidth: true
            hints: [{ k: "↑↓", t: qsTr("move") }, { k: "Ctrl+Tab", t: qsTr("filter") }, { k: "⏎", t: qsTr("open") }, { k: "Esc", t: qsTr("close") }]
        }
    }
}
