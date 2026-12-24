pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "../../services/wallpaper/WallTransition.js" as WT

// WallEffectBar — the bottom strip's change-effect control: an "Effect: <name> ▾" chip that drops a row of every effect,
// plus a length chip that steps through WT.LENGTHS. E / Shift+E cycle the effect from the keys (cycle()).
Row {
    id: bar
    property bool open: false
    readonly property int ms: Number(ShellState.layout.wallTransitionMs) || 700
    spacing: 4

    function choose(kind) { ShellState.set("layout", "wallTransition", kind); bar.open = false }
    function cycle(dir) { bar.choose(WT.cycle(WallpaperService.transition, dir)) }

    component Chip: Rectangle {
        id: chip
        property alias text: chipT.text
        property bool on: false
        signal clicked(var mouse)
        width: chipT.implicitWidth + 10; height: 13
        color: chip.on ? Theme.signal : (cm.containsMouse ? Theme.elevated : "transparent")
        border.width: 1
        border.color: (chip.on || cm.containsMouse) ? Theme.signal : Theme.hairline
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: chip.text
        Keys.onReturnPressed: chip.clicked(null)
        Keys.onSpacePressed: chip.clicked(null)
        Text {
            id: chipT; anchors.centerIn: parent
            color: chip.on ? Theme.base : Theme.muted
            font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
        }
        MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: e => chip.clicked(e) }
    }

    Chip {
        text: qsTr("Effect: ") + WT.LABELS[WallpaperService.transition] + (bar.open ? " ▴" : " ▾")
        on: bar.open
        onClicked: bar.open = !bar.open
    }
    Chip {
        text: (bar.ms / 1000).toFixed(1) + " s"
        // click = longer, right click = shorter
        onClicked: e => {
            const i = WT.LENGTHS.indexOf(WT.nearestLength(bar.ms))
            const next = e && e.button === Qt.RightButton ? Math.max(0, i - 1) : (i + 1) % WT.LENGTHS.length
            ShellState.set("layout", "wallTransitionMs", WT.LENGTHS[next])
        }
    }
    Row {
        visible: bar.open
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
