pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services
import qs.components
import qs.modules.bento
import qs.modules.apart
import "SettingsNav.js" as Nav

// SettingsPanel — the SYS.CFG desktop settings window. Wide (>= 620 px) uses a two-pane split
// with SettingsSidebar on the left and a spacious scrollable canvas on the right; narrow falls back
// to a single-column top bar. Taken apart (layout.settingsLook "apart", modules/apart/ApartStage.qml) the same pages are the
// words beside a layer of the desktop, and the window covers the screen.
PanelWindow {
    id: panel
    required property var host
    function scrollTop() { flick.contentY = 0 }
    readonly property bool apart: ((ShellState.layout || {}).settingsLook || "apart") === "apart"
    readonly property var stage: stageLoader.item
    readonly property bool wordsShown: !apart || Boolean(stage && stage.mode === "one")
    function focusWords() { if (apart && stage && stage.mode !== "one") stage.forceActiveFocus(); else chassis.forceActiveFocus() }
    function jump(n) { searchPopup.jumpIndex(n) }
    function jumpCommon(c) { searchPopup.jumpCommon(c) }
    onApartChanged: if (apart && visible) Qt.callLater(focusWords)
    function focusSearch() {
        if (panel.apart) { if (stage) stage.find() }
        else if (panel.wideMode) sidebar.searchField.focusInput()
        else compactNav.searchField.focusInput()
        Qt.callLater(panel.beginPreloadTabs)
    }
    property var visitedTabs: ({ home: true })
    property bool _preloadStarted: false
    property var _preloadQueue: []
    readonly property var _tabKeys: ["home", "look", "bar", "desktop", "windows", "panels", "system"]
    readonly property bool allTabsLoaded: _preloadStarted && _preloadQueue.length === 0 && indexRev >= _tabKeys.length && host.sectionsBuilding === 0
    property int indexRev: 0
    readonly property bool wideMode: !apart && chassis.width >= 620
    onWideModeChanged: host.sidebarSections = panel.wideMode
    function beginPreloadTabs() {
        if (_preloadStarted) return
        _preloadStarted = true
        host.leanSections = false
        _preloadQueue = _tabKeys.filter(k => !visitedTabs[k])
        if (_preloadQueue.length > 0) preloadTimer.restart()
    }
    Timer {
        id: preloadTimer; interval: 24
        onTriggered: {
            if (!panel._preloadQueue.length) return
            const next = panel._preloadQueue[0]
            panel._preloadQueue = panel._preloadQueue.slice(1)
            panel.markVisited(next)
            if (panel._preloadQueue.length) preloadTimer.restart()
        }
    }
    function markVisited(tab) {
        if (!tab || visitedTabs[tab]) return
        const next = Object.assign({}, visitedTabs); next[tab] = true; visitedTabs = next
    }
    Component.onCompleted: {
        host.sidebarSections = panel.wideMode
        if (visible) home = _now
        markVisited(host.activeTab)
        if (host.pendingFocusSearch) { host.pendingFocusSearch = false; Qt.callLater(focusSearch) }
        else if (Ui.settingsQuery) Qt.callLater(beginPreloadTabs)   // opened with a query already set: stage unvisited tabs
    }
    visible: Ui.settingsOpen
    onVisibleChanged: {
        home = visible ? _now : null
        host.sidebarSections = panel.wideMode
        if (visible) Qt.callLater(focusWords)
    }
    // it stays on the screen it opened on, wherever the mouse goes
    property var home: null
    readonly property var _now: Quickshell.screens.find(s => s.name === host.screenNow?.name) || Quickshell.screens[0] || null
    screen: home && Quickshell.screens.indexOf(home) >= 0 ? home : _now
    anchors { top: true; bottom: true; left: true; right: true }
    readonly property string outputName: screen ? screen.name : ""
    readonly property var allTabs: Nav.TABS
    readonly property string activeTabTitle: {
        for (const t of panel.allTabs) if (t.v === host.activeTab) return t.t
        return "HOME"
    }
    readonly property real homeX: Math.max(Math.ceil(ShellState.bezelWidth) + 8, Math.round((panel.width - chassis.width) / 2))
    readonly property real homeY: Math.max(ShellState.barExclusiveExtent("top", panel.outputName), ShellState.bezelCutTop, ShellState.barInFrame("top") ? 0 : ShellState.topBarReservedHeight) + 12
    readonly property real maxX: Math.max(4, panel.width - chassis.width - 4)
    readonly property real maxY: Math.max(4, panel.height - Math.min(240, panel.height - 8))
    function targetX() { return Math.max(4, Math.min(panel.maxX, Ui.settingsX >= 0 ? Ui.settingsX : panel.homeX)) }
    function targetY() { return Math.max(4, Math.min(panel.maxY, Ui.settingsY >= 0 ? Ui.settingsY : panel.homeY)) }
    function moveTo(x, y) {
        Ui.settingsX = Math.max(4, Math.min(panel.maxX, x))
        Ui.settingsY = Math.max(4, Math.min(panel.maxY, y))
        posSave.restart()
    }
    function resetPos() { Ui.settingsX = -1; Ui.settingsY = -1; Ui.settingsW = -1; Ui.settingsH = -1; posSave.restart() }
    function resizeTo(w, h) {
        if (w > 0) Ui.settingsW = Math.max(360, Math.min(1080, w, panel.width - 24))
        if (h > 0) Ui.settingsH = Math.max(240, Math.min(h, panel.height - panel.targetY() - 12))
        posSave.restart()
    }
    exclusionMode: ExclusionMode.Ignore
    readonly property bool whole: apart && !(stage && stage.peek)
    mask: Region { x: panel.whole ? 0 : chassis.x; y: panel.whole ? 0 : chassis.y; width: panel.whole ? panel.width : chassis.width; height: panel.whole ? panel.height : chassis.height }
    color: "transparent"
    WlrLayershell.namespace: "chameleon-cfg"
    WlrLayershell.layer: WlrLayer.Overlay
    // taken apart you can type at once
    WlrLayershell.keyboardFocus: whole ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand

    FileView {
        id: posFile
        path: ShellState.safeMode ? "" : Quickshell.env("HOME") + "/.local/state/chameleon/settings-window.json"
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
        function onSettingsTabChanged() { searchHighlight.clear(); panel.markVisited(host.activeTab) }
        function onSettingsQueryChanged() { if (Ui.settingsQuery.trim().length > 0) panel.beginPreloadTabs() }
        function onSettingsOpenChanged() {
            if (Ui.settingsOpen) { panel.markVisited(host.activeTab); return }
            searchHighlight.clear(); Ui.settingsSearchError = ""
            if (panel.apart) { Ui.settingsQuery = ""; Ui.settingsTab = "home" }      // it opens on the whole stack
        }
    }
    Timer {
        id: posSave; interval: 400
        onTriggered: if (!ShellState.safeMode) posFile.setText(JSON.stringify({
            x: Math.round(Ui.settingsX), y: Math.round(Ui.settingsY),
            w: Math.round(Ui.settingsW), h: Math.round(Ui.settingsH),
            adv: Ui.settingsAdvanced, tips: Ui.settingsTipsSeen
        }) + "\n")
    }

    Loader { id: stageLoader; anchors.fill: parent; active: panel.apart && panel.visible; sourceComponent: ApartStage { panel: panel; host: panel.host; focus: true } }
    PanelShadows {}
    AdaptiveContainer {
        id: chassis; casts: true
        barId: host.barId
        opacity: panel.wordsShown ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(260); easing.type: Easing.OutCubic } }
        x: panel.apart ? (panel.stage ? panel.stage.words.x : 0) : panel.targetX()
        y: panel.apart ? (panel.stage ? panel.stage.words.y : 0) : panel.targetY()
        width: panel.apart ? (panel.stage ? panel.stage.words.w : 440) : Ui.settingsW > 0
             ? Math.max(1, Math.min(panel.width - 8, Math.max(360, Math.min(1080, Ui.settingsW))))
             : Math.max(1, Math.min(panel.width - 8, Math.max(360, Math.min(820, panel.width - 32 - 2 * ShellState.bezelWidth))))
        height: panel.apart ? (panel.stage ? panel.stage.words.h : 400) : Ui.settingsH > 0
              ? Math.max(1, Math.min(panel.height - y - 8, Math.max(240, Ui.settingsH)))
              : Math.min(panel.height - y - 16, Math.max(520, Math.min(680, Math.round(panel.height * 0.78))))
        chamfer: Math.min(ShellState.barValue(host.barId, "chamferSize") || 0, 16)
        radius: Math.min(inh("cornerRadius", 8), 12)
        panelOpacity: inh("opacity", Hypr.blurEnabled ? 0.80 : 0.92)
        fillMode: inh("fill", Hypr.blurEnabled ? "glass" : "solid") === "none" ? "glass" : inh("fill", Hypr.blurEnabled ? "glass" : "solid")
        focus: !panel.apart
        onVisibleChanged: if (visible) panel.focusWords()

        BentoInkBackdrop {
            anchors.fill: parent; anchors.margins: 2; z: -1
            shown: panel.visible; showAmbientOrb: false; cornerRadius: chassis.radius; silkOpacity: 0.22; settleWhenIdle: true
            useExternalPointer: true; extMousePos: cfgPtrInk.pointerPos; extMouseStrength: cfgPtrInk.pointerStrength
        }
        PointerInkLayer { id: cfgPtrInk; anchors.fill: parent; z: 60; active: panel.visible }
        Keys.onEscapePressed: if (panel.apart && panel.stage) panel.stage.leaveStep(); else Ui.settingsOpen = false
        Keys.onPressed: (event) => {
            if (panel.apart && panel.stage && panel.stage.typed(event, Window.window?.activeFocusItem?.cursorPosition !== undefined)) event.accepted = true
            else if ((event.modifiers & Qt.ControlModifier) && (event.key === Qt.Key_K || event.key === Qt.Key_F)) { panel.focusSearch(); event.accepted = true }
            else if (event.key === Qt.Key_Slash && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier)) && Window.window?.activeFocusItem?.cursorPosition === undefined) { panel.focusSearch(); event.accepted = true }
            else if ((event.modifiers & Qt.AltModifier) && event.key >= Qt.Key_1 && event.key < Qt.Key_1 + panel.allTabs.length) { Ui.settingsTab = panel.allTabs[event.key - Qt.Key_1].v; panel.scrollTop(); event.accepted = true }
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

        SettingsSidebar {
            id: sidebar
            visible: panel.wideMode
            host: panel.host
            panel: panel
            chassis: chassis
            posSave: posSave
            anchors { top: parent.top; bottom: parent.bottom; left: parent.left; margins: 8 }
            width: 204
            onSearchAccepted: searchPopup.jumpCurrent()
        }

        Item {
            id: rightPane
            anchors {
                top: parent.top
                bottom: parent.bottom
                left: panel.wideMode ? sidebar.right : parent.left
                right: parent.right
            }

            Item {
                id: topChrome
                anchors { top: parent.top; left: parent.left; right: parent.right }
                height: panel.wideMode ? wideHeader.implicitHeight : (panel.apart ? apartHead.implicitHeight : compactNav.implicitHeight) + 24

                Item {
                    id: wideHeader; visible: panel.wideMode; anchors.fill: parent; implicitHeight: 46
                    RowLayout {
                        anchors { fill: parent; leftMargin: 16; rightMargin: 12 }
                        spacing: 8
                        Item {
                            Layout.fillWidth: true; Layout.fillHeight: true
                            RowLayout {
                                anchors.fill: parent; spacing: 6
                                CustomizerLabel { text: panel.activeTabTitle; font.pixelSize: Theme.sizeLg; font.weight: Font.Bold; color: Theme.text }
                                CustomizerLabel { readonly property string sec: sidebar.activeSectionOf(panel.host.activeTab); visible: sec.length > 0; text: "/"; color: Theme.muted; font.pixelSize: Theme.sizeText }
                                CustomizerLabel { readonly property string sec: sidebar.activeSectionOf(panel.host.activeTab); visible: sec.length > 0; text: Nav.sectionTitle(panel.host.activeTab, sec); color: Theme.signal; font.pixelSize: Theme.sizeText; font.weight: Font.DemiBold; Layout.fillWidth: true; elide: Text.ElideRight }
                                Item { Layout.fillWidth: true }
                            }
                            DragHandler {
                                target: null; property real startX: 0; property real startY: 0
                                onActiveChanged: { if (active) { startX = chassis.x; startY = chassis.y } else posSave.restart() }
                                onTranslationChanged: if (active) panel.moveTo(startX + translation.x, startY + translation.y)
                            }
                            TapHandler { onDoubleTapped: panel.resetPos() }
                            HoverHandler { cursorShape: Qt.SizeAllCursor }
                        }
                        CustomizerChoice { text: "✕"; hint: "Close settings"; Layout.fillWidth: false; implicitWidth: 26; implicitHeight: 26; onPicked: Ui.settingsOpen = false }
                    }
                    Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 16; rightMargin: 12 } height: 1; color: Theme.hairline; opacity: 0.7 }
                }

                SettingsCompactHeader {
                    id: compactNav; visible: !panel.wideMode && !panel.apart
                    host: panel.host; panel: panel; chassis: chassis; posSave: posSave; flick: flick
                    anchors { top: parent.top; left: parent.left; right: parent.right; margins: 12 }
                    onSearchAccepted: searchPopup.jumpCurrent()
                }
                ApartHeader { id: apartHead; visible: panel.apart; host: panel.host; stage: panel.stage; anchors { top: parent.top; left: parent.left; right: parent.right; margins: 12 } }
            }

            Flickable {
                id: flick
                anchors { top: topChrome.bottom; bottom: footerDivider.top; left: parent.left; right: parent.right }
                anchors.leftMargin: panel.wideMode ? 16 : 12
                anchors.rightMargin: panel.wideMode ? 12 : 12
                anchors.topMargin: panel.wideMode ? 12 : 8
                anchors.bottomMargin: 6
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
                    else if (bottom > contentY + height) contentY = Math.min(Math.max(0, contentHeight - height), bottom - height + 4)
                }
                Controls.ScrollBar.vertical: ChameleonScrollBar {}

                ColumnLayout {
                    id: content
                    width: flick.width - 8
                    spacing: 12

                    Rectangle {
                        visible: Ui.settingsSearchError.length > 0 || Object.keys(ShellState.saveErrors).length > 0
                        Layout.fillWidth: true; implicitHeight: statusRow.implicitHeight + 16; radius: Theme.corner(5)
                        color: Theme.elevated; border.width: 1; border.color: Theme.warning
                        RowLayout {
                            id: statusRow; anchors.fill: parent; anchors.margins: 8
                            CustomizerLabel {
                                Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Theme.sizeText; color: Theme.warning
                                text: Object.keys(ShellState.saveErrors).length ? qsTr("Unsaved settings: %1").arg(Object.keys(ShellState.saveErrors).join(", ")) : Ui.settingsSearchError
                            }
                            CustomizerChoice {
                                visible: Object.keys(ShellState.saveErrors).length > 0; Layout.fillWidth: false; implicitWidth: 84
                                text: qsTr("RETRY"); onPicked: ShellState.retryFailedSaves()
                            }
                            CustomizerChoice { visible: !Object.keys(ShellState.saveErrors).length; Layout.fillWidth: false; implicitWidth: 32; text: "✕"; hint: qsTr("Dismiss search message"); onPicked: Ui.settingsSearchError = "" }
                        }
                    }
                    ApartOften { visible: panel.apart && count > 0; stage: panel.stage; panel: panel }
                    FirstRunTips { onHome: panel.host.activeTab === "home" }

                    Loader { Layout.fillWidth: true; asynchronous: !visible; visible: panel.host.activeTab === "home"; active: Boolean(panel.visitedTabs["home"]); onLoaded: panel.indexRev++; sourceComponent: HomeTab { ctx: panel.host } }
                    Loader { Layout.fillWidth: true; asynchronous: !visible; visible: panel.host.activeTab === "look"; active: Boolean(panel.visitedTabs["look"]); onLoaded: panel.indexRev++; sourceComponent: LookTab { ctx: panel.host } }
                    Loader { Layout.fillWidth: true; asynchronous: !visible; visible: panel.host.activeTab === "bar"; active: Boolean(panel.visitedTabs["bar"]); onLoaded: panel.indexRev++; sourceComponent: BarDecalsTab { ctx: panel.host } }
                    Loader { Layout.fillWidth: true; asynchronous: !visible; visible: panel.host.activeTab === "desktop"; active: Boolean(panel.visitedTabs["desktop"]); onLoaded: panel.indexRev++; sourceComponent: DesktopTab { ctx: panel.host } }
                    Loader { Layout.fillWidth: true; asynchronous: !visible; visible: panel.host.activeTab === "windows"; active: Boolean(panel.visitedTabs["windows"]); onLoaded: panel.indexRev++; sourceComponent: WindowsTab { ctx: panel.host } }
                    Loader { Layout.fillWidth: true; asynchronous: !visible; visible: panel.host.activeTab === "panels"; active: Boolean(panel.visitedTabs["panels"]); onLoaded: panel.indexRev++; sourceComponent: PanelsTab { ctx: panel.host } }
                    Loader { Layout.fillWidth: true; asynchronous: !visible; visible: panel.host.activeTab === "system"; active: Boolean(panel.visitedTabs["system"]); onLoaded: panel.indexRev++; sourceComponent: SystemTab { ctx: panel.host } }
                }

                SettingsHighlight { id: searchHighlight; flick: flick }
            }

            Rectangle {
                id: footerDivider
                anchors { left: parent.left; right: parent.right; bottom: footerBar.top; leftMargin: panel.wideMode ? 16 : 12; rightMargin: 12; bottomMargin: 4 }
                height: panel.wideMode ? 1 : 0
                color: Theme.hairline
                opacity: 0.65
            }

            RowLayout {
                id: footerBar; visible: !panel.apart
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: panel.wideMode ? 16 : 12; rightMargin: 12; bottomMargin: 8 }
                height: visible ? 24 : 0; spacing: 6
                Kbd { text: "ALT+1-" + panel.allTabs.length }
                CustomizerLabel { text: "TABS"; color: Theme.muted; font.pixelSize: Theme.sizeSm }
                Kbd { text: "CTRL+K" }
                CustomizerLabel { text: "SEARCH"; color: Theme.muted; font.pixelSize: Theme.sizeSm }
                Kbd { text: "ESC" }
                CustomizerLabel { text: "CLOSE"; color: Theme.muted; font.pixelSize: Theme.sizeSm }
                Item { Layout.fillWidth: true }
                CustomizerChoice { visible: flick.contentY > 140; text: "↑ TOP"; hint: "Scroll back to top"; Layout.fillWidth: false; implicitWidth: 50; implicitHeight: 24; onPicked: panel.scrollTop() }
            }

            SettingsSearchPopup { id: searchPopup; onLost: panel.beginPreloadTabs(); flick: flick; contentArea: content; below: topChrome; highlightOverlay: searchHighlight; rev: panel.indexRev; allowed: !panel.apart }
        }

        PanelResizeGrips { panel: panel; visible: !panel.apart }
    }
}
