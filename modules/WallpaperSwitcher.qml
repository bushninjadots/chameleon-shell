pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

// WallpaperSwitcher — bottom-anchored slanted filmstrip (keeps ~85% of the desktop clear).
//   h / l / ← / →  move      Shift+h/l  jump 10      Home / End     first / last
//   Enter / click  apply     Esc         close        wheel          scroll (mouse or touchpad)
//   1 / 2 / 3      sort NAME / NEWEST / COLOR         r  jump to a random one   Shift+R  apply a random one
// The selected card gets signal clamps, an index tag and
// five colour ticks; the bottom vernier ruler shows where you are in the whole folder.
PanelWindow {
    id: win
    visible: Ui.wallpaperOpen
    screen: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    anchors { left: true; right: true; bottom: true }
    margins.bottom: ShellState.bottomBarReservedHeight + 4
    implicitHeight: 132
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-wallpaper"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property var items: []
    property bool _swapping: false                       // a model swap resets currentIndex; don't record that as a selection
    readonly property real skew: Math.tan(-16 * Math.PI / 180)
    readonly property int cardW: 150
    readonly property int cardH: 84

    // the card you're on, by path: re-sorting (or the colour index filling in) keeps you on it
    property string selectedPath: ""
    function selectPath(p) {
        const i = items.indexOf(p)
        strip.currentIndex = i >= 0 ? i : 0
        strip.positionViewAtIndex(strip.currentIndex, ListView.Center)
    }
    function step(n) { strip.currentIndex = Math.max(0, Math.min(strip.count - 1, strip.currentIndex + n)) }
    function jumpRandom() { selectPath(WallpaperService.randomPath()) }
    onVisibleChanged: if (visible) {
        WallpaperService.scan()                              // cheap; also tops up the colour index
        selectPath(WallpaperService.current)
        strip.forceActiveFocus()
    }
    Connections {
        target: WallpaperService
        function onFilesChanged() { win.syncItems() }
    }
    function syncItems() {
        const keep = win.selectedPath || WallpaperService.current
        win._swapping = true
        win.items = WallpaperService.files
        win._swapping = false
        win.selectPath(keep)
    }
    Component.onCompleted: syncItems()

    function nameOf(p) { return p.split("/").pop().replace(/\.[^.]+$/, "").toUpperCase() }

    AdaptiveContainer {
        chassisProfile: "panel"
        anchors.fill: parent
        anchors.margins: 6
        barId: "top"
        fillMode: "solid"
        panelOpacity: 0.94
        radius: Math.min(inh("cornerRadius", 0), 16)
        chamfer: Math.min(inh("chamferSize", 0), 14)

        // header
        Row {
            x: 10; y: 5; spacing: 10
            Text { text: "WALLPAPER // VERNIER"; color: Theme.signal; font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 0.8 }
            Text {
                text: WallpaperService.scanning ? "SCANNING…" : String(strip.currentIndex).padStart(4, "0") + " / " + String(win.items.length - 1).padStart(4, "0")
                color: Theme.muted; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs
            }
            Text { text: WallpaperService.hasMatugen ? "MATUGEN // ON" : "MATUGEN // NOT INSTALLED"; color: WallpaperService.hasMatugen ? Theme.nominal : Theme.muted
                   font.family: Theme.font; font.pixelSize: Theme.sizeXs }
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
                    readonly property bool on: WallpaperService.sortMode === modelData.v
                    width: chipT.implicitWidth + 10; height: 13
                    color: on ? Theme.signal : (cm.containsMouse ? Theme.elevated : "transparent")
                    border.width: on ? 0 : 1; border.color: Theme.hairline
                    Text { id: chipT; anchors.centerIn: parent; text: chip.modelData.t; color: chip.on ? Theme.base : Theme.muted
                           font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
                    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; onClicked: WallpaperService.setSort(chip.modelData.v) }
                }
            }
            Rectangle {
                width: rndT.implicitWidth + 10; height: 13
                color: rm.containsMouse ? Theme.elevated : "transparent"; border.width: 1; border.color: Theme.signal
                Text { id: rndT; anchors.centerIn: parent; text: "⟳ RANDOM"; color: Theme.signal; font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
                // click = jump to a random wallpaper (preview), Shift+click or right click = apply it at once
                MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: e => (e.button === Qt.RightButton || (e.modifiers & Qt.ShiftModifier)) ? WallpaperService.applyRandom() : win.jumpRandom() }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter; leftPadding: 6
                text: "WHEEL/H/L MOVE · ⏎ APPLY · R/⇧R RANDOM · ESC"
                color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sizeXs
            }
        }

        ListView {
            id: strip
            x: 0; y: 18; width: parent.width; height: win.cardH + 8
            orientation: ListView.Horizontal
            spacing: -14                                   // parallelograms interlock
            leftMargin: (width - win.cardW) / 2; rightMargin: leftMargin
            highlightRangeMode: ListView.StrictlyEnforceRange
            preferredHighlightBegin: (width - win.cardW) / 2; preferredHighlightEnd: preferredHighlightBegin + win.cardW
            highlightMoveDuration: 120
            interactive: false                             // the wheel area below drives it (a Flickable eats wheel events)
            cacheBuffer: 600
            model: win.items
            focus: true
            onCurrentIndexChanged: { if (win._swapping) return; const p = win.items[currentIndex]; if (p) { win.selectedPath = p; WallpaperService.requestSwatch(p) } }

            Keys.onPressed: e => {
                const step = (e.modifiers & Qt.ShiftModifier) ? 10 : 1
                if (e.key === Qt.Key_L || e.key === Qt.Key_Right) { currentIndex = Math.min(count - 1, currentIndex + step); e.accepted = true }
                else if (e.key === Qt.Key_H || e.key === Qt.Key_Left) { currentIndex = Math.max(0, currentIndex - step); e.accepted = true }
                else if (e.key === Qt.Key_Home) { currentIndex = 0; e.accepted = true }
                else if (e.key === Qt.Key_End) { currentIndex = count - 1; e.accepted = true }
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { WallpaperService.apply(win.items[currentIndex]); e.accepted = true }
                else if (e.key === Qt.Key_Escape) { Ui.wallpaperOpen = false; e.accepted = true }
                else if (e.key === Qt.Key_1) { WallpaperService.setSort("name"); e.accepted = true }
                else if (e.key === Qt.Key_2) { WallpaperService.setSort("newest"); e.accepted = true }
                else if (e.key === Qt.Key_3) { WallpaperService.setSort("color"); e.accepted = true }
                else if (e.key === Qt.Key_R) { if (e.modifiers & Qt.ShiftModifier) WallpaperService.applyRandom(); else win.jumpRandom(); e.accepted = true }
            }

            delegate: Item {
                id: card
                required property var modelData
                required property int index
                readonly property bool sel: ListView.isCurrentItem
                readonly property bool applied: modelData === WallpaperService.current
                width: win.cardW; height: win.cardH
                y: 4
                z: sel ? 2 : 0
                opacity: sel ? 1 : 0.62
                Behavior on opacity { NumberAnimation { duration: Theme.animMs(90) } }

                // the parallelogram: a skewed, clipped box; the image inside is un-skewed so it isn't distorted
                Item {
                    id: para
                    anchors.fill: parent
                    clip: true
                    transform: Matrix4x4 { matrix: Qt.matrix4x4(1, win.skew, 0, -win.skew * card.height / 2, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                    Rectangle { anchors.fill: parent; color: Theme.base }
                    Image {
                        visible: card.modelData !== "horizon"
                        x: -20; width: parent.width + 40; height: parent.height
                        transform: Matrix4x4 { matrix: Qt.matrix4x4(1, -win.skew, 0, win.skew * card.height / 2, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                        source: card.modelData === "horizon" ? "" : "file://" + card.modelData
                        sourceSize.width: 220
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                    }
                    Text {
                        visible: card.modelData === "horizon"
                        anchors.centerIn: parent
                        text: "◐ HORIZON"; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold
                    }
                    Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: card.sel ? Theme.signal : Theme.hairline }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: { if (card.sel) WallpaperService.apply(card.modelData); else strip.currentIndex = card.index }
                }
                // applied marker
                Rectangle { visible: card.applied; x: 10; y: card.height - 6; width: 18; height: 2; color: Theme.nominal }
            }
        }

        // mouse wheel / touchpad over the whole panel: one notch (120) = one card; touchpads accumulate pixels
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.NoButton                   // clicks fall through to the cards and chips
            property real acc: 0
            onWheel: w => {
                const d = (w.pixelDelta.x || w.pixelDelta.y) ? -(w.pixelDelta.y || w.pixelDelta.x) * 3 : -(w.angleDelta.y || w.angleDelta.x)
                acc += d
                while (acc >= 120) { win.step(1); acc -= 120 }
                while (acc <= -120) { win.step(-1); acc += 120 }
            }
        }

        // instrumentation for the selected card (outside the clip so it stays crisp)
        Item {
            id: inst
            readonly property var cur: strip.currentItem
            visible: !!cur
            x: (strip.width - win.cardW) / 2; y: strip.y + 4
            width: win.cardW; height: win.cardH
            CornerBrackets { anchors.fill: parent; anchors.margins: -4; bracketSize: 10; strokeWidth: 2; chamfer: 0; color: Theme.signal }
            Rectangle {
                y: -14; x: -4; height: 12; width: Math.min(tagText.implicitWidth, 260) + 8; clip: true
                color: Theme.signal
                Text {
                    id: tagText; anchors.centerIn: parent
                    text: "[" + String(strip.currentIndex).padStart(2, "0") + " / " + (win.items.length - 1) + " // " + win.nameOf(win.items[strip.currentIndex] || "") + "]"
                    color: Theme.base; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
                    elide: Text.ElideRight; width: Math.min(implicitWidth, 260)
                }
            }
            // 5 colour ticks, 4×14, tucked into the right edge
            Column {
                anchors.right: parent.right; anchors.rightMargin: -10; y: 6; spacing: 1
                visible: WallpaperService.swatchFor === win.items[strip.currentIndex]
                Repeater {
                    model: WallpaperService.swatch
                    Rectangle { required property var modelData; width: 4; height: 14; color: modelData }
                }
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
                x: Math.round(strip.count > 1 ? strip.currentIndex / (strip.count - 1) * (ruler.width - 2) : 0)
                width: 2; height: 10; anchors.bottom: parent.bottom
                color: Theme.signal
                Behavior on x { NumberAnimation { duration: Theme.animMs(90) } }
            }
            MouseArea {
                anchors.fill: parent; anchors.topMargin: -4
                onPressed: e => strip.currentIndex = Math.round(e.x / width * (strip.count - 1))
                onPositionChanged: e => { if (pressed) strip.currentIndex = Math.max(0, Math.min(strip.count - 1, Math.round(e.x / width * (strip.count - 1)))) }
            }
        }
    }
}
