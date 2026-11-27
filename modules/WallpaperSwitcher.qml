pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

// WallpaperSwitcher — bottom-anchored slanted filmstrip (keeps ~85% of the desktop clear).
//   h / l / ← / →  move      Shift+h/l  jump 10      Home / End     first / last
//   Enter / click  apply     Esc         close        wheel          scroll
// Card 0 is HORIZON (halo's animated wallpaper). The selected card gets signal clamps, an index tag and
// five colour ticks; the bottom vernier ruler shows where you are in the whole folder.
PanelWindow {
    id: win
    visible: Ui.wallpaperOpen
    screen: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    anchors { left: true; right: true; bottom: true }
    implicitHeight: 132
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-wallpaper"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    readonly property var items: ["horizon"].concat(WallpaperService.files)
    readonly property real skew: Math.tan(-16 * Math.PI / 180)
    readonly property int cardW: 150
    readonly property int cardH: 84

    onVisibleChanged: if (visible) {
        if (!WallpaperService.files.length) WallpaperService.scan()
        const i = items.indexOf(WallpaperService.current)
        strip.currentIndex = i >= 0 ? i : 0
        strip.positionViewAtIndex(strip.currentIndex, ListView.Center)
        strip.forceActiveFocus()
    }
    Connections {
        target: WallpaperService
        function onFilesChanged() {
            const i = win.items.indexOf(WallpaperService.current)
            if (i > 0) { strip.currentIndex = i; strip.positionViewAtIndex(i, ListView.Center) }
        }
    }

    function nameOf(p) { return p === "horizon" ? "HORIZON" : p.split("/").pop().replace(/\.[^.]+$/, "").toUpperCase() }

    AdaptiveContainer {
        anchors.fill: parent
        anchors.margins: 6
        barId: "top"
        fillMode: "solid"
        panelOpacity: 0.94
        radius: Math.min(ShellState.barValue("top", "cornerRadius") || 0, 6)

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
        Text {
            anchors.right: parent.right; anchors.rightMargin: 10; y: 5
            text: "H/L ←/→ MOVE · ⏎ APPLY · ESC"
            color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sizeXs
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
            cacheBuffer: 600
            model: win.items
            focus: true
            onCurrentIndexChanged: { const p = win.items[currentIndex]; if (p && p !== "horizon") WallpaperService.requestSwatch(p) }

            Keys.onPressed: e => {
                const step = (e.modifiers & Qt.ShiftModifier) ? 10 : 1
                if (e.key === Qt.Key_L || e.key === Qt.Key_Right) { currentIndex = Math.min(count - 1, currentIndex + step); e.accepted = true }
                else if (e.key === Qt.Key_H || e.key === Qt.Key_Left) { currentIndex = Math.max(0, currentIndex - step); e.accepted = true }
                else if (e.key === Qt.Key_Home) { currentIndex = 0; e.accepted = true }
                else if (e.key === Qt.Key_End) { currentIndex = count - 1; e.accepted = true }
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { WallpaperService.apply(win.items[currentIndex]); e.accepted = true }
                else if (e.key === Qt.Key_Escape) { Ui.wallpaperOpen = false; e.accepted = true }
            }
            WheelHandler { onWheel: e => strip.currentIndex = Math.max(0, Math.min(strip.count - 1, strip.currentIndex + (e.angleDelta.y > 0 || e.angleDelta.x > 0 ? -1 : 1))) }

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
                Behavior on opacity { NumberAnimation { duration: 90 } }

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

        // instrumentation for the selected card (outside the clip so it stays crisp)
        Item {
            id: inst
            readonly property var cur: strip.currentItem
            visible: !!cur
            x: (strip.width - win.cardW) / 2; y: strip.y + 4
            width: win.cardW; height: win.cardH
            CornerBrackets { anchors.fill: parent; anchors.margins: -4; bracketSize: 10; strokeWidth: 2; chamfer: 0; color: Theme.signal }
            Rectangle {
                y: -14; x: -4; height: 12; width: tagText.implicitWidth + 8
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
                Behavior on x { NumberAnimation { duration: 90 } }
            }
            MouseArea {
                anchors.fill: parent; anchors.topMargin: -4
                onPressed: e => strip.currentIndex = Math.round(e.x / width * (strip.count - 1))
                onPositionChanged: e => { if (pressed) strip.currentIndex = Math.max(0, Math.min(strip.count - 1, Math.round(e.x / width * (strip.count - 1)))) }
            }
        }
    }
}
