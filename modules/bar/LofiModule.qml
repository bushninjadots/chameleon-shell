import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.components
import qs.modules.bar

// LofiModule — a root.word("Lofi") chip while hypr/backends/lofi-mode.sh is on (focus + warm light + radio). The script keeps
// its state in $XDG_RUNTIME_DIR/lofi-mode, so the chip is on exactly while that file exists. Click stops lofi.
Module {
    id: root

    readonly property string backends: Quickshell.env("HOME") + "/.config/hypr/backends"
    readonly property string statePath: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/lofi-mode"
    property var state: null

    visible: true
    implicitWidth: root.state !== null ? well.implicitWidth : 0
    implicitHeight: well.implicitHeight
    activeFocusOnTab: visible && root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Lofi mode on: focus, warm light and radio. Activate to stop it")
    Accessible.onPressAction: root.stop()
    Keys.onSpacePressed: root.stop()
    Keys.onReturnPressed: root.stop()

    tip: qsTr("Lofi mode is on: focus, warm light and radio · click to stop")

    function stop() { Quickshell.execDetached([root.backends + "/lofi-mode.sh"]) }

    BarWell {
        id: well
        mod: root
        active: false
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        Grid {
            columns: root.vertical || root.density === "icon" ? 1 : 2
            rowSpacing: 3
            columnSpacing: 4
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            Rectangle { width: 6; height: 6; radius: 3; color: Theme.nominal }
            BarLabel {
                text: root.density === "icon" ? "" : root.word("Lofi")
                visible: text !== ""
                baseColor: Theme.text
                font.pixelSize: root.vertical ? Theme.sizeXs : Theme.sizeSm
                strong: true
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: !Ui.editMode
        cursorShape: Qt.PointingHandCursor
        onClicked: root.stop()
    }

    FileView {
        id: stateFile
        path: root.statePath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try { root.state = JSON.parse(text()) } catch (e) { root.state = null }
        }
        onLoadFailed: root.state = null
    }

    // FileView cannot watch a path that does not exist yet, so a slow stat looks for lofi starting. Only while the file is
    // absent (once loaded, watchChanges reports the delete) and while this chip's bar is on screen: no wakeups for a
    // hidden bar or while lofi runs. Coming back on screen re-reads it at once.
    readonly property bool onScreen: root.bar !== null && !!Window.window && Window.window.visible
    onOnScreenChanged: if (onScreen) stateFile.reload()
    Timer {
        interval: 3000
        repeat: true
        running: root.onScreen && root.state === null
        onTriggered: stateFile.reload()
    }
}
