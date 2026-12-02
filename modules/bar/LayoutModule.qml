import QtQuick
import QtQuick.Controls as Controls
import qs.services
import qs.components

// LayoutModule — shows active Hyprland layout ("[SCR // 0.65]", "[DWN]", "[MST // 55%]").
// Left-click cycles layout (scrolling → dwindle → master), right-click opens SYS.CFG → HYPR,
// scroll wheel resizes active scrolling column (colresize +conf / -conf) or adjusts master mfact.
Module {
    id: mod

    readonly property string lay: Hypr.focusedLayout
    readonly property bool workspaceOverride: lay !== Hypr.currentLayout
    readonly property string tag: (lay === "scrolling" ? "SCR" : lay === "master" ? "MST" : lay === "dwindle" ? "DWN" : lay.toUpperCase())
        + (workspaceOverride ? "*" : "")
    readonly property string readout: {
        if (density === "icon") return tag
        if (lay === "scrolling") return "[" + tag + " // " + Hypr.columnWidth.toFixed(2) + "]"
        if (lay === "master") return "[" + tag + " // " + Math.round(Hypr.masterMfact * 100) + "%]"
        return "[" + tag + "]"
    }

    activeFocusOnTab: !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: "Tiling layout: " + lay
    Accessible.description: Hypr.layoutFeedback || "Activate to cycle the default layout"
    Accessible.onPressAction: if (!Ui.editMode) Hypr.cycleLayout()
    Controls.ToolTip.visible: pointer.hovered
    Controls.ToolTip.delay: 450
    Controls.ToolTip.text: Hypr.layoutFeedback || (workspaceOverride
        ? "Workspace override: " + lay + ". Right-click to edit."
        : "Click to cycle the default layout. Right-click for settings.")
    HoverHandler { id: pointer }
    Keys.onSpacePressed: if (!Ui.editMode) Hypr.cycleLayout()
    Keys.onReturnPressed: if (!Ui.editMode) Hypr.cycleLayout()
    implicitWidth: row.implicitWidth + 4
    implicitHeight: 20

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 5
        BarLabel {
            text: mod.readout
            baseColor: mod.lay === "scrolling" ? mod.accentColor : Theme.text
            strong: Hypr.layoutApplying
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: !Ui.editMode
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: e => {
            if (e.button === Qt.RightButton) {
                Ui.settingsTab = "hypr"
                Ui.settingsOpen = true
            } else {
                mod.forceActiveFocus(Qt.MouseFocusReason)
                Hypr.cycleLayout()
            }
        }
    }
    // per notch / 40 px; the dwindle split toggle is one per gesture (a swipe used to flip it back and forth) (chameleon-j8t)
    WheelStepper {
        enabled: !Ui.editMode
        cooldownMs: mod.lay === "dwindle" ? 400 : 0
        onStepped: dir => {
            const up = dir > 0
            if (mod.lay === "scrolling") {
                Hypr.layoutMsg(up ? "colresize +conf" : "colresize -conf")
            } else if (mod.lay === "master") {
                const next = Math.max(0.30, Math.min(0.70, Math.round((Hypr.masterMfact + (up ? 0.05 : -0.05)) * 100) / 100))
                Hypr.setHyprOption("master.mfact", next)
            } else if (mod.lay === "dwindle") {
                Hypr.layoutMsg("togglesplit")
            }
        }
    }
}
