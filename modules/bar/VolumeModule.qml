import QtQuick
import qs.services
import qs.components
import qs.modules.island

// Volume LineIcon + rolling % readout inside BarWell. Click opens its popup (modules/island/VolumePopup); scroll adjusts,
// right-click mutes.
Module {
    id: root
    readonly property bool hasOutput: Boolean(AudioService.sink && AudioService.sink.audio)
    readonly property bool silent: !root.hasOutput || AudioService.muted || AudioService.volume <= 0.005
    readonly property bool open: popupHost.open
    readonly property bool liquid: !root.vertical && ShellState.barValue(root.barId, "liquidGauges") === true
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: !root.hasOutput ? "No audio output" : AudioService.muted ? "Volume muted" : ("Volume " + Math.round(AudioService.volume * 100) + " percent")
    Accessible.onPressAction: root.openPanel()
    Keys.onSpacePressed: root.openPanel()
    Keys.onReturnPressed: root.openPanel()

    Keys.onUpPressed: if (root.hasOutput) AudioService.setVolume(AudioService.volume + 0.02)
    Keys.onDownPressed: if (root.hasOutput) AudioService.setVolume(AudioService.volume - 0.02)
    tip: bar && bar.popouts ? "" : !hasOutput ? qsTr("No sound output") : qsTr("Volume %1 · click to open, scroll to change, right-click to mute")
        .arg(AudioService.muted ? qsTr("muted") : Math.round(AudioService.volume * 100) + "%")

    function openPanel() { popupHost.toggle() }
    IslandPopupHost { id: popupHost; module: root; pageKey: "volume"; popup: Qt.resolvedUrl("../island/VolumePopup.qml") }

    BarWell {
        id: well
        mod: root
        active: root.open
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        underlay: LiquidFill {   // geometry "liquidGauges": behind icon & text
            id: volLiq
            anchors.fill: parent
            shown: root.liquid && root.hasOutput && !AudioService.muted
            level: AudioService.volume
            tint: Theme.text
            radius: well.radius
            watch: root
        }

        Grid {
            columns: root.vertical || root.density === "icon" ? 1 : 2
            rowSpacing: 3
            columnSpacing: 6
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            LineIcon {
                name: root.silent ? "volMute" : "vol"
                width: 13; height: 13
                color: root.silent ? Theme.textSecondary : Theme.text
            }
            RollingLabel {
                visible: root.density !== "icon"
                text: !root.hasOutput ? (root.vertical ? "--" : root.word("No sound"))
                      : AudioService.muted ? root.word("Muted", "MUTE") : Math.round(AudioService.volume * 100) + "%"
                baseColor: root.silent ? Theme.textSecondary : Theme.text
                pixelSize: root.vertical ? Theme.sizeXs : Theme.sizeMd
                strong: true
            }
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onContainsMouseChanged: if (containsMouse) volLiq.kick(0.35)
        acceptedButtons: root.hasOutput ? Qt.LeftButton | Qt.RightButton : Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        enabled: !Ui.editMode
        onClicked: e => e.button === Qt.RightButton ? AudioService.toggleMute() : root.openPanel()
    }
    // 2 % per notch / 20 px of touchpad travel; horizontal-only scrolls no longer lower the volume (chameleon-j8t)
    WheelStepper { enabled: !Ui.editMode && root.hasOutput; pxPerStep: 20; onStepped: dir => AudioService.setVolume(AudioService.volume + dir * 0.02) }
}
