pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import "../bar/ModuleCatalog.js" as Catalog
import "AppDockLogic.js" as ADL

// AppDock — Optional auto-hide floating Inkform application dock (pinned + running apps, parabolic hover lift).
PanelWindow {
    id: win

    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    screen: screenNow

    readonly property var cfg: (ShellState.layout && ShellState.layout.appDock) || ({})
    readonly property bool dockEnabled: cfg.enabled === true
    readonly property bool autoHide: cfg.autoHide !== false
    readonly property bool magnifyOn: cfg.magnification !== false
    readonly property bool showRunning: cfg.showRunning !== false
    readonly property int iconSize: Math.max(26, Math.min(54, Math.round(cfg.iconSize || 38)))
    readonly property var pins: Array.isArray(ShellState.layout.pinnedApps) ? ShellState.layout.pinnedApps : Catalog.defaultPinnedApps
    readonly property var items: ADL.mergeItems(pins, Hypr.clients, showRunning)

    property int hoverIdx: -1
    property int menuIdx: -1
    property bool holding: false
    readonly property bool revealed: dockEnabled && (!autoHide || edgeHov.hovered || dockHov.hovered || menuIdx >= 0 || holding)
    property real revealT: revealed ? 1 : 0
    Behavior on revealT { NumberAnimation { duration: Theme.animMs(170); easing.type: Easing.OutCubic } }

    Timer { id: hideHold; interval: 420; onTriggered: win.holding = false }
    onHoverIdxChanged: { if (hoverIdx >= 0) { holding = true; hideHold.restart() } }

    Component.onCompleted: { Hypr.windowUsers += 1; Hypr.refreshWindows() }
    Component.onDestruction: Hypr.windowUsers = Math.max(0, Hypr.windowUsers - 1)

    visible: dockEnabled
    anchors.bottom: true
    margins.bottom: ShellState.bottomBarReservedHeight + 6 + Ui.petLift(win.screenNow) - room
    readonly property bool tucked: autoHide && !revealed && revealT <= 0.02
    readonly property real room: tucked ? 0 : Shadows.room      // around the dock, for its shadow
    readonly property int barH: iconSize + 24
    implicitWidth: 2 * room + Math.min(win.screen ? win.screen.width - 32 : 1600, Math.max(240, rowLay.implicitWidth + 36))
    implicitHeight: tucked ? 6 : 2 * room + barH + (menuIdx >= 0 ? 38 : 6)
    mask: Region { item: stage }
    exclusiveZone: autoHide ? 0 : (barH + 10)
    color: "transparent"
    WlrLayershell.namespace: "chameleon-app-dock"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    HoverHandler {
        id: edgeHov
        onHoveredChanged: if (!hovered && win.autoHide) { win.holding = true; hideHold.restart() }
    }

    function launchOrFocus(item) {
        if (!item) return
        if (!item.running || !item.windows.length) {
            AppCatalog.launch(item.appId)
            return
        }
        const wins = item.windows
        const nextWin = (item.focused && wins.length > 1) ? wins[1] : wins[0]
        if (!nextWin || !nextWin.address) return
        const addr = "address:" + nextWin.address
        if (Hypr.lua) Hyprland.dispatch("hl.dsp.focus({ window = " + JSON.stringify(addr) + " })")
        else Hyprland.dispatch("focuswindow " + addr)
    }

    function togglePin(item) {
        if (!item) return
        const base = (Array.isArray(ShellState.layout.pinnedApps) ? ShellState.layout.pinnedApps : Catalog.defaultPinnedApps).slice()
        const key = ADL.normKey(item.appId)
        const idx = base.findIndex(x => ADL.normKey(x) === key)
        if (idx >= 0) base.splice(idx, 1)
        else base.push(item.appId)
        ShellState.set("layout", "pinnedApps", base)
    }

    function closeAll(item) {
        if (!item || !item.windows) return
        for (let i = 0; i < item.windows.length; i++) {
            if (item.windows[i].address) Hypr.closeWindow(item.windows[i].address)
        }
    }

    readonly property var menuItem: (menuIdx >= 0 && menuIdx < items.length) ? items[menuIdx] : null

    PanelShadows { part: "dock" }
    Item {
        id: stage
        anchors { fill: parent; margins: win.room }

        Rectangle {
            visible: win.menuItem !== null && win.revealed
            anchors { bottom: dockCard.top; bottomMargin: 6; horizontalCenter: dockCard.horizontalCenter }
            width: menuRow.implicitWidth + 16; height: 28; radius: Theme.corner(7)
            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.94)
            border.width: 1; border.color: Theme.outlineOf(Theme.text, 0.2)
            Row {
                id: menuRow; anchors.centerIn: parent; spacing: 8; rightPadding: -6   // the last hit area reaches into the edge
                Text { textFormat: Text.PlainText; text: win.menuItem ? AppCatalog.labelFor(win.menuItem.appId) : ""; anchors.verticalCenter: parent.verticalCenter; color: Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold } }
                MouseArea {
                    width: nl.implicitWidth + 10; height: 24; cursorShape: Qt.PointingHandCursor   // 20 px chip, 24 px hit area
                    Rectangle { anchors { fill: parent; topMargin: 2; bottomMargin: 2 } radius: Theme.corner(4); color: Theme.surface }
                    Text { id: nl; anchors.centerIn: parent; text: qsTr("New"); color: Theme.text; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold } }
                    Accessible.role: Accessible.Button; Accessible.name: qsTr("Open a new window"); Accessible.onPressAction: act()
                    function act() { if (win.menuItem) AppCatalog.launch(win.menuItem.appId); win.menuIdx = -1 }
                    onClicked: act()
                }
                MouseArea {
                    width: pl.implicitWidth + 10; height: 24; cursorShape: Qt.PointingHandCursor   // 20 px chip, 24 px hit area
                    Rectangle { anchors { fill: parent; topMargin: 2; bottomMargin: 2 } radius: Theme.corner(4); color: Theme.surface }
                    Text { id: pl; anchors.centerIn: parent; text: (win.menuItem && win.menuItem.pinned) ? qsTr("Unpin") : qsTr("Pin"); color: Theme.signal; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold } }
                    Accessible.role: Accessible.Button; Accessible.name: (win.menuItem && win.menuItem.pinned) ? qsTr("Unpin from the dock") : qsTr("Pin to the dock"); Accessible.onPressAction: act()
                    function act() { if (win.menuItem) win.togglePin(win.menuItem); win.menuIdx = -1 }
                    onClicked: act()
                }
                MouseArea {
                    visible: Boolean(win.menuItem && win.menuItem.running)
                    width: cl.implicitWidth + 10; height: 24; cursorShape: Qt.PointingHandCursor   // 20 px chip, 24 px hit area
                    Rectangle { anchors { fill: parent; topMargin: 2; bottomMargin: 2 } radius: Theme.corner(4); color: Qt.rgba(Theme.warning.r, Theme.warning.g, Theme.warning.b, 0.2) }
                    Text { id: cl; anchors.centerIn: parent; text: qsTr("Close"); color: Theme.warning; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold } }
                    Accessible.role: Accessible.Button; Accessible.name: qsTr("Close all windows"); Accessible.onPressAction: act()
                    function act() { if (win.menuItem) win.closeAll(win.menuItem); win.menuIdx = -1 }
                    onClicked: act()
                }
                MouseArea {
                    width: 24; height: 24; cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.Button; Accessible.name: qsTr("Close this menu"); Accessible.onPressAction: win.menuIdx = -1
                    LineIcon { anchors { centerIn: parent; horizontalCenterOffset: -3 } name: "close"; width: 9; height: 9; color: Theme.muted }
                    onClicked: win.menuIdx = -1
                }
            }
        }

        AdaptiveContainer {
            id: dockCard; casts: true
            anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
            width: Math.min(parent.width, rowLay.implicitWidth + 24)
            height: win.barH
            fillMode: "glass"
            barId: "top"
            radius: Theme.corner(12)
            chamfer: Math.min(inh("chamferSize", 0), 8)
            panelOpacity: inh("opacity", 0.84)
            borderMode: "hairline"
            opacity: win.revealT
            visible: win.revealT > 0.02
            transform: Translate { y: Theme.reducedMotion ? 0 : (1 - win.revealT) * (win.barH + 14) }

            HoverHandler { id: dockHov; onHoveredChanged: if (!hovered) win.hoverIdx = -1 }
            PointerInkLayer { anchors.fill: parent; z: 30; active: dockCard.visible }

            Row {
                id: rowLay
                anchors.centerIn: parent
                spacing: 6

                Repeater {
                    model: win.items
                    delegate: Item {
                        id: slot
                        required property var modelData
                        required property int index
                        readonly property var entry: AppCatalog.entryForClass(modelData.cls) || AppCatalog.entryFor(modelData.appId)
                        readonly property real magScale: ADL.magnifyScale(index, win.hoverIdx, win.magnifyOn && !Theme.reducedMotion)
                        readonly property bool showSep: index > 0 && !modelData.pinned && win.items[index - 1] && win.items[index - 1].pinned

                        width: (showSep ? 11 : 0) + win.iconSize + 10
                        height: win.barH - 6

                        Rectangle {
                            visible: slot.showSep
                            anchors { left: parent.left; leftMargin: 2; verticalCenter: parent.verticalCenter }
                            width: 1; height: win.iconSize * 0.65
                            color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.18)
                        }

                        Item {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            width: win.iconSize + 8; height: win.barH - 6

                            Rectangle {
                                anchors.fill: parent; anchors.margins: 2; radius: Theme.corner(8)
                                color: ma.containsMouse ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.86) : "transparent"
                                border.width: slot.modelData.focused ? 1 : 0
                                border.color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.55)
                            }

                            Item {
                                anchors.centerIn: parent
                                width: win.iconSize; height: win.iconSize
                                scale: slot.magScale
                                transformOrigin: Item.Bottom
                                Behavior on scale { enabled: !Theme.reducedMotion; NumberAnimation { duration: Theme.animMs(120); easing.type: Easing.OutCubic } }
                                AppIcon { anchors.centerIn: parent; appId: slot.modelData.appId; entry: slot.entry; size: win.iconSize - 6 }
                            }

                            Row {
                                visible: slot.modelData.running
                                anchors { bottom: parent.bottom; bottomMargin: 2; horizontalCenter: parent.horizontalCenter }
                                spacing: 3
                                Repeater {
                                    model: Math.min(3, slot.modelData.windows.length)
                                    Rectangle {
                                        width: slot.modelData.focused ? 7 : 4; height: 4; radius: 2
                                        color: slot.modelData.focused ? Theme.signal : Theme.nominal
                                    }
                                }
                            }

                            MouseArea {
                                id: ma
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                Accessible.role: Accessible.Button
                                Accessible.name: AppCatalog.labelFor(slot.modelData.appId)
                                onEntered: win.hoverIdx = slot.index
                                onClicked: e => {
                                    if (e.button === Qt.RightButton) win.menuIdx = (win.menuIdx === slot.index ? -1 : slot.index)
                                    else if (e.button === Qt.MiddleButton) AppCatalog.launch(slot.modelData.appId)
                                    else { win.menuIdx = -1; win.launchOrFocus(slot.modelData) }
                                }
                            }

                            ChameleonTooltip {
                                visible: ma.containsMouse && win.menuIdx < 0
                                delay: 320
                                text: AppCatalog.labelFor(slot.modelData.appId) + (slot.modelData.running ? (" (" + slot.modelData.windows.length + ")") : "")
                            }
                        }
                    }
                }
            }
        }
    }
}
