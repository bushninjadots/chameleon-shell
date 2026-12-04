pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services
import qs.components
import "../PenBar.js" as PenBar

// SettingsPanel — the SYS.CFG window, extracted from RuntimeCustomizer (WS2 performance). RuntimeCustomizer keeps the
// state, IPC and the 10 s auto-revert; this window (~3,300 controls, ~80 MB) is created on the first open and kept.
PanelWindow {
    id: panel
    required property var host
    function scrollTop() { flick.contentY = 0 }
    function focusSearch() { settingsSearch.focusInput() }
    Component.onCompleted: if (host.pendingFocusSearch) { host.pendingFocusSearch = false; Qt.callLater(focusSearch) }
    visible: Ui.settingsOpen
    screen: host.screenNow
    // full-screen transparent layer; the chassis is what moves, so dragging never fights the compositor
    anchors { top: true; bottom: true; left: true; right: true }
    readonly property string outputName: screen ? screen.name : ""
    readonly property var allTabs: [ { v: "home", t: "HOME" }, { v: "bar", t: "BAR" }, { v: "look", t: "LOOK" },
                                     { v: "windows", t: "WINDOWS" } ]
    readonly property var simpleTabs: [ { v: "home", t: "HOME" }, { v: "bar", t: "BAR" }, { v: "look", t: "LOOK" } ]
    readonly property real homeX: Math.ceil(ShellState.bezelWidth) + 8
    readonly property real homeY: Math.max(ShellState.barExclusiveExtent("top", panel.outputName), ShellState.bezelCutTop, ShellState.barInFrame("top") ? 0 : ShellState.topBarReservedHeight) + 6
    readonly property real maxX: Math.max(4, panel.width - chassis.width - 4)
    readonly property real maxY: Math.max(4, panel.height - 160)
    function targetX() { return Math.max(4, Math.min(panel.maxX, Ui.settingsX >= 0 ? Ui.settingsX : panel.homeX)) }
    function targetY() { return Math.max(4, Math.min(panel.maxY, Ui.settingsY >= 0 ? Ui.settingsY : panel.homeY)) }
    function moveTo(x, y) {
        Ui.settingsX = Math.max(4, Math.min(panel.maxX, x))
        Ui.settingsY = Math.max(4, Math.min(panel.maxY, y))
        posSave.restart()
    }
    function resetPos() { Ui.settingsX = -1; Ui.settingsY = -1; Ui.settingsW = -1; Ui.settingsH = -1; posSave.restart() }
    function resizeTo(w, h) {
        if (w > 0) Ui.settingsW = Math.max(320, Math.min(560, w, panel.width - 16))
        if (h > 0) Ui.settingsH = Math.max(160, Math.min(h, panel.height - panel.targetY() - 8))
        posSave.restart()
    }
    exclusionMode: ExclusionMode.Ignore
    mask: Region { x: chassis.x; y: chassis.y; width: chassis.width; height: chassis.height }
    color: "transparent"
    WlrLayershell.namespace: "chameleon-cfg"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    FileView {
        id: posFile
        path: Quickshell.env("HOME") + "/.local/state/chameleon/settings-window.json"
        atomicWrites: true
        printErrors: false
        onLoaded: {
            try {
                const j = JSON.parse(posFile.text())
                if (Number.isFinite(j.x) && Number.isFinite(j.y)) { Ui.settingsX = j.x; Ui.settingsY = j.y }
                if (Number.isFinite(j.w)) Ui.settingsW = j.w
                if (Number.isFinite(j.h)) Ui.settingsH = j.h
                Ui.settingsAdvanced = j.adv === true
                Ui.settingsTipsSeen = j.tips === true
            } catch (e) {}
        }
    }
    Connections {
        target: Ui
        function onSettingsAdvancedChanged() { posSave.restart() }
        function onSettingsTipsSeenChanged() { posSave.restart() }
    }
    Timer {
        id: posSave; interval: 400
        onTriggered: posFile.setText(JSON.stringify({
            x: Math.round(Ui.settingsX), y: Math.round(Ui.settingsY),
            w: Math.round(Ui.settingsW), h: Math.round(Ui.settingsH),
            adv: Ui.settingsAdvanced, tips: Ui.settingsTipsSeen
        }) + "\n")
    }

    AdaptiveContainer {
        id: chassis
        barId: host.barId
        x: panel.targetX()
        y: panel.targetY()
        width: Ui.settingsW > 0
             ? Math.max(320, Math.min(560, Ui.settingsW, panel.width - 16))
             : Math.max(220, Math.min(416, panel.width - 24 - 2 * ShellState.bezelWidth))
        height: Ui.settingsH > 0
              ? Math.max(160, Math.min(Ui.settingsH, panel.height - y - 8))
              : Math.min(panel.height - y - 8, navigation.implicitHeight + content.implicitHeight + 32)
        chamfer: Math.min(ShellState.barValue(host.barId, "chamferSize") || 0, 16)
        radius: Math.min(inh("cornerRadius", 8), 12)   // a pill bar (radius 999) must not turn the panel into a capsule
        panelOpacity: inh("opacity", 0.97)
        fillMode: "solid"
        focus: true
        onVisibleChanged: if (visible) forceActiveFocus()
        Keys.onEscapePressed: Ui.settingsOpen = false
        Keys.onPressed: (event) => { if (event.key === Qt.Key_K && (event.modifiers & Qt.ControlModifier)) { settingsSearch.focusInput(); event.accepted = true } }

        ColumnLayout {
            id: navigation
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 12
            spacing: 7

            // Header + quick triggers
            RowLayout {
                Layout.fillWidth: true; spacing: 5
                ColumnLayout {
                    id: titleCol
                    Layout.fillWidth: true; Layout.minimumWidth: 40; spacing: 1   // the subtitle elides; the chips keep their width
                    CustomizerLabel { text: ":: SYS.CFG"; font.pixelSize: Theme.sizeLg }
                    CustomizerLabel {
                        readonly property string style: ShellState.layout.barStyle || "classic"
                        readonly property var pen: PenBar.resolve(ShellState.layout, style)
                        text: (style !== "classic" ? style.toUpperCase() + " · " + String(pen.edge).toUpperCase() + " " + pen.height + " PX"
                                                   : (host.bar().shape || "islands").toUpperCase() + " · BOTTOM " + (ShellState.bar("bottom").mode || "off").toUpperCase())
                              + (host.changedCount > 0 ? " · " + host.changedCount + " CHANGED" : "")
                        color: Theme.muted; font.pixelSize: Theme.sizeRead
                        Layout.fillWidth: true; elide: Text.ElideRight   // "· 19 CHANGED" pushed the header (and every row under it) off the panel
                    }

                    // drag the whole panel by its header (the chassis moves inside a fixed full-screen layer)
                    DragHandler {
                        target: null
                        property real startX: 0
                        property real startY: 0
                        onActiveChanged: {
                            if (active) { startX = chassis.x; startY = chassis.y }
                            else posSave.restart()
                        }
                        onTranslationChanged: if (active) panel.moveTo(startX + translation.x, startY + translation.y)
                    }
                    HoverHandler { cursorShape: Qt.SizeAllCursor }
                }
                CustomizerChoice { text: "ADVANCED"; active: Ui.settingsAdvanced; hint: "Show every option (search finds them either way)"; Layout.fillWidth: false; implicitWidth: 70; implicitHeight: 20; onPicked: Ui.settingsAdvanced = !Ui.settingsAdvanced }
                CustomizerChoice { text: "HOME"; hint: "Reset the panel position and size"; Layout.fillWidth: false; implicitWidth: 40; implicitHeight: 20; onPicked: panel.resetPos() }
                CustomizerChoice { text: "EDIT"; hint: "Toggle bar editing and drag modules between sections"; active: Ui.editMode; Layout.fillWidth: false; implicitWidth: 58; implicitHeight: 20; onPicked: Ui.editMode = !Ui.editMode }
                CustomizerChoice { text: "✕"; hint: "Close settings"; Layout.fillWidth: false; implicitWidth: 24; onPicked: Ui.settingsOpen = false }
            }

            // Simple mode keeps three tabs; Frames/Windows are reachable from Home or ADVANCED.
            Connections {
                target: Ui
                function onSettingsAdvancedChanged() {
                    if (!Ui.settingsAdvanced && Ui.settingsTab === "windows") Ui.settingsTab = "home"
                }
                function onSettingsTabChanged() {
                    if (Ui.settingsTab === "windows" && !Ui.settingsAdvanced) Ui.settingsAdvanced = true
                }
            }

            // 5 Modular Tabs
            RowLayout {
                Layout.fillWidth: true; spacing: 3
                Repeater {
                    model: Ui.settingsAdvanced ? panel.allTabs : panel.simpleTabs
                    CustomizerChoice { required property var modelData; text: modelData.t; implicitHeight: 21
                                       active: host.activeTab === modelData.v; onPicked: { Ui.settingsTab = modelData.v; flick.contentY = 0 } }
                }
            }
            SettingsSearchField { id: settingsSearch; onAccepted: searchPopup.jumpCurrent() }
        }

        Flickable {
            id: flick
            anchors.top: navigation.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 12
            anchors.topMargin: 8
            contentWidth: width
            contentHeight: content.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            readonly property Item focusTarget: Window.window?.activeFocusItem || null
            onFocusTargetChanged: {
                let item = focusTarget
                while (item && item !== content) item = item.parent
                if (!item) return
                const y = focusTarget.mapToItem(content, 0, 0).y
                const bottom = y + focusTarget.height
                if (y < contentY) contentY = Math.max(0, y - 4)
                else if (bottom > contentY + height)
                    contentY = Math.min(Math.max(0, contentHeight - height), bottom - height + 4)
            }
            Controls.ScrollBar.vertical: Controls.ScrollBar { width: 6; policy: Controls.ScrollBar.AsNeeded }

            ColumnLayout {
                id: content
                width: flick.width - 6
                spacing: 16

                FirstRunTips {}

                // Sub-tabs (loaded modularly from modules/customizer/)
                HomeTab      { visible: host.activeTab === "home";     ctx: host }
                BarDecalsTab { visible: host.activeTab === "bar";      ctx: host }
                ColumnLayout {                                  // LOOK: colours, glass, motion, corners, borders
                    id: lookTab
                    readonly property var ctx: host
                    readonly property string settingsTab: "look"
                    visible: host.activeTab === "look"
                    Layout.fillWidth: true
                    spacing: 16
                    ThemeTab     { ctx: host }
                    DecalsFxCard { tab: lookTab }
                    PenTab { ctx: host }
                }
                ColumnLayout {                                  // WINDOWS: screen frame, focus frames, compositor
                    id: windowsTab
                    readonly property var ctx: host
                    readonly property string settingsTab: "windows"
                    visible: host.activeTab === "windows"
                    Layout.fillWidth: true
                    spacing: 16
                    FramesTab { ctx: host }
                    HyprTab   { ctx: host }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
                RowLayout {
                    Layout.fillWidth: true; spacing: 4
                    CustomizerChoice { text: "↺ THEME"; hint: "Reset colours, contrast and motion to factory defaults"; onPicked: host.resetDomain("theme", "theme") }
                    CustomizerChoice { text: "↺ SHAPE"; hint: "Reset corner, border and notch geometry"; onPicked: host.resetDomain("geometry", "shape") }
                    CustomizerChoice { text: "↺ LAYOUT"; hint: "Reset bar modules, shapes and presets"; onPicked: host.resetDomain("layout", "layout") }
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 6
                    CustomizerChoice { text: "↺ SAFE RESET"; hint: "Restore all shell defaults. You have 10 seconds to undo."; onPicked: host.risky("Reset to safe defaults", () => { ShellState.resetSafe(); Hypr.refreshRuntime() }) }
                    CustomizerChoice { text: "CONFIG"; hint: "Open the state folder"; onPicked: Quickshell.execDetached(["xdg-open", ShellState.dir]) }
                    CustomizerChoice { text: "CLOSE  [ESC]"; onPicked: Ui.settingsOpen = false }
                }
            }
        }

        PanelResizeGrips { panel: panel }
        SettingsSearchPopup { id: searchPopup; flick: flick; contentArea: content; below: navigation }
    }
}
