import QtQuick
import qs.services

// LayoutModule — shows active Hyprland layout ("[SCR // 0.65]", "[DWN]", "[MST // 55%]").
// Left-click cycles layout (scrolling → dwindle → master), right-click opens SYS.CFG → HYPR,
// scroll wheel resizes active scrolling column (colresize +conf / -conf) or adjusts master mfact.
Module {
    id: mod

    readonly property string lay: Hypr.currentLayout || "dwindle"
    readonly property string tag: lay === "scrolling" ? "SCR" : lay === "master" ? "MST" : "DWN"
    readonly property string readout: {
        if (density === "icon") return tag
        if (lay === "scrolling") return "[" + tag + " // " + Hypr.columnWidth.toFixed(2) + "]"
        if (lay === "master") return "[" + tag + " // " + Math.round(Hypr.masterMfact * 100) + "%]"
        return "[" + tag + "]"
    }

    implicitWidth: row.implicitWidth + 4
    implicitHeight: 20

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 5
        BarLabel {
            text: mod.readout
            role: mod.lay === "scrolling" ? "accent" : "primary"
            textRole: mod.textRole
            accentColor: mod.accentColor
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
                Hypr.cycleLayout()
            }
        }
        onWheel: e => {
            const up = e.angleDelta.y > 0
            if (mod.lay === "scrolling") {
                Hypr.layoutMsg(up ? "colresize +conf" : "colresize -conf")
            } else if (mod.lay === "master") {
                const next = Math.max(0.30, Math.min(0.70, Math.round((Hypr.masterMfact + (up ? 0.05 : -0.05)) * 100) / 100))
                Hypr.setHyprOption("master.mfact", next)
            } else {
                Hypr.layoutMsg("togglesplit")
            }
        }
    }
}
