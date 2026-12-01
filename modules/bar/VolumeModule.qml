import QtQuick
import qs.services
import qs.components

// Volume LineIcon + rolling % readout inside BarWell. Scroll or right-click to mute/adjust.
Module {
    id: root
    readonly property bool hasOutput: Boolean(AudioService.sink && AudioService.sink.audio)
    readonly property bool open: root.bar ? root.bar.bentoView === "audio" : false
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: !root.hasOutput ? "No audio output" : AudioService.muted ? "Volume muted" : ("Volume " + Math.round(AudioService.volume * 100) + " percent")
    Accessible.onPressAction: root.openPanel()
    Keys.onSpacePressed: root.openPanel()
    Keys.onReturnPressed: root.openPanel()

    function openPanel() {
        if (!root.bar || Ui.editMode) return
        root.bar.bentoAnchorX = root.mapToItem(null, root.width / 2, 0).x
        if (root.bar.bentoHost !== undefined && !root.bar.bentoView) root.bar.bentoHost = root.hostInfo()   // grow out of this island
        root.bar.toggleBento("audio")
    }

    BarWell {
        id: well
        mod: root
        active: root.open
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        Grid {
            columns: root.vertical ? 1 : 2
            rowSpacing: 3
            columnSpacing: 6
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            LineIcon {
                name: (!root.hasOutput || AudioService.muted) ? "volMute" : "vol"
                width: 13; height: 13
                color: (!root.hasOutput || AudioService.muted) ? Theme.muted : Theme.text
            }
            RollingLabel {
                visible: root.density !== "icon"
                text: !root.hasOutput ? (root.vertical ? "--" : "NO OUT")
                      : AudioService.muted ? "MUTE" : Math.round(AudioService.volume * 100) + "%"
                baseColor: AudioService.muted ? Theme.muted : Theme.text
                pixelSize: root.vertical ? Theme.sizeXs : Theme.sizeMd
                strong: true
            }
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: root.hasOutput ? Qt.LeftButton | Qt.RightButton : Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        enabled: !Ui.editMode
        onClicked: e => e.button === Qt.RightButton ? AudioService.toggleMute() : root.openPanel()
    }
    WheelHandler { enabled: !Ui.editMode && root.hasOutput; onWheel: e => AudioService.setVolume(Math.max(0, Math.min(1, AudioService.volume + (e.angleDelta.y > 0 ? 0.02 : -0.02)))) }
}
