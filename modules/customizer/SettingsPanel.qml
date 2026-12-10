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
    // every tab is always visible; ADVANCED only expands advanced cards and rows inside them
    readonly property var allTabs: [ { v: "home", t: "HOME" }, { v: "bar", t: "BAR" }, { v: "look", t: "STYLE" },
                                     { v: "windows", t: "WINDOWS" }, { v: "system", t: "SYSTEM" } ]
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
        function onSettingsTabChanged() { searchHighlight.clear() }
        function onSettingsOpenChanged() { if (!Ui.settingsOpen) searchHighlight.clear() }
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
             : Math.max(220, Math.min(456, panel.width - 24 - 2 * ShellState.bezelWidth))
        height: Ui.settingsH > 0
              ? Math.max(160, Math.min(Ui.settingsH, panel.height - y - 8))
              : Math.min(panel.height - y - 8, navigation.implicitHeight + content.implicitHeight + 58)
        chamfer: Math.min(ShellState.barValue(host.barId, "chamferSize") || 0, 16)
        radius: Math.min(inh("cornerRadius", 8), 12)   // a pill bar (radius 999) must not turn the panel into a capsule
        // a reading surface: the bar's own opacity (often ~0.78) is only a ceiling here, never a floor; without blur,
        // terminal text behind the panel showed through its rows (audit 2026-12-08)
        panelOpacity: Math.max(Hypr.blurEnabled ? 0.84 : 0.96, inh("opacity", Hypr.blurEnabled ? 0.84 : 0.96))
        fillMode: Hypr.blurEnabled ? "glass" : "solid"
        focus: true
        onVisibleChanged: if (visible) forceActiveFocus()
        Keys.onEscapePressed: Ui.settingsOpen = false
        Keys.onPressed: (event) => {
            if ((event.modifiers & Qt.ControlModifier) && (event.key === Qt.Key_K || event.key === Qt.Key_F)) { settingsSearch.focusInput(); event.accepted = true }
            else if (event.key === Qt.Key_Slash && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier)) && Window.window?.activeFocusItem?.cursorPosition === undefined) { settingsSearch.focusInput(); event.accepted = true }
            else if ((event.modifiers & Qt.AltModifier) && event.key >= Qt.Key_1 && event.key <= Qt.Key_5) { Ui.settingsTab = panel.allTabs[event.key - Qt.Key_1].v; panel.scrollTop(); event.accepted = true }
            else if ((event.modifiers & Qt.ControlModifier) && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)) {
                const idx = panel.allTabs.findIndex(t => t.v === host.activeTab)
                const step = event.key === Qt.Key_Backtab ? -1 : 1
                Ui.settingsTab = panel.allTabs[((idx >= 0 ? idx : 0) + step + panel.allTabs.length) % panel.allTabs.length].v
                panel.scrollTop(); event.accepted = true
            } else if (event.key === Qt.Key_PageDown || event.key === Qt.Key_PageUp) {
                const maxY = Math.max(0, flick.contentHeight - flick.height)
                const delta = Math.round(flick.height * 0.75) * (event.key === Qt.Key_PageDown ? 1 : -1)
                flick.contentY = Math.max(0, Math.min(maxY, flick.contentY + delta))
                event.accepted = true
            }
        }

        ColumnLayout {
            id: navigation
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: Theme.spaceLg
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
                CustomizerLabel {
                    visible: host.changedCount > 0 && ShellState.sessionChanges === 0   // UNDO takes its place in the header
                    text: host.changedCount + " CHANGED"
                    color: Theme.signalInk
                    font.pixelSize: Theme.sizeSm
                    Layout.alignment: Qt.AlignVCenter
                }
                CustomizerChoice {
                    visible: ShellState.sessionChanges > 0
                    text: "UNDO " + ShellState.sessionChanges
                    hint: "Undo every change made since you opened settings (changes made outside settings stay)"
                    Accessible.name: qsTr("Undo this session's changes")
                    Layout.fillWidth: false; implicitWidth: 66; implicitHeight: 24
                    onPicked: host.revertSession()
                }
                CustomizerChoice { text: "ADVANCED"; active: Ui.settingsAdvanced; hint: "Expand the advanced options inside each section (search finds them either way)"; Layout.fillWidth: false; implicitWidth: 70; implicitHeight: 24; onPicked: Ui.settingsAdvanced = !Ui.settingsAdvanced }
                CustomizerChoice { text: "RESET POS"; hint: "Reset the panel position and size"; Accessible.name: qsTr("Reset panel position"); Layout.fillWidth: false; implicitWidth: 66; implicitHeight: 24; onPicked: panel.resetPos() }
                CustomizerChoice { text: "EDIT"; hint: "Toggle bar editing and drag modules between sections"; active: Ui.editMode; Layout.fillWidth: false; implicitWidth: 58; implicitHeight: 24; onPicked: Ui.editMode = !Ui.editMode }
                CustomizerChoice { text: "✕"; hint: "Close settings"; Layout.fillWidth: false; implicitWidth: 24; onPicked: Ui.settingsOpen = false }
            }

            RowLayout {
                Layout.fillWidth: true; spacing: 3
                Repeater {
                    model: panel.allTabs
                    CustomizerChoice { required property var modelData; text: modelData.t; implicitHeight: 24
                                       active: host.activeTab === modelData.v; onPicked: { Ui.settingsTab = modelData.v; flick.contentY = 0 } }
                }
            }
            SettingsSearchField { id: settingsSearch; onAccepted: searchPopup.jumpCurrent() }
        }

        Flickable {
            id: flick
            anchors.top: navigation.bottom
            anchors.bottom: footerBar.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: Theme.spaceLg
            anchors.topMargin: Theme.spaceMd
            anchors.bottomMargin: Theme.spaceXs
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
            Controls.ScrollBar.vertical: ChameleonScrollBar {}

            ColumnLayout {
                id: content
                width: flick.width - 6
                spacing: Theme.spaceXl

                FirstRunTips {}

                // Sub-tabs (loaded modularly from modules/customizer/)
                HomeTab      { visible: host.activeTab === "home";     ctx: host }
                BarDecalsTab { visible: host.activeTab === "bar";      ctx: host }
                StyleTab     { visible: host.activeTab === "look";     ctx: host }
                WindowsTab   { visible: host.activeTab === "windows";  ctx: host }
                SystemTab    { visible: host.activeTab === "system";   ctx: host }
            }

            Rectangle {
                id: searchHighlight
                z: 80; enabled: false; radius: Theme.radiusMd
                color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16)
                border.width: 1.5; border.color: Theme.signal
                opacity: 0; visible: opacity > 0.01
                property var targetItem: null
                Rectangle { anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: Theme.spaceXxs } width: 3; radius: 1.5; color: Theme.signal }
                function syncBounds() {
                    if (!targetItem || !targetItem.visible) return
                    const pos = targetItem.mapToItem(flick.contentItem, 0, 0)
                    x = Math.max(0, pos.x - 4)
                    y = Math.max(0, pos.y - 4)
                    width = Math.min(flick.width - 4, Math.max(24, targetItem.width + 8))
                    height = Math.max(18, targetItem.height + 8)
                }
                function highlight(item) {
                    targetItem = item
                    syncBounds()
                    highlightSeq.restart()
                }
                function clear() {
                    highlightSeq.stop()
                    opacity = 0
                    targetItem = null
                }
                Timer { id: hlSyncTimer; interval: 80; repeat: true; running: searchHighlight.visible && searchHighlight.targetItem !== null; onTriggered: searchHighlight.syncBounds() }
                SequentialAnimation {
                    id: highlightSeq
                    NumberAnimation { target: searchHighlight; property: "opacity"; to: 1.0; duration: Theme.animMs(140); easing.type: Easing.OutCubic }
                    NumberAnimation { target: searchHighlight; property: "opacity"; to: 0.58; duration: Theme.animMs(260); easing.type: Easing.InOutSine }
                    NumberAnimation { target: searchHighlight; property: "opacity"; to: 1.0; duration: Theme.animMs(260); easing.type: Easing.InOutSine }
                    PauseAnimation { duration: 1800 }
                    NumberAnimation { target: searchHighlight; property: "opacity"; to: 0.0; duration: Theme.animMs(650); easing.type: Easing.OutCubic }
                    ScriptAction { script: searchHighlight.targetItem = null }
                }
            }
        }

        RowLayout {
            id: footerBar
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Theme.spaceLg; bottomMargin: 7 }
            height: 22; spacing: Theme.spaceSm
            Kbd { text: "ALT+1-5" }
            CustomizerLabel { text: "TABS"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
            Kbd { text: "CTRL+K" }
            CustomizerLabel { text: "SEARCH"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
            Kbd { text: "ESC" }
            CustomizerLabel { text: "CLOSE"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
            Item { Layout.fillWidth: true }
            CustomizerChoice {
                visible: flick.contentY > 140
                text: "↑ TOP"
                hint: "Scroll back to top"
                Layout.fillWidth: false; implicitWidth: 50; implicitHeight: 24
                onPicked: panel.scrollTop()
            }
        }

        PanelResizeGrips { panel: panel }
        SettingsSearchPopup { id: searchPopup; flick: flick; contentArea: content; below: navigation; highlightOverlay: searchHighlight }
    }
}
