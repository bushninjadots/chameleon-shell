pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// WidgetPlaceSection — DESKTOP › WIDGETS: whether this display's widgets stand on the desktop or grow out of the screen frame,
// for all of them at once or one by one, and whether the ones in the frame make room for windows.
ColumnLayout {
    id: section
    required property var widgets
    readonly property bool frameThere: WidgetLayoutService.frameThere
    readonly property int hanging: widgets.filter(w => w.place === "frame").length
    Layout.fillWidth: true
    spacing: 8

    CustomizerPicker {
        showLabel: true
        // units-check: allow per-monitor desktop widget array helper
        enabled: section.widgets.length > 0 && section.frameThere
        label: qsTr("Where your widgets live") + (current === "mixed" ? qsTr(" · Mixed") : "")
        options: [ { v: "desktop", t: "ON THE DESKTOP" }, { v: "frame", t: "IN THE FRAME" } ]
        current: section.hanging === 0 ? "desktop" : section.hanging === section.widgets.length ? "frame" : "mixed"
        onChose: v => WidgetLayoutService.setAllPlace(WidgetLayoutService.focusedOutput, v)
    }
    CustomizerLabel {
        Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.textSecondary; font.pixelSize: Theme.sizeText
        text: !section.frameThere ? qsTr("Widgets can grow out of the screen frame. Turn it on first: Bar, Screen frame.")
            : section.widgets.length === 0 ? qsTr("Add a widget first.")
            : qsTr("In the frame, a widget grows out of the edge nearest to where you put it. You can also turn on Move and resize widgets and drag any of them to an edge: it connects there, and lets go when you drag it away.")
    }
    TacticalToggle {
        settingsRow: true
        visible: section.hanging > 0 && section.frameThere
        label: qsTr("Make room for windows")
        settingPath: "frameWidgets.makeRoom"
        checked: WidgetLayoutService.makeRoom
        onToggled: on => ShellState.set("hud", "frameWidgets.makeRoom", on)
    }
    CustomizerLabel {
        visible: section.hanging > 0 && section.frameThere
        Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.textSecondary; font.pixelSize: Theme.sizeText
        text: WidgetLayoutService.makeRoom ? qsTr("A widget that a window would cover slides along the frame, gets smaller, or folds away until there is room.")
            : qsTr("Widgets in the frame stay where they are, and windows cover them.")
    }
    TacticalToggle {
        settingsRow: true
        visible: section.hanging > 0 && section.frameThere
        label: qsTr("Match a window that fills the screen")
        settingPath: "frameWidgets.match"
        checked: WindowMatch.on
        onToggled: on => ShellState.set("hud", "frameWidgets.match", on)
    }
    CustomizerLabel {
        visible: section.hanging > 0 && section.frameThere
        Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.textSecondary; font.pixelSize: Theme.sizeText
        text: !WindowMatch.on ? qsTr("The frame and its widgets keep the wallpaper's colours.")
            : qsTr("When one window fills the screen, the frame, the bar and the widgets take its colours, so all of it looks like one piece.")
    }
    CustomizerPicker {
        visible: section.hanging > 0 && section.frameThere && WindowMatch.on
        showLabel: true
        label: qsTr("Widgets when a window fills the screen")
        settingPath: "frameWidgets.seat"
        options: [ { v: "over", t: "OVER IT" }, { v: "beside", t: "BESIDE IT" }, { v: "none", t: "HIDDEN" } ]
        current: WindowMatch.seatFor("")
        onChose: v => ShellState.set("hud", "frameWidgets.seat", v)
    }
    CustomizerLabel {
        visible: section.hanging > 0 && section.frameThere && WindowMatch.on
        Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.textSecondary; font.pixelSize: Theme.sizeText
        text: WindowMatch.seatFor("") === "over" ? qsTr("The window keeps the whole screen and the widgets lie over it, blended in. Point at one and it steps aside, so you can read and click what is under it. Push the pointer against their edge of the screen to use them.")
            : WindowMatch.seatFor("") === "beside" ? qsTr("The window gets narrower and leaves a strip for the widgets. This needs Make room for windows.")
            : qsTr("The window keeps the whole screen, and the widgets fold away.")
    }
    FrameAppsSection { visible: section.hanging > 0 && section.frameThere && WindowMatch.on }
    TacticalToggle {
        settingsRow: true
        visible: section.hanging > 0 && section.frameThere
        label: qsTr("Show widgets over full screen")
        settingPath: "frameWidgets.overFull"
        checked: WindowMatch.overFull
        onToggled: on => ShellState.set("hud", "frameWidgets.overFull", on)
    }
    CustomizerLabel {
        visible: section.hanging > 0 && section.frameThere
        Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.textSecondary; font.pixelSize: Theme.sizeText
        text: qsTr("Over a film or anything else in full screen, push the pointer against the edge where they live and they come out. Never in a game.")
    }
    CustomizerMore {
        visible: section.widgets.length > 1 && section.frameThere
        text: qsTr("Choose for each widget")
        Repeater {
            model: section.widgets.length
            TacticalToggle {
                required property int index
                readonly property var item: section.widgets[index] || ({ type: "clock" })
                settingsRow: true
                // units-check: allow per-monitor desktop widget array helper
                label: qsTr("%1 in the frame").arg(WidgetLayoutService.catalog[item.type]?.label ?? item.type)
                checked: item.place === "frame"
                onToggled: on => WidgetLayoutService.update(WidgetLayoutService.focusedOutput, item.id, { place: on ? "frame" : "desktop" })
            }
        }
    }
}
