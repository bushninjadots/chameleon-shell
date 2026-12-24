pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import "../../services/wallpaper/WallTransition.js" as WT

// WallOptions — the switcher's Options panel: the settings you touch now and then, each named with every choice on show.
Rectangle {
    id: root
    property bool darkroom: true
    property bool livePreview: false
    property string speedMode: "Normal"
    readonly property bool backdropOn: String((ShellState.layout || {}).wallBackdrop || "backdrop") !== "transparent"
    signal livePicked(bool on)
    signal speedPicked(string speed)
    signal rescanRequested()
    signal closeRequested()

    width: 420
    height: Math.min(col.implicitHeight + 24, parent ? parent.height - y - 12 : 600)
    radius: Theme.corner(8)
    color: Theme.base                // solid: it opens over pictures and other controls
    border.width: 1; border.color: Theme.hairline
    Accessible.role: Accessible.Pane
    Accessible.name: qsTr("Wallpaper switcher options")

    MouseArea { anchors.fill: parent; onWheel: e => e.accepted = true }

    Flickable {
        anchors { fill: parent; margins: 12 }
        contentHeight: col.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ColumnLayout {
            id: col
            width: parent.width
            spacing: 10
            RowLayout {
                Layout.fillWidth: true
                Text { Layout.fillWidth: true; text: qsTr("Options"); color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeLg; font.weight: Font.Bold }
                StudioBtn { text: qsTr("Close"); hint: qsTr("Escape does the same."); onClicked: root.closeRequested() }
            }
            StudioChoice {
                label: qsTr("How the wallpaper changes")
                options: WT.ALL.map(k => ({ k: k, t: WT.LABELS[k], hint: k === "random" ? qsTr("A different effect every time") : "" }))
                current: WallpaperService.transition
                onPicked: k => ShellState.set("layout", "wallTransition", k)
            }
            StudioChoice {
                label: qsTr("How long the change takes")
                options: WT.LENGTHS.map(ms => ({ k: ms, t: (ms / 1000).toFixed(1) + " s" }))
                current: WT.nearestLength(Number(ShellState.layout.wallTransitionMs) || 700)
                onPicked: k => ShellState.set("layout", "wallTransitionMs", k)
            }
            StudioChoice {
                label: qsTr("Try on desktop while browsing")
                options: [{ k: false, t: qsTr("Off") }, { k: true, t: qsTr("On") }]
                current: root.livePreview
                onPicked: k => root.livePicked(k)
            }
            StudioNote { text: qsTr("On: your desktop changes as you browse. If you close without applying, your old wallpaper comes back.") }
            StudioChoice {
                label: qsTr("Desktop behind the switcher")
                options: [{ k: true, t: qsTr("Dimmed") }, { k: false, t: qsTr("Clear") }]
                current: root.backdropOn
                onPicked: k => ShellState.set("layout", "wallBackdrop", k ? "backdrop" : "transparent")
            }
            StudioChoice {
                visible: root.darkroom
                label: qsTr("Ink drawing in the preview")
                options: ["Fast", "Normal", "Slow"].map(s => ({ k: s, t: qsTr(s) }))
                current: root.speedMode
                onPicked: k => root.speedPicked(k)
            }
            StudioBtn {
                text: WallpaperService.scanning ? qsTr("Looking…") : qsTr("Look for new pictures")
                enabledBtn: !WallpaperService.scanning
                hint: qsTr("Reads ~/Pictures/Wallpapers again")
                onClicked: root.rescanRequested()
            }
        }
    }
}
