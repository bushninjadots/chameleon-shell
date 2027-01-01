import QtQuick
import qs.services
import qs.components

// LayoutModule — shows active Hyprland layout ("SCROLL 65%", "TILED", "MASTER 55%"; short codes with icons only).
// Left-click cycles layout (scrolling → dwindle → master), right-click opens SYS.CFG → HYPR,
// scroll wheel resizes active scrolling column (colresize +conf / -conf) or adjusts master mfact.
// Inside BarWell; on the left / right rails the readout stacks: tag over value ("MST" / "55%") (chameleon-rdx).
Module {
    id: mod

    readonly property string lay: Hypr.focusedLayout
    readonly property bool workspaceOverride: lay !== Hypr.currentLayout
    readonly property string tag: (lay === "scrolling" ? mod.word("Scr") : lay === "master" ? mod.word("Mst") : lay === "dwindle" ? mod.word("Tile") : mod.word(lay))
        + (workspaceOverride ? "*" : "")
    readonly property string value: lay === "scrolling" ? Math.round(Hypr.columnWidth * 100) + "%" : lay === "master" ? Math.round(Hypr.masterMfact * 100) + "%" : ""
    readonly property string name: lay === "scrolling" ? qsTr("scroll") : lay === "dwindle" ? qsTr("tiled") : lay
    readonly property string readout: {
        if (density === "icon") return tag
        return mod.word(name.charAt(0).toUpperCase() + name.slice(1)) + (workspaceOverride ? "*" : "") + (value !== "" ? " " + value : "")
    }

    activeFocusOnTab: mod.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: "Tiling layout: " + lay
    Accessible.description: Hypr.layoutFeedback || "Activate to cycle the default layout"
    Accessible.onPressAction: if (!Ui.editMode) Hypr.cycleLayout()
    tip: Hypr.layoutFeedback || (mod.workspaceOverride
        ? qsTr("This workspace has its own layout: %1 · right-click to change it").arg(mod.name)
        : qsTr("Window layout: %1 · click for the next, scroll to adjust, right-click for settings").arg(mod.name))
    Keys.onSpacePressed: if (!Ui.editMode) Hypr.cycleLayout()
    Keys.onReturnPressed: if (!Ui.editMode) Hypr.cycleLayout()
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight

    BarWell {
        id: well
        mod: mod
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: mod.activeFocus

        Grid {
            columns: mod.vertical ? 1 : 2
            rowSpacing: 2
            columnSpacing: 4
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter

            LineIcon {
                name: "panels"
                width: 11
                height: 11
                color: mod.lay === "scrolling" ? mod.accentColor : Theme.textSecondary
            }
            Column {
                spacing: 2
                BarLabel {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: mod.vertical ? mod.tag : mod.readout
                    baseColor: mod.lay === "scrolling" ? mod.accentColor : Theme.text
                    strong: Hypr.layoutApplying
                    font.pixelSize: (mod.vertical || mod.density === "icon") ? Theme.sizeSm : Theme.sizeMd
                }
                BarLabel {
                    visible: mod.vertical && mod.value !== "" && mod.density !== "icon"
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: mod.value
                    baseColor: Theme.textSecondary
                    font.pixelSize: Theme.sizeXs
                }
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: !Ui.editMode
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: e => {
            if (e.button === Qt.RightButton) {
                Ui.settingsTab = "windows/layout"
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
