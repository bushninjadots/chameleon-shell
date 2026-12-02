pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.wallpaper

// WallpaperSwitcher — bottom-anchored slanted filmstrip (keeps ~85% of the desktop clear).
//   h / l / ← / →  move      Shift+h/l  jump 10      Home / End     first / last
//   Enter / click  apply     Esc         close        wheel          scroll (mouse or touchpad)
//   1 / 2 / 3      sort NAME / NEWEST / COLOR         r  jump to a random one   Shift+R  apply a random one
// The selected card gets signal clamps and an index tag above the vernier ruler.
PanelWindow {
    id: win
    visible: Ui.wallpaperOpen
    screen: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    anchors { left: true; right: true; bottom: true }
    margins.bottom: ShellState.bottomBarReservedHeight + 4
    implicitHeight: 148 + (colorRow.visible ? 34 : WallhavenService.active ? (WallhavenService.keyPanelOpen ? 50 : 26) : 0)
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-wallpaper"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property var items: []
    property bool _swapping: false                       // a model swap resets currentIndex; don't record that as a selection
    readonly property real skew: Math.tan(-16 * Math.PI / 180)
    readonly property real dynSkew: win.skew + filmstripScroll.bend
    readonly property int cardW: 150
    readonly property int cardH: 84

    property string selectedPath: ""
    function isRemote(d) { return typeof d === "object" && d !== null }
    function itemPath(d) { return isRemote(d) ? (d.localPath || "") : (d || "") }
    function applyEntry(d) { if (isRemote(d)) WallhavenService.applyItem(d); else WallpaperService.apply(d) }
    function selectPath(p) {
        let i = -1
        if (isRemote(p) && p.id) i = items.findIndex(x => isRemote(x) && x.id === p.id)
        else if (typeof p === "string" && p.length) i = WallhavenService.active ? items.findIndex(x => isRemote(x) && x.localPath === p) : items.indexOf(p)
        const index = i >= 0 ? i : (items.length ? 0 : -1)
        strip.currentIndex = index
        const chosen = items[index]
        selectedPath = itemPath(chosen)
        if (index >= 0) { filmstripScroll.snapTo(index); if (!isRemote(chosen)) WallpaperService.requestSwatch(selectedPath) }
        else filmstripScroll.cancel()
    }
    function chooseSort(mode) {
        WallhavenService.active = false; WallpaperService.setSort(mode)
        if (mode === "newest" || (mode === "color" && WallpaperService.colorChoice >= 0)) selectPath("")
        if (mode === "newest") WallpaperService.scan(true)
    }
    function toggleWallhaven() { if (WallhavenService.active) WallhavenService.active = false; else WallhavenService.activate(); syncItems(); strip.forceActiveFocus() }
    function chooseColor(index) { WallhavenService.active = false; WallpaperService.colorChoice = index; selectPath(""); strip.forceActiveFocus() }
    function jumpRandom() { selectPath(WallhavenService.active ? (items.length ? items[Math.floor(Math.random() * items.length)] : "") : WallpaperService.randomPath()) }
    onVisibleChanged: if (visible) {
        selectPath(followsFirstResult() ? "" : WallpaperService.current)
        if (!WallhavenService.active) WallpaperService.scan(win.items.length > 0)
        strip.forceActiveFocus()
    }
    Timer { interval: 5000; repeat: true; running: win.visible && !filmstripScroll.moving && !WallhavenService.active; onTriggered: WallpaperService.scan(true) }
    Connections { target: WallpaperService; function onFilesChanged() { if (!WallhavenService.active) win.syncItems() } }
    Connections { target: WallhavenService; function onActiveChanged() { win.syncItems() } function onItemsChanged() { if (WallhavenService.active) win.syncItems() } }
    function followsFirstResult() { return !WallhavenService.active && (WallpaperService.sortMode === "newest" || (WallpaperService.sortMode === "color" && WallpaperService.colorChoice >= 0)) }
    function syncItems() {
        if (WallhavenService.active) {
            const cur = strip.currentIndex >= 0 ? items[strip.currentIndex] : null
            win._swapping = true; win.items = WallhavenService.items; win._swapping = false
            win.selectPath(cur || ""); return
        }
        const files = WallpaperService.files
        if (files.length === items.length && files.every((path, i) => path === items[i])) return
        const keep = (followsFirstResult() && strip.currentIndex <= 0) ? "" : (win.selectedPath || WallpaperService.current)
        win._swapping = true; win.items = files; win._swapping = false
        win.selectPath(keep)
    }
    Component.onCompleted: syncItems()

    function nameOf(d) {
        if (isRemote(d)) {
            return "WH-" + String(d.id || "").toUpperCase() + (d.resolution ? " · " + d.resolution : "")
                + (d.purity === "nsfw" ? " · NSFW" : d.purity === "sketchy" ? " · SKETCHY" : "") + (d.localPath ? " · SAVED" : "")
        }
        return String(d).split("/").pop().replace(/\.[^.]+$/, "").toUpperCase()
    }

    AdaptiveContainer {
        chassisProfile: "panel"
        anchors.fill: parent
        anchors.margins: 6
        barId: "top"
        fillMode: "solid"
        panelOpacity: 0.94
        radius: Math.min(inh("cornerRadius", 0), 16)
        chamfer: Math.min(inh("chamferSize", 0), 14)

        Row {
            x: 10; y: 5; spacing: 10
            Text { text: "WALLPAPER // VERNIER"; color: Theme.signal; font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 0.8 }
            Text {
                text: WallhavenService.active
                    ? (WallhavenService.loading ? "WALLHAVEN…" : String(Math.max(0, strip.currentIndex)).padStart(2, "0") + " / " + String(Math.max(0, win.items.length - 1)).padStart(2, "0"))
                    : (WallpaperService.scanning ? "SCANNING…" : String(Math.max(0, strip.currentIndex)).padStart(4, "0") + " / " + String(Math.max(0, win.items.length - 1)).padStart(4, "0"))
                color: Theme.muted; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs
            }
            Text { text: WallpaperService.hasMatugen ? "MATUGEN // ON" : "MATUGEN // NOT INSTALLED"; color: WallpaperService.hasMatugen ? Theme.nominal : Theme.muted
                   font.family: Theme.font; font.pixelSize: Theme.sizeXs }
            WallEffectBar { id: fxBar; y: -2 }
        }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 10; y: 3
            spacing: 4
            Text {
                visible: WallpaperService.sortMode === "color" && WallpaperService.indexing
                anchors.verticalCenter: parent.verticalCenter; rightPadding: 6
                text: "COLOR INDEX " + WallpaperService.indexDone + " / " + WallpaperService.indexTotal
                color: Theme.muted; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs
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
                    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; onClicked: win.chooseSort(chip.modelData.v) }
                }
            }
            Rectangle {
                width: whT.implicitWidth + 10; height: 13
                color: WallhavenService.active ? Theme.signal : (whm.containsMouse ? Theme.elevated : "transparent")
                border.width: WallhavenService.active ? 0 : 1; border.color: Theme.hairline
                Accessible.role: Accessible.Button; Accessible.name: whT.text
                Text { id: whT; anchors.centerIn: parent; text: "4 WALLHAVEN"; color: WallhavenService.active ? Theme.base : Theme.muted
                       font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
                MouseArea { id: whm; anchors.fill: parent; hoverEnabled: true; onClicked: win.toggleWallhaven() }
            }
            Rectangle {
                width: rndT.implicitWidth + 10; height: 13
                color: rm.containsMouse ? Theme.elevated : "transparent"; border.width: 1; border.color: Theme.signal
                Text { id: rndT; anchors.centerIn: parent; text: "⟳ RANDOM"; color: Theme.signal; font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
                // click = jump to a random wallpaper (preview), Shift+click or right click = apply it at once
                MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: e => (!WallhavenService.active && (e.button === Qt.RightButton || (e.modifiers & Qt.ShiftModifier))) ? WallpaperService.applyRandom() : win.jumpRandom() }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter; leftPadding: 6
                text: "WHEEL/H/L · ⏎ APPLY · R RANDOM · E FX · ESC"
                color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sizeXs
            }
        }

        WallhavenBar { id: whBar; visible: WallhavenService.active; x: 10; y: 21; onReturnFocus: strip.forceActiveFocus() }

        WallColorRow {
            id: colorRow
            anchors.horizontalCenter: parent.horizontalCenter
            y: 20
            visible: !WallhavenService.active && WallpaperService.sortMode === "color"
            onPicked: choice => win.chooseColor(choice)
            onEscapePressed: Ui.wallpaperOpen = false
        }

        ListView {
            id: strip
            x: 0; y: colorRow.visible ? 52 : WallhavenService.active ? (WallhavenService.keyPanelOpen ? 70 : 44) : 18
            width: parent.width; height: win.cardH + 8
            orientation: ListView.Horizontal
            spacing: -14                                   // parallelograms interlock
            leftMargin: (width - win.cardW) / 2; rightMargin: leftMargin
            highlightRangeMode: ListView.NoHighlightRange  // FilmstripWheel centres the current card (glide)
            preferredHighlightBegin: (width - win.cardW) / 2; preferredHighlightEnd: preferredHighlightBegin + win.cardW
            interactive: false                             // the wheel area below drives it (a Flickable eats wheel events)
            cacheBuffer: 2400
            reuseItems: true
            model: win.items
            focus: true
            onCurrentIndexChanged: {
                if (win._swapping) return
                const item = win.items[currentIndex]
                win.selectedPath = win.itemPath(item)
                if (WallhavenService.active) {
                    if (currentIndex >= count - 4 && WallhavenService.hasMore && !WallhavenService.loading) WallhavenService.loadMore()
                } else if (item && !filmstripScroll.moving) WallpaperService.requestSwatch(item)
            }

            Keys.onPressed: e => {
                if (whBar.textFocused) return
                filmstripScroll.finish()
                const step = (e.modifiers & Qt.ShiftModifier) ? 10 : 1
                if (e.key === Qt.Key_L || e.key === Qt.Key_Right) { currentIndex = Math.min(count - 1, currentIndex + step); e.accepted = true }
                else if (e.key === Qt.Key_H || e.key === Qt.Key_Left) { currentIndex = Math.max(0, currentIndex - step); e.accepted = true }
                else if (e.key === Qt.Key_Home) { currentIndex = 0; e.accepted = true }
                else if (e.key === Qt.Key_End) { currentIndex = count - 1; e.accepted = true }
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { win.applyEntry(win.items[currentIndex]); e.accepted = true }
                else if (e.key === Qt.Key_Escape) { Ui.wallpaperOpen = false; e.accepted = true }
                else if (e.key === Qt.Key_1) { win.chooseSort("name"); e.accepted = true }
                else if (e.key === Qt.Key_2) { win.chooseSort("newest"); e.accepted = true }
                else if (e.key === Qt.Key_3) { win.chooseSort("color"); e.accepted = true }
                else if (e.key === Qt.Key_4) { win.toggleWallhaven(); e.accepted = true }
                else if (e.key === Qt.Key_E) { fxBar.cycle(e.modifiers & Qt.ShiftModifier ? -1 : 1); e.accepted = true }
                else if (e.key === Qt.Key_R) { if (!WallhavenService.active && (e.modifiers & Qt.ShiftModifier)) WallpaperService.applyRandom(); else win.jumpRandom(); e.accepted = true }
            }

            delegate: Item {
                id: card
                required property var modelData
                required property int index
                readonly property bool sel: ListView.isCurrentItem
                readonly property bool remote: win.isRemote(modelData)
                readonly property bool applied: remote ? (Boolean(modelData.localPath) && modelData.localPath === WallpaperService.current) : (modelData === WallpaperService.current)
                readonly property real rel: strip.width > 0 ? (x + width * 0.5 - (strip.contentX + strip.width * 0.5)) / (strip.width * 0.5) : 0
                readonly property real focusT: Math.max(0, 1 - Math.abs(rel) * 5.2)
                property bool thumbMissing: false; readonly property int thumbsRev: WallpaperService.thumbsRev
                onThumbsRevChanged: thumbMissing = false; onModelDataChanged: thumbMissing = false; ListView.onReused: thumbMissing = false
                width: win.cardW; height: win.cardH; y: 4
                z: focusT > 0.35 || sel ? 2 : 0
                scale: 1 + 0.06 * focusT
                opacity: Math.max(0.18, Math.min(1, 1 - Math.max(0, Math.abs(rel) - 0.68) / 0.38))

                // the parallelogram: a skewed, clipped box; the image inside is un-skewed + parallaxed (skwd-wall style)
                Item {
                    id: para
                    anchors.fill: parent
                    clip: true
                    transform: Matrix4x4 { matrix: Qt.matrix4x4(1, win.dynSkew, 0, -win.dynSkew * card.height / 2, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                    Rectangle { anchors.fill: parent; color: Theme.base }
                    Image {
                        visible: card.modelData !== "horizon"
                        x: -20 - Math.max(-1, Math.min(1, card.rel)) * 12; width: parent.width + 40; height: parent.height
                        transform: Matrix4x4 { matrix: Qt.matrix4x4(1, -win.dynSkew, 0, win.dynSkew * card.height / 2, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                        source: card.modelData === "horizon" ? "" : card.remote ? (card.modelData.thumb || "") : card.thumbMissing ? "file://" + card.modelData : WallpaperService.thumbFor(card.modelData)
                        onStatusChanged: if (status === Image.Error && !card.remote && !card.thumbMissing) card.thumbMissing = true
                        sourceSize.width: card.remote ? 320 : (card.thumbMissing ? 192 : 0)
                        fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: true
                    }
                    Text {
                        visible: card.modelData === "horizon"; anchors.centerIn: parent
                        text: "◐ HORIZON"; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold
                    }
                    Rectangle { anchors.fill: parent; color: Theme.base; opacity: 0.42 * (1 - card.focusT) }
                    Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: card.sel ? Theme.signal : Theme.hairline }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: { filmstripScroll.finish(); if (card.sel) win.applyEntry(card.modelData); else strip.currentIndex = card.index }
                }
                // applied marker
                Rectangle { visible: card.applied; x: 10; y: card.height - 6; width: 18; height: 2; color: Theme.nominal }
            }
        }

        FilmstripWheel {
            id: filmstripScroll
            anchors.fill: parent
            view: strip
            cardWidth: win.cardW
            onMovingChanged: if (!moving && win.selectedPath) WallpaperService.requestSwatch(win.selectedPath)
        }

        Item {
            id: inst
            readonly property var cur: strip.currentItem
            visible: !!cur && !filmstripScroll.scrolling
            x: (strip.width - win.cardW) / 2; y: strip.y + 4
            width: win.cardW; height: win.cardH
            CornerBrackets { anchors.fill: parent; anchors.margins: -6; bracketSize: 10; strokeWidth: 2; chamfer: 0; color: Theme.signal }
            Rectangle {
                y: -14; x: -4; height: 12; width: Math.min(tagText.implicitWidth, 340) + 8; clip: true
                color: Theme.signal
                Text {
                    id: tagText; anchors.centerIn: parent
                    text: "[" + String(Math.max(0, strip.currentIndex)).padStart(2, "0") + " / " + Math.max(0, win.items.length - 1) + " // " + win.nameOf(win.items[strip.currentIndex] || "") + "]"
                    color: Theme.base; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
                    elide: Text.ElideRight; width: Math.min(implicitWidth, 340)
                }
            }
        }

        Row {
            id: swatchRow
            readonly property var curColors: WallhavenService.active ? ((win.items[strip.currentIndex] && win.items[strip.currentIndex].colors) || []) : WallpaperService.swatch
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: strip.bottom
            anchors.topMargin: 2
            spacing: 3
            visible: !filmstripScroll.scrolling && (WallhavenService.active ? curColors.length > 0 : (win.selectedPath !== "" && WallpaperService.swatchFor === win.selectedPath))
            Repeater {
                model: swatchRow.curColors
                Rectangle { required property var modelData; width: 14; height: 4; radius: 1; color: modelData }
            }
        }

        // vernier scrub ruler: one tick per ~1% of the folder, a signal cursor at the current position
        Item {
            id: ruler
            x: 10; width: parent.width - 20
            anchors.bottom: parent.bottom; anchors.bottomMargin: 4
            height: 10
            Repeater {
                model: 101
                Rectangle {
                    required property int index
                    x: Math.round(index / 100 * (ruler.width - 1)); width: 1
                    height: index % 10 === 0 ? 8 : index % 5 === 0 ? 5 : 3
                    anchors.bottom: parent.bottom
                    color: Theme.hairline
                }
            }
            Rectangle {
                readonly property real frac: strip.count > 1 ? Math.max(0, Math.min(1, (strip.contentX - filmstripScroll.startX) / ((strip.count - 1) * filmstripScroll.pitch))) : 0
                x: Math.round(frac * (ruler.width - 2))
                width: 2; height: 10; anchors.bottom: parent.bottom
                color: Theme.signal
            }
            MouseArea {
                anchors.fill: parent; anchors.topMargin: -4
                onPressed: e => { filmstripScroll.finish(); strip.currentIndex = Math.round(e.x / width * (strip.count - 1)) }
                onPositionChanged: e => { if (pressed) strip.currentIndex = Math.max(0, Math.min(strip.count - 1, Math.round(e.x / width * (strip.count - 1)))) }
            }
        }
    }
}
