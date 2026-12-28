pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento
import "../inkfx"
import "ControlCenterLayout.js" as LayoutMath

// BentoHeader — compact 40 px Inkform identity & command bar for BentoSlab.
// Keeps full quick actions (SYS banner/fastfetch drawer, EDIT, Inkform Search, Inkplate Wallpaper, SYS.CFG, Power, Close).
RowLayout {
    id: hdr
    required property var slab
    required property var panel
    readonly property alias editButton: editChip.action
    readonly property var ctxCodes: ({ coding: "CODE", gaming: "GAME", battery: "BATT", focus: "FOCUS", music: "MUSIC", presentation: "PRES", normal: "NORM" })
    readonly property string ctxText: {
        if (ContextProfile.selection === "off") return "CTX"
        const code = ctxCodes[ContextProfile.current] || ContextProfile.current.toUpperCase()
        return ContextProfile.automatic ? "AUTO · " + code : code
    }

    spacing: 6
    Layout.fillWidth: true
    Layout.preferredHeight: 36

    // Living InkOrb emblem (falls back to static concentric ring when reducedMotion)
    Item {
        Layout.preferredWidth: 22
        Layout.preferredHeight: 22
        InkOrb {
            cx: 11; cy: 11; orbR: 10.5
            visible: hdr.slab.visible && !Theme.reducedMotion
            time: hdr.slab.inkTime || 0
            wallTex: hdr.slab.inkWallTex || null
        }
        Rectangle {
            visible: !hdr.slab.visible || Theme.reducedMotion
            anchors.centerIn: parent; width: 14; height: 14; radius: 7
            color: "transparent"; border.width: 1.5; border.color: Theme.prismPrimary
            Rectangle { anchors.centerIn: parent; width: 4; height: 4; radius: 2; color: Theme.signal }
        }
    }

    // Clickable compact avatar
    Rectangle {
        Layout.preferredWidth: 28
        Layout.preferredHeight: 28
        radius: Theme.corner(6)
        color: Theme.surface
        border.width: 1
        border.color: avatarAction.activeFocus ? Theme.signal : Theme.hairline
        clip: true

        Image {
            id: avatarImg
            anchors.fill: parent
            source: ControlCenterService.effectiveAvatarUrl
            visible: status === Image.Ready
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize: Qt.size(56, 56)
        }
        BentoLabel {
            anchors.centerIn: parent
            visible: avatarImg.status !== Image.Ready
            text: ControlCenterService.userName.slice(0, 2).toUpperCase()
            font.pixelSize: Theme.sizeXs
            font.weight: Font.Bold
            color: Theme.text
        }
        PanelAction {
            id: avatarAction
            anchors.fill: parent
            label: qsTr("Choose profile picture")
            cursorShape: Qt.PointingHandCursor
            onActivated: ControlCenterService.pickImage("avatar")
        }
    }

    // Hostname + live system pulse
    ColumnLayout {
        spacing: 0
        Layout.fillWidth: true
        Layout.minimumWidth: 60

        BentoLabel {
            text: (ControlCenterService.hostName || ControlCenterService.userName).toUpperCase()
            font.family: Theme.fontDisplay
            font.pixelSize: Theme.sizeMd
            font.weight: Font.Bold
            color: Theme.text
            Layout.fillWidth: true
        }
        BentoLabel {
            text: ControlCenterService.userName
                + (SystemStats.cpuAvailable ? " · CPU " + Math.round(SystemStats.cpu * 100) + "%" : " // CONTROL")
                + (SystemStats.memTotalGiB > 0 ? " · MEM " + Math.round(SystemStats.mem * 100) + "%" : "")
            font.pixelSize: Theme.sizeXs
            color: Theme.textSecondary
            Layout.fillWidth: true
        }
    }

    BentoPillChip {
        id: sysChip
        visible: !hdr.slab.monolithActive
        text: qsTr("SYS")
        compact: true
        checkable: true
        active: hdr.slab.showSystemDrawer
        label: qsTr("Expand system banner & fastfetch")
        onActivated: {
            hdr.slab.showSystemDrawer = !hdr.slab.showSystemDrawer
            hdr.slab.burstAt(sysChip, 34)
            hdr.panel.changed()
        }
    }

    BentoPillChip {
        id: ctxChip
        visible: !hdr.panel.editLayout
        text: hdr.ctxText
        compact: true
        active: ContextProfile.selection !== "off"
        nominal: ContextProfile.automatic
        label: qsTr("Context profile: %1 — open setups, middle-click to toggle Auto").arg(ContextProfile.current)
        MouseArea {
            anchors.fill: parent
            Accessible.ignored: true   // the chip has the name
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            // Pass primary presses through to the chip's existing keyboard-accessible PanelAction.
            onPressed: mouse => { mouse.accepted = mouse.button === Qt.MiddleButton }
            onClicked: mouse => {
                if (mouse.button === Qt.MiddleButton)
                    ShellState.set("layout", "contextProfile", ContextProfile.automatic ? "off" : "auto")
            }
        }
        onActivated: {
            hdr.panel.requestClose()
            Ui.setupsOpen = true
        }
    }

    Rectangle {
        id: styleChip
        implicitHeight: 22
        implicitWidth: styleRow.implicitWidth + 4
        radius: Theme.corner(5)
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.72)
        border.width: 1
        border.color: monoAct.activeFocus || gridAct.activeFocus ? Theme.signal : Theme.hairline
        RowLayout {
            id: styleRow
            anchors.centerIn: parent
            spacing: 2
            Rectangle {
                implicitWidth: monoLbl.implicitWidth + 10; implicitHeight: 18; radius: Theme.corner(4)
                readonly property bool act: ControlCenterService.style !== "grid"
                color: act ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.18)
                     : (monoAct.containsMouse ? Theme.elevated : "transparent")
                BentoLabel {
                    id: monoLbl; anchors.centerIn: parent; text: qsTr("MONO")
                    font.pixelSize: Theme.sizeXs; font.weight: parent.act ? Font.Bold : Font.Medium
                    color: parent.act ? Theme.signal : Theme.textSecondary
                }
                PanelAction {
                    id: monoAct; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.RadioButton; Accessible.checked: parent.act
                    label: qsTr("Switch to Inkform Monolith")
                    onActivated: { ControlCenterService.setStyle("monolith"); hdr.panel.editLayout = false; hdr.slab.burstAt(styleChip, 28); hdr.panel.changed() }
                }
            }
            Rectangle {
                implicitWidth: gridLbl.implicitWidth + 10; implicitHeight: 18; radius: Theme.corner(4)
                readonly property bool act: ControlCenterService.style === "grid"
                color: act ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.18)
                     : (gridAct.containsMouse ? Theme.elevated : "transparent")
                BentoLabel {
                    id: gridLbl; anchors.centerIn: parent; text: qsTr("GRID")
                    font.pixelSize: Theme.sizeXs; font.weight: parent.act ? Font.Bold : Font.Medium
                    color: parent.act ? Theme.signal : Theme.textSecondary
                }
                PanelAction {
                    id: gridAct; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.RadioButton; Accessible.checked: parent.act
                    label: qsTr("Switch to 3-bay Grid layout")
                    onActivated: { ControlCenterService.setStyle("grid"); hdr.slab.burstAt(styleChip, 28); hdr.panel.changed() }
                }
            }
        }
    }

    BentoPillChip {
        id: editChip
        text: hdr.panel.editLayout ? qsTr("DONE") : qsTr("EDIT")
        compact: true
        checkable: true
        active: hdr.panel.editLayout
        label: hdr.panel.editLayout ? qsTr("Finish editing layout") : qsTr("Edit card layout")
        onActivated: {
            hdr.panel.editLayout = !hdr.panel.editLayout
            if (hdr.panel.editLayout) hdr.panel.bar.openBento("home")
            hdr.slab.burstAt(editChip, 34)
        }
    }

    BentoPillChip {
        id: resetChip
        visible: hdr.panel.editLayout
        text: hdr.slab.resetSnapshot ? qsTr("UNDO") : qsTr("RESET")
        compact: true
        label: hdr.slab.resetSnapshot ? qsTr("Undo layout reset") : qsTr("Reset layout")
        onActivated: {
            if (hdr.slab.resetSnapshot) {
                ControlCenterService.applyLayoutState(hdr.slab.resetSnapshot)
                hdr.slab.resetSnapshot = null
            } else {
                hdr.slab.resetSnapshot = LayoutMath.cloneState(ControlCenterService.bays, ControlCenterService.hidden)
                ControlCenterService.resetLayout()
            }
            hdr.slab.burstAt(resetChip, 32)
            hdr.panel.changed()
        }
    }

    BentoPillChip {
        id: outlineChip
        visible: hdr.panel.editLayout
        text: qsTr("OUTLINE")
        compact: true
        checkable: true
        nominal: true
        active: ControlCenterService.cardBorders
        label: qsTr("Highlight card outlines")
        onActivated: {
            ControlCenterService.setCardBorders(!ControlCenterService.cardBorders)
            hdr.slab.burstAt(outlineChip, 28)
        }
    }

    BentoPillChip {
        id: mediaChip
        visible: !hdr.slab.monolithActive && hdr.panel.twoCol && hdr.panel.view === "home"
            && !hdr.panel.editLayout && !ControlCenterService.hidden.includes("media")
        text: qsTr("MEDIA ›")
        compact: true
        label: qsTr("Open full media controls")
        onActivated: hdr.panel.openSubView("media", mediaChip.action)
    }

    Rectangle {
        Layout.preferredWidth: 1
        Layout.preferredHeight: 16
        color: Theme.hairline
        opacity: 0.7
    }

    BentoPillChip {
        iconName: "lens"
        compact: true
        label: qsTr("Inkform Search")
        onActivated: { hdr.panel.requestClose(); Ui.launcherOpen = true }
    }

    BentoPillChip {
        iconName: "panels"
        compact: true
        label: qsTr("Inkplate Wallpapers")
        onActivated: { hdr.panel.requestClose(); Ui.wallpaperOpen = true }
    }

    BentoPillChip {
        iconName: "gear"
        compact: true
        label: qsTr("Settings")
        onActivated: { hdr.panel.requestClose(); Ui.settingsOpen = true }
    }

    BentoPillChip {
        iconName: "power"
        compact: true
        label: qsTr("Power menu")
        onActivated: { Ui.powerOpen = true; hdr.panel.bar.bentoView = "" }
    }

    BentoPillChip {
        iconName: "close"
        compact: true
        label: qsTr("Close")
        onActivated: hdr.panel.requestClose()
    }
}
