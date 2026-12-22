pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.bento

// PowerMenu — Inkform keyboard-first power control overlay (Ui.powerOpen).
// Opens with nothing selected and honors keyGraceMs before accepting Enter/Space; destructive actions
// require a second confirmation within confirmMs (amber [!] CONFIRM + HazardBar countdown).
Scope {
    id: root

    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    readonly property bool cockpit: (ShellState.bar("top").shape || "") === "notch"

    readonly property var actions: [
        { id: "lock",     label: "LOCK",     icon: "lock",   destructive: false },
        { id: "suspend",  label: "SUSPEND",  icon: "moon",   destructive: true  },
        { id: "logout",   label: "LOGOUT",   icon: "logout", destructive: true  },
        { id: "reboot",   label: "REBOOT",   icon: "repeat", destructive: true  },
        { id: "shutdown", label: "SHUTDOWN", icon: "power",  destructive: true  }
    ]

    property int currentIndex: -1
    property double openedAt: 0
    readonly property int keyGraceMs: 400
    property string pendingId: ""
    readonly property int confirmMs: 3000
    property real remainingMs: confirmMs
    property real openT: 0

    function cancelConfirm() {
        confirmCountdown.stop()
        root.pendingId = ""
        root.remainingMs = root.confirmMs
    }

    signal kick(int direction)
    function move(delta) {
        cancelConfirm()
        const n = root.actions.length
        root.currentIndex = root.currentIndex < 0 ? (delta > 0 ? 0 : n - 1) : (root.currentIndex + delta + n) % n
        root.kick(delta)
    }

    function executeAction(id) {
        cancelConfirm()
        Ui.powerOpen = false
        if (id === "lock") Quickshell.execDetached([Quickshell.shellDir + "/tools/lock.sh"])
        else if (id === "suspend") Quickshell.execDetached(["systemctl", "suspend"])
        else if (id === "logout") {
            if (Hypr.lua) Hyprland.dispatch("hl.dsp.exit()")
            else Hyprland.dispatch("exit")
        } else if (id === "reboot") Quickshell.execDetached(["systemctl", "reboot"])
        else if (id === "shutdown") Quickshell.execDetached(["systemctl", "poweroff"])
    }

    function keyActivate() {
        if (root.currentIndex < 0 || Date.now() - root.openedAt < root.keyGraceMs) return
        root.activate(root.currentIndex)
    }

    function activate(idx) {
        const act = root.actions[idx]
        if (!act) return
        root.currentIndex = idx
        root.kick(1)
        if (!act.destructive || root.pendingId === act.id) executeAction(act.id)
        else { root.pendingId = act.id; confirmCountdown.restart() }
    }

    Connections {
        target: Ui
        function onPowerOpenChanged() {
            if (Ui.powerOpen) {
                root.currentIndex = -1
                root.openedAt = Date.now()
                root.cancelConfirm()
                root.openT = 0
                openAnim.restart()
            } else {
                openAnim.stop()
                root.cancelConfirm()
                root.openT = 0
            }
        }
    }

    NumberAnimation { id: openAnim; target: root; property: "openT"; from: 0; to: 1; duration: Theme.animMs(170); easing.type: Easing.OutCubic }
    NumberAnimation {
        id: confirmCountdown; target: root; property: "remainingMs"
        from: root.confirmMs; to: 0; duration: root.confirmMs
        paused: running && !Ui.powerOpen
        onFinished: if (root.remainingMs <= 0 && root.pendingId.length > 0) root.cancelConfirm()
    }

    component Label: ChamLabel {}

    LazyLoader {
        active: Ui.powerOpen
        PanelWindow {
            id: win
            visible: Ui.powerOpen
            Component.onCompleted: keyBox.forceActiveFocus()
            Connections { target: root; function onKick(direction) { inkBg.kick(direction) } }
            screen: root.screenNow
            implicitWidth: 468
            implicitHeight: Math.max(120, Math.round(frame.implicitHeight))
            exclusiveZone: 0
            color: "transparent"
            WlrLayershell.namespace: "chameleon-power"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            HyprlandFocusGrab {
                windows: [win]
                active: win.visible
                onCleared: Ui.powerOpen = false
            }

            AdaptiveContainer {
                id: frame
                width: win.implicitWidth
                implicitHeight: Math.round(mainCol.implicitHeight + 28)
                barId: "top"
                radius: Theme.corner(10)
                panelOpacity: inh("opacity", Hypr.blurEnabled ? 0.82 : 0.92)
                fillMode: inh("fill", Hypr.blurEnabled ? "glass" : "solid") === "none" ? "glass" : inh("fill", Hypr.blurEnabled ? "glass" : "solid")
                borderMode: root.pendingId.length > 0 ? "accent" : "hairline"
                borderColorName: root.pendingId.length > 0 ? "warning" : ""
                opacity: Theme.reducedMotion ? 1.0 : root.openT
                scale: Theme.reducedMotion ? 1.0 : (0.96 + 0.04 * root.openT)

                PointerInkLayer { id: ptrInk; anchors.fill: parent; z: 55; active: win.visible }
                BentoInkBackdrop {
                    id: inkBg
                    useExternalPointer: true
                    extMousePos: ptrInk.pointerPos
                    extMouseStrength: ptrInk.pointerStrength
                    anchors.fill: parent
                    anchors.margins: 2
                    shown: win.visible
                    cornerRadius: Theme.corner(10)
                }

                Item {
                    id: keyBox
                    x: 14; y: 14
                    width: frame.width - 28
                    height: mainCol.implicitHeight
                    focus: true

                    Keys.onLeftPressed: root.move(-1)
                    Keys.onUpPressed: root.move(-1)
                    Keys.onRightPressed: root.move(1)
                    Keys.onDownPressed: root.move(1)
                    Keys.onTabPressed: root.move(1)
                    Keys.onBacktabPressed: root.move(-1)
                    Keys.onReturnPressed: root.keyActivate()
                    Keys.onEnterPressed: root.keyActivate()
                    Keys.onSpacePressed: root.keyActivate()
                    Keys.onEscapePressed: {
                        if (root.pendingId.length > 0) root.cancelConfirm()
                        else Ui.powerOpen = false
                    }
                    Keys.onPressed: (e) => {
                        if (e.key === Qt.Key_H || e.key === Qt.Key_K) { root.move(-1); e.accepted = true }
                        else if (e.key === Qt.Key_L || e.key === Qt.Key_J) { root.move(1); e.accepted = true }
                        else if (e.text && e.text.trim().length > 0) {
                            root.cancelConfirm()
                            root.currentIndex = -1
                            e.accepted = true
                        }
                    }

                    ColumnLayout {
                        id: mainCol
                        width: parent.width
                        spacing: 10

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Item {
                                Layout.preferredWidth: 14; Layout.preferredHeight: 14
                                Rectangle {
                                    anchors.fill: parent; radius: 7; color: "transparent"
                                    border.width: 1.5; border.color: root.pendingId.length > 0 ? Theme.warning : Theme.prismPrimary
                                    Rectangle { anchors.centerIn: parent; width: 4; height: 4; radius: 2; color: root.pendingId.length > 0 ? Theme.warning : Theme.signal }
                                }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 0
                                Label {
                                    text: root.pendingId.length > 0 ? "SYS.POWER // CONFIRM" : "SYS.POWER // CONTROL"
                                    color: root.pendingId.length > 0 ? Theme.warning : Theme.textSecondary
                                    font.pixelSize: Theme.sizeXs
                                }
                                Label {
                                    text: root.pendingId.length > 0 ? qsTr("Press again to confirm") : qsTr("Power")
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: Theme.sizeLg
                                    font.weight: Font.Bold
                                    color: Theme.text
                                }
                            }
                            Item { Layout.fillWidth: true }
                            BentoPillChip { iconName: "close"; compact: true; label: qsTr("Close"); onActivated: Ui.powerOpen = false }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Repeater {
                                model: root.actions

                                Rectangle {
                                    id: tile
                                    required property var modelData
                                    required property int index
                                    readonly property bool selected: index === root.currentIndex
                                    readonly property bool confirming: root.pendingId === modelData.id

                                    Layout.fillWidth: true; implicitHeight: 66; radius: Theme.corner(8); clip: true
                                    scale: Theme.reducedMotion ? 1.0 : (tileMouse.pressed ? 0.95 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: Theme.animMs(100); easing.type: Easing.OutCubic } }
                                    color: confirming ? Qt.rgba(Theme.warning.r, Theme.warning.g, Theme.warning.b, 0.18)
                                         : selected ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16)
                                         : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.78)
                                    border.width: 1; border.color: confirming ? Theme.warning : selected ? Theme.signal : Theme.hairline

                                    InkPointerReaction { z: 0; radius: Theme.corner(8); selected: tile.selected || tile.confirming; accent: tile.confirming ? Theme.warning : Theme.signal; showRail: false }
                                    Rectangle { visible: tile.selected || tile.confirming; anchors { top: parent.top; left: parent.left; right: parent.right } height: 2; color: tile.confirming ? Theme.warning : Theme.signal }

                                    Column {
                                        anchors.centerIn: parent; spacing: 6
                                        Rectangle {
                                            anchors.horizontalCenter: parent.horizontalCenter; width: 28; height: 28; radius: Theme.corner(7)
                                            color: tile.confirming ? Qt.rgba(Theme.warning.r, Theme.warning.g, Theme.warning.b, 0.22) : tile.selected ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.20) : Theme.base
                                            LineIcon { visible: !tile.confirming; anchors.centerIn: parent; name: tile.modelData.icon; width: 14; height: 14; color: tile.selected ? Theme.signal : Theme.textSecondary }
                                            Label { visible: tile.confirming; anchors.centerIn: parent; text: "[!]"; color: Theme.warning; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold }
                                        }
                                        Label {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: tile.confirming ? "CONFIRM" : tile.modelData.label
                                            color: tile.confirming ? Theme.warning : tile.selected ? Theme.text : Theme.textSecondary
                                            font.pixelSize: Theme.sizeXs; font.weight: tile.selected || tile.confirming ? Font.DemiBold : Font.Medium
                                        }
                                    }

                                    MouseArea {
                                        id: tileMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onEntered: if (root.currentIndex !== tile.index) { root.cancelConfirm(); root.currentIndex = tile.index }
                                        onClicked: root.activate(tile.index)
                                    }
                                    Accessible.role: Accessible.Button
                                    Accessible.name: tile.confirming ? ("Confirm " + tile.modelData.label) : tile.modelData.label
                                    Accessible.onPressAction: root.activate(tile.index)
                                }
                            }
                        }

                        Rectangle {
                            visible: root.pendingId.length > 0
                            Layout.fillWidth: true
                            implicitHeight: 26
                            radius: Theme.corner(6)
                            color: Qt.rgba(Theme.warning.r, Theme.warning.g, Theme.warning.b, 0.10)
                            border.width: 1
                            border.color: Theme.warning

                            HazardBar {
                                x: 8
                                anchors.verticalCenter: parent.verticalCenter
                                width: 36; height: 6
                                variant: "warning"
                            }

                            Label {
                                x: 52
                                anchors.verticalCenter: parent.verticalCenter
                                text: "[!] CONFIRM " + root.pendingId.toUpperCase()
                                    + " — PRESS ENTER (" + Math.ceil(root.remainingMs / 1000) + "s)"
                                color: Theme.warning
                                font.pixelSize: Theme.sizeXs
                            }

                            Rectangle {
                                x: 4; y: parent.height - 3
                                radius: 1
                                width: Math.max(0, Math.round((parent.width - 8) * (root.remainingMs / root.confirmMs)))
                                height: 2
                                color: Theme.warning
                            }
                        }

                        KeyHints {
                            Layout.fillWidth: true
                            hints: root.currentIndex < 0
                                ? [{ k: "←→", t: qsTr("choose") }, { k: "Esc", t: qsTr("close") }]
                                : [{ k: "←→", t: qsTr("choose") }, { k: "⏎", t: root.pendingId ? qsTr("confirm") : qsTr("run") }, { k: "Esc", t: qsTr("close") }]
                        }
                    }
                }
            }
        }
    }
}
