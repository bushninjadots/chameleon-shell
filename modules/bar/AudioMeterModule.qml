import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// AudioMeterModule — wave glyph + 16-segment nominal meter inside BarWell (vertical rails keep a small VOL tag). Click / Space / Enter mutes,
// scroll or Up / Down adjusts. On the left / right rails it stacks: "VOL" over a narrow 8-segment meter (chameleon-rdx;
// the 117 px row used to widen the rail island past the rail and push its neighbours off screen).
Module {
    id: root

    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Slider
    Accessible.name: "Audio volume " + Math.round(AudioService.volume * 100) + "%" + (AudioService.muted ? ", muted" : "")
    Accessible.onPressAction: AudioService.toggleMute()
    Accessible.onIncreaseAction: AudioService.setVolume(AudioService.volume + 0.05)
    Accessible.onDecreaseAction: AudioService.setVolume(AudioService.volume - 0.05)
    Keys.onSpacePressed: AudioService.toggleMute()
    Keys.onReturnPressed: AudioService.toggleMute()
    Keys.onUpPressed: AudioService.setVolume(AudioService.volume + 0.02)
    Keys.onDownPressed: AudioService.setVolume(AudioService.volume - 0.02)

    tip: qsTr("Volume %1 · click to mute, scroll to change").arg(AudioService.muted ? qsTr("muted") : Math.round(AudioService.volume * 100) + "%")

    BarWell {
        id: well
        mod: root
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
                visible: !root.vertical
                name: "wave"
                width: 11
                height: 11
                color: root.accentName ? root.accentColor : Theme.textSecondary
            }
            BarLabel {
                visible: root.vertical && root.density !== "icon"
                text: root.word("Vol")
                baseColor: Theme.textSecondary
                font.pixelSize: Theme.sizeXs
                strong: true
            }
            SegmentedMeter {
                width: root.vertical ? 24 : 92
                height: root.vertical ? 8 : 10
                padding: 2
                gap: 1
                segments: root.vertical ? 8 : 16
                variant: "nominal"
                activeColor: root.accentName ? root.accentColor : Theme.nominal
                value: AudioService.muted ? 0 : AudioService.volume
                opacity: AudioService.muted ? 0.45 : 1.0
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: !Ui.editMode
        cursorShape: Qt.PointingHandCursor
        onClicked: AudioService.toggleMute()
    }

    WheelStepper { enabled: !Ui.editMode; pxPerStep: 20; onStepped: dir => AudioService.setVolume(AudioService.volume + dir * 0.02) }   // j8t
}
