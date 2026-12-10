pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

// PowerMenu — compact keyboard-first power control overlay (opens with Ui.powerOpen).
// It opens with nothing selected and ignores Enter/Space for a moment, so typing that lands on it as it maps
// can't fire an action. SUSPEND, LOGOUT, REBOOT and SHUTDOWN need a second press within 3s (amber [!] CONFIRM).
// Keyboard: arrows / hjkl / Tab to select, Enter to run/confirm, Esc cancels confirm then closes.
Scope {
    id: root

    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    readonly property bool cockpit: (ShellState.bar("top").shape || "") === "notch"

    readonly property var actions: [
        { id: "lock",     label: "LOCK",     glyph: "L", destructive: false },
        { id: "suspend",  label: "SUSPEND",  glyph: "Z", destructive: true  },
        { id: "logout",   label: "LOGOUT",   glyph: "X", destructive: true  },
        { id: "reboot",   label: "REBOOT",   glyph: "R", destructive: true  },
        { id: "shutdown", label: "SHUTDOWN", glyph: "P", destructive: true  }
    ]

    property int currentIndex: -1                     // -1: nothing armed until the user picks a tile
    property double openedAt: 0
    readonly property int keyGraceMs: 400
    property string pendingId: ""
    readonly property int confirmMs: 3000
    property real remainingMs: confirmMs

    function cancelConfirm() {
        confirmCountdown.stop()
        root.pendingId = ""
        root.remainingMs = root.confirmMs
    }

    function move(delta) {
        cancelConfirm()
        const n = root.actions.length
        root.currentIndex = root.currentIndex < 0 ? (delta > 0 ? 0 : n - 1) : (root.currentIndex + delta + n) % n
    }

    function executeAction(id) {
        cancelConfirm()
        Ui.powerOpen = false
        if (id === "lock") {
            Quickshell.execDetached([Quickshell.shellDir + "/tools/lock.sh"])
        } else if (id === "suspend") {
            Quickshell.execDetached(["systemctl", "suspend"])
        } else if (id === "logout") {
            if (Hypr.lua) Hyprland.dispatch("hl.dsp.exit()")
            else Hyprland.dispatch("exit")
        } else if (id === "reboot") {
            Quickshell.execDetached(["systemctl", "reboot"])
        } else if (id === "shutdown") {
            Quickshell.execDetached(["systemctl", "poweroff"])
        }
    }

    // Enter / Space: only once a tile is chosen, and not in the first moments after opening
    function keyActivate() {
        if (root.currentIndex < 0 || Date.now() - root.openedAt < root.keyGraceMs) return
        root.activate(root.currentIndex)
    }

    function activate(idx) {
        const act = root.actions[idx]
        if (!act) return
        root.currentIndex = idx
        if (!act.destructive || root.pendingId === act.id) {
            executeAction(act.id)
        } else {
            root.pendingId = act.id
            confirmCountdown.restart()
        }
    }

    Connections {
        target: Ui
        function onPowerOpenChanged() {
            if (Ui.powerOpen) {
                root.currentIndex = -1
                root.openedAt = Date.now()
                root.cancelConfirm()
                keyBox.forceActiveFocus()
            } else {
                root.cancelConfirm()
            }
        }
    }

    // functional countdown (not Theme.animMs: reduced motion must not shorten the confirm window); expiry cancels
    NumberAnimation {
        id: confirmCountdown
        target: root; property: "remainingMs"
        from: root.confirmMs; to: 0; duration: root.confirmMs
        paused: running && !Ui.powerOpen
        onFinished: if (root.remainingMs <= 0 && root.pendingId.length > 0) root.cancelConfirm()
    }

    component Label: ChamLabel {}

    PanelWindow {
        id: win
        visible: Ui.powerOpen
        screen: root.screenNow
        implicitWidth: 416
        implicitHeight: Math.max(88, Math.round(frame.implicitHeight))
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

        HudFrame {
            id: frame
            width: win.implicitWidth
            tagText: root.pendingId.length > 0 ? "SYS.POWER // CONFIRM" : "SYS.POWER // CONTROL"
            frameStyle: root.cockpit || root.pendingId.length > 0 ? "cockpit" : "hairline"
            isAlert: root.pendingId.length > 0

            Item {
                id: keyBox
                width: frame.width - frame.padding * 2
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
                        // any other typed character means this is someone's typing, not a choice: disarm
                        root.cancelConfirm()
                        root.currentIndex = -1
                        e.accepted = true
                    }
                }

                ColumnLayout {
                    id: mainCol
                    width: parent.width
                    spacing: Theme.spaceSm

                    PanelHeader {
                        Layout.fillWidth: true
                        eyebrow: root.pendingId.length > 0 ? "SYS.POWER // CONFIRM" : "SYS.POWER"
                        alert: root.pendingId.length > 0
                        title: root.pendingId.length > 0 ? qsTr("Press again to confirm") : qsTr("Power")
                        onCloseRequested: Ui.powerOpen = false
                    }

                    // 5 compact power action tiles
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 5

                        Repeater {
                            model: root.actions

                            Rectangle {
                                id: tile
                                required property var modelData
                                required property int index
                                readonly property bool selected: index === root.currentIndex
                                readonly property bool confirming: root.pendingId === modelData.id

                                Layout.fillWidth: true
                                implicitHeight: 46
                                color: confirming
                                     ? Qt.rgba(Theme.warning.r, Theme.warning.g, Theme.warning.b, 0.16)
                                     : selected
                                     ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.14)
                                     : (tileMouse.containsMouse ? Theme.surface : Theme.base)
                                border.width: 1
                                border.color: confirming ? Theme.warning
                                            : selected ? Theme.signal
                                            : Theme.hairline

                                // Top 2px highlight stripe when active/confirming
                                Rectangle {
                                    visible: tile.selected || tile.confirming
                                    x: 0; y: 0; width: parent.width; height: 2
                                    color: tile.confirming ? Theme.warning : Theme.signal
                                }

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 3

                                    Label {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: tile.confirming ? "[!]" : ("[" + tile.modelData.glyph + "]")
                                        color: tile.confirming ? Theme.warningInk
                                             : tile.selected ? Theme.signal
                                             : Theme.textSecondary
                                        font.pixelSize: Theme.sizeMd
                                    }

                                    Label {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: tile.confirming ? "CONFIRM" : tile.modelData.label
                                        color: tile.confirming ? Theme.warningInk
                                             : tile.selected ? Theme.text
                                             : Theme.textSecondary
                                        font.pixelSize: Theme.sizeXs
                                    }
                                }

                                MouseArea {
                                    id: tileMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: {
                                        if (root.currentIndex !== tile.index) {
                                            root.cancelConfirm()
                                            root.currentIndex = tile.index
                                        }
                                    }
                                    onClicked: root.activate(tile.index)
                                }
                                Accessible.role: Accessible.Button
                                Accessible.name: tile.confirming ? ("Confirm " + tile.modelData.label) : tile.modelData.label
                                Accessible.onPressAction: root.activate(tile.index)
                            }
                        }
                    }

                    // Amber [!] confirmation banner + 3s countdown bar (shown ONLY while confirming destructive action)
                    Rectangle {
                        visible: root.pendingId.length > 0
                        Layout.fillWidth: true
                        implicitHeight: 22
                        color: "transparent"
                        border.width: 1
                        border.color: Theme.warning

                        HazardBar {
                            x: 6
                            anchors.verticalCenter: parent.verticalCenter
                            width: 36; height: 6
                            variant: "warning"
                        }

                        Label {
                            x: 48
                            anchors.verticalCenter: parent.verticalCenter
                            text: "[!] CONFIRM " + root.pendingId.toUpperCase()
                                + " — PRESS ENTER (" + Math.ceil(root.remainingMs / 1000) + "s)"
                            color: Theme.warningInk
                            font.pixelSize: Theme.sizeXs
                        }

                        Rectangle {
                            x: 1; y: parent.height - 2
                            width: Math.max(0, Math.round((parent.width - 2) * (root.remainingMs / root.confirmMs)))
                            height: 1
                            color: Theme.warning
                        }
                    }

                    KeyHints {
                        Layout.fillWidth: true
                        Layout.topMargin: Theme.spaceXxs
                        hints: root.currentIndex < 0
                            ? [{ k: "←→", t: qsTr("choose") }, { k: "Esc", t: qsTr("close") }]
                            : [{ k: "←→", t: qsTr("choose") }, { k: "⏎", t: root.pendingId ? qsTr("confirm") : qsTr("run") }, { k: "Esc", t: qsTr("close") }]
                    }
                }
            }
        }
    }
}
