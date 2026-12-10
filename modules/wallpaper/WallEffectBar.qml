pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "../../services/wallpaper/WallTransition.js" as WT

// WallEffectBar — the wallpaper switcher's switch-effect control: an "FX // <effect> ▾" chip that drops a row of every
// effect (⟳ RANDOM = a different one each switch, shader ones included) plus a length chip that steps
// 0.4 → 0.7 → 1.0 → 1.5 → 2.5 s. E / Shift+E cycle the effect from the switcher's keys (cycle()).
Row {
    id: bar
    property bool open: false
    property bool inlineDrawer: true
    readonly property var lengths: [400, 700, 1000, 1500, 2500]
    readonly property int ms: Number(ShellState.layout.wallTransitionMs) || 700
    spacing: Theme.spaceXs

    function choose(kind) { ShellState.set("layout", "wallTransition", kind); bar.open = false }
    function cycle(dir) { bar.choose(WT.cycle(WallpaperService.transition, dir)) }

    component Chip: Rectangle {
        id: chip
        property alias text: chipT.text
        property bool on: false
        signal clicked(var mouse)
        width: chipT.implicitWidth + 10; height: 13
        color: chip.on ? Theme.signal : (cm.containsMouse ? Theme.elevated : "transparent")
        border.width: chip.on ? 0 : 1; border.color: Theme.hairline
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: chip.text
        Keys.onReturnPressed: chip.clicked(null)
        Keys.onSpacePressed: chip.clicked(null)
        Text { id: chipT; anchors.centerIn: parent; color: chip.on ? Theme.base : Theme.muted
               font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
        MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: e => chip.clicked(e) }
    }

    Chip {
        text: "FX // " + WT.LABELS[WallpaperService.transition] + (bar.open ? " ▴" : " ▾")
        on: bar.open
        onClicked: bar.open = !bar.open
    }
    Chip {
        text: (bar.ms / 1000).toFixed(1) + "s"
        // click = longer, right click = shorter
        onClicked: e => {
            const i = bar.lengths.indexOf(bar.lengths.reduce((a, b) => Math.abs(b - bar.ms) < Math.abs(a - bar.ms) ? b : a))
            const next = e && e.button === Qt.RightButton ? Math.max(0, i - 1) : (i + 1) % bar.lengths.length
            ShellState.set("layout", "wallTransitionMs", bar.lengths[next])
        }
    }
    Row {
        visible: bar.open && bar.inlineDrawer
        spacing: 3
        Repeater {
            model: WT.ALL
            Chip {
                required property string modelData
                text: WT.LABELS[modelData]
                on: WallpaperService.transition === modelData
                onClicked: bar.choose(modelData)
            }
        }
    }
}
