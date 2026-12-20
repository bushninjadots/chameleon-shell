pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.wallpaper
PanelWindow {
    id: root
    required property bool opened
    required property bool carouselMode
    visible: opened
    screen: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    anchors { top: true; left: true; right: true; bottom: true }
    margins.bottom: ShellState.bottomBarReservedHeight + 4
    readonly property bool colorControlsVisible: !WallhavenService.active && WallpaperService.sortMode === "color"
    readonly property int barHeight: (carouselMode ? 42 : 148) + (colorControlsVisible ? 34 : WallhavenService.active ? (WallhavenService.keyPanelOpen ? 50 : 26) : 0)
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-wallpaper"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    property var items: []
    property bool _swapping: false                       // preserve the selected entry while replacing the model
    property int currentIndex: -1
    property string selectedPath: ""
    readonly property real skew: Math.tan(-16 * Math.PI / 180)
    readonly property int cardW: 150
    readonly property int cardH: 84
    onCurrentIndexChanged: {
        if (root._swapping) return
        const item = root.items[root.currentIndex]
        root.selectedPath = root.itemPath(item)
        if (item && !root.carouselMode && !WallhavenService.active) WallpaperService.requestSwatch(item)
        if (root.currentIndex >= 0 && WallhavenService.active && root.currentIndex >= root.items.length - 4
                && WallhavenService.hasMore && !WallhavenService.loading) WallhavenService.loadMore()
    }
    function isRemote(d) { return typeof d === "object" && d !== null }
    function itemPath(d) { return isRemote(d) ? (d.localPath || "") : (d || "") }
    function applyEntry(d) { if (!d) return; if (isRemote(d)) WallhavenService.applyItem(d); else WallpaperService.apply(d) }
    function selectPath(p) {
        let i = -1
        if (isRemote(p) && p.id) i = items.findIndex(x => isRemote(x) && x.id === p.id)
        else if (typeof p === "string" && p.length) i = WallhavenService.active ? items.findIndex(x => isRemote(x) && x.localPath === p) : items.indexOf(p)
        const index = i >= 0 ? i : (items.length ? 0 : -1)
        currentIndex = index
        selectedPath = itemPath(items[index])
    }
    function chooseSort(mode) {
        WallhavenService.active = false; WallpaperService.setSort(mode)
        if (mode === "newest" || (mode === "color" && WallpaperService.colorChoice >= 0)) selectPath("")
        if (mode === "newest") WallpaperService.scan(true)
    }
    function focusCarousel() { if (ring.item) ring.item.forceActiveFocus() }
    function focusFilmstrip() { if (filmstrip.item) filmstrip.item.focusStrip() }
    function toggleWallhaven() { if (WallhavenService.active) WallhavenService.active = false; else WallhavenService.activate(); syncItems(); carouselMode ? focusCarousel() : focusFilmstrip() }
    function closePicker() {
        if (carouselMode) Ui.wallpaperCarouselOpen = false
        else Ui.wallpaperOpen = false
    }
    function openCarousel() {
        Ui.wallpaperOpen = false
        Ui.wallpaperCarouselOpen = true
    }
    function openStudio() { const p = selectedPath; closePicker(); WallpaperStudioService.openWith("", p) }
    function chooseColor(index) { WallhavenService.active = false; WallpaperService.colorChoice = index; selectPath(""); carouselMode ? focusCarousel() : focusFilmstrip() }
    function jumpRandom() { selectPath(WallhavenService.active ? (items.length ? items[Math.floor(Math.random() * items.length)] : "") : WallpaperService.randomPath()) }
    function refreshWallpapers() { if (!WallhavenService.active) WallpaperService.refresh() }
    onVisibleChanged: if (visible) {
        if (carouselMode) Ui.wallpaperOpen = false
        else Ui.wallpaperCarouselOpen = false
        selectPath(followsFirstResult() ? "" : WallpaperService.current)
        const selected = items[currentIndex]
        if (!carouselMode && selected && !isRemote(selected)) WallpaperService.requestSwatch(selected)
        if (!WallhavenService.active) WallpaperService.scan(root.items.length > 0)
        Qt.callLater(() => root.carouselMode ? root.focusCarousel() : root.focusFilmstrip())
    }
    Timer { interval: 15000; repeat: true; running: root.visible && (root.carouselMode ? !ring.item?.moving : !filmstrip.item?.moving) && !WallhavenService.active; onTriggered: WallpaperService.scan(true) }
    Connections {
        target: WallpaperService
        function onFilesChanged() {
            if (!WallhavenService.active) Qt.callLater(() => { if (!WallhavenService.active) root.syncItems() })
        }
    }
    Connections { target: WallhavenService; function onActiveChanged() { root.syncItems() } function onItemsChanged() { if (WallhavenService.active) root.syncItems() } }
    function followsFirstResult() { return !WallhavenService.active && (WallpaperService.sortMode === "newest" || (WallpaperService.sortMode === "color" && WallpaperService.colorChoice >= 0)) }
    function syncItems() {
        if (WallhavenService.active) {
            const cur = currentIndex >= 0 ? items[currentIndex] : null
            root._swapping = true; root.items = WallhavenService.items; root._swapping = false
            root.selectPath(cur || ""); return
        }
        const files = WallpaperService.files
        if (files.length === items.length && files.every((path, i) => path === items[i])) return
        const keep = (followsFirstResult() && currentIndex <= 0) ? "" : (root.selectedPath || WallpaperService.current)
        root._swapping = true; root.items = files; root._swapping = false
        root.selectPath(keep)
    }
    Component.onCompleted: syncItems()
    function handleCarouselShortcut(key, modifiers) {
        if (key === Qt.Key_Escape) closePicker()
        else if (key === Qt.Key_1) chooseSort("name")
        else if (key === Qt.Key_2) chooseSort("newest")
        else if (key === Qt.Key_3) chooseSort("color")
        else if (key === Qt.Key_4) toggleWallhaven()
        else if (key === Qt.Key_5) openStudio()
        else if (key === Qt.Key_E) fxBar.cycle(modifiers & Qt.ShiftModifier ? -1 : 1)
        else if (key === Qt.Key_R) {
            if (!WallhavenService.active && (modifiers & Qt.ShiftModifier)) WallpaperService.applyRandom()
            else jumpRandom()
        }
    }

    Loader {
        id: ring
        active: root.visible && root.carouselMode
        anchors { top: parent.top; left: parent.left; right: parent.right; bottom: pickerPanel.top }
        sourceComponent: WallpaperCarousel {
            items: root.items
            currentIndex: root.currentIndex
            onSelected: index => root.currentIndex = index
            onApplied: index => root.applyEntry(root.items[index])
            onShortcutRequested: (key, modifiers) => root.handleCarouselShortcut(key, modifiers)
        }
    }

    AdaptiveContainer {
        id: pickerPanel
        chassisProfile: "panel"
        height: root.barHeight - 12
        barId: "top"
        fillMode: inh("fill", Hypr.blurEnabled ? "glass" : "solid") === "none" ? "glass" : inh("fill", Hypr.blurEnabled ? "glass" : "solid")
        panelOpacity: inh("opacity", Hypr.blurEnabled ? 0.84 : 0.94)
        radius: Math.min(inh("cornerRadius", 0), 16)
        chamfer: Math.min(inh("chamferSize", 0), 14)
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 6 }
        Row {
            x: 10; y: 5; spacing: 10
            Text { text: "WALLPAPER // VERNIER"; color: Theme.signal; font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 0.8 }
            Text {
                text: WallhavenService.active
                    ? (WallhavenService.loading ? "WALLHAVEN…" : String(Math.max(0, root.currentIndex)).padStart(2, "0") + " / " + String(Math.max(0, root.items.length - 1)).padStart(2, "0"))
                    : (WallpaperService.scanning ? "SCANNING…" : String(Math.max(0, root.currentIndex)).padStart(4, "0") + " / " + String(Math.max(0, root.items.length - 1)).padStart(4, "0"))
                color: Theme.muted; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs
            }
            Text { text: WallpaperService.hasMatugen ? "MATUGEN // ON" : "MATUGEN // NOT INSTALLED"; color: WallpaperService.hasMatugen ? Theme.nominal : Theme.muted
                   font.family: Theme.font; font.pixelSize: Theme.sizeXs }
            WallEffectBar { id: fxBar; y: -2 }
        }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 10; y: 3
            spacing: 4
            Rectangle {
                visible: !root.carouselMode
                width: visible ? handText.implicitWidth + 10 : 0
                height: 13
                color: handMouse.containsMouse ? Theme.elevated : "transparent"
                border.width: 1
                border.color: Theme.hairline
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Open hand carousel")
                Text {
                    id: handText
                    anchors.centerIn: parent
                    text: qsTr("HAND CAROUSEL")
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: Theme.sizeXs
                    font.weight: Font.Bold
                }
                MouseArea { id: handMouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.openCarousel() }
            }
            Text {
                visible: WallpaperService.sortMode === "color" && WallpaperService.indexing
                anchors.verticalCenter: parent.verticalCenter; rightPadding: 6
                text: "COLOR INDEX " + WallpaperService.indexDone + " / " + WallpaperService.indexTotal
                color: Theme.muted; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs
            }
            Rectangle {
                id: refreshChip
                visible: !WallhavenService.active
                width: refreshLabel.implicitWidth + 12
                height: 13
                color: refreshMouse.containsMouse ? Theme.elevated : "transparent"
                border.width: 1
                border.color: activeFocus ? Theme.signal : Theme.hairline
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Refresh wallpaper folder")
                Accessible.onPressAction: root.refreshWallpapers()
                Keys.onReturnPressed: root.refreshWallpapers()
                Keys.onSpacePressed: root.refreshWallpapers()
                Text {
                    id: refreshLabel
                    anchors.centerIn: parent
                    text: WallpaperService.scanning ? qsTr("SYNCING…") : qsTr("REFRESH")
                    color: WallpaperService.scanning ? Theme.signal : Theme.textSecondary
                    font.family: Theme.font
                    font.pixelSize: Theme.sizeXs
                    font.weight: Font.Bold
                }
                MouseArea {
                    id: refreshMouse
                    anchors.fill: parent
                    anchors.margins: -5
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.refreshWallpapers()
                }
            }
            Repeater {
                model: [ { v: "name", t: "1 NAME" }, { v: "newest", t: "2 NEWEST" }, { v: "color", t: "3 COLOR" } ]
                Rectangle {
                    id: chip
                    required property var modelData
                    readonly property bool on: !WallhavenService.active && WallpaperService.sortMode === modelData.v
                    width: chipT.implicitWidth + 10; height: 13
                    color: on ? Theme.signal : (cm.containsMouse ? Theme.elevated : "transparent")
                    border.width: on ? 0 : 1; border.color: Theme.hairline
                    Text { id: chipT; anchors.centerIn: parent; text: chip.modelData.t; color: chip.on ? Theme.base : Theme.muted
                           font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
                    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; onClicked: root.chooseSort(chip.modelData.v) }
                }
            }
            Rectangle {
                width: whT.implicitWidth + 10; height: 13
                color: WallhavenService.active ? Theme.signal : (whm.containsMouse ? Theme.elevated : "transparent")
                border.width: WallhavenService.active ? 0 : 1; border.color: Theme.hairline
                Accessible.role: Accessible.Button; Accessible.name: whT.text
                Text { id: whT; anchors.centerIn: parent; text: "4 WALLHAVEN"; color: WallhavenService.active ? Theme.base : Theme.muted
                       font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
                MouseArea { id: whm; anchors.fill: parent; hoverEnabled: true; onClicked: root.toggleWallhaven() }
            }
            Rectangle {
                width: stT.implicitWidth + 10; height: 13
                color: Ui.wallStudioOpen ? Theme.signal : (stm.containsMouse ? Theme.elevated : "transparent")
                border.width: Ui.wallStudioOpen ? 0 : 1; border.color: Theme.hairline
                Accessible.role: Accessible.Button; Accessible.name: stT.text
                Text { id: stT; anchors.centerIn: parent; text: "5 STUDIO"; color: Ui.wallStudioOpen ? Theme.base : Theme.muted
                       font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
                MouseArea { id: stm; anchors.fill: parent; hoverEnabled: true; onClicked: root.openStudio() }
            }
            Rectangle {
                width: rndT.implicitWidth + 10; height: 13
                color: rm.containsMouse ? Theme.elevated : "transparent"; border.width: 1; border.color: Theme.signal
                Text { id: rndT; anchors.centerIn: parent; text: "⟳ RANDOM"; color: Theme.signal; font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
                MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: e => (!WallhavenService.active && (e.button === Qt.RightButton || (e.modifiers & Qt.ShiftModifier))) ? WallpaperService.applyRandom() : root.jumpRandom() }
            }
        }
        WallhavenBar { id: whBar; visible: root.carouselMode && WallhavenService.active; x: 10; y: 21; onReturnFocus: root.focusCarousel() }
        WallColorRow {
            id: colorRow
            anchors.horizontalCenter: parent.horizontalCenter
            y: 20
            visible: root.carouselMode && root.colorControlsVisible
            onPicked: choice => root.chooseColor(choice)
            onEscapePressed: root.closePicker()
        }
        Loader {
            id: filmstrip
            active: root.visible && !root.carouselMode
            anchors.fill: parent
            sourceComponent: WallpaperFilmstrip {
                items: root.items
                currentIndex: root.currentIndex
                onSelected: index => root.currentIndex = index
                onApplied: index => root.applyEntry(root.items[index])
                onShortcutRequested: (key, modifiers) => root.handleCarouselShortcut(key, modifiers)
                onColorPicked: index => root.chooseColor(index)
            }
        }


    }
}
